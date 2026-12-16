--!strict
-- Runs heists (DESIGN.md §2, §7). One run per player, each in its own slot in the world.
-- The server owns everything that touches money: loot values, the stack, the van, the alarm,
-- the guards and the payout. Clients only send intents (grab item 14, throw, load, drive).
-- The bank is drawn on the client from Config/Bank; the server only has it as data (BankGeo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = Shared.Config
local HeistConfig = require(Config.Heist)
local Loot = require(Config.Loot)
local Bank = require(Config.Bank)
local GuardsConfig = require(Config.Guards)
local CityConfig = require(Config.City)
local HeistRules = require(Shared.HeistRules)
local GuardBrain = require(Shared.GuardBrain)
local BankGeo = require(Shared.BankGeo)
local Idle = require(Shared.Idle)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local Data = require(script.Parent.Data)
local City = require(script.Parent.City)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

type ItemState = "floor" | "stack" | "van"

type Item = {
	id: number,
	kind: string,
	size: string,
	slots: number,
	value: number,
	x: number,
	z: number,
	homeX: number,
	homeZ: number,
	state: ItemState,
}

type Run = {
	id: number,
	player: Player,
	slot: number,
	origin: Vector3,
	k: number,
	first: boolean,
	capacity: number,
	sneakers: number,
	alarm: number,
	alarmClock: number,
	elapsed: number,
	police: number?,
	items: { [number]: Item },
	stack: { number },
	van: { { id: number, value: number, bonus: number } },
	guards: { GuardBrain.Guard },
	noises: { GuardBrain.Noise },
	chased: boolean,
	immuneUntil: number,
	ready: boolean,
	ended: boolean,
	floor: BasePart?,
	-- anti-cheat: position at the start of the current movement window
	checkPos: Vector3?,
	checkTime: number,
	deathConn: RBXScriptConnection?,
}

local Heist = {}

local geo = BankGeo.new(Bank)
local runs: { [Player]: Run } = {}
local slotsUsed: { [number]: boolean } = {}
local rng = Random.new()

local function remote(name: string): RemoteEvent
	return Remotes.get(name)
end

local function notice(player: Player, text: string)
	remote(Remotes.Names.Notice):FireClient(player, { text = text })
end

local function event(run: Run, payload: Types.HeistEvent)
	remote(Remotes.Names.HeistEvent):FireClient(run.player, payload)
end

local function rootPart(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function humanoid(player: Player): Humanoid?
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	return h
end

-- Player position in bank-local x, z
local function localPos(run: Run): (number?, number?)
	local root = rootPart(run.player)
	if not root then
		return nil
	end
	local p = root.Position - run.origin
	return p.X, p.Z
end

local function toWorld(run: Run, x: number, z: number, y: number): Vector3
	return run.origin + Vector3.new(x, y, z)
end

local function teleport(run: Run, x: number, z: number, faceX: number?, faceZ: number?)
	local root = rootPart(run.player)
	if not root then
		return
	end
	local pos = toWorld(run, x, z, 3.5)
	local look = if faceX and faceZ then toWorld(run, faceX, faceZ, 3.5) else pos + Vector3.new(0, 0, 1)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(pos, look)
	run.checkPos = nil
end

local function stackSlots(run: Run): number
	local n = 0
	for _, id in run.stack do
		n += run.items[id].slots
	end
	return n
end

-- The stack on your back is replicated to everyone as a player attribute (kinds, bottom first).
local function syncStack(run: Run)
	local kinds = {}
	for _, id in run.stack do
		table.insert(kinds, run.items[id].kind)
	end
	run.player:SetAttribute("Stack", table.concat(kinds, ","))
	run.player:SetAttribute("StackSlots", stackSlots(run))
	local h = humanoid(run.player)
	if h then
		h.WalkSpeed = HeistRules.speed(HeistConfig, stackSlots(run), run.sneakers)
	end
end

local function vanLoaded(run: Run): { HeistRules.Loaded }
	local out = {}
	for _, v in run.van do
		table.insert(out, { value = v.value, bonus = v.bonus })
	end
	return out
end

local function setAlarm(run: Run, level: number)
	local capped = math.min(level, HeistRules.alarmCap(HeistConfig, run.first))
	if capped == run.alarm then
		return
	end
	run.alarm = capped
	run.alarmClock = 0
	event(run, { kind = "alarm", alarm = capped })
	if capped >= HeistConfig.AlarmMax and not run.first and not run.police then
		run.police = HeistConfig.PoliceSeconds
		event(run, { kind = "police", seconds = HeistConfig.PoliceSeconds })
	end
end

local function raiseAlarm(run: Run, steps: number)
	setAlarm(run, HeistRules.raiseAlarm(HeistConfig, run.alarm, steps, run.first))
end

-- Roll which items are where. More spots than items, so the same bank is never the same.
local function rollItems(k: number, first: boolean): { [number]: Item }
	local entries: { { room: string, size: string, kind: string? } } = {}
	for room, quota in Bank.Loot do
		for size, count in quota do
			for _ = 1, count do
				local s = size
				if s == "Large" then
					s = if rng:NextNumber() < 0.5 then "Large3" else "Large4"
				end
				local entry: { room: string, size: string, kind: string? } = { room = room, size = s }
				if s == "Dream" then
					if first then
						entry.room = Bank.FirstHeistDreamRoom
						entry.kind = Bank.FirstHeistDreamKind
					elseif rng:NextNumber() < Bank.DreamElsewhereChance then
						entry.room = Bank.DreamElsewhereRooms[rng:NextInteger(1, #Bank.DreamElsewhereRooms)]
					end
				end
				table.insert(entries, entry)
			end
		end
	end
	-- shuffle each room's spots, hand them out in order
	local free: { [string]: { { x: number, z: number } } } = {}
	for room, spots in Bank.Spots do
		local list = table.clone(spots)
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
		free[room] = list
	end
	local items: { [number]: Item } = {}
	local nextId = 0
	for _, e in entries do
		local spot = table.remove(free[e.room])
		if spot then
			nextId += 1
			local kinds = Loot.BySize[e.size]
			local kind = e.kind or kinds[rng:NextInteger(1, #kinds)]
			items[nextId] = {
				id = nextId,
				kind = kind,
				size = e.size,
				slots = HeistRules.slots(Loot, e.size),
				value = HeistRules.itemValue(Loot, e.size, k),
				x = spot.x,
				z = spot.z,
				homeX = spot.x,
				homeZ = spot.z,
				state = "floor",
			}
		end
	end
	return items
end

local function freeSlot(): number?
	for i = 0, HeistConfig.MaxSlots - 1 do
		if not slotsUsed[i] then
			return i
		end
	end
	return nil
end

local function cleanup(run: Run)
	run.ended = true
	if runs[run.player] == run then
		runs[run.player] = nil
	end
	slotsUsed[run.slot] = nil
	if run.floor then
		run.floor:Destroy()
	end
	if run.deathConn then
		run.deathConn:Disconnect()
	end
	local player = run.player
	if player.Parent == Players then
		player:SetAttribute("InHeist", false)
		player:SetAttribute("Stack", "")
		player:SetAttribute("StackSlots", 0)
		local h = humanoid(player)
		if h then
			City.applyMovement(h)
		end
	end
end

-- Pay out once per heist id and save right away. reason: "drive" | "police" | "left"
local function finish(run: Run, reason: string)
	if run.ended then
		return
	end
	local player = run.player
	local police = reason == "police"
	local payout = HeistRules.payout(HeistConfig, run.k, vanLoaded(run), police, run.first)
	local rep = HeistRules.rep(HeistConfig, run.chased)
	local data = Data.get(player)
	if data and run.id > data.Heists.LastId then
		data.Heists.LastId = run.id
		data.Heists.Done += 1
		data.Heists.Best = math.max(data.Heists.Best, payout.total)
		data.Cash += payout.total
		data.Rep += rep
		player:SetAttribute("Cash", data.Cash)
		player:SetAttribute("Rep", data.Rep)
		Data.save(player)
	end
	cleanup(run)
	if reason == "left" and player.Parent ~= Players then
		return
	end
	local lines: { Types.ResultLine } = {}
	for _, v in run.van do
		table.insert(
			lines,
			{ name = Loot.Kinds[run.items[v.id].kind].name, value = v.value, bonus = v.bonus }
		)
	end
	local result: Types.HeistResult = {
		id = run.id,
		lines = lines,
		gross = payout.gross,
		policeTook = payout.policeTook,
		capped = payout.capped,
		minimumAdded = payout.minimumAdded,
		total = payout.total,
		rep = rep,
		k = run.k,
		police = police,
		reason = reason,
	}
	remote(Remotes.Names.HeistResult):FireClient(player, result)
	local root = rootPart(player)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = City.returnCFrame()
	end
end

local function caught(run: Run)
	local x, z = localPos(run)
	if not x or not z then
		return
	end
	-- the stack spills on the floor where you stood (inside the room you were in)
	local room = BankGeo.roomAt(geo, x, z)
	local spilled = {}
	for _, id in run.stack do
		local item = run.items[id]
		local a = rng:NextNumber() * math.pi * 2
		local r = 1.5 + rng:NextNumber() * 2
		local ix, iz = x + math.cos(a) * r, z + math.sin(a) * r
		if room then
			ix, iz = BankGeo.clampToRoom(geo, room, ix, iz, 1.5)
		end
		item.x, item.z, item.state = ix, iz, "floor"
		table.insert(spilled, { id = id, x = ix, z = iz })
	end
	run.stack = {}
	syncStack(run)
	run.immuneUntil = run.elapsed + HeistConfig.CaughtImmunity
	local out = Bank.ThrownOut
	teleport(run, out.x, out.z, Bank.Van.x, Bank.Van.z)
	event(run, { kind = "caught", spilled = spilled, immune = HeistConfig.CaughtImmunity })
	raiseAlarm(run, 1)
end

-- Anti-cheat: no teleporting or speed hacks. Checked over half-second windows.
local function checkMovement(run: Run)
	local root = rootPart(run.player)
	if not root then
		return
	end
	local now = os.clock()
	local pos = root.Position
	if not run.checkPos then
		run.checkPos = pos
		run.checkTime = now
		return
	end
	local window = now - run.checkTime
	if window < 0.5 then
		return
	end
	local flat = Vector3.new(pos.X - run.checkPos.X, 0, pos.Z - run.checkPos.Z)
	if flat.Magnitude > HeistConfig.MaxStudsPerSecond * window + 4 then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(run.checkPos) * root.CFrame.Rotation
		pos = run.checkPos
	end
	run.checkPos = pos
	run.checkTime = now
end

local function tick(run: Run, dt: number)
	if run.ended or not run.ready then
		return
	end
	run.elapsed += dt
	run.alarmClock += dt
	if run.alarmClock >= HeistConfig.AlarmEverySeconds then
		run.alarmClock = 0
		raiseAlarm(run, 1)
	end
	local police = run.police
	if police then
		run.police = police - dt
		if (run.police :: number) <= 0 then
			finish(run, "police")
			return
		end
	end

	checkMovement(run)
	local px, pz = localPos(run)
	local input: GuardBrain.Input = {
		player = if px and pz
			then { x = px, z = pz, slots = stackSlots(run), hidden = run.elapsed < run.immuneUntil }
			else nil,
		detect = HeistRules.detectMultiplier(HeistConfig, stackSlots(run)),
		speedMul = HeistRules.guardSpeedMultiplier(HeistConfig, run.alarm),
		noises = run.noises,
	}
	run.noises = {}
	for _, g in run.guards do
		for _, e in GuardBrain.step(g, dt, geo, GuardsConfig, input) do
			if e.kind == "chase" then
				run.chased = true
				event(run, { kind = "spotted", guard = e.guard })
				raiseAlarm(run, 1)
			elseif e.kind == "caught" then
				caught(run)
				if run.ended then
					return
				end
				-- the other guards don't get to catch you again this tick
				input.player = nil
			elseif e.kind == "rescued" and e.itemId then
				local item = run.items[e.itemId]
				if item and item.state == "floor" then
					item.x, item.z = item.homeX, item.homeZ
					event(run, {
						kind = "item",
						id = item.id,
						state = "floor",
						x = item.x,
						z = item.z,
						rescued = true,
					})
				end
			end
		end
	end

	local snaps = {}
	for _, g in run.guards do
		table.insert(snaps, GuardBrain.snapshot(g))
	end
	local payload: Types.HeistTick = {
		guards = snaps,
		alarm = run.alarm,
		alarmMax = HeistRules.alarmCap(HeistConfig, run.first),
		police = run.police,
		van = HeistRules.vanValue(vanLoaded(run)),
		time = run.elapsed,
	}
	remote(Remotes.Names.HeistTick):FireClient(run.player, payload)
end

local function begin(run: Run)
	if run.ended or run.ready then
		return
	end
	run.ready = true
	local start = Bank.Start
	teleport(run, start.x, start.z, start.x, start.z + 10)
	syncStack(run)
	run.player:SetAttribute("InHeist", true)
	local h = humanoid(run.player)
	if h then
		h.UseJumpPower = false
		h.JumpHeight = 0
		run.deathConn = h.Died:Connect(function()
			finish(run, "left")
		end)
	end
end

function Heist.start(player: Player)
	if runs[player] then
		return
	end
	local data = Data.get(player)
	local root = rootPart(player)
	local h = humanoid(player)
	if not data or not root or not h or h.Health <= 0 then
		return
	end
	local slot = freeSlot()
	if not slot then
		notice(player, "All getaway vans are busy. Try again in a moment!")
		return
	end
	slotsUsed[slot] = true
	local first = data.Heists.Done == 0
	local income = Idle.incomePerMinute(CityConfig, data.Businesses :: any)
	local k = HeistRules.heistValue(HeistConfig, income)
	local origin = Vector3.new(HeistConfig.SlotBaseX + slot * HeistConfig.SlotSpacing, 0, 0)

	local guards = {}
	for _, def in GuardsConfig.Roster do
		table.insert(guards, GuardBrain.new(def))
	end

	local run: Run = {
		id = data.Heists.LastId + 1,
		player = player,
		slot = slot,
		origin = origin,
		k = k,
		first = first,
		capacity = HeistRules.capacity(HeistConfig, data.Gear.Backpack),
		sneakers = data.Gear.Sneakers,
		alarm = 0,
		alarmClock = 0,
		elapsed = 0,
		police = nil,
		items = rollItems(k, first),
		stack = {},
		van = {},
		guards = guards,
		noises = {},
		chased = false,
		immuneUntil = 0,
		ready = false,
		ended = false,
		floor = nil,
		checkPos = nil,
		checkTime = 0,
		deathConn = nil,
	}
	runs[player] = run

	-- A plain server floor under the slot, so nobody can fall while the client builds the bank.
	local floor = Instance.new("Part")
	floor.Name = "HeistFloor_" .. player.UserId
	floor.Anchored = true
	floor.Size = Vector3.new(Bank.Width + 60, 1, Bank.Depth + 60)
	floor.Position = origin + Vector3.new(Bank.Width / 2, -0.5, Bank.Depth / 2 - 15)
	floor.Transparency = 1
	floor.Parent = workspace
	run.floor = floor

	local items: { Types.ItemView } = {}
	for _, item in run.items do
		table.insert(items, { id = item.id, kind = item.kind, x = item.x, z = item.z, value = item.value })
	end
	local guardViews = {}
	for _, def in GuardsConfig.Roster do
		table.insert(guardViews, { id = def.id, name = def.name, color = def.color })
	end
	local beginPayload: Types.HeistBegin = {
		id = run.id,
		origin = { origin.X, origin.Y, origin.Z },
		items = items,
		guards = guardViews,
		night = "Normal Night",
		first = first,
		k = k,
		capacity = run.capacity,
	}
	remote(Remotes.Names.HeistBegin):FireClient(player, beginPayload)
	-- Don't wait forever for the client: teleport anyway after the timeout.
	task.delay(HeistConfig.StartTimeout, function()
		if runs[player] == run then
			begin(run)
		end
	end)
end

local function activeRun(player: Player): Run?
	local run = runs[player]
	if run and run.ready and not run.ended then
		return run
	end
	return nil
end

local function nearVan(run: Run): boolean
	local x, z = localPos(run)
	if not x or not z then
		return false
	end
	local v = Bank.VanBack
	return (x - v.x) ^ 2 + (z - v.z) ^ 2 <= (HeistConfig.VanRange + 1) ^ 2
end

local function grab(player: Player, itemId: unknown)
	local run = activeRun(player)
	if not run or typeof(itemId) ~= "number" then
		return
	end
	local item = run.items[itemId]
	if not item or item.state ~= "floor" then
		return
	end
	local x, z = localPos(run)
	if not x or not z then
		return
	end
	if (item.x - x) ^ 2 + (item.z - z) ^ 2 > (HeistConfig.GrabRange + 1.5) ^ 2 then
		return
	end
	if not BankGeo.lineOfSight(geo, x, z, item.x, item.z) then
		return
	end
	if stackSlots(run) + item.slots > run.capacity then
		notice(player, "Too heavy! Load the van first.")
		return
	end
	item.state = "stack"
	table.insert(run.stack, item.id)
	for _, g in run.guards do
		GuardBrain.forgetItem(g, item.id)
	end
	syncStack(run)
	event(run, { kind = "item", id = item.id, state = "stack" })
end

local function throw(player: Player)
	local run = activeRun(player)
	if not run or #run.stack == 0 then
		return
	end
	local root = rootPart(player)
	local x, z = localPos(run)
	if not root or not x or not z then
		return
	end
	local look = root.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z)
	if dir.Magnitude < 0.01 then
		dir = Vector3.new(0, 0, 1)
	end
	dir = dir.Unit
	local dist = HeistConfig.ThrowDistance
	local tx, tz = x + dir.X * dist, z + dir.Z * dist
	local f = BankGeo.clearFraction(geo, x, z, tx, tz)
	local travel = math.max(0, dist * f - 1)
	local lx, lz = x + dir.X * travel, z + dir.Z * travel
	local id = table.remove(run.stack) :: number
	local item = run.items[id]
	item.x, item.z, item.state = lx, lz, "floor"
	syncStack(run)
	table.insert(run.noises, { x = lx, z = lz, radius = HeistConfig.ThrowNoise, itemId = id })
	event(
		run,
		{ kind = "thrown", id = id, fromX = x, fromZ = z, x = lx, z = lz, radius = HeistConfig.ThrowNoise }
	)
end

local function load(player: Player): boolean
	local run = activeRun(player)
	if not run or #run.stack == 0 or not nearVan(run) then
		return false
	end
	local bonus = HeistRules.alarmBonus(HeistConfig, run.alarm)
	local ids = {}
	for _, id in run.stack do
		local item = run.items[id]
		item.state = "van"
		table.insert(run.van, { id = id, value = item.value, bonus = bonus })
		table.insert(ids, id)
	end
	run.stack = {}
	syncStack(run)
	event(run, { kind = "loaded", ids = ids, bonus = bonus, van = HeistRules.vanValue(vanLoaded(run)) })
	return true
end

local function drive(player: Player)
	local run = activeRun(player)
	if not run or not nearVan(run) then
		return
	end
	if #run.stack > 0 then
		load(player)
	end
	finish(run, "drive")
end

-- Disconnect during a heist: the van's load is paid, whatever is on your back is lost.
function Heist.onLeave(player: Player)
	local run = runs[player]
	if run then
		run.stack = {}
		if run.ready then
			finish(run, "left")
		else
			cleanup(run)
		end
	end
end

function Heist.isInHeist(player: Player): boolean
	return runs[player] ~= nil
end

-- Admin helpers
function Heist.adminSetAlarm(player: Player, level: number)
	local run = activeRun(player)
	if run then
		setAlarm(run, math.clamp(math.floor(level), 0, HeistConfig.AlarmMax))
	end
end

function Heist.adminEnd(player: Player)
	local run = activeRun(player)
	if run then
		finish(run, "drive")
	end
end

function Heist.adminAbort(player: Player)
	local run = runs[player]
	if run then
		run.van = {}
		run.stack = {}
		cleanup(run)
		local root = rootPart(player)
		if root then
			root.CFrame = City.returnCFrame()
		end
		remote(Remotes.Names.HeistResult):FireClient(player, nil)
	end
end

function Heist.setup()
	local L = HeistConfig.Limits
	local allowStart = RateLimit.new(L.Start.rate, L.Start.burst)
	local allowReady = RateLimit.new(L.Ready.rate, L.Ready.burst)
	local allowGrab = RateLimit.new(L.Grab.rate, L.Grab.burst)
	local allowThrow = RateLimit.new(L.Throw.rate, L.Throw.burst)
	local allowLoad = RateLimit.new(L.Load.rate, L.Load.burst)
	local allowDrive = RateLimit.new(L.Drive.rate, L.Drive.burst)

	local function tryStart(player: Player)
		if not runs[player] and allowStart(player) then
			Heist.start(player)
		end
	end
	remote(Remotes.Names.HeistStart).OnServerEvent:Connect(tryStart)
	City.onVanTouched(tryStart)
	remote(Remotes.Names.HeistReady).OnServerEvent:Connect(function(player, id: unknown)
		local run = runs[player]
		if run and allowReady(player) and id == run.id then
			begin(run)
		end
	end)
	remote(Remotes.Names.HeistGrab).OnServerEvent:Connect(function(player, id: unknown)
		if allowGrab(player) then
			grab(player, id)
		end
	end)
	remote(Remotes.Names.HeistThrow).OnServerEvent:Connect(function(player)
		if allowThrow(player) then
			throw(player)
		end
	end)
	remote(Remotes.Names.HeistLoad).OnServerEvent:Connect(function(player)
		if allowLoad(player) then
			load(player)
		end
	end)
	remote(Remotes.Names.HeistDrive).OnServerEvent:Connect(function(player)
		if allowDrive(player) then
			drive(player)
		end
	end)

	local acc = 0
	local step = 1 / HeistConfig.TickRate
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < step then
			return
		end
		local elapsed = math.min(acc, 0.5)
		acc = 0
		for _, run in runs do
			local ok, err = pcall(tick, run, elapsed)
			if not ok then
				warn("[Heist] tick failed: " .. tostring(err))
			end
		end
	end)
end

return Heist

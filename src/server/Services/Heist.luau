--!strict
-- Runs heists (DESIGN.md §2, §7). One run per player, each in its own slot in the world.
-- The server owns everything that touches money: loot values, the stack, the van, the alarm,
-- the guards and the payout. Clients only send intents (grab item 14, throw, load, drive).
-- The bank is drawn on the client from Config/Bank; the server only has it as data (BankGeo).
-- M2: Steve and Ron, the hallway camera, locked doors and the keycard, hiding spots, the five
-- nights, gadgets and CLOSE CALL.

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
local Goals = require(Shared.Goals)
local Nights = require(Config.Nights)
local Gadgets = require(Config.Gadgets)
local CrewConfig = require(Config.Crew)
local CrewRules = require(Shared.CrewRules)
local HeistRules = require(Shared.HeistRules)
local GuardBrain = require(Shared.GuardBrain)
local SecurityCam = require(Shared.SecurityCam)
local BankGeo = require(Shared.BankGeo)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local Data = require(script.Parent.Data)
local City = require(script.Parent.City)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

type ItemState = "floor" | "stack" | "van" | "eaten" -- eaten: Frank ate the thrown hot dog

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

type Pick = { door: string, start: number, hits: number, center: number, width: number, lastTap: number }

type Run = {
	id: number,
	player: Player,
	slot: number,
	origin: Vector3,
	k: number,
	first: boolean,
	night: Nights.Night,
	card: boolean, -- waiting for GO! on the pre-heist card
	geo: BankGeo.Geo, -- this heist's bank: closed doors block sight like walls
	locked: { [string]: boolean },
	pick: Pick?,
	keycard: string, -- "none" | "desk" | "carried"
	hiding: number?, -- index into Bank.HideSpots
	room: string, -- where the player is ("Street" = outside), for the locked-door check
	lastGood: Vector3?,
	cams: { SecurityCam.Cam },
	gadget: string?,
	gadgetUsed: boolean,
	helper: string?, -- the crew member on this heist
	stars: number, -- wanted stars at the start
	boss: boolean, -- Frank's heist (DESIGN.md §5 "Bossen")
	frank: GuardBrain.Guard?,
	golden: number?, -- item id of the Golden Hot Dog

	disguiseUntil: number,
	skateUntil: number,
	introUntil: number, -- the van is still arriving: you can't move and nobody sees you
	pizzaLeft: number?,
	closeCall: boolean,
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

-- Set by Services/Economy: the block was just won from Frank (sync, turf, end scene).
Heist.onBossWon = nil :: ((player: Player) -> ())?

local baseGeo = BankGeo.new(Bank)
local runs: { [Player]: Run } = {}
local nextNight: { [Player]: string } = {} -- admin: the next heist's night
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
	run.room = BankGeo.roomAt(run.geo, x, z) or "Street"
	run.lastGood = pos
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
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
		if run.hiding or run.elapsed < run.introUntil then
			h.WalkSpeed = 0
		elseif run.elapsed < run.skateUntil then
			h.WalkSpeed = HeistConfig.BaseSpeed -- skateboard: full speed whatever you carry
		else
			h.WalkSpeed = HeistRules.speed(HeistConfig, stackSlots(run), run.sneakers)
		end
	end
end

local function disguised(run: Run): boolean
	if run.elapsed >= run.disguiseUntil then
		return false
	end
	local def = Gadgets.get("Mustache")
	return def ~= nil and stackSlots(run) <= (def.maxSlots or 0)
end

local function vanLoaded(run: Run): { HeistRules.Loaded }
	local out = {}
	for _, v in run.van do
		table.insert(out, { value = v.value, bonus = v.bonus })
	end
	return out
end

local function guardDef(id: string): GuardsConfig.GuardDef?
	for _, def in GuardsConfig.Roster do
		if def.id == id then
			return def
		end
	end
	return nil
end

local function setAlarm(run: Run, level: number)
	local capped = math.min(level, HeistRules.alarmCap(HeistConfig, run.first))
	if capped == run.alarm then
		return
	end
	run.alarm = capped
	run.alarmClock = 0
	event(run, { kind = "alarm", alarm = capped })
	-- Big Ron gets up at alarm 2
	for _, g in run.guards do
		local def = guardDef(g.id)
		if def and def.wakeAtAlarm and capped >= def.wakeAtAlarm and not g.awake then
			GuardBrain.wake(g)
			event(run, { kind = "wake", guard = g.id })
		end
	end
	if capped >= HeistConfig.AlarmMax and not run.first and not run.police then
		run.police = HeistConfig.PoliceSeconds
		event(run, { kind = "police", seconds = HeistConfig.PoliceSeconds })
	end
end

local function raiseAlarm(run: Run, steps: number)
	setAlarm(run, HeistRules.raiseAlarm(HeistConfig, run.alarm, steps, run.first))
end

-- Roll which items are where. More spots than items, so the same bank is never the same.
local function rollItems(
	k: number,
	first: boolean,
	extra: { [string]: { [string]: number } }?,
	dreamSize: string?
): { [number]: Item }
	local entries: { { room: string, size: string, kind: string? } } = {}
	local quotas: { { room: string, quota: { [string]: number } } } = {}
	for room, quota in Bank.Loot do
		table.insert(quotas, { room = room, quota = quota })
	end
	for room, quota in extra or {} do
		table.insert(quotas, { room = room, quota = quota })
	end
	for _, q in quotas do
		local room, quota = q.room, q.quota
		for size, count in quota do
			for _ = 1, count do
				local s = size
				if s == "Large" then
					s = if rng:NextNumber() < 0.5 then "Large3" else "Large4"
				end
				local entry: { room: string, size: string, kind: string? } = { room = room, size = s }
				if s == "Dream" and dreamSize then
					s = dreamSize -- Frank's night: the Golden Hot Dog, always in the vault
				elseif s == "Dream" then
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
		player:SetAttribute("Hidden", false)
		player:SetAttribute("Disguise", false)
		player:SetAttribute("Skate", false)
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
	local payout = HeistRules.payout(HeistConfig, run.k, vanLoaded(run), police, run.first, run.closeCall)
	local rep = HeistRules.rep(HeistConfig, run.chased)
	local data = Data.get(player)
	local trophies: { string } = {}
	local bossWon = false
	if data and run.id > data.Heists.LastId then
		-- the first of each dream loot in the van goes to your trophy room
		for _, v in run.van do
			local kind = run.items[v.id].kind
			local def = Loot.Kinds[kind]
			if def and def.size == "Dream" and not data.Trophies[kind] then
				data.Trophies[kind] = true
				table.insert(trophies, kind)
			end
		end
		if #trophies > 0 then
			player:SetAttribute("Trophies", Heist.trophyList(data))
		end
		-- Frank's Golden Hot Dog made it home: the block is yours
		local golden = run.golden
		if run.boss and golden and run.items[golden].state == "van" and not data.District.Owned then
			data.District.Owned = true
			data.District.At = os.time()
			bossWon = true
		end
		data.Heists.LastId = run.id
		data.Heists.Done += 1
		data.Heists.Best = math.max(data.Heists.Best, payout.total)
		data.Cash += payout.total
		data.Rep += rep
		data.Stars, data.StarsAt =
			CrewRules.addStar(CrewConfig.Wanted, data.Stars, data.StarsAt, os.time(), data.Heists.Done)
		player:SetAttribute("Stars", CrewRules.stars(CrewConfig.Wanted, data.Stars, data.StarsAt, os.time()))
		player:SetAttribute("Cash", data.Cash)
		player:SetAttribute("Rep", data.Rep)
		Data.save(player)
	end
	cleanup(run)
	if bossWon and Heist.onBossWon then
		Heist.onBossWon(player)
	end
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
		closeCall = payout.closeCall,
		night = run.night.name,
		capped = payout.capped,
		minimumAdded = payout.minimumAdded,
		total = payout.total,
		rep = rep,
		k = run.k,
		police = police,
		reason = reason,
		trophies = trophies,
		bossWon = bossWon,
	}
	remote(Remotes.Names.HeistResult):FireClient(player, result)
	local root = rootPart(player)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = City.returnCFrame(player)
	end
end

local function unhide(run: Run)
	if run.hiding then
		run.hiding = nil
		run.player:SetAttribute("Hidden", false)
		syncStack(run)
	end
end

local function cancelPick(run: Run)
	if run.pick then
		run.pick = nil
		event(run, { kind = "lockCancel" })
	end
end

local function caught(run: Run, fromHide: boolean?)
	local x, z = localPos(run)
	if not x or not z then
		return
	end
	unhide(run)
	cancelPick(run)
	-- the stack spills on the floor where you stood (inside the room you were in)
	local geo = run.geo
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
	event(run, {
		kind = "caught",
		spilled = spilled,
		immune = HeistConfig.CaughtImmunity,
		fromX = x,
		fromZ = z,
		fromHide = fromHide == true,
	})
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

-- Locked doors: you may only change rooms through a door that's open. Checked every tick
-- (at most ~4.5 studs between ticks, so nobody skips a room).
local function checkDoors(run: Run)
	local root = rootPart(run.player)
	if not root then
		return
	end
	local p = root.Position - run.origin
	local room = BankGeo.roomAt(run.geo, p.X, p.Z) or "Street"
	if room == run.room or BankGeo.canPass(run.geo, run.room, room, run.locked) then
		run.room = room
		run.lastGood = root.Position
		return
	end
	local back = run.lastGood
	if back then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(back) * root.CFrame.Rotation
		run.checkPos = nil
	end
end

local function hideSpotPoints(): { GuardBrain.Point }
	local out = {}
	for _, h in Bank.HideSpots do
		table.insert(out, { x = h.x, z = h.z })
	end
	return out
end
local HIDE_POINTS = hideSpotPoints()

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

	-- Pizza Night: after the pizza Gary patrols and Ron goes back to his chair
	local pizza = run.pizzaLeft
	if pizza then
		run.pizzaLeft = pizza - dt
		if (run.pizzaLeft :: number) <= 0 then
			run.pizzaLeft = nil
			for _, g in run.guards do
				local def = guardDef(g.id)
				if def and GuardsConfig.PizzaPosts[g.id] then
					GuardBrain.setPost(g, def.post, nil)
					if not def.post then
						GuardBrain.wake(g)
					end
				end
			end
			event(run, { kind = "pizzaOver" })
		end
	end
	-- The arrival is over: you can move
	if run.introUntil > 0 and run.elapsed >= run.introUntil then
		run.introUntil = 0
		syncStack(run)
	end
	-- Gadget timers
	if run.skateUntil > 0 and run.elapsed >= run.skateUntil then
		run.skateUntil = 0
		run.player:SetAttribute("Skate", false)
		syncStack(run)
	end
	if run.disguiseUntil > 0 and run.elapsed >= run.disguiseUntil then
		run.disguiseUntil = 0
		run.player:SetAttribute("Disguise", false)
		event(run, { kind = "gadgetOver", gadget = "Mustache" })
	end

	checkMovement(run)
	checkDoors(run)
	local px, pz = localPos(run)
	-- Hiding: stay in the spot (moving away = you came out)
	local hiding = run.hiding
	if hiding and px and pz then
		local h = Bank.HideSpots[hiding]
		if (h.x - px) ^ 2 + (h.z - pz) ^ 2 > 9 then
			unhide(run)
		end
	end
	-- Lock picking stops when you walk away from the door
	local pick = run.pick
	if pick and px and pz then
		local door = BankGeo.doorRect(run.geo, pick.door)
		if door then
			local cx, cz = (door.x1 + door.x2) / 2, (door.z1 + door.z2) / 2
			if (cx - px) ^ 2 + (cz - pz) ^ 2 > (HeistConfig.LockRange + 2) ^ 2 then
				cancelPick(run)
			end
		end
	end

	local hidden = run.elapsed < run.immuneUntil
		or run.elapsed < run.introUntil
		or run.hiding ~= nil
		or disguised(run)
	local detect = HeistRules.detectMultiplier(HeistConfig, stackSlots(run)) * (run.night.viewMul or 1)
	local geo = run.geo

	-- The hallway camera
	for _, cam in run.cams do
		if SecurityCam.step(cam, dt, geo, GuardsConfig.Camera, run.alarm, px, pz, hidden, detect) then
			event(run, { kind = "camera", cam = cam.id })
			raiseAlarm(run, 1)
		end
	end

	local input: GuardBrain.Input = {
		player = if px and pz
			then { x = px, z = pz, slots = stackSlots(run), hidden = hidden, hideSpot = run.hiding }
			else nil,
		detect = detect,
		speedMul = HeistRules.guardSpeedMultiplier(HeistConfig, run.alarm),
		noises = run.noises,
		hideSpots = HIDE_POINTS,
		waxRoom = run.night.waxRoom,
		rng = function()
			return rng:NextNumber()
		end,
	}
	run.noises = {}
	-- Frank: lift his Golden Hot Dog and he comes for you, wherever you are (unless you hide)
	local frank, golden = run.frank, run.golden
	if frank and golden and px and pz then
		local carrying = run.items[golden].state == "stack"
		if carrying and not hidden then
			if GuardBrain.hunt(frank, px, pz) then
				event(run, { kind = "frank", text = "HEY! That's MY hot dog!", hunt = true })
			end
		elseif not carrying and frank.awake then
			-- it's in the van, thrown or dropped: he gives up the hunt and goes back to his counter
			if frank.state == "Chase" then
				GuardBrain.setState(frank, "Search")
				if run.items[golden].state == "van" then
					event(run, { kind = "frank", text = "NOOO! My hot dog!" })
				end
			end
			GuardBrain.setPost(frank, frank.post, false)
		end
	end
	for _, g in run.guards do
		for _, e in GuardBrain.step(g, dt, geo, GuardsConfig, input) do
			if e.kind == "chase" then
				run.chased = true
				local gx, gz = g.x, g.z
				event(run, { kind = "spotted", guard = e.guard, x = gx, z = gz })
				raiseAlarm(run, 1)
			elseif e.kind == "caught" then
				caught(run, e.fromHide)
				if run.ended then
					return
				end
				if g == run.frank then
					event(run, { kind = "frank", text = "And STAY out!" })
				end
				-- the other guards don't get to catch you again this tick
				input.player = nil
			elseif e.kind == "rescued" and e.itemId then
				local item = run.items[e.itemId]
				if item and item.state == "floor" and g == run.frank and item.kind == "HotDog" then
					-- Frank eats thrown hot dogs on the spot
					item.state = "eaten"
					event(run, { kind = "item", id = item.id, state = "eaten", x = item.x, z = item.z })
					event(run, { kind = "frank", text = "Mmm... HOT DOG!" })
				elseif item and item.state == "floor" then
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
	local camSnaps = {}
	for _, cam in run.cams do
		table.insert(camSnaps, SecurityCam.snapshot(cam))
	end
	local payload: Types.HeistTick = {
		guards = snaps,
		cams = camSnaps,
		alarm = run.alarm,
		alarmMax = HeistRules.alarmCap(HeistConfig, run.first),
		police = run.police,
		van = HeistRules.vanValue(vanLoaded(run)),
		time = run.elapsed,
	}
	remote(Remotes.Names.HeistTick):FireClient(run.player, payload)
end

-- The crew member on this heist: the one picked on the card, else the last one (AGAIN), if they
-- are yours and free. Bosse adds slots, Mimmi lets you see guards through walls (client).
local function pickHelper(run: Run, data: any, helper: unknown?)
	local want = if typeof(helper) == "string" then helper else data.Helper
	local m = CrewRules.member(CrewConfig, want)
	local d = m and data.Crew[want]
	if not m or not d or not d.Owned or d.Task ~= "" then
		if typeof(helper) == "string" then
			data.Helper = ""
		end
		return
	end
	data.Helper = m.id
	run.helper = m.id
	run.capacity += m.extraSlots
	event(run, { kind = "helper", id = m.id, capacity = run.capacity, xray = m.xray })
end

local function begin(run: Run, gadget: unknown?, helper: unknown?)
	if run.ended or run.ready then
		return
	end
	run.ready = true
	-- The gadget: the one picked on the card, else the last one (AGAIN), if Rep allows
	local data = Data.get(run.player)
	if data and not run.first then
		local want = if typeof(gadget) == "string" then gadget else data.Gadget
		local def = Gadgets.get(want)
		if def and data.Rep >= def.rep then
			run.gadget = def.id
			data.Gadget = def.id
		else
			run.gadget = Gadgets.Default
		end
		pickHelper(run, data, helper)
	end
	run.player:SetAttribute("HeistGadget", run.gadget or "")
	-- 5 wanted stars: the alarm is already ringing a little
	local startAlarm = run.night.alarmStart or 0
	if not run.first and run.stars >= CrewConfig.Wanted.AlarmStartAt then
		startAlarm = math.max(startAlarm, CrewConfig.Wanted.AlarmStart)
	end
	if not run.first and startAlarm > 0 then
		setAlarm(run, startAlarm)
	end
	local start = Bank.Start
	run.introUntil = run.elapsed + HeistConfig.IntroSeconds
	run.alarmClock = -HeistConfig.IntroSeconds -- the alarm clock starts when you can move
	local front = Bank.Doors[1] -- you step out facing the shop's front door
	teleport(run, start.x, start.z, front.x, front.z)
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

local function rollNight(player: Player, first: boolean): Nights.Night
	local forced = nextNight[player]
	nextNight[player] = nil
	if first then
		return Nights.get(Nights.Default) :: Nights.Night
	end
	if forced then
		local n = Nights.get(forced)
		if n then
			return n
		end
	end
	return Nights.List[rng:NextInteger(1, #Nights.List)]
end

-- Frank's heist is open (and not beaten yet): 150 Rep and every place at level 5.
function Heist.bossOpen(data: any): boolean
	if data.District.Owned then
		return false
	end
	return Goals.bossOpen(CityConfig, { rep = data.Rep, levels = data.Businesses } :: any)
end

function Heist.start(player: Player, again: boolean?, boss: boolean?)
	if runs[player] then
		return
	end
	local data = Data.get(player)
	local root = rootPart(player)
	local h = humanoid(player)
	if not data or not root or not h or h.Health <= 0 then
		return
	end
	if boss and not Heist.bossOpen(data) then
		return
	end
	local slot = freeSlot()
	if not slot then
		notice(player, "All getaway vans are busy. Try again in a moment!")
		return
	end
	slotsUsed[slot] = true
	local first = data.Heists.Done == 0
	local income = CrewRules.incomePerMinute(
		CityConfig,
		CrewConfig,
		data.Businesses :: any,
		data.Crew :: any,
		data.District.Owned
	)
	local stars = if first then 0 else CrewRules.stars(CrewConfig.Wanted, data.Stars, data.StarsAt, os.time())
	local k = HeistRules.heistValue(HeistConfig, income)
	local origin = Vector3.new(HeistConfig.SlotBaseX + slot * HeistConfig.SlotSpacing, 0, 0)

	local night = if boss then Nights.Boss else rollNight(player, first)
	local guards = {}
	local guardViews = {}
	for _, def in GuardsConfig.Roster do
		if not first or table.find(GuardsConfig.FirstHeistRoster, def.id) then
			local g = GuardBrain.new(def)
			if (night.ronAwake or stars >= CrewConfig.Wanted.RonAwakeAt) and def.wakeAtAlarm then
				GuardBrain.wake(g)
			end
			local pizzaPost = if night.pizzaSeconds then GuardsConfig.PizzaPosts[def.id] else nil
			if pizzaPost then
				g.x, g.z = pizzaPost.x, pizzaPost.z
				GuardBrain.setPost(g, pizzaPost, false)
				GuardBrain.setState(g, "Eat")
			end
			table.insert(guards, g)
			table.insert(
				guardViews,
				{ id = def.id, name = def.name, color = def.color, scale = def.scale or 1 }
			)
		end
	end
	local frank: GuardBrain.Guard? = nil
	if boss then
		local def = GuardsConfig.Frank
		frank = GuardBrain.new(def)
		table.insert(guards, frank)
		table.insert(guardViews, { id = def.id, name = def.name, color = def.color, scale = def.scale or 1 })
	end
	local locked: { [string]: boolean } = {}
	local lockList: { [string]: number } = {}
	local closed = {}
	if not first then
		for id, hits in Bank.Locks do
			locked[id] = true
			lockList[id] = hits
			table.insert(closed, id)
		end
	end
	local cams = {}
	if not first then
		for _, def in GuardsConfig.Cameras do
			table.insert(cams, SecurityCam.new(def))
		end
	end
	local card = not first and (again ~= true or boss == true)
	local items = rollItems(k, first, night.extraLoot, night.dreamSize)
	local golden: number? = nil
	for id, item in items do
		if item.kind == "GoldenHotDog" then
			golden = id
		end
	end

	local run: Run = {
		id = data.Heists.LastId + 1,
		player = player,
		slot = slot,
		origin = origin,
		k = k,
		first = first,
		night = night,
		card = card,
		geo = BankGeo.withClosedDoors(baseGeo, closed),
		locked = locked,
		pick = nil,
		keycard = if first then "none" else "desk",
		hiding = nil,
		room = "Street",
		lastGood = nil,
		cams = cams,
		gadget = nil,
		gadgetUsed = false,
		helper = nil,
		stars = stars,
		boss = boss == true,
		frank = frank,
		golden = golden,
		disguiseUntil = 0,
		skateUntil = 0,
		introUntil = 0,
		pizzaLeft = night.pizzaSeconds,
		closeCall = false,
		capacity = HeistRules.capacity(HeistConfig, data.Gear.Backpack),
		sneakers = data.Gear.Sneakers,
		alarm = 0,
		alarmClock = 0,
		elapsed = 0,
		police = nil,
		items = items,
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

	local itemViews: { Types.ItemView } = {}
	for _, item in run.items do
		table.insert(
			itemViews,
			{ id = item.id, kind = item.kind, x = item.x, z = item.z, value = item.value }
		)
	end
	local gadgets = {}
	for _, def in Gadgets.List do
		table.insert(gadgets, { id = def.id, unlocked = data.Rep >= def.rep })
	end
	local helpers = {}
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id]
		if d and d.Owned then
			table.insert(helpers, { id = m.id, free = d.Task == "" })
		end
	end
	local camViews = {}
	for _, cam in cams do
		table.insert(camViews, { id = cam.id, x = cam.x, z = cam.z })
	end
	local beginPayload: Types.HeistBegin = {
		id = run.id,
		origin = { origin.X, origin.Y, origin.Z },
		items = itemViews,
		guards = guardViews,
		cams = camViews,
		night = { id = night.id, name = night.name, text = night.text },
		first = first,
		k = k,
		capacity = run.capacity,
		card = card,
		gadgets = gadgets,
		gadget = data.Gadget,
		helpers = helpers,
		helper = data.Helper,
		stars = stars,
		locks = lockList,
		keycard = run.keycard == "desk",
		pizza = night.pizzaSeconds ~= nil,
		boss = boss == true,
	}
	remote(Remotes.Names.HeistBegin):FireClient(player, beginPayload)
	-- Don't wait forever for the client: teleport anyway after the timeout.
	task.delay(if card then HeistConfig.CardTimeout else HeistConfig.StartTimeout, function()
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

local function grabKeycard(run: Run)
	if run.keycard ~= "desk" or run.hiding then
		return
	end
	local x, z = localPos(run)
	local card = Bank.Keycard
	if not x or not z or (card.x - x) ^ 2 + (card.z - z) ^ 2 > (HeistConfig.KeycardRange + 1.5) ^ 2 then
		return
	end
	if not BankGeo.lineOfSight(run.geo, x, z, card.x, card.z) then
		return
	end
	run.keycard = "carried"
	event(run, { kind = "keycard" })
end

local function grab(player: Player, itemId: unknown)
	local run = activeRun(player)
	if run and itemId == "keycard" then
		grabKeycard(run)
		return
	end
	if not run or typeof(itemId) ~= "number" or run.hiding then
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
	if not BankGeo.lineOfSight(run.geo, x, z, item.x, item.z) then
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
	if not run or #run.stack == 0 or run.hiding then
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
	local f = BankGeo.clearFraction(run.geo, x, z, tx, tz)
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
	run.closeCall = HeistRules.isCloseCall(HeistConfig, run.police)
	finish(run, "drive")
end

-- Hiding spots: HIDE in the nearest one in reach, or come out ------------------------------
local function hide(player: Player)
	local run = activeRun(player)
	if not run then
		return
	end
	if run.hiding then
		unhide(run)
		return
	end
	local x, z = localPos(run)
	if not x or not z then
		return
	end
	local best, bestD = nil, (HeistConfig.HideRange + 1.5) ^ 2
	for i, h in Bank.HideSpots do
		local d = (h.x - x) ^ 2 + (h.z - z) ^ 2
		if d <= bestD and BankGeo.lineOfSight(run.geo, x, z, h.x, h.z) then
			best, bestD = i, d
		end
	end
	if not best then
		return
	end
	cancelPick(run)
	local h = Bank.HideSpots[best]
	teleport(run, h.x, h.z, h.x + math.sin(h.yaw), h.z + math.cos(h.yaw))
	run.hiding = best
	player:SetAttribute("Hidden", true)
	syncStack(run)
	event(run, { kind = "hide", spot = best })
end

-- Locks: start picking, tap, or open the vault with the keycard -----------------------------
local function openDoor(run: Run, doorId: string, how: string)
	run.locked[doorId] = nil
	run.pick = nil
	local closed = {}
	for id in run.locked do
		table.insert(closed, id)
	end
	run.geo = BankGeo.withClosedDoors(baseGeo, closed)
	event(run, { kind = "door", door = doorId, how = how })
end

local function newZone(pick: Pick)
	pick.width = HeistRules.lockZoneWidth(HeistConfig, pick.hits)
	pick.center = HeistRules.lockZoneCenter(pick.width, rng:NextNumber())
end

local function lock(player: Player, doorId: unknown)
	local run = activeRun(player)
	if not run or typeof(doorId) ~= "string" or not run.locked[doorId] or run.hiding then
		return
	end
	local need = Bank.Locks[doorId]
	local rect = BankGeo.doorRect(run.geo, doorId)
	local x, z = localPos(run)
	if not need or not rect or not x or not z then
		return
	end
	local cx, cz = (rect.x1 + rect.x2) / 2, (rect.z1 + rect.z2) / 2
	if (cx - x) ^ 2 + (cz - z) ^ 2 > (HeistConfig.LockRange + 1.5) ^ 2 then
		return
	end
	if doorId == Bank.VaultDoor and run.keycard == "carried" then
		run.keycard = "used"
		openDoor(run, doorId, "keycard")
		return
	end
	local now = serverNow()
	local pick = run.pick
	if not pick or pick.door ~= doorId then
		local fresh: Pick = { door = doorId, start = now, hits = 0, center = 0.5, width = 0.3, lastTap = now }
		newZone(fresh)
		run.pick = fresh
		event(run, {
			kind = "lock",
			door = doorId,
			start = now,
			center = fresh.center,
			width = fresh.width,
			hits = 0,
			need = need,
		})
		return
	end
	if now - pick.lastTap < 0.12 then
		return
	end
	pick.lastTap = now
	if HeistRules.lockHit(HeistConfig, now - pick.start, pick.center, pick.width) then
		pick.hits += 1
		if pick.hits >= need then
			openDoor(run, doorId, "pick")
			return
		end
		newZone(pick)
		event(run, {
			kind = "lock",
			door = doorId,
			start = pick.start,
			center = pick.center,
			width = pick.width,
			hits = pick.hits,
			need = need,
			hit = true,
		})
	else
		table.insert(run.noises, { x = cx, z = cz, radius = HeistConfig.LockNoise })
		event(run, { kind = "lockMiss", door = doorId, x = cx, z = cz, radius = HeistConfig.LockNoise })
	end
end

-- Gadgets: one use per heist ----------------------------------------------------------------
local function useGadget(player: Player)
	local run = activeRun(player)
	if not run or run.gadgetUsed or not run.gadget then
		return
	end
	local def = Gadgets.get(run.gadget)
	local x, z = localPos(run)
	if not def or not x or not z then
		return
	end
	if def.id == "Mustache" and stackSlots(run) > (def.maxSlots or 0) then
		notice(player, string.format("Too much loot for a disguise! Carry %d or less.", def.maxSlots or 0))
		return
	end
	run.gadgetUsed = true
	if def.id == "SmokeBomb" then
		local radius = def.radius or 0
		for _, g in run.guards do
			if (g.x - x) ^ 2 + (g.z - z) ^ 2 <= radius ^ 2 then
				GuardBrain.blind(g, def.seconds)
			end
		end
		for _, cam in run.cams do
			if (cam.x - x) ^ 2 + (cam.z - z) ^ 2 <= radius ^ 2 then
				cam.blind = def.seconds
			end
		end
	elseif def.id == "Mustache" then
		run.disguiseUntil = run.elapsed + def.seconds
		player:SetAttribute("Disguise", true)
	elseif def.id == "Skateboard" then
		run.skateUntil = run.elapsed + def.seconds
		player:SetAttribute("Skate", true)
		syncStack(run)
	end
	event(run, { kind = "gadget", gadget = def.id, x = x, z = z, seconds = def.seconds, radius = def.radius })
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

-- Your trophies as "Kind,Kind" for the trophy panel (attribute Trophies).
function Heist.trophyList(data: any): string
	local list = {}
	for _, id in Loot.DreamOrder do
		if data.Trophies[id] then
			table.insert(list, id)
		end
	end
	return table.concat(list, ",")
end

function Heist.isInHeist(player: Player): boolean
	return runs[player] ~= nil
end

-- Admin helpers
function Heist.adminSetNight(player: Player, id: string): string?
	if id == "Random" then
		nextNight[player] = nil
		return "Random"
	end
	local n = Nights.get(id)
	if n then
		nextNight[player] = n.id
		return n.name
	end
	return nil
end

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
			root.CFrame = City.returnCFrame(player)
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
	local allowHide = RateLimit.new(L.Hide.rate, L.Hide.burst)
	local allowLock = RateLimit.new(L.Lock.rate, L.Lock.burst)
	local allowGadget = RateLimit.new(L.Gadget.rate, L.Gadget.burst)

	local function tryStart(player: Player, again: unknown?, boss: unknown?)
		if not runs[player] and allowStart(player) then
			Heist.start(player, again == true, boss == true)
		end
	end
	remote(Remotes.Names.HeistStart).OnServerEvent:Connect(tryStart)
	City.onVanTouched(function(player)
		tryStart(player, false)
	end)
	remote(Remotes.Names.HeistReady).OnServerEvent:Connect(
		function(player, id: unknown, gadget: unknown, helper: unknown)
			local run = runs[player]
			if run and allowReady(player) and id == run.id then
				begin(run, gadget, helper)
			end
		end
	)
	remote(Remotes.Names.HeistHide).OnServerEvent:Connect(function(player)
		if allowHide(player) then
			hide(player)
		end
	end)
	remote(Remotes.Names.HeistLock).OnServerEvent:Connect(function(player, doorId: unknown)
		if allowLock(player) then
			lock(player, doorId)
		end
	end)
	remote(Remotes.Names.HeistGadget).OnServerEvent:Connect(function(player)
		if allowGadget(player) then
			useGadget(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		nextNight[player] = nil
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

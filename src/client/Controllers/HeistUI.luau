--!strict
-- Two heist screens that aren't the HUD itself:
--   * the lock bar (DESIGN.md §2 "Lås"): a marker slides back and forth, tap when it's green.
--     The marker uses the same formula and server clock as the server, so what you see is what
--     the server checks.
--   * the pre-heist card (DESIGN.md §6 "Före kuppen"): tonight's night, pick a gadget, GO!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local HeistConfig = require(Shared.Config.Heist)
local Gadgets = require(Shared.Config.Gadgets)
local HeistRules = require(Shared.HeistRules)
local CrewConfig = require(Shared.Config.Crew)
local CrewRules = require(Shared.CrewRules)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)

local HeistUI = {}

export type LockState = {
	door: string,
	start: number,
	center: number,
	width: number,
	hits: number,
	need: number,
}

export type LockBar = {
	show: (state: LockState) -> (),
	hide: () -> (),
	shake: () -> (),
	visible: () -> boolean,
}

-- The lock bar sits above the bottom centre of the screen, clear of both thumbs.
function HeistUI.lockBar(parent: Instance, onTap: () -> ()): LockBar
	local frame = UI.new("TextButton", {
		Name = "LockBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(440, 96),
		BackgroundColor3 = Color3.fromRGB(25, 22, 30),
		BackgroundTransparency = 0.15,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		Parent = parent,
	}, { UI.corner(18), UI.stroke(Color3.fromRGB(255, 210, 80), 3) })
	UI.scaleObject(frame)
	local title = UI.bigText({
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 26),
		Text = "PICK THE LOCK",
		TextColor3 = Color3.fromRGB(255, 220, 90),
		Parent = frame,
	})
	local track = UI.new("Frame", {
		Position = UDim2.fromOffset(20, 40),
		Size = UDim2.new(1, -40, 0, 34),
		BackgroundColor3 = Color3.fromRGB(70, 60, 70),
		Parent = frame,
	}, { UI.corner(10) })
	local zone = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = Color3.fromRGB(90, 230, 100),
		Parent = track,
	}, { UI.corner(8) })
	local marker = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(0, 10, 1, 14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
		Parent = track,
	}, { UI.corner(4), UI.stroke(Color3.fromRGB(20, 20, 25), 2) })
	local pips = UI.label({
		Position = UDim2.new(0, 20, 1, -22),
		Size = UDim2.new(1, -40, 0, 18),
		Text = "",
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	frame.Activated:Connect(onTap)

	local state: LockState? = nil
	local conn: RBXScriptConnection? = nil
	local bar: LockBar
	bar = {
		show = function(s: LockState)
			state = s
			zone.Size = UDim2.fromScale(s.width, 1)
			zone.Position = UDim2.fromScale(s.center, 0)
			local dots = {}
			for i = 1, s.need do
				table.insert(dots, if i <= s.hits then "🟢" else "⚪")
			end
			pips.Text = table.concat(dots, " ")
			title.Text = if s.door == "HallVault" then "CRACK THE VAULT" else "PICK THE LOCK"
			if not frame.Visible then
				frame.Visible = true
				UI.bump(frame, 0.1)
			end
			if not conn then
				conn = RunService.RenderStepped:Connect(function()
					local cur = state
					if not cur then
						return
					end
					local elapsed = workspace:GetServerTimeNow() - cur.start
					marker.Position = UDim2.fromScale(HeistRules.lockMarker(HeistConfig, elapsed), 0.5)
				end)
			end
		end,
		hide = function()
			state = nil
			frame.Visible = false
			if conn then
				conn:Disconnect()
				conn = nil
			end
		end,
		shake = function()
			local base = UDim2.new(0.5, 0, 1, -40)
			task.spawn(function()
				for i = 1, 6 do
					frame.Position = base + UDim2.fromOffset(if i % 2 == 0 then 8 else -8, 0)
					task.wait(0.03)
				end
				frame.Position = base
			end)
			zone.BackgroundColor3 = Color3.fromRGB(255, 80, 70)
			task.delay(0.25, function()
				zone.BackgroundColor3 = Color3.fromRGB(90, 230, 100)
			end)
		end,
		visible = function()
			return frame.Visible
		end,
	}
	return bar
end

export type CardData = {
	night: { id: string, name: string, text: string },
	gadgets: { { id: string, unlocked: boolean } },
	gadget: string,
	helpers: { { id: string, free: boolean } },
	helper: string,
	stars: number,
}

export type Card = {
	open: (data: CardData, onGo: (gadget: string, helper: string) -> ()) -> (),
	close: () -> (),
}

-- The pre-heist card: big night name, one line about it, three gadget tiles, GO!
function HeistUI.card(): Card
	local player = Players.LocalPlayer
	local gui = UI.new("ScreenGui", {
		Name = "HeistCard",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 9,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local frame = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, 450),
		BackgroundColor3 = Color3.fromRGB(35, 28, 50),
		Parent = gui,
	}, { UI.corner(24), UI.stroke(Color3.fromRGB(255, 190, 60), 4) })
	UI.scaleObject(frame, UI.PANEL_SCALE * 1.05)
	UI.label({
		Position = UDim2.fromOffset(20, 10),
		Size = UDim2.new(1, -40, 0, 22),
		Text = "TONIGHT AT THE PAWN SHOP",
		TextColor3 = Color3.fromRGB(200, 190, 230),
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	local nightName = UI.bigText({
		Position = UDim2.fromOffset(20, 34),
		Size = UDim2.new(1, -40, 0, 50),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 210, 70),
		Parent = frame,
	}, Color3.fromRGB(80, 40, 10), 3)
	local nightText = UI.label({
		Position = UDim2.fromOffset(20, 86),
		Size = UDim2.new(1, -40, 0, 26),
		Text = "",
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	UI.label({
		Position = UDim2.fromOffset(20, 118),
		Size = UDim2.new(1, -40, 0, 20),
		Text = "PICK A GADGET",
		TextColor3 = Color3.fromRGB(200, 190, 230),
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	local tiles = UI.new("Frame", {
		Position = UDim2.fromOffset(20, 142),
		Size = UDim2.new(1, -40, 0, 104),
		BackgroundTransparency = 1,
		Parent = frame,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local starsLabel = UI.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 10),
		Size = UDim2.fromOffset(200, 22),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(255, 120, 110),
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	UI.label({
		Position = UDim2.fromOffset(20, 252),
		Size = UDim2.new(1, -40, 0, 20),
		Text = "BRING A HELPER",
		TextColor3 = Color3.fromRGB(200, 190, 230),
		Font = Enum.Font.FredokaOne,
		Parent = frame,
	})
	local helperRow = UI.new("Frame", {
		Position = UDim2.fromOffset(20, 276),
		Size = UDim2.new(1, -40, 0, 74),
		BackgroundTransparency = 1,
		Parent = frame,
	}, {
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local go = Panel.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(260, 70),
		Parent = frame,
	}, Color3.fromRGB(90, 220, 90), Color3.fromRGB(20, 90, 20), "GO!")

	local chosen = Gadgets.Default
	local chosenHelper = ""
	local goHandler: ((gadget: string, helper: string) -> ())? = nil
	local tileButtons: { [string]: TextButton } = {}
	local helperButtons: { [string]: TextButton } = {}

	local function paint()
		for id, b in tileButtons do
			local stroke = b:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if id == chosen
					then Color3.fromRGB(255, 220, 60)
					else Color3.fromRGB(20, 20, 25)
				stroke.Thickness = if id == chosen then 5 else 2
			end
		end
		for id, b in helperButtons do
			local stroke = b:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if id == chosenHelper
					then Color3.fromRGB(255, 220, 60)
					else Color3.fromRGB(20, 20, 25)
				stroke.Thickness = if id == chosenHelper then 5 else 2
			end
		end
	end

	-- One tile per crew member you own (+ "Nobody"). Busy ones (on a job, running a place) are grey.
	local function helperTiles(data: CardData)
		for _, b in helperButtons do
			b:Destroy()
		end
		table.clear(helperButtons)
		chosenHelper = ""
		local list: { { id: string, free: boolean } } = { { id = "", free = true } }
		for _, h in data.helpers do
			table.insert(list, h)
			if h.free and h.id == data.helper then
				chosenHelper = h.id
			end
		end
		for i, h in list do
			local m = if h.id ~= "" then CrewRules.member(CrewConfig, h.id) else nil
			local color = if m then UI.rgb(m.color) else Color3.fromRGB(235, 230, 245)
			local b = UI.new("TextButton", {
				LayoutOrder = i,
				Size = UDim2.fromOffset(if m then 200 else 120, 74),
				BackgroundColor3 = if h.free
					then color:Lerp(Color3.new(1, 1, 1), 0.55)
					else Color3.fromRGB(110, 105, 120),
				AutoButtonColor = h.free,
				Text = "",
				Parent = helperRow,
			}, { UI.corner(14), UI.stroke(Color3.fromRGB(20, 20, 25), 2) })
			UI.label({
				Position = UDim2.fromOffset(6, 4),
				Size = UDim2.new(1, -12, 0, 30),
				Text = if m then m.icon .. "  " .. m.name else "🙅  Nobody",
				TextColor3 = Color3.fromRGB(50, 35, 30),
				Font = Enum.Font.FredokaOne,
				Parent = b,
			})
			UI.label({
				Position = UDim2.fromOffset(8, 34),
				Size = UDim2.new(1, -16, 1, -38),
				Text = if not m then "Go alone" elseif h.free then m.heistText else "Busy right now",
				TextColor3 = if h.free then Color3.fromRGB(80, 60, 55) else Color3.new(1, 1, 1),
				TextWrapped = true,
				Font = Enum.Font.FredokaOne,
				Parent = b,
			})
			b.Activated:Connect(function()
				if h.free then
					chosenHelper = h.id
					Sound.play("Click")
					paint()
				else
					Sound.play("Denied")
				end
			end)
			helperButtons[h.id] = b
		end
	end

	go.Activated:Connect(function()
		local h = goHandler
		goHandler = nil
		gui.Enabled = false
		Sound.play("Click")
		if h then
			h(chosen, chosenHelper)
		end
	end)

	local card: Card
	card = {
		open = function(data: CardData, onGo: (gadget: string, helper: string) -> ())
			nightName.Text = data.night.name
			nightText.Text = data.night.text
			local stars = data.stars or 0
			starsLabel.Text = if stars > 0
				then "WANTED " .. string.rep("★", stars) .. string.rep("☆", CrewConfig.Wanted.Max - stars)
				else ""
			if stars >= CrewConfig.Wanted.AlarmStartAt then
				nightText.Text ..= "  🚨 Alarm starts at 1!"
			elseif stars >= CrewConfig.Wanted.RonAwakeAt then
				nightText.Text ..= "  👀 Big Ron is awake!"
			end
			helperTiles(data)
			for _, b in tileButtons do
				b:Destroy()
			end
			table.clear(tileButtons)
			chosen = Gadgets.Default
			for i, g in data.gadgets do
				local def = Gadgets.get(g.id)
				if def then
					if g.unlocked and g.id == data.gadget then
						chosen = g.id
					end
					local b = UI.new("TextButton", {
						LayoutOrder = i,
						Size = UDim2.fromOffset(176, 104),
						BackgroundColor3 = if g.unlocked
							then Color3.fromRGB(255, 248, 230)
							else Color3.fromRGB(110, 105, 120),
						AutoButtonColor = g.unlocked,
						Text = "",
						Parent = tiles,
					}, { UI.corner(14), UI.stroke(Color3.fromRGB(20, 20, 25), 2) })
					UI.label({
						Position = UDim2.fromOffset(6, 4),
						Size = UDim2.new(1, -12, 0, 34),
						Text = def.icon .. "  " .. def.name,
						TextColor3 = Color3.fromRGB(60, 40, 30),
						Font = Enum.Font.FredokaOne,
						Parent = b,
					})
					UI.label({
						Position = UDim2.fromOffset(8, 40),
						Size = UDim2.new(1, -16, 1, -46),
						Text = if g.unlocked then def.text else string.format("🔒 %d Rep", def.rep),
						TextColor3 = if g.unlocked then Color3.fromRGB(90, 70, 60) else Color3.new(1, 1, 1),
						TextWrapped = true,
						Font = Enum.Font.FredokaOne,
						Parent = b,
					})
					b.Activated:Connect(function()
						if g.unlocked then
							chosen = g.id
							Sound.play("Click")
							paint()
						else
							Sound.play("Denied")
						end
					end)
					tileButtons[g.id] = b
				end
			end
			paint()
			goHandler = onGo
			gui.Enabled = true
			UI.bump(frame, 0.08)
		end,
		close = function()
			goHandler = nil
			gui.Enabled = false
		end,
	}
	return card
end

return HeistUI

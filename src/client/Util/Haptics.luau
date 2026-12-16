--!strict
-- Short vibrations on devices that support them (DESIGN.md §6 "Utan ljud": detection, lock hits,
-- police). Tries the newer HapticEffect instance first, then the gamepad/phone motor. Never
-- errors: on devices without vibration nothing happens.

local HapticService = game:GetService("HapticService")

local Haptics = {}

export type Strength = "light" | "medium" | "heavy"

local EFFECT: { [Strength]: string } = {
	light = "UIClick",
	medium = "UINotification",
	heavy = "GameplayCollision",
}
local MOTOR: { [Strength]: number } = { light = 0.25, medium = 0.55, heavy = 1 }
local LENGTH: { [Strength]: number } = { light = 0.05, medium = 0.12, heavy = 0.25 }

local effectsWork: boolean? = nil

local function tryEffect(strength: Strength): boolean
	if effectsWork == false then
		return false
	end
	local ok = pcall(function()
		local effect = (Instance.new :: any)("HapticEffect")
		effect.Type = (Enum :: any).HapticEffectType[EFFECT[strength]]
		effect.Parent = workspace
		effect:Play()
		task.delay(1, function()
			effect:Destroy()
		end)
	end)
	effectsWork = ok
	return ok
end

function Haptics.pulse(strength: Strength)
	if tryEffect(strength) then
		return
	end
	pcall(function()
		for _, input in { Enum.UserInputType.Gamepad1, Enum.UserInputType.Touch } do
			if HapticService:IsVibrationSupported(input) then
				HapticService:SetMotor(input, Enum.VibrationMotor.Small, MOTOR[strength])
				task.delay(LENGTH[strength], function()
					pcall(function()
						HapticService:SetMotor(input, Enum.VibrationMotor.Small, 0)
					end)
				end)
				return
			end
		end
	end)
end

return Haptics

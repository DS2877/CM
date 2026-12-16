--!strict
-- The hallway security camera (DESIGN.md §2 "Pantbanken"): it sweeps back and forth, and if you
-- stand in its light for SeeTime seconds the alarm goes up by 1, at most once per Cooldown.
-- From alarm FastAtAlarm it sweeps faster. Walls block it like a guard's eyes.
-- Pure module: geometry (BankGeo) and Config/Guards are passed in.

local BankGeo = if script then require(script.Parent.BankGeo) else (require :: any)("./BankGeo")

export type Cam = {
	id: string,
	x: number,
	z: number,
	baseYaw: number,
	sweep: number, -- radians to each side
	phase: number, -- 0..1 through one sweep there and back
	yaw: number,
	meter: number, -- 0..1, alarm when full
	cooldown: number,
	blind: number,
}

local SecurityCam = {}

function SecurityCam.new(def: any): Cam
	return {
		id = def.id,
		x = def.x,
		z = def.z,
		baseYaw = def.yaw,
		sweep = math.rad(def.sweep),
		phase = 0,
		yaw = def.yaw - math.rad(def.sweep),
		meter = 0,
		cooldown = 0,
		blind = 0,
	}
end

-- -1 .. 1 .. -1 over one period (a triangle wave, so it pauses nowhere and reads clearly)
local function wave(phase: number): number
	local p = phase % 1
	return if p < 0.5 then -1 + 4 * p else 3 - 4 * p
end

function SecurityCam.canSee(cam: Cam, geo: any, cfg: any, px: number, pz: number, detect: number): boolean
	if cam.blind > 0 then
		return false
	end
	local dx, dz = px - cam.x, pz - cam.z
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > cfg.ViewRange * detect then
		return false
	end
	local d = (math.atan2(dx, dz) - cam.yaw) % (2 * math.pi)
	if d > math.pi then
		d -= 2 * math.pi
	end
	if math.abs(d) > math.rad(cfg.ViewAngle) / 2 then
		return false
	end
	return BankGeo.lineOfSight(geo, cam.x, cam.z, px, pz)
end

-- One tick. player = nil or hidden: nobody to see. Returns true when the alarm should go up.
function SecurityCam.step(
	cam: Cam,
	dt: number,
	geo: any,
	cfg: any,
	alarm: number,
	px: number?,
	pz: number?,
	hidden: boolean,
	detect: number
): boolean
	local period = if alarm >= cfg.FastAtAlarm then cfg.FastPeriod else cfg.Period
	cam.phase = (cam.phase + dt / period) % 1
	cam.yaw = cam.baseYaw + wave(cam.phase) * cam.sweep
	cam.cooldown = math.max(0, cam.cooldown - dt)
	cam.blind = math.max(0, cam.blind - dt)
	local sees = px ~= nil and pz ~= nil and not hidden and SecurityCam.canSee(cam, geo, cfg, px, pz, detect)
	if sees then
		cam.meter = math.min(1, cam.meter + dt / cfg.SeeTime)
		if cam.meter >= 1 and cam.cooldown <= 0 then
			cam.meter = 0
			cam.cooldown = cfg.Cooldown
			return true
		end
	else
		cam.meter = math.max(0, cam.meter - cfg.Decay * dt)
	end
	return false
end

-- { id, yaw, meter, cooling (0/1), blind (0/1) } for clients
function SecurityCam.snapshot(cam: Cam): { any }
	return {
		cam.id,
		math.floor(cam.yaw * 100 + 0.5) / 100,
		math.floor(cam.meter * 100 + 0.5) / 100,
		if cam.cooldown > 0 then 1 else 0,
		if cam.blind > 0 then 1 else 0,
	}
end

return SecurityCam

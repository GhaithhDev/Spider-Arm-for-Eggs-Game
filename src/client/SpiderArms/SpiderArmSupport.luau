--!strict
--[[
	SpiderArmSupport

	Whether a character's arms are holding its body up. They are while enough
	of them (SUPPORT_FRACTION) grip a floor no more than SUPPORT_DROP studs
	below its feet: the ground it walks over, or a cliff top across a gap.
	A wall doesn't hold the body up (letting go of a climb drops it), ground
	far below doesn't either (stilts would look wrong), and nothing at all
	means it falls. While it climbs, the claws on the wall do hold it.
	Losing support only counts after SUPPORT_GRACE seconds, so the arms
	taking turns never drops the body mid-stride.

	Supported bodies hang from their arms (SpiderArmBodyPose), are lifted
	(SpiderArmLift) and are carried over gaps (SpiderClimbBridge); unsupported
	ones walk on their legs like any other character.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Modules
local Types = require(script.Parent.SpiderArmTypes)

local SpiderArmSupport = {}

-- Whether `rig`'s body is climbing: the local player's from its own
-- client-only flag (immediate), everyone else's from the server's.
function SpiderArmSupport.IsClimbing(rig: Types.Rig): boolean
	local attribute = if rig.IsLocal then SpiderClimbConfig.LOCAL_CLIMBING_ATTRIBUTE else SpiderClimbConfig.CLIMBING_ATTRIBUTE
	return rig.Character:GetAttribute(attribute) == true
end

-- Height of the body's feet (where they'd stand). The local body's lift is
-- in its own HipHeight; another player's lift happened on their client, so
-- their root is BODY_LIFT higher than their (server) HipHeight says while
-- their arms hold them up.
function SpiderArmSupport.FeetHeight(rig: Types.Rig): number
	local feet = rig.Root.Position.Y - rig.Humanoid.HipHeight - rig.Root.Size.Y / 2
	if not rig.IsLocal and rig.Supported and rig.Humanoid.RigType == Enum.HumanoidRigType.R15 then
		feet -= SpiderArmsConfig.BODY_LIFT
	end
	return feet
end

-- How many arms grip something that holds the body up.
local function Holding(rig: Types.Rig): number
	local climbing = SpiderArmSupport.IsClimbing(rig)
	local feetY = SpiderArmSupport.FeetHeight(rig)
	local holding = 0
	for _, arm in rig.Arms do
		local desire = arm.Desire
		if not desire.Free then
			local floor = desire.Normal.Y >= SpiderArmsConfig.MIN_GROUND_NORMAL_Y
				and desire.Position.Y >= feetY - SpiderArmsConfig.SUPPORT_DROP
			if climbing or floor then
				holding += 1
			end
		end
	end
	return holding
end

-- Updates `rig.Supported` for this frame (after the gait has run).
function SpiderArmSupport.Update(rig: Types.Rig, now: number)
	local required = math.max(1, math.ceil(#rig.Arms * SpiderArmsConfig.SUPPORT_FRACTION))
	if Holding(rig) >= required then
		rig.Supported = true
		rig.UnsupportedSince = nil
		return
	end
	if not rig.Supported then
		return
	end
	local since = rig.UnsupportedSince or now
	rig.UnsupportedSince = since
	if now - since >= SpiderArmsConfig.SUPPORT_GRACE then
		rig.Supported = false
		rig.UnsupportedSince = nil
	end
end

return SpiderArmSupport

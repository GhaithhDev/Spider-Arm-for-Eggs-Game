--!strict
--[[
	SpiderArmLift

	Lifts the local player's body onto its arms while they hold it up, and
	sets it back down onto its legs when they don't: BODY_LIFT studs are
	added to the Humanoid's HipHeight while SpiderArmBodyPose is active
	(supported, and nothing else owns the body), eased in and out at
	LIFT_RATE studs/s. Done on the owner's client, which simulates its own
	character, so everyone sees the result through its replicated position;
	the server's HipHeight stays the body's own.

	Anything else that sets HipHeight (a mount on the server) becomes the new
	base: the lift is measured from it and never stacks on top of it.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmBodyPose = require(script.Parent.SpiderArmBodyPose)
local Types = require(script.Parent.SpiderArmTypes)

local SpiderArmLift = {}

-- The Humanoid being lifted, how much lift it has, and the HipHeight last
-- written to it (to spot anyone else changing it).
local lifted: Humanoid? = nil
local applied = 0
local written: number? = nil

-- Eases the local body's lift toward where it should be for this frame.
-- `rig` is the local player's rig (nil when they have no arms).
function SpiderArmLift.Update(rig: Types.Rig?, dt: number)
	local humanoid = rig and rig.Humanoid
	if not rig or humanoid ~= lifted then
		-- Take the lift off whatever body had it before forgetting it, so it
		-- can't be added twice when the rig comes back.
		local previous = lifted
		if previous and previous.Parent and applied > 0 and written and math.abs(previous.HipHeight - written) < 1e-3 then
			previous.HipHeight -= applied
		end
		lifted, applied, written = humanoid, 0, nil
	end
	if not rig or not humanoid then
		return
	end
	if written and math.abs(humanoid.HipHeight - written) > 1e-3 then
		applied = 0 -- someone else set HipHeight: that's the body's height now
	end
	local want = if SpiderArmBodyPose.IsActive(rig) then SpiderArmsConfig.BODY_LIFT else 0
	if applied == want then
		return
	end
	local base = humanoid.HipHeight - applied
	local step = SpiderArmsConfig.LIFT_RATE * dt
	applied = if want > applied then math.min(applied + step, want) else math.max(applied - step, want)
	humanoid.HipHeight = base + applied
	written = humanoid.HipHeight
end

return SpiderArmLift

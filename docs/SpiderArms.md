# Spider Arms: Research & Implementation Notes

Context for building the spider-arm system in this project (a "Steal an Egg" template being turned into a
Spider Arm game). Gathered from research into how procedural spider/tentacle arms are made in Roblox and
other engines.

## Status (2026-12-01)

Built (phases 0-1): the arm models and walking/dangling arms, 2 to 8 per player.
- **Models:** `RobloxDev/Art/SpiderArm/sa_arm_parts.py` (headless Blender) builds Segment, Socket,
  Claw cup, Prong and back Hub on one palette texture (`SA_Palette`, a slot per colour, so a skin is
  another palette). Uploaded to the group as Model 139559161018761 and Decal 108394694460945 (texture
  `rbxassetid://108053833214571`). Templates: `ReplicatedStorage.Shared.Assets.SpiderArms.Default`.
- **Code:** `src/client/SpiderArms/` (controller, rig, curve, gait, surface raycasts, landing
  feedback, `Modes/` walk + dangle), `src/shared/Configs/SpiderArmsConfig.luau` (every tunable),
  `src/server/SpiderArms/SpiderArmsService.luau` (sets the `SpiderArmCount` player attribute; admin
  `SetArms` row sets it for testing). Rig = Bezier from socket to claw, segments every
  `SEGMENT_SPACING` studs; gait = planted claws trail behind, then swing ahead past the resting spot.
- **Climbing** (hold Space / the mobile jump button on any visible, collidable surface, 4 directions,
  no stamina), bridging gaps on the arms, body carried by the arms: `src/client/SpiderClimb/`, arm
  `Modes/` climb. Tested on PC, mobile (device simulator) and from a second player's view.
- **Training station (2026-12-02):** the Speed stat is now **Strength** (saved data migrated in
  `src/server/Data/Migrations.lua`) and the treadmill is the training station:
  - Server: `src/server/Training/` (lock/ring + circle transition, hits every `HIT_INTERVAL`, x2 tap
    boost doubles the punch rate, cash upgrades), `src/server/Strength/` (`WalkSpeedService`, and
    `StrengthMilestonesService`: arms 3-8 and "steal N at once" from `StrengthMilestonesConfig`).
  - Client: `src/client/Training/` (booth on every owned plot, recoloured per level; owner's sign and
    ring; hit feedback), `Modes/SpiderArmTrainMode` (arms punch targets via `Desire.Direct`), HUD
    STOP button and the Next Stage / Nth Arm bars.
  - Studio: `Assets.BaseModels.TrainingStation` (parts with `ColorRole` attributes, `Root.Stand`,
    `Targets.*.Face`), `StationRangeRing`, `UpgradeStationSign`, `VFX.StationHitBurst`, `SFX.Punch`,
    `HUD.StopTraining`, `HUD.StrengthBars`, `StarterGui.CircleTransition`; plot markers renamed to
    `StationCFrame` / `UpgradeStationSignCFrame`.
- **Next:** carried eggs held in the claws, arm skins.

The sections below are the original research and plan.

Reference game look (from a screenshot of a similar game): purple, bendy tentacle arms come out of the
character's back. There are purchasable arm skins ("Plushy Arms", "Electric Arms"), an arm-count
progression ("3rd Arm: 100 / 10K"), and stage unlocks like "Steal 2 eggs at once".

---

## The two layers

A spider-arm system is two separate problems. Keep them in separate modules.

1. **Solver.** It bends one arm so its tip reaches a given world point. This part is dumb.
2. **Target picker.** It decides where each arm's tip should be (the "brain"), using raycasts, stepping
   rules and gait. This is what makes 8 arms look smart.

---

## Layer 1: Rig + solver

### Rig options
- **Skinned mesh with a chain of Bones.** Best for smooth, bendy, tentacle-style arms (matches the reference look).
- **Chain of segment parts joined with Motor6Ds.** Best for mechanical, segmented arms.

### Solver options
| Option | Use when | Notes |
|---|---|---|
| `IKControl` (built in) | 2-3 segment arms | Works with Humanoid/AnimationController + Animator, supports Bones and parts. Set `ChainRoot` = first bone, `EndEffector` = last, move `Target`. `Pole` controls the bend direction. DevForum reports long chains collapsing (e.g. 3 IKControls on one chain) and skinned meshes twisting, so don't rely on it for long tentacles. |
| Custom FABRIK / CCD | 4+ segments, need full control | What most community spider projects use. |
| **Cubic Bezier, no IK** (recommended for bendy arms) | Tentacle look | Draw a curve from shoulder to tip. P1 = shoulder + shoulder forward * k, P2 = tip + tipNormal * k. Place bones/segments evenly along it. Cheap, always smooth, never flips. |

**Recommendation for this game:** a Bezier-driven bone chain for the tentacle arms. Skins (Plushy, Electric)
then become mesh/texture/effect swaps on the same rig.

---

## Layer 2: Picking a target for each arm

Every arm runs the same small state machine on its own.

1. **Rest anchor in body space.** Each arm has a fixed `offset` relative to the HumanoidRootPart, fanned out
   around the back. Compute `home = HRP.CFrame * offset` every frame.
2. **Raycast from home to find a surface.** Cast relative to the body's axes, not world down. March several
   rays: start outward, angle progressively further down, then slightly back toward the body so the arm can
   reach over ledges. The first hit within `reach` is the ideal grip point.
3. **Predict ahead.** `ideal = hit.Position + velocity * ~0.15`. Without this the arms always lag behind.
4. **Planted arms stay planted in world space.** This is the most important rule. An arm only steps when
   one of these is true:
   - the planted point is more than `stepDistance` from the ideal point,
   - the planted point is beyond `reach`,
   - the surface under the planted point is gone (re-raycast it).
5. **Gait control.** Never lift all arms at once.
   - Split the arms into 2 alternating groups,
   - OR only let an arm lift if its neighbours are planted,
   - AND cap how many arms can be mid-step at once.
6. **The step.** Lerp from old to new over 0.1-0.2 s, lifting along the surface normal by
   `sin(t*pi) * liftHeight` so the tip arcs instead of sliding.

### Special cases
- **Climbing up/down.** Raycast forward from the body. On a wall hit, blend the body's up-vector toward the
  wall normal. Since the arm rays are cast along the body's axes, they automatically start landing on the
  wall once the body tilts. With no hit, ease back to world-up.
- **Surrounded by walls.** Cast outward from each shoulder in that arm's fan direction, not only downward,
  so each arm grabs the nearest wall on its side. Use 3-5 rays per arm and pick the hit closest to the
  arm's ideal direction. Reject a candidate if it's within X studs of another arm's plant (stops two arms
  picking the same spot).
- **Nothing in reach (jumping, falling, open space).** Use a free/dangle state: float near `home` with
  noise-based sway. The same state is used for idle and for distant players.

### Sketch (per arm, per frame)
```lua
-- arm = {offset, planted, stepping, t, from, to, normal, group, reach, target}
local function findIdeal(hrp, arm, vel, params)
	local home = hrp.CFrame * arm.offset
	local up = hrp.CFrame.UpVector
	local outward = (home.Position - hrp.Position).Unit
	for i = 0, 4 do -- outward -> down -> slightly back toward body
		local a = i / 4
		local dir = (outward * (1 - a) - up * (0.5 + a) - outward * a * 0.3).Unit
		local hit = workspace:Raycast(home.Position, dir * arm.reach, params)
		if hit then
			return hit.Position + vel * 0.15, hit.Normal
		end
	end
	return nil -- free / dangle state
end

local function update(hrp, arms, dt, params, currentGroup)
	local vel = hrp.AssemblyLinearVelocity
	local stepping = 0
	for _, a in arms do if a.stepping then stepping += 1 end end

	for _, arm in arms do
		if arm.stepping then
			arm.t = math.min(arm.t + dt / 0.15, 1)
			arm.target.Position = arm.from:Lerp(arm.to, arm.t)
				+ arm.normal * math.sin(arm.t * math.pi) * 1.5
			if arm.t >= 1 then arm.stepping = false; arm.planted = arm.to end
		else
			local ideal, normal = findIdeal(hrp, arm, vel, params)
			local tooFar = ideal and (not arm.planted or (arm.planted - ideal).Magnitude > 3)
			if tooFar and arm.group == currentGroup and stepping < 4 then
				arm.stepping, arm.t = true, 0
				arm.from = arm.planted or arm.target.Position
				arm.to, arm.normal = ideal, normal
			elseif not ideal then
				arm.planted = nil -- sway near home
			end
		end
	end
end
```

---

## Networking & performance (fits this codebase's server-authoritative style)

- **Arms are cosmetic, so they run 100% on the client, for every character.** Each client builds every
  player's arms from that player's replicated HRP. Clients don't have to match exactly.
- **The server only owns gameplay.** It tracks arm count / skin / "steal N eggs at once" in player data,
  and does the range check when stealing. The arms just visualise it. The server should never raycast
  for arm placement.
- **Budget.** 8 arms x 5 rays x 20 players = 800 raycasts per frame. Mitigations:
  - re-raycast planted arms only every 2-3 frames,
  - skip arms that are mid-step,
  - exclude all characters in `RaycastParams`,
  - LOD: distant players get sway only, no raycasts or IK.

---

## Where it plugs into this project

- `src/server/Eggs/CarryEggsService.luau` + `src/shared/Configs/EggCarryConfig.luau`: carry capacity is
  currently `EggCarryConfig.Capacity = 1`, with eggs laid out in a grid in front of the player
  (`SlotCFrame`). With arms, capacity could come from arm count / stage ("Steal 2 at once"), and the
  client could visually attach each carried egg to an arm tip instead of the grid slot. Keep the
  server-side weld/ownership logic as-is.
- Suggested new modules (follow the existing Controller/Service/Config naming):
  - `src/client/SpiderArms/SpiderArmsController.luau`: per-character rigs, the update loop, LOD.
  - `src/client/SpiderArms/ArmSolver.luau`: Bezier/FABRIK chain placement.
  - `src/client/SpiderArms/ArmTargeting.luau`: rest anchors, raycasts, stepping, gait, dangle state.
  - `src/shared/Configs/SpiderArmsConfig.luau`: arm offsets, reach, step distance, lift height,
    step time, gait groups, skins.
  - Server: arm count / skin in `src/server/Data/Template.lua`, exposed via player data or attributes.

---

## Sources
- DevForum: Procedurally Animated Spider: https://devforum.roblox.com/t/procedurally-animated-spider/1214067
- DevForum: Spider mod with legs that land with raycast: https://devforum.roblox.com/t/spider-mod-with-legs-that-lands-with-raycast-like-inverse-kinematic/3185385
- DevForum: Spider Mech with Procedural Animation (IKControl + raycast code): https://devforum.roblox.com/t/feedback-on-spider-mech-with-procedural-animation/3280791
- DevForum: IKControl beta thread (Bones/skinned mesh support): https://devforum.roblox.com/t/inverse-kinematics-control-instance-for-animation-is-now-in-beta/1999010
- DevForum: IK Controls out of beta (Pole, long-chain issues): https://devforum.roblox.com/t/ik-controls-are-now-out-of-beta/2156480
- Roblox docs: Inverse Kinematics: https://create.roblox.com/docs/animation/inverse-kinematics
- 80.lv: Doc Ock-inspired procedural creature (marching foot raycasts): https://80.lv/articles/unity-developer-unveiled-doc-ock-inspired-proc-animated-creature
- 80.lv: IK spider locomotion in Godot (velocity prediction): https://80.lv/articles/ik-driven-procedural-spider-locomotion-in-godot-4-5
- Unity wall-walking IK spider: https://github.com/PhilS94/Unity-Procedural-IK-Wall-Walking-Spider
- IK spider showcase (orienting to surface normal): https://patatgit.github.io/html/mechanics/ikspider.html
- War of Worlds devlog (client-side raycast offload): https://devforum.roblox.com/t/war-of-worlds-devlog-4-skeuomorphic-hud-and-plasma-accelerator/1326518
- Video referenced across threads: "Unity procedural animation tutorial (10 steps)" on YouTube

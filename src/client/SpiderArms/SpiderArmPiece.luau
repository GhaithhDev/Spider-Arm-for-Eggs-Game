--!strict
--[[
	SpiderArmPiece

	Clones one spider-arm template (a BasePart, or a Model for a skin with
	extra decoration) and makes it something the rig can move every frame:
	every part anchored and out of physics, raycasts and touches, and its
	parts' offsets from the root recorded so the whole piece moves with one
	CFrame through the rig's single BulkMoveTo. Its Attachments (and their
	inverses) are read once into the root's frame, so the rig can line pieces
	up by them (a claw's ArmIn, a prong's Hinge) without touching the
	instances again.
]]

local Types = require(script.Parent.SpiderArmTypes)

local SpiderArmPiece = {}

local function RootOf(clone: Instance): BasePart
	if clone:IsA("BasePart") then
		return clone
	end
	local model = clone :: Model
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	assert(root, `SpiderArmPiece: template {clone:GetFullName()} has no BasePart`)
	return root
end

local function Prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

-- Clones `template` into `parent`.
function SpiderArmPiece.new(template: Instance, parent: Instance): Types.Piece
	local clone = template:Clone()
	local root = RootOf(clone)
	local rootCFrame = root.CFrame
	local piece: Types.Piece = {
		Root = root,
		Parts = {},
		Offsets = {},
		Attachments = {},
		Inverses = {},
		Trail = clone:FindFirstChildWhichIsA("Trail", true),
	}

	local all: { BasePart } = {}
	if clone:IsA("BasePart") then
		table.insert(all, clone)
	end
	for _, descendant in clone:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(all, descendant)
		elseif descendant:IsA("Attachment") then
			local inRoot = rootCFrame:ToObjectSpace(descendant.WorldCFrame)
			piece.Attachments[descendant.Name] = inRoot
			piece.Inverses[descendant.Name] = inRoot:Inverse()
		end
	end
	for _, part in all do
		Prepare(part)
		table.insert(piece.Parts, part)
		table.insert(piece.Offsets, rootCFrame:ToObjectSpace(part.CFrame))
	end
	if piece.Trail then
		piece.Trail.Enabled = false
	end
	clone.Parent = parent
	return piece
end

-- Queues `piece` to move with its root at `cframe` this frame: appends its
-- parts and their CFrames to the rig's BulkMoveTo lists.
function SpiderArmPiece.Place(piece: Types.Piece, cframe: CFrame, parts: { BasePart }, cframes: { CFrame })
	for k, part in piece.Parts do
		table.insert(parts, part)
		table.insert(cframes, cframe * piece.Offsets[k])
	end
end

-- An attachment's CFrame in the root's frame, and its inverse. The rig
-- checks the templates have every attachment it uses
-- (SpiderArmRig.Templates) before building.
function SpiderArmPiece.Attachment(piece: Types.Piece, name: string): CFrame
	return piece.Attachments[name] or CFrame.identity
end

function SpiderArmPiece.Inverse(piece: Types.Piece, name: string): CFrame
	return piece.Inverses[name] or CFrame.identity
end

-- The root CFrame that puts the piece's Base attachment (where it meets
-- whatever it's mounted on, looking away from it) on `mount`.
function SpiderArmPiece.Mounted(piece: Types.Piece, mount: CFrame): CFrame
	return mount * SpiderArmPiece.Inverse(piece, "Base")
end

-- Shows or hides the piece on this client (an arm hides the segments it
-- doesn't need at its current length).
function SpiderArmPiece.SetHidden(piece: Types.Piece, hidden: boolean)
	local modifier = if hidden then 1 else 0
	for _, part in piece.Parts do
		part.LocalTransparencyModifier = modifier
	end
end

return SpiderArmPiece

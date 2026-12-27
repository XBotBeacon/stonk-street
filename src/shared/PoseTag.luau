--!nonstrict
--[[
	PoseTag — integration pass (2026-10-03). Makes the server's joint poses
	VISIBLE on the new-joint catalog bodies.

	The server poses rigs by turning an AnimationConstraint's rest frame (its
	Attachment0). Lane B measured, and the integration pass re-measured in
	the Client datamodel, that this is undone whenever the rig has an
	animation playing (an idle, a walk, a player's own Animate): the Animator
	solves Transform against the rig's original frames, so the limb goes
	back where the animation wants it. GLOW UP's fan intern: shoulders off
	the pose by 69-97 degrees; MONEY BELT's intern: by 29-30.

	The fix reuses lane B's finding (EmotePoses): a Transform written on
	RunService.PreSimulation — after the Animator, before physics — wins for
	that frame, on that machine only. So every machine (the server and every
	client) runs one driver: each posed joint's Transform is held at
	identity, which leaves exactly the turned rest frame, i.e. the pose.

	Server code marks a joint BEFORE turning its Attachment0:
	    PoseTag.mark(attachment0, rest?)   -- rest = the frame it goes back to
	The rest frame is kept as an attribute (BSPoseRest); while the attachment
	is turned away from it the joint is held, and once any restore writes the
	rest back the animation has the joint again — so no restore path needs to
	know about this. A tag (BSPosed) carries it to the clients.
	Motor6D poses (C0) are not touched: on a Motor6D the animation plays on
	top of C0 and the pose shows.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "BSPosed"
local REST = "BSPoseRest"

local PoseTag = {}
PoseTag.TAG = TAG

local started = false
-- PERF (2026-10-18): an entry is { joints, held, conns }. `held` is worked out
-- when the attachment's CFrame (or its rest) changes, not every frame (the
-- old driver ran `turned`, an attribute read and a CFrame solve, on every
-- marked attachment every frame, posed or not), so the frame walks only the
-- joints that are posed. The joint rescan is throttled in the frame loop.
type Entry = { joints: { Instance }, held: boolean, conns: { RBXScriptConnection }, scanAt: number? }
local entries: { [Attachment]: Entry } = {}
local heldSet: { [Attachment]: Entry } = {}

local function jointsFor(att: Attachment): { Instance }
	local out = {}
	local model = att:FindFirstAncestorOfClass("Model")
	if not model then return out end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("AnimationConstraint") and d.Attachment0 == att then table.insert(out, d) end
	end
	return out
end

-- turned away from its rest frame (rotation only: a scaled limb moves the
-- attachment's position without posing it)
local function turned(att: Attachment): boolean
	local rest = att:GetAttribute(REST)
	if typeof(rest) ~= "CFrame" then return true end
	local d = rest:ToObjectSpace(att.CFrame)
	local _, ang = d:ToAxisAngle()
	return math.abs(ang) > math.rad(0.5)
end

local function drop(att: Attachment)
	local e = entries[att]
	if not e then return end
	entries[att] = nil
	heldSet[att] = nil
	for _, c in ipairs(e.conns) do c:Disconnect() end
end

local function recheck(att: Attachment)
	local e = entries[att]
	if not e then return end
	e.held = turned(att)
	heldSet[att] = if e.held then e else nil
end

local function add(inst: Instance)
	if inst:IsA("Attachment") and not entries[inst] then
		local att = inst :: Attachment
		local e: Entry = { joints = jointsFor(att), held = false, conns = {} }
		entries[att] = e
		table.insert(e.conns, att:GetPropertyChangedSignal("CFrame"):Connect(function() recheck(att) end))
		table.insert(e.conns, att:GetAttributeChangedSignal(REST):Connect(function() recheck(att) end))
		-- unparented (as the old frame loop dropped it): forget it
		table.insert(e.conns, att.AncestryChanged:Connect(function()
			if not att.Parent then drop(att) end
		end))
		recheck(att)
	end
end

function PoseTag.start()
	if started then return end
	started = true
	for _, inst in ipairs(CollectionService:GetTagged(TAG)) do add(inst) end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		drop(inst :: any)
	end)
	RunService.PreSimulation:Connect(function()
		for att, e in pairs(heldSet) do
			if not att.Parent then
				drop(att)
			else
				local joints = e.joints
				-- PERF (2026-10-18): an attachment marked with no AnimationConstraint on it
				-- (a held-body holder, a Motor rig's) used to walk its whole model's
				-- GetDescendants EVERY frame looking for one (measured with os.clock at a
				-- PARTY: 30 us a frame for two such shoulders, 2.9 after). Look again
				-- four times a second instead.
				if #joints == 0 then
					local now = os.clock()
					if now - (e.scanAt or 0) >= 0.25 then
						e.scanAt = now
						joints = jointsFor(att)
						e.joints = joints
					end
				end
				for _, j in ipairs(joints) do
					local jj: any = j
					if jj.Parent and jj.Enabled then jj.Transform = CFrame.identity end
				end
			end
		end
	end)
end

-- Call BEFORE turning `att` (an AnimationConstraint's Attachment0). `rest`
-- is the frame it will be put back to (default: its frame now, the first
-- time it is marked).
function PoseTag.mark(att: any, rest: CFrame?)
	if typeof(att) ~= "Instance" or not att:IsA("Attachment") then return end
	if att:GetAttribute(REST) == nil then
		att:SetAttribute(REST, rest or att.CFrame)
	end
	if not CollectionService:HasTag(att, TAG) then CollectionService:AddTag(att, TAG) end
	PoseTag.start()
	add(att)
end

-- Is this attachment's pose being held (for tests)?
function PoseTag.held(att: Attachment): boolean
	return entries[att] ~= nil and turned(att)
end

return PoseTag

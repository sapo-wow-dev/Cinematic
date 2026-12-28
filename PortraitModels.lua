-- 3D portraits that follow their unit frame's fade.
--
-- A 3D portrait is a PlayerModel, and a model doesn't take its parents' alpha: the
-- face stayed up round a faded frame (EllesmereUI, 2026-12-19, run q480f; Forever 3D
-- Portraits, 2026-12-24, runs q14bc to q980f: our fade writes SetAlpha on PlayerFrame
-- and nothing reaches the model). The one way to fade a model is to write its frame's
-- alpha onto the model itself (engine rule forever.playermodel.own-setalpha), a secret
-- number too (the low health curve), which goes on as it is: no math on a secret.
--
--   ns.FollowModelAlpha(frame, model [, product])
--     the model takes the frame's alpha, kept under what its addon last wrote to it:
--     the lower of the two, or their product when product (true, or a function of the
--     frame saying so) is set for a frame fading inside a wrapper that fades as well.
--     Followed through two hooks, one on the frame's SetAlpha and one on the model's
--     (the addon's own writes, EllesmereUI hides and shows its model that way).
--   ns.ModelFollowed(model)
--     whether one of the above is following it (the tests).
--
-- The game's own unit frames (player, pet, target, focus, their targets, party, boss) are
-- searched here for models an addon put in them
-- (ns.AddScanner, with every scan): Forever 3D Portraits, and the next addon that does
-- it, with no list of names. Models in any other frame we fade are FadeDetached.lua's,
-- found by their kind: nothing to call. ns.FollowModelAlpha is for a frame whose alpha can
-- be secret (a unit frame on the low health curve), which that one can't work with.
--
-- Cost: nothing at rest. A fade step writes one SetAlpha per followed model. The search
-- makes no table (children go into scratch ones), a few hundred GetChildren calls per
-- scan round, which runs every few seconds a piece at a time.
local _, ns = ...
local FILE = "PortraitModels.lua"

local function Secret(value) return issecretvalue and issecretvalue(value) end

local theirs = {} -- model -> what its addon last wrote (it can be secret)
local frameOf = {} -- model -> the frame it follows
local listOf = {} -- frame -> its models
local productOf = {} -- frame -> true / false / a function: theirs times the frame's, not the lower
local hooked = {} -- frame -> its SetAlpha is hooked
local busy = false -- our own write: the model's hook skips it

-- ours: the alpha just written to the frame (read from the call; the frame's own read is
-- the fallback).
local function Apply(frame, model, ours)
	if ours == nil then ours = frame:GetAlpha() end
	if not Secret(ours) and type(ours) ~= "number" then return end
	local was = theirs[model]
	local alpha
	local product = productOf[frame]
	if type(product) == "function" then product = product(frame) end
	if not Secret(was) and was == 0 then
		alpha = 0
	elseif Secret(ours) then
		alpha = ours
	elseif Secret(was) then
		-- (Fully up: theirs again, not our last part-way one.)
		if ours >= 1 then alpha = was else alpha = ours end
	elseif product then
		alpha = was * ours
	else
		alpha = math.min(was, ours)
	end
	busy = true
	pcall(model.SetAlpha, model, alpha)
	busy = false
end

function ns.FollowModelAlpha(frame, model, product)
	if not (frame and model and model.SetAlpha and frame.SetAlpha) or frameOf[model] then return false end
	if ns.LeaveModel then ns.LeaveModel(model) end -- (FadeDetached.lua had it: its own alpha back first)
	frameOf[model] = frame
	-- (Its alpha as it comes, a secret one too: Apply reads it only through Secret().)
	local first = model:GetAlpha()
	if Secret(first) or type(first) == "number" then theirs[model] = first end
	if product ~= nil then productOf[frame] = product end
	local list = listOf[frame]
	if not list then
		list = {}
		listOf[frame] = list
	end
	list[#list + 1] = model
	ns.TimedHook(FILE, model, "SetAlpha", function(_, alpha)
		if busy then return end
		theirs[model] = alpha
		Apply(frame, model)
	end)
	if not hooked[frame] then
		hooked[frame] = true
		ns.TimedHook(FILE, frame, "SetAlpha", function(_, alpha)
			local models = listOf[frame]
			for i = 1, #models do
				Apply(frame, models[i], alpha)
			end
		end)
	end
	Apply(frame, model)
	return true
end

function ns.ModelFollowed(model)
	return frameOf[model] ~= nil
end

-- The game's unit frames, and how far down their models sit (Forever 3D Portraits: in
-- the frame's container, two down).
-- Party members (Classic's by name; retail's are unnamed, inside PartyFrame) and the boss
-- frames carry portraits too. The raid-style frames have none, so nothing looks there.
local ROOTS = { "PlayerFrame", "PetFrame", "TargetFrame", "FocusFrame", "TargetFrameToT", "FocusFrameToT",
	"PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4",
	"Boss1TargetFrame", "Boss2TargetFrame", "Boss3TargetFrame", "Boss4TargetFrame", "Boss5TargetFrame" }
local DEPTH = 3
local pool = {} -- one scratch list of children per level

local function Fill(list, ...)
	local n = select("#", ...)
	for i = 1, n do
		list[i] = (select(i, ...))
	end
	return n
end

-- visit(root, model) for each model under a root.
local function Walk(root, frame, depth, visit)
	local kids = pool[depth]
	if not kids then
		kids = {}
		pool[depth] = kids
	end
	local n = Fill(kids, frame:GetChildren())
	for i = 1, n do
		local child = kids[i]
		if ns.Reachable(child) then -- (a forbidden one errors on any other call)
			if child.IsObjectType and child:IsObjectType("PlayerModel") then
				visit(root, child)
			elseif depth < DEPTH and child.GetChildren then
				Walk(root, child, depth + 1, visit)
			end
		end
	end
end

local function Usable(frame)
	return frame and frame.GetChildren and frame.SetAlpha and ns.Reachable(frame)
end

local function Each(visit)
	for i = 1, #ROOTS do
		local root = _G[ROOTS[i]]
		if Usable(root) then Walk(root, root, 1, visit) end
	end
	-- Retail's party frames: the holder's children (its raid-style frame left out), the same
	-- way Frames.lua sorts them. Its own scratch list: Walk uses the levels from 1.
	local holder = _G.PartyFrame
	if Usable(holder) then
		local kids = pool[0]
		if not kids then
			kids = {}
			pool[0] = kids
		end
		local n = Fill(kids, holder:GetChildren())
		for i = 1, n do
			local member = kids[i]
			if member ~= _G.CompactPartyFrame and Usable(member) then Walk(member, member, 1, visit) end
		end
	end
end

function ns.ScanPortraitModels() Each(ns.FollowModelAlpha) end
ns.AddScanner(ns.ScanPortraitModels)

-- How many models sit in the game's unit frames, and how many of them we follow (the
-- addon kit's probe: a model left unfollowed is a face that stays up round a faded frame).
function ns.CountPortraitModels()
	local total, followed = 0, 0
	Each(function(_, model)
		total = total + 1
		if frameOf[model] then followed = followed + 1 end
	end)
	return total, followed
end

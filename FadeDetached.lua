-- Cinematic: parts that ignore their frame's alpha. A frame Cinematic fades
-- takes its parts with it, unless a part ignores its parent's alpha
-- (SetIgnoreParentAlpha): that one is drawn at its own alpha while the frame
-- is gone. The game does it to some parts, and another addon can do it to any
-- part at any time (FlareUI 6.13 to bar 1's gryphons on Forever, to fade them
-- by its own choice, and Cinematic's hide stopped reaching them).
--
-- So each frame whose alpha Cinematic sets is a root (ns.SyncDetached). While
-- a root is below full, every part under it that ignores its parent gets the
-- alpha it'd have if it followed it: its own alpha times its parent's
-- effective alpha. Its own alpha is kept as it's set meanwhile (another
-- addon's fade of it), and handed back once no root over it is faded.
-- Found two ways: a walk of the root's parts when it goes down, and a hook on
-- the game's shared SetIgnoreParentAlpha, for parts detached later.
--
-- A 3D model never takes its parents' alpha and doesn't say so
-- (IsIgnoringParentAlpha answers false: engine rule
-- forever.playermodel.ignores-parent-alpha), so every model under a root is
-- such a part, by its kind. Found by the walk, and as it's given something to
-- show while a root is down (made late, or passed on from a pool). The ones
-- PortraitModels.lua follows are its own; an addon that fades its models itself
-- says so through ns.AddModelFade. Tools/offline/modelfade.lua.
--
-- Parts Cinematic detaches itself (a prompt kept up while the UI fades, the
-- fade's own parts) are left alone: marked as they're set, by the call stack.
-- Loads early (after FrameGuess.lua) so that's all of them.
local ADDON_NAME, ns = ...
local _, hooksecurefunc = ns.TimedFile("FadeDetached.lua")

-- (Depth 4: the survey, /cine debug loose, found loose parts at depths 1-3
-- only. A walk of every faded frame at depth 6 took 37 ms on Forever, 84 ms
-- with FlareUI: so walks share a budget per frame, the rest wait their turn.)
local MAX_DEPTH, MAX_NODES, BUDGET_MS = 4, 800, 1.5
-- (A root going down from this alpha or over: its walk waits for the next
-- frame, ns.SyncDetached. On ns for Tools/offline/detachedwalk.lua.)
ns.DETACHED_LATER_FROM = 0.9
local OUR_FOLDER = "AddOns[/\\]" .. ADDON_NAME:gsub("%p", "%%%0") .. "[/\\]"
local roots = setmetatable({}, { __mode = "k" }) -- root -> { owner, down, list }
local taken = setmetatable({}, { __mode = "k" }) -- part -> { own = its own alpha, by = who detached it }
local ours = setmetatable({}, { __mode = "k" }) -- part -> true: Cinematic detached it
local by = setmetatable({}, { __mode = "k" }) -- part -> the addon that detached it, when seen
local hooked = setmetatable({}, { __mode = "k" })
local logged = setmetatable({}, { __mode = "k" })
-- part -> true: the hook saw another addon (or the game) detach it, and not
-- undo it. For a part that answers whether it's detached with a secret: the
-- walk can't read it, this can.
local seenOn = setmetatable({}, { __mode = "k" })
local busy = false
-- (The fade steps between full looks: ns.SyncDetached. The parents' alphas of
-- one step, reused.)
local RECHECK = 0.5
local parentAlpha = {}

local function Plain(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end
-- (A part that refuses our code in a fight, as one under EllesmereUI's chat
-- dock did, 2026-11-22, is left alone: ns.Reachable, Checks.lua.)
local Reachable = ns.Reachable
local function Usable(region)
	return type(region) == "table" and type(region.SetAlpha) == "function"
		and type(region.IsIgnoringParentAlpha) == "function"
		and Reachable(region)
end
-- Whether it ignores its parent's alpha. A secret answer (1246 parts under
-- FlareUI's frames on Forever) goes by what the hook saw set: nil when it saw
-- nothing.
local function Ignoring(region)
	local on = region:IsIgnoringParentAlpha()
	if issecretvalue and issecretvalue(on) then return seenOn[region] end
	return on == true
end
local function NameOf(region)
	local name = ns.DebugName(region) or ns.Name(region)
	return type(name) == "string" and name ~= "" and name or "?"
end

-- Who called SetIgnoreParentAlpha: the first addon on the stack (not this file).
-- (ns.Stack: called from a hook on the game's secret work, BetterBlizzFrames'
-- party range alpha on Forever, the stack is secret: "game" then.)
local function Caller()
	local stack = ns.Stack(3, 10, 0)
	for line in stack:gmatch("[^\n]+") do
		if not line:find("FadeDetached.lua", 1, true) then
			if line:find(OUR_FOLDER) then return ADDON_NAME end
			local addon = line:match("AddOns[/\\]([^/\\]+)[/\\]")
			if addon then return addon end
		end
	end
	return "game"
end

-- A root another addon holds at 0 for good, showing some of its parts by having
-- them ignore it (EllesmereUI's quest tracker over the game's on retail: the
-- boss list): its alpha says nothing of our fade, and the part times 0 stayed
-- gone with the row up (B190). ns.heldRoots[root] = fn, true while it's held:
-- its parts then go by the row's own fade (info.drawn, from ns.SetEntryAlpha).
-- One table read more per alpha read; empty for everyone without such an addon.
ns.heldRoots = {}
local function AlphaOver(frame)
	local held = ns.heldRoots[frame]
	local info = held and roots[frame]
	if info and info.drawn and held() then
		local parent = frame:GetParent()
		local up = parent and parent.GetEffectiveAlpha and Plain(parent:GetEffectiveAlpha())
		return info.drawn * (up or 1)
	end
	return frame.GetEffectiveAlpha and Plain(frame:GetEffectiveAlpha())
end

-- The nearest root over a part that's faded (below full, however: ours, or
-- the whole UI's).
local function FadedRoot(region)
	local parent, depth = region:GetParent(), 0
	while parent and depth < 40 do
		if roots[parent] and parent.GetEffectiveAlpha then
			local alpha = AlphaOver(parent)
			if alpha and alpha < 1 then return parent end
		end
		parent, depth = parent.GetParent and parent:GetParent(), depth + 1
	end
end

-- The 3D models met: how each fades, or false for one left alone (its addon
-- fades it, PortraitModels.lua follows it, or it says it ignores its parent and
-- goes as any such part). How:
--   "low"     the lower of its own alpha and its frame's (its addon may write
--             its frame's opacity onto it as well: multiplied, it'd be squared)
--   "frame"   its frame's alpha whatever its own: its addon writes that too, at
--             its own times, so a 0 it wrote while hidden isn't its own
--   fn        fn(model, alpha) draws it, with its faded frame's alpha (1: back up)
-- ns.AddModelFade(fn): fn(model) gives one of those, "own" to leave it alone, or
-- nil for a model that isn't that addon's. Asked once a model.
local models = setmetatable({}, { __mode = "k" })
local MODEL_KINDS = { Model = true, PlayerModel = true, DressUpModel = true, CinematicModel = true, TabardModel = true }
local modelFades = {}
function ns.AddModelFade(fn) modelFades[#modelFades + 1] = fn end
-- (A frame already found usable.)
local function NoteModel(frame)
	if models[frame] ~= nil or not MODEL_KINDS[frame:GetObjectType()] then return end
	local how = "low"
	if Ignoring(frame) == true or (ns.ModelFollowed and ns.ModelFollowed(frame)) then
		how = false
	else
		for i = 1, #modelFades do
			local theirs = modelFades[i](frame)
			if theirs then
				how = theirs ~= "own" and theirs
				break
			end
		end
	end
	models[frame] = how
end

local Apply, Detached, Drain
local function Release(region)
	local info = taken[region]
	if not info then return end
	-- (Refusing our code now (a fight, Forever: ns.Reachable): kept taken,
	-- given back on a later look once it's reachable, not a forbidden-object
	-- error from our hook. Apply checked this, Release didn't. Audit 2026-11-22.)
	if not Usable(region) then
		-- (Not to be faded by the cheap steps meanwhile: the full look hands it back.)
		info.stale = true
		return
	end
	taken[region] = nil
	local how = info.how
	busy = true
	if type(how) == "function" then
		pcall(how, region, 1)
	elseif how == "frame" then
		local parent = region:GetParent()
		region:SetAlpha(parent and AlphaOver(parent) or 1)
	elseif info.secret ~= nil then
		region:SetAlpha(info.secret)
	else
		region:SetAlpha(info.own)
	end
	busy = false
end
-- For code of ours that keeps what a part's alpha was given, to put back or
-- multiply by. This fade's writes aren't the part's own: kept as such, the
-- Opacity of an action button another addon detaches (Glowing Bars, as it
-- glows) went on it again each glow, a slot fading away till a /reload (B360,
-- 2027-01-02). Tools/offline/glowopacity.lua.
-- Whether the SetAlpha a hook is in now is this fade's: not to be kept.
function ns.DetachedWriting() return busy end
-- A part's own alpha to read, its faded one never (a secret one as it comes).
function ns.OwnAlpha(region)
	local info = taken[region]
	if not info then return region:GetAlpha() end
	if info.secret ~= nil then return info.secret end
	return info.own
end
-- What a part gets under a parent at this alpha.
local function Want(info, alpha)
	local how = info.how
	if not how then return info.own * alpha end
	return how == "frame" and alpha or math.min(info.own, alpha)
end
function Apply(region)
	local info = taken[region]
	if not info or busy or not Usable(region) then return end
	local root = Detached(region) and FadedRoot(region)
	if not root then
		return Release(region)
	end
	if type(info.how) == "function" then
		-- (Every step comes here: it has no kept parent for the cheap ones. By
		-- its root's alpha: a frame between can be at a secret one, for range.)
		busy = true
		pcall(info.how, region, AlphaOver(root))
		busy = false
		return
	end
	local parent = region:GetParent()
	local alpha = parent and AlphaOver(parent)
	if not alpha then return end
	-- (Kept for the cheap fade steps below: its parent, checked just now.)
	info.parent = parent
	-- (And that it was reachable, under which restriction state, and the alpha
	-- set, so a step that changes nothing sets nothing.)
	info.okEpoch, info.stale = ns.ReachEpoch, nil
	local want = Want(info, alpha)
	if Plain(region:GetAlpha()) ~= want then
		busy = true
		region:SetAlpha(want)
		busy = false
	end
	info.set = want
end

-- (Forever's SetAlphaFromBoolean sets it too, with a secret answer to pick by:
-- its own alpha can't be read from that, so the last one kept stands.)
local function OnBoolAlpha(region)
	if busy or not taken[region] then return end
	Apply(region)
end

local function OnOwnAlpha(region, alpha)
	local info = taken[region]
	if busy or not info then return end
	-- (Its own alpha, as another addon sets it: kept, to hand back and to fade by.)
	local plain = Plain(alpha)
	if plain then
		-- (An action button: the page's Opacity goes on what it's given, by its
		-- own hook, before or after this one: with it here either way.)
		if ns.ButtonOpacityOver then plain = plain * ns.ButtonOpacityOver(region) end
		info.own, info.secret = plain, nil
	elseif info.how then
		info.secret = alpha -- (a model's: handed back as it came, no math on it)
	end
	Apply(region)
end

-- (Timed, made once as the first part is taken: this file loads before
-- Profiler.lua. 2026-11-28 profiler audit.)
local timedHooks = {}
local function Take(region, root)
	if taken[region] then return Apply(region) end
	local first = region:GetAlpha()
	local own = Plain(first)
	local how = models[region] or nil
	taken[region] = { own = own or 1, how = how }
	if how and not own then taken[region].secret = first end
	if not timedHooks.own and ns.Profiled then
		timedHooks.own = ns.Profiled("Detached part SetAlpha hook", OnOwnAlpha)
		timedHooks.bool = ns.Profiled("Detached part SetAlphaFromBoolean hook", OnBoolAlpha)
	end
	if not hooked[region] then
		hooked[region] = true
		hooksecurefunc(region, "SetAlpha", timedHooks.own or OnOwnAlpha)
		if type(region.SetAlphaFromBoolean) == "function" then
			hooksecurefunc(region, "SetAlphaFromBoolean", timedHooks.bool or OnBoolAlpha)
		end
	end
	-- (Logged when an addon detached it, as Cinematic watched: the game's own,
	-- set before we loaded, would fill /cine log: the chat edit box's prompt.)
	if not logged[region] and ns.Log and by[region] and by[region] ~= "game" then
		logged[region] = true
		ns.Log("fade", ("%s ignores its frame's alpha (detached by %s), inside %s: faded with it"):format(
			NameOf(region), by[region], NameOf(root)))
	end
	Apply(region)
end

-- A part that ignores its parent and isn't ours: not one Cinematic detached,
-- not a frame with a row of its own (it fades as that), not a raid tile's
-- loose part (Frames.lua's FadeLooseParts has those: cinematicAlpha), and not
-- an Edit Mode system's Selection box (the game's, shown only in Edit Mode,
-- which must see it: 84 of them on Forever, tested 2026-11-20).
-- (The rest, for a part already found usable: the cheap answers first, its
-- parent read only for one that ignores it. Asked in that order, a walk's
-- part costs one forbidden check and one IsIgnoringParentAlpha, not three
-- and a GetParent: ~2.2 ms a walk, /perf 2026-12-05. The same answer: every
-- test is needed, in any order. ns.perfOld.detachedOrder: the old order.)
local function DetachedUsable(region)
	if ours[region] or not (models[region] or Ignoring(region) == true) or region.cinematicAlpha ~= nil then return false end
	local parent = region:GetParent()
	if parent and parent.Selection == region then return false end
	return not (ns.IsOwnDetached and ns.IsOwnDetached(region))
		and not (ns.IsManagedFrame and ns.IsManagedFrame(region))
end
local function DetachedOld(region)
	local parent = Usable(region) and region:GetParent()
	if parent and parent.Selection == region then return false end
	return Usable(region) and not ours[region] and (models[region] or Ignoring(region) == true)
		and region.cinematicAlpha == nil
		and not (ns.IsOwnDetached and ns.IsOwnDetached(region))
		and not (ns.IsManagedFrame and ns.IsManagedFrame(region))
end
function Detached(region)
	if ns.perfOld and ns.perfOld.detachedOrder then return DetachedOld(region) end
	return Usable(region) and DetachedUsable(region)
end

-- (Each frame's regions and children gone over as the game hands them back,
-- not copied into a table: two a frame, ~36 KB a walk, /perf 2026-11-30.)
local Walk, GoDown
-- (The walk's own list of the roots it met inside its root, set by WalkRoot:
-- nil for the bench, which walks the whole tree.)
local walkKids
local function WalkRegions(list, count, ...)
	for i = 1, select("#", ...) do
		local region = select(i, ...)
		count[1] = count[1] + 1
		if Detached(region) then list[#list + 1] = region end
	end
end
local function WalkChildren(depth, list, count, ...)
	local old = ns.perfOld and ns.perfOld.detachedOrder
	for i = 1, select("#", ...) do
		local child = select(i, ...)
		count[1] = count[1] + 1
		if old then
			if Reachable(child) then NoteModel(child) end
			if Detached(child) then list[#list + 1] = child end
			if Reachable(child) then Walk(child, depth + 1, list, count) end
		-- (Reachable asked once, for both: Usable is it plus two type checks.)
		elseif Reachable(child) then
			NoteModel(child)
			if type(child.SetAlpha) == "function" and type(child.IsIgnoringParentAlpha) == "function"
				and DetachedUsable(child) then
				list[#list + 1] = child
			end
			-- (A root of its own inside: its own walk covers it, gone down now if
			-- it isn't yet, and it's looked at again when this one comes up.
			-- MinimapCluster's walk went on through Minimap, then Minimap's own
			-- walked it again: up to ~4.5 ms in one frame as the minimap faded,
			-- /perf 2026-12-05 walkreal. ns.perfOld.detachedKids: the old way.)
			local sub = walkKids and roots[child]
			if sub and not (ns.perfOld and ns.perfOld.detachedKids) then
				walkKids[#walkKids + 1] = child
				if not sub.down then GoDown(child, sub) end
			else
				Walk(child, depth + 1, list, count)
			end
		end
	end
end
function Walk(frame, depth, list, count)
	if depth > MAX_DEPTH or count[1] > MAX_NODES then return end
	if frame.GetRegions then WalkRegions(list, count, frame:GetRegions()) end
	if frame.GetChildren then WalkChildren(depth, list, count, frame:GetChildren()) end
end

-- The walk split over frames (2026-12-05 walkreal: the minimap's 1543 parts,
-- 4.4 ms in one walk, a 9 ms frame each time it faded). Its place kept between
-- frames: each depth's children, read into a kept list, and where in them;
-- the time asked every 32 parts. A frame's children read 16 at a time,
-- not by select(i, ...) each (every call copies them all: 2 ms for the
-- minimap's 1543 offline, 0.2 this way), into kept lists: no garbage once
-- grown. ns.perfOld.detachedSplit: the whole walk at once, as before.
local function Fill16(t, i, a, b, c, d, e, f, g, h, j, k, l, m, n, o, p, q, ...)
	t[i], t[i + 1], t[i + 2], t[i + 3], t[i + 4], t[i + 5], t[i + 6], t[i + 7] = a, b, c, d, e, f, g, h
	t[i + 8], t[i + 9], t[i + 10], t[i + 11], t[i + 12], t[i + 13], t[i + 14], t[i + 15] = j, k, l, m, n, o, p, q
	if select("#", ...) > 0 then return Fill16(t, i + 16, ...) end
end
local function FillFrom(t, ...)
	local n = select("#", ...)
	if n > 0 then Fill16(t, 1, ...) end
	return n
end
-- (One kept list of children per depth, gone over in the order Walk goes:
-- into each child as it comes, 4 deep, none gone into past MAX_NODES parts.
-- A stack of all of a frame's children first (qd6ff, 2026-12-05) went into
-- 3044 of the minimap's parts where Walk went into 1366: 7.3 ms, not 3.8.)
local function NewWalk()
	local w = { depth = 0, count = 0, levels = {}, regions = {} }
	for d = 1, MAX_DEPTH do w.levels[d] = { children = {}, i = 1, n = 0 } end
	return w
end
-- Into a frame at depth d: its regions asked, its children read for the loop.
local function Enter(w, frame, d, list)
	if frame.GetRegions then
		local regions = w.regions
		for i = 1, FillFrom(regions, frame:GetRegions()) do
			w.count = w.count + 1
			local region = regions[i]
			if Detached(region) then list[#list + 1] = region end
		end
	end
	local level = w.levels[d]
	level.n = frame.GetChildren and FillFrom(level.children, frame:GetChildren()) or 0
	level.i = 1
	w.depth = d
end
-- On from where it was: true once done, false at the deadline (nil: none).
-- The same looks as Walk, in its order: a frame's regions and children asked
-- whether they ignore its alpha, a root of its own inside left to its own
-- walk (w.kids: nil for the bench). A child is asked whether it's reachable
-- as its turn comes, so a pause between frames is safe.
local function Step(w, deadline, list)
	local checks = 0
	while w.depth > 0 do
		local d = w.depth
		local level = w.levels[d]
		if level.i > level.n then
			w.depth = d - 1
		else
			local child = level.children[level.i]
			level.i = level.i + 1
			w.count = w.count + 1
			if Reachable(child) then
				NoteModel(child)
				if type(child.SetAlpha) == "function" and type(child.IsIgnoringParentAlpha) == "function"
					and DetachedUsable(child) then
					list[#list + 1] = child
				end
				local sub = w.kids and roots[child]
				if sub and not (ns.perfOld and ns.perfOld.detachedKids) then
					w.kids[#w.kids + 1] = child
					if not sub.down then GoDown(child, sub) end
				elseif d < MAX_DEPTH and w.count <= MAX_NODES then
					Enter(w, child, d + 1, list)
				end
			end
		end
		checks = checks + 1
		if checks >= 32 then
			checks = 0
			if deadline and debugprofilestop() >= deadline then return false end
		end
	end
	return true
end
local function StartWalk(w, root, list, kids)
	w.root, w.list, w.kids, w.count = root, list, kids, 0
	Enter(w, root, 1, list)
end

-- The walks waiting, done a budget's worth a frame (now, then each frame).
local queue, spentFrame, spent = {}, nil, 0
local walker
-- (Reused: the node count, the seen set, and each root's last-but-one list.)
local walkCount, walkSeen = { 0 }, {}
local walk = NewWalk() -- (the one under way)
-- One root's walk, on from where it was: true once done (or no longer wanted).
local function WalkRoot(root, deadline)
	local info = roots[root]
	if not (info and info.down and Usable(root)) then
		if walk.root == root then walk.root = nil end
		return true
	end
	local whole = ns.perfOld and (ns.perfOld.detachedSplit or ns.perfOld.detachedOrder)
	local list
	if whole or walk.root ~= root then
		list = info.spare or {}
		info.spare = nil
		wipe(list)
		info.kids = info.kids or {}
		wipe(info.kids)
		if whole then
			walk.root = nil
			walkCount[1] = 0
			walkKids = info.kids
			Walk(root, 1, list, walkCount)
			walkKids = nil
		else
			StartWalk(walk, root, list, info.kids)
		end
	end
	if not whole then
		if not Step(walk, deadline, walk.list) then return false end
		list = walk.list
		walk.root, walk.list, walk.kids = nil, nil, nil
	end
	wipe(walkSeen)
	for _, region in ipairs(list) do walkSeen[region] = true end
	for _, region in ipairs(info.list) do
		if taken[region] and not walkSeen[region] then list[#list + 1] = region end
	end
	wipe(walkSeen)
	info.spare, info.list = info.list, list
	for _, region in ipairs(list) do Take(region, root) end
	return true
end
-- (/cine debug perf detached1205: one walk of a frame's parts, nothing
-- taken: the parts visited and the ones found. Dev bench only. split: the
-- walk as it's done now, whole (no deadline), else the old recursive one.)
local benchList, benchCount, benchWalk = {}, { 0 }, NewWalk()
function ns.DetachedWalkBench(root, split)
	if not Usable(root) then return 0, 0 end
	wipe(benchList)
	local visited
	if split then
		StartWalk(benchWalk, root, benchList, nil)
		Step(benchWalk, nil, benchList)
		visited = benchWalk.count
		benchWalk.root, benchWalk.list = nil, nil
	else
		benchCount[1] = 0
		Walk(root, 1, benchList, benchCount)
		visited = benchCount[1]
	end
	local found = #benchList
	wipe(benchList)
	return visited, found
end
-- Gone down: counted, and its walk queued (run by the caller's drain, or the
-- one running now).
function GoDown(root, info)
	info.down = true
	walkCount.down = (walkCount.down or 0) + 1
	queue[#queue + 1] = root
end
function Drain()
	local frame = GetTime()
	if spentFrame ~= frame then spentFrame, spent = frame, 0 end
	while queue[1] and spent < BUDGET_MS do
		local start = debugprofilestop()
		local done = WalkRoot(queue[1], start + BUDGET_MS - spent)
		spent = spent + (debugprofilestop() - start)
		-- (Not done: at the budget, on from there next frame.)
		if not done then break end
		table.remove(queue, 1)
	end
	if not walker then walker = CreateFrame("Frame") end
	-- (Set once as the queue fills, cleared as it empties: set on every call,
	-- each frame made a new protected wrapper and read the stack for its name,
	-- and reset its error count so its breaker never tripped. Audit 2026-11-22.)
	-- (By its script, not a flag: one its breaker cleared is set again by
	-- the next root that needs it.)
	local want = queue[1] ~= nil
	if want ~= (walker:GetScript("OnUpdate") ~= nil) then
		-- (Timed, made once: this file loads before Profiler.lua.)
		if want and not walker.timedDrain then walker.timedDrain = ns.Profiled("Detached parts walk", Drain) end
		ns.SetOnUpdate(walker, want and walker.timedDrain or nil)
	end
end

-- A frame whose alpha Cinematic just set: its detached parts follow it while
-- it's faded, and are handed back once it's up. owner: the frame /cine why
-- shows it under (the action bar art's stand-in, say), the root if none.
-- drawn: our fade's alpha for it, for one an addon holds at 0 (ns.heldRoots).
function ns.SyncDetached(root, owner, drawn)
	if not Usable(root) or not root.GetEffectiveAlpha then return end
	local info = roots[root]
	if not info then
		info = { owner = owner or root, down = false, list = {} }
		roots[root] = info
	end
	if drawn then info.drawn = drawn end
	local alpha = AlphaOver(root)
	if not alpha then return end
	if alpha < 1 and not info.down then
		-- (Gone down: its parts looked over once, as the budget allows; ones
		-- detached later come by the hook.)
		GoDown(root, info)
		-- (Timed as the walker's: run here, inline, it was in its caller's row,
		-- SetEntryAlpha. 2026-11-28 audit.)
		if not walker then walker = CreateFrame("Frame") end
		if not walker.timedDrain and ns.Profiled then walker.timedDrain = ns.Profiled("Detached parts walk", Drain) end
		-- (A fade's first step (still 0.9 or more): its walk from the next frame
		-- on, the walker's, not in this one. Every frame shown only out of a
		-- fight starts its fade out as one starts, and each walk ran here, in
		-- the fight's first frame: ~1 ms of its 7-9 ms, /perf 2026-12-05. A part
		-- trails its frame one frame at ~0.97. Straight to 0, or nearly: now.
		-- ns.perfOld.detachedNow: now, as before.)
		if alpha >= ns.DETACHED_LATER_FROM and not (ns.perfOld and ns.perfOld.detachedNow) then
			local frame = GetTime()
			if spentFrame ~= frame then spentFrame, spent = frame, 0 end
			spent = BUDGET_MS -- (this frame's budget spent: Drain only sets the walker going)
		end
		local drain = walker.timedDrain or Drain
		drain()
	elseif alpha >= 1 then
		if info.down then walkCount.down = walkCount.down - 1 end
		info.down = false
		-- (The roots its walk left to their own: looked at again, up with it
		-- unless faded themselves; their own rows may not set them again.)
		local kids = info.kids
		if kids then
			for i = 1, #kids do
				local kid = kids[i]
				if kid ~= root and roots[kid] and roots[kid].down then ns.SyncDetached(kid) end
			end
		end
	end
	-- (A fade's steps: each part asked in full (still ours to take, still
	-- under a faded root, its parent) once a RECHECK, the steps between only
	-- set its alpha from its kept parent's: 10 game calls a part a step down
	-- to 3, with ~3000 parts under faded frames, 5.4 ms a frame each in a
	-- player's recording, 88 frames of ~41 ms. Up, or just walked: in full.
	-- ns.perfOld.detachedEvery: in full every step, as before. 2026-12-17.)
	local now = GetTime()
	local list = info.list
	if alpha >= 1 or alpha <= 0 or info.fullAt == nil or now - info.fullAt >= RECHECK
		or (ns.perfOld and ns.perfOld.detachedEvery) then
		info.fullAt = now
		for i = 1, #list do Apply(list[i]) end
	else
		wipe(parentAlpha)
		local epoch = ns.ReachEpoch
		for i = 1, #list do
			local region = list[i]
			local part = taken[region]
			local parent = part and part.parent
			if parent then
				if part.okEpoch ~= epoch or part.stale then
					-- (Not looked at in full under this restriction state (a fight
					-- started or ended), or a hand-back it refused: the full look.)
					Apply(region)
				else
					local up = parentAlpha[parent]
					if up == nil then
						up = AlphaOver(parent) or false
						parentAlpha[parent] = up
					end
					if up and not busy then
						local want = Want(part, up)
						-- (Its alpha as we last set it, not read back: another addon's set
						-- comes through the hook, which looks in full.)
						if part.set ~= want then
							busy = true
							region:SetAlpha(want)
							busy = false
							part.set = want
						end
					end
				end
			else
				Apply(region)
			end
		end
	end
end

-- A frame let go (Frames.lua's RemoveFrame): no fade of ours comes again to bring
-- its parts back, so here, or one let go while hidden left them invisible till
-- a reload. A part still under another faded frame goes on with that one. One
-- refusing our code now (a fight, Forever) is asked again once that's over.
-- Runs once per frame let go; nothing for one that never had such parts.
-- Tools/offline/detachedletgomatrix.lua.
local owed, owedWaiter = {}, nil
local function HandBack(region)
	if not taken[region] then return true end
	local root = Detached(region) and FadedRoot(region)
	if not root then
		Release(region)
		return not taken[region]
	end
	local list, listed = roots[root].list, false
	for i = 1, #list do listed = listed or list[i] == region end
	if not listed then list[#list + 1] = region end
	Apply(region)
	return true
end
local function HandBackOwed()
	for region in pairs(owed) do
		if HandBack(region) then owed[region] = nil end
	end
	if next(owed) == nil then owedWaiter:UnregisterAllEvents() end
end
function ns.LetGoDetached(root)
	local info = roots[root]
	if not info then return end
	roots[root] = nil
	if info.down then walkCount.down = walkCount.down - 1 end
	if walk.root == root then walk.root = nil end
	for _, region in ipairs(info.list) do
		if not HandBack(region) then owed[region] = true end
	end
	-- (The roots inside it its walk left to their own: looked at again without it.)
	for _, kid in ipairs(info.kids or {}) do
		if roots[kid] and roots[kid].down then ns.SyncDetached(kid) end
	end
	if next(owed) == nil then return end
	if not owedWaiter then
		owedWaiter = CreateFrame("Frame")
		-- (A moment on: a part can still refuse while the event is sent.)
		local again = ns.Profiled("Detached parts handed back", HandBackOwed)
		owedWaiter:SetScript("OnEvent", function() C_Timer.After(0.1, again) end)
	end
	owedWaiter:RegisterEvent("PLAYER_REGEN_ENABLED")
	pcall(owedWaiter.RegisterEvent, owedWaiter, "ADDON_RESTRICTION_STATE_CHANGED") -- (not on every client)
end

-- The shared SetIgnoreParentAlpha, after the game's: who detached it, and a
-- part detached inside a faded root taken at once (one let go again released).
local function OnIgnore(region, on)
	if busy or type(region) ~= "table" or (issecretvalue and issecretvalue(on)) then return end
	if on then
		-- (Inside a faded raid tile: its list takes it, Frames.lua's
		-- FadeLooseParts. Before the resting check: a tile hidden by its row
		-- may be all that's faded. The grey box, 2026-12-11.)
		if ns.LoosePartDetached and ns.LoosePartDetached(region) then return end
		-- (Nothing of ours faded and the frames resting, no row able to fade
		-- one (Frames.lua's ns.FramesPassWanted): no root to take it into, so
		-- who did it isn't read: the stack was read on every call of every
		-- widget's, ours and the game's. Unknown, it counts as not ours.
		-- Inert plan 2026-12-03.)
		local who
		if ns.framesResting and (walkCount.down or 0) <= 0 then
			by[region], ours[region], seenOn[region] = nil, nil, true
			return
		end
		who = Caller()
		by[region] = who
		ours[region] = who == ADDON_NAME or nil
		seenOn[region] = not ours[region] or nil
		if ours[region] then return Release(region) end
		local root = Detached(region) and FadedRoot(region)
		if root then
			local list = roots[root].list
			list[#list + 1] = region
			Take(region, root)
		end
	else
		ours[region] = nil
		seenOn[region] = nil
		Release(region)
	end
end
-- (The perf step fadestep, Dev/PerfTest.lua: parts it detaches from our own code
-- count as ours and are left alone, so it hands them over as another addon's.)
function ns.DetachedNotOurs(region)
	ours[region], by[region], seenOn[region] = nil, "test", true
end
ns.OnIgnoreParentAlpha = OnIgnore -- (Tools/offline/gryphons.lua: its stand-in has no shared methods)

-- Hooked once per kind of frame (each kind's methods are one table, shared).
-- (Every widget's SetIgnoreParentAlpha, ours and the game's: timed while
-- recording, made at the first call then, as this file loads before
-- Profiler.lua; not recording, one check. 2026-11-28 profiler audit.)
local function OnIgnoreHook(region, on)
	if ns.profiling then
		timedHooks.ignore = timedHooks.ignore or ns.Profiled("SetIgnoreParentAlpha hook", OnIgnore)
		return timedHooks.ignore(region, on)
	end
	return OnIgnore(region, on)
end

-- A model given something to show (its unit, creature or file) inside a faded
-- frame: one made after the walk, or come from a pool, taken at once. Cost: one
-- compare a call with nothing of ours faded; these run a few times per face.
local function OnModelSet(model)
	if busy or (walkCount.down or 0) <= 0 or taken[model] or not Usable(model) then return end
	NoteModel(model)
	local root = models[model] and Detached(model) and FadedRoot(model)
	if not root then return end
	local list = roots[root].list
	list[#list + 1] = model
	Take(model, root)
end
ns.OnModelSet = OnModelSet -- (Tools/offline/modelfade.lua: its stand-in has no shared methods)
local function OnModelSetHook(model)
	if (walkCount.down or 0) <= 0 then return end
	if ns.profiling then
		timedHooks.model = timedHooks.model or ns.Profiled("3D model set hook", OnModelSet)
		return timedHooks.model(model)
	end
	return OnModelSet(model)
end
-- One PortraitModels.lua takes over (ns.FollowModelAlpha): handed back first, or
-- the alpha it reads as its addon's would be our faded one.
function ns.LeaveModel(model)
	Release(model)
	models[model] = false
end

do
	local done = {}
	local function HookKind(object)
		local meta = type(object) == "table" and getmetatable(object)
		local methods = type(meta) == "table" and meta.__index
		if type(methods) == "table" and not done[methods] and type(methods.SetIgnoreParentAlpha) == "function" then
			done[methods] = true
			hooksecurefunc(methods, "SetIgnoreParentAlpha", OnIgnoreHook)
			if object.GetObjectType and MODEL_KINDS[object:GetObjectType()] then
				for _, name in ipairs({ "SetUnit", "SetCreature", "SetDisplayInfo", "SetModel" }) do
					if type(methods[name]) == "function" then hooksecurefunc(methods, name, OnModelSetHook) end
				end
			end
		end
	end
	local probe = CreateFrame("Frame")
	probe:Hide()
	HookKind(probe)
	for _, kind in ipairs({ "Button", "CheckButton", "StatusBar", "Cooldown", "Slider", "EditBox", "ScrollFrame",
		"MessageFrame", "SimpleHTML", "PlayerModel", "DressUpModel", "CinematicModel", "ModelScene" }) do
		local ok, frame = pcall(CreateFrame, kind, nil, probe)
		if ok then HookKind(frame) end
	end
	HookKind(probe:CreateTexture())
	HookKind(probe:CreateFontString())
	if probe.CreateLine then HookKind(probe:CreateLine()) end
end

-- For /cine why: the parts of a frame (or of the roots it stands for) that
-- ignore its alpha and are faded with it now. Each: { name, by, drawn } (drawn:
-- still showing while its frame is gone).
function ns.DetachedFor(owner)
	local out = {}
	for root, info in pairs(roots) do
		if info.owner == owner then
			local rootAlpha = AlphaOver(root)
			for _, region in ipairs(info.list) do
				if taken[region] then
					local alpha = region.GetEffectiveAlpha and Plain(region:GetEffectiveAlpha())
					out[#out + 1] = { name = NameOf(region), by = by[region],
						drawn = rootAlpha == 0 and alpha ~= nil and alpha > 0 and Plain(region:IsVisible()) == true }
				end
			end
		end
	end
	return out
end

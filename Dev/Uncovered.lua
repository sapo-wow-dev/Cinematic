-- Cinematic (dev copy only): /cine debug uncovered. Goes through everything
-- shown on the screen, at every depth, and lists what draws while nothing
-- fades it: no row's frame is it or above it (the LB prompt Forever's gamepad
-- UI hangs on the raid-style party frames' box, 2026-12-14: our rows fade
-- each member, not the box). Also a part that ignores its faded frame's
-- alpha (it stays bright as the frame goes).
--
--   /cine debug uncovered        look now, over a few frames; the list in the
--                                log (category "uncovered"), the new ones in chat
--   /cine debug uncovered list   every one seen across runs, to the log
--   /cine debug uncovered clear  forget them
--
-- What's on screen changes with where you are, so each run adds to a list
-- kept across sessions (CinematicDB.uncoveredSeen): when and in what
-- situation each was seen (gamepad UI, group, fight, CineMode, instance).
-- The game's export has its own check, offline: Tools/uncovered.py.
--
-- Left out: windows and tooltips (on purpose: ns.IsWindow), what you keep
-- shown (Advanced Frames) or a support file leaves alone, our own frames
-- (made while our code was on the call stack, below), and frames drawing
-- nothing (holders: what's inside them is looked at).
local ADDON_NAME, ns = ...

-- Our frames: made by a CreateFrame call in one of our files (the first
-- addon file on the call stack, the game's own Blizzard_ ones included: game
-- code we start, a LoadAddOn of the raid frames say, makes the game's).
-- Recorded from this file on (it's early in the dev .toc). The hook isn't
-- handed the frame: its global, else the parent's newest child. A frame made
-- with no parent and put somewhere later isn't caught (it shows as the
-- game's or unknown; FrameOwner's field taint may still tell).
local ours = setmetatable({}, { __mode = "k" })
ns.uncoveredOurs = ours
-- (Stand-ins of the game's frames a test makes: taken as the game's.)
local asGame = setmetatable({}, { __mode = "k" })
ns.uncoveredAsGame = asGame
local THIS_FILE = "Uncovered.lua"

local function MadeByUs(stack)
	-- (A secret string can't be read: the stack from a CreateFrame in a fight on
	-- Forever was one, "attempt to index local 'stack'", 2026-12-16. Not ours.)
	if type(stack) ~= "string" or (issecretvalue and issecretvalue(stack)) then return false end
	for line in stack:gmatch("[^\n]+") do
		if not line:find(THIS_FILE, 1, true) then
			local addon = line:match("AddOns[/\\]([^/\\]+)[/\\]")
			if addon then return addon == ADDON_NAME end
		end
	end
	return false
end
ns.UncoveredMadeByUs = MadeByUs -- (Tools/offline/uncovered.lua)

-- The parent's newest child. Every read of the parent is in here, run
-- protected: the game's own code (HealForever making the compact party frames,
-- 2026-12-23, qe3e8) passes a parent a tainted hook can't index at all
-- ("attempted to index a table that cannot be accessed while tainted", x100).
local function NewestChild(parent)
	local count = parent:GetNumChildren()
	if type(count) == "number" and count > 0 then
		return (select(count, parent:GetChildren()))
	end
end

function ns.UncoveredOnCreate(_, name, parent)
	local stack = type(debugstack) == "function" and debugstack(2, 6, 0)
	if not MadeByUs(stack) then return end
	local frame = type(name) == "string" and rawget(_G, name) or nil
	if type(frame) ~= "table" and type(parent) == "table" then
		local ok, child = pcall(NewestChild, parent)
		if ok then frame = child end
	end
	if type(frame) == "table" then ours[frame] = true end
end
hooksecurefunc("CreateFrame", function(...) ns.UncoveredOnCreate(...) end)

local VISITS_PER_SLICE = 400 -- frames looked at between yields
local GLOBALS_PER_SLICE = 1500 -- globals gone over between yields (the names for unnamed ones)
local MAX_DEPTH = 12
local MAX_CHAT = 12 -- new ones printed to chat; all in the log

local function Reachable(object)
	return ns.Reachable(object)
end

local function Flag(value)
	return ns.Flag(value)
end

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function Call(object, method, ...)
	local fn = object[method]
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(fn, object, ...)
	if ok then return a, b, c, d end
	return nil
end

-- A frame's children or regions, every one: Call keeps 4 answers, and run
-- q82c4's stand-ins, a frame's 5th child on, were never looked at.
local NONE = {}
local function List(object, method)
	local fn = object[method]
	if type(fn) ~= "function" then return NONE end
	local all = { pcall(fn, object) }
	if not all[1] then return NONE end
	table.remove(all, 1)
	return all
end

-- What a region draws, for the list: its atlas, file or text; nil if nothing.
local function Art(region)
	if not Flag(Call(region, "IsShown")) then return nil end
	local alpha = Call(region, "GetAlpha")
	if Plain(alpha) and alpha <= 0.01 then return nil end
	local kind = Call(region, "GetObjectType")
	if kind == "Texture" then
		local atlas = Call(region, "GetAtlas")
		if type(atlas) == "string" and atlas ~= "" then return "atlas " .. atlas end
		local file = Call(region, "GetTexture")
		if type(file) == "string" or type(file) == "number" then return "file " .. tostring(file) end
		return "color"
	elseif kind == "FontString" then
		local text = Call(region, "GetText")
		if issecretvalue and issecretvalue(text) then return "text (secret)" end
		if type(text) == "string" and text ~= "" then return ("text %q"):format(text:sub(1, 30)) end
	end
	return nil
end

-- The first thing a frame draws itself (its own regions), or nil.
local function DrawsSelf(frame)
	for _, region in ipairs(List(frame, "GetRegions")) do
		if type(region) == "table" and Reachable(region) then
			local art = Art(region)
			if art then return art end
		end
	end
	return nil
end

-- The key a frame has on its parent: its parentKey, else the parent's field
-- holding it (set from Lua: inputLegend.promptContainerFrame); nil if none.
local MAX_FIELDS = 200
local function KeyOn(step, parent)
	local key = Call(step, "GetParentKey")
	if type(key) == "string" then return key end
	if type(parent) ~= "table" or parent == UIParent then return nil end
	local looked = 0
	for k, v in pairs(parent) do
		looked = looked + 1
		if looked > MAX_FIELDS then break end
		if v == step and type(k) == "string" then return k end
	end
	return nil
end

-- A readable path: the nearest named frame, then each unnamed step by its key
-- on its parent (or its type).
local function PathOf(frame)
	local steps, step = {}, frame
	for _ = 1, MAX_DEPTH do
		local name = Call(step, "GetName")
		if type(name) == "string" then
			table.insert(steps, 1, name)
			return table.concat(steps, "."), step
		end
		local parent = Call(step, "GetParent")
		local key = KeyOn(step, parent)
		table.insert(steps, 1, key or ("?" .. tostring(Call(step, "GetObjectType") or "Frame")))
		if type(parent) ~= "table" then break end
		step = parent
	end
	return table.concat(steps, "."), nil
end

-- Whose: "game", an addon's folder, ours (nil: skip), or "?".
local function OwnerOf(frame, named)
	if asGame[frame] then return "game", "a test's stand-in" end
	if ours[frame] then return nil end
	local owner, how = ns.FrameOwner(frame)
	if owner == ADDON_NAME then return nil end
	if owner then return owner, how end
	-- (Not by UIParent: every top-level frame has it above.)
	if named and named ~= frame and named ~= UIParent then
		if ours[named] then return nil end
		owner, how = ns.FrameOwner(named)
		if owner == ADDON_NAME then return nil end
		if owner then return owner, "by " .. tostring(named:GetName()) .. ": " .. tostring(how) end
	end
	return "?", "nothing tells"
end

-- Faded by us, though not a row's frame (2026-12-16, run q9b1e listed them):
-- the XP and rep bars' slots, whose insides their stand-ins fade
-- (StatusBars.lua: the slots' own alpha is the game's), and parts we detach
-- to fade apart (ns.DetachWhileFading: the minimap header's art), and the
-- personal resource display's power bars the Personal resource bar row holds
-- (ignoring the display's alpha on purpose: run qcd67 listed PowerBar).
local function FadedByUs(object)
	if ns.IsOwnDetached and ns.IsOwnDetached(object) then return true end
	if ns.IsHeldPowerBar and ns.IsHeldPowerBar(object) then return true end
	local bars = ns.StatusBars
	if bars and bars.SLOTS then
		local name = Call(object, "GetName")
		for _, slot in ipairs(bars.SLOTS) do
			if name == slot then return true end
		end
	end
	return false
end
ns.UncoveredFadedByUs = FadedByUs -- (Tools/offline/uncovered.lua)

-- No place on screen (no points, as the bags' currency box before a bag
-- opens): draws nothing. A secret answer isn't taken for none.
local function Placed(frame)
	local fn = frame.GetRect
	if type(fn) ~= "function" then return true end
	local ok, left = pcall(fn, frame)
	return not ok or left ~= nil
end

local function Rect(frame)
	local left, bottom, width, height = Call(frame, "GetRect")
	if not (Plain(left) and Plain(bottom) and Plain(width) and Plain(height)) then return nil end
	return ("%dx%d at %d,%d"):format(width, height, left, bottom)
end

local function Situation()
	local parts = {}
	parts[#parts + 1] = ns.IsGamePadOn and ns.IsGamePadOn() and "gamepad" or "mouse"
	parts[#parts + 1] = IsInRaid() and "raid" or IsInGroup() and "party" or "solo"
	parts[#parts + 1] = InCombatLockdown() and "fight" or "calm"
	parts[#parts + 1] = ns.lastCinematic and "cine" or "nocine"
	local _, kind = IsInInstance()
	if type(kind) == "string" and kind ~= "none" then parts[#parts + 1] = kind end
	if UnitInVehicle and Flag(UnitInVehicle("player")) then parts[#parts + 1] = "vehicle" end
	return table.concat(parts, " ")
end

-- The walk. Each found: { frame, path, why, art, owner, how, rect, strata }.
-- counts: what was passed over, and why.
-- watch (a test's): frames to note as looked at, in counts.watched.
local function Walk(yield, watch)
	local found, counts = {}, { visited = 0, windows = 0, kept = 0, ours = 0, faded = 0, watched = {} }
	local leftAlone = ns.IsLeftAlone
	local ignored = ns.db and ns.db.ignoredFrames or {}
	-- (Each: frame, covered (a faded frame at or above it), depth, inside (a
	-- listed frame above it: what it draws is that one's line, but a faded
	-- frame inside still has its own, and its parts ignoring its fade).)
	local stack = {}
	for _, child in ipairs({ UIParent:GetChildren() }) do
		stack[#stack + 1] = { child, false, 1, false }
	end
	local function Report(frame, why, art)
		local path, named = PathOf(frame)
		local owner, how = OwnerOf(frame, named)
		if not owner then
			counts.ours = counts.ours + 1
			return
		end
		found[#found + 1] = { frame = frame, path = path, named = named, why = why, art = art, owner = owner,
			how = how, rect = Rect(frame), strata = Call(frame, "GetFrameStrata") }
	end
	while #stack > 0 do
		local item = table.remove(stack)
		local frame, covered, depth, inside = item[1], item[2], item[3], item[4]
		counts.visited = counts.visited + 1
		if watch and watch[frame] then counts.watched[frame] = true end
		if yield and counts.visited % VISITS_PER_SLICE == 0 then yield() end
		if Reachable(frame) and Flag(Call(frame, "IsVisible")) and frame ~= ns.letterbox then
			local name = Call(frame, "GetName")
			local strata = Call(frame, "GetFrameStrata")
			if ours[frame] then
				counts.ours = counts.ours + 1
			elseif type(name) == "string" and (ignored[name] or (leftAlone and leftAlone(name))) then
				counts.kept = counts.kept + 1
			elseif strata == "TOOLTIP" or (depth == 1 and ns.IsWindow and ns.IsWindow(frame, name)) then
				counts.windows = counts.windows + 1
			else
				local alpha = Call(frame, "GetEffectiveAlpha")
				local ignores = Flag(Call(frame, "IsIgnoringParentAlpha"))
				local faded = ns.IsFaded(frame) or FadedByUs(frame)
				local listed = false
				if covered and ignores and not faded then
					-- (Inside a faded frame, but its alpha doesn't follow.)
					local art = DrawsSelf(frame)
					if art then
						Report(frame, "ignores its faded parent's alpha", art)
						listed = true
					end
					covered = false
				end
				local here = covered or faded
				if here then
					counts.faded = counts.faded + 1
					-- Its own parts that ignore its alpha.
					for _, region in ipairs(List(frame, "GetRegions")) do
						if type(region) == "table" and Reachable(region) and Flag(Call(region, "IsIgnoringParentAlpha"))
							and not FadedByUs(region) then
							local art = Art(region)
							if art then Report(region, "a part ignoring its faded frame's alpha", art) end
						end
					end
				elseif not inside and not listed and not (Plain(alpha) and alpha <= 0.01) and Placed(frame) then
					local art = DrawsSelf(frame)
					if art then
						-- (What's inside goes with it in a fix: one line for a
						-- box and its icons, not ten. Still walked: a faded
						-- frame in it has its own lines. Run qcb4a's stand-ins
						-- weren't looked at with it cut off there.)
						Report(frame, "draws, nothing above it fades", art)
						listed = true
					end
				end
				if depth < MAX_DEPTH then
					-- (A faded frame starts afresh: inside it is covered, not "inside".)
					local childInside = not here and (inside or listed)
					for _, child in ipairs(List(frame, "GetChildren")) do
						if type(child) == "table" then
							stack[#stack + 1] = { child, here, depth + 1, childInside }
						end
					end
				end
			end
		end
	end
	return found, counts
end

-- How the walk sees each frame from UIParent down to this one: one line
-- each, for a test (or you) asking why a frame wasn't looked at or listed.
function ns.UncoveredExplain(frame)
	local chain, step = {}, frame
	for _ = 1, MAX_DEPTH + 2 do
		if type(step) ~= "table" or step == UIParent then break end
		table.insert(chain, 1, step)
		step = Call(step, "GetParent")
	end
	local lines = {}
	if step ~= UIParent then lines[1] = "not under UIParent (the walk starts there): top " .. tostring(chain[1]) end
	local leftAlone, ignored = ns.IsLeftAlone, ns.db and ns.db.ignoredFrames or {}
	for depth, each in ipairs(chain) do
		local name = Call(each, "GetName")
		local why = {}
		if not Reachable(each) then why[#why + 1] = "unreachable" end
		if not Flag(Call(each, "IsVisible")) then why[#why + 1] = "not visible" end
		if ours[each] then why[#why + 1] = "ours" end
		if type(name) == "string" and (ignored[name] or (leftAlone and leftAlone(name))) then why[#why + 1] = "kept" end
		if Call(each, "GetFrameStrata") == "TOOLTIP" then why[#why + 1] = "tooltip strata" end
		if depth == 1 and ns.IsWindow and ns.IsWindow(each, name) then why[#why + 1] = "a window" end
		if ns.IsFaded(each) then why[#why + 1] = "faded" end
		if Flag(Call(each, "IsIgnoringParentAlpha")) then why[#why + 1] = "ignores parent alpha" end
		local art = DrawsSelf(each)
		if art then why[#why + 1] = "draws " .. art end
		if depth > MAX_DEPTH then why[#why + 1] = "past the walk's depth" end
		lines[#lines + 1] = ("%d %s: %s"):format(depth, (PathOf(each)), #why > 0 and table.concat(why, ", ") or "-")
	end
	return lines
end

-- Names for the unnamed ones: a global table holding them two fields deep
-- (RaidTargetingFreeSelection.raidTargetingFooter.inputLegend), for it or an
-- unnamed frame above it.
local function NameFromGlobals(found, yield)
	local want = {}
	for _, item in ipairs(found) do
		if not Call(item.frame, "GetName") then
			local step, suffix = item.frame, {}
			for _ = 1, MAX_DEPTH do
				if type(step) ~= "table" or Call(step, "GetName") then break end
				want[step] = want[step] or {}
				table.insert(want[step], { item = item, suffix = table.concat(suffix, ".") })
				local parent = Call(step, "GetParent")
				table.insert(suffix, 1, KeyOn(step, parent) or "?")
				step = parent
			end
		end
	end
	if not next(want) then return end
	local function Hit(object, path)
		for _, each in ipairs(want[object]) do
			local item = each.item
			-- (The deepest hit names it best: the frame itself over an ancestor.)
			local depth = each.suffix == "" and 0 or select(2, each.suffix:gsub("%.", "")) + 1
			if not item.hint or depth < item.hintDepth then
				item.hint = each.suffix == "" and path or (path .. "." .. each.suffix)
				item.hintDepth = depth
			end
		end
	end
	local looked = 0
	for gname, value in pairs(_G) do
		looked = looked + 1
		if yield and looked % GLOBALS_PER_SLICE == 0 then yield() end
		if type(gname) == "string" and type(value) == "table" and value ~= _G then
			pcall(function()
				for k1, v1 in pairs(value) do
					if type(v1) == "table" and type(k1) == "string" then
						if want[v1] then Hit(v1, gname .. "." .. k1) end
						if not (Reachable(v1) == false and v1.GetObjectType) then
							for k2, v2 in pairs(v1) do
								if type(v2) == "table" and type(k2) == "string" and want[v2] then
									Hit(v2, gname .. "." .. k1 .. "." .. k2)
								end
							end
						end
					end
				end
			end)
		end
	end
end

local function KeyOf(item)
	return (item.hint or item.path) .. " | " .. tostring(item.art)
end

local function Line(item)
	return ("%s%s [%s: %s] %s, %s, strata %s, %s%s"):format(item.hint or item.path,
		item.hint and (" (" .. item.path .. ")") or "", tostring(item.owner), tostring(item.how), item.why,
		tostring(item.art), tostring(item.strata), item.rect or "no size", item.new and ", NEW" or "")
end

local function Save(found, situation)
	CinematicDB.uncoveredSeen = CinematicDB.uncoveredSeen or {}
	local seen = CinematicDB.uncoveredSeen
	local stamp = date("%Y-%m-%d %H:%M")
	local new = 0
	for _, item in ipairs(found) do
		local key = KeyOf(item)
		local saved = seen[key]
		if not saved then
			saved = { first = stamp, times = 0, where = {}, owner = item.owner, why = item.why }
			seen[key] = saved
			item.new = true
			new = new + 1
		end
		saved.last, saved.times = stamp, saved.times + 1
		saved.where[situation] = true
		saved.rect = item.rect
	end
	return new
end

local running
-- Runs the look; done(result) after. result: { found, counts, new, situation,
-- ms (the Lua work, summed over its slices), slices, maxSlice }. opts.now:
-- all at once (offline checks, the kit test's stand-ins); opts.noSave: the
-- kept list left as it was (stand-ins).
function ns.FindUncovered(done, opts)
	opts = opts or {}
	local now = opts.now
	if running then
		ns.Print("uncovered: a look is already running")
		return false
	end
	local result = { slices = 0, ms = 0, maxSlice = 0 }
	local co = coroutine.create(function()
		local yield = not now and coroutine.yield or nil
		local found, counts = Walk(yield, opts.watch)
		NameFromGlobals(found, yield)
		result.found, result.counts = found, counts
	end)
	local function Finish()
		running = nil
		result.situation = Situation()
		result.new = not opts.noSave and Save(result.found, result.situation) or 0
		if done then done(result) end
	end
	local function Step()
		local start = debugprofilestop()
		local ok, err = coroutine.resume(co)
		local spent = debugprofilestop() - start
		result.ms = result.ms + spent
		if spent > result.maxSlice then result.maxSlice = spent end
		result.slices = result.slices + 1
		if not ok then
			running = nil
			ns.Print("uncovered: stopped by an error: " .. tostring(err))
			ns.Log("uncovered", "error: " .. tostring(err))
			return true
		end
		if coroutine.status(co) == "dead" then
			Finish()
			return true
		end
		return false
	end
	running = true
	if now then
		while not Step() do end
		return true
	end
	local driver = CreateFrame("Frame")
	driver:SetScript("OnUpdate", function(self)
		if Step() then self:SetScript("OnUpdate", nil) end
	end)
	return true
end

local function Report(result)
	local found, counts = result.found or {}, result.counts or {}
	ns.Log("uncovered", ("situation: %s; %d found (%d new), looked at %d frames (%d inside faded ones), passed over " ..
		"%d windows/tooltips, %d kept shown or left alone, %d of ours; %.1f ms over %d frames (most in one %.1f)"):format(
		result.situation, #found, result.new or 0, counts.visited or 0, counts.faded or 0, counts.windows or 0,
		counts.kept or 0, counts.ours or 0, result.ms, result.slices, result.maxSlice))
	table.sort(found, function(a, b)
		if (a.new or false) ~= (b.new or false) then return a.new == true end
		return (a.hint or a.path) < (b.hint or b.path)
	end)
	for _, item in ipairs(found) do ns.Log("uncovered", "  " .. Line(item)) end
	local total = 0
	for _ in pairs(CinematicDB.uncoveredSeen or {}) do total = total + 1 end
	ns.Print(("uncovered: %d drawing with nothing fading them here (%d new), %d seen across runs. Each in the log " ..
		"(/reload to save it)."):format(#found, result.new or 0, total))
	local shown = 0
	for _, item in ipairs(found) do
		if item.new and shown < MAX_CHAT then
			shown = shown + 1
			print("  " .. Line(item))
		end
	end
end

function ns.ReportUncovered(arg)
	local what = (arg or ""):match("^uncovered%s*(.-)%s*$") or ""
	if what == "clear" then
		CinematicDB.uncoveredSeen = nil
		ns.Print("uncovered: list cleared")
	elseif what == "list" then
		local keys = {}
		for key in pairs(CinematicDB.uncoveredSeen or {}) do keys[#keys + 1] = key end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local saved = CinematicDB.uncoveredSeen[key]
			local where = {}
			for each in pairs(saved.where or {}) do where[#where + 1] = each end
			table.sort(where)
			ns.Log("uncovered", ("  %s [%s] %s; seen %d times, %s to %s, in: %s"):format(key, tostring(saved.owner),
				tostring(saved.why), saved.times or 0, tostring(saved.first), tostring(saved.last),
				table.concat(where, "; ")))
		end
		ns.Print(("uncovered: %d seen across runs, listed in the log (/reload to save it)"):format(#keys))
	else
		ns.Print("uncovered: looking (a few frames)...")
		ns.FindUncovered(Report)
	end
end

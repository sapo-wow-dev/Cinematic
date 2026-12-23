-- Cinematic: Support Lab, the engine (dev copy only). One call, ns.SupportLab.Learn,
-- reads another addon with several clues at once, lets them vote on each of its
-- frames and hands back a draft: which frames are sure, which need a person's
-- word, which are left alone. ns.SupportLab.Rebuild does the same for an addon we
-- already support and compares the draft with our hand-written support.
-- Plan: Tools/addon-support-2-plan.md. Page: Dev/SupportLabPage.lua.
--
-- Clues (each only reads; nothing is written to another addon's frame):
--   code      frame names the addon's own files create (Dev/SupportLabCode.lua,
--             made by Tools/supportlab/export.py: the game can't read files)
--   screen    the frame census: shown, size, refuses addon code, whose it is
--   names     the frame guesser's row for it, and window / helper words
--   mouse     the hover recorder: a frame that shows only under the mouse
--   lookalike the nearest supported addon's rows: a frame named like one of its
--   settings  the addon's saved table: a mouseover / fade setting means it fades itself
--   conflicts the CVars it sets (named for the Conflicts page, no vote)
--   proof     the addon kit's last judgement of this addon (read from its log, no vote)
-- Cost: nothing at login; a Learn is one census (sliced, 1.5 ms a frame) plus a
-- pass over that addon's frames. Records are dropped by SL.Clear.
local _, ns = ...
local SL = {}
ns.SupportLab = SL

SL.CLUES = {
	{ key = "code", label = "Code" }, { key = "screen", label = "Screen" }, { key = "names", label = "Names" },
	{ key = "mouse", label = "Mouse" }, { key = "lookalike", label = "Look-alike" }, { key = "settings", label = "Settings" },
	{ key = "conflicts", label = "Conflicts" }, { key = "proof", label = "Proof" },
}
-- Clue weights; Tools/supportlab/fit.py can write ns.SUPPORTLAB_WEIGHTS (equal till then).
local function Weight(clue)
	if clue == "person" then return 3 end -- a person's answer counts three
	local w = ns.SUPPORTLAB_WEIGHTS
	return w and w[clue] or 1
end

local WINDOW = {
	"Options", "Settings", "Config", "Setup", "Window", "Dialog", "Popup", "Tooltip", "Welcome", "Wizard", "Guide",
	"Editor", "Panel", "Proxy", "Owner", "Catcher", "Capture", "Helper", "Template", "Gallery", "Dev", "Tutorial",
	"Profiler", "Search", "Report", "Sizer", "Diagram", "Integration", "Toast", "Pane", "Keybind", "Binding",
	"MinimapButton", "AutoComplete", "Header", "Mover",
}
function SL.IsWindowName(name, addon)
	-- (the addon's own name isn't evidence: Guidelime has "Guide" in it)
	if addon and #addon > 0 and name:sub(1, #addon):lower() == addon:lower() then name = name:sub(#addon + 1) end
	for _, word in ipairs(WINDOW) do
		if name:find(word, 1, true) then return true end
	end
	return false
end

-- The folders that are this addon: its own, and the ones named after it (suites).
local function Folders(addon)
	local set = {}
	local n = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0
	for i = 1, n do
		local name = C_AddOns.GetAddOnInfo(i)
		if type(name) == "string" and (name == addon or name:find("^" .. addon .. "[_%u]") ) and ns.AddOnLoaded(name) then
			set[name] = true
		end
	end
	if ns.AddOnLoaded(addon) then set[addon] = true end
	return set
end

-- Which of our rows already cover a frame by name (hand-written support).
local function HandRow(addon, name)
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == addon or known.suite == addon then
			for _, n in ipairs(known.names or {}) do
				if n == name then return known end
			end
			for _, p in ipairs(known.patterns or {}) do
				local ok, hit = pcall(string.find, name, p)
				if ok and hit then return known end
			end
		end
	end
end
SL.HandRow = HandRow

-- Is this frame, or a parent of it, one our support already follows? (ns.IsFaded: the game's own list)
local function Followed(frame)
	local up, depth = frame, 0
	while up and depth < 8 do
		if ns.IsFaded and ns.IsFaded(up) then return true end
		up = up.GetParent and up:GetParent() or nil
		depth = depth + 1
	end
	return false
end

-- A frame our hand rows already cover by its parent (a unit button under a group header) or by
-- its numbered sibling (Raid1 handled, Raid3 is the same kind). Not an extra.
local function Covered(addon, c)
	local rec = c.rec
	if rec and rec.followed ~= nil then
		if rec.followed then return true end
	elseif rec and rec.frame and Followed(rec.frame) then
		return true
	end
	local chain = c.rec and c.rec.chain
	if chain and chain ~= "" then
		for anc in chain:gmatch("[^<]+") do
			if anc ~= "?" and HandRow(addon, anc) then return true end
		end
	end
	local stem = c.name:match("^(.-)%d+$")
	if stem and stem ~= "" then
		for _, known in ipairs(ns.ADDON_FRAMES) do
			if known.addon == addon or known.suite == addon then
				for _, n in ipairs(known.names or {}) do
					if n:sub(1, #stem) == stem then return true end
				end
			end
		end
	end
	return false
end

-- Look-alike: the supported family's rows, as word suffixes ("Bar", "Tracker").
local function FamilySuffixes(family)
	local out = {}
	if not family or family == "" then return out end
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == family then
			for _, n in ipairs(known.names or {}) do
				local tail = n:gsub("^" .. family, ""):gsub("%d+$", "")
				if #tail >= 3 then out[tail] = known.follows or true end
			end
		end
	end
	return out
end

local function SettingsTrap(code)
	-- a saved table with a mouseover / fade / alpha switch: the addon fades itself
	local hits = {}
	for _, var in ipairs(code and code.saved or {}) do
		local t = rawget(_G, var)
		local seen = 0
		local function Walk(tbl, depth)
			if type(tbl) ~= "table" or depth > 3 or seen > 400 then return end
			for k, v in pairs(tbl) do
				seen = seen + 1
				if type(k) == "string" and (k:lower():find("mouseover") or k:lower():find("fadeout") or k:lower():find("fadein")
					or k:lower():find("combatfade") or k:lower():find("hideoutofcombat")) and type(v) ~= "table" then
					hits[#hits + 1] = k .. "=" .. tostring(v)
					if #hits >= 4 then return end
				elseif type(v) == "table" then
					Walk(v, depth + 1)
				end
			end
		end
		Walk(t, 0)
	end
	return hits
end

-- One frame's votes -> verdict. votes[clue] = { act = "handle"|"leave", row =, why = }
local function Fuse(cand)
	local handle, leave, rows = 0, 0, {}
	local who = {}
	for clue, v in pairs(cand.votes) do
		local w = Weight(clue) * (v.w or 1) -- (a window word counts double: windows draw too)
		if v.act == "handle" then handle = handle + w elseif v.act == "leave" then leave = leave + w end
		if v.act == "handle" and v.row then rows[v.row] = (rows[v.row] or 0) + w end
		who[#who + 1] = clue
	end
	local row, best = nil, 0
	for r, w in pairs(rows) do
		if w > best then row, best = r, w end
	end
	cand.row = row
	cand.handle, cand.leave = handle, leave
	if leave > handle then
		cand.verdict = "leave"
	elseif handle >= 2 and leave == 0 then
		cand.verdict = "sure"
	elseif handle == 0 then
		cand.verdict = "leave" -- nobody spoke for it
	else
		cand.verdict = "ask"
	end
	-- A frame only the code names, with nothing live to back it, is asked about wrongly 85% of the time
	-- (replay of run 9: 14 of 95 were ones our hand support handles). It waits under "later": put the addon
	-- in use and Learn again, and the screen can speak for it.
	if cand.verdict == "ask" and not (cand.votes.screen or cand.votes.size or cand.votes.mouse or cand.votes.person) then
		cand.verdict, cand.later = "leave", true
	end
	-- A person's answer settles it: the other clues only ask when nobody has.
	if cand.votes.person then cand.verdict, cand.later = (cand.votes.person.act == "handle") and "sure" or "leave", nil end
	table.sort(who)
	cand.clues = who
end

-- Learn an addon. done(draft). opts.sync is for the offline tests.
-- opts.records = { [folder] = { record, ... } }: a recorded census (Tools/supportlab/replay.py), no game needed.
-- draft = { addon, at, frames = { {name, verdict, row, votes, clues, shown, hover} },
--           traps = { {key, text} }, cvars = {}, counts = { sure, ask, leave }, ms }
function SL.Learn(addon, done, opts)
	opts = opts or {}
	local code = ns.SUPPORTLAB_CODE and ns.SUPPORTLAB_CODE[addon]
	local folders = opts.folders or Folders(addon) -- (opts.folders: the offline tests)
	if not next(folders) then
		if done then done(nil, "not loaded") end
		return false
	end
	local started = debugprofilestop()
	local function Work(result, err)
		if not result then
			if done then done(nil, err) end
			return
		end
		local cands, byName = {}, {}
		local function Cand(name)
			local c = byName[name]
			if not c then
				c = { name = name, votes = {} }
				byName[name] = c
				cands[#cands + 1] = c
			end
			return c
		end
		local codeNames = {}
		for _, n in ipairs(code and code.names or {}) do codeNames[n] = true end
		local suffixes = FamilySuffixes(code and code.family)

		for _, folder in ipairs((function() local l = {} for f in pairs(folders) do l[#l + 1] = f end table.sort(l) return l end)()) do
			for _, rec in ipairs(result.byAddon[folder] or {}) do
				if rec.named and rec.name and rec.name ~= "?" then
					local c = Cand(rec.name)
					c.shown, c.rec = rec.shown, rec
					c.w, c.h = rec.w, rec.h
					c.hover = rec.reveal == "hover"
					-- screen
					if rec.refuses then
						c.votes.screen = { act = "leave", why = "refuses addon code" }
					elseif rec.shown and rec.w and rec.h and rec.w >= 20 and rec.h >= 12 then
						c.votes.screen = { act = "handle", row = rec.row, why = "draws on screen" }
					elseif rec.shown == false and rec.w and rec.h and rec.w >= 20 and rec.h >= 12 then
						c.votes.size = { act = "handle", row = rec.row, why = "real size, hidden now" }
					end -- (a 1x1 frame says nothing: holders are 1x1 and hand support has rows on them)
					-- names
					if SL.IsWindowName(rec.name, addon) then
						c.votes.names = { act = "leave", w = 2, why = "window or helper word" }
					elseif rec.row and ns.RowLabel and ns.RowLabel(rec.row) then
						c.votes.names = { act = "handle", row = rec.row, why = rec.rowWhy }
					end
					-- structure: where the frame sits (replay of run 9: the pieces and the frames inside game windows
					-- were the wrong Sures; the ones we handle hang from nothing or from UIParent)
					do
						local p = addon:sub(1, 5):lower()
						local own, foreign
						for tok in (rec.chain or ""):gmatch("[^<]+") do
							if tok:lower():sub(1, #p) == p then own = tok
							elseif tok ~= "UIParent" and tok ~= "?" and not tok:find(".", 1, true) then foreign = tok end
						end
						if foreign then
							c.votes.structure = { act = "leave", w = 2, why = "inside the game's " .. foreign }
						elseif own then
							c.votes.structure = { act = "leave", w = 2, why = "a piece of its " .. own }
						end
						if rec.name:lower():sub(1, #p) ~= p then
							c.votes.prefix = { act = "leave", why = "its name doesn't start with the addon's" }
						end
					end
					-- mouse
					if c.hover then c.votes.mouse = { act = "handle", why = "shows only under the mouse" } end
				end
			end
		end
		-- code: names its files create (some not made yet)
		for name in pairs(codeNames) do
			if byName[name] or not name:find("%d$") then
				local c = Cand(name)
				if SL.IsWindowName(name, addon) then
					c.votes.code = { act = "leave", w = 2, why = "window word in its code name" }
				else
					c.votes.code = { act = "handle", why = "its code creates it" }
				end
				c.made = byName[name] and byName[name].rec ~= nil or c.rec ~= nil
			end
		end
		-- look-alike
		for _, c in ipairs(cands) do
			local tail = c.name:gsub("^" .. addon, ""):gsub("%d+$", "")
			local fam = suffixes[tail]
			if fam and #tail >= 3 then
				c.votes.lookalike = { act = "handle", row = type(fam) == "string" and fam or nil, why = "named like " .. tostring(code.family) .. "'s " .. tail }
			end
		end
		-- Raid cells, bar buttons: Name1, Name2... three of each kind are enough to decide the kind
		local perKind, kept, dropped = {}, {}, 0
		for _, c in ipairs(cands) do
			local kind = c.name:match("^(.-)%d+$")
			if kind and #kind >= 4 then
				perKind[kind] = (perKind[kind] or 0) + 1
				if perKind[kind] > 3 then dropped = dropped + 1 else kept[#kept + 1] = c end
			else
				kept[#kept + 1] = c
			end
		end
		cands = kept
		for _, k in ipairs(cands) do -- what the replay can't ask the game: kept with the record
			local rec = k.rec
			if rec and rec.frame then
				rec.followed = Followed(rec.frame)
				rec.left = ns.IsLeftAloneFrame and ns.IsLeftAloneFrame(rec.frame) and true or false
			end
		end
		local traps = {}
		local fades = SettingsTrap(code)
		if #fades > 0 then
			traps[#traps + 1] = { key = "followOwn", text = "Fades itself", why = table.concat(fades, ", ") }
		end
		local cvars = code and code.cvars or {}
		for _, c in ipairs(cands) do Fuse(c) end
		for _, c in ipairs(cands) do
			if c.hover and c.verdict ~= "leave" then
				traps[#traps + 1] = { key = "hoverByRect", text = "Hover target: " .. c.name, why = "shows only under the mouse" }
			end
		end
		table.sort(cands, function(a, b)
			if a.verdict ~= b.verdict then
				local order = { sure = 1, ask = 2, leave = 3 }
				return order[a.verdict] < order[b.verdict]
			end
			return a.name < b.name
		end)
		local counts = { sure = 0, ask = 0, leave = 0, later = 0 }
		for _, c in ipairs(cands) do
			counts[c.verdict] = counts[c.verdict] + 1
			if c.later then counts.later = counts.later + 1 end
		end
		local seen = 0
		for folder in pairs(folders) do seen = seen + #(result.byAddon[folder] or {}) end
		local draft = { addon = addon, seen = seen, at = time and time() or 0, frames = cands, traps = traps, cvars = cvars, counts = counts,
			family = code and code.family, collapsed = dropped, ms = debugprofilestop() - started, folders = folders, proof = SL.ProofOf and SL.ProofOf(addon) }
		SL.drafts = SL.drafts or {}
		SL.drafts[addon] = draft
		if done then done(draft) end
	end
	if opts.records then
		Work({ byAddon = opts.records })
		return true
	end
	return ns.CensusRun({ addons = folders, sync = opts.sync }, Work)
end

-- Compare a draft with our hand-written support. Per frame: Same, Differs,
-- Missed (hand handles it, the draft doesn't decide), Extra (draft handles it,
-- the hand file has nothing), Asked (draft is unsure, hand has a row).
-- Whole-UI suites: too much of them is made later or by logic to draft from a scan.
local SUITES = { EllesmereUI = true, ElvUI = true, DaylightUI = true, ["ElvUI_Forever"] = true }

-- Rows are compared when both name one.
function SL.Compare(draft)
	local out = { addon = draft.addon, same = 0, differs = 0, missed = 0, extra = 0, asked = 0, right = 0, lines = {} }
	local function Add(kind, c, hand, note)
		out[kind] = out[kind] + 1
		out.lines[#out.lines + 1] = { kind = kind, name = c.name, hand = hand, auto = c.verdict, row = c.row, note = note,
			votes = c.votes and SL.Explain(c) or nil,
			seen = c.rec and ("%s %sx%s"):format(c.rec.shown and "shown" or c.rec.shown == false and "hidden" or "?", tostring(c.rec.w), tostring(c.rec.h)) or "no frame" }
	end
	for _, c in ipairs(draft.frames) do
		local known = HandRow(draft.addon, c.name)
		local left = c.rec and (c.rec.left ~= nil and c.rec.left or (c.rec.frame and ns.IsLeftAloneFrame and ns.IsLeftAloneFrame(c.rec.frame)))
		local hand = known and "row" or left and "leave" or nil
		if hand == "row" then
			if c.verdict == "sure" then
				if known.follows and c.row and known.follows ~= c.row then
					Add("differs", c, "row " .. known.follows, "other row: " .. c.row)
				else
					Add("same", c, "row " .. (known.follows or "own"))
				end
			elseif c.verdict == "ask" then
				-- an ask is right when the row it suggests is the one the hand file gives
				if c.row and not (known.follows and known.follows ~= c.row) then out.right = out.right + 1 end
				Add("asked", c, "row", c.leave > 0 and "the clues disagree" or "only one clue spoke")
			else
				Add("missed", c, "row", c.later and "named in the code, not on screen" or "draft leaves it alone")
			end
		elseif hand == "leave" then
			if c.verdict == "sure" then
				Add("differs", c, "leave", "draft handles it")
			else
				Add("same", c, "leave")
			end
		elseif c.verdict == "sure" then
			if Covered(draft.addon, c) then
				out.covered = (out.covered or 0) + 1 -- a piece of a frame our rows already handle
			else
				Add("extra", c, nil, "nobody decided it")
			end
		end
	end
	-- hand-written names the census never saw (not made yet, or not found): the draft can't
	-- decide a frame it doesn't have
	local have = {}
	for _, c in ipairs(draft.frames) do have[c.name] = true end
	out.unseen = 0
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == draft.addon or known.suite == draft.addon then
			for _, n in ipairs(known.names or {}) do
				if not have[n] then
					out.unseen = out.unseen + 1
					Add("missed", { name = n, verdict = "unseen" }, "row", "not made yet")
				end
			end
		end
	end
	local denom = out.same + out.differs + out.missed + out.asked
	out.score = denom > 0 and math.floor(100 * out.same / denom + 0.5) or nil
	-- whole-UI suites stay hand-written (plan 2.3): shown as Needs a person, outside the score
	if SUITES[draft.addon] then out.score, out.suite = nil, true end
	SL.compares = SL.compares or {}
	SL.compares[draft.addon] = out
	return out
end

-- Learn, then compare: the test of the tool.
function SL.Rebuild(addon, done, opts)
	return SL.Learn(addon, function(draft, err)
		if not draft then if done then done(nil, nil, err) end return end
		local cmp = SL.Compare(draft)
		if done then done(draft, cmp) end
	end, opts)
end

-- Every supported addon that is loaded (a suite's sub-addons count as one).
function SL.RebuildList()
	local seen, list = {}, {}
	for _, listOf in ipairs({ ns.ADDON_FRAMES, ns.ADDON_NOTES }) do
		for _, known in ipairs(listOf) do
			local a = known.suite or known.addon
			if a and not seen[a] and ns.AddOnLoaded(a) then
				seen[a] = true
				list[#list + 1] = a
			end
		end
	end
	table.sort(list)
	return list
end

-- The pick screen's list: every installed addon but Cinematic's own and the game's, loaded or off.
-- entries = { { name =, loaded = }, ... } (SL.Installed() reads them from the game; the offline
-- tests hand them in). kind: "suite" (stays hand-written), "ok" (we support it), "new" (we have
-- its code data), "nodata" (we have not read it). Cost: one pass over the addon list per refresh.
function SL.Installed()
	if SL.entriesOverride then return SL.entriesOverride end
	local out = {}
	local GetNum = C_AddOns and C_AddOns.GetNumAddOns or _G.GetNumAddOns
	local GetInfo = C_AddOns and C_AddOns.GetAddOnInfo or _G.GetAddOnInfo
	local okN, count = pcall(GetNum)
	for i = 1, (okN and type(count) == "number" and count or 0) do
		local name = GetInfo(i)
		if type(name) == "string" and not name:find("^Cinematic") and not name:find("^Blizzard_") then
			out[#out + 1] = { name = name, loaded = ns.AddOnLoaded(name) and true or false }
		end
	end
	return out
end

function SL.KindOf(name)
	if SUITES[name] then return "suite" end
	if ns.IsSupportedAddon(name) then return "ok" end
	if ns.SUPPORTLAB_CODE and ns.SUPPORTLAB_CODE[name] then return "new" end
	return "nodata"
end

local function InStatus(item, status)
	if status == "all" then return true end
	if status == "scored" then return item.kind == "ok" and item.score ~= nil end
	if status == "unscored" then return item.kind == "ok" and item.score == nil end
	return item.kind == status
end

-- entries + the picked mode ("add" | "test"), where ("loaded" | "off" | "all"), status and a name
-- search -> { rows =, counts = { add, test, where = {loaded, off, all}, status = {key = n} },
-- empty = nil | { line =, link = "off" | "clear" | "mode", mode = } }
function SL.Pick(entries, mode, where, status, query)
	local items = {}
	for _, e in ipairs(entries) do
		local kind = SL.KindOf(e.name)
		local cmp = SL.compares and SL.compares[e.name]
		items[#items + 1] = { addon = e.name, loaded = e.loaded, kind = kind,
			score = cmp and not cmp.suite and cmp.score or nil, suite = kind == "suite" }
	end
	table.sort(items, function(a, b) return a.addon:lower() < b.addon:lower() end)
	local function InMode(it, m) return (m == "add") == (it.kind == "new" or it.kind == "nodata") end
	local out = { rows = {}, counts = { add = 0, test = 0, where = { loaded = 0, off = 0, all = 0 }, status = {} } }
	local q = (query or ""):lower()
	local inMode, other = 0, 0
	for _, it in ipairs(items) do
		if InMode(it, "add") then out.counts.add = out.counts.add + 1 else out.counts.test = out.counts.test + 1 end
		if InMode(it, mode) then
			inMode = inMode + 1
			local named = q == "" or it.addon:lower():find(q, 1, true)
			if named then
				local w = it.loaded and "loaded" or "off"
				out.counts.where[w] = out.counts.where[w] + 1
				out.counts.where.all = out.counts.where.all + 1
				if where == "all" or where == w then
					for _, key in ipairs({ "all", "new", "nodata", "scored", "unscored", "suite" }) do
						if InStatus(it, key) then out.counts.status[key] = (out.counts.status[key] or 0) + 1 end
					end
					if InStatus(it, status) then out.rows[#out.rows + 1] = it end
				end
			end
		else
			other = other + 1
		end
	end
	if #items == 0 then
		out.empty = { line = "No other addons are installed" }
	elseif #out.rows == 0 then
		if inMode == 0 then
			if mode == "add" then
				out.empty = { line = other > 0 and "Every addon is already supported" or "Nothing to add", link = other > 0 and "mode" or nil, mode = "test" }
			else
				out.empty = { line = "No supported addons are installed", link = other > 0 and "mode" or nil, mode = "add" }
			end
		elseif where == "loaded" and out.counts.where.loaded == 0 and (q == "" and status == "all") then
			out.empty = { line = mode == "add" and "No new addons are loaded" or "No supported addons are loaded", link = "off" }
		else
			out.empty = { line = "Nothing matches", link = "clear" }
		end
	end
	return out
end

-- The mode a first visit opens on: Add support, unless only supported addons are loaded.
function SL.DefaultMode(entries)
	local loadedAdd, loadedTest = false, false
	for _, e in ipairs(entries) do
		if e.loaded then
			local k = SL.KindOf(e.name)
			if k == "new" or k == "nodata" then loadedAdd = true else loadedTest = true end
		end
	end
	return (loadedAdd or not loadedTest) and "add" or "test"
end

-- Our decision log for a frame, in words.
function SL.Explain(c)
	local lines = {}
	for clue, v in pairs(c.votes) do
		lines[#lines + 1] = ("%s: %s%s"):format(clue, v.act, v.why and (" (" .. v.why .. ")") or "")
	end
	table.sort(lines)
	return table.concat(lines, "; ")
end

-- A session-only answer to an Ask: a person's vote counts three.
function SL.Answer(draft, name, act, row)
	for _, c in ipairs(draft.frames) do
		if c.name == name then
			c.votes.person = { act = act, row = row, why = "your answer" }
			Fuse(c)
			-- recount
			draft.counts = { sure = 0, ask = 0, leave = 0 }
			for _, f in ipairs(draft.frames) do draft.counts[f.verdict] = draft.counts[f.verdict] + 1 end
			return c
		end
	end
end

-- Try: turn the sure frames on as added frames (FrameMaps.lua; saved like any added
-- frame, so Undo takes them off).
function SL.Try(draft)
	local n = 0
	draft.tried = draft.tried or {}
	for _, c in ipairs(draft.frames) do
		if c.verdict == "sure" and c.rec and c.rec.frame then
			-- one the player already has is theirs: Try leaves it, and Undo never takes it off
			local had = ns.db and ns.db.extraFrames and ns.db.extraFrames[c.name]
			local ok = ns.FrameMapAccept(draft.addon, c.name, c.row)
			if ok and not had then draft.tried[c.name] = true n = n + 1 end
		end
	end
	return n
end
function SL.Undo(draft)
	for name in pairs(draft.tried or {}) do ns.FrameMapRemove(draft.addon, name) end
	draft.tried = nil
end

-- Save the draft where Tools/supportlab/write.py reads it: CinematicDB.supportLab[addon].
-- Lines: name|verdict|row|clues (plain text, nothing else).
function SL.Save(draft)
	local db = _G.CinematicDB
	if not db then return end
	db.supportLab = db.supportLab or {}
	local lines = {}
	for _, c in ipairs(draft.frames) do
		if c.verdict ~= "leave" or c.votes.person then
			lines[#lines + 1] = ("%s|%s|%s|%s"):format(c.name, c.verdict, c.row or "", table.concat(c.clues, ","))
		else
			lines[#lines + 1] = ("%s|leave||%s"):format(c.name, table.concat(c.clues, ","))
		end
	end
	for _, t in ipairs(draft.traps) do lines[#lines + 1] = ("@%s|%s"):format(t.key, t.why or "") end
	db.supportLab[draft.addon] = { at = draft.at, family = draft.family, lines = lines }
end

-- The addon kit's last word on this addon, when it has run (CinematicDB.addonKit*Log).
function SL.ProofOf(addon)
	local db = _G.CinematicDB
	if not db then return nil end
	local best
	for key, log in pairs(db) do
		if type(key) == "string" and key:find("^addonKitR.*_" .. addon .. "Log$") and type(log) == "table" then
			best = log
		end
	end
	return best and { lines = #best } or nil
end

function SL.Clear()
	SL.drafts, SL.compares = nil, nil
end

-- Support Lab (Dev/SupportLab.lua): the clues vote, the verdicts, the compare with
-- hand-written support, a person's answer, Try / Undo, the saved draft.
--   python -I Tools/offline/run.py Tools/offline/supportlab.lua < /dev/null
local load = dofile("Tools/offline/load.lua")
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. " (" .. tostring(got) .. ")")
end

for _, client in ipairs({ "forever", "retail" }) do
	local ns, wow = load(client, "CinematicDev.toc")
	print("-- " .. client)
	local SL = ns.SupportLab
	Check("the engine is there", type(SL) == "table" and type(SL.Learn) == "function", true)

	local realOwner = ns.FrameOwner
	ns.FrameOwner = function(frame)
		local name = frame:GetName()
		if name and name:find("^LabAddon") then return "LabAddon", "made by it" end
		return realOwner(frame)
	end
	wow.Fire("ADDON_LOADED", "LabAddon")
	local function Make(name, w, h, shown)
		local f = CreateFrame("Frame", name, UIParent)
		f:SetSize(w, h)
		if shown == false then f:Hide() end
		return f
	end
	local bar = Make("LabAddonPlayerFrame", 200, 40)
	Make("LabAddonOptionsWindow", 300, 300)
	Make("LabAddonKeyProxy", 1, 1)
	Make("LabAddonThing", 100, 30) -- one clue only: the screen's
	Make("LabAddonHidden", 100, 30, false)
	Make("LabAddonPlayerFrameCell1", 60, 20):SetParent(bar) -- a piece of a frame our row handles
	local followed = Make("LabAddonFollowedByRule", 80, 30) -- followed by a name rule, not an ADDON_FRAMES row
	local realIsFaded = ns.IsFaded
	ns.IsFaded = function(fr) return fr == followed or (realIsFaded and realIsFaded(fr)) end

	ns.SUPPORTLAB_CODE = ns.SUPPORTLAB_CODE or {}
	ns.SUPPORTLAB_CODE.LabAddon = { names = { "LabAddonPlayerFrame", "LabAddonOptionsWindow", "LabAddonNotMadeYet" },
		libs = {}, saved = {}, cvars = { "foo" }, family = "" }

	local draft
	SL.Learn("LabAddon", function(d) draft = d end, { sync = true, folders = { LabAddon = true } })
	Check("a draft", type(draft), "table")
	local by = {}
	for _, c in ipairs(draft and draft.frames or {}) do by[c.name] = c end
	Check("a bar with a row word and a screen presence is sure", by.LabAddonPlayerFrame and by.LabAddonPlayerFrame.verdict, "sure")
	Check("an options window is left alone", by.LabAddonOptionsWindow and by.LabAddonOptionsWindow.verdict, "leave")
	Check("a 1x1 helper is left alone", by.LabAddonKeyProxy and by.LabAddonKeyProxy.verdict, "leave")
	Check("one clue alone is an ask", by.LabAddonThing and by.LabAddonThing.verdict, "ask")
	Check("a name its code creates but isn't made yet is listed", by.LabAddonNotMadeYet ~= nil, true)
	Check("the counts add up", draft.counts.sure + draft.counts.ask + draft.counts.leave, #draft.frames)
	Check("verdicts come first, sure before ask before leave", draft.frames[1].verdict, "sure")

	-- a person's answer counts three
	SL.Answer(draft, "LabAddonThing", "handle", nil)
	Check("an answer makes it sure", by.LabAddonThing.verdict, "sure")
	SL.Answer(draft, "LabAddonPlayerFrame", "leave")
	Check("an answer overrules the clues", by.LabAddonPlayerFrame.verdict, "leave")

	-- the compare: hand-written support for it
	table.insert(ns.ADDON_FRAMES, { key = "labbar", addon = "LabAddon", label = "Lab bar", names = { "LabAddonPlayerFrame" } })
	table.insert(ns.ADDON_FRAMES, { key = "labthing", addon = "LabAddon", label = "Lab thing", names = { "LabAddonHidden" } })
	table.insert(ns.ADDON_FRAMES, { key = "labnever", addon = "LabAddon", label = "Lab never", names = { "LabAddonNeverMade" } })
	SL.Answer(draft, "LabAddonFollowedByRule", "handle", nil)
	SL.Answer(draft, "LabAddonFollowedByRule", "handle", nil)
	local cmp = SL.Compare(draft)
	local kinds = {}
	for _, l in ipairs(cmp.lines) do kinds[l.name] = l.kind end
	Check("a piece of another of its frames is not sure", by.LabAddonPlayerFrameCell1 and by.LabAddonPlayerFrameCell1.verdict, "ask")
	Check("(it is sure)", by.LabAddonFollowedByRule and by.LabAddonFollowedByRule.verdict, "sure")
	Check("a frame our name rules follow is not an Extra", kinds.LabAddonFollowedByRule, nil)
	Check("a piece of a handled frame is not an Extra", kinds.LabAddonPlayerFrameCell1, nil)
	Check("the addon's own name is not a window word", SL.IsWindowName("GuidelimeArrow", "Guidelime"), false)
	Check("a window word after it still is", SL.IsWindowName("GuidelimeOptionsFrame", "Guidelime"), true)
	Check("right asks are counted", type(cmp.right), "number")
	local suite = SL.Compare({ addon = "ElvUI", frames = {} })
	Check("a suite is Needs a person, outside the score", suite.suite == true and suite.score == nil, true)
	local rep, keepDraft = nil, SL.drafts.LabAddon
	SL.Learn("LabAddon", function(d) rep = d end, { folders = { LabAddon = true }, records = { LabAddon = {
		{ name = "LabAddonPlayerFrame", named = true, shown = true, w = 200, h = 40, followed = false, left = false },
		{ name = "LabAddonPlayerFrameCell9", named = true, shown = true, w = 60, h = 20, followed = true } } } })
	Check("a recorded census learns without the game", rep and #rep.frames > 0, true)
	local repCmp = rep and SL.Compare(rep)
	local repKinds = {}
	for _, l in ipairs(repCmp and repCmp.lines or {}) do repKinds[l.name] = l.kind end
	Check("a recorded frame our rules follow is not an Extra", repKinds.LabAddonPlayerFrameCell9, nil)
	SL.drafts.LabAddon, SL.compares.LabAddon = keepDraft, cmp
	Check("named in the code only: waits, not asked", by.LabAddonNotMadeYet and by.LabAddonNotMadeYet.verdict == "leave" and by.LabAddonNotMadeYet.later, true)
	Check("hand row, a person said leave: Missed", kinds.LabAddonPlayerFrame, "missed")
	Check("hand row, hidden but sized: Asked (the size clue speaks for it)", kinds.LabAddonHidden, "asked")
	Check("draft handles it, hand has nothing: Extra", kinds.LabAddonThing, "extra")
	Check("a hand name the census never saw: Missed, counted unseen", kinds.LabAddonNeverMade == "missed" and cmp.unseen, 1)
	Check("a score is worked out", cmp.score ~= nil, true)
	Check("stored for the page", SL.compares.LabAddon == cmp, true)

	-- save: plain lines for write.py
	_G.CinematicDB = _G.CinematicDB or {}
	SL.Save(draft)
	local saved = _G.CinematicDB.supportLab and _G.CinematicDB.supportLab.LabAddon
	Check("the draft is saved as lines", saved and #saved.lines > 0, true)

	-- Try / Undo write only through FrameMapAccept
	local accepted = {}
	local acc, rem = ns.FrameMapAccept, ns.FrameMapRemove
	ns.FrameMapAccept = function(_, name) accepted[name] = true return true end
	ns.FrameMapRemove = function(_, name) accepted[name] = nil end
	SL.Answer(draft, "LabAddonPlayerFrame", "handle")
	local n = SL.Try(draft)
	Check("Try turns on the sure frames with a frame", n >= 1 and accepted.LabAddonPlayerFrame == true, true)
	SL.Undo(draft)
	Check("Undo takes them off", next(accepted), nil)
	-- a frame the player already has is theirs: Try leaves it, Undo does not take it off
	ns.db = ns.db or {}
	ns.db.extraFrames = ns.db.extraFrames or {}
	ns.db.extraFrames.LabAddonPlayerFrame = true
	ns.FrameMapAccept = function(_, name) accepted[name] = true return true end
	local n2 = SL.Try(draft)
	Check("Try skips a frame the player already has", n2, n - 1)
	SL.Undo(draft)
	Check("Undo leaves a frame the player already has", accepted.LabAddonPlayerFrame, true)
	ns.db.extraFrames.LabAddonPlayerFrame = nil
	ns.FrameMapAccept, ns.FrameMapRemove = acc, rem

	-- the window builds and every screen shows without an error
	local ok, err = pcall(function()
		ns.BuildSupportLabPanel(UIParent, 600)
		local st = SL.State()
		st.draft, st.cmp, st.addon = draft, cmp, "LabAddon"
		for _, view in ipairs({ "learn", "result", "compare", "proof" }) do SL.ShowView(view) end
		for i, c in ipairs(draft.frames) do if c.verdict == "ask" then st.askIndex = i end end
		SL.ShowView("ask")
	end)
	Check("the part builds and every screen shows: " .. tostring(err), ok, true)

	-- not loaded: no draft, one answer
	local got, err2
	SL.Learn("NoSuchAddon", function(d, e) got, err2 = d, e end)
	Check("an addon that isn't loaded: no draft", got, nil)
	Check("and says why", err2, "not loaded")

	-- the pick screen: every mix of loaded / off, supported / new / no data
	local realSup, realCode, realCmp = ns.IsSupportedAddon, ns.SUPPORTLAB_CODE, SL.compares
	local supported = { FishFry = true, Polestar = true, Questie = true, ElvUI = true }
	ns.IsSupportedAddon = function(a) return supported[a] == true end
	ns.SUPPORTLAB_CODE = { FreeGridBars = {}, Bartender4 = {}, FishFry = {}, Polestar = {}, Questie = {}, ElvUI = {} }
	SL.compares = { FishFry = { score = 50 }, Polestar = { score = 60 }, ElvUI = { suite = true } }
	local function E(...) local out = {} for i = 1, select("#", ...), 2 do out[#out + 1] = { name = select(i, ...), loaded = select(i + 1, ...) } end return out end
	local function Names(res) local t = {} for _, r in ipairs(res.rows) do t[#t + 1] = r.addon end return table.concat(t, ",") end
	local res = SL.Pick({}, "add", "loaded", "all", "")
	Check("pick: nothing installed", res.empty and res.empty.line, "No other addons are installed")
	local alloff = E("FreeGridBars", false, "Questie", false)
	res = SL.Pick(alloff, "add", "loaded", "all", "")
	Check("pick: installed, none loaded: the line", res.empty and res.empty.line, "No new addons are loaded")
	Check("pick: and a link to the off ones", res.empty and res.empty.link, "off")
	res = SL.Pick(alloff, "add", "off", "all", "")
	Check("pick: Off shows the unloaded one, dimmed (not loaded)", Names(res) .. tostring(res.rows[1].loaded), "FreeGridBarsfalse")
	local allnew = E("FreeGridBars", true, "Bartender4", true)
	res = SL.Pick(allnew, "test", "loaded", "all", "")
	Check("pick: all new, Test mode says none installed + link to Add", res.empty and res.empty.line .. "/" .. res.empty.mode, "No supported addons are installed/add")
	local allsup = E("FishFry", true, "Polestar", true)
	res = SL.Pick(allsup, "add", "loaded", "all", "")
	Check("pick: all supported, Add: every addon is supported + link to Test", res.empty and res.empty.line .. "/" .. res.empty.mode, "Every addon is already supported/test")
	local mix = E("FreeGridBars", true, "Bartender4", true, "FishFry", true, "Polestar", true, "Questie", true, "ElvUI", true, "Glass", false, "Mystery", true)
	res = SL.Pick(mix, "add", "loaded", "all", "")
	Check("pick: mix, Add support loaded", Names(res), "Bartender4,FreeGridBars,Mystery")
	Check("pick: the mode counts", res.counts.add .. "/" .. res.counts.test, "4/4")
	res = SL.Pick(mix, "add", "loaded", "nodata", "")
	Check("pick: No data chip", Names(res), "Mystery")
	res = SL.Pick(mix, "test", "all", "scored", "")
	Check("pick: Scored chip", Names(res), "FishFry,Polestar")
	res = SL.Pick(mix, "test", "all", "unscored", "")
	Check("pick: Not rebuilt chip (Glass is off and not ours)", Names(res), "Questie")
	res = SL.Pick(mix, "test", "all", "suite", "")
	Check("pick: Needs a person chip", Names(res), "ElvUI")
	res = SL.Pick(mix, "add", "all", "all", "bart")
	Check("pick: search is a name filter", Names(res), "Bartender4")
	res = SL.Pick(mix, "add", "all", "all", "zzz")
	Check("pick: nothing matches + Clear filters", res.empty and res.empty.line .. "/" .. res.empty.link, "Nothing matches/clear")
	res = SL.Pick(mix, "add", "off", "all", "")
	Check("pick: Off in Add support holds the unread, unloaded one", Names(res), "Glass")
	res = SL.Pick(mix, "test", "off", "all", "")
	Check("pick: Off with nothing off in Test", res.empty and res.empty.link, "clear")
	Check("pick: a suite has no score", SL.Pick(mix, "test", "all", "all", "elvui").rows[1].score, nil)
	Check("pick: default mode, new addons loaded", SL.DefaultMode(mix), "add")
	Check("pick: default mode, only supported loaded", SL.DefaultMode(allsup), "test")
	Check("pick: default mode, nothing loaded", SL.DefaultMode(alloff), "add")
	SL.entriesOverride = mix
	-- The one Addons page (UI/AddonsPage.lua): the list, its filters, the tabs an addon has.
	local AP = ns.AddonsPage
	Check("addons page: the module is there", type(AP) == "table" and type(AP.List) == "function", true)
	res = AP.List(mix, "loaded", "all", "")
	Check("addons page: loaded list", Names(res), "Bartender4,ElvUI,FishFry,FreeGridBars,Mystery,Polestar,Questie")
	Check("addons page: where counts", res.counts.where.loaded .. "/" .. res.counts.where.off .. "/" .. res.counts.where.all, "7/1/8")
	res = AP.List(mix, "loaded", "new", "")
	Check("addons page: New chip", Names(res), "Bartender4,FreeGridBars")
	res = AP.List(mix, "off", "all", "")
	Check("addons page: Off holds Glass, pill Off", Names(res) .. "/" .. tostring(res.rows[1] and res.rows[1].state), "Glass/off")
	res = AP.List(mix, "all", "all", "bart")
	Check("addons page: search is a name filter", Names(res), "Bartender4")
	res = AP.List(mix, "all", "all", "zzz")
	Check("addons page: nothing matches + Clear filters", res.empty and res.empty.line .. "/" .. res.empty.link, "Nothing matches/clear")
	res = AP.List(alloff, "loaded", "all", "")
	Check("addons page: none loaded says so, link to the off ones", res.empty and res.empty.line .. "/" .. res.empty.link, "No other addons are loaded/off")
	res = AP.List({}, "loaded", "all", "")
	Check("addons page: nothing installed, no link", res.empty and res.empty.line .. "/" .. tostring(res.empty.link), "No other addons are installed/nil")
	-- The Conflicts chip (and /cine conflicts, which opens the page on it): addons with any conflict row, the
	-- line under each says how many are left to pick. No row, no addon in it.
	do
		local function Names2(r) local t = {} for _, x in ipairs(r.rows) do t[#t + 1] = x.addon end return table.concat(t, ",") end
		res = AP.List(mix, "loaded", "conflicts", "")
		Check("addons page: Conflicts chip, no conflict rows -> empty", Names2(res) .. "/" .. tostring(res.counts.status.conflicts), "/nil")
		local row = ns.AddConflict({ addon = "Questie", key = "chiptest", group = "scenes", label = "Chip test" })
		res = AP.List(mix, "loaded", "conflicts", "")
		Check("addons page: Conflicts chip holds the addon with a row", Names2(res) .. "/" .. tostring(res.counts.status.conflicts), "Questie/1")
		Check("addons page: its line says how many are left to pick", res.rows[1].sub, "1 conflict")
		res = AP.List(mix, "loaded", "all", "")
		Check("addons page: Any still lists everything, the line unchanged", #res.rows .. "/" .. tostring(res.counts.status.conflicts), "7/1")
		local q; for _, x in ipairs(res.rows) do if x.addon == "Questie" then q = x end end
		Check("addons page: another chip keeps its own line", q and q.sub, "1 row")
		for i = #ns.CONFLICTS, 1, -1 do if ns.CONFLICTS[i] == row then table.remove(ns.CONFLICTS, i) end end
	end
	-- Shipped (2026-12-23): the page has no Support Lab behind it for players. Its list reads the
	-- game's addons itself, and a supported addon is Working, any other No data.
	do
		local Lab, realC = ns.SupportLab, _G.C_AddOns
		ns.SupportLab = nil
		_G.C_AddOns = { GetNumAddOns = function() return 3 end,
			GetAddOnInfo = function(i) return ({ "Cinematic", "Blizzard_Foo", "SomeAddon" })[i] end }
		local list = AP.Installed()
		Check("addons page: no Lab, the list is the game's addons minus ours and Blizzard's", #list .. "/" .. tostring(list[1] and list[1].name), "1/SomeAddon")
		Check("addons page: no Lab, an unread addon says No data", (AP.StateOf({ name = list[1].name, loaded = true })), "nodata")
		ns.SupportLab, _G.C_AddOns = Lab, realC
	end
	local st = AP.StateOf({ name = "ElvUI", loaded = true })
	Check("addons page: no icon in the TOC is none (a letter tile instead)", (AP.IconOf("NoSuchAddonAnywhere")), nil)
	Check("addons page: a suite", st, "suite")
	Check("addons page: a new addon", (AP.StateOf({ name = "FreeGridBars", loaded = true })), "new")
	Check("addons page: an unread addon", (AP.StateOf({ name = "Mystery", loaded = true })), "nodata")
	Check("addons page: a working addon", (AP.StateOf({ name = "FishFry", loaded = true })), "ok")
	Check("addons page: tabs, a working addon", table.concat(AP.Tabs("FishFry", "ok", false), ","), "Frames")
	Check("addons page: tabs, the lab adds Test", table.concat(AP.Tabs("FishFry", "ok", true), ","), "Frames,Test")
	local realConflicts, realUndecided = ns.CONFLICTS, ns.ConflictUndecided
	ns.CONFLICTS = { { addon = "FishFry", key = "x", id = "FishFry:x", label = "X", theirs = function() return true end } }
	ns.ConflictUndecided = function() return true end
	Check("addons page: a conflict to pick makes it Needs a look", (AP.StateOf({ name = "FishFry", loaded = true })), "look")
	Check("addons page: tabs, a conflict adds Conflicts", table.concat(AP.Tabs("FishFry", "look", false), ","), "Frames,Conflicts")
	Check("addons page: sections, an off addon keeps Conflicts (read-only), no Test", table.concat(AP.Tabs("FishFry", "off", true), ","), "Frames,Conflicts")
	-- conflicts: the ones still to pick come first, the rest keep their order (the page folds after 3)
	do
		local realPick = ns.ConflictPick
		ns.CONFLICTS = {}
		local done = { B = true, D = true }
		for _, k in ipairs({ "A", "B", "C", "D", "E" }) do
			ns.CONFLICTS[#ns.CONFLICTS + 1] = { addon = "FishFry", key = k, id = "FishFry:" .. k, label = k, theirs = function() return true end }
		end
		ns.ConflictPick = function(row) return "ours", done[row.key] or false end
		local order, n = AP.ConflictOrder("FishFry")
		local keys = {}
		for _, each in ipairs(order) do keys[#keys + 1] = each.row.key end
		Check("addons page: conflicts, the ones to pick first, the rest in order", table.concat(keys, ","), "A,C,E,B,D")
		Check("addons page: conflicts, how many are still to pick", n, 3)
		ns.ConflictPick = realPick
	end
	-- suites: modules nest under their suite, a suite counts once
	do
		local deps = {
			Ctrl_Bags = { "Ctrl" }, Ctrl_Chat = { "Ctrl" }, Ctrl_Meter = { "Ctrl" }, -- three modules: a suite by its shape
			LoneBags = { "Lone" }, -- one module of an unknown name: stays flat
			ElvUI_Forever = { "ElvUI" }, ElvUI_ForeverMod = { "ElvUI", "ElvUI_Forever" }, ElvUIOne = { "ElvUI" },
			Zed = { "Ctrl" }, -- needs it, not named after it
			Ace3 = {}, UsesAce = { "Ace3" },
		}
		local names = { "Ctrl", "Ctrl_Bags", "Ctrl_Chat", "Ctrl_Meter", "Lone", "LoneBags", "ElvUI", "ElvUI_Forever",
			"ElvUI_ForeverMod", "ElvUIOne", "Zed", "Ace3", "UsesAce" }
		local up = AP.FindSuites(names, function(n) return deps[n] or {} end)
		Check("suites: three modules make a suite by their shape", up.Ctrl_Bags == "Ctrl" and up.Ctrl_Chat == "Ctrl" and up.Ctrl_Meter == "Ctrl", true)
		Check("suites: one module of an unknown name stays flat", up.LoneBags, nil)
		Check("suites: a known suite needs only one module", up.ElvUIOne, "ElvUI")
		Check("suites: the longest suite name wins", up.ElvUI_ForeverMod, "ElvUI_Forever")
		Check("suites: a suite is never a module", up.ElvUI_Forever, nil)
		Check("suites: needing it is not enough, the name must start with it", up.Zed, nil)
		Check("suites: a library is not a suite", up.UsesAce, nil)
		Check("suites: a module's short name drops the suite and the underscore", AP.ShortName("Polestar", "Polestar_Codex") .. "," .. AP.ShortName("EllesmereUI", "EllesmereUIBags"), "Codex,Bags")
		local es = {
			{ name = "ElvUI", loaded = true }, { name = "ElvUIA", loaded = true, parent = "ElvUI" },
			{ name = "ElvUIB", loaded = false, parent = "ElvUI" }, { name = "FishFry", loaded = true },
		}
		local function Names(res) local t = {} for _, r in ipairs(res.rows) do t[#t + 1] = r.addon end return table.concat(t, ",") end
		local shut = AP.List(es, "loaded", "all", "")
		Check("suites: one row for the suite, its modules never listed", Names(shut), "ElvUI,FishFry")
		Check("suites: counted once (loaded/off/all)", shut.counts.where.loaded .. "/" .. shut.counts.where.off .. "/" .. shut.counts.where.all, "2/0/2")
		Check("suites: its line counts the modules", shut.rows[1].sub, "Suite · 2 modules · 1 loaded")
		Check("suites: its pill is the modules' (nothing to pick: Working)", shut.rows[1].state, "ok")
		Check("suites: All lists it once, the off module too", Names(AP.List(es, "all", "all", "")), "ElvUI,FishFry")
		local found = AP.List(es, "all", "all", "elvuib")
		Check("suites: a search for a module finds the suite row", Names(found), "ElvUI")
		Check("suites: that row says which module matched", found.rows[1].sub, "Suite · matches B")
		Check("suites: that search counts the suite once", found.counts.where.all, 1)
		local sl = ns.SupportLab
		local realOver = sl and sl.entriesOverride
		if sl then sl.entriesOverride = es end
		local tabs = AP.Tabs("ElvUI", "suite", false)
		Check("suites: its page ends on Modules, no Modules heading first", sl and tabs[#tabs] or "Modules", "Modules")
		Check("suites: its page has no Test section", table.concat(AP.Tabs("ElvUI", "suite", true), ","):find("Test") == nil, true)
		Check("suites: its modules, in name order", #AP.ModulesOf("ElvUI"), sl and 2 or 0)
		Check("suites: its parts are itself then its modules", #AP.PartsOf("ElvUI"), sl and 3 or 1)
		Check("suites: a plain addon is only its own part", #AP.PartsOf("FishFry"), 1)
		if sl then sl.entriesOverride = realOver end
	end
	-- Scan its frames: what a scan found for an addon with no support, what the player added, and the state it makes
	do
		local realGetDB, realPrefix = ns.GetDB, ns.UNNAMED_PREFIX
		ns.UNNAMED_PREFIX = "@@"
		-- (a find is listed while its frame is there: each stand-in name has one)
		for _, name in ipairs({ "MysteryAlpha", "MysteryBar", "MysteryHidden", "MysteryTwo", "FishFryOwn", "Raid10", "Raid2" }) do
			rawset(_G, name, CreateFrame("Frame", nil, UIParent)) -- (this client's own)
		end
		local fake = { frameMaps = {}, extraFrames = {}, foundFrames = {
			MysteryBar = { addon = "Mystery" }, MysteryAlpha = { addon = "Mystery" }, ["@@Mystery"] = { addon = "Mystery", count = 3 },
			OtherThing = { addon = "Other" }, MysteryGone = { addon = "Mystery", dismissed = true },
		} }
		ns.GetDB = function() return fake end
		local function Names(list) local t = {} for _, r in ipairs(list) do t[#t + 1] = r.name end return table.concat(t, ",") end
		local scan = AP.ScanOf("Mystery")
		Check("scan: its own frames, in name order, not the dismissed or another addon's", Names(scan.rows), "MysteryAlpha,MysteryBar")
		Check("scan: an unnamed frame is skipped and counted", scan.skipped, 1)
		Check("scan: no frames yet is the state before any is added", select(2, AP.StateOf({ name = "Mystery", loaded = true })), "No frames yet")
		fake.extraFrames.MysteryBar = true
		fake.frameMaps.Mystery = { MysteryBar = true }
		Check("scan: an added frame leaves the found list", Names(AP.ScanOf("Mystery").rows), "MysteryAlpha")
		Check("scan: what was added", table.concat(AP.AddedOf("Mystery"), ","), "MysteryBar")
		-- one known by its name only (never seen on screen) is apart from the list, for the closed fold
		fake.foundFrames.MysteryHidden = { addon = "Mystery", byName = true }
		Check("scan: seen frames are the list, by-name-only ones are apart", Names(AP.ScanOf("Mystery").rows) .. "|" .. Names(AP.ScanOf("Mystery").named), "MysteryAlpha|MysteryHidden")
		local state, sub = AP.StateOf({ name = "Mystery", loaded = true })
		Check("scan: an addon with frames added is Working, said as added by you", state .. "/" .. sub, "ok/1 row · added by you")
		Check("scan: off stays off", (AP.StateOf({ name = "Mystery", loaded = false })), "off")
		-- frames added any other way (Find frames, /cine add) are its rows too: no frameMaps entry for them
		fake.extraFrames.MysteryTwo, fake.foundFrames.MysteryTwo = true, { addon = "Mystery" }
		fake.extraFrames["@@Mystery"] = true
		fake.extraFrames.FishFryOwn, fake.foundFrames.FishFryOwn = true, { addon = "FishFry" }
		fake.extraFrames.NobodysFrame = true -- (from no addon known: All frames has it, no addon's page)
		Check("added: by a scan or any other way, once each, in name order", table.concat(AP.AddedOf("Mystery"), ","), "@@Mystery,MysteryBar,MysteryTwo")
		Check("added: another addon's stays its own", table.concat(AP.AddedOf("FishFry"), ","), "FishFryOwn")
		Check("added: none for an addon with none", #AP.AddedOf("Nope"), 0)
		local before, conflictsWas = #AP.RowsOf("FishFry") + #AP.NotesOf("FishFry"), ns.CONFLICTS
		ns.CONFLICTS = {}
		Check("added: a supported addon counts them as rows", select(2, AP.StateOf({ name = "FishFry", loaded = true })), (before + 1) .. " rows")
		ns.CONFLICTS = conflictsWas
		local realParts = AP.PartsOf
		AP.PartsOf = function() return { { name = "Nope" }, { name = "Mystery", tag = "Myst" } } end
		local all = AP.AddedAll("Nope")
		Check("added: a suite gathers its modules', each with its owner", #all .. "/" .. all[1].owner .. "/" .. all[1].tag, "3/Mystery/Myst")
		AP.PartsOf = realParts
		-- the X on one known by its name only (the closed fold) puts just that one away
		Check("cleared: one in the fold", AP.Dismiss("Mystery", "MysteryHidden"), 1)
		Check("cleared: it is gone from the fold, the list stays", #AP.ScanOf("Mystery").named .. "/" .. #AP.ScanOf("Mystery").rows, "0/1")
		fake.foundFrames.MysteryHidden = nil
		ns.GetDB, ns.UNNAMED_PREFIX = realGetDB, realPrefix
	end
	-- Find frames (a view of the page): what was found, in order, and the name search's matches
	do
		local realDB, realLoaded, realLabel = ns.GetDB, ns.AddOnLoaded, ns.RowLabel
		local db = { foundFrames = { Raid10 = { addon = "FishFry" }, Raid2 = { addon = "FishFry", follow = "x" },
			Gone = { addon = "Mystery", dismissed = true }, Off = { addon = "Nope" } }, extraFrames = { Raid2 = true } }
		ns.GetDB = function() return db end
		ns.AddOnLoaded = function(a) return a ~= "Nope" end
		ns.RowLabel = function(k) return k and "Row" or nil end
		local found = AP.FoundList()
		local names, flags, guesses = {}, {}, {}
		for i, row in ipairs(found.rows) do
			names[i], flags[i], guesses[i] = row.name, tostring(row.added), row.guess
		end
		Check("find frames: numbers in order, dismissed and not-loaded left out", table.concat(names, ","), "Raid2,Raid10")
		Check("find frames: loaded ones marked, one with no clue is not in Load all", table.concat(flags, ",") .. "/" .. found.toAdd, "true,false/0")
		db.foundFrames.Raid10.picked = true
		Check("find frames: one you picked is", AP.FoundList().toAdd, 1)
		db.foundFrames.Raid10.picked = nil
		Check("find frames: the guess is its row, else Own row", table.concat(guesses, ","), "Row,Own row")
		local frames = { { name = "MyFishFry", lower = "myfishfry" }, { name = "FishFryBar", lower = "fishfrybar", source = "FishFry" },
			{ name = "Raid2Bar", lower = "raid2bar" }, { name = "Raid2", lower = "raid2" } }
		local function Matches(q)
			local out = {}
			for i, e in ipairs(AP.FindMatches(frames, q)) do out[i] = e.name end
			return table.concat(out, ",")
		end
		Check("find frames: names starting with it first, then the shortest", Matches("fish"), "FishFryBar,MyFishFry")
		Check("find frames: a frame already on the list is not offered", Matches("raid"), "Raid2Bar")
		Check("find frames: a blank search matches nothing", Matches("  "), "")
		ns.GetDB, ns.AddOnLoaded, ns.RowLabel = realDB, realLoaded, realLabel
	end
	local okAP, errAP = pcall(function()
		local host = CreateFrame("Frame", nil, UIParent)
		local p = ns.BuildAddonsPanel(host, 600)
		p.Refresh()
		AP.state.view = "find"
		p.Refresh()
		AP.state.view = "home"
		p.Refresh()
		AP.state.view, AP.state.addon, AP.state.tab = "detail", "FishFry", "Frames"
		p.Refresh()
		AP.state.addon = "FishFry"
		p.Refresh()
		AP.state.addon = "Glass"
		p.Refresh()
		AP.state.view = "home"
		p.Refresh()
		-- the Lab's screens on the page: a result shows, Back from it goes to the addon's page
		AP.state.view, AP.state.addon = "lab", "LabAddon"
		local lst = SL.State()
		lst.draft, lst.cmp, lst.addon = draft, cmp, "LabAddon"
		SL.ShowView("result")
		p.Refresh()
		SL.Back()
		Check("addons page: Back from the Lab's result goes to the addon's page", AP.state.view .. "/" .. AP.state.addon, "detail/LabAddon")
	end)
	Check("addons page: the page paints, home and a detail: " .. tostring(errAP), okAP, true)
	ns.CONFLICTS, ns.ConflictUndecided = realConflicts, realUndecided
	SL.entriesOverride = nil
	SL.SetMode("add")
	ns.IsSupportedAddon, ns.SUPPORTLAB_CODE, SL.compares = realSup, realCode, realCmp
	ns.FrameOwner = realOwner
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

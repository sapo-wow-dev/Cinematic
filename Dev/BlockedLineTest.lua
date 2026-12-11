-- Three kit tests (Dev/TestKit.lua) on the yellow "Interface action failed
-- because of an AddOn" line and our settings window. Dev copy only.
--
-- /cine debug blockedline: proves the dev error box catches the line, even
-- with no ADDON_ACTION_BLOCKED event (ErrorWindow.lua's hooks). Nothing to do
-- but watch. A taint scan first (INFO, below), then:
--   1 direct     calls the game's DisplayInterfaceActionBlockedMessage itself:
--                one "blocked (no event)" entry, and no chat-line entry on top
--                (the same line twice) (PASS/FAIL)
--   2 chat only  puts the line in chat by hand, no game function: one
--                "blocked (chat line only)" entry (PASS/FAIL)
--   3 replay     the line put in chat as chat history restore does at login
--                (ns.chatRestoring): no entry (PASS/FAIL)
--   4 settings   opens our settings the way our code does (ns.OpenOptions), main
--                page: no blocked line, the page shown. Forever's gamepad UI
--                once blocked it (OpenToCategory moves the gamepad cursor in,
--                game code only); now picked with SelectCategory (PASS/FAIL)
--   5 page       the same at a sub-page, as /reload puts it back (PASS/FAIL)
--   6 control    the old way (Settings.OpenToCategory from us): how many it
--                blocks now, to show the trigger was live (INFO)
--   7 fight      the settings key in a fight (taken down the fight path with
--                ns.testFakeFight): the window opens, gamepad UI or not, and
--                with it the fight is marked so the left list's blocked
--                gamepad calls stay out of the dev box (PASS/FAIL)
--   8 quiet      a blocked line from the gamepad UI's file (faked chunk name):
--                out of the box while marked, in it after (PASS/FAIL)
--   9 taint scan which game fields an addon wrote (issecurevariable) in the
--                settings window, game menu, panel list and gamepad UI, also
--                once before step 1: Escape > Options in a fight blocked every
--                settings line, so something read there is tainted (INFO)
-- Steps 1, 2, 6 and 8 make blocked lines on purpose (not a FAIL of their
-- own). Into CinematicDB.blockedLineTestLog, a screenshot a step. The yellow
-- lines in chat during it are the test's.
--
-- /cine debug taintopen: which way of opening the settings leaves the
-- window's lists written by us (the taint that blocks every settings line
-- when Escape > Options opens it later in a fight). Each way gets a fresh
-- /reload (its own step's Reload button), a scan before (clean wanted), the
-- open, a scan after. "list" = fields in the left list (CategoryList), 0
-- wanted. Two steps a way, the reload then the way (steps 2n-1 and 2n):
--   1  2 game      you open it: Escape, then Options (the control)
--   3  4 ours      ns.OpenOptions on two hub pages (Card Vision, then Chat:
--                  the left-list fold runs), as the key, /cine and the
--                  minimap do
--   5  6 show      ShowUIPanel(SettingsPanel) from us, no page picked
--   7  8 category  Settings.OpenToCategory from us (the old way)
--   9 10 game+ours you open and close it first (the lists built by the game),
--                  then ours as in ours: does our open taint lists the game
--                  built
--  11 12 fight     ours and closed, then you start a fight and open Escape >
--                  Options in it: blocked lines counted, 0 wanted (PASS/FAIL)
--                  (opento+fight passed 2026-11-20 and became
--                  ns.PickSettingsCategory: our picks go through
--                  Settings.OpenToCategory, so fight tests that now)
-- No steps given: all six ways. "/cine debug taintopen 3 4 11 12": ours and
-- fight only. Into CinematicDB.taintOpenTestLog, a screenshot a way, a
-- summary at the end.
--
-- /cine debug fightopen: our settings opened in a REAL fight with the
-- gamepad UI (2026-11-20: players want them in fights, so they open there
-- again and the left list's blocked gamepad calls are kept out of the dev
-- box). Each step waits for you, no time limit:
--   1 open     you start a fight; the test opens the Card Vision page (an
--              AddOns page). With the gamepad UI no page is picked in a
--              fight (that moved the left list's set under our taint): window
--              open, the pick waiting for the fight's end, dev box +0
--              (PASS/FAIL); yellow chat lines, how many the box skipped (INFO)
--   2 after    you end the fight, window left open: Card Vision comes up
--              (PASS/FAIL); you close it: the quiet mark is off (PASS/FAIL);
--              left list taint scan (INFO)
--   3 next     you start a new fight and open Escape > Options yourself: 0
--              blocked lines, in the box or in chat (PASS/FAIL; 1756 once)
-- Into CinematicDB.fightOpenTestLog, a screenshot a step.
local _, ns = ...

local HOOK, CHAT = "blocked (no event)", "blocked (chat line only)"
local WAIT = 1.5 -- seconds
local LINE = type(_G.INTERFACE_ACTION_BLOCKED) == "string" and _G.INTERFACE_ACTION_BLOCKED
	or "Interface action failed because of an AddOn"

local run -- the blockedline kit run going (its r)

local function Say(text)
	if run then run:Log(text) end
end
local function Counts()
	return (ns.DevErrorCount(HOOK)), (ns.DevErrorCount(CHAT))
end
local function ChatLine()
	local frame = DEFAULT_CHAT_FRAME or _G.ChatFrame1
	local info = ChatTypeInfo and ChatTypeInfo.SYSTEM
	frame:AddMessage(LINE, info and info.r or 1, info and info.g or 1, info and info.b or 0)
end
local function Verdict(ok, text)
	if run then run:Verdict(ok, text) end
end

local function CloseSettings()
	local window = _G.SettingsPanel
	if window and window:IsShown() and HideUIPanel then pcall(HideUIPanel, window) end
end
local function PanelShown()
	local panel = _G.SettingsPanel
	return panel and panel:IsShown() and true or false
end
local function BlockedCount()
	return (ns.DevErrorCount(HOOK)) + (ns.DevErrorCount(CHAT))
end

-- Which game values an addon wrote (issecurevariable: who tainted each field),
-- through the settings window, the game menu, the panel manager's list and the
-- gamepad UI: a tainted one read as the game menu's Options button opens the
-- settings in a fight blocks every settings line (Escape > Options, 2026-11-20).
-- Walks fields and child frames, each table once; lines into the log.
local SCAN_ROOTS = { "SettingsPanel", "GameMenuFrame", "UIPanelWindows", "SmartNavigation", "Settings",
	"SettingsInbound", "SettingsCallbackRegistry" }
local SCAN_MAX, SCAN_DEPTH, SCAN_SHOW = 40000, 10, 60
local function TaintScan(label, showMax, sayTo)
	local Say = sayTo or Say
	if type(issecurevariable) ~= "function" then
		Say("  " .. label .. ": no issecurevariable on this client")
		return
	end
	local seen, found, byAddon, visited, allPaths = {}, {}, {}, 0, {}
	local function Note(path, who)
		who = tostring(who or "?")
		byAddon[who] = (byAddon[who] or 0) + 1
		allPaths[#allPaths + 1] = path
		if #found < SCAN_SHOW then found[#found + 1] = ("    %s  (by %s)"):format(path, who) end
	end
	local function Walk(t, path, depth)
		if visited >= SCAN_MAX or depth > SCAN_DEPTH or seen[t] then return end
		seen[t] = true
		local ok = pcall(function()
			for key, value in pairs(t) do
				visited = visited + 1
				if visited >= SCAN_MAX then return end
				if type(key) == "string" then
					local fine, secure, who = pcall(issecurevariable, t, key)
					if fine and not secure then Note(path .. "." .. key, who) end
					if type(value) == "table" and not (issecretvalue and issecretvalue(value)) then
						Walk(value, path .. "." .. key, depth + 1)
					end
				end
			end
		end)
		if not ok then return end
		if type(t.GetChildren) == "function" then
			local kids = { pcall(t.GetChildren, t) }
			for i = 2, #kids do
				local kid = kids[i]
				if type(kid) == "table" then
					local name = (kid.GetDebugName and select(2, pcall(kid.GetDebugName, kid))) or ("child" .. (i - 1))
					Walk(kid, path .. ":" .. tostring(name), depth + 1)
				end
			end
		end
	end
	for _, root in ipairs(SCAN_ROOTS) do
		local fine, secure, who = pcall(issecurevariable, root)
		if fine and not secure then Note("_G." .. root, who) end
		local value = _G[root]
		if type(value) == "table" then Walk(value, root, 1) end
	end
	local total, parts = 0, {}
	for who, n in pairs(byAddon) do
		total = total + n
		parts[#parts + 1] = ("%s %d"):format(who, n)
	end
	table.sort(parts)
	Say(("  %s: %d tainted field(s) in %d looked at%s%s"):format(label, total, visited,
		total > 0 and ", by " .. table.concat(parts, ", ") or "", visited >= SCAN_MAX and " (cut at the limit)" or ""))
	-- (where: counts by the window's part, then the first few paths)
	local groups, order = {}, {}
	for _, path in ipairs(allPaths) do
		local part = path:match("^([^.:]+[.:][^.:]+)") or path
		if not groups[part] then groups[part] = 0; order[#order + 1] = part end
		groups[part] = groups[part] + 1
	end
	for _, part in ipairs(order) do Say(("    in %s: %d"):format(part, groups[part])) end
	for i = 1, math.min(#found, showMax or SCAN_SHOW) do Say(found[i]) end
	if total > math.min(#found, showMax or SCAN_SHOW) then
		Say(("    ... and %d more"):format(total - math.min(#found, showMax or SCAN_SHOW)))
	end
	return total, groups, allPaths -- (allPaths: each tainted field's path, StyleLinksTest's taint step)
end
ns.SettingsTaintScan = TaintScan -- (FavLinesTest.lua: the left list's share before and after)

-- /cine debug blockedline ---------------------------------------------------

-- A step that opens our settings as our code does (ns.OpenOptions, page or
-- the main one): no blocked line wanted, and the page on screen (wantShown
-- given what ns.ShownOptionsPage says).
local function OpenedStep(title, page, wantShown)
	return { "settings opened by our code: " .. title, function()
		CloseSettings()
		local ok, err = pcall(ns.OpenOptions, page)
		if not ok then Say("  OpenOptions error: " .. tostring(err)) end
		return true
	end, function(hook0, chat0, hook1, chat1)
		local new = hook1 - hook0 + chat1 - chat0
		if new > 0 then
			local _, stack = ns.DevErrorCount(hook1 > hook0 and HOOK or CHAT)
			if stack then Say("  stack:\n" .. stack) end
		end
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		Say(("  gamepad UI %s, GamePadEnable %s, page shown %q"):format(_G.SmartNavigation and "there" or "not there",
			tostring(GetCVar and GetCVar("GamePadEnable")), tostring(shown)))
		local pageOk = wantShown(shown) and true or false
		Verdict(new == 0 and pageOk, ("blocked lines +%d (0 wanted), page %s"):format(new,
			pageOk and "shown" or "NOT shown"))
		CloseSettings()
	end }
end

-- Each step: a title, what it does, and its check (given the counts before).
local STEPS = {
	{ "the game's blocked-line function called, 12 calls deep", function()
		if type(_G.DisplayInterfaceActionBlockedMessage) == "function" then
			-- (12 calls deep, none a tail call: the box must keep more than the
			-- 8 lines it once cut every stack at, where the cause hid.)
			local function Deep(n)
				if n == 0 then pcall(_G.DisplayInterfaceActionBlockedMessage) else Deep(n - 1) end
			end
			Deep(12)
			return true
		end
	end, function(hook0, chat0, hook1, chat1)
		local _, stack = ns.DevErrorCount(HOOK)
		local kept = 0
		for _ in (stack or ""):gmatch("[^\n]+") do kept = kept + 1 end
		Say(("  stack lines kept: %d (12 or more wanted)"):format(kept))
		Verdict(hook1 == hook0 + 1 and chat1 == chat0 and kept >= 12,
			("hook entries +%d (1 wanted), chat-line entries +%d (0 wanted), stack lines %d (12+ wanted)"):format(
				hook1 - hook0, chat1 - chat0, kept))
	end },
	{ "the line put in chat by hand", function()
		ChatLine()
		return true
	end, function(hook0, chat0, hook1, chat1)
		Verdict(chat1 == chat0 + 1 and hook1 == hook0, ("chat-line entries +%d (1 wanted), hook entries +%d (0 wanted)"):format(
			chat1 - chat0, hook1 - hook0))
	end },
	{ "the line put back as chat history does at login", function()
		ns.chatRestoring = true
		pcall(ChatLine)
		ns.chatRestoring = nil
		return true
	end, function(hook0, chat0, hook1, chat1)
		Verdict(chat1 == chat0 and hook1 == hook0, ("entries +%d (0 wanted)"):format(chat1 - chat0 + hook1 - hook0))
	end },
	-- (the main page reads "CineMode" on Forever, "" where it isn't a search page)
	OpenedStep("main page", nil, function(shown) return shown == "" or shown == "CineMode" end),
	OpenedStep("Card Vision page (as /reload puts it back)", "Card Vision",
		function(shown) return shown ~= nil and shown ~= "" end),
	{ "control: the game's own OpenToCategory called by us (the old way)", function()
		local target = ns.settingsCategory
		if not (target and Settings and Settings.OpenToCategory) then
			Say("  no Settings.OpenToCategory on this client: skipped")
			return true
		end
		CloseSettings()
		-- (our main category, as ns.OpenOptions used to open it)
		local ok, err = pcall(Settings.OpenToCategory, target:GetID())
		if not ok then Say("  OpenToCategory error: " .. tostring(err)) end
		return true
	end, function(hook0, chat0, hook1, chat1)
		local new = hook1 - hook0 + chat1 - chat0
		Say(("  verdict INFO: the old way blocked %d time(s) now (it blocks only while the gamepad cursor is in no focus group)"):format(new))
		CloseSettings()
	end },
	{ "the settings key in a fight (fight path, faked)", function()
		CloseSettings()
		if ns.OptionsOpenAfterFight then ns.OptionsOpenAfterFight(true) end
		ns.testFakeFight = true
		local ok, err = pcall(Cinematic_ToggleSettings)
		ns.testFakeFight = nil
		if not ok then Say("  toggle error: " .. tostring(err)) end
		return true
	end, function(hook0, chat0, hook1, chat1)
		local new = hook1 - hook0 + chat1 - chat0
		local waits = ns.OptionsOpenAfterFight and ns.OptionsOpenAfterFight(true)
		local pad = _G.SmartNavigation ~= nil
		-- (Gamepad UI: the window opens with no page of ours picked till the
		-- fight ends; the faked fight never ends, so the pick is dropped.)
		local pickWaits = ns.SettingsPickAfterFight and ns.SettingsPickAfterFight(true)
		local shown = ns.OurSettingsShown and ns.OurSettingsShown()
		if pad then shown = _G.SettingsPanel and ns.Flag(_G.SettingsPanel:IsShown()) and pickWaits end
		Say(("  gamepad UI %s, page shown %s, waits for the fight's end %s, quiet mark %s"):format(
			pad and "there" or "not there", tostring(shown), tostring(waits), tostring(ns.settingsOpenedInFight)))
		-- (opened in the fight, gamepad UI or not: players want them there;
		-- with the gamepad UI marked so its blocked lines stay out of the box)
		Verdict(new == 0 and shown and not waits and (not pad or ns.settingsOpenedInFight),
			("blocked lines in the box +%d (0 wanted), window %s (open wanted), %s, quiet mark %s"):format(new,
				shown and "open" or "closed", waits and "waits for the fight's end" or "no wait",
				pad and (ns.settingsOpenedInFight and "set" or "NOT set") or "not needed"))
		if ns.SettingsOpenedInFight then ns.SettingsOpenedInFight(false) end
		CloseSettings()
	end },
	-- (A blocked call from the gamepad UI's own file, faked with a chunk of
	-- that name: kept out of the box only while the settings were opened in
	-- a fight, and in the box again after.)
	{ "the gamepad UI's blocked line, settings opened in a fight, then not", function(r)
		if not (ns.SettingsOpenedInFight and type(_G.DisplayInterfaceActionBlockedMessage) == "function") then return end
		local chunk = loadstring("local f = ... f()", "@Interface/AddOns/Blizzard_GamepadSmartNavigation/SmartNavigation.lua")
		r.muted0 = ns.quietSettingsBlocks
		ns.SettingsOpenedInFight(true)
		pcall(chunk, _G.DisplayInterfaceActionBlockedMessage)
		-- (the box adds the hook's entry a frame later: mark off after it)
		r:Sleep(0.5)
		ns.SettingsOpenedInFight(false)
		r.hookMid = (ns.DevErrorCount(HOOK))
		pcall(chunk, _G.DisplayInterfaceActionBlockedMessage)
		return true
	end, function(hook0, _, hook1, _, r)
		local quiet = (r.hookMid or -1) - hook0
		local after = hook1 - (r.hookMid or hook1)
		local muted = (ns.quietSettingsBlocks or 0) - (r.muted0 or 0)
		Verdict(quiet == 0 and after == 1 and muted >= 1,
			("marked: box +%d (0 wanted), skipped %d (1+ wanted); unmarked: box +%d (1 wanted)"):format(quiet, muted, after))
	end },
	{ "taint scan after the steps (settings, game menu, panel list, gamepad UI)", function()
		CloseSettings()
		return true
	end, function()
		TaintScan("verdict INFO: after the steps")
	end },
}

-- A blockedline step as a kit step: its act, WAIT s, the box's counts, a
-- shot, its check. (Step 8's act waits half a second inside, after its first
-- count: hook0 is taken first.)
local function BoxStep(step)
	return function(r)
		if r.cant then return r:Skip(r.cant) end
		local hook0, chat0 = Counts()
		if not step[2](r) then
			return Verdict(false, "DisplayInterfaceActionBlockedMessage missing on this client")
		end
		r:Sleep(WAIT)
		local hook1, chat1 = Counts()
		Say(("  box: hook entries %d -> %d, chat-line entries %d -> %d"):format(hook0, hook1, chat0, chat1))
		r:Shot(step[1])
		step[3](hook0, chat0, hook1, chat1, r)
	end
end

ns.TestKit.Define({
	name = "blockedline",
	key = "blockedLineTest",
	title = "Blocked line",
	about = "the dev error box catches the yellow blocked line (no event too), and our settings open without one",
	needs = "Out of a fight",
	files = { "Dev/ErrorWindow.lua", "Options.lua" },
	setup = function(r)
		if not ns.DevErrorCount then
			r.cant = "the dev error box isn't loaded"
			return
		end
		if InCombatLockdown() then
			r.cant = "in a fight: the settings can't open then; start it out of one"
			return
		end
		run = r
		local hook, chat = Counts()
		Say(("start: %s (game %s), box has %d hook and %d chat-line entries"):format(ns.isRetail and "retail" or "Forever",
			tostring((select(4, GetBuildInfo()))), hook, chat))
		-- (before any step opens the settings: what was already tainted this session)
		local ok, err = pcall(TaintScan, "verdict INFO: before the steps")
		if not ok then Say("  taint scan error: " .. tostring(err)) end
	end,
	finish = function()
		ns.chatRestoring = nil
		ns.testFakeFight = nil
		run = nil
	end,
	steps = {
		{ key = "direct", title = STEPS[1][1], handsOff = true, blockedOk = true, run = BoxStep(STEPS[1]) },
		{ key = "chat", title = STEPS[2][1], handsOff = true, blockedOk = true, run = BoxStep(STEPS[2]) },
		{ key = "replay", title = STEPS[3][1], handsOff = true, run = BoxStep(STEPS[3]) },
		{ key = "settings", title = STEPS[4][1], handsOff = true, run = BoxStep(STEPS[4]) },
		{ key = "page", title = STEPS[5][1], handsOff = true, run = BoxStep(STEPS[5]) },
		{ key = "control", title = STEPS[6][1], handsOff = true, blockedOk = true, run = BoxStep(STEPS[6]) },
		{ key = "fight", title = STEPS[7][1], handsOff = true, run = BoxStep(STEPS[7]) },
		{ key = "quiet", title = STEPS[8][1], handsOff = true, blockedOk = true, run = BoxStep(STEPS[8]) },
		{ key = "scan", title = STEPS[9][1], handsOff = true, run = BoxStep(STEPS[9]) },
	},
})

-- /cine debug taintopen -----------------------------------------------------

local TAINT_WAYS = { "game", "ours", "show", "category", "game+ours", "fight" }
local taint -- the taintopen kit run going (its r)

local function TSay(text)
	if taint then taint:Log(text) end
end
local function TaintClose()
	if PanelShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, _G.SettingsPanel) end
end

-- What each way found, kept through its reload: [way number] = { before,
-- after, list, game, gameList, blocked }.
local function Results()
	CinematicDB.taintOpenResults = CinematicDB.taintOpenResults or {}
	return CinematicDB.taintOpenResults
end

-- A scan: its total, and the left list's share of it.
local function Scan(label, show)
	local total, groups = TaintScan(label, show, TSay)
	return total or -1, groups and groups["SettingsPanel.CategoryList"] or 0
end

-- Who makes the left list again, and who picks pages: each call into the log
-- with its stack (the first 6 of each; the rest counted), and whether our
-- quiet pick ran and what it found. (2026-11-20: the list stayed tainted
-- with the quiet pick in; this says from where, instead of a guess.)
local watchCounts = {}
local function Watch(name, line)
	if not taint then return end
	watchCounts[name] = (watchCounts[name] or 0) + 1
	local n = watchCounts[name]
	if n > 6 then return end
	local stack = debugstack and debugstack(3, 10, 0) or ""
	stack = stack:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n$", ""):gsub("\n", "\n      ")
	TSay(("  call %s #%d (%s, in a fight %s)%s:\n      %s"):format(name, n, (_G.issecure and _G.issecure()) and "secure" or "ours",
		tostring(InCombatLockdown()), line and (" " .. line) or "", stack))
end
local function CatText(category)
	if type(category) ~= "table" then return tostring(category) end
	local name = category.GetName and category:GetName() or "?"
	local parent = category.GetParentCategory and category:GetParentCategory()
	return ("%s (open %s, parent %s open %s)"):format(tostring(name), tostring(category.IsExpanded and category:IsExpanded()),
		parent and tostring(parent.GetName and parent:GetName()) or "none",
		parent and tostring(parent.IsExpanded and parent:IsExpanded()) or "-")
end
local watching
local function WatchRebuilds()
	watchCounts = {}
	if watching then return end
	local panel = _G.SettingsPanel
	local list = panel and panel.GetCategoryList and panel:GetCategoryList()
	if not list then TSay("  watch: no category list") return end
	watching = true
	hooksecurefunc(list, "CreateCategories", function() Watch("CreateCategories") end)
	if list.SetCurrentCategory then
		hooksecurefunc(list, "SetCurrentCategory", function(_, c) Watch("list:SetCurrentCategory", CatText(c)) end)
	end
	if panel.SelectCategory then
		hooksecurefunc(panel, "SelectCategory", function(_, c) Watch("SelectCategory", CatText(c)) end)
	end
	if ns.PickSettingsCategory then
		hooksecurefunc(ns, "PickSettingsCategory", function(_, c) Watch("PickSettingsCategory (after)", CatText(c)) end)
	end
	TSay("  watch: hooked CreateCategories, SetCurrentCategory, SelectCategory, PickSettingsCategory")
end
local function WatchSummary()
	local parts = {}
	for name, n in pairs(watchCounts) do parts[#parts + 1] = ("%s %d"):format(name, n) end
	table.sort(parts)
	TSay("  calls this way: " .. (#parts > 0 and table.concat(parts, ", ") or "none"))
end

-- (ours: two hub pages, so the left list's fold has a group to open and one
-- to fold, as it does when you go about the settings)
local function OurOpen(r, label)
	local ok, err = pcall(label == "show" and function() ShowUIPanel(_G.SettingsPanel) end
		or label == "category" and function() Settings.OpenToCategory(ns.settingsCategory:GetID()) end
		or function() ns.OpenOptions("Card Vision") end)
	if not ok then TSay("  open error: " .. tostring(err)) end
	if label == "show" or label == "category" then return end
	r:Sleep(1)
	local fine, why = pcall(ns.OpenOptions, "Chat")
	if not fine then TSay("  open error: " .. tostring(why)) end
end

local function AfterOpen(r, n, way, res)
	r:Sleep(1.5)
	r:Shot(way)
	WatchSummary()
	res.after, res.list = Scan(("way %d %s, after the open"):format(n, way), 15)
	TaintClose()
end

-- Way n's reload step: the settings closed, your click on Reload (a fresh
-- window for the way, the step after).
local function ReloadFor(n)
	return function(r)
		TaintClose()
		r:WaitFor(("Click Reload for way %d (%s): a fresh window for it."):format(n, TAINT_WAYS[n]),
			{ check = function() return false end, buttons = { { kind = "reload" } } })
	end
end

-- A way's start, after its reload: the game settled, out of a fight, the
-- scan before. Its results, or nil when it can't run.
local function Begin(r, n)
	local way = TAINT_WAYS[n]
	if not (CinematicDB and ns.DevErrorCount) then return r:Skip("the dev error box isn't loaded") end
	r:Sleep(2) -- (the game settled after the login)
	if InCombatLockdown() then
		TSay("  in a fight: waiting for its end")
		r:WaitFor("Paused till the fight ends.", { handsOff = true, check = function() return not InCombatLockdown() end })
	end
	TSay(("--- way %d %s (game %s, gamepad UI %s, GamePadEnable %s) ---"):format(n, way,
		tostring((select(4, GetBuildInfo()))), _G.SmartNavigation and "there" or "not there",
		tostring(GetCVar and GetCVar("GamePadEnable"))))
	TaintClose()
	local res = {}
	Results()[n] = res
	res.before = Scan(("way %d %s, before"):format(n, way), 5)
	WatchRebuilds()
	return res
end

-- Ways 2-4: ours, show, category, opened by us; hands off.
local function OurWay(n)
	return function(r)
		local res = Begin(r, n)
		if not res then return end
		local way = TAINT_WAYS[n]
		r:Prompt(("Way %d: %s. Just watch: hands off."):format(n, way), nil, 3, nil, true)
		OurOpen(r, way)
		AfterOpen(r, n, way, res)
	end
end

-- Ways 1 and 5: you open it (game), then for game+ours close it and ours.
local function GameWay(n)
	return function(r)
		local res = Begin(r, n)
		if not res then return end
		local way = TAINT_WAYS[n]
		r:WaitFor(("Way %d: press Escape, then click Options."):format(n), { check = PanelShown })
		if way == "game" then return AfterOpen(r, n, way, res) end
		r:Sleep(1.5)
		res.game, res.gameList = Scan(("way %d, after your open (game built it)"):format(n), 5)
		r:WaitFor("Now press Escape to close the settings.", { check = function() return not PanelShown() end })
		r:Sleep(1)
		OurOpen(r, "ours")
		AfterOpen(r, n, way, res)
	end
end

-- Way 6: ours and closed, then Escape > Options in a fight (PASS/FAIL).
local function FightWay(n)
	return function(r)
		local res = Begin(r, n)
		if not res then return end
		r:Prompt(("Way %d: opening our settings. Just watch: hands off."):format(n), nil, 3, nil, true)
		OurOpen(r, "ours")
		r:Sleep(1.5)
		WatchSummary()
		res.after, res.list = Scan(("way %d, after our open"):format(n), 15)
		TaintClose()
		r:WaitFor("Start a fight (attack a training dummy or any enemy). The test waits.", { check = InCombatLockdown })
		local blocked0 = BlockedCount()
		TSay(("  fight started, box has %d blocked entries"):format(blocked0))
		watchCounts = {}
		r:WaitFor("In the fight now press Escape, then click Options.", { check = PanelShown })
		local inFight = InCombatLockdown()
		r:Prompt("Got it, keep fighting a moment.", nil, 3)
		r:Sleep(3)
		r:Shot("fight")
		WatchSummary()
		res.blocked = BlockedCount() - blocked0
		if res.blocked > 0 then
			local _, stack = ns.DevErrorCount(HOOK)
			if stack then TSay("  newest blocked stack:\n" .. stack) end
		end
		r:Verdict(res.blocked == 0 and inFight, ("Escape > Options in a fight: blocked lines +%d (0 wanted), opened %s"):format(
			res.blocked, inFight and "in the fight" or "NOT in a fight"))
		r:WaitFor("Close the settings and end the fight. The test waits.",
			{ check = function() return not InCombatLockdown() and not PanelShown() end })
	end
end

ns.TestKit.Define({
	name = "taintopen",
	key = "taintOpenTest",
	title = "Taint open",
	about = "which way of opening the settings taints its lists, one /reload a way (steps 2n-1, 2n: way n)",
	needs = "Out of a fight; a training dummy or an enemy for the fight way",
	files = { "Options.lua", "QoL/Reload.lua" },
	setup = function(r) taint = r end,
	finish = function()
		-- The summary (tainted fields: all / in the left list; before: clean wanted).
		local results = CinematicDB.taintOpenResults or {}
		TSay("summary (tainted fields: all / in the left list; before: clean wanted):")
		for n, way in ipairs(TAINT_WAYS) do
			local res = results[n]
			if res then
				local line = ("before %d, after %d / list %d"):format(res.before or -1, res.after or -1, res.list or -1)
				if res.game then line = line .. (", after your open %d / list %d"):format(res.game, res.gameList or -1) end
				if res.blocked then line = line .. (", blocked in the fight %d (0 wanted)"):format(res.blocked) end
				TSay(("  %d %s: %s"):format(n, way, line))
			end
		end
		CinematicDB.taintOpenResults = nil
		TaintClose()
		taint = nil
	end,
	putBack = function()
		CinematicDB.taintOpenResults = nil
		return "the ways' results let go"
	end,
	steps = {
		{ key = "reload1", title = "reload for way 1 (game)", run = ReloadFor(1) },
		{ key = "game", title = "way 1: you open it (the control)", run = GameWay(1) },
		{ key = "reload2", title = "reload for way 2 (ours)", run = ReloadFor(2) },
		{ key = "ours", title = "way 2: ns.OpenOptions on two hub pages", handsOff = true, run = OurWay(2) },
		{ key = "reload3", title = "reload for way 3 (show)", run = ReloadFor(3) },
		{ key = "show", title = "way 3: ShowUIPanel from us", handsOff = true, run = OurWay(3) },
		{ key = "reload4", title = "reload for way 4 (category)", run = ReloadFor(4) },
		{ key = "category", title = "way 4: Settings.OpenToCategory from us", handsOff = true, run = OurWay(4) },
		{ key = "reload5", title = "reload for way 5 (game+ours)", run = ReloadFor(5) },
		{ key = "gameours", title = "way 5: you open and close it, then ours", run = GameWay(5) },
		{ key = "reload6", title = "reload for way 6 (fight)", run = ReloadFor(6) },
		{ key = "fight", title = "way 6: ours, then Escape > Options in a fight", run = FightWay(6) },
	},
})

-- /cine debug fightopen -----------------------------------------------------

local fight, fightHideHooked -- (fight: the fightopen kit run going, its r)
local function FSay(text)
	if fight then fight:Log(text) end
end
-- (yellow lines that reach chat while the test runs: what a player sees)
local yellow, yellowHooked = 0, false
local function CountYellow(_, text)
	if fight and type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text:find(LINE, 1, true) then
		yellow = yellow + 1
	end
end
local function Counts3()
	return BlockedCount(), yellow, ns.quietSettingsBlocks or 0
end
local function Ready(r)
	if not (ns.DevErrorCount and ns.QuietSettingsBlock) then
		r:Skip("the dev error box isn't loaded")
		return false
	end
	return true
end

ns.TestKit.Define({
	name = "fightopen",
	key = "fightOpenTest",
	title = "Fight open",
	about = "our settings opened in a real fight (gamepad UI), then Escape > Options in the next fight: 0 blocked lines",
	needs = "A training dummy or an enemy to fight, twice; out of a fight at the start",
	files = { "Options.lua", "Dev/ErrorWindow.lua" },
	setup = function(r)
		fight = r
		if not yellowHooked then
			yellowHooked = true
			for i = 1, (NUM_CHAT_WINDOWS or 10) do
				local frame = _G["ChatFrame" .. i]
				if frame and frame.AddMessage then hooksecurefunc(frame, "AddMessage", CountYellow) end
			end
		end
		-- (Who closes the window: twice it was gone by the fight's end with
		-- nothing of ours closing it, 2026-11-22. Each hide logged with the fight
		-- state and the stack; dev copy, this test only.)
		local panel = _G.SettingsPanel
		if panel and panel.HookScript and not fightHideHooked then
			fightHideHooked = true
			panel:HookScript("OnHide", function()
				if not fight then return end
				FSay(("  window hid: in a fight %s, lockdown %s, CineMode %s, stack:\n%s"):format(
					tostring(UnitAffectingCombat and UnitAffectingCombat("player")), tostring(InCombatLockdown()),
					tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(debugstack and debugstack(2, 14, 8))))
			end)
		end
		if PanelShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, _G.SettingsPanel) end
		FSay(("start: %s (game %s), gamepad UI %s, GamePadEnable %s"):format(ns.isRetail and "retail" or "Forever",
			tostring((select(4, GetBuildInfo()))), _G.SmartNavigation and "there" or "not there",
			tostring(GetCVar and GetCVar("GamePadEnable"))))
		pcall(TaintScan, "verdict INFO: before the fight", 5, FSay)
	end,
	finish = function() fight = nil end,
	steps = {
		{ key = "open", title = "our settings opened in a real fight", run = function(r)
			if not Ready(r) then return end
			r:WaitFor("Start a fight (attack a training dummy or any enemy). The test waits.", { check = InCombatLockdown })
			local box0, yellow0, quiet0 = Counts3()
			r:Prompt("In a fight, opening the settings. Just watch: hands off.", nil, 2, nil, true)
			local ok, err = pcall(ns.OpenOptions, "Card Vision")
			if not ok then FSay("  OpenOptions error: " .. tostring(err)) end
			r:Sleep(2)
			local box1, yellow1, quiet1 = Counts3()
			local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
			local open = PanelShown()
			FSay(("  in a fight %s, page shown %q, quiet mark %s, waits for the fight's end %s"):format(
				tostring(InCombatLockdown()), tostring(shown), tostring(ns.settingsOpenedInFight),
				tostring(ns.OptionsOpenAfterFight and ns.OptionsOpenAfterFight())))
			FSay(("  verdict INFO: yellow chat lines +%d (what players see), skipped by the box %d"):format(
				yellow1 - yellow0, quiet1 - quiet0))
			if box1 > box0 then
				local _, stack = ns.DevErrorCount(HOOK)
				if stack then FSay("  newest blocked stack:\n" .. stack) end
			end
			-- (Gamepad UI: no page pick in a fight, so the left list isn't moved
			-- under our taint; the page waits for the fight's end. 2026-11-22.)
			local waits, waitPage = false, nil
			if ns.SettingsPickAfterFight then waits, waitPage = ns.SettingsPickAfterFight() end
			r:Verdict(open and waits and waitPage == "Card Vision" and box1 == box0,
				("window %s (open wanted), page pick waits for the fight's end: %s (Card Vision wanted), dev box +%d (0 wanted)"):format(
					open and "open" or "closed", waits and tostring(waitPage) or "NO", box1 - box0))
			r:Shot("step 1") -- (no background: nothing of ours anchored to the game's window in a fight)
		end },
		{ key = "after", title = "fight over: our page comes up, then the settings closed", run = function(r)
			if not Ready(r) then return end
			local openAtEnd
			r:WaitFor("End the fight, leave the settings open. The test waits.", { check = function()
				openAtEnd = PanelShown()
				return not InCombatLockdown()
			end })
			r:Sleep(1.5)
			local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
			local waits = ns.SettingsPickAfterFight and ns.SettingsPickAfterFight()
			if not openAtEnd then
				-- (Closed in the fight: nothing to pick, rightly; not this step's check.)
				r:Skip(("the window was closed before the fight ended, so no page to check (still waiting %s, false wanted)"):format(
					tostring(waits)))
			else
				r:Verdict(shown == "Card Vision" and not waits, ("after the fight: page %q (Card Vision wanted), still waiting %s"):format(
					tostring(shown), tostring(waits)))
			end
			r:Shot("step 2")
			r:WaitFor("Press Escape to close the settings. The test waits.",
				{ check = function() return not InCombatLockdown() and not PanelShown() end })
			r:Sleep(0.5)
			r:Verdict(not ns.settingsOpenedInFight, ("quiet mark after the fight: %s (off wanted)"):format(
				ns.settingsOpenedInFight and "STILL ON" or "off"))
			local ok, err = pcall(TaintScan, "verdict INFO: after the fight", 10, FSay)
			if not ok then FSay("  taint scan error: " .. tostring(err)) end
		end },
		{ key = "next", title = "a new fight, Escape > Options opened by you", run = function(r)
			if not Ready(r) then return end
			r:WaitFor("Start ANOTHER fight. The test waits.", { check = InCombatLockdown })
			local box0, yellow0 = Counts3()
			r:WaitFor("In the fight press Escape, then click Options.", { check = PanelShown })
			local inFight = InCombatLockdown()
			r:Prompt("Got it, keep fighting a moment.", nil, 3)
			r:Sleep(3)
			local box1, yellow1 = Counts3()
			FSay(("  in a fight %s, quiet mark %s"):format(tostring(inFight), tostring(ns.settingsOpenedInFight)))
			if box1 > box0 then
				local _, stack = ns.DevErrorCount(HOOK)
				if stack then FSay("  newest blocked stack:\n" .. stack) end
			end
			r:Verdict(inFight and box1 == box0 and yellow1 == yellow0,
				("Escape > Options in a new fight: dev box +%d, yellow chat lines +%d (0 and 0 wanted)"):format(
					box1 - box0, yellow1 - yellow0))
			r:Shot("step 3")
			r:WaitFor("Close the settings and end the fight. The test waits.",
				{ check = function() return not InCombatLockdown() and not PanelShown() end })
		end },
	},
})

-- The test kit: what every self-running in-game test needs, done once, so a
-- test only says its steps (dev copy only). The /test skill's rules
-- (.claude/skills/test/SKILL.md) are built in:
--   * one command, /cine debug <name> [full | step numbers | restore]; typed again
--     while it runs, it stops;
--   * each step in the big lasting box (ns.PadTestBox), no hidden time limit
--     (WaitFor waits as long as it takes), a DONE box at the end;
--   * buttons above the box, never a typed command: Skip step and Stop on
--     every step, a prompt's own answers (WaitFor buttons = { "Yes", "No" }),
--     and the game's own actions by a secure click: { kind = "editmode" }
--     opens Edit Mode, { kind = "reload" } reloads and the run picks up at
--     the next step (Kit.ShowButtons for old tests too);
--   * CineMode off for the run (kept off), back after;
--   * the settings a test changes saved in CinematicDB.<key>Undo before the
--     first change, put back at the end or, after a /reload mid-run, at the
--     next login;
--   * a context line first (client, build, zone, combat, group, addons,
--     settings, CVars), a state line and the dev error / BLOCKED counts per
--     step, probe lines (type, secret, value, error, rule id) and PASS /
--     FAIL / SKIP verdicts, the game console's lines and CVar changes as
--     they come (console: / cvar: lines, repeats counted), paced screenshots (one a second at most: the
--     file is named by the second), r:Shot(label, { behind = frame }) puts
--     a solid background behind the frame(s) the shot is about, for that
--     shot only: use it on every shot of a frame or text;
--   * the log in CinematicDB.<key>Log, the run before in <key>PrevLog, so a
--     rerun doesn't lose it before .claude/skills/test/read_log.py archives it;
--   * every box opens with YOUR TURN (orange, a sound, again while it waits)
--     or HANDS OFF (blue, quiet): a wait the user does nothing for takes
--     handsOff = true (r:WaitFor opts, r:Prompt's 5th, a step's own);
--   * each step's errors on their own lines, each error stamped with the
--     test and step it came in (ns.DevErrorContext); the red error window
--     held till the run ends, out of every shot.
--
-- Focused runs (the user, 2026-11-22: "once we know something works ...
-- test just what we need", one full test at the end): what's proven
-- isn't asked again while working on something else.
--   * a step with proven = "what proved it (ledger run)" is left out of a
--     run; the start line says which and why;
--   * inside a step, `if not r:Proven("what proved it") then <check> end`
--     leaves out one check or question (a Reload box asked about, a shot
--     already looked at) the same way;
--   * /cine debug <name> full runs everything, proven or not: the final
--     test before a commit or release. Step numbers run just those.
--
-- A test:
--   ns.TestKit.Define({
--     name = "example", key = "exampleTest", title = "Example test",
--     about = "what it checks, one line",        -- /cine debug kit lists it
--     settings = { "someSetting" },              -- ns.db keys it may change
--     cvars = { "nameplateShowAll" },            -- logged in the context line
--     consoleWords = { "camera" },               -- every CVar/command with the word: value, default, flags
--     console = false,                           -- (only to leave out the live console: / cvar: lines)
--     cineMode = true,                           -- (only to leave CineMode alone)
--     needs = "be in a city",                    -- where to be / what to have: the test queue shows it
--     addons = { "Leatrix_Plus" },               -- addons that must be loaded (ns.AddonUp) at the start: else the run
--                                                -- stops with ONE line, "setup not met: X not loaded" (and
--                                                -- testqueue.py refuses one that is not installed).
--                                                -- Installed but not enabled: the kit enables it, saves, asks for
--                                                -- a Reload and turns it off again at the end (addonsEnable = false
--                                                -- stops instead). Leave it out on a test with a solo step.
--     character = function() return ok, "a character with X" end, -- the queue holds it till ok (Q.Place)
--     gamepad = false,                           -- the gamepad UI off (true: on) before step 1, asked for
--                                                -- if not; set it on EVERY test whose result can differ
--     on = { "shoulderCam", "cine" },            -- what must be on for any verdict to mean something (a step may
--                                                -- have its own on = { ... } too): a setting's key, "cine" (CineMode),
--                                                -- { cvar = "nameplateShowEnemies", is = "1" }, { module = "style" }
--                                                -- or { "words", function() return on, why end }. Looked at before a
--                                                -- step's first verdict, after its own setup. Off: ONE line says what,
--                                                -- the test's stops the run, a step's ends the step (Run:OnProblem).
--     context = function(run) return "..." end,  -- more for the context line
--     putBack = function(extra) return "..." end, -- puts back run.undo.extra
--     steps = {
--       { key = "read", title = "mana read", run = function(r)
--           local ok, v = r:Probe("UnitPower(player,0)", UnitPower, "player", 0)
--           r:Verdict(ok, "UnitPower read")
--       end },
--       -- (gameOnly = "why" on a step: only the game can show it, the offline tryout, Tools/rehearse.py,
--       -- leaves it alone.)
--       { key = "hit", title = "one hit", run = function(r)
--           r:WaitFor("Hit any mob once", { events = { "UNIT_COMBAT" } })
--           r:Shot("after the hit")
--       end },
--     },
--   })
-- Timers on the box all run long: time on this step, on the whole run, and
-- a countdown when it's known how long it takes: a step's seconds = N (the
-- test's own hands-off steps), or r:Prompt(text, sub, seconds) and
-- r:WaitFor(text, { seconds = N }). (The user, 2026-11-21: "i want timers".)
-- Inside a step (it runs in a coroutine): r:Log, r:Verdict, r:Pass, r:Fail,
-- r:Skip, r:Probe, r:Set (setting, undo saved), r:Sleep, r:Shot, r:Prompt,
-- r:Overlaps(control, page) (what a placed control covers: check every new one),
-- r:WaitFor, r:Fields, r:Click (a call the game takes from a click only:
-- SendChatMessage...; from a step it's "blocked: resume()"). Never call r:Sleep / r:Shot / r:WaitFor from inside
-- a pcall (Lua 5.1 can't yield across it).
local _, ns = ...

local Kit = {}
ns.TestKit = Kit
local defs, order = {}, {}
local current -- the run going now (one at a time)
local NIL = "<nil>" -- (SavedVariables keeps no nils in a table)
local backs, HideBacks -- (the screenshot backgrounds, below)
-- (Shot timing, from the shotrate probe, run q4dec 2026-12-18 on Forever at 80 fps: the game names a
-- file by the second, so two calls less than 1 s apart can make ONE file; a gap of 1.0 s never
-- collided (real gaps 1.002 to 1.005), 1.05 is the floor kept. The picture is taken within 0.03 s
-- of the call: a box shown again in the same frame IS in it, shown 0.03 s later is NOT, and 0.1 s
-- hidden before the call was enough. So the box is hidden for SHOT_HIDE before and SHOT_HOLD
-- after the call, not for the whole wait. SHOT_BEFORE: the settle time before it, box up.)
local SHOT_BEFORE, SHOT_GAP, SHOT_HIDE, SHOT_HOLD = 1.5, 1.05, 0.1, 0.1
local lastShotCall = 0 -- (GetTime of the last Screenshot() call: the next waits SHOT_GAP after it)

-- A value for the log: a secret one as "secret" (one secret piece makes the
-- whole line secret, and the log keeps only "secret" for it).
local function Shown(value)
	if issecretvalue and issecretvalue(value) then return "secret" end
	local kind = type(value)
	if kind == "table" then return "table" end
	if kind == "string" then return ("%q"):format(#value > 120 and value:sub(1, 120) .. "..." or value) end
	local ok, text = pcall(tostring, value)
	return ok and text or "?"
end
Kit.Shown = Shown

local function IsSecret(value)
	return (issecretvalue and issecretvalue(value)) and true or false
end

local function Client()
	if ns.isRetail then return "retail" end
	return ns.isClassicEra and "classic_era" or "forever"
end

local function Try(fn, ...)
	local ok, value = pcall(fn, ...)
	if ok and type(value) == "string" and not IsSecret(value) then return value end
	return ok and Shown(value) or "?"
end

-- Where you are and what's going on: on the context line and each step's.
local function StateLine()
	local inside, kind = false, "?"
	pcall(function() inside, kind = IsInInstance() end)
	-- Health and the main power too (2026-12-16, Polestar kit runs q78ca, q2a99:
	-- PlayerFrame's alpha read "secret" in one stage and 1 in the next, and the
	-- state line couldn't say whether the character's health or mana differed).
	-- A secret value reads "secret" here, as everywhere in the log.
	return ("combat %s, lockdown %s, %s (%s), group %s, mounted %s, dead %s, CineMode %s, health %s/%s, power %s/%s"):format(
		Try(UnitAffectingCombat, "player"), Try(InCombatLockdown), Try(GetZoneText),
		inside and tostring(kind) or "outside", Try(GetNumGroupMembers), Try(IsMounted),
		Try(UnitIsDeadOrGhost, "player"), Try(ns.IsCineModeOn),
		Try(UnitHealth, "player"), Try(UnitHealthMax, "player"), Try(UnitPower, "player"), Try(UnitPowerMax, "player"))
end
Kit.StateLine = StateLine

local function Counts()
	if not ns.DevErrorCount then return 0, 0 end
	local function Sum(kinds)
		local n = 0
		for _, kind in ipairs(kinds) do n = n + (ns.DevErrorCount(kind) or 0) end
		return n
	end
	-- (The kinds Dev/ErrorWindow.lua taps.)
	return Sum({ "error", "error (BugGrabber)" }),
		Sum({ "blocked", "forbidden", "blocked (no event)", "blocked (chat line only)" })
end

local function Addons()
	local names = {}
	local ok, count = pcall(C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns or function() return 0 end)
	count = ok and type(count) == "number" and count or 0
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
	for i = 1, count do
		local name = info and info(i)
		if name and loaded and loaded(i) and not name:find("^Blizzard_") then names[#names + 1] = name end
	end
	return #names .. ": " .. table.concat(names, ", ")
end

-- The log ------------------------------------------------------------------

-- (run.copyKey: the test queue's copy of this log, Dev/TestQueue.lua, taken
-- at the run's end: what's said after that, the errors after the test, goes
-- into the copy too, or the queue's session never sees them.)
local function Say(run, text)
	local line = date("%H:%M:%S") .. " " .. text
	local log = CinematicDB and CinematicDB[run.def.key .. "Log"]
	if log then log[#log + 1] = line end
	local copy = run.copyKey and CinematicDB and CinematicDB[run.copyKey]
	if type(copy) == "table" and copy ~= log then copy[#copy + 1] = line end
end

-- Error inspection (the user, 2026-11-25: "add it to the test kit. inspect
-- errors"; a blocked call fired 2 times in a cdmboth run and x36 after its
-- DONE, and the counts alone never said what it was). Each red-window entry's
-- count is kept at the start; at the end every entry that grew gets a line:
-- its kind, how many, its first Cinematic file:line and whether that's in the
-- test's own files (def.files, paths like "UI/CooldownBoth.lua") or another
-- feature's. Then watched on to the /reload: what fires after DONE is logged
-- too ("after the test"), into the same log, before it's saved.
local function Snapshot()
	local counts = {}
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do counts[entry] = entry.count end
	return counts
end
local function Where(stack)
	if type(stack) ~= "string" then return nil end
	return stack:match("Cinematic%w*[/\\]([^:%]]+%.lua%]?:%d+)")
end
local function Inspect(run, before, label)
	local lines, grown = {}, {}
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		local grew = entry.count - (before[entry] or 0)
		if grew > 0 then
			local where = Where(entry.stack)
			where = where and where:gsub("%]", "") or nil
			local mine
			for _, file in ipairs(run.def.files or {}) do
				-- (gsub's count in parens out: it'd be find's start, lua-multireturn-traps.)
				local pattern = (file:gsub("%.", "%%."):gsub("/", "[/\\]"))
				if where and where:find(pattern) then mine = true end
			end
			local owner = not where and ("(no Cinematic line: " .. tostring(entry.source) .. ")")
				or mine and "THIS TEST'S FEATURE"
				or (run.def.files and "another feature: say whose and get it fixed" or "owner: check the file")
			-- (Which step it first came in: the per-step inspections, StepErrors.)
			local first = run.errorFirst and run.errorFirst[entry]
			lines[#lines + 1] = ("  %s %s x%d: %s | at %s | %s%s"):format(label, entry.kind, grew,
				tostring(entry.message):sub(1, 140), tostring(where), owner, first and (" | first in " .. first) or "")
			grown[#grown + 1] = { entry = entry, kind = entry.kind, count = grew, where = where, owner = owner,
				mine = mine and true or false, message = tostring(entry.message):sub(1, 140), first = first }
		end
	end
	return lines, grown
end

-- Each step's own errors (the user, 2026-11-25: "make sure we know what step
-- opened the error"): a snapshot when a step (or the setup) starts; when it
-- ends, every error that grew in it gets a "step 3 probe error:" line, and the
-- first step each came in is kept for the run's closing lines and the queue.
local function StepLabel(run)
	if run.step then return ("step %d %s"):format(run.stepNumber or 0, tostring(run.step.key)) end
	return "setup"
end
local function StepErrorsClose(run)
	local snap = run.stepSnap
	run.stepSnap = nil
	if not snap then return end
	local label = run.stepLabel or "setup"
	local lines, grown = Inspect(run, snap, label .. " error:")
	run.errorFirst = run.errorFirst or {}
	for _, g in ipairs(grown) do
		if not run.errorFirst[g.entry] then run.errorFirst[g.entry] = label end
	end
	for _, line in ipairs(lines) do Say(run, line) end
	run.stepErrors = (run.stepErrors or 0) + #grown
end
local function StepErrorsOpen(run)
	run.stepSnap, run.stepLabel = Snapshot(), StepLabel(run)
end
Kit.InspectErrors = Inspect
Kit.ErrorSnapshot = Snapshot
local afterWatch -- { run, snap }: the last finished run, watched to the /reload
-- The after-watch's lines, written once: at the /reload, or when the next run
-- starts (in the test queue that's seconds later; it used to drop them, so a
-- queued test's errors after its DONE were never seen, 2026-11-25).
local function FlushAfter(upTo)
	local watch = afterWatch
	afterWatch = nil
	if not watch then return end
	local lines = Inspect(watch.run, watch.snap, "after the test:")
	Say(watch.run, ("errors after the test (DONE to %s): %d kind(s)%s"):format(upTo, #lines,
		#lines > 0 and "; list each in the reply with its owner" or ""))
	for _, line in ipairs(lines) do Say(watch.run, line) end
end
Kit.FlushAfterErrors = FlushAfter

-- The red error window held back while a run (or the test queue, between its
-- tests too) goes: it opened over the test's screenshots (the user,
-- 2026-11-25: "ruins the test"). Errors are still counted and logged; the
-- window opens when the run, or the whole queue, ends.
function ns.DevErrorWindowHeld()
	return (current and not current.stopped) or (CinematicDB and CinematicDB.testQueueRun) and true or false
end

-- Where an error came (ErrorWindow.lua stamps each one with it, in the window
-- and its saved deverror line): the test and step going, or between tests.
function ns.DevErrorContext()
	local run = current
	if run and not run.stopped then
		if run.step then
			return ("%s step %d/%d %s"):format(run.def.name, run.stepNumber or 0, #run.def.steps, tostring(run.step.key))
		end
		return run.def.name .. " setup"
	end
	if afterWatch then return "after " .. afterWatch.run.def.name .. "'s DONE" end
	if CinematicDB and CinematicDB.testQueueRun then return "test queue, between tests" end
	return nil
end
do
	local logout = CreateFrame("Frame")
	logout:RegisterEvent("PLAYER_LOGOUT")
	logout:SetScript("OnEvent", function()
		FlushAfter("/reload")
		-- (A run going at the reload, its Reload button: the error window
		-- starts empty after it, so what came before is inspected now.)
		local run = current
		if run and not run.stopped and run.errorSnap then
			local lines = Inspect(run, run.errorSnap, "during the test:")
			Say(run, ("errors during the test, to this reload: %d kind(s)"):format(#lines))
			for _, line in ipairs(lines) do Say(run, line) end
		end
	end)
end

-- The game's console, live: what the engine says while a run goes ------------
-- (CONSOLE_MESSAGE: Lua errors with their stack, Blizzard's own too, warnings,
-- "Test CVar test_cameraOverShoulder has been set to 0.02", "CVar ... failed
-- validation"; CVAR_UPDATE: each CVar change) as console: / cvar: lines in
-- the step they came in. Blizzard_Console gets them without -console too
-- (retail's saved history held our errors, 2026-11-20). The same line again
-- is counted, not logged (the counts at the end); at most CONSOLE_CAP lines a
-- run. A test's console = false leaves it out. (Tools/console-findings.md)
local CONSOLE_CAP = 150
local CONSOLE_KIND = { [3] = "console error: ", [4] = "console warning: " }
local consoleWatch = CreateFrame("Frame")

local function Plain(value)
	if IsSecret(value) then return "secret" end
	local text = tostring(value):gsub("\r?\n+$", ""):gsub("\r?\n", " | ")
	return #text > 400 and (text:sub(1, 400) .. "...") or text
end

-- (key: what makes two lines "the same". A CVar's changes are one key per
-- CVar, a console line's one per its words with the numbers taken out: Shoulder
-- Cam wrote test_cameraOverShoulder ~80 times in one wait (platematch,
-- 2026-11-23), each value its own line before. The first is logged, the rest
-- counted, the last kept for the end line.)
local function ConsoleLine(run, text, key)
	key = key or text
	local seen = run.consoleSeen
	run.consoleLast[key] = text
	if seen[key] then
		seen[key] = seen[key] + 1
		run.consoleRepeats = run.consoleRepeats + 1
		return
	end
	seen[key] = 1
	if run.consoleLines >= CONSOLE_CAP then
		run.consoleOver = run.consoleOver + 1
		return
	end
	run.consoleLines = run.consoleLines + 1
	Say(run, "  " .. text)
end

consoleWatch:SetScript("OnEvent", function(_, event, a, b)
	local run = current
	if not (run and run.consoleSeen and not run.stopped) then return end
	if event == "CVAR_UPDATE" then
		ConsoleLine(run, ("cvar: %s = %s"):format(Plain(a), Plain(b)), "cvar: " .. Plain(a))
	else
		local text = (CONSOLE_KIND[b] or "console: ") .. Plain(a)
		ConsoleLine(run, text, (text:gsub("%-?%d+%.?%d*", "#")))
	end
end)

local function ConsoleStart(run)
	if run.def.console == false then return end
	run.consoleSeen, run.consoleLast, run.consoleLines, run.consoleRepeats, run.consoleOver = {}, {}, 0, 0, 0
	pcall(consoleWatch.RegisterEvent, consoleWatch, "CONSOLE_MESSAGE")
	pcall(consoleWatch.RegisterEvent, consoleWatch, "CVAR_UPDATE")
end

-- The end: how many, and the lines that came more than once.
local function ConsoleEnd(run)
	consoleWatch:UnregisterAllEvents()
	if not run.consoleSeen then return end
	local text = ("console: %d line(s) logged, %d repeat(s) counted, %d over the cap"):format(run.consoleLines,
		run.consoleRepeats, run.consoleOver)
	local many = {}
	for key, n in pairs(run.consoleSeen) do
		if n > 1 then many[#many + 1] = { line = run.consoleLast[key] or key, n = n } end
	end
	table.sort(many, function(x, y) return x.n > y.n end)
	-- (Each with its last value: "x80 cvar: test_cameraOverShoulder = 0.02".)
	for i = 1, math.min(5, #many) do text = text .. ("; x%d %s"):format(many[i].n, many[i].line:sub(1, 120)) end
	Say(run, text)
end

-- The console's own words for a test's consoleWords (context line): each
-- CVar or command whose name has the word, a CVar with its value, default
-- and flags (C_CVar.GetCVarInfo), its help line if it has one.
local CONSOLE_WORD_CAP = 40
local function ConsoleWords(words, parts, cap)
	cap = cap or CONSOLE_WORD_CAP -- (a step listing a whole family passes its own)
	local all = _G.ConsoleGetAllCommands
	if not all then
		parts[#parts + 1] = "console words: no ConsoleGetAllCommands on this client"
		return
	end
	local ok, list = pcall(all)
	if not ok or type(list) ~= "table" then
		parts[#parts + 1] = "console words: ConsoleGetAllCommands failed: " .. tostring(list)
		return
	end
	local info = (C_CVar and C_CVar.GetCVarInfo) or _G.GetCVarInfo
	for _, word in ipairs(words) do
		local want, found = tostring(word):lower(), {}
		for _, c in ipairs(list) do
			if type(c) == "table" and type(c.command) == "string" and c.command:lower():find(want, 1, true) then
				found[#found + 1] = c
			end
		end
		table.sort(found, function(x, y) return x.command:lower() < y.command:lower() end)
		parts[#parts + 1] = ("console word %q: %d match(es)%s"):format(want, #found,
			#found > cap and (", first " .. cap) or "")
		for i = 1, math.min(#found, cap) do
			local c = found[i]
			local line
			if c.commandType == 0 and info then
				local got = { pcall(info, c.command) }
				if got[1] then
					local flags = {}
					local names = { "account", "character", "locked", "secure", "read-only" }
					for k = 4, 8 do if got[k] then flags[#flags + 1] = names[k - 3] end end
					line = ("  %s = %s (default %s%s)"):format(c.command, Plain(got[2]), Plain(got[3]),
						#flags > 0 and (", " .. table.concat(flags, ", ")) or "")
				else
					line = ("  %s (CVar, info failed)"):format(c.command)
				end
			else
				line = ("  %s (%s)"):format(c.command, c.commandType == 0 and "CVar" or "command")
			end
			if type(c.help) == "string" and c.help ~= "" then line = line .. " " .. ("%q"):format(Plain(c.help)) end
			parts[#parts + 1] = line
		end
	end
end
Kit.ConsoleWords = ConsoleWords

-- Undo: saved before the first change, put back at the end or next login ---

local function UndoKey(def) return def.key .. "Undo" end

local readyRecipes = {} -- (other addons' ready recipes: Kit.DefineAddonReady, below)

-- Lossless shots (the user 2026-12-08: JPG's 8 x 8 blocks showed as a "weird
-- texture" round the welcome window's switches): a run's shots PNG at full
-- quality, set at its first shot, the player's own format put back with the
-- rest at its end (or Stop). Kept in CinematicDB, so a run cut off by a
-- /reload still puts it back at the next login. A setting the game doesn't
-- have (nil) is left alone, and the shot's line says what it got.
local SHOT_CVARS = { screenshotFormat = "png", screenshotQuality = "10" }
local function CVarGet(name)
	local ok, value = pcall(C_CVar and C_CVar.GetCVar or GetCVar, name)
	return ok and value or nil
end
local function CVarSet(name, value)
	return pcall(C_CVar and C_CVar.SetCVar or SetCVar, name, value)
end
local function LosslessShots()
	local was = CinematicDB.kitShotWas
	if not was then
		was = {}
		for name, want in pairs(SHOT_CVARS) do
			local old = CVarGet(name)
			if old ~= nil then
				was[name] = old
				CVarSet(name, want)
			end
		end
		CinematicDB.kitShotWas = was
	end
	local format = CVarGet("screenshotFormat")
	return format == "png" and "png" or ("png not taken: " .. tostring(format))
end
local function ShotsBack()
	local was = CinematicDB and CinematicDB.kitShotWas
	if not was then return nil end
	for name in pairs(SHOT_CVARS) do
		if was[name] ~= nil then CVarSet(name, was[name]) end
	end
	CinematicDB.kitShotWas = nil
	return "screenshot format put back (" .. tostring(was.screenshotFormat) .. ")"
end

local function PutBack(def)
	local shotsBack = ShotsBack()
	local undo = CinematicDB and CinematicDB[UndoKey(def)]
	if not undo then return "nothing to put back" .. (shotsBack and ", " .. shotsBack or "") end
	local said = { shotsBack }
	local db = ns.db
	if db and undo.settings then
		local n = 0
		for key, value in pairs(undo.settings) do
			if value == NIL then value = nil end
			db[key] = value
			n = n + 1
		end
		said[#said + 1] = n .. " setting(s) put back"
		if ns.BumpSettings then ns.BumpSettings() end
	end
	if def.putBack then
		local ok, text = pcall(def.putBack, undo.extra or {})
		said[#said + 1] = ok and tostring(text or "own state put back") or ("own put back failed: " .. tostring(text))
	end
	-- (Addons the kit's own addons gate turned on: off again, loaded till the next reload.)
	local turnedOn = undo.extra and undo.extra.kitAddonsEnabled
	if type(turnedOn) == "table" and C_AddOns and C_AddOns.DisableAddOn then
		for _, name in ipairs(turnedOn) do pcall(C_AddOns.DisableAddOn, name) end
		if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
		said[#said + 1] = "addons turned off again: " .. table.concat(turnedOn, ", ")
	end
	-- (What an addon's ready recipe changed, whichever test made it ready.)
	for key in pairs(undo.extra or {}) do
		local addon = type(key) == "string" and key:match("^ready:(.+)$")
		local recipe = addon and readyRecipes[addon]
		if recipe and recipe.putBack then
			local ok, text = pcall(recipe.putBack, undo.extra)
			said[#said + 1] = ok and tostring(text or (addon .. " put back")) or (addon .. " put back failed: " .. tostring(text))
		end
	end
	-- (A plate setup a step didn't let go: Run:PlateSetup, below.)
	if (undo.extra and undo.extra.plateSetup) or Kit.PlateSetupMode then
		local ok, text = pcall(Kit.PlateSetupLetGo)
		said[#said + 1] = ok and tostring(text or "plate setup let go") or ("plate setup let go failed: " .. tostring(text))
	end
	if undo.cineWas and ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
		said[#said + 1] = "CineMode back on"
	end
	CinematicDB[UndoKey(def)] = nil
	if ns.RefreshOptions then pcall(ns.RefreshOptions) end
	return table.concat(said, ", ")
end
Kit.PutBack = function(name) return defs[name] and PutBack(defs[name]) end

-- A run's methods ------------------------------------------------------------

local Run = {}
Run.__index = Run

function Run:Log(text) Say(self, "  " .. tostring(text)) end

-- What of a test's or step's `on` list isn't on now: words, or nil when all is.
-- (2026-12-28: 32 runs in ten days were lost to a setup that didn't hold, and more
-- "test-bug" ones judged a feature with CineMode, its switch or a game setting off.
-- Each FAIL looked like the feature's; the one that mattered was never logged.)
function Run:OnProblem(list)
	local off = {}
	local function Add(what, why) off[#off + 1] = why and ("%s (%s)"):format(what, tostring(why)) or what end
	for _, each in ipairs(list or {}) do
		if each == "cine" then
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) then Add("CineMode is off")
			elseif not ns.lastCinematic then Add("CineMode is on but held back", ns.cineOffWhy) end
		elseif type(each) == "string" then
			local value = ns.db and ns.db[each]
			local tick = ns.OUTSIDE_CINE and ns.OUTSIDE_CINE[each]
			if not value then Add(("setting %s is %s"):format(each, tostring(value)))
			elseif tick and ns.db[tick] == false and not ns.lastCinematic then
				Add(("%s plays only in CineMode now"):format(each), tick .. " is off, CineMode too")
			end
		elseif each.cvar then
			local value, want = CVarGet(each.cvar), tostring(each.is or "1")
			if tostring(value) ~= want then Add(("game setting %s is %s, not %s"):format(each.cvar, tostring(value), want)) end
		elseif each.module then
			if not (ns.ModuleLoaded and ns.ModuleLoaded(each.module)) then Add(("part %s isn't loaded"):format(each.module)) end
		else
			local ok, on, why = pcall(each[2])
			if not ok then Add(tostring(each[1]) .. " couldn't be read", on)
			elseif not on then Add(tostring(each[1]) .. " is off", why) end
		end
	end
	return #off > 0 and table.concat(off, "; ") or nil
end

-- Before a step's first verdict: its test's `on` list and its own. True: the verdict counts.
-- (offOk on a step: a control that is off on purpose, a SKIP in place of the FAIL.)
function Run:OnGate()
	local step = self.step
	if not step or self.onLooked == step then return true end
	self.onLooked = step
	local whole, own = self:OnProblem(self.def.on), self:OnProblem(step.on)
	if not (whole or own) then return true end
	local why = "setup not met: " .. table.concat({ whole or own, whole and own }, "; ")
	if whole then self:Abort(why) return false end
	if step.offOk then self:Skip(why) else self:Verdict(false, why) end
	if self.co and coroutine.running() == self.co then
		-- (The step ends here, the next one goes on: what it says after this would judge a feature that's off.)
		self.co = nil
		C_Timer.After(0, function() if current == self and not self.stopped and not self.co then self:Next() end end)
		coroutine.yield()
	end
	return false
end

-- A step's first FAIL says what was off as it came, declared or not: the settings the test
-- names, those held to CineMode, and CineMode. (Dev only, once a failed step.)
function Run:SayOff()
	local step, off = self.step, {}
	if not step or self.offSaid == step then return end
	self.offSaid = step
	for _, key in ipairs(self.def.settings or {}) do
		local tick = ns.OUTSIDE_CINE and ns.OUTSIDE_CINE[key]
		if ns.db[key] == false then off[#off + 1] = key
		elseif tick and ns.db[tick] == false and not ns.lastCinematic then off[#off + 1] = key .. " (only in CineMode)" end
	end
	Say(self, ("  off as it failed: CineMode %s%s"):format(ns.lastCinematic and "on" or "off",
		#off > 0 and "; settings off: " .. table.concat(off, ", ") or "; none of the test's settings off"))
end

function Run:Verdict(ok, text)
	if not self:OnGate() then return ok end
	local step = self.step
	if ok then self.pass = self.pass + 1 else self.fail = self.fail + 1 end
	local line = ("%s %s: %s"):format(ok and "PASS" or "FAIL", step and step.key or "run", tostring(text))
	-- (q817d passed "and in CineMode" with CineMode off: KeepCineOff.)
	if step and self.cineCutStep == step then
		line = line .. " [the kit turned CineMode off in this step: no proof of CineMode]"
	end
	self.verdicts[#self.verdicts + 1] = line
	Say(self, "  verdict " .. line)
	if not ok then self:SayOff() end
	return ok
end
function Run:Pass(text) return self:Verdict(true, text) end
function Run:Fail(text) return self:Verdict(false, text) end

-- The rest can't run (what it needs isn't there: the gamepad UI off for a
-- gamepad test, padclose 2026-11-29 went on through every step without it):
-- a FAIL that says why, the run stopped and put back, the box says why. No
-- step after it runs, nor the rest of this one (its coroutine is never
-- resumed). From setup or a step.
function Run:Abort(why)
	why = tostring(why)
	self:Verdict(false, "test stopped: " .. why)
	self.abortWhy = why
	Kit.Finish(self, false)
	if self.co and coroutine.running() == self.co then coroutine.yield() end
end

-- A check the rest needs: a PASS, or Abort with the same words.
function Run:Require(ok, text)
	if ok then return self:Verdict(true, text) end
	self:Abort("needed, not so: " .. tostring(text))
end
-- A feature the step needs playing where you are. A pause by place is the
-- feature's own rule, not a fail (2026-12-10, qbe46: the Shoulder Cam paused
-- "indoors" in Stormwind, so the step's clicks "failed"). fn() returns on,
-- why. On: a line, and on. Not on: the box says why and waits for it to come
-- on (you go where it plays), with the box's Skip step, Later and Requeue.
function Run:NeedsOn(what, fn)
	local function Read()
		local ok, on, why = pcall(fn)
		if not ok then return false, "error: " .. tostring(on) end
		return on and true or false, why
	end
	local on, why = Read()
	if on then
		Say(self, ("  needs %s: on"):format(tostring(what)))
		return true
	end
	Say(self, ("  needs %s: not on here (%s)"):format(tostring(what), tostring(why)))
	self:WaitFor(("%s isn't on here (%s). Go where it plays, or press Later or Requeue."):format(tostring(what),
		tostring(why)), { check = function() return (Read()) or nil end })
	Say(self, ("  needs %s: on now"):format(tostring(what)))
	return true
end
function Run:Skip(why)
	self.skip = self.skip + 1
	local line = ("SKIP %s: %s"):format(self.step and self.step.key or "run", tostring(why))
	self.verdicts[#self.verdicts + 1] = line
	Say(self, "  verdict " .. line)
end

-- One fact read, logged in one greppable line:
--   probe <label>: ok=true type=number secret=false value=42 err=nil [more=...] [rule=<id>]
-- The label can be { label = "...", rule = "<engine rule id>" }: the line
-- then names the rule it checks, for check log to update.
function Run:Probe(label, fn, ...)
	local rule
	if type(label) == "table" then label, rule = label.label, label.rule end
	local results = { pcall(fn, ...) }
	local ok, value = results[1], results[2]
	local line = ("probe %s: ok=%s type=%s secret=%s value=%s err=%s"):format(tostring(label), tostring(ok),
		ok and type(value) or "-", ok and tostring(IsSecret(value)) or "-", ok and Shown(value) or "-",
		ok and "nil" or Shown(value))
	if ok and #results > 2 then
		local more = {}
		for i = 3, #results do more[#more + 1] = Shown(results[i]) end
		line = line .. " more=" .. table.concat(more, ",")
	end
	if rule then line = line .. " rule=" .. rule end
	Say(self, "  " .. line)
	return ok, value, select(3, unpack(results))
end

-- Several fields of one thing in one line, each read on its own (a secret or
-- erroring one doesn't lose the rest): r:Fields("plate 1", { alpha = fn, ... }).
function Run:Fields(label, readers)
	local keys, parts = {}, {}
	for key in pairs(readers) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local ok, value = pcall(readers[key])
		parts[#parts + 1] = key .. "=" .. (ok and Shown(value) or "error")
	end
	Say(self, ("  fields %s: %s"):format(label, table.concat(parts, " ")))
end

-- A setting changed for the run: its value before saved in the undo first.
local refreshQueued -- (one Settings refresh a frame, however many sets)
function Run:Set(key, value)
	local undo = CinematicDB[UndoKey(self.def)]
	undo.settings = undo.settings or {}
	if undo.settings[key] == nil then
		local was = ns.db[key]
		undo.settings[key] = was == nil and NIL or was
	end
	ns.db[key] = value
	if ns.BumpSettings then ns.BumpSettings() end -- (every ns.SettingsGate asks again: Core.lua)
	-- (Settings open: its controls read again, once, the next frame, as a
	-- player coming back to the page sees them. q7d6c set a card's own
	-- Letterbox scale with the Events tab open and read its row's chip
	-- stale: a wasted run, the post-mortem 2026-12-11.)
	if not refreshQueued and SettingsPanel and SettingsPanel:IsShown() and ns.lowHealthKit and ns.lowHealthKit.Refresh then
		refreshQueued = true
		C_Timer.After(0, function()
			refreshQueued = false
			ns.lowHealthKit.Refresh()
		end)
	end
	Say(self, ("  set %s = %s"):format(key, Shown(value)))
end

-- Something of the test's own to put back (the def's putBack gets it).
function Run:Keep(key, value)
	local undo = CinematicDB[UndoKey(self.def)]
	undo.extra = undo.extra or {}
	if undo.extra[key] == nil then undo.extra[key] = value == nil and NIL or value end
end

-- Plate setup (2026-12-03): every test, recording or calibration whose
-- numbers depend on nameplates runs with a known, logged plate setup, and
-- puts the player's back after. The game keeps these per account
-- (nameplateShow*) and per character (nameplateMaxDistance,
-- nameplatePlayerMaxDistance: Tools/engine/api/forever-cvars.txt), so runs on
-- different characters measured 40 plates or 2 (qcc8b, q9e16). Two setups,
-- named, never mixed: runs compare only with the same one.
--   crowd  every kind of plate on, friendly players too, full plates, both
--          max distances asked for 100 (what the game keeps is logged: its
--          cap isn't known). For comparing code changes.
--   yours  the player's settings as they are, logged. What the player gets.
-- Through Cinematic, never around it: crowd is a held set of ours (the
-- player's values saved first, back as it lets go; a /reload mid-run puts
-- them back at the next login as "left over"), friendly players' plates also
-- by a test reason FriendWants honors (so CineMode's own set agrees, never
-- fights it), and Graphics+ steps aside while a set holds Plate distance
-- (its ApplyOne: "borrowed"), its notes untouched, and looks again after.
--   r:PlateSetup("crowd" | "yours")  set and log (once; a second call re-logs)
--   r:PlateLine(label)               the setup now, logged; false if crowd slipped
--   r:PlateSetupEnd()                put back, wait, compare with before: verdict
-- The kit's put back (end, Stop, next login) lets go too if a step didn't.
local PLATE_SHOW = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyPlayers",
	"nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems",
	"nameplateShowEnemyMinus", "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs",
	"nameplateShowFriendlyMinions", "nameplateShowFriendlyPets", "nameplateShowFriendlyGuardians",
	"nameplateShowFriendlyTotems", "nameplateShowFriendlyPlayerMinions", "nameplateShowFriendlyPlayerPets",
	"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems" }
local PLATE_CROWD_ALSO = { nameplateShowOnlyNameForFriendlyPlayerUnits = "0", nameplateMaxDistance = "100",
	nameplatePlayerMaxDistance = "100" }
-- (Every one logged, in this order: the setup's settings, then the others a
-- plate count depends on.)
Kit.PLATE_CVARS = {}
for _, name in ipairs(PLATE_SHOW) do Kit.PLATE_CVARS[#Kit.PLATE_CVARS + 1] = name end
for _, name in ipairs({ "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateMaxDistance",
	"nameplatePlayerMaxDistance", "nameplateShowOffscreen", "nameplateShowOnlyNames" }) do
	Kit.PLATE_CVARS[#Kit.PLATE_CVARS + 1] = name
end
local crowdSet
local function CrowdSet()
	if not crowdSet then
		local values = {}
		for _, name in ipairs(PLATE_SHOW) do values[name] = "1" end
		for name, value in pairs(PLATE_CROWD_ALSO) do values[name] = value end
		crowdSet = ns.CVarSet("Test: plate setup crowd", "a kit test's known plates: every kind on, "
			.. "the farthest max distance", { secure = true, playerWins = true, values = values })
	end
	return crowdSet
end
Kit.PlateSetupMode = nil -- (the setup now: "crowd", "yours" or nil)
-- The plate settings now, "name value" joined (the client's missing ones left out).
function Kit.PlateSettings()
	local parts = {}
	for _, name in ipairs(Kit.PLATE_CVARS) do
		local value = GetCVar(name)
		if value ~= nil then parts[#parts + 1] = name .. " " .. tostring(value) end
	end
	return table.concat(parts, ", ")
end
function Kit.PlateCount()
	local players, npcs = 0, 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and UnitIsPlayer(unit) then players = players + 1 elseif unit then npcs = npcs + 1 end
	end
	return players, npcs
end
-- Crowd's settings the game doesn't have as asked now ("" when all are).
-- Max distances: held if the game kept anything (it caps them).
local function CrowdSlipped()
	if not (crowdSet and crowdSet.active) then return "the set isn't holding" end
	local off = {}
	for name, value in pairs(crowdSet.values) do
		local now = GetCVar(name)
		if now ~= nil and tostring(now) ~= value and not (PLATE_CROWD_ALSO[name] and name:find("Distance$")
			and ns.db.savedCVars and ns.db.savedCVars[name] ~= nil) then
			off[#off + 1] = name .. " " .. tostring(now)
		end
	end
	table.sort(off)
	return table.concat(off, ", ")
end
-- The player's side, before and after: the settings, Cinematic's notes of
-- them (ours per character, the player's own per account, the held sets'
-- saved values) and Graphics+'s notes of Plate distance.
local function Copy(t)
	if type(t) ~= "table" then return nil end
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	return c
end
function Kit.PlateSnapshot()
	local keep = ns.chardb or ns.db
	local cvars, saved = {}, {}
	for _, name in ipairs(Kit.PLATE_CVARS) do
		cvars[name] = GetCVar(name)
		saved[name] = ns.db.savedCVars and ns.db.savedCVars[name]
	end
	local char = type(ns.chardb) == "table" and ns.chardb or {}
	return { cvars = cvars, saved = saved, ours = Copy(keep.cvarsOurs) or {}, before = Copy(ns.db.cvarsBefore) or {},
		gp = { db = ns.db.graphicsPlusSaved and ns.db.graphicsPlusSaved.nameplateMaxDistance,
			char = char.graphicsPlusSaved and char.graphicsPlusSaved.nameplateMaxDistance } }
end
-- What differs between two snapshots, as "where name was -> now" (empty: none).
function Kit.PlateSnapshotDiff(a, b)
	local out = {}
	for _, part in ipairs({ "cvars", "saved", "ours", "before", "gp" }) do
		local x, y, seen = a[part] or {}, b[part] or {}, {}
		for k, v in pairs(x) do
			seen[k] = true
			if tostring(v) ~= tostring(y[k]) then out[#out + 1] = ("%s %s %s -> %s"):format(part, k, tostring(v), tostring(y[k])) end
		end
		for k, v in pairs(y) do
			if not seen[k] then out[#out + 1] = ("%s %s nil -> %s"):format(part, k, tostring(v)) end
		end
	end
	table.sort(out)
	return out
end
local function FriendWantsAgain()
	if ns.plates then
		if ns.plates.friendWants then ns.plates.friendWants.at = -math.huge end
		if ns.plates.seen then ns.plates.seen.at = nil end -- (the next pass runs in full)
	end
end
-- Let go (the kit's put back, a step's end). Returns what it did.
function Kit.PlateSetupLetGo()
	local was = Kit.PlateSetupMode
	Kit.PlateSetupMode = nil
	if ns.plates then ns.plates.testCrowd = nil end
	FriendWantsAgain()
	if crowdSet and crowdSet.active then
		ns.ApplyCVarSet(crowdSet, false)
		if crowdSet.active then return "plate setup crowd: in a fight, let go after it (or at the next login)" end
	end
	return was and ("plate setup " .. was .. " let go") or nil
end

function Run:PlateLine(label)
	local mode = Kit.PlateSetupMode or "none"
	local slipped = mode == "crowd" and CrowdSlipped() or ""
	local players, npcs = Kit.PlateCount()
	local _, class = UnitClass("player")
	Say(self, ("  plate setup %s %s: %s; plates up %d players, %d NPCs; character %s %s%s"):format(mode,
		tostring(label), Kit.PlateSettings(), players, npcs, tostring(UnitName("player")), tostring(class),
		slipped ~= "" and ("; NOT AS SET: " .. slipped) or ""))
	return slipped == ""
end

function Run:PlateSetup(mode)
	assert(mode == "crowd" or mode == "yours", "plate setup: crowd or yours")
	if Kit.PlateSetupMode and Kit.PlateSetupMode ~= mode then
		error(("plate setup %s asked while %s holds: never mixed in one run"):format(mode, Kit.PlateSetupMode), 2)
	end
	if InCombatLockdown() then
		Say(self, "  plate setup " .. mode .. ": in a fight, plate settings can't change: not set")
		return false
	end
	local undo = CinematicDB[UndoKey(self.def)]
	if not (undo.extra and undo.extra.plateSetup) then
		-- (CineMode just turned off by the kit lets go of its own plate settings
		-- up to a second later: snapped before that, its values were taken for the
		-- player's and the put-back judged wrong, qdd10.)
		if self.cineWas or self.cineCutStep then self:Sleep(1.5) end
		self:Keep("plateSetup", { mode = mode, before = Kit.PlateSnapshot() })
	end
	Kit.PlateSetupMode = mode
	if mode == "crowd" then
		ns.plates.testCrowd = true
		FriendWantsAgain()
		ns.ApplyCVarSet(CrowdSet(), true)
		local asked = {}
		for _, name in ipairs({ "nameplateMaxDistance", "nameplatePlayerMaxDistance" }) do
			if GetCVar(name) ~= nil then
				asked[#asked + 1] = ("%s asked %s, the game kept %s"):format(name, PLATE_CROWD_ALSO[name], tostring(GetCVar(name)))
			end
		end
		Say(self, "  plate setup crowd: " .. (#asked > 0 and table.concat(asked, "; ") or "no max distance settings"))
		self:Sleep(1) -- (the plate pass takes the test reason; plates come in)
	end
	return self:PlateLine("set")
end

function Run:PlateSetupEnd()
	local undo = CinematicDB[UndoKey(self.def)]
	local kept = undo and undo.extra and undo.extra.plateSetup
	local mode = Kit.PlateSetupMode
	local said = Kit.PlateSetupLetGo()
	if said then Say(self, "  " .. said) end
	if type(kept) ~= "table" or not kept.before then return nil end
	self:Sleep(1.5) -- (the plate pass lets go of what the test reason wanted)
	local diff = Kit.PlateSnapshotDiff(kept.before, Kit.PlateSnapshot())
	undo.extra.plateSetup = nil
	return self:Verdict(#diff == 0, ("plate setup %s: the player's own back exactly (settings, cvarsOurs, cvarsBefore, "
		.. "saved, Graphics+ notes)%s"):format(tostring(mode), #diff > 0 and (": " .. table.concat(diff, "; ")) or ""))
end

-- Another addon set up for a test (the user, 2026-11-25: "even just getting
-- the addon to work or set it up for a test can take me hours ... the test
-- kits should set that up for me or guide me"). /addon-support learns how
-- the addon works (Tools/addon-kit/addons/<Addon>.md) and writes its recipe
-- once, next to its support test:
--   ns.TestKit.DefineAddonReady("Guidelime", {
--     about = "a guide loaded with a step the arrow points to", -- what "ready" means
--     ready = function() return ok, "why not" end,  -- set up, so its frames show
--     make = function(r) ... end,   -- sets it up itself: its own calls, its saved
--                                   -- settings (r:Keep what it changes, putBack it)
--     putBack = function(extra) ... end, -- undoes make (gets the run's r:Keep values)
--     guide = { "Open its window: ...", "Click ..." }, -- your clicks, when make can't
--   })
-- r:AddonReady(addon) in a step: ready already, or made ready, or the guide's
-- numbered clicks in the box till ready() says so (Can't do it = a FAIL that
-- says why). Every addon test calls it before it checks frames: the addon
-- kit's stages, each support test's setup. Its putBack runs at the end of
-- whichever test made it ready.
function Kit.DefineAddonReady(addon, recipe)
	assert(type(addon) == "string" and type(recipe) == "table" and recipe.ready, "DefineAddonReady needs an addon and ready()")
	readyRecipes[addon:lower()] = recipe
end
function Kit.AddonReadyRecipe(addon) return addon and readyRecipes[addon:lower()] end

function Run:AddonReady(addon)
	local recipe = Kit.AddonReadyRecipe(addon)
	if not recipe then
		Say(self, ("  ready %s: no ready recipe (run /addon-support %s to write one: its frames may not show)"):format(addon, addon))
		return nil
	end
	local function Ready()
		local ok, yes, why = pcall(recipe.ready)
		if not ok then return false, "ready() error: " .. tostring(yes) end
		return yes and true or false, why
	end
	if ns.AddonUp and not ns.AddonUp(addon) then
		return self:Fail(("%s ready: it isn't loaded"):format(addon))
	end
	local yes, why = Ready()
	if yes then
		Say(self, ("  ready %s: already (%s)"):format(addon, recipe.about or "set up"))
		return self:Pass(addon .. " ready: " .. (recipe.about or "set up"))
	end
	Say(self, ("  ready %s: not yet (%s)"):format(addon, tostring(why)))
	if recipe.make then
		self:Keep("ready:" .. addon:lower(), true) -- (so its putBack runs after this test)
		recipe.make(self)
		yes, why = Ready()
		Say(self, ("  ready %s: after its setup %s (%s)"):format(addon, yes and "ready" or "not yet", tostring(why)))
	end
	if not yes and recipe.guide then
		local lines = {}
		for i, line in ipairs(recipe.guide) do lines[#lines + 1] = i .. ". " .. line end
		local _, label = self:WaitFor(("Set %s up for the test (%s):\n%s\nIt goes on by itself once it's done."):format(
			addon, recipe.about or "so its frames show", table.concat(lines, "\n")),
			{ check = function() return (Ready()) end, buttons = { "Can't do it" } })
		if label == "Can't do it" then
			return self:Fail(("%s ready: you couldn't (%s; still %s)"):format(addon, recipe.about or "set up", tostring(select(2, Ready()))))
		end
		yes, why = Ready()
	end
	return self:Verdict(yes, ("%s ready: %s%s"):format(addon, recipe.about or "set up", yes and "" or (" (" .. tostring(why) .. ")")))
end

-- Buttons under the box ---------------------------------------------------------
-- Clicks instead of typed commands (the user, 2026-11-21: "instead of type
-- /cine debug skip add a button"). A row at a fixed spot just above the box
-- (anchored to the screen, not the box: a secure button hung on our frame
-- would lock it in fights). Every step has Skip step and Stop; a prompt adds
-- its own. An entry: "Yes" (an answer: the wait returns "button", "Yes"),
-- { label = , fn = } (does something, the wait goes on), or a game action
-- the player's click does through a secure button, so nothing is tainted:
--   { kind = "editmode" }  opens Edit Mode (/editmode as a macro)
--   { kind = "reload" }    /reload; the run picks up again at the next step
--   { kind = "logout" }    /logout; picks up at the next step at the next login
--   { kind = "targetself" } targets you (/target player; TargetUnit is protected)
-- Secure buttons are made, shown and hidden out of fights only (protected).
local BAR_Y, GAP = -78, 8
local holder, plain, secure = nil, {}, {}
local SECURE = {
	editmode = { label = "Open Edit Mode", macro = "/editmode" },
	reload = { label = "Reload", macro = "/reload" },
	-- (Log out: the run picks up at the next step when you log back in on
	-- this character, as after a Reload. prdlogin, 2026-12-11.)
	logout = { label = "Log out", macro = "/logout" },
	targetself = { label = "Target yourself", macro = "/target player" },
	-- (One click for a target change: cleared, then you again. euiportrait.)
	retarget = { label = "Retarget yourself", macro = "/cleartarget\n/target player" },
	targetfocus = { label = "Target and focus yourself", macro = "/focus player\n/target player" },
	-- (The gamepad gate's buttons: /console from a click on our secure
	-- button turns the gamepad UI on, 0 blocked, the UI reloads by itself:
	-- run q66f0 2026-12-05, rule forever.gamepad.interface-style-console-click.
	-- SetCVar from our code stays blocked.)
	padui = { label = "Turn on the gamepad UI", macro = "/console InputDeviceInterfaceStyle 1" },
	padoff = { label = "Turn off the gamepad UI", macro = "/console InputDeviceInterfaceStyle 0" },
}
local function Holder()
	if holder then return holder end
	holder = CreateFrame("Frame")
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetSize(10, 30)
	holder:SetPoint("TOP", UIParent, "TOP", 0, BAR_Y)
		-- (The small row sits just over a box the user dragged, and goes back
		-- to its own spot when the box does. Its own update, ten a second: the
		-- big row's only runs while a big button is up. Out of fights only, it
		-- carries secure buttons. A box never moved costs one test and a return.)
		holder.wait = 0
		holder:SetScript("OnUpdate", function(self, elapsed)
			self.wait = self.wait - elapsed
			if self.wait > 0 or InCombatLockdown() then return end
			self.wait = 0.1
			local box = ns.padTestBox
			local x = box and box.spot and box:IsShown() and box:GetCenter()
			if not (x or self.followKey) then return end
			local boxScale = box and box:GetEffectiveScale() or 1
			local scale = self:GetEffectiveScale()
			local top = x and box:GetTop()
			local hy = top and (math.floor(top * boxScale / scale + 0.5) + 12)
			local hx = x and math.floor(x * boxScale / scale + 0.5)
			local key = hy and (hx .. ":" .. hy) or false
			if self.followKey == key then return end
			self.followKey = key
			self:ClearAllPoints()
			if hy then
				self:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", hx, hy)
			else
				self:SetPoint("TOP", UIParent, "TOP", 0, BAR_Y)
			end
		end)
	return holder
end
local function SecureButton(kind)
	if secure[kind] then return secure[kind] end
	if InCombatLockdown() then return nil end
	local want = SECURE[kind]
	local ok, button = pcall(CreateFrame, "Button", nil, Holder(), "SecureActionButtonTemplate, UIPanelButtonTemplate")
	if not ok or not button then return nil end
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", want.macro)
	button:SetAttribute("useOnKeyDown", false)
	button:RegisterForClicks("LeftButtonUp")
	button:SetText(want.label)
	button:SetScript("PreClick", function(self) if self.preClick then pcall(self.preClick) end end)
	button:Hide()
	secure[kind] = button
	return button
end
local function PlainButton(i)
	if plain[i] then return plain[i] end
	local button = CreateFrame("Button", nil, Holder(), "UIPanelButtonTemplate")
	button:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
	plain[i] = button
	return button
end
-- What you're asked to click (Reload, Open Edit Mode, a prompt's answers):
-- big, under the box, a pulsing orange glow behind each (the user,
-- 2026-11-25: "reload needs to be more obvious ... when you need me to hit a
-- button it needs to be easily readable"; it was one of six small red
-- buttons above the box). Skip step / Stop / Stop queue... stay up top, small.
local moreOpen, relay = false, nil
-- The "More" button's click: opens or closes the rest of the small row.
function Kit.ToggleMore()
	moreOpen = not moreOpen
	if relay then relay() end
end
local BIG_W, BIG_H, BIG_FONT = 240, 46, 20
local bigHolder, glows = nil, {}
local function BigHolder()
	if bigHolder then return bigHolder end
	bigHolder = CreateFrame("Frame")
	bigHolder:SetFrameStrata("FULLSCREEN_DIALOG")
	bigHolder:SetFrameLevel(50)
	bigHolder:SetSize(10, BIG_H)
	bigHolder.t = 0
	bigHolder:SetScript("OnUpdate", function(self, dt)
		self.t = self.t + dt
		local a = 0.45 + 0.35 * math.sin(self.t * 4)
		for _, glow in pairs(glows) do if glow:IsShown() then glow:SetAlpha(a) end end
		-- (Under the box, wherever it sits: it moves down for a popup.) Placed
		-- at the box's bottom, not anchored to it: this holder carries the
		-- secure Reload button, so the box anchored in its family was locked
		-- with it in a fight and each Fit blocked (ADDON_ACTION_BLOCKED
		-- Frame:SetSize x13, run qeb3b, 2026-12-01). Moved out of fights only.
		if InCombatLockdown() then return end
		local box = ns.padTestBox
		local bottom = box and box:IsShown() and box:GetBottom()
		local y
		if bottom then
			y = math.floor(bottom * box:GetEffectiveScale() / self:GetEffectiveScale() + 0.5) - 18
		end
		-- (A box dragged by hand: the big buttons follow it sideways too, and the
		-- small row sits just over it. Both go back when the box does. Asked
		-- only while a spot is set or was, so a box never moved costs nothing.)
		local x
		local moved = box and box.spot and y and true or false
		if moved then
			local cx = box:GetCenter()
			if cx then x = math.floor(cx * box:GetEffectiveScale() / self:GetEffectiveScale() + 0.5) end
		end
		local key = y and (x and (y .. ":" .. x) or y) or false
		if self.placedY ~= key then
			self.placedY = key
			self:ClearAllPoints()
			if x then
				self:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, y)
			elseif y then
				self:SetPoint("TOP", UIParent, "BOTTOM", 0, y)
			else
				self:SetPoint("TOP", UIParent, "TOP", 0, -300)
			end
		end
	end)
	bigHolder:SetPoint("TOP", UIParent, "TOP", 0, -300)
	return bigHolder
end
local function Glow(button)
	if glows[button] then return glows[button] end
	local glow = button:CreateTexture(nil, "BACKGROUND", nil, -8)
	glow:SetPoint("TOPLEFT", -7, 7)
	glow:SetPoint("BOTTOMRIGHT", 7, -7)
	glow:SetColorTexture(1, 0.6, 0.15, 1)
	glows[button] = glow
	return glow
end
local function Style(button, big)
	local label = button.GetFontString and button:GetFontString()
	if label then
		if not button.kitFont then
			local ok, font, size, flags = pcall(label.GetFont, label)
			if ok and font then button.kitFont = { font, size, flags } end
		end
		local f = button.kitFont
		if f then pcall(label.SetFont, label, f[1], big and BIG_FONT or f[2], f[3]) end
	end
	local glow = big and Glow(button) or glows[button]
	if glow then glow:SetShown(big and true or false) end
	local width = (label and label:GetStringWidth() or 60) + (big and 60 or 32)
	button:SetSize(big and math.max(BIG_W, width) or math.max(90, width), big and BIG_H or 26)
end

-- The lowest edge of what the kit has on screen (its box, the big buttons
-- under it), in screen units; nil when none is up. Banners (ns.TestPrompt)
-- place themselves under it, so nothing covers Reload. Asked at 4 a second
-- by a shown banner only.
function Kit.StackBottom()
	local low
	for _, frame in ipairs({ ns.padTestBox or false, bigHolder or false }) do
		if frame and frame:IsShown() then
			local bottom, scale = frame:GetBottom(), frame:GetEffectiveScale()
			if bottom and scale then
				bottom = bottom * scale
				if not low or bottom < low then low = bottom end
			end
		end
	end
	return low
end
ns.TestStackBottom = Kit.StackBottom

local function HideButtons()
	for _, button in ipairs(plain) do button:Hide() end
	if not InCombatLockdown() then for _, button in pairs(secure) do button:Hide() end end
	if holder then holder:Hide() end
	if bigHolder then bigHolder:Hide() end
end
Kit.HideButtons = HideButtons
-- Closes the settings window from a test. HideUIPanel is blocked in a fight
-- (an "Interface action failed" line: /cine debug dotname, queue q51cc,
-- 2026-12-01, a mob pulled mid-step), so then it's hidden directly where
-- the window isn't protected, as the settings key does, else left open.
-- (Tools/errors/known.lua test-close-settings-in-fight.)
function Kit.CloseSettings()
	local panel = _G.SettingsPanel
	if not (panel and ns.Flag(panel:IsShown())) then return end
	if InCombatLockdown() then
		if not panel:IsProtected() then panel:Hide() end
	else
		HideUIPanel(panel)
	end
end
-- (Whether this client has /editmode: logged on the context line.)
function Kit.HasEditModeSlash()
	local list = _G.hash_SlashCmdList
	return (list and list["/EDITMODE"]) ~= nil
end

-- The row: entries as above, laid left to right, centered. Returns the
-- buttons by label (offline checks click them). Old tests can use it too.
-- An entry is big (one you're asked to click) when it's a secure kind
-- (Reload, Open Edit Mode, Target yourself), or says big = true (a prompt's
-- answers, r:Click's button, the queue's Start anyway); the rest are the
-- small controls up top.
function Kit.ShowButtons(entries)
	HideButtons()
	local bar, bigBar = Holder(), BigHolder()
	bar:SetScale(UIParent:GetEffectiveScale())
	bigBar:SetScale(UIParent:GetEffectiveScale())
	local small, big, byLabel, n = {}, {}, {}, 0
	local menuList = {} -- (the "More" menu's buttons: made, clickable by label, shown only while it's open)
	local fight = InCombatLockdown()
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "string" then entry = { label = entry, big = true } end
		local button
		local isBig = entry.big or (entry.kind and SECURE[entry.kind]) and true or false
		if entry.kind and SECURE[entry.kind] then
			button = SecureButton(entry.kind)
			if button then button.preClick = entry.preClick end
		else
			n = n + 1
			button = PlainButton(n)
			button:SetText(entry.label or "?")
			button.onClick = entry.fn
		end
		if button then
			-- (A secure button moves between the rows out of fights only.)
			local parent = isBig and bigBar or bar
			if button:GetParent() ~= parent and not (fight and button.IsProtected and button:IsProtected()) then
				button:SetParent(parent)
			end
			isBig = button:GetParent() == bigBar
			Style(button, isBig)
			local list = isBig and big or (entry.menu and menuList or small)
			list[#list + 1] = button
			if entry.more then Kit.moreButton = button end
			byLabel[entry.label or (SECURE[entry.kind] and SECURE[entry.kind].label) or "?"] = button
		end
	end
	local function Lay(row, buttons, gap)
		local width = 0
		for _, button in ipairs(buttons) do width = width + button:GetWidth() + gap end
		local x = -width / 2 + gap / 2
		for _, button in ipairs(buttons) do
			button:ClearAllPoints()
			button:SetPoint("LEFT", row, "CENTER", x, 0)
			x = x + button:GetWidth() + gap
			button:Show()
		end
		if #buttons > 0 then row:Show() end
	end
	-- The small row: Skip step, Stop and More; More opens the rest in the
	-- same row (Stop queue, Stop and drop rest, Requeue, Later, Report issue).
	if #menuList == 0 then moreOpen, Kit.moreButton = false, nil end
	relay = function()
		local row = {}
		for _, button in ipairs(small) do row[#row + 1] = button end
		for _, button in ipairs(menuList) do
			if moreOpen then row[#row + 1] = button else button:Hide() end
		end
		if Kit.moreButton then
			Kit.moreButton:SetText(moreOpen and "Less" or "More")
			Style(Kit.moreButton, false)
		end
		Lay(bar, row, GAP)
	end
	relay()
	Lay(bigBar, big, 22)
	Kit.bigLabels = {}
	for label, button in pairs(byLabel) do
		if button:GetParent() == bigBar then Kit.bigLabels[#Kit.bigLabels + 1] = label end
	end
	table.sort(Kit.bigLabels)
	return byLabel
end

-- Your turn or hands off: said on every box, first, in its own color, the
-- box's edge in it too, and a sound only when it's your turn (the user,
-- 2026-11-25: "make sure it gives clear indication if it needs me to do
-- something"). run.mode is read by the test queue's panel.
local MODES = {
	you = { tag = "|cffffa733YOUR TURN|r", edge = { 1, 0.6, 0.15 } },
	off = { tag = "|cff7ab8ffHANDS OFF|r", edge = { 0.42, 0.66, 1 } },
}
Kit.MODES = MODES
local NAG_EVERY, NAG_TIMES = 45, 3
local function Ding()
	if PlaySound then pcall(PlaySound, type(SOUNDKIT) == "table" and SOUNDKIT.READY_CHECK or 8960) end
end
-- (The box's gold edge, found once: Frames.lua's ns.PadTestBox keeps no
-- handle to it; it's the box's one texture on BACKGROUND -1.)
local function BoxEdge(box)
	if not box then return nil end
	if box.kitEdge == nil then
		box.kitEdge = false
		local ok, regions = pcall(function() return { box:GetRegions() } end)
		for _, region in ipairs(ok and regions or {}) do
			local ok2, layer, sub = pcall(region.GetDrawLayer, region)
			if ok2 and layer == "BACKGROUND" and sub == -1 and region.SetColorTexture then box.kitEdge = region end
		end
	end
	return box.kitEdge or nil
end
local function SetMode(run, mode)
	if run.nag then run.nag:Cancel() run.nag = nil end
	run.mode = mode
	if Kit.onMode then pcall(Kit.onMode, run, mode) end
end

local function Box(run, text, sub, r, g, b, mode)
	ns.debugNoCopyWindow = true
	-- (A run from the test queue: which of the queue's tests this is, always.)
	if Kit.boxPrefix then
		local ok, prefix = pcall(Kit.boxPrefix)
		if ok and prefix then text = prefix .. text end
	end
	if mode and MODES[mode] then text = MODES[mode].tag .. "   " .. text end
	if ns.PadTestBox then
		ns.PadTestBox(text, sub, r, g, b)
		ns.padTestRun = run
		local edge = BoxEdge(ns.padTestBox)
		local color = (mode and MODES[mode] or { edge = { 1, 0.82, 0 } }).edge
		if edge then pcall(edge.SetColorTexture, edge, color[1], color[2], color[3], 1) end
	elseif ns.TestPrompt then
		ns.TestPrompt(text, 3600)
	end
end

-- The timers' line: this step's time, the run's, and what's left of a known length.
function Kit.Clock(run)
	local now = GetTime()
	local line = ("step %s    run %s"):format(ns.PadTestTime(now - (run.stepBegan or run.began or now)),
		ns.PadTestTime(now - (run.began or now)))
	if run.expectEnd then
		local left = run.expectEnd - now
		line = line .. (left > 0 and ("    about %s left"):format(ns.PadTestTime(left)) or "    any moment now")
	end
	return line
end

-- The run's row: the prompt's own buttons, then Skip step and Stop.
-- (Answers that give up on the step: in the small row up top, never the big
-- spot under the box where the button you're asked to click goes.)
Kit.GIVE_UP = { ["Can't do it"] = true }

-- A click that answers a wait shows at once: HANDS OFF, the big button gone, a line saying it was taken.
-- (The box stayed as it was while the test went on, so Ready looked dead: ten more clicks in run qbb96,
-- the user 2026-12-19.) The step's words stay; a next ask draws over all of it.
local function Took(run, label)
	if not (run.waiting and run.waiting.answer) then return end
	SetMode(run, "off")
	run:Buttons()
	if not run.boxText then return end
	run.boxDefault = ("Got it: %s clicked. The test is running, nothing else to click."):format(label)
	run.boxR, run.boxG, run.boxB, run.boxMode = 0.6, 0.9, 1, "off"
	Box(run, run.boxText, run.boxDefault, run.boxR, run.boxG, run.boxB, run.boxMode)
end

local buttonWatch
function Run:Buttons(extra)
	local run, entries = self, {}
	self.lastButtons = extra -- (drawn again once the test queue hooks in after a reload: TestQueue's Q.Login)
	for _, entry in ipairs(extra or {}) do
		if type(entry) == "string" then entry = { label = entry, answer = entry } end
		local mine = {}
		for k, v in pairs(entry) do mine[k] = v end
		-- (What the prompt asks you to click: big, under the box. A give-up
		-- isn't: "Can't do it" took the big spot Reload had a moment before,
		-- after a solo reload, and read as Reload (the user, 2026-12-10).)
		if (mine.answer or mine.click or mine.kind) and not Kit.GIVE_UP[mine.label] then mine.big = true end
		if mine.answer then
			mine.fn = function()
				Say(run, "  clicked: " .. mine.answer)
				Took(run, tostring(mine.label or mine.answer))
				if run.waiting and run.waiting.answer then run.waiting.answer("button", mine.answer) end
			end
		elseif mine.click then
			-- (r:Click: its call runs in the click itself, a hardware event,
			-- then the wait resumes with what it returned.)
			local click = mine.click
			mine.fn = function()
				Say(run, "  clicked: " .. tostring(mine.label))
				local results = { pcall(click, run) }
				if not results[1] then Say(run, "  its call failed: " .. tostring(results[2])) end
				Took(run, tostring(mine.label))
				if run.waiting and run.waiting.answer then run.waiting.answer("button", mine.label, results) end
			end
		elseif mine.kind == "reload" or mine.kind == "logout" then
			mine.preClick = function() run:SaveResume() end
		elseif mine.kind then
			-- (An entry's own preClick runs too: a probe marks when it was clicked.)
			local own = entry.preClick
			mine.preClick = function()
				Say(run, "  clicked: " .. mine.kind)
				if own then pcall(own, run) end
			end
		elseif mine.fn then
			local fn = mine.fn
			mine.fn = function()
				Say(run, "  clicked: " .. tostring(mine.label))
				local ok, err = pcall(fn, run)
				if not ok then Say(run, "  its button failed: " .. tostring(err)) end
			end
		end
		entries[#entries + 1] = mine
	end
	if run.step then entries[#entries + 1] = { label = "Skip step", fn = function() run:SkipStep() end } end
	entries[#entries + 1] = { label = "Stop", fn = function() Kit.Finish(run, false) end }
	-- The rest sit behind "More" (the small row was six buttons wide, over the
	-- box's edge; the user, 2026-12-16: the frames clash). Still made, so
	-- they're clickable by label.
	local menu = {}
	local function Menu(label, fn) menu[#menu + 1] = { label = label, menu = true, fn = fn } end
	-- (A run from the test queue, Dev/TestQueue.lua: stops the rest too; they wait for the next /reload.)
	if Kit.queueStop then Menu("Stop queue", function() Kit.queueStop(run) end) end
	-- (Stops it and takes every test not run off the queue.)
	if Kit.queueDrop then Menu("Stop and drop rest", function() Kit.queueDrop(run) end) end
	-- (Messed it up: this one stopped, unrecorded, and run again at the queue's end.)
	if Kit.queueRequeue then Menu("Requeue", function() Kit.queueRequeue(run) end) end
	-- (Wrong character or place: this one stopped, unrecorded, kept queued for the next login.)
	if Kit.queueLater then Menu("Later", function() Kit.queueLater(run) end) end
	-- (Something wrong with the test itself: say so, with its step. The
	-- report box is the test queue's, Dev/TestQueue.lua.)
	if Kit.reportIssue then Menu("Report issue", function() Kit.reportIssue(run) end) end
	if #menu > 0 then
		entries[#entries + 1] = { label = "More", more = true, fn = function() Kit.ToggleMore() end }
		for _, entry in ipairs(menu) do entries[#entries + 1] = entry end
	end
	self.buttons = Kit.ShowButtons(entries)
	-- (A secure button, Reload say, can't be made or shown in a fight: a prompt begun in one had none, and stayed without it after
	-- (qcd7e, the user: "no reload button?"). Drawn again once the fight is over, if this prompt is still up.)
	local lacks = false
	for _, entry in ipairs(extra or {}) do lacks = lacks or type(entry) == "table" and SECURE[entry.kind or ""] ~= nil end
	if lacks and InCombatLockdown() then
		buttonWatch = buttonWatch or CreateFrame("Frame")
		buttonWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
		buttonWatch:SetScript("OnEvent", function(watch)
			watch:UnregisterAllEvents()
			if current == run and not run.stopped and run.lastButtons == extra then run:Buttons(extra) end
		end)
	end
	local labels = {}
	for label in pairs(self.buttons) do labels[#labels + 1] = label end
	table.sort(labels)
	return labels
end

-- Words that ask you to do something first: "TARGET a player. Then HANDS
-- OFF" is your turn till it's done, not hands off (the user, 2026-11-30:
-- "handsoff but also target a player. its not really hands off"). A
-- "then hands off" / "hands off after", or an ask word in capitals.
local ASK_WORDS = { "TARGET", "CLEAR", "CLICK", "LEFT%-CLICK", "RIGHT%-CLICK", "PRESS", "TAB", "SHIFT", "CAST",
	"WALK", "JUMP", "MOUNT", "TYPE", "EQUIP", "OPEN", "CLOSE", "START", "STOP", "MOVE", "ATTACK", "SELECT", "TURN",
	"STRAFE" }
function Kit.AsksFirst(text)
	text = tostring(text or "")
	local lower = text:lower()
	if lower:find("then hands off", 1, true) or lower:find("hands off after", 1, true) then return true end
	local plain = " " .. text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. " "
	for _, word in ipairs(ASK_WORDS) do
		if plain:find("[^%w%-]" .. word .. "[^%w%-]") then return true end
	end
	return false
end

-- handsOff: the box only says what the test does (a wait on the game, a
-- timed watch); words saying "hands off" count too. Else it's your turn,
-- and always when the words ask you to do something (Kit.AsksFirst).
function Run:Prompt(text, sub, seconds, buttons, handsOff)
	if seconds then self.expectEnd = GetTime() + seconds else self.expectEnd = nil end
	text = tostring(text)
	local mode = (handsOff or text:lower():find("hands off", 1, true)) and not Kit.AsksFirst(text) and "off" or "you"
	SetMode(self, mode)
	if mode == "you" then
		-- (A sound, so it's not missed (the side-by-side run 10 waited 2.5
		-- minutes for a click nobody knew was due), and again every 45 s while
		-- it waits on you with no time limit, three times at most.)
		Ding()
		if not seconds and C_Timer.NewTicker then
			local run, times = self, 0
			self.nag = C_Timer.NewTicker(NAG_EVERY, function()
				times = times + 1
				if current ~= run or run.stopped or run.mode ~= "you" or not run.waiting or times > NAG_TIMES then
					if run.nag then run.nag:Cancel() run.nag = nil end
					return
				end
				Ding()
			end)
		end
	end
	local n = self.step and self.stepNumber or 0
	-- (Out of all the test's steps, not the ones left: after a reload it's
	-- picked up with those only, and showed "step 4/2", loadparts 2026-11-22.)
	local labels = self:Buttons(buttons)
	local default = mode == "you" and "Your turn. No time limit." or "Nothing to do: the test does this. No time limit."
	if mode == "off" and seconds then default = "Nothing to do: the test does this." end
	-- (The big buttons named on the box: "Your turn: click Reload below.")
	local big = Kit.bigLabels or {}
	if #big > 0 and mode == "off" then
		-- (A button to click is never hands off.)
		mode = "you"
		SetMode(self, mode)
		Ding()
	end
	if #big > 0 then
		default = ("Your turn: click %s below."):format(#big == 1 and big[1]
			or (table.concat(big, ", ", 1, #big - 1) .. " or " .. big[#big]))
	end
	local boxText = ("%s, step %d/%d: %s"):format(self.def.title, n, #self.def.steps, text)
	local br, bg, bb = mode == "you" and 1 or 0.6, mode == "you" and 0.82 or 0.9, mode == "you" and 0 or 1
	-- (Kept so Run:Sub can change the small line under it as a wait goes on.)
	self.boxText, self.boxDefault, self.boxR, self.boxG, self.boxB, self.boxMode = boxText, sub or default, br, bg, bb, mode
	Box(self, boxText, sub or default, br, bg, bb, mode)
	Say(self, ("  %s: %s%s"):format(mode == "you" and "asked" or "hands off", text,
		buttons and (" [buttons: " .. table.concat(labels, ", ") .. "]") or ""))
	self.asked = text -- (the report box shows it)
end

-- The small line under the box's words, changed while a wait goes on (what the
-- test sees now: "12 plates, 3 players, 0 with a target name"). nil: the
-- line the box opened with. Only the box's text is drawn again.
function Run:Sub(line)
	if not self.boxText or self.stopped then return end
	Box(self, self.boxText, line or self.boxDefault, self.boxR, self.boxG, self.boxB, self.boxMode)
end

-- A call the game only takes from your click (a hardware event):
-- SendChatMessage and other protected-from-timers calls. Made from a step
-- they run in a timer's resume() and the game blocks them ("blocked:
-- resume()", levelemote run 2). The box asks for the click; fn(r) runs in
-- the click; returns pcall's results (ok, ...). No time limit.
function Run:Click(text, fn, label)
	label = label or "Do it"
	local _, _, results = self:WaitFor(text, { buttons = { { label = label, click = fn } } })
	if type(results) ~= "table" then return false, "skipped" end
	return unpack(results)
end

-- Text put in an edit box as typing would, and back once its OnTextChanged
-- has run: SetText's runs on the next frame, not in the call (rule
-- forever.editbox.settext-ontextchanged-next-frame), and a box hidden then
-- (a search box behind its icon) started nothing. Hidden: a FAIL that says
-- so, open it as the player does first. Returns true once its OnTextChanged
-- ran (2 s at most), false with a FAIL. (Search performance post-mortem,
-- 2026-12-11: two runs lost to a hidden box and a same-frame read.)
function Run:Type(box, text, label)
	label = label or "the edit box"
	if not (box and box.SetText) then return self:Fail(label .. ": no edit box to type in") and false end
	if not box:IsVisible() then
		self:Fail(label .. " is hidden: open it as the player does first (its icon, its tab), then type")
		return false
	end
	box.kitTyped = 0
	if not box.kitTypeHooked then
		box.kitTypeHooked = true
		box:HookScript("OnTextChanged", function(typed) if typed.kitTyped then typed.kitTyped = typed.kitTyped + 1 end end)
	end
	box:SetText(text)
	local by = GetTime() + 2
	self:WaitFor(nil, { check = function() return (box.kitTyped > 0 or GetTime() >= by) and true or nil end })
	local ran = box.kitTyped > 0
	box.kitTyped = nil
	if not ran then self:Fail(("%s: %q typed, its OnTextChanged never ran in 2 s"):format(label, tostring(text))) end
	return ran
end

-- Skip step: the step's wait or sleep dropped, a SKIP, on to the next one.
function Run:SkipStep()
	if self.stopped or not self.step then return end
	if self.waiting then
		if self.waiting.frame then self.waiting.frame:UnregisterAllEvents() end
		if self.waiting.ticker then self.waiting.ticker:Cancel() end
		self.waiting = nil
	end
	HideBacks()
	self.co = nil
	self:Skip("skipped by you (the Skip step button)")
	self:Next()
end

-- Before a Reload click: the rest of the steps kept, picked up at login.
function Run:SaveResume()
	local rest = {}
	for i = (self.index or 0) + 1, #self.steps do rest[#rest + 1] = self.steps[i].number end
	CinematicDB[self.def.key .. "Resume"] = { steps = table.concat(rest, " "), pass = self.pass, fail = self.fail,
		skip = self.skip, verdicts = self.verdicts, full = self.full or nil, midRun = (self.index or 0) > 0 or nil }
	Say(self, ("  reload clicked: picks up at login with step(s) %s"):format(#rest > 0 and table.concat(rest, " ") or "none"))
	-- (The last step's own Reload (your addons back after a solo): the run
	-- ended there, not cut off. The test queue records it DONE at login from
	-- this; it said CUT-OFF for three whole TRP3 runs, 2026-12-10.)
	CinematicDB.testKitEndedAtReload = #rest == 0 and { test = self.def.name, pass = self.pass, fail = self.fail,
		skip = self.skip } or nil
end

-- Waits (yields) the step's coroutine; the C_Timer resumes it.
function Run:Sleep(seconds)
	local co = self.co
	C_Timer.After(seconds, function() if current == self and not self.stopped and self.co == co then self:Resume(co) end end)
	return coroutine.yield()
end

-- Waits until ok() has held for `hold` seconds in a row (a read that flaps,
-- like a fade passing through 0, resets the count): true, or false once
-- `timeout` seconds pass without. Never trust one reading of a value that is
-- moving (minimapareas q2776: "seen < 0.02" taken once, 0.39 the next read).
-- Polls every `every` seconds (default 0.25). Dev only: a read per poll.
function Run:WaitStable(ok, hold, timeout, every)
	every = every or 0.25
	local start, since, looks = GetTime(), nil, 0
	-- (Looked at 10 times at least: one long freeze before it (every settings page made, 6 s, platestyle q5557)
	-- counts whole on the next frame, and the wait gave up on a page that was up.)
	while GetTime() - start < timeout or looks < 10 do
		looks = looks + 1
		local good, value = pcall(ok)
		if good and value then
			since = since or GetTime()
			if GetTime() - since >= hold then return true end
		else
			since = nil
		end
		self:Sleep(every)
	end
	return false
end

-- A test that lists addons = { ... } needs them loaded now. One that is
-- installed but not enabled for this character is turned on by the kit
-- (EnableAddOn with no character argument, then SaveAddOns: rule
-- forever.addons.enable-no-character), the run saved and a Reload asked for,
-- and the addon is turned off again when the test ends (PutBack, its undo).
-- One not installed, or still not loaded after that reload, stops the run
-- with ONE line, "setup not met: X not loaded", instead of a FAIL per addon
-- and steps that go on (minimapareas q2776: three FAILs, then four steps that
-- could not say anything). addonsEnable = false in Define: never turn any on,
-- just stop. Not asked again after a step's own reload (midRun): the test's
-- own solo steps change the list.
-- addonsLater = { ... }: ones that load on demand, ticked on the same way but never expected loaded.
local function AddonInstalled(name)
	local A = C_AddOns
	if not (A and A.GetAddOnInfo) then return false end
	local ok, found, _, _, _, reason = pcall(A.GetAddOnInfo, name)
	return ok and found ~= nil and reason ~= "MISSING"
end
function Kit.AddonsGate(run)
	local list = run.def.addons
	if type(list) ~= "table" or run.midRun then return end
	local missing = {}
	for _, name in ipairs(run.def.addonsLater or {}) do
		local ok, state = pcall(C_AddOns.GetAddOnEnableState, name) -- (no character: the same rule)
		if not (ok and type(state) == "number" and state > 0) then missing[#missing + 1] = name end
	end
	for _, name in ipairs(list) do
		if not (ns.AddonUp and ns.AddonUp(name)) then missing[#missing + 1] = name end
	end
	Say(run, ("addons needed: %s; not loaded: %s"):format(table.concat(list, ", "),
		#missing > 0 and table.concat(missing, ", ") or "none"))
	if #missing == 0 then return end
	local A = C_AddOns
	local undo = CinematicDB[UndoKey(run.def)]
	local tried = undo and undo.extra and undo.extra.kitAddonsEnabled
	local can, absent, again = run.def.addonsEnable ~= false and A and A.EnableAddOn, {}, {}
	for _, name in ipairs(missing) do
		if not AddonInstalled(name) then absent[#absent + 1] = name end
		for _, was in ipairs(type(tried) == "table" and tried or {}) do
			if was == name then again[#again + 1] = name end
		end
	end
	if not can or #absent > 0 or #again > 0 then
		local why = #absent > 0 and "not installed"
			or #again > 0 and "enabled and saved, still not loaded after the reload"
			or "not enabled for this character: tick it in the AddOns list, then /reload"
		run:Abort(("setup not met: %s not loaded (%s)"):format(table.concat(missing, ", "), why))
		return
	end
	for _, name in ipairs(missing) do pcall(A.EnableAddOn, name) end
	if A.SaveAddOns then pcall(A.SaveAddOns) end
	run:Keep("kitAddonsEnabled", missing)
	Say(run, ("enabled for this character (turned off again at the end): %s"):format(table.concat(missing, ", ")))
	run:SaveResume()
	run:WaitFor(("%s %s not enabled for this character: turned on for this test and off again when it ends. Click Reload."):format(
		table.concat(missing, ", "), #missing > 1 and "were" or "was"),
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

-- A plain solid panel behind the frames a shot is about, so they read
-- clearly against the busy world (the user, 2026-11-21: "this helps a lot").
-- Anchored to each frame (nothing read off it: works with secret places),
-- one strata under it, padded; hidden again right after the shot.
backs = {}
local BACK_COLOR = { 0.08, 0.08, 0.1, 1 }
local STRATA_BELOW = { TOOLTIP = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "FULLSCREEN", FULLSCREEN = "DIALOG",
	DIALOG = "HIGH", HIGH = "MEDIUM", MEDIUM = "LOW", LOW = "BACKGROUND" }
-- (A text or texture has no strata of its own: a texture on its own frame,
-- in that frame's lowest layer, under the letters. Asked of a FontString,
-- strata errored and no background showed, petname run q0509; a panel on
-- UIParent at its frame's strata then covered a plate's name, run q4dc8:
-- plates hang off WorldFrame, drawn under all of UIParent.)
local regionBacks, regionShown = {}, {}
local REGION_TYPES = { FontString = true, Texture = true, MaskTexture = true, Line = true }
local function IsRegion(frame)
	local ok, kind = pcall(frame.GetObjectType, frame)
	return ok and REGION_TYPES[kind] or not frame.GetFrameStrata
end
local function ShowBacks(frames, pad, color)
	local shown = 0
	for i, frame in ipairs(frames) do
		local back = backs[i]
		if not back then
			back = CreateFrame("Frame", nil, UIParent)
			back.fill = back:CreateTexture(nil, "BACKGROUND")
			back.fill:SetAllPoints(back)
			backs[i] = back
		end
		local ok
		local region = IsRegion(frame)
		if not region then
			ok = pcall(function()
				back:ClearAllPoints()
				back:SetPoint("TOPLEFT", frame, "TOPLEFT", -pad, pad)
				back:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pad, -pad)
				local strata = frame:GetFrameStrata()
				back:SetFrameStrata(STRATA_BELOW[strata] or strata)
				if not STRATA_BELOW[strata] then back:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1)) end
				back.fill:SetColorTexture(unpack(color))
				back:Show()
			end)
		else
			back:Hide()
			ok = pcall(function()
				local owner = frame:GetParent()
				local fill = regionBacks[owner]
				if not fill then
					fill = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
					regionBacks[owner] = fill
				end
				fill:ClearAllPoints()
				fill:SetPoint("TOPLEFT", frame, "TOPLEFT", -pad, pad)
				fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pad, -pad)
				fill:SetColorTexture(unpack(color))
				fill:Show()
				regionShown[#regionShown + 1] = fill
			end)
		end
		if ok then shown = shown + 1 elseif not region then back:Hide() end
	end
	return shown
end
HideBacks = function()
	for _, back in ipairs(backs) do back:Hide() back:ClearAllPoints() end
	for i = #regionShown, 1, -1 do
		regionShown[i]:Hide()
		regionShown[i]:ClearAllPoints()
		regionShown[i] = nil
	end
end

-- A paced screenshot. opts (optional):
--   behind = frame or { frames }  a solid panel behind each, for this shot only
--   pad = 12, color = { r, g, b, a }
--   noBacking = true  no solid backing behind the settings window for this shot
-- (A shot with the game's settings window open has Cinematic's Solid settings background on for it, so what
-- is behind the window doesn't make its text hard to read; the setting itself isn't changed.)
function Run:Shot(label, opts)
	opts = opts or {}
	local settings = _G.SettingsPanel
	local backing = not opts.noBacking and ns.ApplyMenuBacking and settings and settings:IsShown()
		and not (ns.db and ns.db.menuBacking)
	if backing then ns.ApplyMenuBacking(true) end
	local behind = opts.behind
	if behind and type(behind) ~= "table" or (behind and behind.GetObjectType) then behind = { behind } end
	local backed = behind and ShowBacks(behind, opts.pad or 12, opts.color or BACK_COLOR) or 0
	local format = LosslessShots()
	-- (opts.before: seconds to wait first, for something brief on screen: the
	-- usual 1.5 s let the game's 1.9 s combat texts fade before the shot,
	-- selftextstyle gamematch, qb2b9. The box and the queue's panel stay up
	-- through it and go only for the last SHOT_HIDE: they blinked off for 2.7 s
	-- a shot, the user 2026-12-18.)
	local fps = GetFramerate and GetFramerate() or 0
	-- (At least 3 frames, a slow frame rate drawing the box before the shot is taken.)
	local hide = math.max(SHOT_HIDE, (type(fps) == "number" and fps > 0) and 3 / fps or 0)
	local hold = math.max(SHOT_HOLD, hide)
	self:Sleep(math.max(0, (tonumber(opts.before) or SHOT_BEFORE) - hide))
	-- (One shot a second at most: a file is named by the second. Waited with the box up.)
	local paced = lastShotCall + SHOT_GAP - (GetTime() + hide)
	if paced > 0 then self:Sleep(paced) end
	-- (Out of the shot: the test queue's panel and the red error window. The
	-- test's own box and its button rows too, hidden, not faded, since
	-- 2026-12-10: they covered the Cinematic page's header in q8dad's shots,
	-- and the queue's panel, only faded then, was still in them.)
	if Kit.onShot then pcall(Kit.onShot, true) end
	if ns.DevErrorWindowHide then pcall(ns.DevErrorWindowHide) end
	local out, outNames = {}, {}
	for _, each in ipairs({ { ns.padTestBox, "box" }, { holder, "buttons" }, { bigHolder, "big buttons" } }) do
		if each[1] and each[1]:IsShown() then
			each[1]:Hide()
			out[#out + 1] = each[1]
			outNames[#outNames + 1] = each[2]
		end
	end
	-- (ns.TestPrompt's banner, the login's SOLO line over the Cinematic page's
	-- header in q7bbd's shot: hidden and not shown again, its own timer hides
	-- it, so shown again after it ran it would stay; its words are in chat.)
	local banner = ns.testPromptFrame
	if banner and banner:IsShown() then
		banner:Hide()
		outNames[#outNames + 1] = "notice"
	end
	self:Sleep(hide)
	local ok = pcall(function() Screenshot() end)
	lastShotCall = GetTime()
	-- (Moving as it's taken: the shot isn't of a still scene. q8324's 9 ring
	-- shots were taken running, with no hands-off box up: say it on the line.)
	local speed = GetUnitSpeed and GetUnitSpeed("player")
	local moving = type(speed) == "number" and not IsSecret(speed) and speed > 0
	Say(self, ("  screenshot %s: WoWScrnShot_%s%s%s [%s]%s%s"):format(tostring(label), date("%m%d%y_%H%M%S"),
		(ok and "" or " (failed)") .. (backing and " (settings backing on for the shot)" or ""), behind and (" (background behind %d of %d frame(s))"):format(backed, #behind) or "",
		format, #outNames > 0 and (" (kept out: " .. table.concat(outNames, ", ") .. ")") or "",
		moving and (" (you were MOVING, %.1f yd/s, box %s)"):format(speed, tostring(self.mode)) or ""))
	self:Sleep(hold)
	for _, frame in ipairs(out) do frame:Show() end
	if Kit.onShot then pcall(Kit.onShot, false) end
	if behind then HideBacks() end
	if backing then ns.ApplyMenuBacking() end
end

-- Waits for the user (or the game) with no time limit. opts:
--   events = { "UNIT_COMBAT", ... }  resume on one of these (filter(event, ...)
--                                    returning true picks which)
--   check = function() ... end       or polled every 0.2 s till it's truthy
--   buttons = { "Yes", "No", { kind = "editmode" }, ... }  on the row (see
--                                    Kit.ShowButtons); an answer wakes it
-- Returns what woke it: the event and its args, check's value, or "button", label.
function Run:WaitFor(text, opts)
	opts = opts or {}
	if text then self:Prompt(text, nil, opts.seconds, opts.buttons, opts.handsOff)
	elseif opts.buttons then self:Buttons(opts.buttons) end
	local co, run = self.co, self
	local waiter, ticker
	local function Done(...)
		if waiter then waiter:UnregisterAllEvents() end
		if ticker then ticker:Cancel() end
		run.waiting = nil
		if current == run and not run.stopped then run:Resume(co, ...) end
	end
	if opts.events then
		waiter = CreateFrame("Frame")
		for _, event in ipairs(opts.events) do pcall(waiter.RegisterEvent, waiter, event) end
		waiter:SetScript("OnEvent", function(_, event, ...)
			if not opts.filter or opts.filter(event, ...) then Done(event, ...) end
		end)
	end
	if opts.check then
		-- An ask whose check is already true as it asks would end before the
		-- player did anything (2026-12-10, qbe46: "you selected" was true
		-- from the step before, the step judged no click at all). So it waits
		-- for the check to go false and then true again, with a line saying
		-- so. Hands-off waits read the game's state: true at once is fine.
		local stale = false
		if text and not opts.handsOff then
			local ok, value = pcall(opts.check)
			if ok and value then
				stale = true
				Say(self, ("  wait: its check was already true as it asked (%s): waiting for it to change"):format(
					Shown(value)))
			end
		end
		ticker = C_Timer.NewTicker(0.2, function()
			local ok, value = pcall(opts.check)
			if stale then
				if ok and not value then stale = false end
			elseif ok and value then
				Done(value)
			end
		end)
	end
	self.waiting = { frame = waiter, ticker = ticker, answer = Done }
	local started = GetTime()
	local results = { coroutine.yield() }
	-- (Its buttons go once it's answered: left up through the step's next
	-- seconds, the user clicked one 27 times over, q75db.)
	if opts.buttons then self:Buttons() end
	Say(self, ("  got it after %.1f s: %s"):format(GetTime() - started, Shown(results[1])))
	return unpack(results)
end

function Run:Resume(co, ...)
	if co ~= self.co or coroutine.status(co) ~= "suspended" then return end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		local stack = ""
		pcall(function() stack = debugstack(co, 0, 6, 0) or "" end)
		self.fail = self.fail + 1
		self.verdicts[#self.verdicts + 1] = "FAIL Lua error: " .. tostring(err)
		Say(self, "  verdict FAIL Lua error in the test: " .. tostring(err) .. " " .. stack:gsub("\n", " | "))
		Kit.Finish(self, false)
	elseif coroutine.status(co) == "dead" and current == self and not self.stopped and self.co == co then
		self:Next()
	end
end

-- The next picked step, in a coroutine of its own (so Skip step can drop one).
function Run:Next()
	if self.stopped or current ~= self then return end
	StepErrorsClose(self) -- (the step just ended, or the setup)
	self.index = (self.index or 0) + 1
	local picked = self.steps[self.index]
	if not picked then
		self.step, self.co = nil, nil
		return Kit.Finish(self, true)
	end
	local run, step = self, picked.step
	run.step, run.stepNumber = step, picked.number
	run.stepBegan, run.expectEnd = GetTime(), step.seconds and (GetTime() + step.seconds) or nil
	StepErrorsOpen(run)
	run.co = coroutine.create(function()
		local e0, b0 = Counts()
		Say(run, ("step %d %s: %s | %s"):format(picked.number, step.key, step.title or step.say or "", StateLine()))
		if step.say then run:Prompt(step.say, nil, step.seconds, step.buttons, step.handsOff) else
			SetMode(run, "off")
			Box(run, ("%s, step %d/%d: %s"):format(run.def.title, picked.number, #run.def.steps, step.title or step.key),
				"Nothing to do: the test does this one.", 0.6, 0.9, 1, "off")
			run:Buttons(step.buttons)
		end
		run.afkAllowed = nil
		step.run(run)
		run.afkAllowed = nil
		local e1, b1 = Counts()
		Say(run, ("  step %s end: errors +%d, blocked +%d"):format(step.key, e1 - e0, b1 - b0))
		if b1 > b0 and step.blockedOk then
			-- (A step that blocks on purpose, a control: said, not failed.)
			Say(run, ("  %d blocked action(s), on purpose in this step (blockedOk)"):format(b1 - b0))
		elseif b1 > b0 then
			run:Fail(("%d blocked action(s) in this step"):format(b1 - b0))
			-- (The game names the blocked call resume() when a step made a
			-- click-only call from a timer: say what to use instead.)
			if run.blockedResume then
				Say(run, "  (blocked resume(): a call that needs your click ran from the step; give it r:Click)")
			end
		end
		run.blockedResume = nil
	end)
	run:Resume(run.co)
end

-- Running ----------------------------------------------------------------------

-- (And no AFK camera while a test runs: standing through a hands-off step
-- started it, and it paused what the test checked (Keep the shoulder, the
-- side-by-side run 8, 2026-11-21). Its still timer kept fresh each second.
-- run.afkAllowed: a step that starts the AFK camera itself, to measure it
-- (perf orbitguard; runs qa1b8, qb20d, qf1ad found the timer reset under it).
-- Let go at each step's start.)
local function KeepCineOff(run)
	if ns.stillSince and not run.afkAllowed then ns.stillSince = GetTime() end
	-- (run.cineAllowed: a step that turns CineMode on itself, to test in it.)
	if run.def.cineMode or run.cineAllowed or not ns.IsCineModeOn then return end
	if ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
		run.cineOff = true
		run.cineCutStep = run.step -- (its verdicts from here on say so; nil before the first step)
		Say(run, "  CineMode came on: turned off again for the test")
	end
end

-- The context lines (def: settings, cvars, context; run: for its context
-- function). Dev/TestKitWrap.lua puts them on the old tests' logs too.
function Kit.ContextLines(def, run)
	local version, build, _, toc = "?", "?", nil, "?"
	pcall(function() version, build, _, toc = GetBuildInfo() end)
	local parts = { ("context: Cinematic %s, %s, game %s (%s) toc %s, %s, level %s %s"):format(
		ns.Version and Try(ns.Version) or "?",
		Client(), tostring(version), tostring(build), tostring(toc), Try(GetLocale), Try(UnitLevel, "player"),
		Try(function() return select(2, UnitClass("player")) end)) }
	parts[#parts + 1] = "state: " .. StateLine()
	parts[#parts + 1] = "ui scale " .. Try(function() return UIParent:GetEffectiveScale() end)
		.. ", screen " .. Try(function() return ("%dx%d"):format(_G.GetPhysicalScreenSize()) end)
	parts[#parts + 1] = "addons " .. Addons()
	parts[#parts + 1] = "kit buttons: /editmode slash " .. tostring(Kit.HasEditModeSlash())
	if def.settings then
		local s = {}
		for _, key in ipairs(def.settings) do s[#s + 1] = key .. "=" .. Shown(ns.db[key]) end
		parts[#parts + 1] = "settings " .. table.concat(s, " ")
	end
	if def.cvars then
		local c = {}
		for _, name in ipairs(def.cvars) do c[#c + 1] = name .. "=" .. Try(GetCVar, name) end
		parts[#parts + 1] = "cvars " .. table.concat(c, " ")
	end
	if _G.ConsoleIsActive then parts[#parts + 1] = "console window open " .. Try(_G.ConsoleIsActive) end
	if def.consoleWords then ConsoleWords(def.consoleWords, parts) end
	if def.context then
		local ok, text = pcall(def.context, run)
		parts[#parts + 1] = ok and tostring(text) or ("own context failed: " .. tostring(text))
	end
	return parts
end
Kit.Counts = Counts

-- Our own popups an earlier test left open, closed: three of them covered the page's picture in every shot
-- (q5a1f, 2026-12-25). The game's own (a resurrect, a summon) stay.
local function ClosePopups(run)
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		local which = popup and popup:IsShown() and popup.which
		if type(which) == "string" and which:find("^CINEMATIC_") then
			popup:Hide()
			Say(run, "  a popup an earlier test left open, closed: " .. which)
		end
	end
end

local function ContextLine(run)
	for _, part in ipairs(Kit.ContextLines(run.def, run)) do Say(run, part) end
end

-- Every window closed (the game's, the settings, bags, Cinematic's that Escape
-- closes), as a test starts and as it ends: each test opens what it needs,
-- the next starts clean (the user, 2026-11-25: Reload's "keep windows open"
-- brought the last test's windows back). Not in a fight (Forever's gamepad
-- code blocks panels hidden from our code there): left as they are.
local function CloseWindows(run, when)
	if InCombatLockdown() then
		Say(run, ("  windows left as they are (%s): in a fight"):format(when))
		return
	end
	if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel)
	elseif InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then pcall(HideUIPanel, InterfaceOptionsFrame) end
	if CloseAllWindows then pcall(CloseAllWindows) end
	if CloseAllBags then pcall(CloseAllBags) end
	Kit.windowsClosed = (Kit.windowsClosed or 0) + 1 -- (the offline check's)
end

-- (QoL/Reload.lua: a run or the test queue going, its "keep windows open"
-- keeps nothing for after a reload.)
function ns.TestKitHoldsWindows()
	return (current and not current.stopped) and true or (CinematicDB and CinematicDB.testQueueRun) and true or false
end

function Kit.Finish(run, done)
	if current ~= run or run.stopped then return end
	run.stopped = true
	if run.waiting then
		if run.waiting.frame then run.waiting.frame:UnregisterAllEvents() end
		if run.waiting.ticker then run.waiting.ticker:Cancel() end
	end
	if run.cineTicker then run.cineTicker:Cancel() end
	if run.nag then run.nag:Cancel() run.nag = nil end
	HideBacks() -- (a stop in the middle of a shot)
	HideButtons()
	StepErrorsClose(run) -- (the last step's, or a stopped one's)
	if run.def.finish then
		run.stepSnap, run.stepLabel = Snapshot(), "finish"
		local ok, err = pcall(run.def.finish, run)
		if not ok then Say(run, "  own finish failed: " .. tostring(err)) end
		StepErrorsClose(run)
	end
	CloseWindows(run, "end")
	ConsoleEnd(run)
	Say(run, "put back: " .. PutBack(run.def))
	local errors, blocked = Counts()
	local summary = ("%s: %d pass, %d fail, %d skip; errors +%d, blocked +%d"):format(done and "DONE" or "STOPPED",
		run.pass, run.fail, run.skip, errors - run.errors0, blocked - run.blocked0)
	Say(run, summary)
	-- Which errors, and whose (each entry that grew during the run).
	local inspected, grown = Inspect(run, run.errorSnap or {}, "during the test:")
	Say(run, ("errors during the test: %d kind(s)%s"):format(#inspected,
		#inspected > 0 and "; read each, list them in the reply, get every one fixed (whoever's it is)" or ""))
	for _, line in ipairs(inspected) do Say(run, line) end
	-- (For the test queue's panel and summary: each error, its count, place, owner and step.)
	run.errorList = {}
	for i, g in ipairs(grown) do
		run.errorList[i] = { kind = g.kind, count = g.count, where = g.where and tostring(g.where) or nil,
			mine = g.mine, message = g.message, first = g.first }
	end
	afterWatch = { run = run, snap = Snapshot() }
	Say(run, "verdicts: " .. table.concat(run.verdicts, "; "))
	current = nil
	local title = run.def.title
	-- (The timers stop on the run's time.)
	local took = ns.PadTestTime(GetTime() - (run.began or GetTime()))
	if ns.PadTestBoxClock then ns.PadTestBoxClock(function() return "took " .. took end) end
	if Kit.queueStop then
		-- (In the test queue: its own box says what's next; "/reload" here
		-- read as the end of the queue while more were to come, 2026-11-23.)
	elseif done then
		Box(run, ("%s DONE: %d pass, %d fail, %d skip."):format(title, run.pass, run.fail, run.skip),
			"/reload, then say \"check log\".", run.fail > 0 and 1 or 0.3, run.fail > 0 and 0.4 or 1, 0.3)
	else
		Box(run, run.abortWhy and (title .. " stopped: " .. run.abortWhy) or (title .. " stopped."),
			"Your settings are put back. /reload, then say \"check log\".", 1, 0.6, 0.3)
	end
	ns.Print(("%s %s"):format(title, summary))
	-- (A test that turned the gamepad UI on: the button to turn it off, in a solo run;
	-- the queue's end box has its own.)
	if not Kit.queueStop and Kit.PadLeftOn() and not InCombatLockdown() then
		Kit.ShowButtons({ { kind = "padoff" } })
	end
	-- (The held error window, if errors came: not in the queue, which opens it at its end.)
	if not Kit.queueStop and ns.DevErrorWindowRelease then ns.DevErrorWindowRelease() end
	C_Timer.After(60, function() if not current and ns.PadTestBoxHide then ns.PadTestBoxHide(run) end end)
	-- (The test queue, Dev/TestQueue.lua: records it and starts the next.)
	if Kit.onFinish then
		local ok, err = pcall(Kit.onFinish, run, done, summary)
		if not ok then ns.Print("test queue: " .. tostring(err)) end
	end
end

-- The steps to run: the numbers given, else every step not proven (all with
-- "full"). Also whether it's a full run, and the proven ones left out.
local function Pick(def, arg)
	local wanted, steps, left = {}, {}, {}
	local full = (arg or ""):find("full") ~= nil
	-- (Whole words only: an addon kit run's "Bartender4" isn't step 4.)
	-- (A step's key picks it too, "perf tickpace": a number moves when a
	-- session adds a step before it; run q7d17 2026-12-03 asked for 18 and
	-- got another step. A word that's no step's key is left to the test.)
	local keys = {}
	for _, step in ipairs(def.steps) do if step.key then keys[step.key] = true end end
	for word in (arg or ""):gmatch("%S+") do
		if word:match("^%d+$") then wanted[tonumber(word)] = true
		elseif keys[word] then wanted[word] = true end
	end
	for i, step in ipairs(def.steps) do
		if next(wanted) then
			if wanted[i] or wanted[step.key] then steps[#steps + 1] = { step = step, number = i } end
		elseif step.proven and not full then
			left[#left + 1] = ("%s (%s)"):format(step.key, step.proven)
		else
			steps[#steps + 1] = { step = step, number = i }
		end
	end
	return steps, full, left
end

-- The steps a run of this test with these words would take: { { number, key } },
-- for the test queue's "needs you" (only the steps that run count).
function Kit.StepPlan(name, arg)
	local def = defs[name]
	if not def then return nil end
	local steps = Pick(def, arg)
	local out = {}
	for i, picked in ipairs(steps) do out[i] = { number = picked.number, key = picked.step.key } end
	return out
end

-- What a control on a settings page overlaps there (or runs past root's
-- edges): every other visible
-- control (button, tab, check box, slider, edit box) and every visible line
-- of text under root, with its name or words. Its own parts and the frames
-- it sits in don't count. (Load Style sat on the Themes tab, 2026-11-22, and
-- no test looked: every placed control gets this, in every state of its page.)
-- Returns a list of "what (where)" strings; empty: clear.
local OVERLAP_KINDS = { Button = true, CheckButton = true, Slider = true, EditBox = true }
function Run:Overlaps(frame, root, also)
	local hits = {}
	if not (frame and root and frame.GetLeft) then return { "nothing to check" } end
	-- (Asked before the offline way out below: a label's words given for its frame passed offline and threw in game, q51d1.)
	for _, extra in ipairs(also or {}) do
		if type(extra) ~= "table" then error("r:Overlaps: also takes frames and font strings, not " .. type(extra), 2) end
	end
	-- (Offline stand-ins place every frame alike: no layout to judge there.)
	if ns.noRealLayout then
		Say(self, "  overlaps: no real layout here (offline), not judged")
		return hits
	end
	local function Box(f)
		local l, r, tp, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
		if not (l and r and tp and b) then return nil end
		local s = f:GetEffectiveScale()
		return l * s, r * s, tp * s, b * s
	end
	local mine = {}
	local function Mark(f)
		if not f or mine[f] then return end
		mine[f] = true
		-- (A font string or texture given: it has no regions or children.)
		if not f.GetChildren then return end
		for _, region in ipairs({ f:GetRegions() }) do mine[region] = true end
		for _, child in ipairs({ f:GetChildren() }) do Mark(child) end
	end
	Mark(frame)
	for _, extra in ipairs(also or {}) do Mark(extra) end
	local up = frame:GetParent()
	while up do mine[up] = true; up = up:GetParent() end
	local L1, R1, T1, B1 = Box(frame)
	if not L1 then return { "the control has no place yet" } end
	-- (Its own label beside it: a check box's Text reaches past the box.)
	for _, extra in ipairs(also or {}) do
		local l, r, tp, b = Box(extra)
		if l then L1, R1, T1, B1 = math.min(L1, l), math.max(R1, r), math.max(T1, tp), math.min(B1, b) end
	end
	local function Hit(f)
		local l, r, tp, b = Box(f)
		return l and l < R1 - 1 and r > L1 + 1 and b < T1 - 1 and tp > B1 + 1
	end
	local function Name(f)
		local text = f.GetText and f:GetText()
		if type(text) == "string" and text ~= "" then return ("%q"):format(text:sub(1, 30)) end
		return f:GetName() or f:GetObjectType()
	end
	-- (clip: the nearest scroll frame's box: what's scrolled out of it isn't
	-- drawn, so covers nothing. loadparts q1580: Style General scrolled down,
	-- its theme tile's "Gnoll Brute" counted under the top line's button.)
	local function Clipped(f, clip)
		if not clip then return false end
		local l, r, tp, b = Box(f)
		if not l then return false end
		-- (Only its part inside the scroll frame is drawn: that part must reach the control.)
		l, r, tp, b = math.max(l, clip[1]), math.min(r, clip[2]), math.min(tp, clip[3]), math.max(b, clip[4])
		return not (l < R1 - 1 and r > L1 + 1 and b < T1 - 1 and tp > B1 + 1 and l < r and b < tp)
	end
	local function Walk(f, clip)
		for _, region in ipairs({ f:GetRegions() }) do
			if not mine[region] and region:GetObjectType() == "FontString" and region:IsVisible()
				and (region:GetText() or "") ~= "" and Hit(region) and not Clipped(region, clip) then
				hits[#hits + 1] = "text " .. Name(region)
			end
		end
		for _, child in ipairs({ f:GetChildren() }) do
			local inner = clip
			if child:GetObjectType() == "ScrollFrame" then
				local l, r, tp, b = Box(child)
				if l then inner = { l, r, tp, b } end
			end
			if child:IsVisible() and not mine[child] then
				if OVERLAP_KINDS[child:GetObjectType()] and Hit(child) and not Clipped(child, clip) then
					hits[#hits + 1] = child:GetObjectType():lower() .. " " .. Name(child)
				end
				Walk(child, inner)
			elseif child:IsVisible() and child ~= frame then
				Walk(child, inner)
			end
		end
	end
	Walk(root)
	-- (And past the edge of what it's checked in: Load Style on an off card
	-- hung over the card's bottom border, 2026-11-22, and nothing it covered.)
	local l, rr, tp, b = Box(root)
	if l and (L1 < l - 1 or R1 > rr + 1 or T1 > tp + 1 or B1 < b - 1) then
		hits[#hits + 1] = ("past the edge of %s (by %d px)"):format(Name(root),
			math.floor(math.max(l - L1, R1 - rr, T1 - tp, b - B1) + 0.5))
	end
	return hits
end

-- In a step: true (and logged) when this check is proven and the run isn't
-- full, so the caller leaves it out; false when it should run.
function Run:Proven(what)
	if self.full then return false end
	-- (Proven only by a run that showed it: the text names it ("run 4", "runs 1-5", a queue id
	-- "q94c4"). With none named it's checked: plategameholds gated its shots on a bare label, so a
	-- plain run took none and its padding check passed unseen, run q2a48, post-mortem 2026-12-11.)
	local text = tostring(what)
	if not (text:find("runs? ?%d") or text:find("q%x%x%x%x")) then
		Say(self, "  not proven, no run named in it, checked: " .. text)
		return false
	end
	Say(self, "  proven, not checked again: " .. tostring(what))
	return true
end

function Kit.Start(name, arg, resume)
	local def = defs[name]
	if not (def and CinematicDB and ns.db) then return end
	if current and current.stopped then current = nil end -- (one that ended without Finish)
	if current then
		local same = current.def == def
		Kit.Finish(current, false)
		if same then return end -- (typed again: that was the stop)
	end
	if arg == "restore" then
		ns.Print(def.title .. ": " .. PutBack(def))
		return
	end
	-- The last run's errors after its DONE, into its own log (before this run
	-- clears it: the same test queued twice).
	FlushAfter("the next test's start")
	if ns.DevErrorWindowHide then ns.DevErrorWindowHide() end -- (out of the shots)
	-- The run before kept, so a rerun doesn't lose it; a cut-off run's undo first.
	local logKey = def.key .. "Log"
	if not resume then
		if CinematicDB[logKey] and #CinematicDB[logKey] > 0 then CinematicDB[def.key .. "PrevLog"] = CinematicDB[logKey] end
		CinematicDB[logKey] = {}
	end
	CinematicDB[logKey] = CinematicDB[logKey] or {}
	local run = setmetatable({ def = def, pass = resume and resume.pass or 0, fail = resume and resume.fail or 0,
		skip = resume and resume.skip or 0, verdicts = resume and resume.verdicts or {}, began = GetTime() }, Run)
	if ns.PadTestBoxClock then ns.PadTestBoxClock(function() return Kit.Clock(run) end) end
	local left
	run.steps, run.full, left = Pick(def, arg)
	-- (What was typed after the name, for a test that takes words of its own:
	-- the addon kit's addon names. After a reload it's the steps left.)
	run.arg = arg
	if resume then run.full = resume.full and true or false end
	current = run
	Say(run, ("start: /cine debug %s%s, %s, %d of %d step(s)%s"):format(def.name, arg and arg ~= "" and (" " .. arg) or "",
		date("%Y-%m-%d"), #run.steps, #def.steps, run.full and ", full run" or ""))
	if #left > 0 then
		Say(run, ("proven, left out (/cine debug %s full runs them): %s"):format(def.name, table.concat(left, "; ")))
	end
	if resume then
		-- (After the Reload button: the same run's undo kept, CineMode as it was.)
		local undo = CinematicDB[UndoKey(def)] or {}
		CinematicDB[UndoKey(def)] = undo
		run.cineWas = undo.cineWas or false
		-- (Saved by a step, not the gamepad gate: the gate isn't asked again.)
		run.midRun = resume.midRun and true or false
		Say(run, "after the reload: picked up, the undo kept")
	else
		if CinematicDB[UndoKey(def)] then Say(run, "a cut-off run's settings first: " .. PutBack(def)) end
		run.cineWas = ns.IsCineModeOn and ns.IsCineModeOn() or false
		CinematicDB[UndoKey(def)] = { cineWas = run.cineWas or nil }
	end
	ContextLine(run)
	ClosePopups(run)
	ConsoleStart(run)
	run.errors0, run.blocked0 = Counts()
	run.errorSnap = Snapshot() -- (the inspection at the end: which errors, whose)
	-- (Each second: CineMode kept off, unless the test leaves it alone, and
	-- the AFK camera's still timer fresh either way.)
	KeepCineOff(run)
	run.cineTicker = C_Timer.NewTicker(1, function() if current == run then KeepCineOff(run) end end)
	-- The setup in a coroutine of its own (it may wait), then the steps one by one.
	run.index = 0
	Kit.WrapTestPrompt()
	StepErrorsOpen(run) -- ("setup" till the first step)
	CloseWindows(run, "start")
	run.co = coroutine.create(function()
		Kit.LoadGate(run)
		Kit.GamepadGate(run)
		Kit.AddonsGate(run)
		-- (CineMode just turned off hands your game settings back the next frame
		-- and on, up to a second: a step that read them before that took
		-- CineMode's for yours and "put back" its names off, saved at the reload,
		-- rangehint everylook, q5877.)
		if run.cineOff then run:Sleep(1.5) end
		if def.setup then def.setup(run) end
	end)
	run:Resume(run.co)
end

-- The addon didn't load whole: one of its files errored in its main chunk, so
-- nothing below that line was made (Effects.lua:210 at the 10:49 reload,
-- 2026-12-12: a session had saved it half-done; mousewords q0690 then sat
-- waiting on a function that was never made). No test says anything then: the
-- box names the file and asks for a Reload, the steps run after it.
function Kit.BrokenLoad()
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		if type(entry.kind) == "string" and entry.kind:find("^error") and type(entry.stack) == "string" then
			for line in entry.stack:gmatch("[^\n]+") do
				if line:find("in main chunk", 1, true) and line:find("Cinematic", 1, true) then
					return line:match("([%w_]+%.lua%]?:%d+)") or line, entry.message
				end
			end
		end
	end
end
function Kit.LoadGate(run)
	local where, message = Kit.BrokenLoad()
	if not where then return end
	where = where:gsub("%]", "")
	Say(run, ("the addon didn't load whole: %s: %s"):format(where, tostring(message)))
	run:SaveResume()
	run:WaitFor(("Cinematic didn't load whole (%s stopped partway), so this test can't run. Click Reload."):format(where),
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

-- A test that says gamepad = true / false runs only with the gamepad UI that
-- way: the user switches between tests (padclose leaves it on), and a test
-- that ran in the other mode tells nothing (autoauratip 2026-11-30 ran with it
-- on: the user had to stop it). Only the player can switch it (rule
-- forever.gamepad.interface-style-protected), and ticking it reloads the UI by
-- itself (padclose run qae8f): the pick-up is saved first, so every step runs
-- after the reload; with no reload of its own, a Reload button so the steps
-- start clean.
function Kit.GamepadUI()
	return _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled and _G.InputUtil.IsGamepadUIEnabled() == true or false
end
-- A test turned the gamepad UI on and it is still on: the end box offers
-- "Turn off the gamepad UI" (Only our secure button can: SetCVar is blocked).
function Kit.PadLeftOn()
	if not (CinematicDB and CinematicDB.testPadWasOn) then return false end
	if Kit.GamepadUI() then return true end
	CinematicDB.testPadWasOn = nil
	return false
end
function Kit.GamepadGate(run)
	local want = run.def.gamepad
	if want == nil then return end
	want = want and true or false
	local now = Kit.GamepadUI()
	-- (A test that needs it on: the end of the run offers the off button, so it
	-- is not left on for the next one. Kept in CinematicDB: turning it on
	-- reloads the UI, and the end can come after that.)
	if want and CinematicDB then CinematicDB.testPadWasOn = true end
	Say(run, ("gamepad UI %s, this test needs it %s"):format(now and "on" or "off", want and "on" or "off"))
	if now == want then return end
	-- (Picked up after a step's own reload: not asked again. A test that
	-- switches it itself, padswitch, was sent back to the box each time,
	-- q66f0 06:49:57 and 06:50:42.)
	if run.midRun then
		Say(run, "  picked up mid-run: not asked again")
		return
	end
	run:SaveResume()
	-- (One click on our button: /console from it switches it, rule
	-- forever.gamepad.interface-style-console-click, run q66f0; the game's
	-- box stays the other way. No Reload button till it reads switched:
	-- shown from the start, it was clicked with it still off and the run came
	-- back here each time, q29ff 2026-12-05 06:44-06:45.)
	run:WaitFor(("Click %s, or Escape, Options, Gamepad, %s Enable Gamepad UI"):format(
		want and "Turn on the gamepad UI" or "Turn off the gamepad UI", want and "tick" or "untick"),
		{ check = function() return Kit.GamepadUI() == want end,
			buttons = { { kind = want and "padui" or "padoff" } } })
	Say(run, "gamepad UI switched with no reload of its own")
	run:WaitFor("Reload, so the test starts clean", { check = function() return false end,
		buttons = { { kind = "reload" } } })
end

-- An older test's own big prompt (ns.TestPrompt, UI/TooltipParts.lua) while
-- a kit run goes: its words go on the kit's box, under the step, not in a
-- second box of its own (the addon kit's run showed two, one under the
-- other, 2026-11-25). Wrapped at the first run: TooltipParts loads after us.
function Kit.WrapTestPrompt()
	local base = ns.TestPrompt
	if Kit.testPromptWrapped or type(base) ~= "function" then return end
	Kit.testPromptWrapped = true
	Kit.RawTestPrompt = base -- (the banner itself: the SOLO notice at login comes before any run, so it is one; the overlay test shows it)
	ns.TestPrompt = function(msg, seconds, onClick)
		local run, box = current, ns.padTestBox
		if run and not run.stopped and box and box.sub and box:IsShown() and not onClick then
			ns.debugNoCopyWindow = true
			Say(run, "  its own prompt: " .. tostring(msg))
			box.sub:SetText(tostring(msg))
			if box.Fit then box:Fit() end
			return
		end
		return base(msg, seconds, onClick)
	end
end

-- Defining and finding tests -----------------------------------------------------

function Kit.Define(def)
	assert(def.name and def.key and def.steps, "TestKit.Define needs name, key and steps")
	def.title = def.title or def.name
	-- (The queue's picker shows what the gamepad gate will ask for.)
	-- (ownNeeds: the test's needs without the gamepad part, which the queue
	-- counts only while the gamepad UI is the other way, Q.Needs.)
	if def.ownNeeds == nil then def.ownNeeds = def.needs or false end
	if def.gamepad ~= nil then
		local pad = def.gamepad and "Gamepad UI on" or "Gamepad UI off"
		def.needs = def.needs and (pad .. "; " .. def.needs) or pad
	end
	if not defs[def.name] then order[#order + 1] = def.name end
	defs[def.name] = def
	return def
end

function Kit.Running() return current end
function Kit.Has(name) return defs[name] end
function Kit.Names()
	local names = {}
	for i, name in ipairs(order) do names[i] = name end
	return names
end
-- (A block named resume() while a run goes: the step's own call, see Run:Click.)
do
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("ADDON_ACTION_BLOCKED")
	watch:SetScript("OnEvent", function(_, _, _, fn)
		if current and type(fn) == "string" and fn:find("^resume") then current.blockedResume = true end
	end)
end

-- /cine debug <name> [args] for a kit test (Slash.lua asks before its own
-- fallback); /cine debug kit lists them. Returns true when it was one.
function ns.TestKitRun(arg)
	local name, rest = (arg or ""):match("^(%S+)%s*(.-)$")
	if name == "kit" then
		ns.Print("test kit tests (/cine debug <name> [full | steps | restore]; proven steps left out unless full):")
		for _, each in ipairs(order) do
			local def = defs[each]
			print(("  %s - %s (%d steps)"):format(each, def.about or def.title, #def.steps))
		end
		if Kit.ListWrapped then Kit.ListWrapped() end
		return true
	end
	if not (name and defs[name]) then return false end
	Kit.Start(name, rest)
	return true
end

-- A run cut off by a /reload: its settings put back at the next login.
do
	local login = CreateFrame("Frame")
	login:RegisterEvent("PLAYER_ENTERING_WORLD")
	-- (Offline checks: a second "login" in one load.)
	Kit.ResetLogin = function() login:RegisterEvent("PLAYER_ENTERING_WORLD") end
	login:SetScript("OnEvent", function(self, _, isLogin, isReload)
		if isLogin == false and isReload == false then return end -- (a zone change: a run goes on)
		self:UnregisterAllEvents()
		if not CinematicDB then return end
		for _, name in ipairs(order) do
			local def = defs[name]
			local resume = CinematicDB[def.key .. "Resume"]
			CinematicDB[def.key .. "Resume"] = nil
			if type(resume) == "table" and resume.steps ~= "" and CinematicDB[UndoKey(def)] then
				ns.Print(def.title .. ": picking up after the reload in 2 s.")
				C_Timer.After(2, function() Kit.Start(name, resume.steps, resume) end)
			elseif CinematicDB[UndoKey(def)] then
				local said = PutBack(def)
				local log = CinematicDB[def.key .. "Log"]
				local ended = type(resume) == "table" and resume.steps == ""
				if log then
					log[#log + 1] = date("%H:%M:%S") .. (ended and " login: the run ended at its last step's Reload: "
						or " login: the run was cut off (a /reload?): ") .. said
				end
				ns.Print(def.title .. (ended and " done: " or " was cut off: ") .. said)
			end
		end
	end)
end

-- /cine debug barsfight: try to reproduce bug B66 (Tools/bugs.md): a player's
-- action bars vanished in fights with SimpleSpellEfficiency 0.3.0-beta on; their
-- log had 499 blocked calls, every one named that addon, 12 of them the game's
-- MainActionBar:SetPointBase(). No cause is assumed here: the test only
-- records, through ONE short fight of yours (you pull one mob: the only thing
-- you do), what was blocked and what the bars did.
-- Ledger: Tools/tests/bars-fight.md. Steps:
--   1 setup  SimpleSpellEfficiency loaded, with Cinematic: not loaded now ->
--            the addon list set to Cinematic + that addon (ns.SoloAddons, the
--            same two-addon list as the whychanges run q56a1) and one Reload
--            click; loaded already: nothing to do
--   2 fight  every ADDON_ACTION_BLOCKED / _FORBIDDEN (addon, action, in a
--            fight or not, how many), and for MainActionBar, MainMenuBar,
--            MultiBarBottomLeft/Right, MultiBarLeft/Right, StanceBar,
--            PetActionBar, BottomManagedFrameContainer: shown, alpha, number
--            of points, first point, left/bottom, protected: whole lines
--            before, at the pull and after; between them, every 0.5 s, a line
--            only for a bar that changed. Then the "Who changes it" log of
--            MainActionBar and what Dev/BarTaintCatch.lua caught
--   3 back   the addon list put back (only if step 1 changed it)
-- Verdicts say what was SEEN (a bar with no position, a bar hidden that was
-- shown before the pull, a blocked call of ours); a FAIL means B66 showed.
-- A PASS means this one fight showed nothing, not that the bug is gone.
-- Into CinematicDB.barsFightTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local ADDON = "SimpleSpellEfficiency"
local BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft",
	"MultiBarRight", "StanceBar", "PetActionBar", "BottomManagedFrameContainer" }
local FIGHT_MAX, AFTER_FIGHT, SAMPLE = 90, 8, 0.5
local LINES_MAX = 160 -- (change lines in the log; past it they are only counted)

-- A read as text: a secret or an error never reaches a format.
local function Text(v)
	if issecretvalue and issecretvalue(v) then return "secret" end
	local kind = type(v)
	if kind == "number" then return ("%.1f"):format(v) end
	if kind == "boolean" or kind == "string" then return tostring(v) end
	return kind == "nil" and "nil" or kind
end
local function Try(fn, ...)
	local ok, a = pcall(fn, ...)
	if not ok then return "err" end
	return Text(a)
end
local function Name(frame)
	if type(frame) ~= "table" then return "nil" end
	local ok, name = pcall(frame.GetName, frame)
	if not ok or (issecretvalue and issecretvalue(name)) then return "?" end
	return name or "unnamed"
end

-- One bar as a line, plus what the verdicts need: { text, shown, points, left }.
local function Read(frame)
	if type(frame) ~= "table" or not frame.IsShown then return { text = "missing (no such frame on this client)", shown = "missing", left = "missing" } end
	local shown = Try(frame.IsShown, frame)
	local alpha = Try(frame.GetAlpha, frame)
	local ok, numPoints = pcall(frame.GetNumPoints, frame)
	local points = ok and type(numPoints) == "number" and not (issecretvalue and issecretvalue(numPoints)) and numPoints or nil
	local point = "no point read"
	local okPoint, p, rel, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
	if okPoint and p then
		point = ("%s of %s %s %s,%s"):format(Text(p), Name(rel), Text(relPoint), Text(x), Text(y))
	elseif okPoint then
		point = "none"
	end
	local left, bottom = Try(frame.GetLeft, frame), Try(frame.GetBottom, frame)
	local protected = Try(frame.IsProtected, frame)
	return { shown = shown, points = points, left = left,
		text = ("shown %s, alpha %s, %s point(s), %s, left %s bottom %s, protected %s"):format(shown, alpha,
			points and tostring(points) or "?", point, left, bottom, protected) }
end

-- (A change line's key: alpha to 0.05, so a smooth fade isn't a line a frame.)
local function Key(info, frame)
	local alpha = type(frame) == "table" and frame.GetAlpha and select(2, pcall(frame.GetAlpha, frame))
	if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
		alpha = math.floor(alpha * 20 + 0.5) / 20
	else
		alpha = "?"
	end
	return info.shown .. "|" .. tostring(alpha) .. "|" .. tostring(info.points) .. "|" .. info.text:gsub("alpha [^,]+,", "")
end

local function EntryOf(name)
	local frame = _G[name]
	for _, entry in ipairs(type(frame) == "table" and ns.managed or {}) do
		if entry.frame == frame and not entry.removed then return entry end
	end
end

local ticker, listener
local function Clean()
	if ticker then ticker:Cancel() end
	ticker = nil
	if listener then listener:UnregisterAllEvents() end
	listener = nil
	if ns.HideChanges then ns.HideChanges() end
	if _G.CinematicWhyWindow then _G.CinematicWhyWindow:Hide() end
	return "the sampler and the blocked-call listener stopped, the log shut"
end

ns.TestKit.Define({
	name = "barsfight",
	key = "barsFightTest",
	title = "Action bars through a fight with SimpleSpellEfficiency (B66)",
	about = "one short fight with SimpleSpellEfficiency loaded: every blocked call by addon and action, and what the bars did",
	gamepad = false,
	cineMode = true,
	settings = { "handleFrames" },
	files = { "UI/WhyChanges.lua", "Diagnostics.lua", "Dev/BarTaintCatch.lua" },
	needs = "A mob to pull and kill, near you (the one thing you do)",
	putBack = Clean,
	steps = {
		{ key = "setup", title = "SimpleSpellEfficiency loaded with Cinematic", run = function(r)
			if ns.AddOnLoaded(ADDON) then
				return r:Log(ADDON .. " is loaded already: nothing to set up")
			end
			if not ns.SoloAddons then return r:Fail("no solo here (ns.SoloAddons)") end
			if not ns.AddOnInstalled(ADDON) then return r:Fail(ADDON .. " is not installed") end
			if type(CinematicDB.soloAddons) == "table" then
				return r:Fail("another solo is on (" .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") ..
					") and it doesn't have " .. ADDON .. ": /cine debug solo off, reload, run this again")
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo didn't take: nothing switched") end
			CinematicDB.barsFightSolo = true
			r:Log("addon list set to Cinematic + " .. ADDON .. " (as in the whychanges run q56a1); reload next")
			r:WaitFor("Reload, so " .. ADDON .. " loads with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "fight", title = "pull one mob: blocked calls and the bars, through the fight", run = function(r)
			if not ns.AddOnLoaded(ADDON) then
				return r:Fail(ADDON .. " is not loaded: the run proves nothing about it (setup step didn't hold)")
			end
			r:Set("handleFrames", true)
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Sleep(1)
			local version = ns.addonVersion or (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
			r:Log(("%s loaded, version %s; CineMode %s; other addons on: see the context line"):format(ADDON,
				tostring(version), tostring(ns.IsCineModeOn())))

			-- Blocked calls, from now on: addon | action | in a fight or not.
			local counts, order, total, byAddon = {}, {}, 0, {}
			local phase = "before"
			listener = CreateFrame("Frame")
			listener:RegisterEvent("ADDON_ACTION_BLOCKED")
			listener:RegisterEvent("ADDON_ACTION_FORBIDDEN")
			listener:SetScript("OnEvent", function(_, event, addon, action)
				local a = type(addon) == "string" and not (issecretvalue and issecretvalue(addon)) and addon or "?"
				local f = type(action) == "string" and not (issecretvalue and issecretvalue(action)) and action or "?"
				local key = ("%s | %s | %s | %s"):format(event:gsub("ADDON_ACTION_", ""), a, f, phase)
				if not counts[key] then
					counts[key] = 0
					order[#order + 1] = key
					r:Log(("BLOCKED-EVENT first %s (combat lockdown %s)"):format(key, tostring(InCombatLockdown())))
				end
				counts[key] = counts[key] + 1
				total = total + 1
				byAddon[a] = (byAddon[a] or 0) + 1
			end)

			-- The bars: whole lines now, then a line per change.
			local last, first, lines, skipped = {}, {}, 0, 0
			local began = GetTime()
			local function Full(label)
				for _, name in ipairs(BARS) do
					local info = Read(_G[name])
					r:Log(("%s %s: %s"):format(label, name, info.text))
					last[name] = Key(info, _G[name])
					if label == "BEFORE" then first[name] = info end
				end
			end
			local minAlpha, noPoint, hidden = {}, {}, {}
			local function Sample()
				for _, name in ipairs(BARS) do
					local frame = _G[name]
					local info = Read(frame)
					local key = Key(info, frame)
					if phase ~= "before" then
						if info.points == 0 then noPoint[name] = noPoint[name] or phase end
						if first[name] and first[name].shown == "true" and info.shown == "false" then
							hidden[name] = hidden[name] or phase
						end
					end
					local a = tonumber(info.text:match("alpha ([%d%.]+)"))
					if a and (not minAlpha[name] or a < minAlpha[name]) then minAlpha[name] = a end
					if key ~= last[name] then
						last[name] = key
						if lines < LINES_MAX then
							lines = lines + 1
							r:Log(("%s %+.1fs %s: %s"):format(phase, GetTime() - began, name, info.text))
						else
							skipped = skipped + 1
						end
					end
				end
			end

			-- Who changes MainActionBar, as the log beside the Why window sees it.
			local entry = EntryOf("MainActionBar")
			r:Log(entry and "recording MainActionBar in the Who-changes-it log" or "MainActionBar has no row: no Who-changes-it log")
			if entry then ns.WhyChangesFor(entry) end
			if _G.CinematicWhyWindow then _G.CinematicWhyWindow:Hide() end

			Full("BEFORE")
			ticker = C_Timer.NewTicker(SAMPLE, function() pcall(Sample) end)

			local Steps = ns.TestSteps
			local got = Steps.Need(r, "fight", { ask = "Pull one mob and kill it. That is all." })
			if not got then
				Clean()
				return r:Skip("you couldn't pull a mob")
			end
			phase = "fight"
			began = GetTime()
			Full("PULL")
			r:Prompt("Fighting: recorded until " .. AFTER_FIGHT .. " s after it ends", nil, nil, nil, true)
			local ended
			while GetTime() - began < FIGHT_MAX do
				if UnitAffectingCombat("player") then
					ended = nil
				else
					ended = ended or GetTime()
					if GetTime() - ended >= 1 then break end
				end
				r:Sleep(0.5)
			end
			phase = "after"
			local fightSeconds = GetTime() - began
			Full("END OF FIGHT")
			r:Sleep(AFTER_FIGHT)
			Full("AFTER")
			ticker:Cancel()
			ticker = nil
			listener:UnregisterAllEvents()

			r:Log(("fight lasted %.0f s; change lines logged %d, not logged past the cap %d"):format(fightSeconds, lines, skipped))
			r:Log(("BLOCKED-EVENT total: %d, by addon: %s"):format(total, (function()
				local parts = {}
				for a, n in pairs(byAddon) do parts[#parts + 1] = a .. " " .. n end
				table.sort(parts)
				return #parts > 0 and table.concat(parts, ", ") or "none"
			end)()))
			table.sort(order)
			for _, key in ipairs(order) do r:Log(("BLOCKED-EVENT %dx %s"):format(counts[key], key)) end
			for _, name in ipairs(BARS) do
				r:Log(("lowest alpha seen on %s: %s"):format(name, minAlpha[name] and ("%.2f"):format(minAlpha[name]) or "none read"))
			end

			-- The "Who changes it" log.
			local list, heading, text, _, w = ns.ChangeLog()
			if list then
				r:Log(("Who changes it, MainActionBar: %s: %s (%d lines, %d skipped)"):format(tostring(heading), tostring(text), #list, w and w.skipped or 0))
				for i = 1, math.min(#list, 30) do
					r:Log(("  who %s | %s | %s | x%s%s"):format(list[i].who, list[i].text, tostring(list[i].kind),
						tostring(list[i].count), list[i].refused and " | REFUSED" or ""))
				end
			else
				r:Log("Who changes it: no log (no row for MainActionBar)")
			end
			r:Log("Dev/BarTaintCatch.lua fired this session: " .. tostring(ns.BarTaintCaught and ns.BarTaintCaught()) ..
				" (its scan is under /cine log bartaint; copied below if it fired)")

			-- Verdicts: what was seen, nothing more.
			local ours = 0
			for key, n in pairs(counts) do
				if key:find("| Cinematic", 1, true) then ours = ours + n end
			end
			local lost, gone = {}, {}
			for name, where in pairs(noPoint) do lost[#lost + 1] = name .. " (" .. where .. ")" end
			for name, where in pairs(hidden) do gone[#gone + 1] = name .. " (" .. where .. ")" end
			table.sort(lost)
			table.sort(gone)
			r:Verdict(#lost == 0, "no bar was left with no position (B66): " .. (#lost == 0 and "none" or table.concat(lost, ", ")))
			r:Verdict(#gone == 0, "no bar shown before the pull was hidden after it: " .. (#gone == 0 and "none" or table.concat(gone, ", ")))
			r:Verdict(ours == 0, ("no blocked call of Cinematic's (%d)"):format(ours))
			r:Log(("blocked calls named %s: %d (a number, not a verdict: B66's player had 499 in ~50 s)"):format(ADDON, byAddon[ADDON] or 0))
			r:Shot("the bars after the fight")
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.barsFightSolo then return r:Log("the addon list wasn't changed by this test") end
			CinematicDB.barsFightSolo = nil
			ns.SoloAddons("off", true)
			-- (No reload of its own: the queue's Reload at the end saves the
			-- result and loads your list, as the clash test.)
			r:Log("addon list put back: your addons load at the next reload (the queue's Reload)")
		end },
	},
})

-- /cine debug whytest [steps, by number or name]: one run checking the Why window (/cine why)
-- against the real game, a kit test (Dev/TestKit.lua): each step says what
-- to do, a GET READY countdown, then RECORDING. Each step opens the window at
-- the tab it checks, logs what that tab's rows say whenever they change,
-- takes screenshots, and ends with its own verdict (a SKIP when it can't
-- tell). Steps: 1 tabs: every tab in turn, 2 hearth: a Hearthstone (Teleport
-- Vision and the cameras), 3 target: a target (the Target row), 4 card: a
-- Zone card (Cards and Recent), 5 sit: sitting still (the standing-still
-- timer and the triggers), 6 map: the world map (what pauses the timer), 7
-- recent: the Recent tab, 8 fold: the Player frame row opened and closed on
-- each filter (its parts only while open), 9 rest: the Interface tab standing
-- still (no row "can't tell"), 10 upgrades: the report's likely cause, the
-- picture and the red box, a hidden row's open line, Always show on and off, the
-- search by what players call a row, the short report (Tools/why-upgrades/
-- plan.md). Numbers after it run just those
-- steps (the kit's); names ("tabs card") too: the steps not named leave
-- themselves out. Into CinematicDB.whytestTestLog. Dev copy only.
--
-- /cine debug whysecret: below, its own kit test.
local _, ns = ...

local READY = 4 -- seconds to read a step before it records
local run -- this step's: { r, stepAt }

local function Log(text) if run then run.r:Log(text) end end
local function Bare(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
-- A row of a tab by its key, or nil.
local function Find(tab, key)
	local ok, found = pcall(ns.WhyGather, tab)
	if not ok then return nil, found end
	for _, item in ipairs(found) do
		if item.key == key then return item end
	end
end
local function Line(item)
	if not item then return "missing" end
	return ("[%s%s] %s: %s"):format(item.status, item.label and ("/" .. Bare(item.label)) or "", Bare(item.title),
		item.main and Bare(item.main.text) or "-")
end
-- Every top row of a tab, one log line each (parts left out).
local function Snapshot(tab)
	local ok, found = pcall(ns.WhyGather, tab)
	if not ok then
		Log(("tab %s: ERROR %s"):format(tab, tostring(found)))
		return nil
	end
	local count = 0
	for _, item in ipairs(found) do
		if not item.parent then
			count = count + 1
			Log(("  %s | %s"):format(tab, Line(item)))
		end
	end
	Log(("tab %s: %d rows"):format(tab, count))
	return count
end
-- A screenshot: queued, the step's loop takes it (the kit's paced shot).
local function Shot(what)
	if run then run.shots[#run.shots + 1] = what end
end
-- The row's line, logged whenever it changes.
local function Watch(s, name, item)
	local line = Line(item)
	s.lines = s.lines or {}
	if s.lines[name] ~= line then
		s.lines[name] = line
		Log(("%.1fs %s: %s"):format(GetTime() - run.stepAt, name, line))
	end
end
local function MomentSince(key)
	local moment = ns.WhyLastMoment and ns.WhyLastMoment(key)
	return moment and moment.at >= run.stepAt - READY and moment or nil
end

-- The window's lines as drawn (UI/WhyList.lua): a name running into its answer, a line or an open part
-- out of the list's width, or two lines over each other, in words; nil if they all fit.
local function LineFit()
	local view = ns.WhyWindowView()
	if not view then return "no Why window" end
	local bad, shown = {}, {}
	local left, right = view.list:GetLeft() or 0, view.list:GetRight() or 0
	for _, line in ipairs(view.lines) do
		if line:IsShown() then
			shown[#shown + 1] = line
			local name = tostring(line.name:GetText())
			if (line.name:GetRight() or 0) > (line.value:GetLeft() or 0) + 0.5 then bad[#bad + 1] = name .. " runs into its answer" end
			if (line:GetLeft() or 0) < left - 0.5 or (line:GetRight() or 0) > right + 0.5 then bad[#bad + 1] = name .. " is out of the list" end
		end
	end
	for _, detail in ipairs(view.details) do
		if detail:IsShown() then shown[#shown + 1] = detail end
	end
	table.sort(shown, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
	for i = 2, #shown do
		if (shown[i]:GetTop() or 0) > (shown[i - 1]:GetBottom() or 0) + 0.5 then bad[#bad + 1] = ("line %d is over the one above"):format(i) end
	end
	if #shown < 5 then bad[#bad + 1] = ("%d lines"):format(#shown) end
	return #bad > 0 and table.concat(bad, "; ") or nil
end
-- The two lists against the count over them: every line on its list's side, and Showing over Hidden.
local function ListFit()
	local view = ns.WhyWindowView()
	local up, down, wrong, last = 0, 0, {}, nil
	for _, line in ipairs(view.lines) do
		if line:IsShown() and line.inSide then
			local item = line.key and not line.parentKey and view.byKey[line.key]
			if line.inSide == "up" then up = up + 1 else down = down + 1 end
			if last == "down" and line.inSide == "up" then wrong[#wrong + 1] = "Showing under Hidden" end
			last = line.inSide
			local isUp = item and (item.status == "shown" or item.status == "partly" or item.status == "game")
			if item and item.key ~= view.openTop and isUp ~= (line.inSide == "up") then wrong[#wrong + 1] = item.key .. " is " .. tostring(item.status) end
		end
	end
	return ("%s; %d lines showing, %d hidden%s"):format(Bare(view.sayBig:GetText()), up, down,
		#wrong > 0 and ", wrong: " .. table.concat(wrong, "; ") or ""), #wrong == 0 and up + down >= 5
end

-- Frames under the window that pass a test (the chips, rows and buttons are the
-- panel's own, found by what they hold).
local function Under(frame, test, out)
	out = out or {}
	for _, child in ipairs({ frame:GetChildren() }) do
		local ok, hit = pcall(test, child)
		if ok and hit then out[#out + 1] = child end
		Under(child, test, out)
	end
	return out
end
-- (The Always show status probe, 2026-12-16: ns.WhyNote wrapped from the click on, to log what the frames pass
-- decided for that row (target, row, what it follows, the frame's alpha) in each note; put back at once after.)
local probe -- { real, entry, t0, n }
local function ProbeOff()
	if probe then
		ns.WhyNote = probe.real
		probe = nil
	end
end
local function ProbeOn(entry, t, key)
	ProbeOff()
	local real = ns.WhyNote
	probe = { real = real, n = 0 }
	ns.WhyNote = function(e, target, row, cinematic, hovered, triggered, tracking, listShown, fightingShown,
			chatShowing, typingShown, deathFade, deathKept, immersive, follows, ...)
		if probe and (e == entry or row == key) and probe.n < 60 then
			probe.n = probe.n + 1
			Log(("  probe %.1fs [%s%s]: target %s, row %s,follows %s, followsUp %s, alpha %s, cinematic %s, hovered %s, triggered %s, fightingShown %s"):format(
				t(), tostring(e.name), e == entry and ", picked" or "", tostring(target), tostring(row), tostring(follows),
				tostring(follows and (hovered[follows] or triggered[follows]) or false),
				tostring(e.alpha), tostring(cinematic), tostring(hovered[row]), tostring(triggered[row]),
				tostring(fightingShown)))
		end
		return real(e, target, row, cinematic, hovered, triggered, tracking, listShown, fightingShown,
			chatShowing, typingShown, deathFade, deathKept, immersive, follows, ...)
	end
end
local undoKey -- (the row Always show was switched on for, till it's off again)
local bgTemp -- (the row ticked on BGs & arenas for the Comes back read: { key, had }, put back)
local function ReportLines(text)
	local n = 0
	for _ in tostring(text or ""):gmatch("[^\n]+") do n = n + 1 end
	return n
end

local STEPS = {
	{ name = "tabs", say = "Just watch: the window opens on each of its groups in turn.", length = 17,
		prep = function() ns.WhyWindowTab("interface") end,
		tick = function(s, t)
			local tabs = { "interface", "cameras", "cards", "visions", "atmosphere", "addons", "recent" }
			local at = math.min(#tabs, math.floor(t / 2.2) + 1)
			if s.at ~= at then
				s.at = at
				ns.WhyWindowTab(tabs[at])
				s.counts = s.counts or {}
				s.counts[tabs[at]] = Snapshot(tabs[at]) or "ERROR"
				Shot("1 tab " .. tabs[at])
				s.fit = s.fit or LineFit()
			end
		end,
		verdict = function(s)
			local out, bad = {}, s.fit ~= nil
			out[1] = "lines fit: " .. (s.fit or "yes")
			for _, tab in ipairs({ "interface", "cameras", "cards", "visions", "atmosphere", "addons", "recent" }) do
				local count = s.counts and s.counts[tab]
				out[#out + 1] = ("%s %s"):format(tab, tostring(count or "not reached"))
				if count == "ERROR" or count == nil or (count == 0 and (tab == "interface" or tab == "cameras"
					or tab == "cards" or tab == "visions" or tab == "atmosphere")) then bad = true end
			end
			return not bad, table.concat(out, ", ")
		end },
	{ name = "hearth", say = "Cast your Hearthstone. After about 3 seconds, move to cancel it.", length = 20,
		prep = function() ns.WhyWindowTab("visions", "page:Teleport Vision") end,
		tick = function(s, t)
			local casting = ns.Flag(UnitCastingInfo("player")) and true or false
			if casting and not s.cast then
				s.cast = t
				Log("cast seen: " .. tostring(UnitCastingInfo("player")))
			end
			if s.cast and not s.castShot and t - s.cast >= 1.5 then
				s.castShot = true
				Shot("2 hearth casting")
			end
			if ns.TeleportVisionShown and ns.TeleportVisionShown() then s.portal = true end
			local row = Find("visions", "page:Teleport Vision")
			Watch(s, "Teleport Vision row", row)
			if row and row.status == "on" then s.on = true end
			Watch(s, "Camera now", Find("cameras", "cam:now"))
		end,
		verdict = function(s)
			local db = ns.db
			local context = ("page %s, portal shown %s, row on now %s, on Recent %s"):format(
				tostring(db.teleportVision), tostring(s.portal or false), tostring(s.on or false),
				tostring(MomentSince("page:Teleport Vision") ~= nil))
			if not s.cast then return nil, "no cast seen. " .. context end
			if s.on and MomentSince("page:Teleport Vision") then return true, context end
			if not s.portal then return false, "the portal never showed (page off, or its scene not playing). " .. context end
			return false, context
		end },
	{ name = "target", say = "Target anything near you, a creature or a player, and keep it targeted.", length = 15,
		prep = function() ns.WhyWindowTab("interface", "target") end,
		tick = function(s)
			local row = Find("interface", "target")
			Watch(s, "Target row", row)
			if ns.Flag(UnitExists("target")) then
				if not s.with then Shot("3 target") end
				s.with = row
			else
				s.without = row
			end
		end,
		verdict = function(s)
			local out = ("without a target %s; with one %s"):format(Line(s.without), Line(s.with))
			if not s.with then return nil, "nothing was targeted. " .. out end
			if s.with.status == "idle" then return false, "still not on screen with a target. " .. out end
			if s.without and s.without.main and Bare(s.without.main.text) ~= ns.L["No target"] then
				return false, "with no target it didn't say No target. " .. out
			end
			return true, out
		end },
	{ name = "card", say = "Just watch: a Zone card plays on its own.", length = 12,
		prep = function()
			ns.WhyWindowTab("cards", "card:now")
		end,
		tick = function(s, t)
			-- (Visions left out, Modules.lua: no cards to fire; the Cards tab's
			-- one row says so, the verdict checks it.)
			if not ns.ModuleLoaded("visions") then
				if not s.fired then s.fired = true; Shot("4 card no visions") end
				return
			end
			if not s.fired then
				s.fired = true
				local ok, shows = pcall(ns.Cards.Fire, "zone", ns.CardSample("zone"))
				Log(("fired the Zone card: %s %s"):format(tostring(ok), tostring(shows)))
				Shot("4 card")
			end
			Watch(s, "Card now", Find("cards", "card:now"))
			Watch(s, "Zone row", Find("cards", "card:zone"))
			if t > 3 and not s.shotRecent then
				s.shotRecent = true
				ns.WhyWindowTab("recent")
				Shot("4 card recent")
			end
		end,
		verdict = function()
			if not ns.ModuleLoaded("visions") then
				local row = Find("cards", "cards:loaded")
				if not row then return false, "Visions not loaded and the Cards tab doesn't say so" end
				return nil, "Visions not loaded: no card to fire. Cards tab: " .. Line(row)
			end
			local moment = MomentSince("card:zone")
			if not moment then return false, "nothing on Recent for the Zone card" end
			return true, ("Recent: %s, %s"):format(moment.outcome, tostring(moment.text))
		end },
	{ name = "sit", say = "Type /sit and stay still. Don't move or turn until this step ends.", length = 24,
		prep = function() ns.WhyWindowTab("cameras", "cam:now") end,
		tick = function(s, t)
			local still = Find("cameras", "cam:still")
			Watch(s, "Timer row", still)
			Watch(s, "Camera now", Find("cameras", "cam:now"))
			if still and (still.status == "ready" or still.status == "on") then s.ran = true end
			local seen = ns.triggerPickSeen
			if seen and GetTime() - seen.at < 1 and seen.n > 0 then
				local keys = {}
				for i = 1, seen.n do keys[#keys + 1] = tostring(seen[i].key) end
				local list = table.concat(keys, ", ")
				if s.triggers ~= list then
					s.triggers = list
					Log(("%.1fs triggers on: %s (won: %s)"):format(t, list, tostring(seen.won)))
				end
			end
			if t > 12 and not s.shot then
				s.shot = true
				Shot("5 sit")
			end
		end,
		verdict = function(s)
			local out = ("timer ran %s, triggers seen: %s"):format(tostring(s.ran or false), tostring(s.triggers or "none"))
			if not s.ran then return false, out end
			if not s.triggers then return false, "the timer ran, but no trigger list was ever seen. " .. out end
			return true, out
		end },
	{ name = "map", say = "Open your world map (M) for a few seconds, then close it.", length = 16,
		prep = function() ns.WhyWindowTab("cameras", "cam:still") end,
		tick = function(s)
			local still = Find("cameras", "cam:still")
			Watch(s, "Timer row", still)
			local map = _G.WorldMapFrame
			if map and ns.Flag(map:IsShown()) then
				if not s.map then Shot("6 map") end
				s.map = true
				if ns.stillPausedBy == "window" and still and still.status == "held" then s.paused = true end
				if ns.stillPausedBy ~= s.why then
					s.why = ns.stillPausedBy
					Log("paused by: " .. tostring(ns.stillPausedBy))
				end
			end
		end,
		verdict = function(s)
			if ns.db.pauseCamsInWindows == false then return nil, "Pause in windows is off (Scenes page)" end
			if not s.map then return nil, "the map was never opened" end
			if s.paused then return true, "paused by the window, and the row said so" end
			return false, "the map was open but the row never said paused: paused by " .. tostring(s.why)
		end },
	{ name = "recent", say = "Just watch: the Recent tab.", length = 8,
		prep = function() ns.WhyWindowTab("recent") end,
		tick = function(s)
			if not s.done then
				s.done = true
				s.count = Snapshot("recent")
				Shot("7 recent")
			end
		end,
		verdict = function(s)
			if not s.count or s.count == 0 then return false, "Recent was empty" end
			return true, ("%d lines on Recent"):format(s.count)
		end },
	-- (A frame's parts on the Showing and Hidden filters: listed only while the
	-- frame is open, so it can be closed; they used to be listed always.)
	{ name = "fold", say = "Just watch: the Player frame row opened and closed on each filter.", length = 18,
		prep = function() ns.WhyWindowTab("interface") end,
		tick = function(s, t)
			local filters = { "all", "shown", "hidden" }
			-- (Each after the one before it, its shot taken: by the clock alone a slow shot skipped one, qfdda.)
			local at = (s.at or 0) + 1
			if at > #filters * 2 or t - (s.stepT or -9) < 1.2 then return end
			s.at, s.stepT = at, t
			local filter, open = filters[math.ceil(at / 2)], at % 2 == 0 and "player" or nil
			ns.WhyWindowTab("interface", open, filter)
			local ok, found = pcall(ns.WhyGatherView, "interface", filter, "", open)
			-- (Every other frame stays closed: none of their parts may be listed.)
			local listed, top, others, withParts, names = 0, false, 0, 0, {}
			for _, item in ipairs(ok and found or {}) do
				if item.key == "player" then top = true end
				if not item.parent and item.parts and #item.parts > 0 then withParts = withParts + 1 end
				if item.parent and item.parent.key == "player" then
					listed = listed + 1
				elseif item.parent then
					others = others + 1
					names[item.parent.title] = true
				end
			end
			local leaked = {}
			for name in pairs(names) do leaked[#leaked + 1] = name end
			s.out = s.out or {}
			s.out[#s.out + 1] = { filter = filter, open = open ~= nil, top = top, listed = listed, others = others,
				err = not ok and tostring(found) or nil }
			Log(("%s %s: player row %s, %d parts listed; %d other frames with parts, %d of their parts listed%s%s")
				:format(filter, open and "open" or "closed", top and "listed" or "not listed", listed, withParts, others,
				#leaked > 0 and (" (" .. table.concat(leaked, ", ") .. ")") or "",
				ok and "" or (" ERROR " .. tostring(found))))
			Shot(("8 fold %s %s"):format(filter, open and "open" or "closed"))
		end,
		verdict = function(s)
			local bad, out, openSeen = false, {}, false
			for _, r in ipairs(s.out or {}) do
				out[#out + 1] = ("%s %s: %d (others %d)"):format(r.filter, r.open and "open" or "closed", r.listed, r.others)
				if r.err or (not r.open and r.listed > 0) or r.others > 0 then bad = true end
				if r.open and r.top and r.listed > 0 then openSeen = true end
			end
			if #out < 6 then return false, "not every filter reached: " .. table.concat(out, ", ") end
			if not openSeen then bad = true end
			return not bad, table.concat(out, ", ")
		end },
	-- (Standing still in CineMode, the frames pass 5 s apart: every row said
	-- CAN'T TELL "isn't fading frames (off or paused)", a report 2026-12-06 on
	-- the Experience bar. Now Explain asks for a pass: after 1.5 s no row may
	-- say so, the Experience bar row logged for its reason.)
	{ name = "rest", say = "Just watch: the Interface tab while you stand still.", length = 10,
		prep = function() ns.WhyWindowTab("interface", "xp") end,
		tick = function(s, t)
			Watch(s, "Experience bar row", Find("interface", "xp"))
			Watch(s, "Gamepad experience bar row", Find("interface", "gamepadxp"))
			if t < 1.5 then return end
			local ok, found = pcall(ns.WhyGather, "interface")
			if not ok then
				s.err = tostring(found)
				return
			end
			local L = ns.L
			local stale, checking = L["Cinematic isn't fading frames right now (it's off or paused)"], L["Checking..."]
			s.reads = (s.reads or 0) + 1
			for _, item in ipairs(found) do
				local main = item.main and Bare(item.main.text)
				if not item.parent and (main == stale or main == checking) then
					s.bad = (s.bad or 0) + 1
					s.badRows = s.badRows or {}
					if not s.badRows[item.key] then
						s.badRows[item.key] = true
						Log(("%.1fs can't tell: %s"):format(t, Line(item)))
					end
				end
			end
			if t > 5 and not s.shot then
				s.shot = true
				Shot("9 rest interface")
			end
		end,
		verdict = function(s)
			if s.err then return false, "WhyGather error: " .. s.err end
			if not s.reads then return false, "the tab was never read" end
			local rested = ns.framesRested and " (the frames resting: no row able to fade one)" or ""
			return (s.bad or 0) == 0, ("%d reads after 1.5 s, %d rows saying can't tell%s"):format(s.reads, s.bad or 0,
				rested)
		end },
	-- (The upgrades of 2026-12-16, Tools/why-upgrades/plan.md. A refused call is
	-- noted on the Player frame so the Problems chip is there for the fit check.
	-- Show it ticks a hidden row's Always for a second, Undo puts it back, and
	-- finish() does if the run is cut off between.)
	{ name = "upgrades", say = "Just watch: the Why window shows its two lists, Always show on and off, and a search.", length = 26,
		prep = function() ns.WhyWindowTab("interface") end,
		tick = function(s, t)
			s.res = s.res or {}
			local window = _G.CinematicWhyWindow
			if t >= 0 and not s.marked then
				s.marked = true
				for _ = 1, 3 do ns.NoteBlocked("CinematicWhyTest", "PlayerFrame:Show()") end
				ns.WhyWindowTab("interface")
				Log("noted 3 refused calls on the Player frame (marks stay till /reload)")
			end
			if t >= 1.5 and not s.top then
				s.top = true
				local verdict = ns.WhyVerdict and ns.WhyVerdict()
				Log("top line: " .. tostring(verdict))
				s.res.top = verdict ~= nil and verdict ~= "" and verdict ~= "?"
				local fit, ok = ListFit()
				Log("lists: " .. fit)
				s.res.lists = ok and true or false
				local fight = ns.WhyWindowView().fightList[1]
				Log("red box: " .. tostring(fight and fight.key) .. " by " .. tostring(fight and fight.who))
				s.res.fight = fight ~= nil and fight.key == "player"
				Shot("10 upgrades lists and red box")
			end
			if t >= 6 and not s.back then
				s.back = true
				local view = ns.WhyWindowView()
				local detail, words = view.detail, {}
				for _, line in ipairs(detail.lines or {}) do
					if line:IsShown() then words[#words + 1] = ("%s %s"):format(line.state, Bare(line.text:GetText())) end
				end
				local want = ns.ShowRow.WORD_NAMES.bg
				local fit = LineFit()
				Log(("%s opened: %s; lines fit: %s"):format(tostring(s.key), table.concat(words, " | "), fit or "yes"))
				if s.key then
					s.res.back = detail.item ~= nil and detail.item.key == s.key and fit == nil
						and table.concat(words, "|"):find("off " .. want, 1, true) ~= nil
				end
				Shot("10 upgrades open line")
			end
			if t >= 5 and not s.pick then
				s.pick = true
				local ok, found = pcall(ns.WhyGather, "interface")
				for _, item in ipairs(ok and found or {}) do
					-- (On screen: a frame the game isn't showing, a Pet frame with no pet, reads NOT ON SCREEN, which can't show a lag.)
					if not s.key and item.status == "hidden" and item.entry and not item.parent
						and item.entry.frame and item.entry.frame.IsShown and item.entry.frame:IsShown()
						and ns.CanShowRowAlways and ns.CanShowRowAlways(item.key) then
						s.key, s.title, s.entry = item.key, Bare(item.title), item.entry
					end
				end
				if s.key then
					s.was = ns.IsCineShowOn(s.key)
					bgTemp = { key = s.key, had = ns.db.bgShow[s.key] }
					ns.db.bgShow[s.key] = true -- (ticked, and not where you are: a "Comes back" to read)
					Log(("Show it on: %s (%s), Always was %s"):format(s.title, s.key, tostring(s.was)))
					ns.WhyWindowTab("interface", s.key)
				else
					Log("Show it: no hidden row it can tick (not tried)")
				end
			end
			if s.key and t >= 7.5 and not s.clicked then
				local detail = ns.WhyWindowView().detail
				s.clicked = true
				if detail.switch and detail.switch:IsShown() then
					local at = GetTime()
					ProbeOn(s.entry, function() return GetTime() - at end, s.key)
					Log(("probe on %s: frame shown %s, alpha %s, fallback row %s"):format(tostring(s.key),
						tostring(s.entry.frame and s.entry.frame:IsShown()), tostring(s.entry.alpha),
						tostring(ns.ROW_FALLBACK and ns.ROW_FALLBACK[s.key])))
					undoKey = s.key
					detail.switch:Click()
					Log("clicked Always show")
				else
					s.res.show = false
					Log("no Always show switch on the open row")
					s.done = true
				end
			end
			if s.clicked and not s.done and t >= 9 and not s.checked then
				s.checked = true
				local on = ns.IsCineShowOn(s.key)
				local okRow, rows = pcall(ns.WhyGather, "interface")
				local status
				for _, item in ipairs(okRow and rows or {}) do
					if item.key == s.key then
						status = item.status
						Log(("  the list's entry for the row: %s, the picked one %s, on screen %s"):format(tostring(item.entry and item.entry.name),
							tostring(item.entry == s.entry), tostring(item.entry and item.entry.frame and item.entry.frame:IsShown())))
					end
				end
				Log(("after the click: Always %s, the row %s 1.5 s later"):format(tostring(on), tostring(status)))
				-- (Not still HIDDEN with Always ticked: the row's status lagged the click by seconds, qdadd's shot.)
				s.res.status = status == "shown" or status == "partly" or status == "game"
				s.res.show = on == true
				Shot("10 upgrades always show on")
			end
			if s.checked and t >= 10.5 and not s.undone then
				s.undone = true
				ProbeOff()
				if bgTemp then
					ns.db.bgShow[bgTemp.key] = bgTemp.had
					bgTemp = nil
				end
				ns.WhyWindowView().detail.switch:Click()
				undoKey = nil
				local back = ns.IsCineShowOn(s.key)
				Log(("switched off again: Always %s (was %s)"):format(tostring(back), tostring(s.was)))
				s.res.undo = back == s.was
			end
			if t >= 12 and not s.search then
				s.search = true
				ns.WhyWindowTab("interface")
				local box = Under(window, function(c) return c:GetObjectType() == "EditBox" end)[1]
				if box then
					box:SetText("health bar")
					local ok, found = pcall(ns.WhyGatherView, "interface", "all", "health bar")
					local keys = {}
					for _, item in ipairs(ok and found or {}) do
						if not item.parent then keys[#keys + 1] = tostring(item.key) end
					end
					Log(("search \"health bar\": %d rows (%s)"):format(#keys, table.concat(keys, ", ")))
					s.res.search = #keys >= 1
					s.box = box
					Shot("10 upgrades search health bar")
				else
					Log("no search box found")
				end
			end
			if t >= 14 and s.box and not s.cleared then
				s.cleared = true
				s.box:SetText("")
			end
			if t >= 15 and not s.report then
				s.report = true
				local okShort, short = pcall(ns.WhyReportText.Short, nil)
				local okFull, full = pcall(ns.WhyReportText.Full)
				if okShort and okFull then
					local a, b = ReportLines(short), ReportLines(full)
					Log(("reports: short %d lines, full %d lines"):format(a, b))
					for line in short:gmatch("[^\n]+") do Log("  | " .. Bare(line):sub(1, 150)) end
					s.res.report = a < b / 3
				else
					Log(("report: %s / %s"):format(tostring(short):sub(1, 200), tostring(full):sub(1, 200)))
					s.res.report = false
				end
				-- (And its panel once, for a look.)
				ns.whyRows.CopyReport(nil)
				Shot("10 upgrades short report")
			end
			if t >= 21 and not s.hid then
				s.hid = true
				ns.HideWhyReport()
			end
		end,
		verdict = function(s)
			local bad, good, out = {}, 0, {}
			for _, name in ipairs({ "top", "lists", "fight", "back", "show", "status", "undo", "search", "report" }) do
				local v = s.res and s.res[name]
				out[#out + 1] = ("%s %s"):format(name, v == nil and "not tried" or tostring(v))
				if v == false then bad[#bad + 1] = name elseif v then good = good + 1 end
			end
			if #bad > 0 then return false, "failed: " .. table.concat(bad, ", ") .. ". " .. table.concat(out, ", ") end
			if good < 5 then return nil, "too little tried. " .. table.concat(out, ", ") end
			return true, table.concat(out, ", ")
		end },
}

-- (Just watch: nothing for you to do in these.)
local WATCH = { tabs = true, card = true, recent = true, fold = true, rest = true, upgrades = true }

-- Named in the words typed ("tabs card"): only those; none named: all.
local function Named(r, name)
	local any, hit = false, false
	for word in tostring(r.arg or ""):gmatch("%a+") do
		for _, step in ipairs(STEPS) do
			if step.name == word:lower() then
				any = true
				if step.name == name then hit = true end
			end
		end
	end
	return not any or hit
end

-- A step: its prep, GET READY, then RECORDING with its tick every quarter
-- second (its shots taken between), then its verdict.
local function KitStep(step)
	return { key = step.name, title = step.say, run = function(r)
		if not Named(r, step.name) then return r:Log("left out: not named in the words typed") end
		local s = {}
		run = { r = r, stepAt = GetTime() + READY, shots = {} }
		local ok, err = pcall(step.prep)
		if not ok then Log("prep error: " .. tostring(err)) end
		local watch = WATCH[step.name]
		r:Prompt(step.say, "GET READY", READY, nil, watch)
		r:Sleep(READY)
		r:Prompt(step.say, "RECORDING", step.length, nil, watch)
		while true do
			local t = GetTime() - run.stepAt
			local okTick, errTick = pcall(step.tick, s, t)
			if not okTick then Log("tick error: " .. tostring(errTick)) end
			while #run.shots > 0 do r:Shot(table.remove(run.shots, 1)) end
			if t >= step.length then break end
			r:Sleep(0.25)
		end
		local okVerdict, pass, text = pcall(step.verdict, s)
		if not okVerdict then pass, text = false, "verdict error: " .. tostring(pass) end
		if pass == nil then r:Skip(tostring(text)) else r:Verdict(pass, tostring(text)) end
		run = nil
	end }
end

local kitSteps = {}
for i, step in ipairs(STEPS) do kitSteps[i] = KitStep(step) end

ns.TestKit.Define({
	name = "whytest",
	key = "whytestTest",
	title = "Why window",
	about = "the Why window's tabs against the game: tabs, hearth, target, card, sit, map, recent, fold, rest, upgrades (names pick steps)",
	needs = "Out of a fight, a Hearthstone, something to target, somewhere to /sit",
	cineMode = true, -- (as you play: the cameras and the timer are what it checks)
	gamepad = false,
	settings = { "teleportVision", "cards", "cameraModes", "pauseCamsInWindows" },
	files = { "UI/Why.lua", "UI/WhyPanel.lua", "UI/WhyList.lua" },
	context = function()
		return ("Why page %s"):format(tostring(ns.WhyPageOn and ns.WhyPageOn()))
	end,
	finish = function()
		-- (A run cut off between Always show its undo: switched off again, so Always is as it was.)
		local window = _G.CinematicWhyWindow
		ProbeOff()
		if window and window:IsShown() then
			if undoKey then ns.WhySetAlways(undoKey) end
		end
		undoKey = nil
		if bgTemp then
			ns.db.bgShow[bgTemp.key] = bgTemp.had
			bgTemp = nil
		end
		run = nil
		ns.HideWhyReport()
		if _G.CinematicWhyWindow then _G.CinematicWhyWindow:Hide() end
	end,
	steps = kitSteps,
})

-- /cine debug whysecret: one run checking Why on a frame the game shows by
-- your health (a player's report 2026-11-19: the player frame up while Why
-- said HIDDEN). In CineMode (the curve only runs there; back as it was
-- after), with the player frame's Health row as the report had it (the
-- defaults; yours back after, the kit's undo). A kit test, two steps:
--   1 now:   no curve yet, no opacity line (PASS/FAIL).
--   2 curve: get hit, end the fight and stand still (health secret out of a
--            fight on Forever, under full); once the game's curve sets its
--            opacity (entry.manaSecret), Why must say set by the game with
--            its "sets its opacity" line, not HIDDEN (screenshot). Up to 120
--            sec (a FAIL after).
-- Into CinematicDB.whySecretTestLog. Dev copy only.
local function PlayerEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == "PlayerFrame" then return entry end
	end
end
local function Reasons(out)
	local lines, opacity = {}, false
	for _, reason in ipairs(out) do
		lines[#lines + 1] = ("[%s] %s"):format(reason.state, Bare(reason.text))
		if tostring(reason.text):find("sets its opacity", 1, true) then opacity = true end
	end
	return table.concat(lines, " | "), opacity
end
local function Health()
	local ok, value = pcall(function()
		local h, m = UnitHealth("player"), UnitHealthMax("player")
		if issecretvalue and (issecretvalue(h) or issecretvalue(m)) then return "secret" end
		return ("%d/%d"):format(h, m)
	end)
	return ok and value or "error"
end
local function SecretText(spec)
	if not spec then return "none" end
	return ("%s share %.3f"):format(spec.health and "health" or ("power " .. tostring(spec.powerType)), spec.share or -1)
end
-- The player frame's Health row as the report had it (the defaults: Always in
-- fights, Not full after one, under 95% out of one), for the run; yours back
-- after (and at the next login after a /reload mid-run): the kit's undo.
local SECRET_KEYS = { personalResources = true, prHealthPlayer = 1, prHealthPlayerCalm = 0.99,
	prHealthPlayerAlways = 0.95, prHealthPlayerLinkCalm = false, prHealthPlayerLinkAlways = false }
local SECRET_LIST = {}
for key in pairs(SECRET_KEYS) do SECRET_LIST[#SECRET_LIST + 1] = key end
table.sort(SECRET_LIST)

-- Why asked about the player frame, its answer waited for.
local function AskWhy(r, entry)
	local got
	ns.WhyLater(entry, function(ok, status, out) got = { ok, status, out or {} } end)
	r:WaitFor(nil, { check = function() return got end })
	return got[1], got[2], got[3]
end

local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end

local secretEntry

ns.TestKit.Define({
	name = "whysecret",
	key = "whySecretTest",
	title = "Why on a health-shown frame",
	about = "Why on a frame the game shows by your health: set by the game with its opacity line, not HIDDEN",
	needs = "Out of a fight, a mob to fight that hits you (then stand still, don't eat or bandage)",
	cineMode = true, -- (the curve only runs in CineMode: the test turns it on)
	settings = SECRET_LIST,
	files = { "UI/Why.lua", "Frames.lua" },
	putBack = function(extra)
		if extra and extra.cineWasOff == true and CineOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
			return "CineMode off again"
		end
		return "CineMode as it was"
	end,
	steps = {
		{ key = "now", title = "now, out of a fight: no curve yet", run = function(r)
			secretEntry = PlayerEntry()
			if not secretEntry then return r:Skip("no player frame managed") end
			local cineWasOff = not CineOn()
			r:Keep("cineWasOff", cineWasOff)
			if cineWasOff and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
			local yours = {}
			for _, key in ipairs(SECRET_LIST) do
				yours[#yours + 1] = key .. "=" .. tostring(ns.db[key])
				r:Set(key, SECRET_KEYS[key])
			end
			r:Log("yours (back after): " .. table.concat(yours, ", "))
			r:Log(("start %s | Cinematic %s, game %s | CineMode was %s | in combat %s, health %s, dead %s")
				:format(date("%Y-%m-%d %H:%M:%S"), ns.Version and ns.Version() or "?", tostring(select(4, GetBuildInfo())),
				cineWasOff and "off" or "on", tostring(InCombatLockdown()), Health(),
				tostring(ns.Flag(UnitIsDeadOrGhost("player")))))
			r:Sleep(1.5)
			local spec = secretEntry.manaSecret
			local ok, status, out = AskWhy(r, secretEntry)
			local text, opacity = Reasons(out)
			r:Log(("0 now: curve %s, why %s: %s"):format(SecretText(spec), tostring(status), text))
			if not ok then
				r:Fail("why works: " .. tostring(status))
			elseif spec then
				r:Verdict(status == "game" and opacity, ("curve already on: says set by the game + opacity line (status %s, line %s)")
					:format(tostring(status), tostring(opacity)))
			else
				r:Verdict(not opacity, ("no curve: no opacity line (status %s)"):format(tostring(status)))
			end
		end },
		{ key = "curve", title = "the game's curve on after a fight", run = function(r)
			local entry = secretEntry or PlayerEntry()
			if not entry then return r:Skip("no player frame managed") end
			local started, logged = GetTime(), -1
			local spec = r:WaitFor("Attack a mob and let it hit you a few times, then finish the fight and stand still."
				.. " Don't eat or bandage.", { seconds = 120, check = function()
					local waited = GetTime() - started
					local spec = entry.manaSecret
					if math.floor(waited / 5) ~= logged then
						logged = math.floor(waited / 5)
						r:Log(("1 waiting %.0f s: combat %s, health %s, curve %s, frame shown %s"):format(waited,
							tostring(InCombatLockdown()), Health(), SecretText(spec), tostring(ns.Flag(entry.frame:IsVisible()))))
					end
					if spec then return spec end
					if waited > 120 then return "none" end
				end })
			if spec == "none" then
				return r:Fail("curve seen: no game-set opacity in 120 sec (health readable, or full after the fight, "
					.. "or never under the share): " .. Health())
			end
			r:Shot("whysecret 1 curve on")
			local ok, status, out = AskWhy(r, entry)
			local text, opacity = Reasons(out)
			r:Log(("1 curve on: curve %s, health %s, why %s: %s"):format(SecretText(entry.manaSecret), Health(),
				tostring(status), text))
			r:Verdict(ok and status == "game" and opacity, ("game-set frame says set by the game, not HIDDEN (status %s,"
				.. " opacity line %s)"):format(tostring(status), tostring(opacity)))
		end },
	},
})

-- /cine debug whylinks: where the links of the Inspect card and the Why window land in the real menu
-- (B203: Open settings opened Interface > General, not the frame's own row). Nothing to do: for a row of
-- each kind it puts the card up on the frame, clicks Open settings, and checks the menu shows the row's
-- page with the row itself on screen (a screenshot of each card and landing); then the same from a card's
-- line and from the window's button. Offline, every row: Tools/offline/whylinksmatrix.lua.
local LINK_ROWS = { "player", "minimap", "chat", "mainbar", "buffs", "quests" }

-- Whether a control is on screen, whole in every list it scrolls in.
local function InSight(frame)
	if not (frame and frame:IsVisible()) then return false, "not shown" end
	local top, bottom = frame:GetTop(), frame:GetBottom()
	local object = frame:GetParent()
	while object and top and bottom do
		if object:GetObjectType() == "ScrollFrame" and object:GetTop() and object:GetBottom()
			and (top > object:GetTop() + 6 or bottom < object:GetBottom() - 6) then
			return false, "scrolled out of sight"
		end
		object = object:GetParent()
	end
	return true, "in sight"
end

local function EntryOfRow(key)
	local _, first = ns.why.RowEntries()
	return first[key] and first[key].entry
end

-- Clicks a link and checks it ends at a row.
local function Landing(r, what, key, click)
	local asked = GetTime()
	click()
	r:Sleep(0.3)
	for _ = 1, 47 do
		if (ns.findSettledAt or 0) >= asked then break end
		r:Sleep(0.1)
	end
	r:Sleep(0.3)
	local found = ns.FindEntryOf("row:" .. key)
	local want = found and found.page and found.page.key
	local shown = ns.ShownOptionsPage()
	local ok, why = InSight(found and found.edges and found.edges.top)
	r:Verdict(want ~= nil and shown == want and ok, ("%s, %s: the menu shows %s (want %s), its row %s"):format(what, key,
		tostring(shown), tostring(want), why))
	r:Shot("whylinks " .. what .. " " .. key, { behind = _G.SettingsPanel })
	ns.TestKit.CloseSettings()
	r:Sleep(0.5)
end

local function OutOfFight(r)
	if InCombatLockdown() then
		r:Fail("in a fight: settings can't open")
		return false
	end
	return true
end

ns.TestKit.Define({
	name = "whylinks",
	key = "whyLinksTest",
	title = "Why links",
	about = "the links of /cine why's card and window land on the frame's own row: nothing to do",
	needs = "Out of a fight",
	cineMode = true,
	gamepad = false,
	files = { "UI/Why.lua", "UI/WhyPanel.lua", "UI/WhyList.lua" },
	finish = function()
		if ns.whyPicking then ns.ToggleInspect() end
		if _G.CinematicWhyWindow then _G.CinematicWhyWindow:Hide() end
		if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
	end,
	steps = {
		{ key = "card", title = "the card's Open settings, a row of each kind", run = function(r)
			if not OutOfFight(r) then return end
			for _, key in ipairs(LINK_ROWS) do
				local entry = EntryOfRow(key)
				if not entry then
					r:Skip(key .. ": no such frame on this character")
				else
					local card = ns.WhyCardForTest(entry)
					r:Sleep(1)
					r:Log(("%s card: %s | %s"):format(key, Bare(card.title:GetText()), Bare(card.row:GetText())))
					for _, line in ipairs(card.lines) do
						if line:IsShown() then r:Log(("   %s | %s"):format(Bare(line.text:GetText()), tostring(line.page))) end
					end
					r:Shot("whylinks card " .. key)
					Landing(r, "card button", key, function() card.open:Click() end)
				end
			end
		end },
		{ key = "line", title = "a line of the card", run = function(r)
			if not OutOfFight(r) then return end
			for _, key in ipairs(LINK_ROWS) do
				local entry = EntryOfRow(key)
				local card = entry and ns.WhyCardForTest(entry)
				if card then r:Sleep(1) end
				for _, line in ipairs(card and card.lines or {}) do
					if line:IsShown() and line.setting == "row:" .. key then
						r:Log("clicked: " .. Bare(line.text:GetText()))
						return Landing(r, "card line", key, function() line:Click() end)
					end
				end
			end
			r:Skip("no frame has a line about its own row right now")
		end },
		{ key = "window", title = "the window's Settings link", run = function(r)
			if not OutOfFight(r) then return end
			if ns.whyPicking then ns.ToggleInspect() end
			ns.WhyWindowTab("interface", "player")
			r:Sleep(1)
			r:Shot("whylinks window player")
			local label, button = ns.L["Settings"] .. " >", nil
			for _, each in ipairs(Under(_G.CinematicWhyWindow, function(c)
				return c.page and c.setting == "row:player" and c.GetText and c:GetText() == label and c:IsVisible()
			end)) do button = each end
			if not button then return r:Fail("no Settings link for the Player frame's row in the window") end
			Landing(r, "window button", "player", function() button:Click() end)
		end },
	},
})

-- /cine debug inspectcard: Inspect's card as it's drawn (UI/Why.lua; mock Tools/inspect-card-mock.src.html): real frames,
-- then one answer of each kind given to it, every piece inside the card and under the one before, the "..." list, and
-- Always show really bringing a hidden frame up and putting it back. Hands off. Offline: inspectcard.lua.
local function Tidy(r, what, card)
	local Num, off = ns.TestSteps.Num, {}
	local left, right, low = Num(card:GetLeft()), Num(card:GetRight()), Num(card:GetBottom())
	local last, lastName = Num(card.title:GetBottom()), "title"
	local function Piece(name, region, below)
		if not region:IsVisible() then return end
		local l, rt, t, b = Num(region:GetLeft()), Num(region:GetRight()), Num(region:GetTop()), Num(region:GetBottom())
		if not (l and rt and t and b and left and right and low and last) then off[#off + 1] = name .. " unreadable" return end
		if l < left + 8 or rt > right - 8 or b < low + 4 then off[#off + 1] = name .. " outside" end
		if below and t > last + 1 then off[#off + 1] = ("%s over %s by %.1f"):format(name, lastName, t - last) end
		if region.IsTruncated and region:IsTruncated() then off[#off + 1] = name .. " cut" end
		if below then last, lastName = b, name end
	end
	if Bare(card.row:GetText()) ~= "" then
		Piece("by", card.row, true)
	else -- (q557d: every card kept the by line's room, 16 more)
		local gap = ns.TestSteps.Gap(card.title:GetBottom(), card.status:GetTop())
		if not gap or gap > 20 then off[#off + 1] = "a gap under the title: " .. tostring(gap) end
	end
	Piece("state", card.status, true)
	for i, line in ipairs(card.lines) do if line:IsShown() then Piece("line " .. i, line.text, true) end end
	Piece("Always show", card.always, true)
	Piece("switch", card.switch)
	Piece("Settings", card.open.text, true)
	Piece("title", card.title)
	r:Verdict(#off == 0, ("%s: every piece in its place%s"):format(what, #off > 0 and " (" .. table.concat(off, ", ") .. ")" or ""))
end
local function Say(r, what, card)
	r:Log(("%s: %s | %s"):format(what, Bare(card.title:GetText()), Bare(card.status:GetText())))
	for _, line in ipairs(card.lines) do
		if line:IsShown() then r:Log(("   [%s] %s | %s"):format(tostring(line.state), Bare(line.text:GetText()), tostring(line.page))) end
	end
	r:Log("   " .. Bare(card.open.text:GetText()) .. (card.switch:IsShown() and " | Always show " .. (card.switch.on and "on" or "off") or ""))
end
local CARD_KINDS = {
	{ "always", "shown", { { state = "on", text = "Always is ticked", word = "Always", at = 0, page = "HUD:interface" } } },
	{ "waiting", "hidden", { { state = "off", text = "a", word = "In combat", at = 1, page = "HUD:bars" },
		{ state = "off", text = "b", word = "Enemy targeted", at = 2, page = "HUD:bars" }, { state = "off", text = "c", word = "Mouse over it", at = 9, page = "HUD:bars" } } },
	{ "long", "hidden", { { state = "block", page = "HUD:units",
		text = "Heal Vision shows it while they're hurt, hides it at full health (the game won't say their health now)" },
		{ state = "off", text = "Keep open: tracking a quest (none tracked)", page = "Minimap" },
		{ state = "off", text = "/cine add LootHelperFrame fades it in CineMode, or add it on Addons > Find frames", page = "Advanced Frames" } } },
}
ns.TestKit.Define({
	name = "inspectcard",
	key = "inspectCardTest",
	title = "Inspect's card",
	about = "/cine why pick's card in the Why window's look: hands off",
	needs = "Out of a fight",
	cineMode = true,
	gamepad = false,
	files = { "UI/Why.lua", "UI/WhyList.lua", "UI/WhyPanel.lua" },
	finish = function()
		if ns.whyPicking then ns.ToggleInspect() end
	end,
	steps = {
		{ key = "real", title = "real frames", run = function(r)
			for _, key in ipairs({ "player", "minimap", "chat", "mainbar", "quests" }) do
				local entry = EntryOfRow(key)
				if not entry then
					r:Log(key .. ": no such frame on this character")
				else
					local card = ns.WhyCardForTest(entry)
					r:Sleep(1)
					Say(r, key, card)
					Tidy(r, key, card)
					r:Verdict(card.lines[1]:IsShown(), key .. ": it has a main reason")
					r:Shot("inspectcard " .. key)
				end
			end
		end },
		{ key = "kinds", title = "an answer of each kind, and the ... list", run = function(r)
			local card
			for _, kind in ipairs(CARD_KINDS) do
				card = ns.WhyCardForTest({ unit = true, title = "Test frame", status = kind[2], reasons = kind[3] })
				r:Sleep(0.5)
				Say(r, kind[1], card)
				Tidy(r, kind[1], card)
				r:Shot("inspectcard " .. kind[1])
			end
			card = ns.WhyCardForTest(EntryOfRow("player") or EntryOfRow("minimap"))
			r:Sleep(0.5)
			card.dots:Click()
			r:Verdict(card.menu:IsVisible() and card.print:IsVisible() and card.changes:IsVisible(), "...: Print to chat and Log are listed")
			r:Shot("inspectcard menu")
			card.menu:Hide()
		end },
		{ key = "always", title = "Always show brings a hidden frame up and back",
			proven = "inspectcard run 1 (q557d): Action bar 5 up and hidden again, its ticks as they were", run = function(r)
			local order, first = ns.why.RowEntries()
			local key, card
			for _, each in ipairs(order) do
				if first[each].onScreen then
					card = ns.WhyCardForTest(first[each].entry)
					r:Sleep(0.4)
					if card.alwaysKey == each and card.status:GetText() == ns.L["Hidden"] then key = each break end
				end
			end
			if not key then return r:Skip("no hidden frame with the switch here") end
			local before = ns.db.cineShow[key]
			card.switch:Click()
			r:Sleep(2)
			Say(r, key .. " on", card)
			r:Verdict(card.status:GetText() == ns.L["Showing"] and card.switch.on, key .. ": switched on, it shows")
			Tidy(r, key .. " on", card)
			r:Shot("inspectcard always on")
			card.switch:Click()
			r:Sleep(2.5)
			Say(r, key .. " off", card)
			r:Verdict(ns.db.cineShow[key] == before and not card.switch.on, key .. ": switched off, its ticks are as they were")
			r:Verdict(card.status:GetText() == ns.L["Hidden"], key .. ": hidden again")
		end },
		{ key = "close", title = "x closes it", proven = "inspectcard run 1 (q557d)", run = function(r)
			local _, card = ns.why.Picked()
			card = card or ns.WhyCardForTest(EntryOfRow("player") or EntryOfRow("minimap"))
			card.close:Click()
			r:Verdict(not card:IsShown() and not ns.whyPicking, "the x closes the card and Inspect")
		end },
	},
})

-- /cine debug whyunits: Inspect on a unit. Nothing on a nameplate can be measured, so Inspect's layer lets the mouse's
-- motion through where no frame is under it and asks the game which unit is there. One click on an NPC: the card is
-- that unit's, its nameplate boxed, the click never reached the game (your target stays). Offline: whyunits.lua.
ns.TestKit.Define({
	name = "whyunits",
	key = "whyUnitsTest",
	title = "Why on a unit",
	about = "/cine why pick works on a nameplate, a name or a unit: one click on an NPC",
	needs = "Out of a fight, an NPC near you",
	cineMode = true,
	gamepad = false,
	files = { "UI/Why.lua", "Effects.lua" },
	finish = function()
		if ns.whyPicking then ns.ToggleInspect() end
	end,
	steps = {
		{ key = "pick", title = "an NPC's nameplate, name or body, clicked", run = function(r)
			if not ns.whyPicking then ns.ToggleInspect() end
			local _, _, _, overlay = ns.why.Picked()
			local before, seen = UnitGUID("target"), 0
			local got = r:WaitFor("Point at an NPC's name or nameplate, wait for the gold box, then click it once.", {
				check = function()
					if ns.Flag(UnitExists("mouseover")) then seen = seen + 1 end
					local picked = ns.why.Picked()
					return picked and picked.unit and picked or nil
				end })
			if type(got) ~= "table" then return r:Skip("no unit picked: a unit was under the mouse in " .. seen .. " looks") end
			local after = UnitGUID("target")
			local secret = issecretvalue and (issecretvalue(before) or issecretvalue(after))
			r:Log(("picked: plate %s, layer's motion through %s, motion on %s, a unit under the mouse in %d looks"):format(
				tostring(got.token or "none"), tostring(overlay.through),
				tostring(overlay.IsMouseMotionEnabled and overlay:IsMouseMotionEnabled()), seen))
			r:Sleep(0.6)
			local picked, card, box = ns.why.Picked()
			r:Log(("card: %s | %s | %s"):format(Bare(card.title:GetText()), Bare(card.status:GetText()), Bare(card.row:GetText())))
			local lines = 0
			for _, line in ipairs(card.lines) do
				if line:IsShown() then
					lines = lines + 1
					r:Log(("   %s | %s"):format(Bare(line.text:GetText()), tostring(line.page)))
				end
			end
			r:Verdict(picked == got and card:IsShown() and lines > 0, ("the unit's card is up with its reasons (%d)"):format(lines))
			if got.plate then
				local over = box.picked and box.picked.overPlate
				r:Verdict(over ~= nil and over:IsShown() and over.plate == got.plate or got.gone == true,
					"the box is on its nameplate" .. (got.gone and " (gone from the screen since)" or ""))
			end
			if secret then
				r:Log("the target's id is secret here: not compared")
			else
				r:Verdict(before == after, "the click stayed Inspect's: your target is the same")
			end
			r:Shot("whyunits card")
		end },
	},
})

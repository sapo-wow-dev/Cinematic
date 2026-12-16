-- /cine debug shelf: one run checking the welcome window's See all shelf
-- (Welcome.lua's BuildDemoRow, docs/design/welcome-shelf.md). It opens the
-- welcome window and does it all itself, logging ("shelftest") and giving its
-- own verdicts:
--   size:    the window's height closed and open (open = closed + the
--            shelf), and the biggest UI scale it fits the screen at;
--   hover:   another level's card hovered, then straight onto a feature:
--            the tags and its words are your level's again;
--   groups:  each group clicked, the tiles it shows (All: every one);
--   search:  "roll" (Roll Vision's tile), "zzz" (none, the empty line);
--   tiles:   each tile clicked in turn (not the Shoulder Cam's: trying it is
--            agreeing to its experimental setting), up to 8 seconds or till
--            it ends, Stop clicked if still going; whether it played (Stop
--            on it, or one shown and done), Lua errors meanwhile, a
--            screenshot each 2 s in, and with it whether it's ON SCREEN
--            by what it draws (SHOWS, below); at the end a result line
--            per tile (on screen, not, can't play here and why), on the
--            level you're trying;
--   switches: Balanced picked by its card (what its own on/off is), then
--            Subtle; a tile's switch that's off clicked on, one that's on
--            clicked off (live, the tags and the switch with them, Undo
--            up); Balanced again: both kept over it; Undo: Balanced's own
--            back. Then your level's card again, Subtle's and Balanced's
--            saved changes put back as they were;
--   everyswitch: Subtle picked, every tile and Also in link shown: its
--            switch there, clicked over and back (live with it), what else
--            moved logged; Undo; your level and Subtle's saved ones back;
--   tour:    Watch the tour clicked: the plan's order, the window faded the
--            whole way, the notice's n of N, Emote held about 15 s; then
--            Stop on the notice ends it;
--   links:   each Also in Cinematic link opens its page; closing the
--            settings brings the welcome window back;
--   saved:   the shelf closed again, the window back to its height, the
--            open state saved and cleared.
-- Stand still (the camera tiles end when you move). CineMode off while it
-- runs (the user's rule: Start in CineMode off, Cinematic itself on, which
-- its cameras need), back after. Not in a fight (the fight line can't
-- be pretended: it's checked by its own words, which the log shows).
--
-- A kit test (Dev/TestKit.lua), CineMode left to the test's own way above.
-- Words after it (tile keys and the parts hover, groups, search, switches,
-- everyswitch, tour, links): just those; the size and the closing always.
-- Steps:
--   1 open   the welcome window opened, the parts asked for lined up
--   2 shelf  every part above in turn, its verdicts as it goes, hands off
-- Its lines go in the main log (shelftest) and the kit's,
-- CinematicDB.shelfTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local PLAY_FOR = 8   -- seconds a tile's watched at most
local SHOT_AT = 2
-- (later for a demo whose look comes partway: Mouseover's group, 2.5 s in)
-- (Style's: after the 4 s prompt, which covers their board at the top;
-- Themes on its second theme, 3 s each.)
local SHOT_AT_FOR = { mouseover = 4, heal = 5, plates = 3, styleThemes = 4.5, unitStyle = 4.5, plateStyle = 4.5 }
local SKIP = { shoulder = "trying it agrees to its experimental camera setting" }
-- (ShowMe.lua's once demos: shown and done, no Stop. Any other not running
-- right after its click didn't start: the quest camera, 2026-11-20.)
local ONCE = { cards = true, recap = true, cooldowns = true, speech = true }
local run -- this run: verdicts, results by tile, what to put back
-- Whether it's on screen, by the feature's own reading, at the screenshot
-- (these showed nothing before a level's picked, 2026-11-20: their switches
-- were off; ShowMe.lua now turns them on while they play).
-- Whether each tile shows something, by what it draws (its frame on screen,
-- or the feature's own reading), at the screenshot. Every tile has one, the
-- user's ask 2026-11-20 ("did we test each here?"): before, only that it
-- started and stopped without an error, which said nothing of the screen.
-- Each gives on (true/false, nil: no reading) and a detail for the log.
local function Effective(frame)
	local alpha = frame and frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()
	if type(alpha) ~= "number" or (issecretvalue and issecretvalue(alpha)) then return nil end
	return alpha
end
-- A frame by name, shown with some alpha on screen.
local function Seen(name)
	local frame = _G[name]
	if not frame then return false, name .. " not made" end
	local alpha = Effective(frame)
	local shown = ns.Flag(frame:IsVisible())
	return shown and (alpha or 0) > 0.05, ("%s %s, alpha %s"):format(name, shown and "shown" or "hidden",
		alpha and ("%.2f"):format(alpha) or "?")
end
-- A demo's frame right beside the welcome window, clear of it: within
-- NEAR_PX on its left or right, its top no lower than the window's middle.
-- (Heal and Damage Vision's played by the screen's edges, too far from the
-- window to see, the user 2026-12-08; ShowMe.lua's ns.BesideWindow.)
local NEAR_PX = 40
local function BesideWelcome(f)
	local w = _G.CinematicWelcomeNew
	if not (w and w:IsShown()) then w = _G.CinematicWelcome end
	if not (f and w and f:GetLeft() and w:GetLeft()) then return false, "no position" end
	local fs, ws = f:GetEffectiveScale(), w:GetEffectiveScale()
	local fl, fr, ft = f:GetLeft() * fs, f:GetRight() * fs, f:GetTop() * fs
	local wl, wr, wt, wb = w:GetLeft() * ws, w:GetRight() * ws, w:GetTop() * ws, w:GetBottom() * ws
	local gap = fr <= wl + 1 and wl - fr or fl >= wr - 1 and fl - wr or nil
	local ok = gap ~= nil and gap <= NEAR_PX and ft <= wt + 1 and ft >= (wt + wb) / 2
	return ok, ("frame %.0f-%.0f top %.0f px, welcome window %.0f-%.0f top %.0f px: %s"):format(fl, fr, ft, wl, wr,
		wt, gap and ("%.0f px beside it"):format(gap) or "OVER IT")
end
-- One of our cameras holding the view (Core.lua's camera lock): who.
local function CameraMoving()
	local who = ns.CameraHolder and ns.CameraHolder()
	return who ~= nil and who ~= "you", ("view held by %s, zoom %.1f"):format(tostring(who),
		GetCameraZoom and GetCameraZoom() or -1)
end
-- A line of text on screen, a few levels under UIParent and our overlay holder.
local function TextOnScreen(words)
	local function Find(frame, depth)
		-- (a forbidden frame, a nameplate's: not ours to read, 2026-11-20 errored here)
		if frame.IsForbidden and frame:IsForbidden() then return false end
		if not ns.Flag(frame:IsVisible()) then return false end
		for _, region in ipairs({ frame:GetRegions() }) do
			if region.GetText and not (region.IsForbidden and region:IsForbidden()) and region:IsVisible() then
				local text = region:GetText()
				if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text:find(words, 1, true) then
					return true
				end
			end
		end
		if depth < 5 then
			for _, child in ipairs({ frame:GetChildren() }) do
				if Find(child, depth + 1) then return true end
			end
		end
		return false
	end
	local holder = _G.CinematicOverlayHolder
	return Find(UIParent, 0) or (holder and Find(holder, 0)) or false
end
-- The nameplates now: how many there are, how many Cinematic is fading (the
-- alpha it keeps them at, Effects.lua's cinematicAlpha: their own alpha
-- can't be read, 2026-11-20 counted 0 of 21), and whether your target's is
-- faded. (A forbidden plate: not ours to fade or read.)
local function PlatesNow()
	local total, faded, targetFaded = 0, 0, false
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		total = total + 1
		local ok, alpha = pcall(function()
			if plate.IsForbidden and plate:IsForbidden() then return nil end
			return plate.UnitFrame and plate.UnitFrame.cinematicAlpha
		end)
		if ok and type(alpha) == "number" and alpha < 0.5 then
			faded = faded + 1
			local unit = ns.TestSteps.UnitOf(plate)
			local isTarget = unit and UnitIsUnit(unit, "target")
			if isTarget and not (issecretvalue and issecretvalue(isTarget)) then targetFaded = true end
		end
	end
	return total, faded, targetFaded
end
local WATCH = { "PlayerFrame", "MainActionBar", "MainMenuBar", "ChatFrame1", "Minimap" }
local SHOWS = {
	fadeUI = function()
		local low, parts = 1, {}
		for _, name in ipairs(WATCH) do
			local frame = _G[name]
			local alpha = frame and ns.Flag(frame:IsShown()) and Effective(frame)
			if alpha then
				low = math.min(low, alpha)
				parts[#parts + 1] = ("%s %.2f"):format(name, alpha)
			end
		end
		return low < 0.2, "UIParent " .. ("%.2f"):format(UIParent:GetAlpha()) .. "; " .. table.concat(parts, ", ")
	end,
	bars = function() return Seen("CinematicLetterbox") end,
	-- (What the tint drew, Tint.lua's ns.tintDrawn: its frame was shown with
	-- nothing visible, the user saw no tint, 2026-11-20. On screen: a real
	-- strength. The color: how far from white (none) it is.)
	tint = function()
		local d = ns.tintDrawn
		local _, frame = Seen("CinematicTint")
		if not d then return false, frame .. "; nothing drawn yet" end
		local away = d.none and 0 or math.max(1 - (d.r or 1), 1 - (d.g or 1), 1 - (d.b or 1))
		return not d.none and (d.strength or 0) > 0.05 and away > 0.05, ("%s; preset %s, mode %s, strength %.2f, level %.2f, " ..
			"color %.2f %.2f %.2f (%.2f from none), drawn %s, Tint strength setting %.2f"):format(frame, tostring(d.preset),
			tostring(d.mode), d.strength or 0, d.level or 0, d.r or 1, d.g or 1, d.b or 1, away, tostring(not d.none),
			ns.db.tintStrength or 1)
	end,
	camera = CameraMoving,
	vitals = function() return ns.VitalsVisionActive and ns.VitalsVisionActive() end,
	emote = function() return ns.EmoteCardShown and ns.EmoteCardShown(), "emote card" end,
	timeTitle = function()
		local card = ns.Cards and ns.Cards.Current and ns.Cards.Current()
		local on, detail = Seen("CinematicCard")
		return on and card ~= nil and card.id == "time", detail .. ", card " .. tostring(card and card.id)
	end,
	cards = function()
		local card = ns.Cards and ns.Cards.Current and ns.Cards.Current()
		local on, detail = Seen("CinematicCard")
		return on and card ~= nil, detail .. ", card " .. tostring(card and card.id)
	end,
	-- (A sound: what the call played, caught as it ran; the ear says the rest.)
	-- (CineMode's music, ShowMe.lua's demo: the game's music on, at a volume
	-- you can hear by the screenshot; your own already on counts.)
	audio = function()
		if not ns.MusicDemoState then return false, "no music demo" end
		local playing, yours, enabled, volume = ns.MusicDemoState()
		return playing and enabled == "1" and (tonumber(volume) or 0) > 0.05,
			("demo %s, your own music %s, music on %s, volume %s"):format(tostring(playing), tostring(yours),
				tostring(enabled), tostring(volume))
	end,
	damage = function()
		local on, detail = Seen("CinematicDamageVision")
		local near, where = BesideWelcome(_G.CinematicDamageVision)
		return on and near, detail .. "; " .. where
	end,
	recap = function()
		local on, detail = Seen("CinematicDamageRecap")
		return on or (ns.DamageRecapShowing and ns.DamageRecapShowing()) or false, detail
	end,
	deathVision = function()
		local d = ns.GetCorpseDebug and ns.GetCorpseDebug()
		return d and d.shown and (d.wash or 0) > 0, d and ("wash %.2f, creep %.2f"):format(d.wash or 0, d.creep or 0)
	end,
	-- (and clear of the welcome window, on its left: it opened behind it, 2026-11-20)
	roll = function()
		local roll, window = _G.CinematicRolls, _G.CinematicWelcome
		local on = ns.RollVisionActive and ns.RollVisionActive()
		if not (roll and window and roll:GetRight() and window:GetLeft()) then return on, "no position" end
		local right = roll:GetRight() * roll:GetEffectiveScale()
		local left = window:GetLeft() * window:GetEffectiveScale()
		return on and right <= left + 1, ("roll window's right edge %.0f px, welcome window's left %.0f px%s"):format(
			right, left, right <= left + 1 and ", clear of it" or ", OVER IT")
	end,
	tele = function() return ns.TeleportVisionShown and ns.TeleportVisionShown(), "portal" end,
	cooldowns = function()
		return ns.CooldownFlashTesting and ns.CooldownFlashTesting(GetTime()), "flash test running"
	end,
	-- (the group up as if pointed at: the pointer shown, an action bar back,
	-- a frame not in the group still faded)
	mouseover = function()
		if not ns.MouseoverDemoState then return false, "no demo" end
		local phase, pointer, spot, art, where = ns.MouseoverDemoState()
		local bar = Effective(_G.MainActionBar or _G.MainMenuBar or _G.ActionButton1)
		local other = Effective(_G.PlayerFrame) or Effective(_G.Minimap)
		return phase == 2 and pointer and (bar or 0) > 0.8 and (other or 1) < 0.3,
			("phase %s, pointer %s (aimed at %s; drawn at %s; texture %s), action bar %s, player frame %s"):format(
				tostring(phase), tostring(pointer), tostring(spot), tostring(where), tostring(art),
				bar and ("%.2f"):format(bar) or "?", other and ("%.2f"):format(other) or "?")
	end,
	-- (mid-hits: the tank hurt and shown; the one or two damage dealers hit
	-- at random (2026-12-08) shown while below full; the rest at full faded
	-- away. A member hit in the last second and a half may still be fading.)
	heal = function()
		if not ns.HealDemoState then return false, "no demo" end
		local members, hurt, party, hits, t = ns.HealDemoState()
		if not members then return false, "not running" end
		local near, where = BesideWelcome(party)
		local ok, parts = near, { where }
		for i, m in ipairs(members) do
			local hit = hits and hits[i]
			parts[#parts + 1] = ("%d: alpha %.2f health %.2f%s"):format(i, m[1], m[2],
				hit and (" (hit %.1f-%.1f s)"):format(hit[1], hit[3] + 0.8) or "")
			if i == hurt then
				ok = ok and m[1] > 0.8 and m[2] < 0.9
			elseif m[2] < 0.9 then
				ok = ok and m[1] > 0.5
			elseif m[2] >= 0.99 and not (hit and t >= hit[1] and t < hit[3] + 0.8 + 1.5) then
				ok = ok and m[1] < 0.2
			end
		end
		return ok, table.concat(parts, "; ")
	end,
	-- (plates fading now that weren't before, or fewer plates at all; your
	-- target's not among the faded)
	plates = function()
		local total, faded, targetFaded = PlatesNow()
		local before = run.platesBefore or { 0, 0 }
		local hasTarget = UnitExists("target")
		-- (Plates faded and your target's kept: what CineMode does. A level whose
		-- plates are handled outside CineMode too fades them before as well:
		-- 21 of 21 on Shoulder Cam, 2026-11-20. Not a fail: it's the same look.)
		return faded > 0 and not targetFaded,
			("%d plates, %d faded by Cinematic (before: %d plates, %d faded%s), your target %s%s"):format(total, faded,
				before[1], before[2], before[2] > 0 and ": handled outside CineMode too on this level" or "",
				hasTarget and "set" or "none",
				hasTarget and (targetFaded and ", its plate FADED" or ", its plate kept") or "")
	end,
	-- (the two bubbles up, the /say one with a size)
	bubbles = function()
		if not ns.BubbleDemoState then return false, "no demo" end
		local shown, w, h = ns.BubbleDemoState()
		return shown and (w or 0) > 40 and (h or 0) > 10, ("bubbles shown %s, /say bubble %s x %s"):format(
			tostring(shown), w and ("%.0f"):format(w) or "?", h and ("%.0f"):format(h) or "?")
	end,
	-- (the preview up and hits played on it)
	combatText = function()
		if not ns.CombatTextDemoState then return false, "no demo" end
		local shown, played, pieces = ns.CombatTextDemoState()
		return shown and played > 2 and (pieces or 0) == 0, ("preview shown %s, %d hits played, %d of the page's own parts showing"):format(
			tostring(shown), played, pieces or 0)
	end,
	speech = function()
		return TextOnScreen(ns.L["Speech from behind you shows here."]), "its line searched for on screen"
	end,
}
-- (Style's: a theme on over yours while it plays, Style/StyleDemos.lua; the
-- screenshot shows the look. Plates: how many nameplates are up to take it.)
local function StyleShows()
	local db = ns.GetDB and ns.GetDB()
	local kept = db and db.styleDemoRestore
	local on = ns.StyleDemoRunning and ns.StyleDemoRunning() and type(kept) == "table"
		and db.styleTheme ~= kept.styleTheme or false
	local plates = C_NamePlate and C_NamePlate.GetNamePlates and #(C_NamePlate.GetNamePlates() or {}) or 0
	-- (Its board up too, with every preview: the look shown whatever's around.)
	local board, previews = false, 0
	if ns.StyleDemoBoardShown then board, previews = ns.StyleDemoBoardShown() end
	on = on and board and previews > 0 or false
	return on, ("theme %s over yours %s, reach frames %s plates %s, %d nameplates up, board %s with %s previews"):format(
		tostring(db and db.styleTheme), tostring(type(kept) == "table" and kept.styleTheme),
		tostring(db and db.styleThemeReachFrames), tostring(db and db.styleThemeReachPlates), plates, tostring(board), tostring(previews))
end
SHOWS.styleThemes, SHOWS.unitStyle, SHOWS.plateStyle = StyleShows, StyleShows, StyleShows
for _, key in ipairs({ "afk", "questCam", "flight", "cozy", "vista", "fish", "deathCam", "walk", "run" }) do
	SHOWS[key] = CameraMoving
end
-- What a camera's Test goes by as it starts (QuestCam.lua's Wanted, CameraTests.lua).
local function CameraWhy()
	return ("enabled %s, Quest scene camera %s, quest cam off here %s, quest calm wait over %s, on taxi %s, " ..
		"pretend travel %s, moving %s, manual cam %s"):format(tostring(ns.db.enabled),
		tostring(ns.TriggerHasCamera and ns.TriggerHasCamera("Quest")),
		tostring(ns.IsCameraOffHere and ns.IsCameraOffHere("quest")),
		tostring(ns.CombatWaitOver and ns.CombatWaitOver("quest", GetTime())), tostring(ns.OnTaxi and ns.OnTaxi()),
		tostring(ns.testTravel), tostring(ns.playerMoving), tostring(ns.manualCam))
end

local kit -- (the kit's run while one goes)
local function Log(text)
	ns.Log("shelftest", text)
	if kit then kit:Log(text) end
end
local function Errors() return ns.DevErrorCount and (ns.DevErrorCount("error")) or 0 end
local function Verdict(ok, what)
	local line = (ok and "PASS " or "FAIL ") .. what
	run.verdicts[#run.verdicts + 1] = line
	ns.Log("shelftest", "verdict: " .. line)
	if kit then kit:Verdict(ok and true or false, what) end
end

-- The demo row (the frame with SetShelfOpen) in the welcome window.
local function FindRow(frame, depth)
	if frame.SetShelfOpen then return frame end
	if depth > 6 then return nil end
	for _, child in ipairs({ frame:GetChildren() }) do
		local found = FindRow(child, depth + 1)
		if found then return found end
	end
end
local function Each(frame, test, out, depth)
	out = out or {}
	if test(frame) then out[#out + 1] = frame end
	if (depth or 0) < 8 then
		for _, child in ipairs({ frame:GetChildren() }) do Each(child, test, out, (depth or 0) + 1) end
	end
	return out
end

-- One part after another, in the kit's step: each fn(next) calls next when
-- done (now or from a timer); the step waits for it.
local function Steps(r, list)
	for i, step in ipairs(list) do
		if not run then return end
		if step then -- (false: a part not asked for)
			r:Sleep(0.3)
			if not run then return end
			local done = false
			local ok, err = pcall(step, function() done = true end)
			if not ok then
				Log("step error: " .. tostring(err))
				Verdict(false, "step " .. i .. " ran without an error: " .. tostring(err))
				done = true
			end
			if not done then r:WaitFor(nil, { check = function() return done or not run end }) end
		end
	end
end

local function Finish(stopped)
	if not run then return end
	if ns.ShowMeRunning and run.row then
		for _, b in ipairs(run.row.ShelfTiles()) do
			if ns.ShowMeRunning(b.demo.key) then ns.StopShowMe() end
		end
	end
	-- (stopped on Subtle: yours again, Subtle's saved changes as they were)
	if run.switchBack then pcall(run.switchBack) end
	if run.levelBack then pcall(run.levelBack) end
	-- (after the settings above: they were saved with it off)
	ns.db.fadeUI = run.fadeUI
	if ns.RestartTimers then ns.RestartTimers() end
	local fails = 0
	for _, line in ipairs(run.verdicts) do
		if line:find("^FAIL") then fails = fails + 1 end
	end
	local summary = stopped and "stopped" or (fails == 0 and ("all PASS (%d)"):format(#run.verdicts)
		or ("%d FAIL of %d"):format(fails, #run.verdicts))
	ns.Log("shelftest", "summary: " .. summary)
	run = nil
end

local function Visible(row)
	local names = {}
	for _, b in ipairs(row.ShelfTiles()) do
		if b:IsShown() then names[#names + 1] = b.demo.key end
	end
	return names
end

local function TileStep(b)
	return function(Next)
		local key = b.demo.key
		if SKIP[key] then
			Log(("tile %s: skipped, %s"):format(key, SKIP[key]))
			run.results[key] = "SKIPPED: " .. SKIP[key]
			return Next()
		end
		local why = ns.ShowMeBlocked(key, true)
		if why then
			Log(("tile %s: blocked: %s"):format(key, tostring(why)))
			run.blocked[#run.blocked + 1] = key .. " (" .. tostring(why) .. ")"
			run.results[key] = "CAN'T PLAY HERE: " .. tostring(why)
			return Next()
		end
		ns.TestPrompt(("Shelf test: %s. Stand still and watch."):format(ns.L[b.demo.label]), 4)
		local errors = Errors()
		local before = CameraWhy()
		if key == "plates" then run.platesBefore = { PlatesNow() } end
		local themeBefore = ns.db.styleTheme
		b:Click()
		local running = ns.ShowMeRunning(key)
		Log(("tile %s: clicked, running %s, name now \"%s\", tag \"%s\""):format(key, tostring(running),
			tostring(b.name:GetText()), tostring(b.tag:GetText())))
		if not running and not ONCE[key] then
			Log(("tile %s: DIDN'T START; before the click: %s"):format(key, before))
			Verdict(false, key .. " started")
			return C_Timer.After(1, Next)
		end
		local began = GetTime()
		local shot = false
		local ticker
		ticker = C_Timer.NewTicker(0.25, function()
			if not run then ticker:Cancel() return end
			local t = GetTime() - began
			if not shot and t >= (SHOT_AT_FOR[key] or SHOT_AT) then
				shot = true
				pcall(Screenshot)
				Log(("tile %s: screenshot at %s"):format(key, date("%H:%M:%S")))
				if SHOWS[key] then
					local ok, on, detail = pcall(SHOWS[key])
					if not ok then on, detail = false, "reading error: " .. tostring(on) end
					Log(("tile %s: on screen %s (%s), switches held %s"):format(key, tostring(on), tostring(detail),
						tostring(ns.db.showMeRestore ~= nil)))
					if on == nil then
						run.results[key] = "NO READING: " .. tostring(detail)
					else
						run.results[key] = (on and "ON SCREEN" or "NOT ON SCREEN") .. ": " .. tostring(detail)
						Verdict(on and true or false, key .. " shows on screen")
					end
				else
					run.results[key] = "NO READING"
				end
			end
			local still = ns.ShowMeRunning(key)
			if (still and t < PLAY_FOR) or t < (SHOT_AT_FOR[key] or SHOT_AT) + 0.5 then return end
			ticker:Cancel()
			if still then
				b:Click()
				Log(("tile %s: Stop clicked at %.1f s, running after %s"):format(key, t, tostring(ns.ShowMeRunning(key))))
			else
				Log(("tile %s: ended by itself by %.1f s"):format(key, t))
			end
			local new = Errors() - errors
			-- (and its switches back off: ShowMe.lua's db.showMeRestore cleared)
			local ok = new == 0 and not ns.ShowMeRunning(key) and ns.db.showMeRestore == nil
			run.played[#run.played + 1] = key .. (running and "" or " (shown and done)")
			Verdict(ok, ("%s played and stopped clean (%d Lua errors, switches put back %s)"):format(key, new,
				tostring(ns.db.showMeRestore == nil)))
			-- (A Style tile: your own look back, theme and all, StyleDemos.lua.)
			if key == "styleThemes" or key == "unitStyle" or key == "plateStyle" then
				Verdict(ns.db.styleDemoRestore == nil and ns.db.styleTheme == themeBefore,
					("%s: your look back after (theme %s, was %s)"):format(key, tostring(ns.db.styleTheme), tostring(themeBefore)))
			end
			C_Timer.After(1, Next)
		end)
	end
end

-- A level picked by its card for the tiles that can't play on yours (the
-- user's OK, 2026-11-20: tests set themselves up), and yours again after by
-- its card, that level's saved settings put back as they were (switching
-- saves the live ones into it). run.levelBack switches back; Finish too.
local function DeepCopy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = DeepCopy(v) end
	return out
end
local function SwitchLevel(name, Next)
	local cards, card = ns.WelcomeCards and ns.WelcomeCards() or {}, {}
	for i, each in ipairs(ns.WELCOME_LEVELS) do card[each.profile or ns.DEFAULT_PROFILE] = cards[i] end
	local mine = ns.ActiveProfile()
	if not card[name] or mine == name then
		Log(("level: %s not picked (its card %s, active %s)"):format(name, tostring(card[name] ~= nil), tostring(mine)))
		return Next()
	end
	local saved = ns.db.profiles and ns.db.profiles[name]
	local savedCopy = saved and DeepCopy(saved) or false
	run.levelBack = function()
		run.levelBack = nil
		if card[mine] then card[mine]:Click() else ns.SetProfile(mine) end
		ns.db.profiles[name] = savedCopy or nil
		ns.db.fadeUI = false -- (CineMode still off for the rest of the test)
		Log(("level: back to %s (active %s), %s's saved settings put back"):format(mine,
			tostring(ns.ActiveProfile()), name))
	end
	card[name]:Click()
	ns.db.fadeUI = false
	Log(("level: %s picked for the tiles (yours: %s), active %s"):format(name, mine, tostring(ns.ActiveProfile())))
	-- (a moment for its frames to be found and settle)
	C_Timer.After(3, function() if run then Next() end end)
end

-- list: what to test, words apart ("questCam duel search"): tiles by their
-- keys, and the parts groups, search, switches. None: everything. The size
-- and the closing again always run (a second, and they open the shelf).
local PARTS = { groups = true, search = true, switches = true, tour = true, links = true, hover = true,
	everyswitch = true }
-- The parts asked for, lined up: a list of fn(next), or nil and why not.
local function Build(list)
	-- (Never the Ctrl+C copy window over the game: the user's rule; its lines
	-- are in chat and the log. Set first: the start's lines opened it.)
	ns.debugNoCopyWindow = true
	if run then Finish(true) end
	if InCombatLockdown() then return nil, "in a fight: run it out of one" end
	local only
	-- (the chat command comes lowercased: keys matched without case)
	for word in (list or ""):lower():gmatch("%S+") do
		only = only or {}
		only[word] = true
	end
	local function Want(key) return not only or only[key:lower()] == true end
	run = { verdicts = {}, played = {}, blocked = {}, results = {}, fadeUI = ns.db.fadeUI,
		savedWas = ns.db.welcomeShelf and ns.db.welcomeShelf.open }
	ns.ShowWelcome()
	local window = _G.CinematicWelcome
	local row = window and FindRow(window, 0)
	run.row = row
	Log(("start: client %s, UI scale %s, screen %s x %s, profile chosen %s, active %s"):format(tostring(ns.CLIENT),
		tostring(UIParent:GetEffectiveScale()), tostring(math.floor(UIParent:GetWidth())),
		tostring(math.floor(UIParent:GetHeight())), tostring(ns.ProfileChosen()), tostring(ns.ActiveProfile())))
	if not row then
		Verdict(false, "the welcome window has the See it first row with a shelf")
		Finish(false)
		return nil, "no shelf row"
	end
	-- (Every word one it knows, else the list of them, and nothing run.)
	if only then
		local known, keys = {}, {}
		for _, b in ipairs(row.ShelfTiles()) do
			known[b.demo.key:lower()] = true
			keys[#keys + 1] = b.demo.key:lower()
		end
		for word in pairs(only) do
			if not (known[word] or PARTS[word]) then
				run = nil
				return nil, ("no \"%s\". Tiles: %s. Parts: hover, groups, search, switches, everyswitch, tour, links."):format(
					word, table.concat(keys, ", "))
			end
		end
		local asked = {}
		for word in pairs(only) do asked[#asked + 1] = word end
		Log("only: " .. table.concat(asked, " "))
	end
	-- CineMode off without switching Cinematic off (its cameras won't start
	-- then: "Cinematic is off" in chat for every camera tile, 2026-11-20):
	-- Start in CineMode off, so it doesn't come in by itself. Put back.
	ns.db.fadeUI = false
	if ns.RestartTimers then ns.RestartTimers() end
	Log(("%s, stand still, hands off"):format(only and "just what you named" or "about 4 minutes"))
	local closedH
	local steps = {}
	steps[#steps + 1] = function(Next)
		row.SetShelfOpen(false)
		closedH = window:GetHeight()
		row.SetShelfOpen(true)
		local openH = window:GetHeight()
		local screenPx = UIParent:GetHeight() * UIParent:GetEffectiveScale()
		local fitScale = screenPx / openH
		Log(("size: closed %.0f, open %.0f, saved open %s; open fits the screen up to UI scale %.2f (yours %.2f)")
			:format(closedH, openH, tostring(ns.db.welcomeShelf.open), fitScale, UIParent:GetEffectiveScale()))
		Verdict(openH > closedH + 100, ("the window grew with the shelf (%.0f to %.0f)"):format(closedH, openH))
		Verdict(window:GetTop() <= UIParent:GetTop() + 1 and window:GetBottom() >= -1,
			"the window open is on the screen")
		Verdict(fitScale >= 1, ("the window open fits at UI scale 1 (fits up to %.2f)"):format(fitScale))
		Verdict(ns.db.welcomeShelf.open == true, "open saved")
		Next()
	end
	-- (Nothing on the shelf that can't play, out of a fight: the user's rule,
	-- 2026-11-20. Any shown with a reason it can't is a fail.)
	steps[#steps + 1] = function(Next)
		if not InCombatLockdown() then
			local bad = {}
			for _, b in ipairs(row.ShelfTiles()) do
				local why = b:IsShown() and ns.ShowMeBlocked(b.demo.key, true)
				if why then bad[#bad + 1] = b.demo.key .. " (" .. tostring(why) .. ")" end
			end
			Log("shown but can't play: " .. (#bad > 0 and table.concat(bad, "; ") or "none"))
			Verdict(#bad == 0, "every tile shown can play here")
		end
		Next()
	end
	-- Hover: another level's card hovered (its tags on the row), then the
	-- mouse straight from it onto a feature button (OnLeave, OnEnter, the same
	-- frame): the tags are the picked level's again, and so is the feature's
	-- "In <level>" line. 2026-11-20: Shoulder Cam's tags stayed on.
	steps[#steps + 1] = Want("hover") and function(Next)
		local cards = ns.WelcomeCards and ns.WelcomeCards() or {}
		local mine = ns.ActiveProfile()
		local other
		for i, each in ipairs(ns.WELCOME_LEVELS) do
			if (each.profile or ns.DEFAULT_PROFILE) ~= mine and not each.noCustomize and cards[i] then
				other = { card = cards[i], level = each }
			end
		end
		local tiles = Each(window, function(f) return f.demo ~= nil and f.tag ~= nil and f:IsVisible() end)
		local function Tags()
			local out = {}
			for _, b in ipairs(tiles) do out[#out + 1] = b.demo.key .. "=" .. tostring(b.tag:GetText()) end
			return table.concat(out, ", ")
		end
		if not other or not tiles[1] then
			Log(("hover: skipped (another level's card %s, feature buttons %d)"):format(tostring(other ~= nil), #tiles))
			return Next()
		end
		local before = Tags()
		other.card:GetScript("OnEnter")(other.card)
		local hovered = Tags()
		other.card:GetScript("OnLeave")(other.card)
		local tile = tiles[#tiles]
		tile:GetScript("OnEnter")(tile)
		local after = Tags()
		-- (the box's words: the visible text holding the feature's tip)
		local about = ""
		for _, f in ipairs(Each(window, function() return true end)) do
			for _, r in ipairs({ f:GetRegions() }) do
				local text = r.GetObjectType and r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText()
				if text and text:find(ns.L[tile.demo.tip], 1, true) then about = text end
			end
		end
		tile:GetScript("OnLeave")(tile)
		Log(("hover: picked %s, hovered %s\n  before:  %s\n  hovered: %s\n  after:   %s\n  box: %s"):format(
			tostring(mine), other.level.label, before, hovered, after, about))
		-- (the same tags for both levels: nothing to tell apart, so no proof)
		if hovered == before then Log("hover: the two levels' tags are the same; the check below proves nothing") end
		Verdict(after == before, ("from %s's card onto a feature: the tags are %s's again"):format(
			other.level.label, tostring(mine)))
		Verdict(about ~= "" and not about:find((ns.L["In %s"]):format(other.level.label), 1, true),
			("the feature's words aren't %s's"):format(other.level.label))
		C_Timer.After(0.5, function() if run then Next() end end)
	end
	steps[#steps + 1] = Want("groups") and function(Next)
		local groupButtons = Each(window, function(f) return f.group ~= nil and f.GetObjectType and f:IsShown() end)
		local all = #row.ShelfTiles()
		for _, g in ipairs(groupButtons) do
			g:Click()
			local names = Visible(row)
			Log(("group %s: %d tiles: %s"):format(g.group.key, #names, table.concat(names, ", ")))
			if g.group.key == "all" then
				Verdict(#names == all, ("All shows every tile (%d of %d)"):format(#names, all))
			else
				local ok = #names > 0
				for _, b in ipairs(row.ShelfTiles()) do
					if b:IsShown() and b.demo.group ~= g.group.key then ok = false end
				end
				Verdict(ok, ("%s shows only its own tiles (%d)"):format(g.group.key, #names))
			end
		end
		Log("saved group after the clicks: " .. tostring(ns.db.welcomeShelf.group))
		Verdict(groupButtons[#groupButtons] and ns.db.welcomeShelf.group == groupButtons[#groupButtons].group.key,
			"the last group saved")
		if groupButtons[1] then groupButtons[1]:Click() end
		Next()
	end
	steps[#steps + 1] = Want("search") and function(Next)
		local search = Each(window, function(f)
			return f.GetObjectType and f:GetObjectType() == "EditBox" and f:IsVisible()
		end)[1]
		if not search then
			Verdict(false, "the shelf has a search box")
			return Next()
		end
		-- (Each read a moment after: the box's text change may land a frame
		-- later. 2026-11-20 read at once, every tile was still shown.)
		local function After(fn) C_Timer.After(0.3, function() if run then fn() end end) end
		search:SetText("roll")
		After(function()
			local names = Visible(row)
			Log(("search roll (box says \"%s\"): %s"):format(tostring(search:GetText()), table.concat(names, ", ")))
			local found = false
			for _, name in ipairs(names) do found = found or name == "roll" end
			Verdict((found or not ns.ShowMeAvailable("roll")) and #names < #row.ShelfTiles(),
				"search \"roll\" finds Roll Vision, not every tile")
			search:SetText("zzz")
			After(function()
				names = Visible(row)
				Log("search zzz: " .. #names .. " tiles")
				Verdict(#names == 0, "search \"zzz\" finds nothing")
				search:SetText("")
				search:ClearFocus()
				After(function()
					Verdict(#Visible(row) == #row.ShelfTiles(), "the search cleared shows them all again")
					Next()
				end)
			end)
		end)
	end
	-- (Mouseover named and greyed on your level, Blank Slate: Balanced for the
	-- tiles, which fades your UI with Mouseover on; yours after.)
	local needLevel = only and only.mouseover and ns.ShowMeBlocked("mouseover", true) and not InCombatLockdown()
	if needLevel then steps[#steps + 1] = function(Next) SwitchLevel("Balanced", Next) end end
	for _, b in ipairs(row.ShelfTiles()) do
		if Want(b.demo.key) then steps[#steps + 1] = TileStep(b) end
	end
	if needLevel then
		steps[#steps + 1] = function(Next)
			if run.levelBack then run.levelBack() end
			C_Timer.After(1.5, function() if run then Next() end end)
		end
	end
	-- The tour: Watch the tour clicked; every half second, what plays (its
	-- place, n of N), the window's alpha and the notice; its order against
	-- the plan's (the steps this level can play), the window faded all the
	-- way, the notice up with "of" in it, Emote Vision held about 15 s; back
	-- after. Then again, Stop on the notice after 3 s: it all ends.
	steps[#steps + 1] = Want("tour") and function(Next)
		local window = _G.CinematicWelcome
		local expected = row.TourKeys()
		local alphaWas = window:GetAlpha()
		Log(("tour: expected %s (Shoulder Cam's yes %s)"):format(table.concat(expected, ", "),
			tostring(ns.db.shoulderCamNoticed)))
		ns.TestPrompt("Shelf test: the tour, about a minute and a half. Stand still and watch.", 6)
		row.TourButton:Click()
		local seen, faded, noticed, samples, emoteFrom, emoteFor = {}, true, true, 0, nil, nil
		local began = GetTime()
		local ticker
		ticker = C_Timer.NewTicker(0.5, function()
			if not run then ticker:Cancel() return end
			local key, n, total = ns.ShowMeNow()
			local touring = ns.ShowMeTouring()
			if touring then
				samples = samples + 1
				local alpha = window:GetAlpha()
				if alpha > 0.35 then faded = false end
				local box = row.Notice()
				local title = box and box:IsShown() and box.title:GetText() or nil
				if key and not (title and title:find(tostring(total), 1, true)) then noticed = false end
				if key and seen[#seen] ~= key then
					seen[#seen + 1] = key
					Log(("tour +%.1f: %s, %s of %s, window %.2f, notice \"%s\" / \"%s\""):format(GetTime() - began,
						key, tostring(n), tostring(total), alpha, tostring(title),
						tostring(box and box.line:GetText())))
					if key == "emote" then emoteFrom = GetTime() elseif emoteFrom and not emoteFor then
						emoteFor = GetTime() - emoteFrom
					end
				end
				if GetTime() - began < 200 then return end
			end
			ticker:Cancel()
			local ok = #seen == #expected
			for i, key in ipairs(expected) do ok = ok and seen[i] == key end
			Log(("tour: played %s in %.0f s"):format(table.concat(seen, ", "), GetTime() - began))
			Verdict(ok, ("the tour played the plan's order (%d of %d)"):format(#seen, #expected))
			Verdict(faded and samples > 0, "the window stayed faded the whole tour")
			Verdict(noticed, "the notice showed each step with its n of N")
			if emoteFor then Verdict(emoteFor <= 17, ("Emote Vision held about 15 s (%.0f)"):format(emoteFor)) end
			Verdict(math.abs(window:GetAlpha() - alphaWas) < 0.01 and window:IsMouseEnabled(), "the window back after")
			-- And Stop: the notice's, 3 s in.
			row.TourButton:Click()
			C_Timer.After(3, function()
				if not run then return end
				local box = row.Notice()
				local stopWas = box and box:IsShown() and box.stop
				if stopWas then stopWas:Click() end
				C_Timer.After(0.5, function()
					if not run then return end
					Verdict(stopWas and not ns.ShowMeTouring() and not ns.ShowMeNow() and window:GetAlpha() > 0.9,
						"the notice's Stop ends the tour")
					Next()
				end)
			end)
		end)
	end
	-- The links: each shown under All clicked: its settings page open (the
	-- page shown), the Back button up; then the settings closed: the welcome
	-- window back, the shelf open.
	steps[#steps + 1] = Want("links") and function(Next)
		local panel = SettingsPanel or InterfaceOptionsFrame
		local shownLinks = {}
		for _, a in ipairs(row.ShelfLinks) do
			if a:IsShown() then shownLinks[#shownLinks + 1] = a end
		end
		Log("links shown: " .. #shownLinks)
		local i = 0
		local function One()
			if not run then return end
			i = i + 1
			local a = shownLinks[i]
			if not a then return Next() end
			a:Click()
			C_Timer.After(0.6, function()
				if not run then return end
				local page = ns.ShownOptionsPage and ns.ShownOptionsPage()
				local open = panel and ns.Flag(panel:IsShown())
				Log(("link %s: settings open %s, page shown %s"):format(a.link.page, tostring(open), tostring(page)))
				Verdict(open and page ~= nil, a.link.page .. " opens its page")
				if panel and open then
					if panel.Close then panel:Close(true) else HideUIPanel(panel) end
				end
				C_Timer.After(0.6, function()
					if not run then return end
					local window = _G.CinematicWelcome
					Verdict(window and window:IsShown() and row:IsVisible(), a.link.page .. ": closing it brings the welcome window back")
					One()
				end)
			end)
		end
		One()
	end
	steps[#steps + 1] = Want("switches") and function(Next)
		-- Two built-ins that aren't yours, picked by their cards as a player
		-- would (Subtle: the user's OK, 2026-11-20; Balanced with it), their
		-- saved changes put back after; yours again by its card, your
		-- switches gone first so nothing of the test lands on yours.
		local cards, level = ns.WelcomeCards and ns.WelcomeCards() or {}, {}
		for i, each in ipairs(ns.WELCOME_LEVELS) do level[each.profile or ns.DEFAULT_PROFILE] = cards[i] end
		local yours = ns.ActiveProfile()
		local subtle, balanced = level.Subtle, level.Balanced
		if not (subtle and balanced) or yours == "Subtle" or yours == "Balanced" or not row.Switches then
			Log(("switches: not tried (cards %s %s, active %s)"):format(tostring(subtle ~= nil),
				tostring(balanced ~= nil), tostring(yours)))
			return Next()
		end
		local function Copy(t)
			if type(t) ~= "table" then return t end
			local out = {}
			for k, v in pairs(t) do out[k] = Copy(v) end
			return out
		end
		local savedProfiles = {}
		for _, name in ipairs({ "Subtle", "Balanced" }) do
			local saved = ns.db.profiles and ns.db.profiles[name]
			savedProfiles[name] = saved and Copy(saved) or false
		end
		run.switchBack = function()
			run.switchBack = nil
			if row.ForgetSwitches then row:ForgetSwitches() end
			if level[yours] then level[yours]:Click() else ns.SetProfile(yours) end
			for name, saved in pairs(savedProfiles) do ns.db.profiles[name] = saved or nil end
			ns.db.fadeUI = false -- (CineMode still off for the rest of the test)
			Log(("switches: back to %s (active %s), Subtle's and Balanced's saved changes put back"):format(yours,
				tostring(ns.ActiveProfile())))
		end
		-- (Not the Shoulder Cam: on is agreeing to its setting. Not Fading UI:
		-- off takes the HUD page with it.)
		local AVOID = { shoulder = true, fadeUI = true }
		local function Tiles()
			local found = {}
			for _, b in ipairs(row.ShelfTiles()) do
				if b:IsShown() and b.switch and b.switch:IsShown() and not AVOID[b.demo.key] then found[#found + 1] = b end
			end
			return found
		end
		local function Find(key)
			for _, b in ipairs(Tiles()) do if b.demo.key == key then return b end end
		end
		local function State(key)
			local b = Find(key)
			return ("%s: live %s, switch %s, tag \"%s\""):format(key, tostring(ns.ShowMeOn(key)),
				tostring(b and b.switch.on), tostring(b and b.tag:GetText()))
		end
		balanced:Click()
		ns.db.fadeUI = false
		C_Timer.After(1.5, function()
			if not run then return end
			local native = {}
			for _, b in ipairs(Tiles()) do native[b.demo.key] = ns.ShowMeOn(b.demo.key) end
			Log("switches: Balanced picked, active " .. tostring(ns.ActiveProfile()))
			subtle:Click()
			ns.db.fadeUI = false
			C_Timer.After(1.5, function()
				if not run then return end
				local offB, onB
				for _, b in ipairs(Tiles()) do
					if not b.switch.on and not offB then offB = b end
					if b.switch.on and not onB then onB = b end
				end
				Log(("switches: on Subtle, %d tiles with a switch; off one %s, on one %s"):format(#Tiles(),
					tostring(offB and offB.demo.key), tostring(onB and onB.demo.key)))
				Verdict(#Tiles() > 0, "Subtle's tiles have switches")
				local offKey, onKey = offB and offB.demo.key, onB and onB.demo.key
				if offB then
					offB.switch:Click()
					Log("switches: clicked on, " .. State(offKey))
					Verdict(ns.ShowMeOn(offKey) and Find(offKey).switch.on and Find(offKey).tag:GetText() ~= ns.L["Off"],
						offKey .. ": switched on (live, switch, tag)")
				end
				if onB then
					onB.switch:Click()
					Log("switches: clicked off, " .. State(onKey))
					Verdict(not ns.ShowMeOn(onKey) and not Find(onKey).switch.on and Find(onKey).tag:GetText() == ns.L["Off"],
						onKey .. ": switched off (live, switch, tag)")
				end
				Verdict(row.UndoButton:IsShown(), "Undo shows after a switch")
				balanced:Click()
				ns.db.fadeUI = false
				C_Timer.After(1.5, function()
					if not run then return end
					Log("switches: Balanced again, " .. (offKey and State(offKey) or "-") .. "; " ..
						(onKey and State(onKey) or "-"))
					if offKey then Verdict(ns.ShowMeOn(offKey), offKey .. ": still on over Balanced") end
					if onKey then Verdict(not ns.ShowMeOn(onKey), onKey .. ": still off over Balanced") end
					Verdict(row.UndoButton:IsShown(), "Undo still shows on Balanced")
					row.UndoButton:Click()
					C_Timer.After(0.5, function()
						if not run then return end
						Log("switches: Undo, " .. (offKey and State(offKey) or "-") .. "; " ..
							(onKey and State(onKey) or "-") .. (", Balanced's own: %s %s, %s %s"):format(
							tostring(offKey), tostring(offKey and native[offKey]), tostring(onKey),
							tostring(onKey and native[onKey])))
						local mine = row.Switches()
						Verdict(next(mine) == nil and not row.UndoButton:IsShown(), "Undo: switches forgotten, Undo gone")
						if offKey and native[offKey] ~= nil then
							Verdict(ns.ShowMeOn(offKey) == native[offKey], offKey .. ": Undo puts Balanced's own back")
						end
						if onKey and native[onKey] ~= nil then
							Verdict(ns.ShowMeOn(onKey) == native[onKey], onKey .. ": Undo puts Balanced's own back")
						end
						run.switchBack()
						C_Timer.After(1.5, function()
							if not run then return end
							Verdict(ns.ActiveProfile() == yours, "back on your profile, " .. tostring(yours))
							Next()
						end)
					end)
				end)
			end)
		end)
	end
	-- Every switch (the user's rule 2026-11-22: every feature has one): Subtle
	-- picked by its card, then each tile shown and each Also in link: its
	-- switch shown (a link whose page has none: logged), clicked over and back,
	-- live with it; what else moved logged (Fight Recap's must leave Damage
	-- Vision be). Undo, then your level back, Subtle's saved changes put back.
	steps[#steps + 1] = Want("everyswitch") and function(Next)
		local cards, level = ns.WelcomeCards and ns.WelcomeCards() or {}, {}
		for i, each in ipairs(ns.WELCOME_LEVELS) do level[each.profile or ns.DEFAULT_PROFILE] = cards[i] end
		local yours, subtle = ns.ActiveProfile(), level.Subtle
		if not subtle or yours == "Subtle" then
			Log(("everyswitch: not tried (Subtle card %s, active %s)"):format(tostring(subtle ~= nil), tostring(yours)))
			return Next()
		end
		local saved = ns.db.profiles and ns.db.profiles.Subtle
		saved = saved and DeepCopy(saved) or false
		local function Back()
			if row.ForgetSwitches then row:ForgetSwitches() end
			if level[yours] then level[yours]:Click() else ns.SetProfile(yours) end
			ns.db.profiles.Subtle = saved or nil
			ns.db.fadeUI = false
		end
		run.switchBack = Back
		-- (All picked: every tile and link up)
		for _, g in ipairs(Each(window, function(f) return f.group ~= nil and f.GetObjectType and f:IsShown() end)) do
			if g.group.key == "all" then g:Click() end
		end
		subtle:Click()
		ns.db.fadeUI = false
		C_Timer.After(1.5, function()
			if not run then return end
			local AVOID = { shoulder = true, fadeUI = true }
			local items, keys = {}, {}
			for _, b in ipairs(row.ShelfTiles()) do
				if b:IsShown() then
					Verdict(b.switch ~= nil and b.switch:IsShown(), b.demo.key .. ": its tile has a switch")
					if b.switch and b.switch:IsShown() and not AVOID[b.demo.key] then items[#items + 1] = b end
					keys[#keys + 1] = b.demo.key
				end
			end
			for _, a in ipairs(row.ShelfLinks) do
				if a:IsShown() then
					local pageKeys = ns.PageSwitchKeys and ns.PageSwitchKeys(a.link.page)
					-- (an empty list for a page with none)
					if pageKeys and #pageKeys > 0 then
						Verdict(a.switch:IsShown(), a.link.page .. ": its link has a switch (" ..
							table.concat(pageKeys, ", ") .. ")")
						if a.switch:IsShown() then items[#items + 1] = a end
					else
						Log("everyswitch: " .. a.link.page .. ": its page has no switch, a plain link")
					end
					keys[#keys + 1] = a.demo.key
				end
			end
			Log(("everyswitch: on %s, %d to flip"):format(tostring(ns.ActiveProfile()), #items))
			local function States()
				local out = {}
				for _, key in ipairs(keys) do out[key] = ns.ShowMeOn(key) end
				return out
			end
			local i = 0
			local function One()
				if not run then return end
				i = i + 1
				local b = items[i]
				if not b then
					row.UndoButton:Click()
					C_Timer.After(0.5, function()
						if not run then return end
						-- (its first only: Switches gives mine and undo)
						local mine = row.Switches()
						Verdict(next(mine) == nil, "everyswitch: Undo forgets them")
						run.switchBack = nil
						Back()
						C_Timer.After(1.5, function()
							if not run then return end
							Verdict(ns.ActiveProfile() == yours, "everyswitch: back on your profile, " .. tostring(yours))
							Next()
						end)
					end)
					return
				end
				local key, was, before = b.demo.key, ns.ShowMeOn(b.demo.key), States()
				b.switch:Click()
				local now, after = ns.ShowMeOn(key), States()
				local moved = {}
				for k, v in pairs(after) do
					if k ~= key and v ~= before[k] then moved[#moved + 1] = k end
				end
				table.sort(moved)
				Log(("everyswitch: %s %s -> %s, switch %s; also moved: %s"):format(key, tostring(was), tostring(now),
					tostring(b.switch.on), #moved > 0 and table.concat(moved, ", ") or "none"))
				Verdict(now ~= was and b.switch.on == now, key .. ": its switch turns it " .. (was and "off" or "on"))
				if key == "recap" and not now then
					Verdict(after.damage == before.damage, "recap: off leaves Damage Vision as it was")
				end
				C_Timer.After(0.3, function()
					if not run then return end
					b.switch:Click()
					Verdict(ns.ShowMeOn(key) == was and b.switch.on == was, key .. ": clicked again, back as it was")
					C_Timer.After(0.3, One)
				end)
			end
			One()
		end)
	end
	steps[#steps + 1] = function(Next)
		row.SetShelfOpen(false)
		Verdict(math.abs(window:GetHeight() - closedH) < 1, ("closed: the window back to %.0f"):format(closedH))
		Verdict(ns.db.welcomeShelf.open == nil, "closed saved")
		if run.savedWas then row.SetShelfOpen(true) end
		Log("played: " .. table.concat(run.played, ", "))
		Log("blocked: " .. (#run.blocked > 0 and table.concat(run.blocked, "; ") or "none"))
		-- (Every tile's result, one line each, the level they were tried on.)
		Log(("results on %s:"):format(tostring(ns.ActiveProfile())))
		for _, b in ipairs(row.ShelfTiles()) do
			local key = b.demo.key
			if run.results[key] then
				Log(("  result %s [tag \"%s\"]: %s"):format(key, tostring(b.tag:GetText()), run.results[key]))
			end
		end
		Next()
		Finish(false)
	end
	return steps
end

local built -- (step 1's list, for step 2)

ns.TestKit.Define({
	name = "shelf",
	key = "shelfTest",
	title = "Shelf test",
	about = "the welcome window's See all shelf: size, hover, groups, search, every tile, switches, tour, links",
	needs = "Out of a fight, standing still (the camera tiles end when you move)",
	cineMode = true, -- (Start in CineMode off for the run, not the CineMode key: see above)
	files = { "Profiles/Welcome.lua", "Profiles/ShowMe.lua", "Style/StyleDemos.lua" },
	setup = function(r)
		kit = r
		r:Keep("fadeUI", ns.db.fadeUI == true)
	end,
	putBack = function(extra)
		if run then
			Finish(true)
			kit = nil
			return "the tiles stopped, your level and its settings back"
		end
		kit = nil
		if extra.fadeUI ~= nil and extra.fadeUI ~= "<nil>" and ns.db.fadeUI ~= extra.fadeUI then
			ns.db.fadeUI = extra.fadeUI
			if ns.RestartTimers then ns.RestartTimers() end
			return "Start in CineMode back to " .. tostring(extra.fadeUI)
		end
		return "nothing left to put back"
	end,
	steps = {
		{ key = "open", title = "the welcome window opened", handsOff = true, run = function(r)
			kit = r
			-- (The new welcome window (Forever, retail) since 2026-12-08 has no shelf:
			-- Dev/WelcomeWinTest.lua tests it. Classic Era keeps it.)
			r:Require(not (ns.WelcomeForever and ns.WelcomeForever.Default), "the old welcome window: the new one (Forever, retail) has no See all shelf (welcomewin tests it)")
			-- (Words: tile keys and parts; numbers are the kit's steps.)
			local words = {}
			for word in (r.arg or ""):gmatch("%S+") do
				if not word:match("^%d+$") and word ~= "full" then words[#words + 1] = word end
			end
			local why
			built, why = Build(#words > 0 and table.concat(words, " ") or nil)
			if not built then return r:Fail("not started: " .. tostring(why)) end
			local parts = 0
			for _, part in ipairs(built) do if part then parts = parts + 1 end end
			r:Pass(("%d parts lined up"):format(parts))
		end },
		{ key = "shelf", title = "every part in turn: stand still, hands off", handsOff = true, run = function(r)
			kit = r
			if not (built and run) then return r:Skip("step 1 didn't open the shelf") end
			local list = built
			built = nil
			Steps(r, list)
			if run then Finish(false) end
		end },
	},
})

-- /cine debug calmhp: after the Calm Timer ends, your player frame's health
-- is hidden for about half a second and then comes back (a player's report,
-- 2026-12-18, CineMode on). Self-running: CineMode on, then ONE real action
-- (hit a mob, finish the fight), and every frame from the fight's end until
-- the Calm Timer has been over 8 s is watched, with your own settings.
--
-- What it logs (a line each time the picture changes, with the seconds since
-- the fight ended and since the Calm Timer ended): the player frame entry's
-- fade (entry.alpha, curveDrawn, its target), the frame's own alpha and its
-- health bar's (secret reads are shown as secret), the Calm Timer's cause,
-- and each health / power event of yours (the "recovering" window that holds
-- the frame up is counted from them).
-- Verdict: a stretch where the frame read plain and ~0 (hidden), after it had
-- been up, and then up again = the flash. Any is a FAIL, with how long it
-- was hidden, how long after the Calm Timer ended, and the events either side.
-- Into CinematicDB.calmHpTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local AFTER = 8 -- seconds watched after the Calm Timer is over
local CAP = 150 -- the whole watch, seconds from the fight's end
local REGEN_CAP = 240 -- the regen step's (health coming back by itself)
local QUIET = 15 -- the regen step ends this long after your last health change
local PAIR = 2 -- seconds: a frame that goes down and is moving again this soon is the flash

local function Readable(v)
	return type(v) == "number" and not (issecretvalue and issecretvalue(v))
end
local function Num(v)
	if v == nil then return "nil" end
	if issecretvalue and issecretvalue(v) then return "secret" end
	if type(v) == "number" then return ("%.2f"):format(v) end
	return tostring(v)
end
local function Alpha(frame)
	if not frame then return "none" end
	local ok, a = pcall(frame.GetAlpha, frame)
	return ok and a or "error"
end
local function PlayerEntry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == "PlayerFrame" then return entry end
	end
end
local function HealthBar()
	local f = _G.PlayerFrame
	local content = f and f.PlayerFrameContent
	local main = content and content.PlayerFrameContentMain
	local box = main and main.HealthBarsContainer
	return box and box.HealthBar
end

local function Watch(r, mode)
			if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
	if mode == "regen" then
		-- (The player's settings, Papyrus 2026-12-18: Calm Timer 5 s, healthy 3 s after, and the out-of-combat
		-- column linked to After combat, so the player frame is up while health is under the 99% share.)
		r:Set("calmTime", 5)
		r:Set("calmFullAfter", 3)
		r:Set("prHealthPlayerLinkAlways", true)
		ns.BumpSettings()
		r:Log(("shares for the player frame's health: in combat %s, after combat %s, out of combat %s"):format(
			tostring(ns.PrColumnShare(ns.db, "prHealthPlayer", 1)), tostring(ns.PrColumnShare(ns.db, "prHealthPlayer", 2)),
			tostring(ns.PrColumnShare(ns.db, "prHealthPlayer", 3))))
	end
			local entry = PlayerEntry()
			if not entry then return r:Skip("no PlayerFrame entry in ns.managed") end
			local bar = HealthBar()
			r:Log(("frame %s, its own alpha followed %s, every frame %s, health bar %s"):format(
				tostring(entry.name), tostring(entry.ownAlpha or false), tostring(ns.syncEveryFrame or false),
				tostring(bar ~= nil)))
			if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
			-- (q9c32: this wait sat 3 min, the user skipped it; which cause held it open was not logged.)
			local began, loggedAt = GetTime(), 0
			r:WaitFor("Waiting for any Calm Timer to end first (40 s at most)", { handsOff = true,
				check = function()
					local cause, since = ns.AfterFightCause()
					if GetTime() - loggedAt >= 5 then
						loggedAt = GetTime()
						r:Log(("pre-wait %d s: cause %s, %s s, in a fight %s, recovering %s"):format(
							math.floor(GetTime() - began), tostring(cause), Num(since),
							tostring(InCombatLockdown()), tostring(ns.IsPlayerRecovering and ns.IsPlayerRecovering())))
					end
					return not cause or GetTime() - began > 40
				end })
			if ns.AfterFightCause() then
				r:Log("the Calm Timer was still open after 40 s: " .. tostring(ns.AfterFightCause()) .. "; going on")
			end
			r:Sleep(1)
			r:Log(("before: entry fade %s, curve %s, frame alpha %s, health bar alpha %s, shown %s, health %s / %s"):format(
				Num(entry.alpha), tostring(entry.curveDrawn or false), Num(Alpha(entry.frame)), Num(Alpha(bar)),
				tostring(ns.Flag(entry.frame:IsShown())), Num(UnitHealth("player")), Num(UnitHealthMax("player"))))
			if not Steps.Need(r, "fight", { ask = mode == "regen"
				and "Fight a mob until you are a LITTLE hurt (not low), then finish it. Do not heal: your health comes back by itself."
				or "Kill mobs as you normally do and end the fight with LOW health (the player's case). Do not heal." }) then
				return r:Skip("you couldn't fight")
			end

			-- The watch: starts while the fight is on, so its end is seen.
			local fightEnd, calmEnd = nil, nil
			local log, events = {}, {}
			local lastSig
			local state = { eases = {}, lastWrite = "-", dipWrites = 0, everUp = false, hiddenFrames = 0, hiddenSince = nil, flashes = {}, frames = 0 }
			local function Rel(now)
				return ("%+.2f/%s"):format(now - (fightEnd or now),
					calmEnd and ("%+.2f"):format(now - calmEnd) or "-")
			end
			local ev = CreateFrame("Frame")
			ev:RegisterUnitEvent("UNIT_HEALTH", "player")
			ev:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
			local lastHealthAt = GetTime()
			ev:SetScript("OnEvent", function(_, event)
				local now = GetTime()
				if event == "UNIT_HEALTH" then lastHealthAt = now end
				events[#events + 1] = { now, event }
				if #events <= 400 then log[#log + 1] = ("%s  event %s"):format(Rel(now), event) end
			end)
			-- Every write to the frame's and its health bar's alpha, even two in one frame
			-- (the per-frame read below sees only the last): a plain value near 0 is
			-- logged with its caller, a secret one counted. Hooks stay for the session,
			-- so they only count while `hooking` is set.
			local writes = { plain0 = 0, secret = 0, other = 0 }
			local hooking = true
			local function Hook(frame, what)
				if not frame or not frame.SetAlpha then return end
				hooksecurefunc(frame, "SetAlpha", function(_, value)
					if not hooking or not fightEnd then return end
					if issecretvalue and issecretvalue(value) then
						state.lastWrite = "S"
						writes.secret = writes.secret + 1
					elseif type(value) == "number" and value < 0.05 then
						state.lastWrite = Num(value)
						writes.plain0 = writes.plain0 + 1
						if writes.plain0 <= 40 then
							log[#log + 1] = ("%s  WRITE %s alpha %s by %s"):format(Rel(GetTime()), what, Num(value),
								ns.Stack and ns.Stack(1, 8, 0) or "?")
						end
					else
						state.lastWrite = Num(value)
						writes.other = writes.other + 1
					end
				end)
			end
			Hook(entry.frame, "PlayerFrame")
			Hook(bar, "health bar")
			-- (The user, 2026-12-18: the shots must show the HP. The player frame is hidden by design after
			-- the fight, and its alpha and health read secret, so a plain bar of our own at the top of the
			-- screen is fed your health each frame (a status bar takes secret numbers): in every shot,
			-- whatever the player frame is doing. Test only: made now, gone at the end of the watch.)
			local hp = CreateFrame("StatusBar", nil, UIParent, "BackdropTemplate")
			hp:SetSize(420, 26)
			hp:SetPoint("TOP", UIParent, "TOP", 0, -90)
			hp:SetFrameStrata("FULLSCREEN_DIALOG")
			hp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
			hp:SetStatusBarColor(0.1, 0.8, 0.2, 1)
			local hpBack = hp:CreateTexture(nil, "BACKGROUND")
			hpBack:SetAllPoints()
			hpBack:SetColorTexture(0, 0, 0, 0.8)
			local hpText = hp:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
			hpText:SetPoint("CENTER")
			local hpSays = pcall(function() hp:SetMinMaxValues(0, UnitHealthMax("player")) hp:SetValue(UnitHealth("player")) end)
			r:Log("reference health bar for the shots: " .. (hpSays and "drawn" or "refused the secret health numbers"))
			-- (The Frame log on the player frame (/cine why's log, UI/WhyChanges.lua), open for the whole
			-- watch: each of its lines carries the fight flag and Calm Timer it read; the sampler below
			-- keeps its own history of the same two, and the check at the end compares them. 2026-12-18.)
			local hist, rises, histFight, histCause, histFade = {}, {}, nil, "?", nil
			local logOpen = false
			if ns.ShowChanges and ns.WhyCopyText and ns.why and ns.why.RowKey then
				logOpen = ns.ShowChanges({ key = ns.why.RowKey(entry), title = "Player frame", entry = entry }, true) and true or false
			end
			r:Log("Frame log opened on the player frame: " .. tostring(logOpen))
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				local now = GetTime()
				pcall(function()
					hp:SetMinMaxValues(0, UnitHealthMax("player"))
					hp:SetValue(UnitHealth("player"))
					hpText:SetFormattedText("HP %d / %d", UnitHealth("player"), UnitHealthMax("player"))
				end)
				state.frames = state.frames + 1
				local fighting = InCombatLockdown()
				if fighting and fightEnd then
					-- (Another fight: the watch is over, the Calm Timer starts again.)
					state.refought = now
				end
				if not fighting and not fightEnd then fightEnd = now end
				local cause = ns.AfterFightCause()
				if fightEnd and not cause and not calmEnd then calmEnd = now end
				if (fighting and true or false) ~= histFight or cause ~= histCause then
					histFight, histCause = fighting and true or false, cause
					hist[#hist + 1] = { t = now, fight = histFight, cause = cause }
				end
				if Readable(entry.alpha) then
					if histFade and histFade < 0.99 and entry.alpha >= 0.99 then rises[#rises + 1] = now end
					histFade = entry.alpha
				end
				-- (What the screen gets is the LAST write before it draws: a plain part-way value the
				-- game's curve then writes over, in the same call, never shows (q7130: 37 such
				-- writes, each followed by the curve's secret one). So a dim frame is a sample
				-- whose last write is still plain part-way.)
				-- (The ease: our own fade of the game's curve answer. n > 0: the frame is moving, up or
				-- down. A down and an up close together is the flash: the player's report.)
				local easeN = entry.ease and entry.ease.n or 0
				if easeN > 0 and not state.easeSince then
					state.easeSince = now
				elseif easeN == 0 and state.easeSince then
					state.eases[#state.eases + 1] = { from = state.easeSince, to = now }
					state.easeSince = nil
				end
				local lastPlain = tonumber(state.lastWrite)
				if calmEnd and lastPlain and lastPlain >= 0.05 and lastPlain < 0.95 then state.dipWrites = state.dipWrites + 1 end
				local a = Alpha(entry.frame)
				local hidden = Readable(a) and a < 0.05
				local up = not hidden
				if hidden and fightEnd then state.hiddenFrames = state.hiddenFrames + 1 end
				if fightEnd then
					if up then
						state.everUp = true
						if state.hiddenSince then
							local long = now - state.hiddenSince
							state.flashes[#state.flashes + 1] = { at = state.hiddenSince, long = long,
								afterCalm = calmEnd and (state.hiddenSince - calmEnd) or nil }
							state.hiddenSince = nil
						end
					elseif state.everUp and not state.hiddenSince then
						state.hiddenSince = now
					end
				end
				local sig = ("fade %s curve %s target %s | frame %s bar %s shown %s | ease n %s | last write %s | calm %s%s"):format(
					Num(entry.alpha), tostring(entry.curveDrawn or false), Num(entry.fadeTarget), Num(a), Num(Alpha(bar)),
					tostring(ns.Flag(entry.frame:IsShown())), tostring(entry.ease and entry.ease.n or "-"), state.lastWrite, tostring(cause), fighting and " FIGHT" or "")
				if sig ~= lastSig and #log <= 900 then
					lastSig = sig
					log[#log + 1] = ("%s  %s"):format(Rel(now), sig)
				end
			end)
			local function Stop()
				hooking = false
				if logOpen then ns.HideChanges() end
				hp:Hide()
				watch:SetScript("OnUpdate", nil)
				ev:UnregisterAllEvents()
			end
			Steps.Need(r, "outOfFight", { ask = "Finish the fight; then hands off, stand still, mouse off your frames." })
			local _, healthNow = r:WaitFor("Is your health bar LOW or FULL now? (your answer is logged)",
				{ buttons = { "Low", "Full" } })
			r:Log("you said your health is: " .. tostring(healthNow))
			r:WaitFor("Starting the watch", { handsOff = true, check = function() return fightEnd ~= nil end })
			r:Log(("the fight ended; Calm Timer %s s, ends early when healthy: %s"):format(
				tostring(ns.db.calmTime), tostring(ns.db.calmEndsAtFull)))
			-- (Hands off. Shots around the Calm Timer's end, as many as the pacing allows: a frame
			-- that dims and comes back shows in one if it lasts. Every one is opened afterwards.)
			r:Prompt("Watching your health after the fight (hands off, mouse off your frames)", nil, 200, nil, true)
			local shots, cap = 0, mode == "regen" and REGEN_CAP or CAP
			while not state.refought and GetTime() - fightEnd <= cap
				and not (calmEnd ~= nil and GetTime() - calmEnd > AFTER
					and (mode ~= "regen" or GetTime() - lastHealthAt > QUIET)) do
				local sinceEnd = GetTime() - fightEnd
				if mode == "calm" and shots < 6 and sinceEnd >= (ns.db.calmTime or 30) - 1.5 then
					shots = shots + 1
					r:Shot(("calm end %+.1f s"):format(sinceEnd - (ns.db.calmTime or 30)))
				elseif mode == "regen" and shots < 12 and calmEnd and not state.refought then
					-- (Run 6, qbba8: the frame's ease moved again every ~2 s as health came back, and the
					-- alpha reads secret, so only a picture says if it shows. Back to back, as the pacing
					-- allows: most land inside a move. The label says whether one was under way.)
					shots = shots + 1
					local moving = state.easeSince ~= nil
					r:Shot(("regen %+.1f s, ease %s"):format(sinceEnd, moving and "moving" or "still"))
					r:Log(("shot %d: ease was %s before, %s after"):format(shots, moving and "moving" or "still",
						state.easeSince ~= nil and "moving" or "still"))
				else
					r:Sleep(0.1)
				end
			end
			local frameLogText, frameLogLines
			if logOpen then
				-- (The event lines, UI/WhyChanges.lua 2026-12-19: the fight ended and the Calm Timer started and
				-- ended during the watch, so each has its line, and the panel shows them.)
				if not state.refought and calmEnd then
					ns.RedrawChanges()
					r:Shot("the Frame log's event lines")
					local said = ns.WhyCopyText() or ""
					for _, words in ipairs({ "--- Fight ended ---", "--- Calm Timer started (after a fight) ---", "--- Calm Timer ended" }) do
						r:Verdict(said:find(words, 1, true) ~= nil, "the Frame log has its event line: " .. words)
					end
				end
				frameLogText = ns.WhyCopyText()
				frameLogLines = ns.ChangeLog()
			end
			Stop()
			for _, line in ipairs(log) do r:Log(line) end
			r:Log(("watched %d frames; %d health/power events; fight ended at +0, Calm Timer ended %s"):format(
				state.frames, #events, calmEnd and ("%.1f s after"):format(calmEnd - fightEnd) or "never"))
			r:Log(("alpha writes after the fight: plain ~0 %d, secret %d, other %d"):format(writes.plain0, writes.secret, writes.other))
			-- (The Frame log's own lines against this sampler. ns.WhyCopyText is the text Copy log gives. The log is
			-- closed by Stop, but what it recorded is read from its lines, kept; the text is built first below.)
			if logOpen and frameLogText then
				for line in (frameLogText .. "\n"):gmatch("([^\n]*)\n") do r:Log("copy log: " .. line) end
			end
			if logOpen and frameLogLines then
				local function Agrees(from, to, fight, cause)
					-- (Some sampler state, held at any moment within 0.15 s of the line's time, that says the same.)
					for i, h in ipairs(hist) do
						local upto = hist[i + 1] and hist[i + 1].t or math.huge
						if h.t <= to + 0.15 and upto > from - 0.15 and h.fight == fight and h.cause == cause then return true end
					end
					return false
				end
				local checked, bad, planes = 0, 0, 0
				for _, it in ipairs(frameLogLines) do
					if it.start then
						checked = checked + 1
						local e = it.finish or it.start
						local okStart = Agrees(it.at, it.at, it.start.fight, it.start.calm)
						local okEnd = Agrees(it.lastAt, it.lastAt, e.fight, e.calm)
						if not (okStart and okEnd) then
							bad = bad + 1
							r:Log(("MISMATCH line %s at %+.2f s: log says fight %s calm %s -> fight %s calm %s; sampler had none like it then"):format(
								tostring(it.text), it.at - (fightEnd or it.at), tostring(it.start.fight), tostring(it.start.calm),
								tostring(e.fight), tostring(e.calm)))
						end
					end
					if it.text and it.text:find("100%%") and it.start then planes = planes + 1 end
				end
				r:Log(("frame log: %d lines with a context, %d disagree with the sampler; %d plain 100%% lines; sampler: %d state changes, %d rises of the fade to 1.00"):format(
					checked, bad, planes, #hist, #rises))
				r:Verdict(checked > 0, "the Frame log recorded lines with a context during the watch (" .. checked .. ")")
				r:Verdict(bad == 0, ("the Frame log's fight / Calm Timer fields agree with the sampler's (%d of %d lines differ)"):format(bad, checked))
				-- (The player frame's own alpha reads secret, so a rise of OUR fade to 1.00 is the sampler's entry.alpha: each
				-- one must have a plain 100% line within 0.5 s. None in the watch: said, not failed.)
				for _, t in ipairs(rises) do
					local found = false
					for _, it in ipairs(frameLogLines) do
						if it.text and it.text:find("100%%") and it.at - 0.5 <= t and it.lastAt + 0.5 >= t then found = true end
					end
					r:Verdict(found, ("a plain 100%% line in the Frame log where the sampler's fade reached 1.00 (%+.2f s)"):format(t - (fightEnd or t)))
				end
				if #rises == 0 then r:Log("the fade never rose to 1.00 in the watch: the 100% line check was not exercised") end
			elseif not logOpen then
				r:Log("the Frame log could not be opened: its context was not checked")
			end
			if state.refought then return r:Skip("another fight started during the watch") end
			if not calmEnd then return r:Skip("the Calm Timer never ended within " .. cap .. " s") end
			r:Verdict(state.everUp, "the frame was up after the fight (else nothing could flash)")
			for _, f in ipairs(state.flashes) do
				r:Log(("FLASH: hidden %.2f s starting %.2f s %s the Calm Timer's end, then up again"):format(
					f.long, math.abs(f.afterCalm or 0), (f.afterCalm or 0) >= 0 and "after" or "before"))
			end
			-- (q532e: the alpha reads secret all the time, even at full health, since our own
			-- fade writes it from a secret (rule forever.alpha.secret-sticks): a plain-0 read
			-- never comes, so this is a note, not a verdict. The WRITE lines are the evidence.)
			r:Log(("frame read plain 0 for %d frame(s) after the fight (0 is normal: the read is secret)"):format(state.hiddenFrames))
			r:Verdict(#state.flashes == 0, ("the player frame never went hidden and came back after the fight: %d flash(es)"):format(#state.flashes))
			r:Log(("last write %s; frames whose last write was plain part-way after the Calm Timer's end: %d (you said %s)"):format(
				state.lastWrite, state.dipWrites, tostring(healthNow)))
			-- (The regen step: every stretch the frame was moving (our ease of the game's curve), and
			-- when your health changed. Health coming back crosses the 99% share once: one move, out.
			-- A move that follows another within PAIR seconds is down-then-up: the player's flash.)
			if state.easeSince then state.eases[#state.eases + 1] = { from = state.easeSince, to = GetTime() } end
			for i, e in ipairs(state.eases) do
				r:Log(("ease %d: moving %+.2f s .. %+.2f s after the fight (%.2f s long)"):format(i, e.from - fightEnd, e.to - fightEnd, e.to - e.from))
			end
			local pairsFound = 0
			for i = 2, #state.eases do
				if state.eases[i].from - state.eases[i - 1].to < PAIR then
					pairsFound = pairsFound + 1
					r:Log(("FLASH PAIR: moved at %+.2f s, again %.2f s after it stopped (%+.2f s)"):format(
						state.eases[i - 1].from - fightEnd, state.eases[i].from - state.eases[i - 1].to, state.eases[i].from - fightEnd))
				end
			end
			if mode == "regen" then
				-- (Run 7, qb92d, its shots: the ease restarts on every health tick and the frame stayed fully up in
				-- each shot taken inside a move (835..863 HP), hiding ~1.5 s after full. A move is NOT a dip, so
				-- pairs are a note; what shows is judged from the shots, with the HP bar in them.)
				r:Log(("note: %d ease move(s), %d close pair(s) (health ticks restart the ease; look at the shots); last health change %.1f s before the end"):format(
					#state.eases, pairsFound, GetTime() - lastHealthAt))
			end
			if healthNow == "Low" and mode == "calm" then
				r:Verdict(state.dipWrites == 0, ("health low: no frame was left dim by a plain part-way write after the Calm Timer's end (%d)"):format(state.dipWrites))
			end
end

-- (Papyrus, 2026-12-19: it happens while drinking or eating, health often high, mana 50-70%. No run had drunk
-- anything: the watch above starts from a fight. Here no fight: the player's shares, one click once drinking, then
-- shots back to back with plain health and mana bars in them, the ease moves, and the Frame log's own lines.)
-- (The user, 2026-12-19: "retry on a high level player where drinking takes longer, could be a timing issue". So
-- the whole drink is watched, and every write to the frame's alpha, which sees what falls between two shots.)
local DRINK_CAP = 60 -- seconds watched at most
local DRINK_FULL = 8 -- seconds after mana reads full (only when the game lets it be read)
local DRINK_SHOTS = 40

local function RefBar(y, r2, g, b)
	local bar = CreateFrame("StatusBar", nil, UIParent)
	bar:SetSize(420, 26)
	bar:SetPoint("TOP", UIParent, "TOP", 0, y)
	bar:SetFrameStrata("FULLSCREEN_DIALOG")
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(r2, g, b, 1)
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.8)
	bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	bar.text:SetPoint("CENTER")
	return bar
end

local function Drink(r)
	if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
	r:Set("calmTime", 5)
	r:Set("calmFullAfter", 3)
	r:Set("prHealthPlayerLinkAlways", true)
	r:Set("prPowerPlayerAlways", 0.85)
	ns.BumpSettings()
	local entry = PlayerEntry()
	if not entry then return r:Skip("no PlayerFrame entry in ns.managed") end
	if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
	local hp, mana = RefBar(-90, 0.1, 0.8, 0.2), RefBar(-120, 0.1, 0.4, 0.9)
	local function Feed()
		pcall(function()
			hp:SetMinMaxValues(0, UnitHealthMax("player"))
			hp:SetValue(UnitHealth("player"))
			hp.text:SetFormattedText("HP %d / %d", UnitHealth("player"), UnitHealthMax("player"))
			-- (Power type 0 = mana whatever the form: q3fd5, a druid's cat energy read as "Mana 11 / 100".)
			mana:SetMinMaxValues(0, UnitPowerMax("player", 0))
			mana:SetValue(UnitPower("player", 0))
			mana.text:SetFormattedText("Mana %d / %d", UnitPower("player", 0), UnitPowerMax("player", 0))
		end)
	end
	local lastEvent, events, moves = {}, {}, {}
	local start, easeSince
	-- (Hooks stay for the session, so they only count while `start` is set and `hooking`.)
	local hooking, last, lastBy, seen, dim = true, "-", "", "-", 0
	local writes = { plain = 0, secret = 0 }
	local function Hook(frame)
		if not frame or not frame.SetAlpha then return end
		hooksecurefunc(frame, "SetAlpha", function(_, value)
			if not hooking or not start then return end
			if issecretvalue and issecretvalue(value) then
				last, lastBy = "S", ""
				writes.secret = writes.secret + 1
			else
				last = Num(value)
				writes.plain = writes.plain + 1
				-- (The caller's stack is built only for a low write: garbage.)
				lastBy = (type(value) == "number" and value < 0.5 and ns.Stack) and ns.Stack(1, 8, 0) or ""
			end
		end)
	end
	Hook(entry.frame)
	local watch = CreateFrame("Frame")
	local ev = CreateFrame("Frame")
	local function Stop()
		hooking = false
		watch:SetScript("OnUpdate", nil)
		ev:UnregisterAllEvents()
		hp:Hide()
		mana:Hide()
		ns.HideChanges()
	end
	Feed()
	watch:SetScript("OnUpdate", Feed)
	-- (qa617: clicked 4 s before the Calm Timer ended, mana 74% and full 6 s later: the frame was only ever up for
	-- the Calm Timer, never for mana under the 85% share. So: the Calm Timer over first, then a low start.)
	r:WaitFor("Waiting for the Calm Timer to end (don't fight)", { handsOff = true,
		check = function() return not ns.AfterFightCause() and not InCombatLockdown() end })
	local _, answer = r:WaitFor("Spend mana to UNDER HALF (the blue bar up top; health full), without fighting, THEN drink (eat too if you have food). No forms. Click only if the blue bar is still under half.",
		{ buttons = { "Drinking now", "Can't" } })
	if answer ~= "Drinking now" then
		Stop()
		return r:Skip("you couldn't drink")
	end
	if InCombatLockdown() then
		Stop()
		return r:Skip("in a fight")
	end
	r:Log("Calm Timer at the click: " .. tostring(ns.AfterFightCause()))
	local opened = ns.ShowChanges({ key = ns.why.RowKey(entry), title = "Player frame", entry = entry }, true)
	r:Log("Frame log opened on the player frame: " .. tostring(opened and true or false))
	start = GetTime()
	ev:RegisterUnitEvent("UNIT_HEALTH", "player")
	ev:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	ev:RegisterUnitEvent("UNIT_AURA", "player")
	ev:SetScript("OnEvent", function(_, event)
		local now = GetTime()
		-- (Power events can be many a second: one line per event kind per 0.3 s.)
		if now - (lastEvent[event] or 0) >= 0.3 and #events < 300 then
			lastEvent[event] = now
			events[#events + 1] = ("%+.2f  event %s"):format(now - start, event)
		end
	end)
	local lastSig
	watch:SetScript("OnUpdate", function()
		Feed()
		local now = GetTime()
		local easeN = entry.ease and entry.ease.n or 0
		if easeN > 0 and not easeSince then
			easeSince = now
		elseif easeN == 0 and easeSince then
			moves[#moves + 1] = { easeSince - start, now - start }
			easeSince = nil
		end
		local sig = ("fade %s curve %s target %s | frame %s shown %s | ease n %s | calm %s%s"):format(
			Num(entry.alpha), tostring(entry.curveDrawn or false), Num(entry.fadeTarget), Num(Alpha(entry.frame)),
			tostring(ns.Flag(entry.frame:IsShown())), tostring(easeN), tostring(ns.AfterFightCause()),
			InCombatLockdown() and " FIGHT" or "")
		-- (The last write seen at this read: a low plain one that no curve wrote over.)
		if last ~= seen and #events < 1500 then
			seen = last
			local n = tonumber(last)
			if n and n < 0.5 then dim = dim + 1 end
			events[#events + 1] = ("%+.2f  last write now %s %s"):format(now - start, last, lastBy)
		end
		if sig ~= lastSig and #events < 1500 then
			lastSig = sig
			events[#events + 1] = ("%+.2f  %s"):format(now - start, sig)
		end
	end)
	r:Prompt("Watching while you drink (hands off, mouse off your frames)", nil, 200, nil, true)
	local fullSince
	for _ = 1, DRINK_SHOTS do
		if InCombatLockdown() or GetTime() - start >= DRINK_CAP then break end
		local power, max = UnitPower("player", 0), UnitPowerMax("player", 0)
		if Readable(power) and Readable(max) and power >= max then
			fullSince = fullSince or GetTime()
			if GetTime() - fullSince >= DRINK_FULL then break end
		end
		r:Shot(("drink %+.1f s, ease %s"):format(GetTime() - start, easeSince and "moving" or "still"))
	end
	local text = ns.WhyCopyText()
	local refought = InCombatLockdown()
	Stop()
	for _, line in ipairs(events) do r:Log(line) end
	for i, m in ipairs(moves) do
		r:Log(("ease %d: moving %+.2f s .. %+.2f s (%.2f s long)"):format(i, m[1], m[2], m[2] - m[1]))
	end
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do r:Log("copy log: " .. line) end
	r:Log(("watched %.1f s; alpha writes to the player frame: plain %d, secret %d; times the last write seen was a plain value under 0.5: %d"):format(
		GetTime() - start, writes.plain, writes.secret, dim))
	if refought then return r:Skip("a fight started during the watch") end
	r:Verdict(lastEvent.UNIT_POWER_UPDATE ~= nil, "your mana changed while watched (the drink was seen); what shows is judged from the shots")
end

-- (The user, 2026-12-19: "can it show when we are drinking/eating too?" The Frame log looks the buffs up by the
-- names spells 430 and 433 have; only the game can say a drink's and food's buff are called that.)
local function Sip(r)
	local entry = PlayerEntry()
	if not entry then return r:Skip("no PlayerFrame entry in ns.managed") end
	if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
	for _, id in ipairs({ 430, 433 }) do
		r:Probe("name of spell " .. id, C_Spell.GetSpellName, id)
	end
	local function Said() return ns.WhyCopyText() or "" end
	local opened = ns.ShowChanges({ key = ns.why.RowKey(entry), title = "Player frame", entry = entry }, true)
	if not opened then return r:Skip("the Frame log could not be opened") end
	local _, answer = r:WaitFor("Drink something AND eat something (any drink, any food; full health and mana is fine). Click once you sit with both.",
		{ buttons = { "Drinking and eating", "Only drinking", "Only eating", "Can't" } })
	if answer == "Can't" then
		ns.HideChanges()
		return r:Skip("you couldn't drink or eat")
	end
	r:Sleep(0.6) -- (the lines are read four times a second)
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura then break end
		r:Fields("buff " .. i, { name = function() return aura.name end, id = function() return aura.spellId end })
	end
	ns.RedrawChanges()
	r:Shot("the Frame log while drinking or eating")
	local drank, ate = answer ~= "Only eating", answer ~= "Only drinking"
	if drank then r:Verdict(Said():find("--- Started drinking ---", 1, true) ~= nil, "the Frame log has its line: Started drinking") end
	if ate then r:Verdict(Said():find("--- Started eating ---", 1, true) ~= nil, "the Frame log has its line: Started eating") end
	r:WaitFor("Now hands off till the drink and food run out (about half a minute)", { handsOff = true,
		check = function()
			return not Said():find("Started", 1, true) or ((not drank or Said():find("--- Stopped drinking ---", 1, true) ~= nil)
				and (not ate or Said():find("--- Stopped eating ---", 1, true) ~= nil))
		end })
	if drank then r:Verdict(Said():find("--- Stopped drinking ---", 1, true) ~= nil, "the Frame log has its line: Stopped drinking") end
	if ate then r:Verdict(Said():find("--- Stopped eating ---", 1, true) ~= nil, "the Frame log has its line: Stopped eating") end
	ns.RedrawChanges()
	r:Shot("the Frame log after")
	for line in (Said() .. "\n"):gmatch("([^\n]*)\n") do r:Log("copy log: " .. line) end
	ns.HideChanges()
end

-- (q8b35: "Calm Timer ended early, back to full (20 s)" was cut off at the panel's edge. The longest lines, made
-- here by saying the Calm Timer's cause for a second; nothing to do in game.)
local function LongLines(r)
	local entry = PlayerEntry()
	if not entry then return r:Skip("no PlayerFrame entry in ns.managed") end
	if not Steps.Need(r, "outOfFight") then return r:Skip("in a fight") end
	if not ns.ShowChanges({ key = ns.why.RowKey(entry), title = "Player frame", entry = entry }, true) then
		return r:Skip("the Frame log could not be opened")
	end
	local real, cause, ago = ns.AfterFightCause, nil, nil
	ns.AfterFightCause = function() return cause, ago end
	r:Sleep(0.3)
	cause, ago = "resurrect", nil
	r:Sleep(0.3)
	cause, ago = "health", 5
	r:Sleep(0.3)
	ago = 0
	r:Sleep(0.3)
	cause, ago = nil, nil
	r:Sleep(0.3)
	ns.AfterFightCause = real
	ns.RedrawChanges()
	r:Sleep(0.3)
	local _, _, _, panel = ns.ChangeLog()
	local seen, cut = 0, 0
	for _, row in ipairs(panel.rows) do
		local text = row:IsShown() and row.who:GetText()
		if text and text:find("Calm Timer", 1, true) then
			seen = seen + 1
			local truncated = row.who:IsTruncated()
			if truncated then cut = cut + 1 end
			r:Log(("row '%s': %.0f tall, truncated %s"):format(text, row:GetHeight(), tostring(truncated)))
		end
	end
	r:Shot("the Frame log's longest lines")
	r:Verdict(seen >= 3 and cut == 0, ("the Calm Timer lines are whole: %d shown, %d cut off"):format(seen, cut))
	ns.HideChanges()
end

ns.TestKit.Define({
	name = "calmhp",
	key = "calmHpTest",
	title = "Player health after the Calm Timer",
	about = "your player frame's health stays hidden after the Calm Timer ends: no half-second flash back",
	needs = "The drink step: a high-level mana user with drinks, out of a fight. Other steps: a mob to hit once (any level), out of a fight; the regen step: a little hurt, then standing still for a few minutes",
	cineMode = true,
	gamepad = false,
	files = { "Frames.lua", "Core.lua" },
	context = function()
		return ("calmTime %s, calmEndsAtFull %s, calmFullAfter %s, fadeOutTime %s, fadeInTime %s, prHealthPlayer %s, prHealthPlayerFade %s, prFadeRange %s"):format(
			tostring(ns.db.calmTime), tostring(ns.db.calmEndsAtFull), tostring(ns.db.calmFullAfter),
			tostring(ns.db.fadeOutTime), tostring(ns.db.fadeInTime), tostring(ns.db.prHealthPlayer),
			tostring(ns.db.prHealthPlayerFade), tostring(ns.db.prFadeRange))
	end,
	steps = {
		{ key = "watch", title = "hit a mob once, then watch the health after the Calm Timer", run = function(r) return Watch(r, "calm") end },
		{ key = "regen", title = "the player's rules: a little hurt, health coming back out of a fight", run = function(r) return Watch(r, "regen") end },
		{ key = "drink", title = "drinking with full health and about half mana, out of a fight", run = Drink },
		{ key = "sip", title = "the Frame log's drinking and eating lines", run = Sip },
		{ key = "longlines", title = "the Frame log's longest lines fit (hands off)", run = LongLines },
	},
})

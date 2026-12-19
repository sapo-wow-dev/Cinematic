-- /cine debug rulewords: one run on the Show in rule words for travel and you
-- (moving, autorun, rpwalk, swimming, flying, gliding, afk, outdoors,
-- resting, stealthed, sitting, interacting). A kit test (Dev/TestKit.lua):
-- steps on screen, each waiting as long as it takes; the kit's Skip step
-- button passes a step you can't do, Stop (or the command again) stops it.
-- Words: "minimap" runs Part A without the city (steps 1-4 and 8), "glide"
-- (retail) the Gliding button read off the editor's pieces, then a glide;
-- the steps not in it leave themselves out.
--   Part A, the player's case: the Minimap row's rule set to "not combat and
--   not autorun", and the Minimap page's own ways up (Keep open, the Reveal
--   boxes, quest givers, Questie, pings: MINIMAP_EXTRAS) off for the run, so
--   only the rule decides (all put back at the end; what holds the minimap
--   up is logged as it changes). CineMode on, the settings closed. Standing
--   still it shows; auto-run fades it (how soon after the key); stopping
--   brings it back; walking with W held keeps it; the same in a city; a
--   fight fades it.
--   Part B, the editor's dots: the test opens the Minimap row, you click its
--   Edit (the test keeps that row's editor), then close the settings: the
--   test opens the editor again on its own, its text box let go so your keys
--   move you, and again whenever it closes. Its Travel line is checked for
--   overlaps and shot, the Gliding button looked for (retail only), then each
--   word is turned on (held a second, else asked again) and off, its dot
--   timed against the word.
-- Logged every change, with seconds from the start: each word as the Minimap
-- row's rule reads it (ns.RuleFactsFor), the game's own answers behind them
-- (IsFlying, IsSwimming, UnitIsAFK, IsResting, IsStealthed, IsOutdoors,
-- IsIndoors, UnitOnTaxi, the glide, our moving / auto-run / walk follow, keys
-- held, the last emote, NPC windows shown, UnitExists("npc"); "secret" when
-- the game hides one), the editor's dots and the minimap's opacity. A RESULT
-- line per check (a PASS / FAIL verdict too), the kit's paced screenshots.
-- Steps: 1 still, 2 autorun, 3 stop, 4 walk, 5 city, 6 autorun-city, 7
-- stop-city, 8 fight (Part A), 9 editor, 10 moving, 11 autorun, 12 rpwalk,
-- 13 swimming, 14 flying, 15 flightpath, (retail only: 16 glide-button, in
-- the glide run only, 17 gliding,) then afk, outdoors, resting, stealthed,
-- sit-emote, sit-key, npc-vendor, npc-mail, npc-quest (16-24 on Forever,
-- 18-26 on retail; Tools/testscan.py lists them). The settings
-- the run changes put back by the kit at the end, or at the next login after
-- a /reload mid-run. Into CinematicDB.ruleWordsLog. Dev copy only
-- (CinematicDev.toc).
local _, ns = ...

local RULE = "not combat and not autorun"
local NEW = { "moving", "autorun", "rpwalk", "swimming", "flying", "gliding", "afk", "outdoors", "resting",
	"stealthed", "sitting", "interacting" } -- (interacting: npc till 2026-11-24)
local CONTEXT = { "combat", "taxi", "indoors", "city", "inn", "mounted", "dead" }
local NPC_FRAMES = { "MerchantFrame", "MailFrame", "GossipFrame", "QuestFrame", "TaxiFrame", "ItemTextFrame",
	"BankFrame", "ClassTrainerFrame", "AuctionFrame", "AuctionHouseFrame", "TradeFrame" }
local DOT_LAG = 1.0 -- seconds the editor's dot may take (it refreshes every half second)
local QUICK = 0.5 -- seconds: the most auto-run may take to start the minimap's fade
local STILL = 4 -- seconds standing still / walking by hand
local MOVED = 0.05 -- opacity: a change this big counts as a fade starting

-- The Minimap page's settings that bring the minimap up apart from its row
-- (Keep open's tracking and prey, the Reveal boxes, pings): off in the run.
local MINIMAP_EXTRAS = { "minimapKeepOpen", "minimapRevealNodes", "minimapRevealTurnIns", "minimapRevealAreas",
	"minimapRevealIcons", "minimapQuestGivers", "minimapQuestie", "minimapNodesByCursor", "minimapRevealOnPing" }
local HOLD = DOT_LAG + 0.2 -- seconds a word must stay on before the step asks for it off

local run -- this run's: { r (the kit's), at, words, raw, dots, ... }
local timingFade -- an auto-run step is timing the minimap's fade: Words reads the held facts
local autoRunKeyAt = -math.huge -- (the auto-run key, from a hook made once)

local function Say(text)
	if run and run.r then run.r:Log(("%.2f %s"):format(GetTime() - run.at, text)) end
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end
-- A game call's answer as text: "secret", "none" (no such call), "error".
local function Ask(fn, ...)
	if type(fn) ~= "function" then return "none" end
	local ok, a = pcall(fn, ...)
	if not ok then return "error" end
	if Secret(a) then return "secret" end
	return tostring(a and true or false)
end

local function CineOn()
	return ns.IsCineModeOn and ns.IsCineModeOn() and true or false
end
local function SetCine(on)
	if CineOn() ~= on and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		Say("  CineMode turned " .. (on and "ON" or "OFF") .. " by the test")
	end
end
local function SettingsOpen()
	return ns.SettingsPanelShown and ns.SettingsPanelShown() and true or false
end
local function EditorOpen()
	local editor = _G.CinematicRuleEditor
	return editor ~= nil and editor:IsShown() and true or false
end

-- The kit's box (its Skip step and Stop buttons with it): what to do now.
local function Prompt(text, sub)
	local r = run.r
	r:Prompt(text, sub ~= "" and sub or nil)
	Say("BOX " .. text .. (sub and sub ~= "" and (" / " .. sub) or ""))
end

-- A RESULT line, and the kit's verdict (ok nil: said only).
local function Result(key, ok, text)
	local mark = ok == nil and "" or ok and "PASS " or "FAIL "
	run.results[#run.results + 1] = mark .. key .. ": " .. text
	Say("RESULT " .. key .. ": " .. mark .. text)
	if ok ~= nil then run.r:Verdict(ok and true or false, key .. ": " .. text) end
end

-- (Taken by the step's loop: the kit's paced shot.)
local function Shot(label)
	run.shots[#run.shots + 1] = label
end

-- The minimap's opacity as you see it (nil: can't be read).
local function MinimapAlpha()
	local frame = _G.Minimap
	if not frame or not frame.GetEffectiveAlpha then return nil end
	local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
	if not ok or Secret(alpha) or type(alpha) ~= "number" then return nil end
	local okShown, shown = pcall(frame.IsVisible, frame)
	if okShown and not Secret(shown) and not shown then return 0 end
	return alpha
end

-- What holds the minimap up now: its rule, and the Minimap page's own ways
-- (as /cine why says them).
local function MinimapHeld(now)
	local held = {}
	local test = ns.RuleTest and ns.RuleTest("minimap")
	if test then
		local ok, on = pcall(test, ns.RuleFactsFor("minimap"))
		held[#held + 1] = "rule " .. (ok and (on and "shown" or "hidden") or "error")
	end
	if ns.IsKeepingMinimapForTracking then
		local ok, gathering, creatures = pcall(ns.IsKeepingMinimapForTracking, now)
		if not ok then held[#held + 1] = "tracking error"
		elseif gathering then held[#held + 1] = "gathering tracking" end
		if creatures then held[#held + 1] = "creature tracking" end
	end
	if ns.MinimapRevealWhy then
		local ok, revealed, names, fight, kind = pcall(ns.MinimapRevealWhy, now)
		if ok and revealed then
			held[#held + 1] = ("reveal %s (%s)%s"):format(tostring(kind), tostring(names),
				fight and ", held into the fight" or "")
		end
	end
	return table.concat(held, ", ")
end

-- The words, as the Minimap row's rule (and its editor's dots) read them.
local function Words()
	-- (Every word, a rule naming it or not: ns.factsUsed. As the Minimap row
	-- reads them: the Calm Timer as combat.)
	local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) or ns.InCalm()
	-- (RuleFactsAll works every word out now and drops the rows' 0.5 s hold
	-- (Frames.lua FACTS_SLOW_HOLD): called each sample, since badf2f0 the
	-- auto-run step saw the fade 0.03 s after the key, sooner than players
	-- get it. While an auto-run step times the fade: the held facts, as the
	-- rows read them; a word no rule uses keeps its last value then.)
	local held = timingFade and ns.RuleFactsFor
	local facts = held and ns.RuleFactsFor("minimap") or (ns.RuleFactsAll and ns.RuleFactsAll(fight)) or {}
	local out = {}
	local function Read(word)
		if held and facts[word] == nil and run and run.words then return run.words[word] or false end
		return facts[word] and true or false
	end
	for _, word in ipairs(NEW) do out[word] = Read(word) end
	for _, word in ipairs(CONTEXT) do out[word] = Read(word) end
	return out
end

-- The game's answers behind the words.
local function Raw()
	local raw = {
		IsFlying = Ask(_G.IsFlying), IsSwimming = Ask(_G.IsSwimming), UnitIsAFK = Ask(_G.UnitIsAFK, "player"),
		IsResting = Ask(_G.IsResting), IsStealthed = Ask(_G.IsStealthed), IsOutdoors = Ask(_G.IsOutdoors),
		IsIndoors = Ask(_G.IsIndoors), UnitOnTaxi = Ask(_G.UnitOnTaxi, "player"),
		IsPlayerMoving = Ask(_G.IsPlayerMoving), npcUnit = Ask(_G.UnitExists, "npc"),
		playerMoving = tostring(ns.playerMoving and true or false), autoRunning = tostring(ns.autoRunning and true or false),
		walkMode = tostring(ns.walking and true or false),
		IsAutoRunning = ns.IsAutoRunning and tostring(ns.IsAutoRunning() and true or false) or "none",
		IsRPWalking = ns.IsRPWalking and tostring(ns.IsRPWalking() and true or false) or "none",
		IsSitting = ns.IsSitting and tostring(ns.IsSitting() and true or false) or "none",
		held = ns.HeldMovementWhat and ns.HeldMovementWhat() or "-",
		emote = ns.lastEmote and tostring(ns.lastEmote.token) .. " via " .. tostring(ns.lastEmote.via) or "-",
	}
	local glide = "none"
	if C_PlayerInfo and C_PlayerInfo.GetGlidingInfo then
		local ok, gliding, canGlide = pcall(C_PlayerInfo.GetGlidingInfo)
		if not ok then glide = "error"
		elseif Secret(gliding) or Secret(canGlide) then glide = "secret"
		else glide = ("gliding %s, can %s"):format(tostring(gliding), tostring(canGlide)) end
	end
	raw.glide = glide
	local shown = {}
	for _, name in ipairs(NPC_FRAMES) do
		local frame = _G[name]
		if frame and frame.IsShown then
			local ok, on = pcall(frame.IsShown, frame)
			if ok and not Secret(on) and on then shown[#shown + 1] = name end
		end
	end
	raw.npcFrames = #shown > 0 and table.concat(shown, ",") or "-"
	return raw
end
local RAW_ORDER = { "IsFlying", "IsSwimming", "UnitIsAFK", "IsResting", "IsStealthed", "IsOutdoors", "IsIndoors",
	"UnitOnTaxi", "IsPlayerMoving", "glide", "playerMoving", "autoRunning", "walkMode", "IsAutoRunning",
	"IsRPWalking", "IsSitting", "held", "emote", "npcFrames", "npcUnit" }

-- The editor's word buttons (word -> button), found by their labels.
local function DotButtons()
	local editor = _G.CinematicRuleEditor
	if not editor or not ns.RulePieces then return {} end
	if run.dotsOf == editor and run.dotButtons then return run.dotButtons end
	local byLabel = {}
	for _, group in ipairs(ns.RulePieces()) do
		for _, piece in ipairs(group[3]) do
			-- (Not the Camera page's camera:<key> buttons: a camera named like a Travel word (AFK,
			-- Auto-run, RP Walk) would take its label over, aa3d0b2f.)
			if type(piece[1]) == "string" and type(piece[2]) == "string" and not piece[1]:find("^camera:") then
				byLabel[piece[2]] = piece[1]
			end
		end
	end
	local found = {}
	local function Walk(frame, depth)
		if depth > 6 then return end
		for _, child in ipairs({ frame:GetChildren() }) do
			if child.dot and child.GetText then
				local text = tostring(child:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
				local word = byLabel[text]
				if word then found[word] = child end
			end
			Walk(child, depth + 1)
		end
	end
	Walk(editor, 0)
	run.dotsOf, run.dotButtons = editor, found
	return found
end

-- Logs whatever changed; keeps each word's last change time and each dot's lag.
local function Watch(now)
	local words = Words()
	for word, on in pairs(words) do
		if run.words[word] ~= on then
			if run.words[word] ~= nil then Say(("word %s %s"):format(word, on and "ON" or "off")) end
			run.words[word], run.wordAt[word] = on, now
		end
	end
	local raw = Raw()
	for _, key in ipairs(RAW_ORDER) do
		if run.raw[key] ~= raw[key] then
			if run.raw[key] ~= nil then Say(("  game %s: %s"):format(key, raw[key])) end
			run.raw[key] = raw[key]
		end
	end
	local alpha = MinimapAlpha()
	local bucket = alpha and math.floor(alpha * 20 + 0.5) / 20
	if bucket ~= run.alphaLogged then
		run.alphaLogged = bucket
		Say(("  minimap opacity %s"):format(alpha and ("%.2f"):format(alpha) or "?"))
	end
	run.alpha = alpha
	local held = MinimapHeld(now)
	if held ~= run.heldLogged then
		run.heldLogged = held
		Say("  minimap: " .. (held ~= "" and held or "nothing of its own"))
	end
	local open = EditorOpen()
	if open ~= run.editorOpen then
		run.editorOpen = open
		Say("  rule editor " .. (open and "open" or "closed"))
		run.dotButtons = nil
	end
	local cine, settings = CineOn(), SettingsOpen()
	if cine ~= run.cineLogged or settings ~= run.settingsLogged then
		run.cineLogged, run.settingsLogged = cine, settings
		Say(("  CineMode %s, settings %s"):format(cine and "on" or "off", settings and "open" or "closed"))
	end
	if open then
		for word, button in pairs(DotButtons()) do
			local dot = button.dot:IsShown() and true or false
			if run.dots[word] ~= dot then
				local lag = now - (run.wordAt[word] or now)
				Say(("  dot %s %s (%s)"):format(word, dot and "ON" or "off", dot == words[word]
					and ("%.2f s after the word"):format(lag) or "the word says " .. tostring(words[word])))
				run.dots[word] = dot
				if dot == words[word] then
					run.dotLags[word] = run.dotLags[word] or {}
					table.insert(run.dotLags[word], { on = dot, lag = lag, at = now })
				end
			end
		end
	else
		run.dots = {}
	end
	return words
end

local function Fmt(t) return ("%.2f s"):format(t) end

-- Part A's measure of a fade: from fromAt, the minimap's opacity moving
-- down (fade out) or up (back), and how long till done.
local function FadeWatch(down, fromAt)
	return { down = down, from = fromAt, base = run.alpha }
end
local function FadeCheck(f, now)
	local a = run.alpha
	if not a or not f.base then return end
	if not f.startedAt and ((f.down and a <= f.base - MOVED) or (not f.down and a >= f.base + MOVED)) then
		f.startedAt = now
	end
	if not f.doneAt and ((f.down and a <= 0.05) or (not f.down and a >= 0.95)) then f.doneAt = now end
end

-- A step that turns a word on and then off (first = false: off, then on).
-- extra(step, words, now): more checks while it runs; result(step): more text.
local function Cycle(key, word, onText, offText, opts)
	opts = opts or {}
	return {
		key = key, part = "B", word = word, first = opts.first ~= false, onText = onText, offText = offText,
		extra = opts.extra, more = opts.more, sub = opts.sub,
	}
end

local function DotText(step)
	if not step.editorSeen then return nil, "dot not checked: the editor was closed" end
	local lags = run.dotLags[step.word] or {}
	local want, got = { step.first, not step.first }, {}
	local idx = 1
	for i = step.lagFrom or 1, #lags do
		if idx <= 2 and lags[i].on == want[idx] then got[idx] = lags[i].lag idx = idx + 1 end
	end
	local ok = got[1] ~= nil and got[2] ~= nil and got[1] <= DOT_LAG and got[2] <= DOT_LAG
	return ok, ("dot %s after %s, %s after %s"):format(want[1] and "on" or "off", got[1] and Fmt(got[1]) or "never",
		want[2] and "on" or "off", got[2] and Fmt(got[2]) or "never")
end

-- A step begun: its machine reset, its box up (the ticker runs it from here).
local function Go(step)
	run.step, run.stepAt = step, GetTime()
	step.phase, step.t, step.done, step.ok = 1, {}, nil, nil
	step.editorSeen = nil
	step.lagFrom = run.dotLags[step.word or ""] and #run.dotLags[step.word] + 1 or 1
	Say(("--- step %s (CineMode %s, settings %s, editor %s) ---"):format(step.key,
		tostring(CineOn()), tostring(SettingsOpen()), tostring(EditorOpen())))
	if step.start then step.start(step) end
	if step.word then
		Prompt(step.onText, step.sub or "Or press Skip step")
	elseif step.prompt then
		Prompt(step.prompt, step.sub or "")
	end
end

-- One word's step, on then off.
local function RunCycle(step, words, now)
	local want = step.first
	if EditorOpen() then step.editorSeen = true end
	if step.extra then step.extra(step, words, now) end
	if step.phase == 1 then
		if words[step.word] == want then
			step.t.firstAt = now
			-- (The dot's changes from here on: this one's may just have come.)
			local lags = run.dotLags[step.word] or {}
			step.lagFrom = #lags + 1
			if #lags > 0 and lags[#lags].on == want and now - (lags[#lags].at or 0) < 0.1 then
				step.lagFrom = #lags
			end
			Say(("  %s %s"):format(step.word, want and "turned on" or "turned off"))
			step.phase = 1.5
		end
	elseif step.phase == 1.5 then
		-- (Held long enough for the dot to be read, or asked again.)
		if words[step.word] ~= want then
			Say(("  %s went back after %s: asked again"):format(step.word, Fmt(now - step.t.firstAt)))
			step.phase = 1
		elseif now - step.t.firstAt >= HOLD then
			Shot(step.key .. ": " .. step.word .. (want and " on" or " off"))
			step.phase = 2
			Prompt(step.offText, "")
		end
	elseif step.phase == 2 then
		if words[step.word] ~= want then
			step.t.secondAt = now
			step.phase = 3
		end
	elseif step.phase == 3 and now - step.t.secondAt >= DOT_LAG + 0.2 then
		local dotOk, dotText = DotText(step)
		local more = step.more and step.more(step) or nil
		Result(step.key, dotOk ~= false and (step.ok == nil or step.ok), ("%s %s then %s; %s%s"):format(step.word,
			want and "on" or "off", want and "off" or "on", dotText, more and ("; " .. more) or ""))
		return true
	end
end

-- Part A: auto-run fades the minimap. tag: "" or " (city)".
local function AutoRunStep(tag)
	return {
		key = "autorun" .. (tag ~= "" and "-city" or ""), part = "A",
		prompt = "Press your auto-run key and let it run" .. tag, sub = "Keep your hands off the movement keys.",
		run = function(step, words, now)
			if step.phase == 1 then
				timingFade = true
				if ns.playerMoving and not step.t.moveAt then step.t.moveAt = now end
				if words.autorun then
					local pressed = now - autoRunKeyAt < 3 and autoRunKeyAt or step.t.moveAt or now
					step.t.pressAt, step.t.wordAt = pressed, now
					step.fade = FadeWatch(true, pressed)
					step.fade.base = step.t.alphaBefore or run.alpha
					Say(("  auto-run seen %s after the %s"):format(Fmt(now - pressed),
						now - autoRunKeyAt < 3 and "key" or "first step"))
					step.phase = 2
				else
					step.t.alphaBefore = run.alpha
				end
			elseif step.phase == 2 then
				FadeCheck(step.fade, now)
				local limit = (ns.db.fadeOutTime or 1) + 3
				if step.fade.doneAt or now - step.t.wordAt > limit then
					timingFade = nil
					local f, p = step.fade, step.t.pressAt
					local start = f.startedAt and f.startedAt - p
					Result(step.key, start ~= nil and start <= QUICK, ("auto-run%s: word %s after the key, minimap fade"
						.. " started %s after, gone %s after (city %s, resting %s)"):format(tag, Fmt(step.t.wordAt - p),
						start and Fmt(start) or "never", f.doneAt and Fmt(f.doneAt - p) or "never",
						tostring(words.city), tostring(words.resting)))
					Shot(step.key .. ": minimap faded")
					return true
				end
			end
		end,
	}
end
local function StopStep(tag)
	return {
		key = "stop" .. (tag ~= "" and "-city" or ""), part = "A",
		prompt = "Stop auto-run (press it again, or S) and stand still" .. tag,
		run = function(step, words, now)
			if step.phase == 1 then
				if not words.moving and not words.autorun then
					step.t.stopAt = now
					step.fade = FadeWatch(false, now)
					step.fade.base = run.alpha
					step.phase = 2
				end
			elseif step.phase == 2 then
				FadeCheck(step.fade, now)
				local limit = (ns.db.fadeInTime or 1) + 3
				local back = (run.alpha or 0) >= 0.95
				if back or now - step.t.stopAt > limit then
					Result(step.key, back, ("stopped%s: minimap %s (started %s after, opacity %s)"):format(tag,
						back and "back" or "not back", step.fade.startedAt and Fmt(step.fade.startedAt - step.t.stopAt)
						or "at once", run.alpha and ("%.2f"):format(run.alpha) or "?"))
					return true
				end
			end
		end,
	}
end

local function BuildSteps()
	local steps = {}
	local function Add(step) steps[#steps + 1] = step end
	-- Part A
	Add({ key = "still", part = "A", prompt = "Stand still, hands off the keys",
		sub = ("%d seconds. (Close the settings first if they're open.)"):format(STILL),
		run = function(step, words, now)
			if SettingsOpen() or words.moving then step.t.from = nil return end
			step.t.from = step.t.from or now
			step.t.low = math.min(step.t.low or 1, run.alpha or 0)
			if now - step.t.from >= STILL then
				Result("still", (run.alpha or 0) >= 0.9, ("standing still: minimap opacity %s (lowest %.2f), autorun %s"):format(
					run.alpha and ("%.2f"):format(run.alpha) or "?", step.t.low, tostring(words.autorun)))
				return true
			end
		end })
	Add(AutoRunStep(""))
	Add(StopStep(""))
	Add({ key = "walk", part = "A", prompt = "Hold W and walk forward", sub = ("Keep holding it for %d seconds."):format(STILL),
		run = function(step, words, now)
			if not (words.moving and ns.MovingManually and ns.MovingManually()) then step.t.from = nil return end
			step.t.from = step.t.from or now
			step.t.low = math.min(step.t.low or 1, run.alpha or 0)
			if words.autorun then step.t.autorun = true end
			if now - step.t.from >= STILL then
				Result("walk", not step.t.autorun and step.t.low >= 0.9, ("walking by hand %ds: autorun %s, minimap"
					.. " lowest %.2f"):format(STILL, step.t.autorun and "turned ON" or "stayed off", step.t.low))
				return true
			end
		end })
	Add({ key = "city", part = "A", prompt = "Go to a city and stand still there",
		sub = "Or press Skip step",
		run = function(step, words, now)
			if (words.city or words.resting) and not words.moving then
				step.t.from = step.t.from or now
				if now - step.t.from >= 2 then
					Say(("  in a city: city %s, resting %s"):format(tostring(words.city), tostring(words.resting)))
					return true
				end
			else
				step.t.from = nil
			end
		end })
	Add(AutoRunStep(" (city)"))
	Add(StopStep(" (city)"))
	Add({ key = "fight", part = "A", prompt = "Attack any enemy and keep fighting",
		sub = "A training dummy is fine.",
		run = function(step, words, now)
			if step.phase == 1 then
				if words.combat then
					step.t.fightAt = now
					step.fade = FadeWatch(true, now)
					step.fade.base = run.alpha
					step.phase = 2
				end
			elseif step.phase == 2 then
				FadeCheck(step.fade, now)
				if step.fade.doneAt or now - step.t.fightAt > (ns.db.fadeOutTime or 1) + 3 then
					local raw, secrets = Raw(), {}
					for _, k in ipairs(RAW_ORDER) do if raw[k] == "secret" then secrets[#secrets + 1] = k end end
					Result("fight", step.fade.doneAt ~= nil, ("in a fight: minimap %s %s; secret in the fight: %s"):format(
						step.fade.doneAt and "gone" or "still up", step.fade.doneAt and Fmt(step.fade.doneAt - step.t.fightAt)
						.. " in" or "", #secrets > 0 and table.concat(secrets, ", ") or "none"))
					step.phase = 3
					Prompt("End the fight", "Win it, or run off.")
				end
			elseif not InCombatLockdown() then -- (not words.combat: the Calm Timer counts as combat there)
				return true
			end
		end })
	-- Part B
	Add({ key = "editor", part = "B", prompt = "Click Edit (the quill) on the Minimap row",
		sub = "Then wait for the next box.",
		start = function()
			local ok, err = pcall(ns.FindSetting, "row:minimap")
			Say("  opened row:minimap " .. (ok and "ok" or ("error: " .. tostring(err))))
		end,
		run = function(step, _, now)
			if step.phase == 3 then
				-- (The settings closed: the test's own editor up, your keys free.)
				if not SettingsOpen() and EditorOpen() then
					Result("editor-alone", true, "the editor stays up with the settings closed, its text box let go")
					return true
				end
				return
			end
			if step.phase == 1 then
				if EditorOpen() and run.target then step.t.openAt, step.phase = now, 2 end
			elseif step.phase == 2 and now - step.t.openAt >= 0.6 then
				-- The Travel line: its buttons in the editor and not on each other.
				local buttons, travel = DotButtons(), nil
				for _, group in ipairs(ns.RulePieces()) do
					if group[1] == ns.L["Travel"] then travel = group end
				end
				local editor, rects, bad = _G.CinematicRuleEditor, {}, {}
				local el, er = editor:GetLeft(), editor:GetRight()
				for _, piece in ipairs(travel and travel[3] or {}) do
					local b = buttons[piece[1]]
					if b then
						local r = { piece[1], b:GetLeft(), b:GetRight(), b:GetBottom(), b:GetTop() }
						if not r[2] or not r[3] or (el and r[2] < el - 0.5) or (er and r[3] > er + 0.5) then bad[#bad + 1] = piece[1] .. " outside the editor" end
						for _, o in ipairs(rects) do
							if r[2] < o[3] - 0.5 and o[2] < r[3] - 0.5 and r[4] < o[5] - 0.5 and o[4] < r[5] - 0.5 then
								bad[#bad + 1] = piece[1] .. " on " .. o[1]
							end
						end
						rects[#rects + 1] = r
						Say(("  Travel %s: left %.0f right %.0f top %.0f"):format(piece[1], r[2] or -1, r[3] or -1, r[5] or -1))
					else
						bad[#bad + 1] = piece[1] .. " missing"
					end
				end
				Result("layout", travel ~= nil and #bad == 0, ("Travel line: %d buttons%s"):format(#rects,
					#bad > 0 and (", " .. table.concat(bad, "; ")) or ", none overlapping"))
				local hasGlide = buttons.gliding ~= nil
				Result("gliding-button", hasGlide == (ns.isRetail and true or false), ("Gliding button %s on %s"):format(
					hasGlide and "shown" or "not shown", ns.isRetail and "retail" or "Forever"))
				Shot("editor: Travel line")
				step.phase = 3
				Prompt("Close the settings (their Close button)",
					"The rule editor comes back by itself and stays up while you play. Don't click in it.")
			end
		end })
	Add(Cycle("moving", "moving", "Walk a few steps", "Stop and stand still"))
	Add(Cycle("autorun", "autorun", "Press auto-run and let it run", "Stop auto-run", {
		extra = function(step, words) if words.autorun and words.rpwalk and not ns.walking then step.ok = false end end,
		more = function(step) return step.ok == false and "rpwalk turned on while running" or "rpwalk stayed off" end }))
	Add(Cycle("rpwalk", "rpwalk", "Press your walk key, then auto-run", "Stop, then press walk again to run",
		{ sub = "The walk key is / on the number pad by default.",
		extra = function(step, words) if words.rpwalk and not words.autorun then step.ok = false end end,
		more = function(step) return step.ok == false and "autorun was off while rpwalk was on" or "autorun on with it" end }))
	Add(Cycle("swimming", "swimming", "Get into deep water and swim", "Get out of the water"))
	Add(Cycle("flying", "flying", "Fly on a flying mount, in the air", "Land",
		{ sub = "Or press Skip step" }))
	Add({ key = "flightpath", part = "B", prompt = "Take a flight path", sub = "Or press Skip step",
		run = function(step, words, now)
			if words.taxi then
				step.t.on = true
				step.t.flying = (step.t.flying or false) or words.flying
				step.t.moving = (step.t.moving or false) or words.moving
				step.t.autorun = (step.t.autorun or false) or words.autorun
				if not step.t.shot then step.t.shot = true Shot("flight path") end
			elseif step.t.on then
				step.t.landAt = step.t.landAt or now
				if now - step.t.landAt > 0.5 then
					Result("flightpath", not step.t.moving and not step.t.autorun, ("on a flight path: flying %s,"
						.. " moving %s, autorun %s"):format(step.t.flying and "ON" or "off", step.t.moving and "ON" or "off",
						step.t.autorun and "ON" or "off"))
					return true
				end
			end
		end })
	if ns.isRetail then
		Add(Cycle("gliding", "gliding", "Skyride: take off, glide, and press auto-run mid-glide", "Land", {
			extra = function(step, words)
				if words.gliding and words.autorun then step.t.autorunGlide = true end
			end,
			more = function(step)
				return step.t.autorunGlide and "autorun turned ON mid-glide" or "autorun stayed off mid-glide"
			end }))
	end
	Add(Cycle("afk", "afk", "Type /afk", "Type /afk again"))
	Add(Cycle("outdoors", "outdoors", "Go into a building or a cave", "Go back outside", {
		first = false,
		extra = function(step, words) if words.outdoors == words.indoors then step.t.both = true end end,
		more = function(step) return step.t.both and "indoors and outdoors were the same at some point" or nil end }))
	Add(Cycle("resting", "resting", "Go into an inn (or a city) till you're resting", "Leave it",
		{ sub = "Or press Skip step" }))
	Add(Cycle("stealthed", "stealthed", "Stealth (rogue Stealth or druid Prowl)", "Leave stealth",
		{ sub = "Or press Skip step" }))
	Add(Cycle("sit-emote", "sitting", "Type /sit", "Stand up (jump or move)"))
	Add(Cycle("sit-key", "sitting", "Press the sit key (X by default)", "Press it again, or jump"))
	local function NpcMore()
		return function(step) return "windows seen: " .. (step.t.frames or "none") end
	end
	local function NpcExtra(step)
		local frames = run.raw.npcFrames
		if frames and frames ~= "-" and not (step.t.frames or ""):find(frames, 1, true) then
			step.t.frames = (step.t.frames and step.t.frames .. " " or "") .. frames
		end
	end
	Add(Cycle("npc-vendor", "interacting", "Open a vendor", "Close it", { extra = NpcExtra, more = NpcMore() }))
	Add(Cycle("npc-mail", "interacting", "Open a mailbox", "Close it", { extra = NpcExtra, more = NpcMore() }))
	Add(Cycle("npc-quest", "interacting", "Talk to a quest giver", "Close the window",
		{ extra = NpcExtra, more = NpcMore() }))
	-- The glide run's first (retail): the Gliding button read off the editor's
	-- pieces (no editor to open). Left out of the full run (the editor step
	-- checks the button there).
	if ns.isRetail then
		for i, step in ipairs(steps) do
			if step.key == "gliding" then
				table.insert(steps, i, { key = "glide-button", part = "B", prompt = "Checking the editor's Gliding button",
					run = function()
						local found = false
						for _, group in ipairs(ns.RulePieces()) do
							for _, piece in ipairs(group[3]) do
								if piece[1] == "gliding" then found = group[1] end
							end
						end
						Result("gliding-button", (found ~= false) == (ns.isRetail and true or false), ("Gliding button %s on %s"):format(
							found and ("on the " .. tostring(found) .. " line") or "not in the editor", ns.isRetail and "retail" or "Forever"))
						return true
					end })
				break
			end
		end
	end
	return steps
end

-- Short runs: only what the full one left. "minimap": Part A without the
-- city. "glide" (retail): the Gliding button, then a glide.
local SHORT = { minimap = { part = "A", still = true, autorun = true, stop = true, walk = true, fight = true },
	glide = { part = "B", ["glide-button"] = true, gliding = true } }
local function Mode(r)
	for word in tostring(r.arg or ""):gmatch("%a+") do
		if SHORT[word:lower()] then return word:lower() end
	end
end
local function Wanted(r, step)
	local mode = Mode(r)
	if not mode then return step.key ~= "glide-button" end
	local keep = SHORT[mode]
	return keep[step.key] and step.part == keep.part or false
end

local NIL = "<nil>" -- (a setting that wasn't set: SavedVariables keeps no nils in a table)

local function Tick()
	local now = GetTime()
	local words = Watch(now)
	-- (Part A wants CineMode on, Part B off: put back if it went.)
	local step = run.step
	if not step then return end
	local wantCine = step.part == "A"
	if CineOn() ~= wantCine and now - (run.cineSetAt or 0) > 1 then
		run.cineSetAt = now
		SetCine(wantCine)
	end
	-- Part B: the editor kept up once you've opened it, its text box let go.
	if step.part == "B" and run.target and not EditorOpen() and now - (run.reopenAt or 0) > 1 then
		run.reopenAt = now
		local ok, err = pcall(run.origOpen, run.target)
		local editor = _G.CinematicRuleEditor
		local function LetGo(frame, depth)
			for _, child in ipairs({ frame:GetChildren() }) do
				if child.GetObjectType and child:GetObjectType() == "EditBox" and child.ClearFocus then child:ClearFocus() end
				if depth < 3 then LetGo(child, depth + 1) end
			end
		end
		if ok and editor then LetGo(editor, 0) end
		Say("  rule editor opened again by the test" .. (ok and "" or (": error " .. tostring(err))))
	end
	if step.done then return end
	local finished
	if step.word then finished = RunCycle(step, words, now) else finished = step.run(step, words, now) end
	if finished then step.done = true end
end

-- The run's start (the setup): what it can't do said, the Minimap row's rule
-- and the Minimap page's own ways up set for the run (the kit's undo), the
-- editor's opener watched, CineMode on, and the 0.03 s watch.
local cant
local function Start(r)
	cant = nil
	if InCombatLockdown() then cant = "not in a fight: start it out of one" return end
	if Mode(r) == "glide" and not ns.isRetail then cant = "the glide run is for retail (skyriding)" return end
	if not (ns.RULE_WORDS and ns.RULE_WORDS.autorun and ns.RuleFactsFor) then
		cant = "this copy has no autorun rule word: put the new words in first"
		return
	end
	if hooksecurefunc and _G.ToggleAutoRun and not ns.ruleWordsHooked then
		ns.ruleWordsHooked = true
		hooksecurefunc("ToggleAutoRun", function() autoRunKeyAt = GetTime() end)
	end
	run = { r = r, at = GetTime(), results = {}, shots = {}, words = {}, wordAt = {}, raw = {}, dots = {}, dotLags = {} }
	Say(("start: %s (game %s), version %s, CineMode %s, settings %s"):format(ns.isRetail and "retail" or "Forever",
		tostring((select(4, GetBuildInfo()))), tostring(ns.Version and ns.Version()), tostring(CineOn()),
		tostring(SettingsOpen())))
	r:Keep("cineWas", CineOn())
	local db = ns.db
	local ruleWas = db.frameRules and db.frameRules.minimap
	r:Keep("rule", ruleWas == nil and NIL or ruleWas)
	db.frameRules = db.frameRules or {}
	db.frameRules.minimap = RULE
	Say(("  Minimap rule set to %q (was %s); fade out %s s, fade in %s s"):format(RULE, tostring(ruleWas),
		tostring(db.fadeOutTime), tostring(db.fadeInTime)))
	local was = {}
	for _, key in ipairs(MINIMAP_EXTRAS) do
		was[#was + 1] = key .. "=" .. tostring(db[key])
		r:Set(key, false)
	end
	Say("  Minimap page's own ways up turned off for the run (were " .. table.concat(was, ", ") .. ")")
	-- (The Minimap row's editor target, kept from your click on its Edit.)
	local origOpen = ns.OpenRuleEditor
	run.origOpen = origOpen
	ns.OpenRuleEditor = function(target, ...)
		if run and type(target) == "table" and target.key == "minimap" and not run.target then
			run.target = target
			Say("  the Minimap row's editor kept for the run")
		end
		return origOpen(target, ...)
	end
	Watch(GetTime())
	local first = {}
	for _, k in ipairs(RAW_ORDER) do first[#first + 1] = k .. "=" .. tostring(run.raw[k]) end
	Say("  game at start: " .. table.concat(first, ", "))
	local on = {}
	for _, w in ipairs(NEW) do if run.words[w] then on[#on + 1] = w end end
	for _, w in ipairs(CONTEXT) do if run.words[w] then on[#on + 1] = w end end
	Say("  words on at start: " .. (#on > 0 and table.concat(on, ", ") or "none"))
	local count = 0
	for _, step in ipairs(r.def.steps) do if Wanted(r, step.machine) then count = count + 1 end end
	Say("  run: " .. tostring(Mode(r) or "full") .. ", " .. count .. " steps")
	run.cineSetAt = GetTime()
	SetCine(true)
	local mine = run
	run.ticker = C_Timer.NewTicker(0.03, function()
		if run ~= mine then return end
		local ok, err = pcall(Tick)
		if not ok then Say("error: " .. tostring(err)) end
	end)
end

-- The end (before the kit's put back): the watch off, the editor's opener
-- back, the editor closed (closing, it writes its text back to the row).
local function Stop()
	if not run then return end
	if run.ticker then run.ticker:Cancel() end
	if run.origOpen then ns.OpenRuleEditor = run.origOpen end
	run.target = nil
	if EditorOpen() then _G.CinematicRuleEditor:Hide() end
	Say("RESULTS: " .. (#run.results > 0 and table.concat(run.results, " | ") or "none"))
	run, timingFade = nil, nil
end

-- A kit step for one of the machine's steps: begun, then the step's box up
-- till the ticker says it's done, its screenshots taken as they come.
local function KitStep(step)
	return { key = step.key, title = step.prompt or step.onText or step.key, machine = step, run = function(r)
		if cant then
			-- (Said once, as the first step's SKIP; the rest left out.)
			if r.cantSaid then return r:Log("left out: " .. cant) end
			r.cantSaid = true
			return r:Skip(cant)
		end
		if not Wanted(r, step) then return r:Log("left out of this run (" .. tostring(Mode(r) or "full") .. ")") end
		if not run then return r:Skip("the run didn't start") end
		run.r = r
		Go(step)
		while true do
			r:WaitFor(nil, { check = function() return step.done or #run.shots > 0 end })
			while #run.shots > 0 do r:Shot(table.remove(run.shots, 1)) end
			if step.done then break end
		end
	end }
end

local kitSteps = {}
for i, step in ipairs(BuildSteps()) do kitSteps[i] = KitStep(step) end

ns.TestKit.Define({
	name = "rulewords",
	key = "ruleWords",
	title = "Rule words",
	about = "the travel and you rule words, the minimap case and the editor's dots (minimap, glide: short runs)",
	needs = "Out of a fight, near a city, deep water, a flying mount, a flight path, an inn, a vendor, a mailbox, a quest giver",
	cineMode = true, -- (Part A runs in CineMode, Part B out of it: the test turns it on and off)
	settings = MINIMAP_EXTRAS,
	files = { "UI/RuleEditor.lua", "Frames.lua", "Core.lua" },
	setup = Start,
	finish = Stop,
	putBack = function(extra)
		extra = extra or {}
		local said = {}
		if extra.rule ~= nil then
			local rule = extra.rule
			if rule == NIL then rule = nil end
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules.minimap = rule
			said[#said + 1] = ("Minimap rule put back (%s)"):format(tostring(rule))
		end
		local was = extra.cineWas
		if was ~= nil and was ~= NIL then
			SetCine(was)
			said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " as it was"
		end
		return #said > 0 and table.concat(said, ", ") or "nothing of its own to put back"
	end,
	steps = kitSteps,
})

-- /cine debug alwaysrule: the Show in rows whose Always is a setting of its
-- own (ns.CINE_SHOW_SETTING) read it before the row's rule till 2026-12-01:
-- Minimap, Waypoint, Shoulder Cam, Skyriding Cam, the nameplate icons and
-- marks. Now as every row: a rule replaces the ticks, Always too
-- (ns.AlwaysTickOn). Hands off, stand still. Steps:
--   1 ticks    each row: Always ticked, no rule: AlwaysTickOn true; a rule
--              ("never"): false; and what each row's own code says then
--              (Shoulder Cam's pause on a mount, Skyriding Cam on, a plate
--              icon wanted, in CineMode and out) (PASS/FAIL)
--   2 minimap  the player's case: CineMode on, the Minimap page's own ways up
--              off, Always ticked, rule "always and not camera", the AFK
--              camera started by the test: the minimap fades; the rule taken
--              away (Always alone): it shows again (PASS/FAIL); shots
-- Rules, settings, CineMode and the camera put back after. Into
-- CinematicDB.alwaysRuleTestLog. Dev copy only.
do
	local ROWS = { "minimap", "waypoint", "shoulder:cam", "skyride:cam", "plateicon:ClassEnemy" }
	local function Alpha(name)
		local frame = _G[name]
		if not frame or not frame.GetEffectiveAlpha then return nil end
		local okShown, shown = pcall(frame.IsVisible, frame)
		if okShown and not Secret(shown) and not shown then return 0 end
		local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
		if not ok or Secret(alpha) or type(alpha) ~= "number" then return nil end
		return alpha
	end
	local function F(a) return a and ("%.2f"):format(a) or "?" end
	local function Settle(r) r:Sleep(math.max(ns.db.fadeOutTime or 1, ns.db.fadeInTime or 1) + 1.5) end
	local function SetRule(key, text) ns.db.frameRules[key] = text end
	-- (A rule's answer is kept up to 0.5 s, ns.RuleShows, and a plate row's
	-- 0.25 s, PlateIcons.lua: a moment after each change before reading.)
	local function SetRuleWait(r, key, text)
		SetRule(key, text)
		r:Sleep(0.7)
	end
	local function Try(fn, ...)
		local ok, value = pcall(fn, ...)
		if not ok then return "error: " .. tostring(value) end
		return value
	end

	-- /cine debug heldword: CQL's word[secs:n] on the Minimap row, CineMode on. Steps:
	--   1 still  hands off: "not always[secs:5]": the minimap up, gone by itself at 5 s
	--            (no event fires then: the facts watch's own wake)
	--   2 run    auto-run, "not autorun[secs:5]": still up at 4 s, fading from 5 s
	--   3 stop   auto-run off: the minimap back at once
	-- Rule, settings and CineMode put back after. Into CinematicDB.heldWordTestLog.
	local function HeldSetup(rule)
		for _, key in ipairs(MINIMAP_EXTRAS) do ns.db[key] = false end
		ns.db.frameRules.minimap = rule
		if not CineOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	end
	-- The minimap up by "always" before a timed rule goes on, so a fade is the rule's own (q7b25: it was
	-- gone at 1.07 s with nothing saying whether it started down or the rule wasn't read).
	local function HeldUp(r)
		HeldSetup("always")
		local from = GetTime()
		while GetTime() - from < 5 and (Alpha("Minimap") or 0) < 0.95 do r:Sleep(0.1) end
		r:Log(("  minimap before the rule: %s after %.1f s"):format(F(Alpha("Minimap")), GetTime() - from))
	end
	-- What the game makes of the rule: read or refused, its answer now, and when the next count ends.
	local function HeldRead(r, rule, when)
		local test, err = ns.CompileRule(rule)
		local shows = test and ns.RuleShows("minimap", ns.RuleFactsFor("minimap"))
		local due = ns.HeldWordDue and ns.HeldWordDue() or math.huge
		r:Log(("  %s, \"%s\": %s, shows %s, a count due in %s, minimap %s"):format(when, rule,
			test and "read" or ("refused (" .. tostring(err) .. ")"), tostring(shows),
			due == math.huge and "none" or ("%.2f s"):format(due - GetTime()), F(Alpha("Minimap"))))
	end
	-- Samples the minimap every 0.1 s from `from`: when it first went under 0.95 and under 0.05.
	local function Fade(r, from, limit)
		local started, gone, low4
		local nextLog = 0
		while GetTime() - from < limit and not gone do
			local alpha, at = Alpha("Minimap") or 1, GetTime() - from
			if at >= nextLog then
				r:Log(("    %.1f s: %.2f"):format(at, alpha))
				nextLog = nextLog + 0.5
			end
			if at <= 4 then low4 = math.min(low4 or 1, alpha) end
			if not started and at > 1 and alpha < (low4 or 1) - 0.05 then started = at end
			if at > 1 and alpha <= 0.05 then gone = at end
			r:Sleep(0.1)
		end
		return started, gone, low4
	end
	local function Judge(r, what, started, gone, low4)
		local text = ("%s: minimap lowest %s in the first 4 s, fade from %s, gone at %s"):format(what, F(low4),
			started and ("%.2f s"):format(started) or "never", gone and ("%.2f s"):format(gone) or "never")
		r:Verdict((low4 or 0) >= 0.9 and started ~= nil and started >= 4.8 and started <= 6 and gone ~= nil, text)
	end
	ns.TestKit.Define({
		name = "heldword",
		key = "heldWordTest",
		title = "Rule words after [secs:n]",
		about = "not always[secs:5] standing still, not autorun[secs:5] while auto-running: the minimap fades at 5 s",
		needs = "Out of a fight, open ground to auto-run a few seconds",
		gamepad = false,
		cineMode = true,
		settings = MINIMAP_EXTRAS,
		files = { "Frames.lua" },
		setup = function(r)
			ns.db.frameRules = ns.db.frameRules or {}
			local was = ns.db.frameRules.minimap
			r:Keep("rule", was == nil and NIL or was)
			r:Keep("cineWas", CineOn())
			for _, key in ipairs(MINIMAP_EXTRAS) do r:Set(key, false) end
		end,
		putBack = function(extra)
			extra = extra or {}
			ns.db.frameRules = ns.db.frameRules or {}
			if extra.rule ~= nil then ns.db.frameRules.minimap = extra.rule ~= NIL and extra.rule or nil end
			local cine = extra.cineWas
			if cine ~= nil and cine ~= NIL then SetCine(cine) end
			return "Minimap rule and CineMode put back"
		end,
		steps = {
			{ key = "still", title = "Stand still: gone at 5 s by itself", seconds = 14, handsOff = true,
				run = function(r)
					if InCombatLockdown() then return r:Skip("in a fight: start it out of one") end
					if not ns.HeldWordsRestart then return r:Fail("no ns.HeldWordsRestart in this copy") end
					HeldUp(r)
					ns.HeldWordsRestart()
					local from = GetTime()
					HeldSetup("not always[secs:5]")
					HeldRead(r, "not always[secs:5]", "as set")
					Judge(r, "standing still, not always[secs:5]", Fade(r, from, 12))
				end },
			{ key = "run", title = "Auto-run: gone 5 s after it starts",
				run = function(r)
					ns.HeldWordsRestart()
					HeldSetup("not autorun[secs:5]")
					r:Sleep(1)
					r:WaitFor("Press your auto-run key and let it run. Hands off after.", {
						check = function() return ns.IsAutoRunning() and true or false end })
					r:Prompt("Let it run", "About 7 seconds.", 8, nil, true)
					Judge(r, "auto-running, not autorun[secs:5]", Fade(r, GetTime(), 10))
					r:Shot("auto-run past 5 s")
				end },
			{ key = "stop", title = "Stop: the minimap back at once",
				run = function(r)
					r:WaitFor("Stop auto-run and stand still", {
						check = function() return not ns.playerMoving end })
					local from = GetTime()
					r:Sleep((ns.db.fadeInTime or 1) + 1)
					local alpha = Alpha("Minimap")
					r:Verdict((alpha or 0) >= 0.9, ("stopped: minimap %s %.1f s after"):format(F(alpha), GetTime() - from))
				end },
		},
	})

	ns.TestKit.Define({
		name = "alwaysrule",
		key = "alwaysRuleTest",
		title = "Always under a rule",
		about = "Minimap, Waypoint, Shoulder Cam, Skyriding Cam, plate icons: a rule replaces their Always tick",
		needs = "Out of a fight, outdoors, stand still (hands off)",
		gamepad = false,
		cineMode = true, -- (step 2 turns CineMode on itself: the AFK camera runs in it)
		settings = { "alwaysShowMinimap", "alwaysShowWaypoint", "shoulderCamAlways", "skyrideCamAlways",
			"plateIconAlwaysClassEnemy" },
		files = { "Frames.lua", "Camera/ShoulderCam.lua", "Camera/SkyrideCam.lua", "Plates/PlateIcons.lua", "UI/Why.lua" },
		setup = function(r)
			ns.db.frameRules = ns.db.frameRules or {}
			for _, key in ipairs(ROWS) do
				local was = ns.db.frameRules[key]
				r:Keep("rule:" .. key, was == nil and NIL or was)
				r:Log(("  %s rule was %s, Always %s"):format(key, tostring(was), tostring(ns.IsCineShowOn(key))))
			end
			r:Keep("cineWas", CineOn())
		end,
		putBack = function(extra)
			extra = extra or {}
			local said = {}
			if ns.manualCam and _G.Cinematic_StartCam then
				_G.Cinematic_StartCam("idle", true, "test")
				said[#said + 1] = "AFK camera stopped"
			end
			ns.db.frameRules = ns.db.frameRules or {}
			for _, key in ipairs(ROWS) do
				local was = extra["rule:" .. key]
				if was ~= nil then ns.db.frameRules[key] = was ~= NIL and was or nil end
			end
			said[#said + 1] = "rules put back"
			local cine = extra.cineWas
			if cine ~= nil and cine ~= NIL and CineOn() ~= cine and _G.Cinematic_ToggleCineMode then
				_G.Cinematic_ToggleCineMode()
				said[#said + 1] = "CineMode " .. (cine and "on" or "off") .. " as it was"
			end
			if ns.ApplyShoulderCam then pcall(ns.ApplyShoulderCam) end
			return table.concat(said, ", ")
		end,
		steps = {
			{ key = "ticks", title = "Each row: Always with and without a rule", seconds = 8, handsOff = true,
				run = function(r)
					if not ns.AlwaysTickOn then return r:Fail("no ns.AlwaysTickOn in this copy") end
					for _, key in ipairs(ROWS) do
						local setting = ns.CINE_SHOW_SETTING[key]
						if key == "skyride:cam" and not ns.SkyrideCamOn then
							-- (SkyrideCam.lua loads on retail only, with gliding: its line 18.)
							r:Skip("Skyriding Cam: retail only, not loaded here")
						elseif not setting then
							r:Fail(key .. ": no Always setting of its own (ns.CINE_SHOW_SETTING)")
						else
							r:Set(setting, true)
							SetRule(key, "")
							local alone = ns.AlwaysTickOn(key)
							SetRule(key, "never")
							local ruled = ns.AlwaysTickOn(key)
							r:Verdict(alone == true and ruled == false, ("%s (%s): Always alone %s, under a rule %s"):format(
								key, setting, tostring(alone), tostring(ruled)))
						end
					end
					-- Shoulder Cam: Always ticked, rule "not mounted": it pauses on a mount now.
					SetRuleWait(r, "shoulder:cam", "")
					local freeMount = Try(ns.ShoulderPausedMounted)
					SetRuleWait(r, "shoulder:cam", "not mounted")
					local ruledMount = Try(ns.ShoulderPausedMounted)
					r:Verdict(freeMount == false and ruledMount == true, ("Shoulder Cam on a mount, Always ticked: no rule"
						.. " pauses %s, rule \"not mounted\" pauses %s"):format(tostring(freeMount), tostring(ruledMount)))
					-- Skyriding Cam: Always ticked; rule "never": off. (Retail only.)
					if not ns.SkyrideCamOn then
						r:Skip("Skyriding Cam: retail only, not loaded here")
					else
					SetRuleWait(r, "skyride:cam", "")
					local skyFree = Try(ns.SkyrideCamOn)
					SetRuleWait(r, "skyride:cam", "never")
					local skyRuled = Try(ns.SkyrideCamOn)
					if skyFree ~= true then
						r:Skip(("Skyriding Cam: off here even with Always and no rule (%s, page switch %s)"):format(
							tostring(skyFree), tostring(ns.db.skyrideCam)))
					else
						r:Verdict(skyRuled == false, ("Skyriding Cam, Always ticked: no rule on %s, rule \"never\" on %s"):format(
							tostring(skyFree), tostring(skyRuled)))
					end
					end
					-- A plate icon and the target marks: Always ticked; rule "never": not wanted, in CineMode or out.
					-- (The target marks' row is gone, 2026-12-18: they follow Nameplate Style, always.)
					for _, item in ipairs({ { "ClassEnemy", "plateicon:ClassEnemy" } }) do
						SetRuleWait(r, item[2], "")
						local inFree, outFree = Try(ns.PlateIconWanted, item[1], true), Try(ns.PlateIconWanted, item[1], false)
						SetRuleWait(r, item[2], "never")
						local inRuled, outRuled = Try(ns.PlateIconWanted, item[1], true), Try(ns.PlateIconWanted, item[1], false)
						if inFree ~= true then
							r:Skip(("%s: not wanted even with Always and no rule (%s: its page off here?)"):format(item[1],
								tostring(inFree)))
						else
							r:Verdict(outFree == true and inRuled == false and outRuled == false, ("%s, Always ticked: no rule"
								.. " in/out of CineMode %s/%s, rule \"never\" %s/%s"):format(item[1], tostring(inFree),
								tostring(outFree), tostring(inRuled), tostring(outRuled)))
						end
					end
					for _, key in ipairs(ROWS) do SetRule(key, "") end
				end },
			{ key = "minimap", title = "Stand still: the minimap in the AFK camera", seconds = 20, handsOff = true,
				run = function(r)
					if InCombatLockdown() then return r:Skip("in a fight: start it out of one") end
					for _, key in ipairs(MINIMAP_EXTRAS) do r:Set(key, false) end
					r:Set("alwaysShowMinimap", true)
					SetRule("minimap", "always and not camera")
					if not CineOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
					_G.Cinematic_StartCam("idle", true, "test")
					local cam = r:WaitFor(nil, { handsOff = true, seconds = 6,
						check = function() return ns.activeCam ~= nil and tostring(ns.activeCam) end })
					if not ns.activeCam then return r:Fail("the AFK camera did not start (" .. tostring(cam) .. ")") end
					Settle(r)
					local ruled = Alpha("Minimap")
					r:Log(("  camera %s, Always %s, rule %q: minimap %s, AlwaysTickOn %s"):format(tostring(ns.activeCam),
						tostring(ns.db.alwaysShowMinimap), ns.db.frameRules.minimap, F(ruled),
						tostring(ns.AlwaysTickOn("minimap"))))
					r:Shot("AFK camera, Always ticked, rule always and not camera", { behind = _G.Minimap })
					r:Verdict((ruled or 1) <= 0.1, "minimap faded by its rule over its Always tick (" .. F(ruled) .. ")")
					SetRule("minimap", "")
					Settle(r)
					local alone = Alpha("Minimap")
					r:Log(("  rule taken away, Always %s: minimap %s"):format(tostring(ns.db.alwaysShowMinimap), F(alone)))
					r:Shot("AFK camera, Always ticked, no rule", { behind = _G.Minimap })
					r:Verdict((alone or 0) >= 0.9, "minimap up by its Always tick with no rule (" .. F(alone) .. ")")
				end },
		},
	})
end

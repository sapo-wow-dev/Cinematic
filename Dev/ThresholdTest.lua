-- /cine debug hrtest: one run checking Health & Resources' table in game
-- (PersonalResources.lua): Opacity while hidden, Show below with Fade range
-- by your health, and by your mana (secret on WoW Forever: the game's curve
-- sets the alpha). It sets the page's settings for each step itself, and
-- the kit puts yours back after (or at the next login, if you /reload
-- mid-run). Every frame's numbers go to the log with a verdict per step and
-- frame.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.hrtestTestLog. Each step
-- waits for CineMode on (yours to turn on), gives you 4 s to read, then
-- records for 12 s (the drain 60 s):
--   1 opacity  your player frame and resource bars faint (40%): PASS / FAIL
--              per frame
--   2 health   health full: your player frame half see-through (fading in
--              by your health)
--   3 mana     mana full: the same by your mana
--   4 drain    you cast on yourself till mana is well under half: the frame
--              and mana bar fade in near 50%, a red sign from the game's
--              own curve, screenshots every 5 s
--   5 clamp    (the faded Keep up, 2026-12-13) a status bar keeping a value
--              between two others: plain, then secret health's curve answers
--              whose value is known, shown next to plain twins (PASS / FAIL,
--              a shot); the game's own bar easing timed; what a step costs
--   6 ease     your player frame really faded by it, its curve made to say
--              hurt, then healed, over 6 s: shots at the start, half, the end
--   7 real     < 100% out of combat: you get hurt (a mob, a fall), it stays up
--              after the fight and fades out as you're full. Asked if it did
--   8-11       the same on EllesmereUI's player frame: loaded alone by the
--              test (a Reload), the fight, your addons back (a Reload)
--   12-13      a Reload, then a fall: the Calm Timer opens, your health's up
--   manafull  health full before your mana: the player frame stays up
--   14 powerbars  one short fight: the power bars under your character, kept
--              up by their share, never dip as it starts or ends (PASS /
--              FAIL by every frame, shots before, half way and after)
-- Where the game's curve set the alpha (secret), you're asked whether it
-- looked half see-through (Yes / No). "hrtest 2 3": only those steps.
-- Dev copy only (CinematicDev.toc).
local _, ns = ...

local READ, LENGTH = 4, 12 -- seconds: to read the step, then recording
local TOLERANCE = 0.08
-- The frames: their kind (Frames.lua's PORTRAIT_FRAMES; the pet frame: none).
local WATCH = {
	PlayerFrame = "portraitWhenNotFull", ElvUF_Player = "portraitWhenNotFull",
	DaylightUIFrame_player = "portraitWhenNotFull", EllesmereUIUnitFrames_Player = "portraitWhenNotFull",
	FlareUI_UF_Player = "portraitWhenNotFull",
	PetFrame = false,
	PersonalResourceDisplayFrame = "prdWhenNotFull", CinematicPersonalResource = "prdWhenNotFull",
	CinematicPersonalPower = "prdWhenNotFull", CinematicPersonalMana = "prdWhenNotFull",
}
-- Every setting a step changes: the kit's undo puts them back.
local KEYS = { "calmTime", "fadeOutTime", "fadeInTime", "prHealthPlayerCalm", "prHealthPlayerAlways", "prHealthPlayerLinkCalm",
	"prHealthPlayerLinkAlways", "prHealthPlayerFade", "personalResources", "prHealthPlayer", "prPowerPlayer", "prPetHealth", "prHealthPrd", "prPowerPrd",
	"prPowerMana", "prFadeRange", "prAlphaPlayer", "prAlphaPet", "prAlphaPrd", "prAlphaPrdPower", "prAlphaMana" }

-- The player frames: the game's and other addons' (whichever is drawn is checked).
local PLAYER_FRAMES = { "PlayerFrame", "ElvUF_Player", "DaylightUIFrame_player", "EllesmereUIUnitFrames_Player",
	"FlareUI_UF_Player" }
local function PlayerWants(alpha)
	local want = {}
	for _, name in ipairs(PLAYER_FRAMES) do want[name] = alpha end
	return want
end

local function Readable(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end
local function Num(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Share(value, max)
	if Readable(value) and Readable(max) and max > 0 then return value / max end
end

-- A frame's parents up to UIParent: name(shown, alpha); why it isn't drawn.
local function Chain(frame)
	local out = {}
	for _ = 1, 5 do
		if not frame or frame == UIParent then break end
		local okName, name = pcall(frame.GetName, frame)
		local okShown, shown = pcall(frame.IsShown, frame)
		local okAlpha, alpha = pcall(frame.GetAlpha, frame)
		out[#out + 1] = ("%s(shown %s, alpha %s)"):format(okName and tostring(name) or "?",
			okShown and tostring(shown) or "?", okAlpha and Num(alpha) or "?")
		local okParent, parent = pcall(frame.GetParent, frame)
		frame = okParent and parent or nil
	end
	return table.concat(out, " < ")
end

-- Nothing kept up by a share, nothing showing while hidden: each step
-- changes only what it tests.
local function Quiet(db)
	db.personalResources = true
	for _, key in ipairs({ "prHealthPlayer", "prPowerPlayer", "prPetHealth", "prHealthPrd", "prPowerPrd",
		"prPowerMana", "prAlphaPlayer", "prAlphaPet", "prAlphaPrd", "prAlphaPrdPower", "prAlphaMana" }) do
		db[key] = 0
	end
	db.prFadeRange = 0
end

-- The game's own answer to "is mana under the share?", shown: a sign whose
-- alpha it sets through the same curve the frames get. Not a child of
-- UIParent (CineMode can't hide it).
local sign
local function Sign(show, share)
	if not sign then
		if not show then return end
		sign = CreateFrame("Frame")
		sign:SetFrameStrata("FULLSCREEN_DIALOG")
		sign:SetSize(460, 44)
		sign:SetPoint("TOP", UIParent, "TOP", 0, -300)
		local back = sign:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.6, 0, 0, 0.9)
		sign.text = sign:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		sign.text:SetPoint("CENTER")
		sign.text:SetTextColor(1, 1, 1)
	end
	sign:SetShown(show)
	if not show then return end
	sign:SetScale(UIParent:GetEffectiveScale())
	sign.text:SetText(("MANA UNDER %d%% (the game says so)"):format(math.floor(share * 100 + 0.5)))
	ns.SetThresholdSecretAlpha(sign, { powerType = 0, share = share, range = 0.05, floor = 0 })
end
-- (Wrapped: C_Timer refused the game's Screenshot itself on WoW Forever.)
local function Shot() Screenshot() end

local function Entries()
	local out = {}
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name and WATCH[entry.name] ~= nil then out[#out + 1] = entry end
	end
	return out
end

-- One sample of every watched frame, logged when it changes; the settled
-- readings (the last 4 seconds) kept for the verdict.
local function Sample(r, step, settled)
	local parts = {}
	for _, entry in ipairs(Entries()) do
		local setting = WATCH[entry.name] or nil
		local frame = entry.frame
		local okVis, visible = pcall(frame.IsVisible, frame)
		local okEff, effective = pcall(frame.GetEffectiveAlpha, frame)
		local okKeep, keep = pcall(ns.KeepYourFrameUp, setting, entry, false, false)
		local okLevel, level = pcall(ns.YourFrameLevel, setting, entry)
		local spec = entry.manaSecret
		if not (okVis and visible) then
			parts[#parts + 1] = ("%s: NOT VISIBLE, %s, fade %s"):format(entry.name, Chain(frame), Num(entry.alpha))
		else parts[#parts + 1] = ("%s: visible %s, fade %s, drawn %s, keep %s, level %s, vitals secret %s, game curve %s"):format(
			entry.name, okVis and tostring(visible) or "?", Num(entry.alpha), okEff and Num(effective) or "?",
			okKeep and tostring(keep) or ("error " .. tostring(keep)), okLevel and Num(level) or ("error " .. tostring(level)),
			tostring(entry.vitalsSecret or false),
			spec and (spec.health and "health" or ("power " .. Num(spec.powerType))) .. (" at %s, range %s, floor %s"):format(
				Num(spec.share), Num(spec.range), Num(spec.floor)) or "no")
		end
		if settled then
			local seen = step.seen[entry.name] or { n = 0 }
			step.seen[entry.name] = seen
			seen.n = seen.n + 1
			seen.visible = seen.visible or (okVis and visible == true)
			if not (okVis and visible) then seen.hidden = Chain(frame) end
			if Readable(entry.alpha) then
				seen.low = math.min(seen.low or 1, entry.alpha)
				seen.high = math.max(seen.high or 0, entry.alpha)
			end
			if okEff and Readable(effective) then seen.drawn = effective end
			seen.curve = seen.curve or spec ~= nil
			seen.keep = seen.keep or (okKeep and keep == true)
			seen.level = okLevel and level or seen.level
		end
	end
	local line = ("CineMode %s, health %s/%s, mana %s/%s, power type %s, curve error %s | %s"):format(
		tostring(ns.lastCinematic and true or false), Num(UnitHealth("player")), Num(UnitHealthMax("player")),
		Num(UnitPower("player", 0)), Num(UnitPowerMax("player", 0)), Num(UnitPowerType("player")),
		tostring(ns.lowManaSecretError), table.concat(parts, "; "))
	if line ~= step.last then
		step.last = line
		r:Log(("%s %.1fs %s"):format(step.key, GetTime() - step.at, line))
	end
end

-- The step's verdicts, one per frame it expected something of. A frame the
-- game's curve set (secret): asked.
local function Verdicts(r, step)
	if not step.cine then return r:Fail("CineMode was turned off during the recording") end
	local names = {}
	for name in pairs(step.want or {}) do names[#names + 1] = name end
	table.sort(names)
	local judged = 0
	for _, name in ipairs(names) do
		local want, seen = step.want[name], step.seen[name]
		if seen and not seen.visible then
			r:Log(("%s NOT CHECKED: the game doesn't draw it (%s)"):format(name, tostring(seen.hidden)))
		elseif seen then
			judged = judged + 1
			if seen.curve then
				local _, answer = r:WaitFor(("%s: the game's curve set its alpha (secret), wanted %.2f. Did it look half "
					.. "see-through while it recorded?"):format(name, want), { buttons = { "Yes", "No" } })
				r:Verdict(answer == "Yes", ("%s: game's curve, wanted %.2f, you said %s"):format(name, want, tostring(answer)))
			elseif seen.keep then
				r:Fail(name .. ": a share kept it fully up (KeepYourFrameUp)")
			elseif not seen.low then
				r:Fail(name .. ": its fade alpha was secret")
			elseif math.abs(seen.low - want) <= TOLERANCE and math.abs(seen.high - want) <= TOLERANCE then
				r:Pass(("%s %.2f, wanted %.2f"):format(name, seen.high, want))
			elseif seen.low >= 0.99 then
				r:Fail(("%s fully up (something else showed it: its HUD row, hover, a fight), wanted %.2f"):format(name, want))
			else
				r:Fail(("%s fade %.2f-%.2f, wanted %.2f (our level said %s)"):format(name, seen.low, seen.high, want,
					Num(seen.level)))
			end
		end
	end
	if judged == 0 then r:Skip(step.key .. ": no watched frame was shown by the game") end
end

-- A step's run (the step table is its spec, r.step): what to do (ask), its
-- settings (setup returns what each frame should show: { [name] = alpha },
-- or a note why it can't), and what it checks.
local function RunHR(r)
	local spec = r.step
	do
		if not ns.lastCinematic then
			r:WaitFor("Turn CineMode ON, then stand still with your mouse away from your frames.",
				{ check = function() return ns.lastCinematic end })
		end
		-- (The page's settings through the kit: each saved for its undo first.)
		local db = setmetatable({}, { __index = ns.db, __newindex = function(_, key, value) r:Set(key, value) end })
		local length = spec.length or LENGTH
		local step = { key = spec.key, seen = {}, cine = true }
		local skip
		step.want, skip, step.secret = spec.setup(db)
		if not step.want then return r:Skip(tostring(skip)) end
		local parts = {}
		for name, alpha in pairs(step.want) do parts[#parts + 1] = ("%s %.2f"):format(name, alpha) end
		table.sort(parts)
		r:Log(("%s start: wanted %s%s"):format(step.key, #parts > 0 and table.concat(parts, ", ") or "nothing judged",
			step.secret and " (secret: the game's curve, taken as full)" or ""))
		r:Prompt(spec.ask, ("Get ready: it records in %d s, for %d s."):format(READ, length), READ + length, nil,
			spec.handsOff)
		r:Sleep(READ)
		step.at = GetTime()
		while GetTime() - step.at < length do
			step.cine = step.cine and (ns.lastCinematic and true or false)
			if spec.tick then spec.tick(r, step, GetTime()) end
			Sample(r, step, length - (GetTime() - step.at) <= 4)
			r:Sleep(0.25)
		end
		Sign(false)
		if spec.verdict then return spec.verdict(r, step) end
		Verdicts(r, step)
	end
end

-- The real player frame's entry (the one drawn).
local function PlayerEntry()
	for _, name in ipairs(PLAYER_FRAMES) do
		for _, entry in ipairs(ns.managed or {}) do
			if entry.name == name and not ns.NO_SECRET_ALPHA[name] and ns.Flag(entry.frame:IsVisible()) then return entry end
		end
	end
end
-- The ease's curves with an answer we know whatever your health is: always 1, always 0.
local HURT = { health = true, share = 1, range = 0.01, floor = 0 }
local FULL = { health = true, share = 0.01, range = 0, floor = 0 }

local swatches
local function ClampStep(r)
	local bar = CreateFrame("StatusBar")
	bar:Hide()
	local function Keep(value, low, high)
		bar:SetMinMaxValues(low, high)
		bar:SetValue(value)
		return bar:GetValue()
	end
	local good = true
	for _, case in ipairs({ { 1, 0, 0.4, 0.4 }, { 0, 0.3, 1, 0.3 }, { 0.5, 0.2, 0.8, 0.5 }, { 1, 0.25, 0.25, 0.25 } }) do
		local ok, got = pcall(Keep, case[1], case[2], case[3])
		local right = ok and Readable(got) and math.abs(got - case[4]) < 0.001
		good = good and right
		r:Log(("plain: %s kept in %s-%s reads %s, wanted %s"):format(case[1], case[2], case[3], Num(got), case[4]))
	end
	r:Verdict(good, "a hidden status bar keeps a plain value between its min and max")

	-- (Secret: the same entry points the player frame uses, on swatches.)
	local ready = ns.HealthCurveReady()
	r:Verdict(ready, "health curves here")
	if not ready then return end
	if not swatches then
		swatches = CreateFrame("Frame", nil, UIParent)
		swatches:SetSize(420, 170)
		swatches:SetPoint("CENTER", 0, 160)
		swatches.list = {}
	end
	swatches:Show()
	local fadeOut, fadeIn = ns.FadeOutTime, ns.FadeInTime
	ns.FadeOutTime, ns.FadeInTime = function() return 1000 end, function() return 1000 end
	local cases = { { HURT, FULL, 0, 1 }, { HURT, FULL, 250, 0.75 }, { HURT, FULL, 750, 0.25 }, { FULL, HURT, 0, 0 },
		{ FULL, HURT, 300, 0.3 }, { FULL, HURT, 800, 0.8 } }
	for i, case in ipairs(cases) do
		local pair = swatches.list[i] or {}
		swatches.list[i] = pair
		for row = 1, 2 do
			local box = pair[row] or CreateFrame("Frame", nil, swatches)
			pair[row] = box
			box:SetSize(50, 50)
			box:SetPoint("TOPLEFT", 15 + (i - 1) * 66, -20 - (row - 1) * 70)
			if not box.fill then
				box.fill = box:CreateTexture(nil, "ARTWORK")
				box.fill:SetAllPoints()
				box.fill:SetColorTexture(1, 0.8, 0.2)
			end
		end
		pair[2]:SetAlpha(case[4])
		local entry = { frame = pair[1], alpha = 0 }
		local ok, err = pcall(function()
			ns.BeginSecretEase(entry, case[1], true)
			ns.BeginSecretEase(entry, case[2])
			ns.DrawSecretEase(entry)
			entry.ease.at[1] = entry.ease.at[1] - case[3]
			ns.DrawSecretEase(entry)
		end)
		local alpha = pair[1]:GetAlpha()
		r:Log(("swatch %d: wanted %.2f, ok %s %s, alpha secret %s, refused %s"):format(i, case[4], tostring(ok),
			ok and "" or tostring(err), tostring(issecretvalue ~= nil and issecretvalue(alpha) or false),
			tostring(ns.secretEaseOff)))
		ns.EndSecretEase(entry)
	end
	ns.FadeOutTime, ns.FadeInTime = fadeOut, fadeIn
	r:Verdict(ns.secretEaseOff == nil, "the game takes secret min, max and value, and the answer as an alpha: "
		.. tostring(ns.secretEaseOff or "no error"))
	r:Shot("swatches: top row secret, bottom row plain: each pair must look the same (1, .75, .25, 0, .3, .8)",
		{ behind = swatches })
	swatches:Hide()

	-- (Plan B, should that fail: the game's own easing, timed with plain numbers.)
	local style = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
	for _, shown in ipairs({ true, false }) do
		local glide = CreateFrame("StatusBar", nil, UIParent)
		glide:SetSize(10, 10)
		glide:SetPoint("TOPLEFT")
		glide:SetAlpha(0)
		glide:SetShown(shown)
		glide:SetMinMaxValues(0, 1)
		glide:SetValue(1)
		local ok, err = pcall(glide.SetValue, glide, 0, style)
		local parts, start = {}, GetTime()
		while ok and GetTime() - start < 2 do
			r:Sleep(0.1)
			local okAt, at = pcall(glide.GetInterpolatedValue, glide)
			parts[#parts + 1] = ("%.2f=%s"):format(GetTime() - start, okAt and Num(at) or "error")
		end
		r:Log(("game's easing, bar %s: %s %s"):format(shown and "shown" or "hidden", ok and "" or tostring(err),
			table.concat(parts, " ")))
		glide:Hide()
	end

	-- What a step costs, with one change fading and with the most.
	for _, tracks in ipairs({ 1, 8 }) do
		local entry = { frame = swatches.list[1][1], alpha = 0 }
		ns.BeginSecretEase(entry, HURT, true)
		local ease = entry.ease
		for i = 1, tracks do ease.to[i], ease.at[i] = ease.base, GetTime() end
		ease.n = tracks
		collectgarbage("stop")
		local kb, start = collectgarbage("count"), debugprofilestop()
		for _ = 1, 500 do ns.DrawSecretEase(entry) end
		local ms, grown = debugprofilestop() - start, collectgarbage("count") - kb
		collectgarbage("restart")
		ns.EndSecretEase(entry)
		r:Log(("cost, %d fading: %.2f us a frame, %.3f KB a frame"):format(tracks, ms / 500 * 1000, grown / 500))
		r:Verdict(ms / 500 < 0.1, ("a frame's step with %d fading under 0.1 ms"):format(tracks))
	end
end

local function WaitCine(r)
	if not ns.lastCinematic then
		r:WaitFor("Turn CineMode ON, then keep the mouse away from your player frame.",
			{ check = function() return ns.lastCinematic end })
	end
end
local function EaseLine(entry)
	local ease = entry.ease
	return ("fade %s, eased %s, changes fading %s, drawn alpha %s, refused %s"):format(Num(entry.alpha),
		tostring(ns.SecretEased(entry)), tostring(ease and ease.n), Num(entry.frame:GetAlpha()), tostring(ns.secretEaseOff))
end

local realThreshold
local function EaseStep(r)
	WaitCine(r)
	local entry = PlayerEntry()
	if not entry then return r:Skip("no player frame the ease can draw") end
	local fadeOut, fadeIn = ns.db.fadeOutTime, ns.db.fadeInTime
	r:Set("fadeOutTime", 6)
	r:Set("fadeInTime", 6)
	Quiet(setmetatable({}, { __newindex = function(_, key, value) r:Set(key, value) end }))
	realThreshold = ns.ThresholdSecret
	local spec = FULL
	ns.ThresholdSecret = function(setting, each) -- luacheck: ignore 431
		if each == entry then return spec end
		return realThreshold(setting, each)
	end
	ns.BumpSettings()
	r:Prompt("Your player frame fades in over 6 s, then out over 6 s (hands off).", nil, 34, nil, true)
	r:Sleep(8)
	r:Log("hidden: " .. EaseLine(entry))
	if entry.alpha > 0 then return r:Skip("something else keeps your player frame up (its Show in row, a target, hover)") end
	r:Shot("player frame hidden", { pad = 4 })
	for _, way in ipairs({ { HURT, "in", "up" }, { FULL, "out", "hidden" } }) do
		spec = way[1]
		ns.BumpSettings()
		if ns.WakeTick then ns.framesWake = "hrtest"; ns.WakeTick("hrtest") end
		r:Sleep(1.2)
		r:Log(("fading %s: %s"):format(way[2], EaseLine(entry)))
		r:Verdict(entry.ease ~= nil and ns.SecretEased(entry) and entry.ease.n > 0, "the ease runs, fading " .. way[2])
		r:Shot("player frame about half faded " .. way[2])
		r:Sleep(5)
		r:Log(("after: %s"):format(EaseLine(entry)))
		r:Verdict(entry.ease ~= nil and entry.ease.n == 0, "the ease rests, " .. way[3])
		r:Shot("player frame " .. way[3])
	end
	ns.ThresholdSecret = realThreshold
	realThreshold = nil
	-- (Not left at 6 s: the next step's mouseovers took 6 s too, the user's report in run q3697.)
	r:Set("fadeOutTime", fadeOut)
	r:Set("fadeInTime", fadeIn)
	ns.BumpSettings()
	r:Verdict(ns.secretEaseOff == nil, "never refused: " .. tostring(ns.secretEaseOff or "no error"))
end

-- want: the frame it must be (an addon's); another drawn fails at once, before
-- you're asked to get hurt (run q41dc tested the game's, EllesmereUI not loaded).
local function RealStep(r, want)
	WaitCine(r)
	local entry = PlayerEntry()
	if want and not (entry and entry.name == want) then
		return r:Fail(("%s isn't the player frame drawn (%s is)"):format(want, tostring(entry and entry.name)))
	end
	if not entry then return r:Skip("no player frame the ease can draw") end
	Quiet(setmetatable({}, { __newindex = function(_, key, value) r:Set(key, value) end }))
	ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prHealthPlayer", 1, 0.99, 0.99)
	r:Set("prHealthPlayerFade", 0)
	-- (The Calm Timer is still the fight, the frame up for it: short, so it's your health that decides.)
	r:Set("calmTime", 2)
	ns.BumpSettings()
	-- (Which frame: an addon's, followed every frame, could flicker where the game's didn't.)
	r:Log(("frame %s, its own alpha followed %s, every frame %s, health secret %s, Fade in time %s, Fade out time %s"):format(
		tostring(entry.name), tostring(entry.ownAlpha or false), tostring(ns.syncEveryFrame or false),
		tostring(not Readable(UnitHealth("player"))), Num(ns.db.fadeInTime), Num(ns.db.fadeOutTime)))
	-- (A real loss of health: taking armor off and on left it full, run q3697.)
	r:WaitFor("Get hurt: let a mob hit you and kill it, or jump off something high. Then stand still, out of the fight, "
		.. "till your health is full.", { events = { "UNIT_COMBAT" }, filter = function(_, unit, action)
			return ns.Flag(unit == "player") and ns.Flag(action == "WOUND")
		end })
	r:WaitFor("Waiting for the fight to end", { handsOff = true, check = function() return not InCombatLockdown() end })
	-- (Each frame, still hurt: an alpha that reads plain and under full is our
	-- own fade showing without the health one on top: the flicker.)
	local frames, dips, lowest = 0, 0, 1
	local watch = CreateFrame("Frame")
	watch:SetScript("OnUpdate", function()
		frames = frames + 1
		local alpha = entry.frame:GetAlpha()
		if Readable(alpha) and alpha < 0.99 then dips, lowest = dips + 1, math.min(lowest, alpha) end
	end)
	for i = 1, 8 do
		r:Sleep(0.5)
		r:Log(("out of the fight %.1f s: %s"):format(i * 0.5, EaseLine(entry)))
	end
	watch:SetScript("OnUpdate", nil)
	r:Verdict(frames > 0 and dips == 0, ("no dip in the 4 s after the fight: %d of %d frames showed only our own fade, "
		.. "lowest %.2f"):format(dips, frames, lowest))
	r:Shot("player frame up, still hurt")
	local _, answer = r:WaitFor("Did your player frame stay up without a flicker while hurt, then fade out smoothly once your health was full?",
		{ buttons = { "Yes", "No", "It never showed" } })
	r:Log("at your answer: " .. EaseLine(entry))
	r:Verdict(answer == "Yes", "stayed up while hurt, faded out at full health, you said " .. tostring(answer))
end

-- EllesmereUI loaded alone with Cinematic by the test itself, and your list
-- back after (as Dev/FlareUISupportTest.lua's solo and back steps).
local EUI_FRAME = "EllesmereUIUnitFrames_Player"
local function EuiSolo(r)
	if ns.AddonUp("EllesmereUIUnitFrames") then return r:Log("EllesmereUI already loaded") end
	if not ns.SoloAddons then return r:Fail("no /cine debug solo here (dev copy only)") end
	if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
	ns.SoloAddons("EllesmereUI", true)
	CinematicDB.hrTestSolo = true
	r:Log("solo for EllesmereUI: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
	r:WaitFor("Reload, for EllesmereUI alone with Cinematic",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end
local function EuiReal(r)
	if not ns.AddonUp("EllesmereUIUnitFrames") then return r:Fail("EllesmereUI's unit frames aren't loaded") end
	r:AddonReady("EllesmereUI")
	RealStep(r, EUI_FRAME)
end
local function EuiBack(r)
	if not CinematicDB.hrTestSolo then return r:Log("EllesmereUI was loaded already: list left as it was") end
	CinematicDB.hrTestSolo = nil
	ns.SoloAddons("off", true)
	r:WaitFor("Reload, to get your addons back",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

-- The first fall after a /reload brings your health up, with your own
-- settings (the user, 2026-12-13: it didn't; Frames.lua's FirstMaxHealth).
local function FallReload(r)
	r:WaitFor("Reload first: it's the first hit after a load that was missed",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end
local function FallStep(r)
	WaitCine(r)
	local bar
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name == "CinematicPersonalResource" then bar = entry end
	end
	local changes, watch = 0, CreateFrame("Frame")
	watch:RegisterUnitEvent("UNIT_HEALTH", "player")
	watch:SetScript("OnEvent", function() changes = changes + 1 end)
	local cause, since = ns.AfterFightCause()
	r:Log(("before: calm %s (%s s), health bar %s"):format(tostring(cause), Num(since), Num(bar and bar.alpha)))
	if cause then
		r:WaitFor("Waiting for your Calm Timer to end", { handsOff = true, check = function() return not ns.AfterFightCause() end })
	end
	r:WaitFor("Jump off something high enough to get hurt, with no mob around.",
		{ events = { "UNIT_COMBAT" }, filter = function(_, unit, action)
			return ns.Flag(unit == "player") and ns.Flag(action == "WOUND")
		end })
	r:Sleep(0.5)
	local fighting = InCombatLockdown()
	cause = ns.AfterFightCause()
	r:Log(("hurt: calm %s, in a fight %s, health changes since the step began %d"):format(tostring(cause), tostring(fighting), changes))
	watch:UnregisterAllEvents()
	if fighting or cause == "fight" then return r:Skip("a fight, not a fall") end
	r:Verdict(cause == "fall", "the fall opened the Calm Timer: " .. tostring(cause))
	r:Sleep((ns.db.fadeInTime or 0) + 0.5)
	if bar then
		r:Verdict((bar.alpha or 0) > 0.9, ("your health bar under your character is up: %s, %d health change(s)"):format(
			Num(bar.alpha), changes))
	end
	r:Shot("after the fall", { behind = _G.PersonalResourceDisplayFrame })
end

-- The power bars under your character stay up as a fight starts and as it
-- ends, your power under their Keep up share all along (card
-- 2026-12-13-power-bars-dip). The share's answer is forced to "under", so
-- neither your class nor what you spend matters; all the rest is the real
-- pass and real bars in a real fight. The bars' alpha is secret while the
-- share holds them: one that reads plain and under full is our own fade
-- showing alone, the dip the fix took out.
local function PowerBarsStep(r)
	WaitCine(r)
	local display, entry = _G.PersonalResourceDisplayFrame, nil
	for _, each in ipairs(ns.managed or {}) do
		if each.name == "CinematicPersonalPower" then entry = each end
	end
	if not entry or not display or GetCVar("nameplateShowSelf") ~= "1" then
		return r:Skip("no Personal Resource Display on this character")
	end
	Quiet(setmetatable({}, { __newindex = function(_, key, value) r:Set(key, value) end }))
	r:Set("prdKeepUp", true)
	ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prPowerPrd", 1, 0, 0) -- (fights; out of them the forced share)
	r:Set("calmTime", 2)
	-- (Slow, so a shot lands half way through.)
	r:Set("fadeOutTime", 4)
	r:Set("fadeInTime", 0.5)
	realThreshold = ns.ThresholdSecret
	local spec = { powerType = (UnitPowerType("player")), share = 1, range = 0.01, floor = 0 }
	ns.ThresholdSecret = function(setting, each) -- luacheck: ignore 431
		if each == entry then return spec end
		return realThreshold(setting, each)
	end
	ns.BumpSettings()
	local function Line()
		return ("the row's own fade %s, eased %s; %s"):format(Num(entry.alpha), tostring(ns.SecretEased(entry) or false),
			ns.DescribePersonalPower())
	end
	local function Stop()
		ns.ThresholdSecret = realThreshold
		realThreshold = nil
		ns.BumpSettings()
	end
	-- (Ready before you're asked to fight: out, and the bars held up by the share.)
	local since = GetTime()
	r:WaitFor("Getting the power bars ready", { handsOff = true,
		check = function() return not InCombatLockdown() and (entry.alpha == 0 or GetTime() - since > 20) end })
	r:Sleep(1)
	r:Log("before the fight: " .. Line())
	if entry.alpha > 0 then
		Stop()
		return r:Skip("something else keeps your power bars up (the mouse on them, a target, their Show in row)")
	end
	if not ns.Flag(display:IsVisible()) or not ns.DescribePersonalPower():find("%(ours%)") then
		Stop()
		return r:Skip("the game doesn't draw your power bar now: " .. Chain(display))
	end
	r:Shot("before the fight: the power bar up, held by its share", { behind = display })
	-- Every frame: our own fade part way (counted: none means nothing was tested), a held bar reading plain.
	local watch = CreateFrame("Frame")
	local part = { frames = 0, partway = 0, dips = 0, low = 1 }
	watch:SetScript("OnUpdate", function()
		part.frames = part.frames + 1
		if entry.alpha > 0 and entry.alpha < 1 then part.partway = part.partway + 1 end
		for text in ns.DescribePersonalPower():gmatch("(%d%.%d%d) %(ours%)") do
			local alpha = tonumber(text)
			if alpha < 0.99 then
				part.dips, part.low = part.dips + 1, math.min(part.low, alpha)
			end
		end
	end)
	local function Judge(label)
		r:Verdict(part.partway > 0 and part.dips == 0, ("%s: %d frames, our own fade part way in %d, the power bar down with it in %d "
			.. "(lowest %.2f)"):format(label, part.frames, part.partway, part.dips, part.low))
		part.frames, part.partway, part.dips, part.low = 0, 0, 0, 1
	end
	r:WaitFor("Attack a training dummy or a weak mob.", { check = InCombatLockdown })
	r:WaitFor("Fading in", { handsOff = true, check = function() return entry.alpha >= 1 end })
	r:Log("in the fight: " .. Line())
	Judge("the fight starting")
	r:WaitFor("Finish the fight (or walk away), then stand still with your mouse off the power bar.",
		{ check = function() return not InCombatLockdown() end })
	-- (A fight straight after would bring it back up: no wait without an end.)
	since = GetTime()
	local function FadedTo(alpha) return entry.alpha <= alpha or GetTime() - since > 20 end
	r:WaitFor("The power bars' fade after the fight", { handsOff = true, check = function() return FadedTo(0.6) end })
	r:Log("half way out: " .. Line())
	r:Shot("after the fight, our own fade half way: the power bar still up", { behind = display, before = 0.1 })
	r:WaitFor("The power bars' fade after the fight", { handsOff = true, check = function() return FadedTo(0) end })
	r:Sleep(1)
	r:Log("after the fight: " .. Line())
	r:Verdict(entry.alpha == 0, "our own fade ended: " .. Num(entry.alpha))
	Judge("the fight ended")
	watch:SetScript("OnUpdate", nil)
	r:Shot("after the fight: the power bar up, held by its share", { behind = display })
	r:Verdict(ns.secretEaseOff == nil, "never refused: " .. tostring(ns.secretEaseOff or "no error"))
	Stop()
end

-- Health full while mana is still under its Keep up share (a player's report
-- 2026-12-19: the player frame went, then came back). Which curves the frame
-- goes by is readable, though health and mana aren't: logged as it changes,
-- and shot every few seconds.
local function ManaFullStep(r)
	WaitCine(r)
	local entry = PlayerEntry()
	if not entry then return r:Skip("no player frame the ease can draw") end
	local powerType = UnitPowerType("player")
	if Readable(powerType) and powerType ~= 0 then return r:Skip("your power isn't mana now") end
	Quiet(setmetatable({}, { __newindex = function(_, key, value) r:Set(key, value) end }))
	ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prHealthPlayer", 1, 0.99, 0.99)
	ns.SetKeepUp(function(key, value) r:Set(key, value) end, "prPowerPlayer", 1, 0.9, 0.9)
	r:Set("prHealthPlayerFade", 0)
	r:Set("calmTime", 2)
	ns.BumpSettings()
	r:WaitFor("Cast on yourself till your mana is well under half, then jump off something for a little damage. "
		.. "No mobs.", { events = { "UNIT_COMBAT" }, filter = function(_, unit, action)
			return ns.Flag(unit == "player") and ns.Flag(action == "WOUND")
		end })
	r:Prompt("Now STOP casting. Sit and drink, hands off, mouse away. Watch your player frame as your health fills.",
		"45 s.", 45, nil, true)
	local start, shotAt, last = GetTime(), 0, nil
	while GetTime() - start < 45 do
		local spec = entry.manaSecret
		local by = not spec and "none" or spec.health and (spec.powerType and "health and power" or "health") or "power"
		if by ~= last then
			last = by
			r:Log(("%.1f s: frame goes by %s; fade %s"):format(GetTime() - start, by, Num(entry.alpha)))
		end
		if GetTime() - shotAt >= 8 then
			shotAt = GetTime()
			r:Shot(("player frame at %d s, by %s"):format(math.floor(shotAt - start), by), { pad = 4 })
		end
		r:Sleep(0.25)
	end
	r:Verdict(last == "health and power", "goes by both at once: " .. tostring(last))
	r:Verdict(ns.lowManaSecretError == nil, "never refused: " .. tostring(ns.lowManaSecretError or "no error"))
	local _, answer = r:WaitFor("While your mana wasn't full yet, did your player frame disappear and then come back?",
		{ buttons = { "Yes", "No", "Couldn't tell" } })
	r:Verdict(answer == "No", "stayed up till mana was back, you said it disappeared: " .. tostring(answer))
end

ns.TestKit.Define({
	name = "hrtest",
	key = "hrtestTest",
	title = "Health & Resources test",
	about = "Health & Resources' Opacity while hidden, and Show below with Fade range by health and by mana",
	needs = "A mana user (not in a form), health and mana full, out of a fight",
	cineMode = true, -- (you turn it on: the page fades your frames in CineMode)
	settings = KEYS,
	files = { "UI/PersonalResources.lua", "Frames.lua" },
	putBack = function()
		Sign(false)
		if swatches then swatches:Hide() end
		if realThreshold then ns.ThresholdSecret, realThreshold = realThreshold, nil end
		return "the red sign hidden"
	end,
	steps = {
		{ run = RunHR, key = "opacity", title = "Opacity while hidden: 40%", handsOff = true,
			ask = "Opacity: stand still, mouse away from your frames. Your player frame and resource bars should be FAINT "
				.. "(40%), not gone, not full (hands off).",
			setup = function(db)
				Quiet(db)
				for _, key in ipairs({ "prAlphaPlayer", "prAlphaPet", "prAlphaPrd", "prAlphaPrdPower", "prAlphaMana" }) do
					db[key] = 0.4
				end
				local want = {}
				for name in pairs(WATCH) do want[name] = 0.4 end
				return want
			end },
		{ run = RunHR, key = "health", title = "Show below by your health, with Fade range", handsOff = true,
			ask = "Health fade: stand still with your health FULL, mouse away. Your player frame should be HALF "
				.. "see-through, fading in by your health (hands off).",
			setup = function(db)
				Quiet(db)
				local health = Share(UnitHealth("player"), UnitHealthMax("player"))
				if health and health < 0.06 then return nil, "health too low for the test" end
				-- (Health 2.5% over the share, with 5% of range: halfway in. Secret
				-- (WoW Forever, even out of fights): taken as full, the game's
				-- curve sets the alpha.)
				db.prHealthPlayer = math.min(0.975, (health or 1) - 0.025)
				db.prFadeRange = 0.05
				local want = (db.prHealthPlayer + 0.05 - (health or 1)) / 0.05
				return PlayerWants(want), nil, health == nil
			end },
		{ run = RunHR, key = "mana", title = "Show below by your mana, with Fade range", handsOff = true,
			ask = "Mana fade: stand still with your mana FULL, mouse away. Your player frame should be HALF see-through, "
				.. "fading in by your mana (hands off).",
			setup = function(db)
				Quiet(db)
				local powerType = UnitPowerType("player")
				if Readable(powerType) and powerType ~= 0 then
					return nil, "your power isn't mana now (form or class): log a mana user, or change form"
				end
				local mana = Share(UnitPower("player", 0), UnitPowerMax("player", 0))
				-- (Secret: mana taken as full, the game's curve sets the alpha.)
				db.prPowerPlayer = math.min(0.975, (mana or 1) - 0.025)
				db.prFadeRange = 0.05
				local want = (db.prPowerPlayer + 0.05 - (mana or 1)) / 0.05
				return PlayerWants(want), nil, mana == nil
			end },
		{ run = RunHR, key = "drain", title = "mana drained: frames fade in near 50%", length = 60,
			ask = "Mana drain: cast spells on YOURSELF (heals, buffs), not at enemies, till your mana is well under half. "
				.. "Mouse away from your frames. Your player frame AND the mana bar under your character should fade in as "
				.. "mana nears 50%, with the red sign below. Screenshots every 5 sec.",
			setup = function(db)
				Quiet(db)
				local powerType = UnitPowerType("player")
				if Readable(powerType) and powerType ~= 0 then
					return nil, "your power isn't mana now (form or class): log a mana user, or change form"
				end
				db.prPowerPlayer = 0.5
				db.prPowerPrd = 0.5
				-- (Health's shares as they start out too: the frame has both, as in
				-- play. Only mana at 0 once let health's curve win, 2026-11-13.)
				db.prHealthPlayer = 0.95
				db.prHealthPrd = 0.95
				db.prFadeRange = 0.05
				return {}, nil, true
			end,
			tick = function(r, step, now)
				Sign(true, 0.5)
				if now - (step.shotAt or 0) >= 5 then
					step.shotAt = now
					step.shots = (step.shots or 0) + 1
					local ok = pcall(Shot)
					r:Log(("drain screenshot %d: WoWScrnShot_%s%s"):format(step.shots, date("%m%d%y_%H%M%S"),
						ok and "" or " (failed)"))
				end
				-- (Every 2 seconds whatever changed: mana is secret, so the line may not.)
				if now - (step.loggedAt or 0) >= 2 then
					step.loggedAt, step.last = now, nil
				end
			end,
			verdict = function(r, step)
				if not step.cine then return r:Fail("CineMode was turned off during the recording") end
				r:Verdict((step.shots or 0) > 0, ("drain: %d screenshots taken (Screenshots folder), curve error %s: "
					.. "check log looks at them"):format(step.shots or 0, tostring(ns.lowManaSecretError)))
			end },
		{ run = ClampStep, key = "clamp", title = "a secret kept between two others", handsOff = true,
			proven = "hrtest run 1 (q3697): every swatch matched its plain twin" },
		{ run = EaseStep, key = "ease", title = "your player frame faded in and out, 6 s each", handsOff = true,
			proven = "hrtest run 1 (q3697): shots hidden, half, up, half, hidden" },
		{ run = RealStep, key = "real", title = "the same by your real health",
			proven = "hrtest run 2 (q6834): up after a fight while hurt, faded out at full health" },
		{ run = EuiSolo, key = "euisolo", title = "EllesmereUI alone with Cinematic", proven = "hrtest run 4 (q13c2)" },
		{ run = EuiReal, key = "eui", title = "the same on EllesmereUI's player frame",
			proven = "hrtest run 4 (q13c2): its own frame, 0 of 438 frames dipped, faded out at full" },
		{ run = EuiBack, key = "euiback", title = "your addon list back", proven = "hrtest run 4 (q13c2)" },
		{ key = "euidone", title = "done", handsOff = true, proven = "hrtest run 4 (q13c2)", run = function(r)
			r:Log("addons now: " .. (ns.AddonUp("EllesmereUIUnitFrames") and "EllesmereUI loaded" or "your list"))
		end },
		{ run = FallReload, key = "fallreload", title = "a Reload, before the fall", proven = "hrtest run 5 (q21a5)" },
		{ run = FallStep, key = "fall", title = "the first fall after it brings your health up",
			proven = "hrtest run 5 (q21a5): the first health change after the reload, Calm Timer open, bar up" },
		{ run = PowerBarsStep, key = "powerbars", title = "the power bars stay up as a fight starts and ends",
			proven = "hrtest run 6 (q71b4): our own fade part way in 361 frames, the bars down with it in none" },
		{ run = ManaFullStep, key = "manafull", title = "health full, mana not: the player frame stays up" },
	},
})

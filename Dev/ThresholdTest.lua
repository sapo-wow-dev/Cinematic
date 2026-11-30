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
local KEYS = { "personalResources", "prHealthPlayer", "prPowerPlayer", "prPetHealth", "prHealthPrd", "prPowerPrd",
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
	},
})

-- /cine debug flickertest [steps]: one run checking that your player frame
-- stays up while your health isn't full (Health & Resources' Show below at
-- 99%) and doesn't go up and down (a player's report 2026-11-14: hurt or a
-- ghost, it flickered). Sets the page's settings itself (the kit's undo puts
-- yours back, at the next login too if you /reload mid-run). Every change of
-- the frame's state goes to the log with a screenshot every 5 seconds and a
-- verdict per step. In CineMode: each step waits for you to turn it on.
-- A kit test (Dev/TestKit.lua), its steps ("flickertest 2": only that one):
--   1 hurt     out of combat, lose some health: the frame comes up and STAYS
--   2 share95  as profiles from v2.0.97 have it (health and power 95%, 5%
--              fade range), lose a LOT of health, mana full: up, no blinking
--   3 ghost    as a ghost: the frame fades out and STAYS down (skipped if
--              you're not dead or a ghost)
-- Into CinematicDB.flickerTestLog (the kit's). Dev copy only (CinematicDev.toc).
local _, ns = ...

local SAMPLE = 0.1      -- seconds between samples
local SHOT_EVERY = 5    -- seconds between screenshots
local KEYS = { "personalResources", "prHealthPlayer", "prPowerPlayer", "prFadeRange", "prAlphaPlayer",
	"fightWaitPull" }
local PLAYER_FRAMES = { PlayerFrame = true, ElvUF_Player = true, DaylightUIFrame_player = true,
	EllesmereUIUnitFrames_Player = true, FlareUI_UF_Player = true }

local function Secret(value) return issecretvalue and issecretvalue(value) or false end
local function Num(value)
	if value == nil then return "nil" end
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Dead() return ns.Flag(UnitIsDeadOrGhost("player")) and true or false end

-- The page as it starts out: up while health or power isn't full.
-- (share95: as profiles updated in v2.0.97 have it, health and power 95%
-- with a 5% Fade range: two secret curves, health's and mana's.)
local function NotFullRules(r, share95)
	r:Set("personalResources", true)
	r:Set("prHealthPlayer", share95 and 0.95 or 0.99)
	r:Set("prPowerPlayer", share95 and 0.95 or 0.99)
	r:Set("prFadeRange", share95 and 0.05 or 0)
	r:Set("prAlphaPlayer", 0)
	r:Set("fightWaitPull", false)
end

-- The player frame the game draws (ours or an addon's).
local function PlayerEntry()
	local first
	for _, entry in ipairs(ns.managed or {}) do
		if entry.name and PLAYER_FRAMES[entry.name] then
			local ok, visible = pcall(entry.frame.IsVisible, entry.frame)
			if ok and visible == true then return entry end
			first = first or entry
		end
	end
	return first
end

-- One sample: whether the frame is up now, and why. Up: a share keeps it up
-- (KeepYourFrameUp), the game's health curve sets its alpha (hurt: drawn),
-- or its fade alpha is over half.
local function Sample(r, step, now)
	local entry = PlayerEntry()
	if not entry then
		step.missing = true
		return
	end
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	local okKeep, keep = pcall(ns.KeepYourFrameUp, "portraitWhenNotFull", entry, false, fighting)
	local spec = entry.manaSecret
	local curve = spec and (spec.health and ("health at " .. Num(spec.share)) or ("power " .. Num(spec.powerType)))
	local alpha = entry.alpha
	local up = (okKeep and keep == true) or (spec and spec.health and true) or (type(alpha) == "number"
		and not Secret(alpha) and alpha > 0.5) or false
	local health, max = UnitHealth("player"), UnitHealthMax("player")
	local secret = Secret(health)
	step.secretSeen = step.secretSeen or secret
	step.readableSeen = step.readableSeen or not secret
	step.fighting = step.fighting or fighting
	step.ghostSeen = step.ghostSeen or Dead()
	local okEff, drawn = pcall(entry.frame.GetEffectiveAlpha, entry.frame)
	local state = ("%s up %s, keep %s, game curve %s, fade %s, drawn %s, health %s/%s, dead/ghost %s, fight %s, CineMode %s")
		:format(entry.name, tostring(up), okKeep and tostring(keep) or ("error " .. tostring(keep)), curve or "no",
		Num(alpha), okEff and Num(drawn) or "?", Num(health), Num(max), tostring(Dead()), tostring(fighting),
		tostring(ns.lastCinematic and true or false))
	if state ~= step.last then
		step.last = state
		r:Log(("%s %.1fs %s"):format(step.key, now - step.at, state))
	end
	-- (Flicker: down after being up, then up again.)
	if up ~= step.up then
		if up then
			step.ups = (step.ups or 0) + 1
			if step.wentDown then
				step.flickers = (step.flickers or 0) + 1
				r:Log(("%s FLICKER %d: back up %.1fs after going down"):format(step.key, step.flickers, now - step.downAt))
			end
		elseif step.up then
			step.wentDown, step.downAt = true, now
		end
		step.up = up
	end
	step.endUp = up
	step.cine = step.cine and (ns.lastCinematic and true or false)
end

-- The step's verdict: true (PASS), false (FAILED) or nil (not checked), and why.
local function Judge(step)
	if step.missing then return false, "no player frame found among the faded frames" end
	if not step.cine then return nil, "NOT CHECKED, CineMode was off at some point" end
	local path = step.secretSeen and (step.readableSeen and "health secret part of the time" or "health secret (the fix's path)")
		or "health readable (the fix's path not reached: try again in a group)"
	local fight = step.fighting and ", a fight came in (not a fair test)" or ""
	-- (A ghost: the frame stays down, Show below doesn't count you dead, 2026-11-19.)
	if step.ghost then
		if step.ups then return false, ("the frame came up %d times as a ghost (%s%s)"):format(step.ups, path, fight) end
		return true, ("stayed down as a ghost (%s%s), %d screenshots"):format(path, fight, step.shots or 0)
	end
	if not step.ups then return false, ("the frame never came up (%s%s)"):format(path, fight) end
	if (step.flickers or 0) > 0 then
		return false, ("flickered %d times (%s%s)"):format(step.flickers, path, fight)
	end
	return true, ("came up and stayed (%s%s), %d screenshots"):format(path, fight, step.shots or 0)
end

-- One step: CineMode on first, the page's rules, then sampled for its length.
local function Record(spec)
	return function(r)
		if not ns.lastCinematic then
			r:WaitFor("Turn CineMode ON, then stand still with your mouse away from your frames.",
				{ check = function() return ns.lastCinematic end })
		end
		if spec.ghost and not Dead() then
			return r:Skip("you weren't dead or a ghost: as a ghost, run /cine debug flickertest 3")
		end
		NotFullRules(r, spec.share95)
		r:Log(("%s start, client %s"):format(spec.key, ns.isRetail and "retail" or "Forever/Classic"))
		local step = { key = spec.key, at = GetTime(), cine = true, ghost = spec.ghost }
		r:Prompt(spec.say, nil, spec.length)
		local ticker
		ticker = C_Timer.NewTicker(SAMPLE, function()
			-- (Stopped or skipped: no more samples.)
			if ns.TestKit.Running() ~= r or r.stopped or r.step == nil or r.step.key ~= spec.key then
				return ticker and ticker:Cancel()
			end
			local ok, err = pcall(Sample, r, step, GetTime())
			if not ok then r:Log("sample error: " .. tostring(err)) end
		end)
		for _ = 1, math.ceil(spec.length / SHOT_EVERY) do
			step.shots = (step.shots or 0) + 1
			r:Log(("%s screenshot %d at %s"):format(step.key, step.shots, date("%m%d%y_%H%M%S")))
			pcall(Screenshot)
			r:Sleep(SHOT_EVERY)
		end
		ticker:Cancel()
		local ok, why = Judge(step)
		if ok == nil then r:Skip(spec.key .. ": " .. why) else r:Verdict(ok, spec.key .. ": " .. why) end
	end
end

local STEPS = {
	{ key = "hurt", length = 40, say = "HURT: out of combat, lose some health (jump from a height), then " ..
		"stand still, mouse away from your frames. Your player frame should come up and STAY up, no blinking, " ..
		"until your health is full again" },
	{ key = "share95", length = 40, share95 = true, say = "HURT AT 95%: mana FULL, out of combat, lose a LOT " ..
		"of health (a big fall, under 90%), then stand still, mouse away. Your player frame should come up and " ..
		"STAY up, no blinking, fading out as you near 100%" },
	{ key = "ghost", length = 30, ghost = true, say = "GHOST: as a ghost (released), stand still, mouse " ..
		"away from your frames. Your player frame should fade out and STAY down (dead isn't low health)" },
}

local steps = {}
for i, spec in ipairs(STEPS) do
	steps[i] = { key = spec.key, title = spec.say:match("^[^:]+") .. ": your frame sampled for " .. spec.length .. " s",
		run = Record(spec) }
end

ns.TestKit.Define({
	name = "flickertest",
	key = "flickerTest",
	title = "Player frame flicker",
	about = "your player frame stays up while your health isn't full, and down as a ghost, in CineMode",
	needs = "Somewhere to fall from (out of combat); for step 3, be a ghost",
	cineMode = true, -- (the test is about CineMode: you turn it on)
	settings = KEYS,
	files = { "UI/PersonalResources.lua", "Effects.lua" },
	steps = steps,
})

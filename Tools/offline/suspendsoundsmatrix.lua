-- Cards and their cue sounds while Cinematic is stopped for the session (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-01-suspend-sounds.md):
--   python -I Tools/offline/run.py Tools/offline/suspendsoundsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/suspendsoundsmatrix.lua forever --base <ref>
-- ns.Suspend (a safety stop, /cine panic, a dev test pausing it) says it put
-- your settings back. A fight's card with its cue (Entering combat), a cue on
-- its own (a boss kill's: CombatSoundRules.lua) or Vitals Vision's sound file,
-- with the game's ambient sound on or off; Cinematic running, stopped, resumed,
-- or stopped while the cue plays ("mid"). Each cell: whether a card showed,
-- whether a sound played, and Sound_AmbienceVolume after (yours, or held at
-- the cue's level). The rule: stopped, no card, no sound, your volume as it
-- is; a stop mid-cue gives your volume back at once. (2026-12-01, the simprobe
-- run: a fight's cue set Sound_AmbienceVolume after a stop, x7.)
local client = arg and arg[1] or "forever"
local cvars = { Sound_EnableAmbience = "1", Sound_AmbienceVolume = "0.6", Sound_SFXVolume = "1",
	Sound_EnableAllSound = "1" }
local plays = 0
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- (A card's cue comes 0.25 s after it: run at once. Longer waits never come.)
	C_Timer.After = function(secs, fn) if secs <= 0.25 then fn() end end
	GetCVar = function(name) return cvars[name] end
	SetCVar = function(name, value) cvars[name] = tostring(value) end
	PlaySound = function() plays = plays + 1 return true, plays end
	PlaySoundFile = function() plays = plays + 1 return true, plays end
	StopSound = function() end
	IsInInstance = function() return false, "none" end
	UnitExists = function() return false end
	UnitIsUnit = function() return false end
end)
-- luacheck: pop
local db = ns.db
db.enabled = true
ns.LetterboxUp = function() return true end -- (the fight card goes in the letterbox's bar: one up)
ns.suspendQuiet = true -- (no chat line, no dev error window: a test pausing it)
local YOURS = "0.6"

local shown
local Fire = ns.Cards.Fire
ns.Cards.Fire = function(id, card, ...)
	local ok = Fire(id, card, ...)
	if ok and id == "combatIn" then shown = true end
	return ok
end

local function Trigger(path)
	if path == "card" then
		ns.CardFightCard(true)
	elseif path == "cue" then
		ns.PlayCombatSound(700, 1)
	else
		ns.PlayAmbienceFile(700, 1, 2)
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "suspend-sounds",
	fixed = { client = client },
	dims = {
		{ "path", { "card", "cue", "file" } },
		{ "state", { "running", "stopped", "resumed", "mid" } },
		{ "ambience", { "on", "off" } },
	},
	cell = function(c)
		if ns.IsSuspended() then ns.Resume() end
		-- (The cell before's card and cue put away, as a safety stop's clean-ups do.)
		ns.RunSafetyClears()
		db.cards, db.combatOnEnter = true, true
		db.combatHeldAmbience = nil
		cvars.Sound_AmbienceVolume = YOURS
		cvars.Sound_EnableAmbience = c.ambience == "on" and "1" or "0"
		plays, shown = 0, false
		if c.state == "stopped" or c.state == "resumed" then ns.Suspend("suspendsoundsmatrix") end
		if c.state == "resumed" then ns.Resume() end
		Trigger(c.path)
		if c.state == "mid" then ns.Suspend("suspendsoundsmatrix") end
		local out = ("%s%s %s"):format(c.path == "card" and (shown and "card " or "no card ") or "",
			plays > 0 and "played" or "silent", cvars.Sound_AmbienceVolume == YOURS and "yours" or "held")
		if ns.IsSuspended() then ns.Resume() end
		ns.RunSafetyClears()
		return out
	end,
	pins = {
		-- (Running: the cue at its level on the Ambience channel, held till it's done.)
		{ "ambience=on", "played held" },
		{ "path=card ambience=on", "card played held" },
		-- (The game's ambient sound off: a sound effect, your volume untouched.)
		{ "ambience=off", "played yours" },
		{ "path=card ambience=off", "card played yours" },
		-- (Stopped: nothing.)
		{ "state=stopped", "silent yours" },
		{ "path=card state=stopped", "no card silent yours" },
		-- (Stopped mid-cue: it played, your volume back at once.)
		{ "state=mid", "played yours" },
		{ "path=card state=mid", "card played yours" },
	},
})

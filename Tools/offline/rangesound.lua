-- Range Vision's Sound row (the user, 2026-12-12: a sound "for coming in and
-- out of range", picked on our Sounds panel; Tools/range-vision-sound-plan.md).
--   python -I Tools/offline/run.py Tools/offline/rangesound.lua [forever|retail]
-- When it plays (the same live enemy crossing, each sound on its own, at most
-- one a second) and when it must not (a first answer, another target, a friend,
-- a corpse, the Test, its row not here, stopped); what it asks of the game;
-- how it plays (Effects volume, no Ambience volume held, a card's cue left
-- alone); the Sounds panel in its one-sound way and the cards' as before; the page.
-- luacheck: ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, Check, Run, Answer, wow = env.ns, env.RH, env.Check, env.Run, env.Answer, env.wow
local D = ns.DEFAULTS
Check(D.rangeSoundIn == 0 and D.rangeSoundOut == 0 and D.rangePlaceAlwaysSound == true
	and D.rangePlaceSpellSoundMAGE == "auto", "a new player: no sounds, Always, Auto")
Check(#ns.RANGE_PLACES == 7 and ns.RANGE_PLACE_ROW.Sound == "range:sound", "its own Show in row, not one of the places")

local played, stopped, handle = {}, nil, 0
PlaySound = function(id, channel)
	handle = handle + 1
	played[#played + 1] = { id = id, channel = channel, at = env.now, handle = handle }
	return true, handle
end
StopSound = function(h) if stopped then stopped[h] = true end end
local ambience = 0
local setCVar = SetCVar
SetCVar = function(name, ...) if name == "Sound_AmbienceVolume" then ambience = ambience + 1 end return setCVar(name, ...) end
env.cvars.Sound_EnableAmbience, env.cvars.Sound_AmbienceVolume, env.cvars.Sound_SFXVolume = "1", "0.2", "1"
env.cvars.Sound_EnableAllSound = "1"

env.EventMode()
local cine, rows = false, {}
ns.IsCineModeOn = function() return cine end
ns.RowOnNow = function(key) return rows[key] ~= false end
ns.db.handleRangeHint = true
env.Only()
local function Set(into, out)
	ns.db.rangeSoundIn, ns.db.rangeSoundOut = into, out
	ns.RangeHintRefresh()
end
-- A fresh enemy, out of range (or in), long after the last sound.
local function Fresh(inRange)
	env.Target(false)
	Run(3)
	Answer(133, inRange == true, true)
	env.Target(true)
	Run(0.2)
	played = {}
end
local function Said() -- ids played, in order
	local ids = {}
	for i, each in ipairs(played) do ids[i] = each.id end
	return table.concat(ids, " ")
end

-- Off: nothing asked, nothing watched.
Set(0, 0)
Fresh()
local asked = env.asked
Answer(133, true)
Run(2)
Check(Said() == "" and env.asked == asked and next(env.checksOn) == nil and env.LiveTickers() == 0,
	"None and None, no looks: nothing played, asked or watched")

Set(206593, 206823)
Fresh()
Check(Said() == "" and env.checksOn[133] == true and RH.Sound().why == "out of range",
	"an enemy targeted out of range: silent, the spell's check on")
Answer(133, true)
Run(0.1)
Check(Said() == "206593" and played[1].channel == "SFX", "into range: the Coming in sound, at your Effects volume")
Run(2)
Answer(133, false)
Run(0.1)
Check(Said() == "206593 206823", "out of range: the Going out sound")
Check(ambience == 0 and ns.db.combatHeldAmbience == nil, "your Ambience volume never touched")
Fresh(true)
Run(5)
Check(Said() == "", "standing in range: silent, however long")

-- One of them only.
Set(206593, 0)
Fresh()
Answer(133, true) Run(1.5) Answer(133, false) Run(1.5) Answer(133, true) Run(0.1)
Check(Said() == "206593 206593", "Going out None: coming in only")
Set(0, 206823)
Fresh()
Answer(133, true) Run(1.5) Answer(133, false) Run(0.1)
Check(Said() == "206823", "Coming in None: going out only")

-- Back and forth on the edge.
Set(206593, 206823)
Fresh()
for i = 1, 9 do Answer(133, i % 2 == 1) Run(0.1) end -- (ends in range)
Check(Said() == "206593", "nine crossings in 0.9 s: one sound (" .. Said() .. ")")
Run(2)
Check(Said() == "206593", "ended on that side: no second one")
Fresh()
for i = 1, 4 do Answer(133, i % 2 == 1) Run(0.1) end -- (ends out)
Run(2)
Check(Said() == "206593 206823" and played[2].at - played[1].at >= 1 and played[2].at - played[1].at < 1.15,
	"ended on the other side: its sound a second after the first")

-- Not a crossing.
Fresh()
Answer(133, true, true) -- (the next enemy is in range)
env.Target(true)
Run(2)
Check(Said() == "", "a tab from a far enemy to a near one: silent")
Fresh(true)
env.Target(false) Run(2)
Check(Said() == "", "the target dropped: silent")
Fresh()
env.target.dead = true
wow.Fire("UNIT_HEALTH", "target")
Answer(133, true)
Run(2)
Check(Said() == "", "a corpse: silent")
env.Target(true, false, true)
Answer(133, false) Run(1) Answer(133, true) Run(2)
Check(Said() == "", "a friend: silent")
Fresh()
Answer(133, nil) Run(1) Answer(133, false) Run(1)
Check(Said() == "", "no answer for a moment, the same side after: silent")
Fresh()
RH.Demo(2) Answer(133, true) Run(1)
Check(Said() == "", "the Test: silent")
Run(3)
RH.Demo(0)
ns.RangeHintRefresh()
Fresh()
ns.RangeHintPickSpell(2136, "Sound")
Answer(2136, true, true)
ns.RangeHintRefresh()
Run(2)
Check(Said() == "" and RH.Sound().spell == 2136, "another spell picked, in its range: silent, that one asked")
ns.db[ns.RangeHintSpellKey("Sound")] = nil
ns.RangeHintRefresh()

-- Its Show in row, in CineMode.
cine = true
rows["range:sound"] = false
Fresh()
Answer(133, true) Run(2)
Check(Said() == "", "in CineMode, its Show in row off here: silent")
rows["range:sound"] = nil
Run(1) Answer(133, false) Run(0.2)
Check(Said() == "206823", "on again: the next crossing plays")
cine = false

-- Off and stopped.
Fresh()
ns.db.handleRangeHint = false
ns.RangeHintRefresh()
Answer(133, true) Run(2)
Check(Said() == "" and next(env.checksOn) == nil, "Enable Page off: silent, no check left on")
ns.db.handleRangeHint = true
ns.RangeHintRefresh()
local suspended = ns.IsSuspended
ns.IsSuspended = function() return true end
Check(ns.PlayOwnSound(856) == false and Said() == "", "Cinematic stopped: not played")
ns.IsSuspended = suspended

-- A row asking the same spell: one question a check.
ns.RangeHintPickSpell(133, "You")
env.Only("rangeLookReticle")
ns.RangeHintRefresh()
Fresh()
asked = env.asked
local checks = RH.stats.checks
Answer(133, true) Run(0.1)
Check(RH.stats.checks > checks and env.asked - asked <= RH.stats.checks - checks,
	("the same spell as Under you's: asked once a check (%d in %d)"):format(env.asked - asked, RH.stats.checks - checks))
env.Only()

-- Beside a card's cue: neither stops the other. Its own: one at a time.
played, stopped = {}, {}
ns.PlayCombatSound(700, 1)
local cue = played[1].handle
ns.PlayOwnSound(206593)
Check(not stopped[cue], "a fight's cue playing: left alone")
local mine = played[2].handle
ns.PlayCombatSound(698, 1)
Check(stopped[cue] and not stopped[mine], "a new cue: stops its own kind, not ours")
ns.PlayOwnSound(206823)
Check(stopped[mine], "a second of ours: the first one stopped")

-- The Sounds panel: one sound, ours played its own way; then a card's, as before.
for _, id in ipairs({ 206593, 206823, 856, 857, 5274, 5275, 218229, 218517 }) do
	local entry = ns.COMBAT_SOUND[id]
	if not (entry and entry[3] == "Alerts") then Check(false, "in the Alerts group: " .. id) end
end
do
	local got
	-- (As in the game: OnShow only as a hidden frame shows, a new one already
	-- shown. The panel's first open missed it and sat mid-screen, over the
	-- settings and under the row's popup: q2c8c.)
	local M = wow.Methods
	local show, panelWas = M.Show, rawget(_G, "SettingsPanel")
	M.Show = function(self)
		local was = self:IsShown()
		show(self)
		local fn = not was and self:GetScript("OnShow")
		if fn then fn(self) end
	end
	local settings = CreateFrame("Frame", nil, UIParent)
	settings.IsShown = function() return true end
	settings.GetLeft, settings.GetRight = function() return 100 end, function() return 1020 end
	env.names[settings] = "settings"
	rawset(_G, "SettingsPanel", settings)
	local recording = env.record
	env.record = true
	local frame = ns.OpenSoundPicker(206593, function(id) got = id end, "Coming in", { "Alerts", "Chimes", "Bells" })
	local at = table.concat(rawget(frame, "_points") or {}, "; ")
	Check(at:find("settings", 1, true) ~= nil and at:find("CENTER", 1, true) == nil, "its first open docked beside the settings: " .. at)
	M.Show, env.record = show, recording
	rawset(_G, "SettingsPanel", panelWas)
	Check(frame.title:GetText() == "Coming in" and frame.group == "Alerts" and frame.list[1][1] == 206593, "opens on Alerts, our pairs first")
	local names, twice = {}, false
	for _, button in ipairs(frame.groups) do
		local name = button:IsShown() and button.text:GetText()
		if name then
			if names[name] then twice = true end
			names[#names + 1], names[name] = name, true
		end
	end
	Check(names[2] == "Chimes" and names[3] == "Bells" and not twice and #names == #ns.COMBAT_SOUND_GROUPS,
		("every group once, ours first (%d)"):format(#names))
	played = {}
	local function Click(button) button:GetScript("OnClick")(button) end
	Click(frame.rows[2].play)
	Check(played[1] and played[1].id == 206823 and played[1].channel == "SFX" and got == nil, "its play: as the row plays it, nothing picked")
	Click(frame.rows[2].pick)
	Check(got == 206823 and (frame.rows[1].pick:GetText() or "") == "+", "a pick takes the last one's place")
	Click(frame.rows[2].pick)
	Check(got == 0, "its tick taken off: None")
end

-- The page.
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangesound", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
Set(0, 0)
local row = ns.rangePlaceRows and ns.rangePlaceRows.Sound
Check(row ~= nil and row.look ~= nil and row.range ~= nil and row.when ~= nil and row.hear ~= nil, "its row on the page")
if row then
	local function Words()
		row.look:Refresh() row.range:Refresh() row.when:Refresh()
		return row.look:GetText(), row.range:GetText(), row.when.words:GetText()
	end
	-- (The whole page read again, as opening it does: the speaker had no
	-- Refresh and stopped it in game, q6433; this only read its three cells.)
	local fine, why = pcall(ns.RefreshOptions)
	Check(fine, "the whole page refreshes: " .. tostring(why))
	local look, range, when = Words()
	Check(look == "None" and range == "-" and when == "-", ("none: %s, %s, %s"):format(tostring(look), tostring(range), tostring(when)))
	local pop = ns.rangePlaceOpen("Sound", "look")
	local lines = ns.rangeSoundLines
	Check(pop ~= nil and lines ~= nil and #lines == 2, "its popup: two lines")
	local function Click(button) button:GetScript("OnClick")(button) end
	Click(lines[1].change)
	Click(_G.CinematicCombatSoundPicker.rows[1].pick)
	look, range, when = Words()
	Check(ns.db.rangeSoundIn == 206593 and ns.db.rangeSoundOut == 0 and look == "Soft chime in" and when == "Coming in"
		and range:find("Auto", 1, true) ~= nil, ("Coming in picked on the panel: %s, %s, %s"):format(look, range, when))
	Click(lines[2].change)
	Click(_G.CinematicCombatSoundPicker.rows[2].pick)
	look, _, when = Words()
	Check(ns.db.rangeSoundOut == 206823 and when == "In and out" and look == "Soft chime in / Soft chime out", "and Going out: " .. look)
	lines[1].play:Refresh()
	Check(lines[1].said:GetText() == "Soft chime in", "the line says its sound")
	Click(lines[1].none)
	_, _, when = Words()
	Check(ns.db.rangeSoundIn == 0 and when == "Going out" and not _G.CinematicCombatSoundPicker:IsShown(), "None: off, the panel closed")
	ns.rangePlaceClose()
end
env.Done("rangesound")

-- The Plate parts keeper (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platekeeper.lua <forever|retail>
-- Plates/PlateParts.lua put every faded part of every plate back to our alpha
-- each frame: ~17 parts a plate, 0.134 ms a frame at 15 plates (Tools/perf/
-- ledger.md 2026-11-23). Now only the parts the game fades itself (threat
-- glows; the cast bar where there's no CastBarsContainer) are put back each
-- frame; the rest every half second; and a plate gone lets go of its parts.
-- Checked: which parts are polled, the game's change to a threat glow undone
-- at the next frame, a change to another part undone by the half-second sweep
-- (and only then), a removed plate's parts back at the game's own alpha and
-- out of the lists, and the keeper hiding once nothing is held. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local now = 100
GetTime = function() return now end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local kept = ns.platePartsKept
Check(kept ~= nil and kept.Tick and kept.Fade and kept.LetGo and kept.Polled, "ns.platePartsKept found")
if not kept then return print("1 FAILED") end
ns.Reachable = function() return true end

-- A part frame: keeps its alpha.
local function Part(alpha)
	local f = { a = alpha or 1, shown = true }
	f.GetAlpha = function(self) return self.a end
	f.SetAlpha = function(self, a) self.a = a end
	f.Show, f.Hide = function(self) self.shown = true end, function(self) self.shown = false end
	f.IsShown = function(self) return self.shown end
	return f
end
-- (The plates up, as C_NamePlate.GetNamePlates gives them: the keeper's sweep lets
-- go of a part no shown plate has. Audit 2026-11-25, OK'd by the user: this test's
-- plates were never listed, so the sweep let theirs go.)
local shown = {}
C_NamePlate = C_NamePlate or {} -- luacheck: ignore 111 121
C_NamePlate.GetNamePlates = function() -- luacheck: ignore 122
	local list = {}
	for _, plate in ipairs(shown) do list[#list + 1] = plate end
	return list
end
local function UnitFrame(container)
	local u = { name = Part(), aggroHighlight = Part(), aggroHighlightBase = Part(), aggroHighlightAdditive = Part(),
		aggroFlash = Part(), HealthBarsContainer = Part(), RaidTargetFrame = Part(), WidgetContainer = Part() }
	if container then u.CastBarsContainer = Part() else u.castBar = Part() end
	shown[#shown + 1] = { UnitFrame = u }
	return u
end
local function Gone(u)
	for i = #shown, 1, -1 do
		if shown[i].UnitFrame == u then table.remove(shown, i) end
	end
end
local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function FadeAll(u, level)
	for _, part in ipairs(ns.PLATE_PARTS) do
		for _, frame in ipairs(ns.PlatePartFrames(u, part)) do
			kept.Fade(frame, level, kept.Polled(u, part))
		end
	end
end
local function Tick() kept.Tick(kept.keeper) end

-- Polled parts.
local u = UnitFrame(true)
Check(kept.Polled(u, "Threat") and not kept.Polled(u, "CastBar") and not kept.Polled(u, "Health")
	and not kept.Polled(u, "Name"), "polled: threat yes; container cast bar, health, name no")
Check(kept.Polled(UnitFrame(false), "CastBar"), "polled: the cast bar itself where there's no container")

FadeAll(u, 0.3)
local held, polled = Count(kept.held), Count(kept.polled)
Check(held >= 8 and polled == 4, ("one plate: %d parts held, %d polled (the 4 threat glows)"):format(held, polled))
Check(math.abs(u.HealthBarsContainer.a - 0.3) < 1e-6 and math.abs(u.aggroFlash.a - 0.3) < 1e-6, "faded to 0.3 at once")

-- The game changes a threat glow and the health bar's container.
Tick() -- (the first tick sweeps: sweepAt starts at 0)
now = now + 0.016
u.aggroFlash.a, u.HealthBarsContainer.a = 1, 1
Tick()
Check(math.abs(u.aggroFlash.a - 0.3) < 1e-6, "a threat glow the game set: ours again next frame")
Check(u.HealthBarsContainer.a == 1, "the health bar's container: left till the sweep")
now = now + 0.5
Tick()
Check(math.abs(u.HealthBarsContainer.a - 0.3) < 1e-6, "the health bar's container: ours again by the half-second sweep")

-- A second plate, then the first goes.
local v = UnitFrame(false)
FadeAll(v, 0.5)
Check(Count(kept.polled) == 9, ("two plates: %d polled (4 + 4 threat + 1 cast bar)"):format(Count(kept.polled)))
Gone(u)
kept.LetGo(u)
local stillU = false
for frame in pairs(kept.held) do
	for _, f in pairs(u) do if f == frame then stillU = true end end
end
Check(not stillU, "a plate gone: none of its parts held")
Check(u.HealthBarsContainer.a == 1 and u.aggroFlash.a == 1 and u.name.a == 1, "a plate gone: its parts back at the game's own alpha")
Check(Count(kept.polled) == 5, ("a plate gone: %d polled left (the other plate's)"):format(Count(kept.polled)))

-- Back at full: let go; the keeper hides once nothing is held.
FadeAll(v, 1)
local hid = false
kept.keeper.Hide = function() hid = true end
Tick()
Check(Count(kept.held) == 0 and Count(kept.polled) == 0 and hid, "all at full: nothing held or polled, the keeper hidden")

-- Cost: a frame between sweeps walks only the polled parts.
for _ = 1, 15 do FadeAll(UnitFrame(true), 0.3) end
local walked = 0
local GetAlpha = Part().GetAlpha
for frame in pairs(kept.held) do
	frame.GetAlpha = function(self) walked = walked + 1 return GetAlpha(self) end
end
now = now + 0.01
Tick()
Check(walked == 60, ("15 plates, a frame between sweeps: %d parts looked at (the 60 threat glows, was every held one: %d)")
	:format(walked, Count(kept.held)))

-- The sweep's let-go by unit frame (2026-12-03): each held part remembers the
-- unit frame it was faded on (Fade's 4th argument); the half-second sweep lets
-- go a part whose unit frame isn't on a plate now, and walks every plate's
-- every part only every FULL_WALK seconds (~0.86 ms a sweep at 40 plates).
for frame in pairs(kept.held) do kept.Fade(frame, 1) end
for i = #shown, 1, -1 do shown[i] = nil end
local function FadeOn(u, level)
	for _, part in ipairs(ns.PLATE_PARTS) do
		for _, frame in ipairs(ns.PlatePartFrames(u, part)) do
			kept.Fade(frame, level, kept.Polled(u, part), u)
		end
	end
end
local walks, letGo = 0, 0
ns.profiling = true
local count = ns.ProfileCount
ns.ProfileCount = function(name)
	if name == "plate parts: the whole walk" then walks = walks + 1 end
	if name == "plate parts: let go, no plate" then letGo = letGo + 1 end
end
local function Sweep() now = now + 0.5 Tick() end
local a, b = UnitFrame(true), UnitFrame(false)
FadeOn(a, 0.4)
FadeOn(b, 0.4)
Check(kept.heldOn[a.HealthBarsContainer] == a and kept.heldOn[b.castBar] == b, "each held part knows its unit frame")
now = now + kept.FULL_WALK + 1
Sweep() -- (a whole walk: its time)
walks = 0
for _ = 1, 19 do Sweep() end
Check(walks <= 1, ("a whole walk every %d s: %d in 9.5 s of sweeps (was every sweep: 19)"):format(kept.FULL_WALK, walks))
-- A plate removed and its unit frame reused for another plate before the sweep:
-- still on a plate, its parts kept (its new unit's ApplyPlate fades them).
Gone(a)
shown[#shown + 1] = { UnitFrame = a }
Sweep()
Check(kept.held[a.HealthBarsContainer] ~= nil, "a removed plate's unit frame reused: its parts kept")
-- Removed and not reused: let go at the next sweep, not at the whole walk.
letGo = 0
Gone(a)
Sweep()
Check(kept.held[a.HealthBarsContainer] == nil and kept.held[a.name] == nil and letGo > 0,
	("a removed plate's parts let go at the next sweep (%d let go)"):format(letGo))
Check(a.HealthBarsContainer.a == 1, "...back at the game's own alpha")
Check(kept.held[b.HealthBarsContainer] ~= nil, "the other plate's parts kept")
-- A part's frame swapped on a unit frame still up: the whole walk lets the old one go.
local old = b.HealthBarsContainer
b.HealthBarsContainer = Part()
Sweep()
local keptAtSweep = kept.held[old] ~= nil
local gone
for i = 1, 2 * kept.FULL_WALK + 1 do
	Sweep()
	if kept.held[old] == nil then gone = i * 0.5 break end
end
Check(keptAtSweep and gone ~= nil and gone <= kept.FULL_WALK + 0.5,
	("a part frame swapped on its unit frame: let go by the whole walk, %s s later"):format(tostring(gone)))
Check(kept.held[b.castBar] ~= nil, "...its other parts kept")
-- A part faded with no unit frame named: the whole walk at the next sweep.
local loose = Part()
b.WidgetContainer = loose
kept.Fade(loose, 0.5)
walks = 0
Sweep()
Check(walks == 1, "a part faded with no unit frame: the whole walk at the next sweep")
-- The old code (ns.perfOld.keeper): the whole walk every sweep.
kept.Fade(loose, 1)
ns.perfOld, walks = { keeper = true }, 0
for _ = 1, 4 do Sweep() end
Check(walks == 4, ("ns.perfOld.keeper: the whole walk every sweep (%d of 4)"):format(walks))
ns.perfOld, ns.profiling, ns.ProfileCount = nil, nil, count

-- Your own plate (WoW Forever's personal resource bars, 2026-12-03 idle
-- keepers): its parts are left alone, the whole plate fading as the Standard
-- Frames row says. Its parts held at a body share were ones the sweep can't
-- find when C_NamePlate.GetNamePlates leaves your plate out: let go each sweep,
-- held again by the next apply, the keeper never asleep with 0 plates listed
-- (/perf: "held, by the sweep" ~2 a sweep). Old way: ns.perfOld.personalParts.
for frame in pairs(kept.held) do kept.Fade(frame, 1) end
for i = #shown, 1, -1 do shown[i] = nil end
local personal = { UnitFrame = UnitFrame(true) }
Gone(personal.UnitFrame) -- (not listed)
personal.UnitFrame.SetAlpha, personal.UnitFrame.unit = function() end, "player" -- (a frame, for ApplyPlate)
local forUnit = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(unit) -- luacheck: ignore 122
	if unit == "player" then return personal end
end
local function PersonalHeld(oldWay)
	ns.perfOld = oldWay and { personalParts = true } or nil
	ns.SetPlateBody(personal, 0.4, 0)
	local n = Count(kept.held)
	ns.SetPlateBody(personal, 1, 0)
	for frame in pairs(kept.held) do kept.Fade(frame, 1) end
	ns.perfOld = nil
	return n
end
local oldHeld, newHeld = PersonalHeld(true), PersonalHeld(false)
Check(oldHeld > 0, ("old way: your own plate's parts held at its body share (%d), the sweep can't find them"):format(oldHeld))
Check(newHeld == 0, ("your own plate's parts left alone: %d held, the keeper can sleep"):format(newHeld))
C_NamePlate.GetNamePlateForUnit = forUnit -- luacheck: ignore 122

-- The sweep on a game timer, the update loop only while a part is polled
-- (2026-12-06). Run q265b (Forever, 9 plates, CineMode off): 18 parts held,
-- all a plate look's hidden level, none polled, and the keeper ran every frame
-- for them. Now: nothing polled = no update loop; the sweep (2 a second, its
-- timer asleep between) puts back the same parts it did; a threat glow faded
-- starts the loop, let go stops it. Old way (ns.perfOld.keeperTimer): the
-- loop every frame while anything is held.
kept.keeper.Hide = nil -- (the stand-in's own Show / Hide again: kept.keeper.shown)
for frame in pairs(kept.held) do kept.Fade(frame, 1) end
for i = #shown, 1, -1 do shown[i] = nil end
local wakes = 0
local wake = ns.WakeFeatureLoop
ns.WakeFeatureLoop = function(frame) if frame == kept.sweeper then wakes = wakes + 1 end return wake and wake(frame) end
kept.Sync() -- (nothing held: the sweep told off, from the sections above)
wakes = 0
local function KeeperOn() return kept.keeper:IsShown() and true or false end
local function FadeParts(u, part, level)
	for _, frame in ipairs(ns.PlatePartFrames(u, part)) do kept.Fade(frame, level, kept.Polled(u, part), u) end
end
local w = UnitFrame(true)
-- Only parts the game leaves alone held (a hidden level, the health bar).
FadeParts(w, "Health", 0)
FadeParts(w, "Name", 0)
kept.Sync()
Check(Count(kept.held) > 0 and Count(kept.polled) == 0 and not KeeperOn(),
	("nothing polled: no update loop (%d held, keeper shown %s)"):format(Count(kept.held), tostring(KeeperOn())))
Check(wakes == 1, ("parts held: the sweep's timer woken once (%d)"):format(wakes))
kept.Sync() kept.Sync()
Check(wakes == 1, ("Sync again with nothing changed: no more wakes (%d), as each plate's apply calls it"):format(wakes))
-- The game sets the health bar back: the timer's sweep puts ours back.
w.HealthBarsContainer.a = 1
kept.SweepNow()
Check(w.HealthBarsContainer.a == 0, "the timer's sweep: a part the game set back is ours again")
Check(not KeeperOn(), "...and still no update loop")
-- A threat glow faded: the loop starts; the game's change undone next frame.
FadeParts(w, "Threat", 0.2)
kept.Sync()
Check(KeeperOn() and Count(kept.polled) == 4, ("a threat glow held: the update loop on (%d polled)"):format(Count(kept.polled)))
w.aggroFlash.a = 1
kept.PollTick(kept.keeper)
Check(math.abs(w.aggroFlash.a - 0.2) < 1e-6, "the loop: a threat glow the game set, ours again next frame")
Check(w.HealthBarsContainer.a == 0 and KeeperOn(), "the loop leaves the rest to the sweep, and stays on")
-- The glows let go: the loop stops at its next frame; the sweep keeps going.
FadeParts(w, "Threat", 1)
kept.PollTick(kept.keeper)
Check(not KeeperOn() and Count(kept.held) > 0, "threat glows let go: the update loop off, the rest still held")
-- Everything let go: the sweep's timer told to stop.
wakes = 0
FadeParts(w, "Health", 1)
FadeParts(w, "Name", 1)
kept.SweepNow()
Check(Count(kept.held) == 0 and wakes == 1 and not KeeperOn(), ("nothing held: the sweep's timer told to stop (%d wake), "
	.. "no update loop"):format(wakes))
-- Old way: the loop every frame while anything is held, polled or not.
ns.perfOld = { keeperTimer = true }
FadeParts(w, "Health", 0)
kept.Sync()
Check(KeeperOn(), "ns.perfOld.keeperTimer: the update loop on with nothing polled, as before")
FadeParts(w, "Health", 1)
ns.perfOld = nil
kept.Sync()
ns.WakeFeatureLoop = wake

-- WoW Forever's threat glows: polled only while the game fades them (2026-12-06).
-- The game sets a glow's alpha only by its fade animations (2 s in or out, the
-- 0.5 s flash), started from CompactUnitFrame_UpdateAggroHighlight / _UpdateAggroFlash
-- (hooked: GlowStarted; hooks don't run offline, so called here as the game would).
-- Checked: a held glow with no fade going costs no update loop; a fade started
-- polls it for GLOW_WINDOW, the game's changes undone each frame, then stops; a glow
-- first held mid-fade polls at once; a fade's change after the window is the sweep's;
-- another unit frame's fade (a raid frame) wakes nothing; ns.perfOld.glowPoll as before.
kept.glowWindowed = true
local g = UnitFrame(true)
local animPlaying = false
g.LoseAggroAnim = { IsPlaying = function() return animPlaying end }
FadeParts(g, "Threat", 0.2)
kept.Sync()
local kinds = {}
for _, k in pairs(kept.polled) do kinds[tostring(k)] = true end
Check(Count(kept.polled) == 4 and kinds.glow and not kinds["true"],
	("glows held, windowed: %d polled, each as a glow"):format(Count(kept.polled)))
Check(not KeeperOn(), "glows held, no fade going: no update loop")
-- The game's call with no fade playing (CompactUnitFrame_UpdateAll, each plate
-- refreshed): no window. q3a80, Stormwind's 40 plates: every call opening one
-- kept the loop on every frame.
kept.GlowStarted(g)
kept.Sync()
Check(not KeeperOn(), "the hook with no fade playing (a plate's refresh): no update loop")
ns.perfOld = { glowAnyCall = true }
kept.GlowStarted(g)
Check(KeeperOn(), "old way (ns.perfOld.glowAnyCall): any call opened the window, the loop on (the q3a80 bug)")
ns.perfOld = nil
now = now + kept.GLOW_WINDOW + 0.1
kept.PollTick(kept.keeper)
-- The game starts a fade: polled for the window.
animPlaying = true
kept.GlowStarted(g)
animPlaying = false
Check(KeeperOn(), "a fade started (the hook, its animation playing): the update loop on")
g.aggroHighlightBase.a = 0.9
now = now + 0.5
kept.PollTick(kept.keeper)
Check(math.abs(g.aggroHighlightBase.a - 0.2) < 1e-6 and KeeperOn(), "in the window: the game's fade undone next frame")
now = now + kept.GLOW_WINDOW
g.aggroHighlightBase.a = 1
kept.PollTick(kept.keeper)
Check(not KeeperOn() and g.aggroHighlightBase.a == 1, "the window over: the loop off, a late change left to the sweep")
kept.SweepNow()
Check(math.abs(g.aggroHighlightBase.a - 0.2) < 1e-6, "...which puts it back")
Check(not KeeperOn(), "...and the sweep doesn't start the loop")
-- Another frame's fade (a raid frame, nothing of it held): nothing.
kept.GlowStarted({ aggroHighlightBase = Part(), aggroFlash = Part() })
kept.Sync()
Check(not KeeperOn(), "a fade on a frame we hold nothing of: no update loop")
-- A glow first held while the game fades it: polled at once.
FadeParts(g, "Threat", 1)
animPlaying = true
FadeParts(g, "Threat", 0.2)
kept.Sync()
Check(KeeperOn(), "a glow first held mid-fade: the update loop on")
animPlaying = false
now = now + kept.GLOW_WINDOW + 0.1
kept.PollTick(kept.keeper)
Check(not KeeperOn(), "...and off once that window is over")
-- Old way: every frame while a glow is held.
FadeParts(g, "Threat", 1)
ns.perfOld = { glowPoll = true }
FadeParts(g, "Threat", 0.2)
kept.Sync()
Check(KeeperOn() and kept.pollAlways[g.aggroFlash] == true, "ns.perfOld.glowPoll: polled every frame, as before")
FadeParts(g, "Threat", 1)
ns.perfOld = nil
-- Other clients: every frame (no window).
kept.glowWindowed = false
FadeParts(g, "Threat", 0.2)
kept.Sync()
Check(KeeperOn(), "not windowed (retail, Classic Era): polled every frame")
FadeParts(g, "Threat", 1)
kept.Sync()

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))

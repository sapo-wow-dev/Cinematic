-- Range Vision's Show for at least (the user, 2026-12-12: the camera and edge
-- effects are "quick jarring if you happen to target an enemy right before you
-- cross the range threshold"; Tools/range-vision-min-time-plan.md).
--   python -I Tools/offline/run.py Tools/offline/rangekeep.lua [forever|retail]
-- Each rule: how long it's up, counted from when it's seen; the camera moves
-- once out and once back; the arrival plays as it goes; no live enemy, another
-- enemy, its When, spell or look changed; the moments' own time; the preview.
-- luacheck: ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer
local wow = env.wow
local RANGED = ns.RANGE_RANGED_PLACES
for _, place in ipairs(RANGED) do
	Check(ns.DEFAULTS["rangePlaceKeep" .. place] == 1.5, place .. ": starts at 1.5 s")
	ns.db["rangePlaceKeep" .. place] = nil -- (the default; the stand-in game starts the older checks on 0)
end
Check(ns.DEFAULTS.rangePlaceKeepClick == nil, "Click: none")

env.EventMode()
local cine, row = false, true
ns.IsCineModeOn = function() return cine end
ns.RowOnNow = function() return row end
env.cvars.findYourselfAnywhere = "0" -- (a client with the game's Self Highlight)
ns.db.handleRangeHint = true
for _, place in ipairs(RANGED) do ns.RangeHintPickSpell(116, place) end
local zoom, moves = 10, {}
GetCameraZoom = function() return zoom end
CameraZoomOut = function(n) zoom = zoom + n moves[#moves + 1] = { env.now, "out" } end
CameraZoomIn = function(n) zoom = zoom - n moves[#moves + 1] = { env.now, "in" } end
local P = RH.Places()
local DT = 1 / 60
local function Go(seconds) Run(seconds, DT) end
-- An enemy targeted out of range, everything before it at rest. Gives the time.
local function Start(...)
	env.Target(false)
	env.Only(...)
	ns.RangeHintRefresh()
	Go(3)
	Answer(116, false, true)
	moves = {}
	env.Target(true)
	return env.now
end
-- Seconds from now until place is hidden (nil: still up after most).
local function GoneIn(place, most)
	local from = env.now
	while env.now - from < most do
		if not P[place].show then return env.now - from end
		Go(DT)
	end
end
local function Near(a, b) return a ~= nil and math.abs(a - b) < 0.06 end

-- The user's case: crossed 0.3 s after targeting.
local t0 = Start("rangeLookBreathe", "rangeLookLetterbox")
Go(0.3)
Answer(116, true)
Go(0.1)
Check(P.Camera.show and P.Camera.kept and P.Camera.want > 0, "crossed at 0.3 s: the camera stays, with the steps it had")
Check(RL.State().targetOf.Edge > 0, "the letterbox too")
GoneIn("Camera", 3)
Check(Near(env.now - t0, 1.5), ("gone 1.5 s after it came up (%.2f)"):format(env.now - t0))
Go(1)
Check(#moves == 2 and moves[1][2] == "out" and moves[2][2] == "in" and Near(moves[2][1] - t0, 1.5) and zoom == 10,
	("the camera: once out, once back, 1.5 s apart (%d moves), your zoom back"):format(#moves))

-- Zoomed at your farthest or past it (a script's raised max given back): no
-- move at all. The game's own way: an ask out from past it lands on it.
do
	local out, getCVar = CameraZoomOut, GetCVar
	GetCVar = function(name) if name == "cameraDistanceMaxZoomFactor" then return "1" end return getCVar(name) end
	CameraZoomOut = function(n) zoom = math.min(15, zoom + n) moves[#moves + 1] = { env.now, "out" } end
	for _, from in ipairs({ 18.43, 15, 14, 10 }) do
		zoom = from
		Start("rangeLookBreathe")
		local low = zoom
		for _ = 1, 30 do Go(0.1) low = math.min(low, zoom) if _ == 5 then Answer(116, true) end end
		Check(low >= from - 0.001 and math.abs(zoom - from) < 0.001 and #moves == (from >= 15 and 0 or 2),
			("from %.2f yards, 15 the farthest: never in, back where it was (%d moves, ends %.2f)"):format(from, #moves, zoom))
	end
	CameraZoomOut, GetCVar, zoom = out, getCVar, 10
end

-- Up longer than its time already: goes as you cross.
Start("rangeLookBreathe")
Go(2)
Answer(116, true)
Check(Near(GoneIn("Camera", 3), 0), "out 2 s, then crossed: gone at once")

-- 0: as before. Each row its own.
ns.db.rangePlaceKeepCamera = 0
Start("rangeLookBreathe", "rangeLookLetterbox")
Go(0.3)
Answer(116, true)
Go(0.1)
Check(not P.Camera.show and P.Edge.show, "the camera at 0 s: gone as you cross; the edge at 1.5 s still up")
ns.db.rangePlaceKeepCamera = 3
t0 = Start("rangeLookBreathe")
Go(0.3)
Answer(116, true)
GoneIn("Camera", 5)
Check(Near(env.now - t0, 3), ("at 3 s: 3 s (%.2f)"):format(env.now - t0))
ns.db.rangePlaceKeepCamera = nil

-- Out again during its time: it just stays, its count not restarted.
t0 = Start("rangeLookBreathe")
Go(0.3) Answer(116, true)
Go(0.3) Answer(116, false)
Go(0.3) Answer(116, true)
GoneIn("Camera", 3)
Check(Near(env.now - t0, 1.5) and #moves <= 2, ("in, out, in at the edge: one move out, gone at 1.5 s (%.2f)"):format(env.now - t0))

-- No live enemy: gone at once, every way.
for _, how in ipairs({ "cleared", "dead", "friend" }) do
	Start("rangeLookBreathe", "rangeLookTrail:dots")
	Go(0.3) Answer(116, true) Go(0.1)
	if how == "dead" then
		env.target.dead = true
		wow.Fire("UNIT_HEALTH", "target")
	else
		env.Target(how == "friend", false, how == "friend")
	end
	Go(0.05)
	Check(not P.Camera.show and not P.You.show and zoom == 10, "the enemy " .. how .. " during its time: gone at once")
end
-- No answer from the game: nothing shows, as ever.
Start("rangeLookBreathe")
Go(0.3) Answer(116, true) Go(0.1) Answer(116, nil) Go(0.1)
Check(not P.Camera.show, "no answer from the game: gone")

-- Another enemy, a near one: the camera and the edge finish, the rest go.
t0 = Start("rangeLookBreathe", "rangeLookLetterbox", "rangeLookTrail:dots", "rangeLookBrackets", "rangeLookSelfHighlight")
Go(0.3)
Check(P.You.show and P.Plate.show and P.Self.show and P.Camera.show and P.Edge.show, ("a far enemy: every row up (%s %s %s %s %s)"):format(
	tostring(P.You.show), tostring(P.Plate.show), tostring(P.Self.show), tostring(P.Camera.show), tostring(P.Edge.show)))
Answer(116, true, true)
env.Target(true)
Go(0.1)
Check(P.Camera.show and P.Edge.show and not P.You.show and not P.Plate.show and not P.Self.show,
	"a near one targeted: the camera and the edge finish their time, the rows about the enemy go")
GoneIn("Camera", 3)
Check(Near(env.now - t0, 1.5), ("counted from the first enemy (%.2f)"):format(env.now - t0))

-- Switched off, its When or its spell another: not carried over.
local function Midway(...)
	Start(...)
	Go(0.3) Answer(116, true) Go(0.1)
end
Midway("rangeLookBreathe")
env.Only()
ns.RangeHintRefresh()
Go(0.1)
Check(not P.Camera.show and zoom == 10, "its look set to None during its time: gone, your zoom back")
Midway("rangeLookBreathe")
ns.db.rangePlaceWhenCamera = "arrive"
ns.RangeHintRefresh()
Go(0.1)
Check(not P.Camera.show, "its When changed: gone")
ns.db.rangePlaceWhenCamera = nil
Midway("rangeLookBreathe")
Answer(2136, true, true)
ns.RangeHintPickSpell(2136, "Camera")
ns.RangeHintRefresh()
Go(0.1)
Check(not P.Camera.show, "its spell changed: gone")
ns.RangeHintPickSpell(116, "Camera")
Midway("rangeLookBreathe")
ns.db.handleRangeHint = false
ns.RangeHintRefresh()
Go(0.1)
Check(not P.Camera.show and zoom == 10, "the page switched off: gone")
ns.db.handleRangeHint = true
ns.RangeHintRefresh()
Go(0.1)
Check(not P.Camera.show, "and on again in range: nothing")

-- Its Show in row: counted only while it's seen.
cine, row = true, false
Start("rangeLookBreathe")
Go(0.3) Answer(116, true) Go(0.1)
row = true
wow.Fire("PLAYER_REGEN_DISABLED")
Go(1)
Check(#moves == 0 and not P.Camera.show, "In combat only: crossed before the fight starts: the camera never moves")
row = false
Start("rangeLookBreathe")
Go(2)
row = true
wow.Fire("PLAYER_REGEN_DISABLED")
t0 = env.now
Go(0.3)
Check(#moves == 1, "the fight starts while out of range: the camera goes out")
Answer(116, true)
GoneIn("Camera", 3)
Check(Near(env.now - t0, 1.5), ("its time counts from then (%.2f)"):format(env.now - t0))
cine = false

-- While in range: the same, the other way.
ns.db.rangePlaceWhenEdge = "in"
Start("rangeLookLetterbox")
Answer(116, true)
Go(DT)
t0 = env.now
Go(0.3)
Answer(116, false)
Go(0.1)
Check(P.Edge.show and P.Edge.want == 1, "While in, out again after 0.3 s: still up")
GoneIn("Edge", 3)
Check(Near(env.now - t0, 1.5), ("gone at 1.5 s (%.2f)"):format(env.now - t0))

-- Coming in and a press: how long they show, never under half a second.
for _, each in ipairs({ { 3, 3 }, { 0, 0.5 } }) do
	ns.db.rangePlaceWhenEdge, ns.db.rangePlaceKeepEdge = "arrive", each[1]
	Start("rangeLookLetterbox")
	Go(0.5) Answer(116, true) Go(DT)
	Check(Near(GoneIn("Edge", 5), each[2]), ("Coming in at %s s: shows %s s"):format(each[1], each[2]))
	ns.db.rangePlaceWhenEdge = "pressout"
	Start("rangeLookLetterbox")
	Go(0.2)
	wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 116)
	Check(Near(GoneIn("Edge", 5), each[2]), ("Press out at %s s: shows %s s"):format(each[1], each[2]))
end
-- Two rows on a press, each its own time, the long one pressed for first.
ns.db.rangePlaceWhenEdge, ns.db.rangePlaceWhenCamera = "pressout", "pressout"
ns.db.rangePlaceKeepEdge, ns.db.rangePlaceKeepCamera = 1, 3
Start("rangeLookLetterbox", "rangeLookBreathe")
Go(0.2)
wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", 116)
t0 = env.now
GoneIn("Edge", 5)
local edgeAt = env.now - t0
GoneIn("Camera", 5)
Check(Near(edgeAt, 1) and Near(env.now - t0, 3), ("one press, two rows: 1 s and 3 s (%.2f, %.2f)"):format(edgeAt, env.now - t0))
for _, key in ipairs({ "rangePlaceWhenEdge", "rangePlaceWhenCamera", "rangePlaceKeepEdge", "rangePlaceKeepCamera" }) do ns.db[key] = nil end

-- The arrival (the ripple's ring, the plate's flash, the reticle's lock): as it goes.
Start("rangeLookBrackets", "rangeLookReticle")
Go(0.3) Answer(116, true) Go(0.1)
Check(RL.State().flash == 0 and RL.State().reticle == 0, "still up: no flash, no lock yet")
GoneIn("Plate", 3)
Go(0.05)
Check(RL.State().flash > 0 and RL.State().reticle > 0, "as it goes: the flash and the lock play")

-- The spell icon with a Show after: never first shown once you're in range.
ns.db.styleGeneral, ns.db.rangeHintStyle, ns.db.rangeHintDelay = true, true, 1
if ns.BumpSettings then ns.BumpSettings() end
Start("rangeLookSpell")
Go(0.3) Answer(116, true)
local most = 0
for _ = 1, 120 do Go(DT) most = math.max(most, RH.State().alpha) end
Check(ns.RangeHintLook.rangeHintDelay == 1 and most == 0, "Show after 1 s, crossed at 0.3 s: the spell icon never comes up")
ns.db.rangeHintDelay = nil

-- Cost: kept still, the looks rest; no garbage to speak of.
Start("rangeLookLetterbox")
Go(0.3) Answer(116, true) Go(0.4)
Check(P.Edge.kept and not RL.driver:IsShown(), "kept still: nothing runs a frame")
local kept = 0
for _, t in ipairs(env.timers) do if not t.cancelled and not t.ticker then kept = kept + 1 end end
Check(kept <= 2, ("one timer a kept row (%d waiting)"):format(kept))

-- The When function the preview shares: the same numbers.
local pl = { wasIn = nil, heldUntil = 0 }
ns.RangeWhenShows(pl, "out", false, true, true, "out of range", false, 2, 0, 1.5)
local up, want, again = ns.RangeWhenShows(pl, "out", false, true, false, "in range", true, 0, 0.5, 1.5)
local after = ns.RangeWhenShows(pl, "out", false, true, false, "in range", true, 0, 1.51, 1.5)
Check(up and want == 2 and again == 1 and not after, "the shared When: kept at 2 steps, asked again in 1 s, then gone")

-- The page: each row's When popup has its slider, Click's none; a drag saved;
-- a moment's number as it plays.
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangekeep", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
env.Only("rangeLookLetterbox", "rangeLookBreathe", "rangeLookClickLine:bolt", "rangeLookTrail:dots", "rangeLookBrackets",
	"rangeLookSelfHighlight")
if ns.RefreshOptions then pcall(ns.RefreshOptions) end
for _, place in ipairs(ns.RANGE_PLACES) do
	if ns.rangePlaceRows and ns.rangePlaceRows[place] then
		ns.rangePlaceOpen(place, "when")
		ns.rangePlaceClose()
		Check((ns.rangePlaceKeeps[place] ~= nil) == (place ~= "Click"), place .. "'s When popup: " ..
			(place == "Click" and "no slider" or "its slider"))
	end
end
local slider = ns.rangePlaceKeeps.Camera
slider:GetScript("OnValueChanged")(slider, 2.5)
Check(ns.db.rangePlaceKeepCamera == 2.5 and ns.db.rangePlaceKeepEdge == nil, "dragged to 2.5: saved, the camera's only")
Check((slider.title:GetText() or ""):find("2.5 sec", 1, true) ~= nil, "its words say it: " .. tostring(slider.title:GetText()))
Check((ns.rangePlaceRows.Camera.when.liveTip or ""):find("2.5 sec", 1, true) ~= nil, "the When button's tip too")
ns.db.rangePlaceWhenCamera, ns.db.rangePlaceKeepCamera = "arrive", 0
slider:Refresh()
Check((slider.title:GetText() or ""):find("0.5 sec", 1, true) ~= nil, "Coming in at 0: says 0.5, as it plays")
env.Done("rangekeep")

-- Shoulder Cam (shoulderCam): the camera sits over your shoulder (right, or
-- left: shoulderCamSide), you to the side of the screen. It's the game's
-- test_cameraOverShoulder offset (yards, negative for the left), which it
-- eases over to on its own (in about 0.3 s: Run 3). That's a fixed distance,
-- so the closer the camera the further aside it pushes you: 1 yard is 5% of
-- the way to the screen's edge at 15 yards away, 41% at 2 (Run 3b). So you
-- pick a spot instead (shoulderCamSpot: that share of the way from the middle
-- to the edge) and the offset follows your zoom to hold you there, eased back
-- to the middle closer than SPOT_EASE_TO yards. The game ignores that while Keep
-- Character Centered (Accessibility) is on, so that's turned off meanwhile, and
-- CameraReduceUnexpectedMovement too (the same since 11.0.2, as DynamicCam found).
-- It's one of Blizzard's experimental camera settings: writing it brings up
-- their warning, once a session, and the game clears the offset at every
-- reload and login (Forever, Run 2 of Tools/shoulder-test-plan.md), so theirs
-- would come every session. Ours instead, once ever (db.shoulderCamNoticed,
-- not part of a profile): until it's accepted nothing's written, and Cancel
-- turns the Shoulder Cam off. After that the game's warning is kept quiet
-- while it's on: its event stopped, as DynamicCam and DialogueUI do (Run 2b:
-- none at the write, a reload or a relog). The game can't be told to hear it
-- again, so after turning off it's back from the next /reload.
-- Your own settings (db.shoulderCamYours) come back as it's turned off.
-- Disable (ResetTestCvars) turns it off here too.
-- Keep Character Centered and the motion sickness option go back to yours at
-- every logout and reload, and off again as the next session starts
-- (GiveBackForLogout), so Cinematic not loading again never leaves them off.
--
-- It's a held setting, not a camera: it doesn't move the view, so it doesn't
-- claim the camera lock. It goes to 0 (paused) where its Show in row's off
-- (indoors outside an instance to start with: ROW_KEY's rule) and while one of Cinematic's cameras that frame you
-- runs, unless its tick on the Cameras tab allows it (shoulderCamAllow<Cam>,
-- ALLOW_OF below: all off to start with): the standing-still ones (cozy,
-- vista, fish, AFK, teleport), the flight camera and its fly-bys, the death
-- camera, and your own, whose shots were built around you in the middle;
-- and wherever its Show in row (shoulder:cam) has it off. The quest cam and
-- Chat Cam keep it: an over-the-shoulder dialogue shot is the look they're
-- after. (Allowed, a turn round you keeps you on your spot: the offset is
-- across the camera's own view, so only their zooms move you, and the
-- offset follows those. A flight's mount scales the offset as a mount does,
-- not measured yet: the "cams" sim session.)
local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Camera/ShoulderCam.lua")
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

-- Soft release 2026-11-13 to 2026-11-15: locked in the player copy, page and
-- all, till a tester typed /cine testshoulder. Everyone's since; kept as a
-- function for the places that asked.
function ns.ShoulderCamUnlocked()
	return true
end

-- On, and not standing aside for another addon that owns the shoulder offset
-- (DynamicCam writes it with every situation change: Support/DynamicCam.lua).
-- (demo: the welcome window's See it first test running, ns.ShoulderCamDemo
-- below: on for it with the setting off, nothing of yours changed.)
local demo
function ns.ShoulderMayRun() -- (on ns: the file's main chunk is at Lua's 200 locals)
	if not ns.ShoulderCamUnlocked() then return false end
	if ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam") then return false end
	-- (Cinematic stopped for the session, ns.Suspend: off, your camera settings
	-- given back (the safety stop calls ApplyShoulderCam, below), and back on
	-- /cine resume. It kept writing the offset after a stop that said it put
	-- everything back: the simprobe run, 2026-11-30.)
	return not ns.IsSuspended()
end
-- Held to CineMode (the Cameras heading, or its own Allow outside CineMode) and CineMode just
-- ended: still on till it's eased out, then off. It was off at once, so with Exit CineMode's In
-- combat ticked a fight starting snapped you to the middle (B165, 2026-12-25). Its switch, Enable Cameras, a stop or
-- another addon's camera still turn it off at once. (ns.ShoulderCineHeld, below: whether any of it
-- is left to ease. Cost: only asked while the setting reads off; off for good, one field read.)
local function ShoulderOn()
	if not ns.ShoulderMayRun() then return false end
	return demo ~= nil or ns.Setting("shoulderCam") or ns.ShoulderCineHeld()
end
function ns.ShoulderCamOn() return ns.ShoulderMayRun() and (demo ~= nil or ns.Setting("shoulderCam")) end
ns.WHEEL_ZOOM_TAB_KEY = "tabOn:Shoulder Cam/page:wheelzoom" -- (the Wheel Zoom tab's switch: its on/off, Core.lua's zoom keys)
-- Turning, Sway, Mouse and Wheel are tabs of the Controls page since 2026-12-22 (the user: the
-- camera menu as a folder). Their tab switches keep their old names: nothing saved moved.
local TURNING_TAB_KEY = "tabOn:Shoulder Cam/page:turning"
ns.TURNING_TAB_KEY = TURNING_TAB_KEY
ns.DEFAULTS.cameraControls = true -- (the Controls page's switch, under Enable Cameras)
ns.SetPageMaster({ "cameraControls" }, "cameraModes")

-- Turning runs with or without the Shoulder Cam (the user, 2026-12-22): the page
-- switch and its tab on, not stopped, not left to another addon's camera. Only its own two
-- Show in rows pause it (TalkHere, TurnHere), not the Shoulder Cam's (a mount, a roof).
-- (The Shoulder Cam's one-time notice first: its focus settings are the game's experimental
-- ones too.) Cost: a few table reads, asked a frame while a turn eases and each look.
local function TurnAllowed()
	local db = ns.db
	if not db or not db.shoulderCamNoticed or ns.IsSuspended() then return false end
	if ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam") then return false end
	return demo ~= nil or (ns.Setting(TURNING_TAB_KEY) ~= false and ns.Setting("cameraControls") ~= false)
end

-- Wheel Zoom likewise: its tab and the page on, Cinematic running, no other addon's zoom.
-- (Armed by ApplyShoulderCam on each look: only a change does anything, Core.lua.)
function ns.WheelZoomWanted()
	local db = ns.db
	if not db or ns.IsSuspended() then return false end
	if ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam") then return false end
	return ns.Setting(ns.WHEEL_ZOOM_TAB_KEY) == true and ns.Setting("cameraControls") ~= false
end

local POLL = 0.2 -- seconds between checks for a pause (mounting, a camera starting)
-- Resting (settled, nothing easing), the full look every REST_POLL instead:
-- what pauses it comes by event (a mount, a form, a fight, a zone, a CVar)
-- or by the camera director's decision (a camera of ours starting wakes it at
-- once, ns.ShoulderRestWake). Resting cost 0.015-0.027 ms a frame, every
-- frame, its full look 5 times a second (bench perf otherloops, run qa69e
-- 2026-12-03). (ns.perfOld.shoulderPoll: the old way, for the bench.)
-- (drive.REST_POLL, below: a field, not a local. The file's main chunk is
-- at the game's 200 locals.)

-- Where: its Show in row. Off there, it's paused (back behind you) as any
-- other pause. Its rule to start with: not on a mount (a big mount's head
-- fills the shot from the side) and not indoors (walls push the camera in,
-- and off to the side it jerks: DynamicCam's help says so too). Those were
-- two Pause boxes till 2026-11-13 (shoulderCamNotMounted, NotIndoors): moved
-- into the rule once (MovePauseBoxes).
local ROW_KEY = "shoulder:cam"
ns.CINE_SHOW_SETTING[ROW_KEY] = "shoulderCamAlways"
-- (Since 2026-12-03, user: on mounts too, "not indoors or instance"; it was
-- "(not indoors and not mounted) or instance" from 2026-11-17. A row's default
-- is saved into the settings as they load (Core.lua), so players who had the
-- old one keep it till they reset; no update moves them.)
ns.RULE_DEFAULTS[ROW_KEY] = "not indoors or instance"
local function MovePauseBoxes(db)
	if db.shoulderPauseMoved then return end
	db.shoulderPauseMoved = true
	local mounted, indoors = db.shoulderCamNotMounted ~= false, db.shoulderCamNotIndoors ~= false
	db.shoulderCamNotMounted, db.shoulderCamNotIndoors = nil, nil
	-- (Always ticked, as it started: the boxes were all there was. Ticks of
	-- your own: kept as they are.)
	if db.shoulderCamAlways == false then return end
	db.shoulderCamAlways = false
	db.frameRules = db.frameRules or {}
	db.frameRules[ROW_KEY] = (mounted and indoors and "not mounted and not indoors") or (mounted and "not mounted")
		or (indoors and "not indoors") or "always"
end
-- Whether its row turns it off on a mount here (as if you were mounted): a
-- mount being cast eases it out early then.
function ns.ShoulderPausedMounted()
	-- (Its row's Always: only while the row has no rule, ns.AlwaysTickOn.)
	if ns.AlwaysTickOn(ROW_KEY) or not (ns.RuleFactsNow and ns.RuleShows) then return false end
	local ok, off = pcall(function()
		local facts = ns.RuleFactsNow()
		local was = facts.mounted
		facts.mounted = true
		local shows = ns.RuleShows(ROW_KEY, facts)
		facts.mounted = was
		return shows == false
	end)
	return ok and off or false
end

-- Each of our cameras (its key as ns.ScriptStandIn gives it, "yours" for any
-- other script or shot) and the setting that keeps the Shoulder Cam on through
-- it. The quest cam and Chat Cam always do; the RP walk and auto-run cameras
-- play while you move, never a pause.
local ALLOW_OF = { vista = "shoulderCamAllowVista", fish = "shoulderCamAllowFish", cozy = "shoulderCamAllowCozy",
	idle = "shoulderCamAllowAFK", tele = "shoulderCamAllowTele", flight = "shoulderCamAllowFlight",
	death = "shoulderCamAllowDeath", yours = "shoulderCamAllowYours",
	-- (Always kept till 2026-11-15; a tick each since, walk and run on: user.)
	walk = "shoulderCamAllowWalk", run = "shoulderCamAllowRun", quest = "shoulderCamAllowQuest",
	chatcam = "shoulderCamAllowChat" }
local PLAYING_CAMS = { walk = true, run = true, quest = true, chatcam = true } -- (by ns.activeCam: PauseReason)
local function CameraKey(camera)
	if camera == "afk" then return "idle" end
	if camera == "script:flyby" then return "flight" end -- (a fly-by of its own: the flight camera's)
	local key = ns.ScriptStandIn and ns.ScriptStandIn(camera) or ALLOW_OF[camera] and camera
	return key or "yours"
end

local function Same(a, b)
	return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b))
end

-- Why it's paused now, or nil.
-- With you as your own target the game puts you back in the middle by itself,
-- the offset setting untouched (2026-11-11, Forever: the log kept 2.02 while a
-- recording showed you ease to the middle over ~0.5 s): the frames go with you.
-- It's not a setting: nothing of the camera's changes, and the offset's not
-- used at all then, even doubled (the selftarget run, 2026-11-15). So it's a
-- pause of ours ("yourself"): the offset eased out unseen, and as the target
-- goes, eased back in over shoulderCamSelfTime instead of the game's snap.
local function YouAreTarget()
	return UnitIsUnit and ns.Flag(UnitIsUnit("target", "player")) or false
end

-- (Back after: backIn.off, why its row was off at the last check; backIn.from,
-- when it came on again.)
local backIn = {}
local function PauseReason()
	local db = ns.db
	-- (No pause for Forever's gamepad UI since 2026-12-10: its centering is
	-- a temp value, ours over it, drive.pad below.)
	-- (The test: wherever you are, till it eases back out at its end.)
	if demo then
		return demo.ending and "demo" or nil
	end
	-- (CineMode ended, held to it: out as any pause, in Off and on again takes; one already on keeps its own time.)
	if ns.ShoulderCineHeld() and not ns.Setting("shoulderCam") then return ns.ShoulderPauseReason() or "cinemode" end
	MovePauseBoxes(db)
	-- (Its row's Always: only while the row has no rule, ns.AlwaysTickOn. A
	-- rule replaces the ticks, Always too, as on every Show in row.)
	if not ns.AlwaysTickOn(ROW_KEY) then
		local ok, here = pcall(ns.RowOnNow, ROW_KEY, false, true)
		if not (ok and here) then
			-- (ns.Flag: either can be secret on Forever. The likely why, for the log.)
			local why = (IsMounted and ns.Flag(IsMounted()) and "mounted")
				or (IsIndoors and ns.Flag(IsIndoors()) and "indoors") or "show in"
			backIn.off, backIn.from = why, nil
			return why
		end
		-- (Back after: its row on again, it waits shoulderCamBackAfter
		-- seconds before coming back in, user 2026-11-17: "going straight
		-- away to shoulder cam after going outside can be a bit jarring".
		-- Back off in that time, at a doorway, the wait starts over.)
		if backIn.off then
			backIn.from = GetTime()
			local wait = math.max(0, tonumber(db.shoulderCamBackAfter) or 0)
			if wait > 0 then
				ns.Log("shoulder", ("back over your shoulder in %.1f s (%s ended)"):format(wait, backIn.off))
			end
			backIn.off = nil
		end
		if backIn.from then
			if GetTime() - backIn.from < math.max(0, tonumber(db.shoulderCamBackAfter) or 0) then
				return "waiting"
			end
			backIn.from = nil
		end
	else
		backIn.off, backIn.from = nil, nil
	end
	-- (Casting a mount its row's off on: already easing out, so you're behind
	-- it by the time the mount's size comes in (it swings the offset out 2-5
	-- times: the "mounts" run). A cast that's stopped puts it back.)
	if C_MountJournal and C_MountJournal.GetMountFromSpell then
		local okCast, spell = pcall(function() return select(9, UnitCastingInfo("player")) end)
		local okMount, mount = pcall(C_MountJournal.GetMountFromSpell, okCast and spell or nil)
		if okCast and spell and okMount and ns.Flag(mount ~= nil) and ns.ShoulderPausedMounted() then
			return "mounting"
		end
	end
	-- (Through ns.Setting: their tab off allows nothing. Audit 2026-11-25: read raw.)
	if not ns.Setting("shoulderCamAllowFlight") and UnitOnTaxi and ns.Flag(UnitOnTaxi("player")) then
		return "flight"
	end
	if not ns.Setting("shoulderCamAllowDeath") and UnitIsDead and ns.Flag(UnitIsDead("player")) then
		return "dead"
	end
	local camera = ns.ActiveEvent and select(2, ns.ActiveEvent())
	if camera then
		local key = CameraKey(camera)
		-- (Through ns.Setting as flight and death: their tab off allows nothing.
		-- Audit 2026-11-25: read raw.)
		if not ns.Setting(ALLOW_OF[key] or ALLOW_OF.yours) then
			return camera
		end
	end
	-- (The walk, auto-run, quest and chat cameras aren't events: the camera
	-- playing now, ns.activeCam ("quest", or "script:quest" as its script).
	-- Always kept till 2026-11-15, nothing asked; the today run's quest step
	-- never paused.)
	local playing = ns.activeCam
	local playingKey = type(playing) == "string" and CameraKey(playing)
	if PLAYING_CAMS[playingKey] and not ns.Setting(ALLOW_OF[playingKey]) then -- (the same. Audit 2026-11-25: raw.)
		return playing
	end
	if YouAreTarget() then
		return "yourself"
	end
end

-- The offset to write: yards, negative for the left shoulder; "0" paused.
-- Your spot held in close, eased to the middle only under 1 yard (into first
-- person). It was 1 to 4 till 2026-12-10: a player, "Wish it would keep the
-- camera over the shoulder when you zoom in a bit ... it just keeps my
-- character dead center". /cine debug shoulderclose run q4b28 (Forever):
-- the old ease had you at 78% of your spot at 3 yards, 54% at 2.5 and in the
-- middle by 2; this one holds it (1.00-1.07) down to 1.5 yards, your whole
-- model in view, no jump zooming in and out (0.002 a frame).
local SPOT_EASE_FROM, SPOT_EASE_TO = 0, 1 -- yards: in the middle at 0, your spot from 1
local OFFSET_MOST = 15 -- yards (DynamicCam's range too)
-- Near walls the game pulls the camera in, out of our sight (the walls run,
-- 2026-11-12: GetCameraZoom read 15.0 all through, no setting stops it), and
-- an offset sized for the full distance then threw you far to the side,
-- behind a tree or off screen (3.3 yards at 15 away). So the offset stops
-- growing: zoomed far out you sit nearer the middle than your spot, and a
-- pull-in throws you less far (right up close it still can).
-- (Counted in how far it moves you, a Dwarf's yards, so over the model's size
-- factor: capped in plain offset yards, a Night Elf held at 1.50 sat on ~12%
-- while her cat, not capped, sat on her 20% spot: each shift jumped between
-- them (the forms run, 2026-11-14).)
-- Held as a distance since 2026-11-15, not as yards of offset: the spot's
-- kept out to SPOT_HOLD yards away, the offset held past that. 1.5 yards
-- capped every spot alike, so on a wide screen (more yards to the same share)
-- past about 14% at zoom 8 the slider did nothing ("doesn't work past 20%",
-- user). SPOT_HOLD is where 1.5 yards was the cap for 20% on a 16:9 screen,
-- so that's as before; a wall's pull-in throws you the same share past your
-- spot whatever it is.
-- Held over the screen's width since 2026-11-16 (distance x view width, not
-- the distance alone): on an ultrawide (2.39, view width 1.34) the hold at
-- 7.5 yards let the offset grow a third past the old cap, a cat's 0.92 to
-- 1.24 yards at zoom 9, and the camera shook against walls ("a bit shaky
-- with walls now", user). So the cap's 1.5 yards at 20% again on any screen,
-- still growing with the slider; zoomed out on a wide screen you sit nearer
-- the middle than your spot (20% shows as ~15% there).
local SPOT_HOLD = 7.5 -- yards away (on a 16:9 screen: over the view width)
ns.SHOULDER_SPOT_HOLD = SPOT_HOLD
local OFFSET_STEP = 0.02 -- yards: a smaller change to the offset isn't written
local paused -- (PauseReason at the last check, every POLL)
-- Why it's paused as its last look found it (nil: not paused). The kept
-- value only, nothing looked at again. (Dev/WelcomeWinTest.lua's shoulder:
-- indoors, its Show in rule holds the offset at 0, run q60ed 2026-12-08.)
function ns.ShoulderPauseReason() return paused end

-- The offset that holds you at your spot at this distance (Run 3: you sit
-- yards / (distance x view width) of the way to the edge).
-- The model's size factor (Run 4): how far the game moves you for an offset,
-- as a share of how far it moves a Dwarf (a Skyborne 0.86). Ours, measured
-- (never another addon's tables): each `/cine debug shoulder sweep offsets`
-- on foot saves the one for your race and sex (db.shoulderCamScales, not part
-- of a profile), over the ones measured so far here. 1 until measured.
-- A shapeshift form is another model with its own factor: a Night Elf's bear
-- sat about twice as far out as the elf for the same offset (a 2026-11-11
-- recording: ~18% of the way to the edge, then ~35% each time bear form went
-- on, back each time it came off). So a form has its own key (race-sex-formN),
-- measured by the same sweep in that form; until then a bear goes by
-- FORM_SCALES, read off recordings, and other forms by the on-foot factor.
-- (A second recording, 18:46 that day, with 1.75 for the bear and 1 for the
-- elf and the spot at 20%: the bear rested at 21%, the elf at 16.5%.)
-- The model changes later than the form does on the way out: the game says
-- "no form" about 0.15 s before the bear's gone (that recording: with the
-- elf's offset written at once the bear swung out to ~40%, then the elf
-- snapped back to 16%). Into a form it's 0.06 to 0.1 s later (the log), and
-- an offset written at the form's change, ahead of it, jumped the whole view
-- sideways in one frame and crept back (a third recording, 18:51: a stump
-- beside you jumped 6% of the screen's width). Written in the model's own
-- frame (UNIT_MODEL_CHANGED) the game's change of factor and its ease to the
-- new offset cancel: out of bear form that way the view hardly moved. So at
-- any change of form the old factor's kept till the model's changed, or
-- SWAP_WAIT at most.
-- (That third recording, standing still: the elf rested on 20.1% with 0.82,
-- the bear on 18.4% with 1.85, so 1.70.)
-- (The cat, the zoomcurve run 2026-11-12, standing still with the elf's
-- offset held: the elf on 10.8% of the way to the edge, the cat on 20.3%,
-- so 0.82 x 20.3 / 10.8 = 1.55.)
-- (Mounts change it too: each has its own key, MountNow below.)
-- (Human-3: the offset sweep, Forever, 2026-11-13. Skyborne-2 and -3, Gnome-2 and -3, NightElf-2, Dwarf-3, Human-2, Orc-2 and -3, Scourge-2 and -3, Tauren-2 and -3, Troll-2 and -3: the calibrate run, spreads 0.025 or less. NightElf-3 again, 2026-11-14: 0.88, not the 0.82 read off a recording.)
local MEASURED_SCALES = { ["Dwarf-2"] = 1, ["Dwarf-3"] = 0.82, ["Skyborne-2"] = 0.88, ["Skyborne-3"] = 0.85, ["Gnome-2"] = 0.90, ["Human-2"] = 0.94, ["Gnome-3"] = 0.84, ["NightElf-2"] = 1.00, ["NightElf-3"] = 0.88, ["Human-3"] = 0.81,
	["Orc-2"] = 1.23, ["Orc-3"] = 0.96, ["Scourge-2"] = 0.99, ["Scourge-3"] = 0.90, ["Tauren-2"] = 1.68, ["Tauren-3"] = 1.27,
	["Troll-2"] = 1.22, ["Troll-3"] = 0.95,
	-- (Druid forms, per race, both sexes alike (ScaleOf): the calibrate run
	-- in each, 2026-11-14, a Night Elf female and then male.)
	["NightElf-form1"] = 1.63, ["NightElf-form5"] = 1.76,
	-- (Form 4: 2.32 in five runs, 2.29 at 8 yards and 2.35 at 12, just over
	-- the spread a run calls good; one run said 2.20, the odd one out.)
	["NightElf-form4"] = 2.32,
	-- (Travel Form, on the ground: a Night Elf female's calibrate run (kit test
	-- travelformcal, q11f1, Forever 2026-12-02), 8 readings at 10 yards,
	-- spread 0.009. Before it, Travel Form went by the on-foot size.)
	["NightElf-form3"] = 1.36,
	-- (Ghost Wolf, every race's (ONE_MODEL_FORMS): a Dwarf shaman's calibrate
	-- run, 2026-11-24, 1.76-1.80 at 8 and 12 yards, spread 0.036.)
	["form16"] = 1.78 }
local BORROW_FORMS_FROM = "NightElf" -- (a form not measured for your race: this race's, ScaleOf)
-- Forms with one model whatever your race (Ghost Wolf, 16: the same spirit
-- wolf for every shaman): measured once as any race, it's every race's
-- (ScaleOf). Built in as "formN" (Ghost Wolf 1.78).
local ONE_MODEL_FORMS = { [16] = true }
-- bear, cat, dire bear: off the recordings till the sweep's run in them
local FORM_SCALES = { [5] = 1.70, [1] = 1.55, [8] = 1.70 }
-- Forms that keep your own model (warrior stances 17-19, shadowform 28,
-- stealth 30): read as on foot. (A Human warrior's calibrate run came back
-- "Human-2-form17", 2026-11-13.)
local SAME_MODEL = { [17] = true, [18] = true, [19] = true, [28] = true, [30] = true }
local SWAP_WAIT = 0.4 -- seconds: the longest the old form's factor is kept without the model's event
local lastForm -- (the form at the last plain read: kept if a read comes back secret)
-- (One function, not a new one each read: ~100 reads a second with the
-- Shoulder Cam on made 6.6 KB/s of garbage. Tools/perf/ledger.md 2026-11-23.)
local function ReadForm()
	local id = GetShapeshiftFormID()
	if id == nil then return false end
	if id + 0 ~= id then return nil end -- (a secret one errors here: the last one's kept)
	return not SAME_MODEL[id] and id
end
local function FormNow()
	if not GetShapeshiftFormID then return nil end
	local ok, form = pcall(ReadForm)
	if ok then lastForm = form or nil end
	return lastForm
end
-- The form whose model is on screen.
-- (ns.shoulderSwap: knobs for ShoulderCamTest.lua's "forms" run, which tries
-- other timings to find the one with the least bump: lead = the offset goes
-- in this long after the form's change on the way INTO a form, not at the
-- model's; boost = into a form it's pushed this share past the new offset for
-- boostFor seconds, to hurry the game's ease.
-- The first run (19:11 that day, the view's sideways move read off a fence
-- post, in 945ths of the screen's width): the game alone 1 either way; at
-- the model's change 11 one way for 8 frames going in, 4 coming out; 0.03 s
-- after the form's change (a frame or two ahead of the model) 15 the other
-- way; 50% past for 0.06 s cut the 11 short after 2 frames, then threw it 19
-- the other way, and coming out made 4 into 11. The up and down move, 12 of
-- 397, is the game's own: the same with the offset at 0.)
-- The second run (21:04, six small pushes): as built 8-9 for some 9 frames;
-- 35% past for 0.035 s and 50% past for 0.02 s both 7 for 2 frames, then
-- level, with nothing past the other way; 25% for 0.05 s and 50% for 0.035 s
-- went 5 and 7 past. Out of a form the pushes changed nothing (4-5 for 6
-- frames, as before). So SWAP_PUSH: into a form the offset's pushed that
-- share past for SWAP_PUSH_FOR. Those first 2 frames are the model already
-- changed with our offset not yet in, and no earlier write helps (above).
-- (Every form since 2026-11-14: the cat's 15% each way, in and out. The
-- push is a share of the offset's change, so it goes with each form's size
-- on its own; the bear's 35% was tuned before the cap counted how far you're
-- moved, the old jump it made up for gone.)
local SWAP_PUSH, SWAP_PUSH_FOR = 0.15, 0.035
local SWAP_PUSH_OUT = 0.15
-- (Per form, where measured: the shift run, a Night Elf's cat, 2026-11-14,
-- with the cap counted in how far you're moved. In, from where you stood:
-- 35% went 1 point out as the model came, then 1-1.4 in as the push landed;
-- no push 1 out, creeping back; 15% 0.7 out and 0.2-0.3 in, the least. The
-- first frame out is the model come before any offset can follow it.)
local SWAP_PUSH_OF = { [1] = 0.15 }
local shownKnown, shownForm, swapBy, swapLed
local lastYards, boostFrom, boostUntil, boostBy = 0, nil, nil, nil -- (yards at the last frame; a push's start, end and share)
local steadyYards = 0 -- (the offset without a push: the frames that follow you go by it, TargetShift)
local pushOver = 0 -- (till when they do: the push's end and a moment more, till the setting's rewritten)
-- (Out of a form (was: the form left): no push unless one's set for that
-- form, SWAP_PUSH_OUT_OF, or the shift run's boostOut.)
-- (The cat, the shift runs, 2026-11-14, from where you stood: no push 0 and
-- -0.6; 15% +0.1 and -0.4, the least; 35% +0.6 and -0.2; 50% +1.1; 35% for
-- twice as long +1.3.)
local SWAP_PUSH_OUT_OF = { [1] = 0.15 }
local function Swapped(was)
	local knobs = ns.shoulderSwap
	if shownForm == nil then
		local by = knobs and knobs.boostOut or SWAP_PUSH_OUT_OF[was] or (was and SWAP_PUSH_OUT)
		if not by or by <= 0 then return end
		boostBy = by
		boostFrom, boostUntil = lastYards, GetTime() + (knobs and knobs.boostOutFor or SWAP_PUSH_FOR)
		pushOver = boostUntil + 0.1
		return
	end
	boostBy = knobs and knobs.boost or SWAP_PUSH_OF[shownForm] or SWAP_PUSH
	boostFrom, boostUntil = lastYards, GetTime() + (knobs and knobs.boostFor or SWAP_PUSH_FOR)
	pushOver = boostUntil + 0.1
end
-- A form read that's wrong: run q0c16 (2026-12-02, a druid in Cat Form) read
-- no form at a shoulder swap with no model change, the Cat Form buff still
-- on (Cat Form casts failing "You are in shapeshift form" meanwhile), and
-- after SWAP_WAIT the Shoulder Cam sized you as your caster form for ~6 s.
-- Every real change since came with the model's change within 0.2 s (runs
-- qbd4c, q10ba). So past SWAP_WAIT with no model change, while the form you
-- were in still has its buff on, your size stays that form's ("held") till
-- the read comes back or the buff goes. Only forms whose buff is known, and
-- only when the game's answer names that buff plainly; else as before.
local FORM_BUFF = { [1] = 768, [5] = 5487, [8] = 9634, [16] = 2645 } -- (cat, bear, dire bear, Ghost Wolf)
local formHeld -- (the read held as wrong: the form id it said)
local function FormBuffOn(form)
	local spell = form and FORM_BUFF[form]
	if not (spell and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return false end
	local ok, on = pcall(function()
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(spell)
		return type(aura) == "table" and aura.spellId == spell
	end)
	return ok and on == true
end
ns.ShoulderFormBuffOn = FormBuffOn -- (Dev/ShoulderCamTest.lua's formhold: the buff read plainly in game)
local function ModelForm()
	local form = FormNow()
	if not shownKnown then shownKnown, shownForm = true, form end
	if form == shownForm then
		swapBy = nil
		if formHeld ~= nil then
			ns.Log("shoulder", ("form: the read's back to form %s (held %s)"):format(tostring(form), tostring(formHeld)))
			formHeld = nil
		end
	else
		-- (Held: the read still wrong, the buff still on.)
		if not swapBy and formHeld == (form or false) and FormBuffOn(shownForm) then return shownForm end
		if not swapBy then
			formHeld = nil
			local knobs = ns.shoulderSwap
			local lead = knobs and shownForm == nil and knobs.lead or nil
			swapBy, swapLed = GetTime() + (lead or SWAP_WAIT), lead ~= nil
			ns.Log("shoulder", ("form: %s -> %s, waiting for %s"):format(tostring(shownForm), tostring(form),
				lead and ("%.2f s"):format(lead) or "the model"))
		elseif GetTime() >= swapBy and not swapLed and FormBuffOn(shownForm) then
			formHeld, swapBy = form or false, nil
			ns.Log("shoulder", ("form: read as %s but no model change in %.1f s and form %s's buff still on: "
				.. "your size kept as form %s's"):format(tostring(form), SWAP_WAIT, tostring(shownForm), tostring(shownForm)))
		elseif GetTime() >= swapBy then
			ns.Log("shoulder", swapLed and ("form: going by form %s now"):format(tostring(form))
				or ("form: no model event in %.1f s, going by form %s"):format(SWAP_WAIT, tostring(form)))
			local was = shownForm
			shownForm, swapBy = form, nil
			Swapped(was)
		end
	end
	return shownForm
end
local function ModelSwapped()
	local was, now = shownForm, FormNow()
	shownKnown, shownForm, swapBy, formHeld = true, now, nil, nil -- (the model changed: the read's true, no hold)
	if was ~= now then Swapped(was) end
	ns.Log("shoulder", ("model changed: form %s (was %s)"):format(tostring(shownForm), tostring(was)))
end
-- The mount you're on (C_MountJournal's mount ID), or nil. A mount is its own
-- model with its own factor, keyed "mount<ID>" whoever rides it (user,
-- 2026-11-18: players calibrate each mount till there's a table of them).
-- Looked up once per mount-up (the journal's whole list), kept till you get
-- off or the mount's display changes.
local mountKnown, mountNow
local function MountNow()
	if not (IsMounted and ns.Flag(IsMounted())) then
		mountKnown, mountNow = false, nil
		return nil
	end
	if mountKnown then return mountNow end
	mountKnown, mountNow = true, nil
	if not (C_MountJournal and C_MountJournal.GetMountIDs and C_MountJournal.GetMountInfoByID) then return nil end
	pcall(function()
		for _, id in ipairs(C_MountJournal.GetMountIDs()) do
			local _, _, _, active = C_MountJournal.GetMountInfoByID(id)
			if ns.Flag(active) then
				mountNow = id
				return
			end
		end
	end)
	ns.Log("shoulder", ("mount: %s"):format(tostring(mountNow or "not found in the journal")))
	return mountNow
end
local mountWatch = CreateFrame("Frame")
mountWatch:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
mountWatch:SetScript("OnEvent", function() mountKnown = false end)
ns.ShoulderMountNow = MountNow
-- Mounts measured so far, mount ID -> factor (built from players' shared
-- calibrations; none yet).
local MEASURED_MOUNTS = {}
-- A mount's two sides aren't the same size: the game moves a mount's rider
-- far less to the right (+) than to the left. Retail, six mounts: +1 moved
-- only 0.2-0.45 of a Dwarf's (retail.overshoulder.mounted-sides); Forever, a
-- player's Felsteed sat right behind them over the right shoulder while the
-- left one worked (forever.overshoulder.mounted-sides, 2026-12-02). So a
-- mount's size is per side: measured (a Calibrate run on the mount saves
-- mount<ID>-right and mount<ID>-left), else these estimates. Read off the
-- bubble, run q3713 (retail 2026-12-03, Vicious War Wolf): right about 0.21,
-- left about 2.1; the 0.33 first tried put you at 0.65 of your spot on the
-- right, and the rider's own size (0.96) at 2.2 of it on the left. Retail's
-- six mounts before: right 0.2-0.45, left 2.1-4.8. So right 0.25, left 2.
-- (On ns, not a local: this file's chunk is at Lua's 200 locals.)
ns.SHOULDER_MOUNT_SIDE_ESTIMATE = { right = 0.25, left = 2 }

function ns.ShoulderModelKey()
	local _, race = UnitRace("player")
	local foot = ("%s-%s"):format(tostring(race), tostring(UnitSex("player")))
	local mount = MountNow()
	if mount then return ("mount%d"):format(mount), nil, foot, mount end
	local form = ModelForm()
	return form and ("%s-form%d"):format(foot, form) or foot, form, foot
end
-- The size factor for a form (nil: on foot) or a mount, and where it's from.
-- side ("left" or "right", nil: either): a mount's sides differ, above.
local function ScaleOf(form, foot, mount, side)
	local scales = ns.db and ns.db.shoulderCamScales
	-- A size typed on the Calibrate tab (the user, 2026-12-10: "allow editing
	-- the size ... up to 4 decimal places"): first, over a measured one.
	-- db.shoulderCamForms[key].size, or a mount's per side (.right, .left).
	-- Never on the Share line. Cost: one table look per cache miss.
	local forms = ns.db and ns.db.shoulderCamForms
	if forms then
		local own = forms[mount and ("mount%d"):format(mount) or form and ("%s-form%d"):format(foot, form) or foot]
		local typed = type(own) == "table" and (mount and own[side or "right"] or not mount and own.size)
		if type(typed) == "number" and typed > 0 then
			return typed, mount and ("edited here, %s side"):format(side or "right") or "edited here"
		end
	end
	if mount then
		local sided = side and scales and scales[("mount%d-%s"):format(mount, side)]
		if type(sided) == "number" and sided > 0.05 then return sided, ("measured here, %s side"):format(side) end
		local saved = scales and scales[("mount%d"):format(mount)]
		if type(saved) == "number" and saved > 0.2 then return saved, "measured here" end
		if MEASURED_MOUNTS[mount] then return MEASURED_MOUNTS[mount], "built in" end
		local estimate = side and ns.SHOULDER_MOUNT_SIDE_ESTIMATE[side]
		if estimate then
			return estimate, ("estimated for a mount's %s side: mount not measured"):format(side)
		end
		-- (Not measured: the rider's on-foot one, as before mounts had keys.)
		local scale, from = ScaleOf(nil, foot)
		return scale, ("%s: mount not measured"):format(from)
	end
	local key = form and ("%s-form%d"):format(foot, form) or foot
	local saved = scales and scales[key]
	if type(saved) == "number" and saved > 0.2 then return saved, "measured here" end
	if MEASURED_SCALES[key] then return MEASURED_SCALES[key], "built in" end
	if form then
		-- (A form's one model for both sexes of a race: a Night Elf male's
		-- cat 1.62 and bear 1.76, the female's 1.63 and 1.76, 2026-11-14. So
		-- the table has it once, race-formN.)
		local race = foot:match("^(.-)%-%d+$") or foot
		local both = MEASURED_SCALES[("%s-form%d"):format(race, form)]
		if both then return both, "built in, this race's" end
		if ONE_MODEL_FORMS[form] then
			-- (Measured here as another race, on an alt: the same model, and
			-- this player's own run, so ahead of the built-in one.)
			local tail = ("-form%d"):format(form)
			for other, value in pairs(scales or {}) do
				if type(other) == "string" and other:sub(-#tail) == tail and type(value) == "number" and value > 0.2 then
					return value, "measured here, as " .. other:sub(1, -#tail - 1)
				end
			end
			local any = MEASURED_SCALES[("form%d"):format(form)]
			if any then return any, "built in, every race's" end
		end
		-- (Not measured for this race: the Night Elf's, the one race measured
		-- so far, 2026-11-14. Closer than the race's on-foot size (a Troll in
		-- form 4 went by 0.95 for a form near 2.3) while the others wait for
		-- a druid of theirs.)
		local borrowed = MEASURED_SCALES[("%s-form%d"):format(BORROW_FORMS_FROM, form)]
		if borrowed then return borrowed, ("built in, the %s's: not measured for this race"):format(BORROW_FORMS_FROM) end
		if FORM_SCALES[form] then return FORM_SCALES[form], "estimated for this form" end
		saved = scales and scales[foot]
		if type(saved) == "number" and saved > 0.2 then return saved, "on-foot one: form not measured" end
		if MEASURED_SCALES[foot] then return MEASURED_SCALES[foot], "on-foot one: form not measured" end
	end
	return 1, "not measured"
end
-- Shifting, the model not changed yet: the old model's factor, or with an
-- early share (ns.shoulderSwap.early, the shift run's timings) part of the
-- way to the new one's offset already, the game's own ease given a head
-- start. (The offset goes as 1 / the factor, its cap too: so the share's of
-- the offset, 1/f = (1 - share)/old + share/new.)
-- (None for now. The cat, the shift runs, 2026-11-14, with its 15% push,
-- from where you stood: none early about +0.5 then -0.5 every time; a third
-- or half early +0.3 to +0.4 and -0.2 at most while the game swapped the
-- model 0.03-0.05 s after the form, but -0.9 to -1.4 at 0.06-0.07 s (the elf
-- slid in before the cat showed). That wait varies by session (0.03-0.10 s
-- that day), so a share written up front can't fit it.)
local SWAP_EARLY_OF = {} -- (form -> share, into it)
-- Your size and the view's width, kept (the user, 2026-12-02: "sizes dont
-- change like..ever..only really when shapeshifting and mounting and the
-- random spell. this should be set on login and then we handle events for
-- the rest"). Both were worked out ~9 times a second standing still, 0.03
-- and 0.02 ms each (run q0c16). Worked out afresh after: a form or model
-- change (UPDATE_SHAPESHIFT_FORM, UNIT_MODEL_CHANGED), a mount
-- (PLAYER_MOUNT_DISPLAY_CHANGED), the view resized (WorldFrame's
-- OnSizeChanged: the letterbox too), cameraFov changed (CVAR_UPDATE), and any
-- ApplyShoulderCam but the driver's own look (a calibration saved or reset,
-- a profile, the swap key, a zone). The driver's look every POLL compares
-- your form, whether you're mounted and cameraFov with the kept ones, for an
-- event missed. A size isn't kept while a form swap's under way (swapBy:
-- asked each time then, as before).
-- (Kept per side, sizes.scale[side or "any"]: a mount's sides differ.)
local sizes = {}
function sizes.Forget() sizes.scale, sizes.view, sizes.offsets = nil, nil, nil end
function sizes.Recheck()
	if sizes.scale or sizes.offsets then
		local mounted = IsMounted and ns.Flag(IsMounted()) or false
		if FormNow() ~= sizes.form or mounted ~= sizes.mounted then sizes.scale, sizes.offsets = nil, nil end
	end
	if sizes.view and GetCVar("cameraFov") ~= sizes.fov then sizes.view = nil end
end
function ns.ShoulderModelScale(side)
	local slot = side or "any"
	local kept = sizes.scale and sizes.scale[slot]
	if kept and not swapBy then return kept[1], kept[2] end
	local _, form, foot, mount = ns.ShoulderModelKey()
	local scale, from = ScaleOf(form, foot, mount, side)
	if swapBy and not mount then
		local knobs = ns.shoulderSwap
		local coming = FormNow()
		local share = knobs and knobs.early or SWAP_EARLY_OF[coming]
		-- (Into a form only: out, the game says "no form" ~0.17 s before the
		-- model's back, and a third written then slid you from 12.5% out to
		-- 15.9% of the screen first: the shift run, 2026-11-14.)
		if share and share > 0 and coming then
			local new = ScaleOf(coming, foot)
			return 1 / ((1 - share) / scale + share / new), ("%s, %d%% of the way to the new model's"):format(from, share * 100)
		end
	end
	if not swapBy then
		sizes.scale = sizes.scale or {}
		sizes.scale[slot] = { scale, from }
		sizes.form = shownForm
		sizes.mounted = IsMounted and ns.Flag(IsMounted()) or false
	end
	return scale, from
end
-- Your form's own offsets (the Calibrate tab's Horizontal and Vertical
-- columns, the user 2026-12-10): db.shoulderCamForms[key] = { spot, height }
-- for on foot, a form or a mount (ns.ShoulderModelKey's key), each over the
-- page's slider when set. Returns one kept table: spot, height, and ratio
-- (the form's spot over the page's, for Horizontal offset zoomed out, which
-- scales with it). Kept as the size is (sizes.Forget, sizes.Recheck: a form,
-- mount or model change, any ApplyShoulderCam). Cost: per frame a kept field;
-- per change one ShoulderModelKey and a table look, no table made.
sizes.own = { spot = 0.2, height = 0, ratio = 1 }
function ns.ShoulderFormOffsets()
	local own = sizes.own
	if sizes.offsets and not swapBy then return own end
	local db = ns.db or {}
	local pageSpot = tonumber(db.shoulderCamSpot) or 0.2
	local forms = db.shoulderCamForms
	local mine = forms and forms[(ns.ShoulderModelKey())]
	local spot = type(mine) == "table" and tonumber(mine.spot) or nil
	local height = type(mine) == "table" and tonumber(mine.height) or nil
	own.spot = spot or pageSpot
	own.height = height or tonumber(db.shoulderCamHeight) or 0
	own.ratio = spot and pageSpot > 0 and spot / pageSpot or 1
	if not swapBy then
		sizes.offsets = true
		sizes.form = shownForm
		sizes.mounted = IsMounted and ns.Flag(IsMounted()) or false
	end
	return own
end

-- The side an offset is on (+ right, - left), for its size.
function sizes.SideOf(yards) return (tonumber(yards) or 0) < 0 and "left" or "right" end

-- The camera's distance as it is on screen. GetCameraZoom gives where a zoom
-- is going, at once, and the game glides the camera there (the zoomcurve run,
-- 2026-11-12, offset held: 2 yards in or out ~90% done in 0.4-0.5 s, about
-- an ease of 0.19 s), while a written offset settles in about 0.1 s. An
-- offset for the zoom's end written at once ran ahead of the camera: you went
-- sideways fast, stopped, then the zoom caught up ("staircase like"). So the
-- offset follows this, eased toward the zoom's end by ZOOM_EASE (the glide's
-- 0.19 less the offset's own 0.04). Started fresh, or after a pause, it's the
-- zoom's end at once.
local ZOOM_EASE = 0.15

-- The driver (2026-12-02, the user: "more event based"): one update loop for
-- the offset and the frames that follow you (two before, the poller and the
-- follower, each reading the zoom and the offset every frame). While nothing
-- moves it rests (Settled, below): each frame it only asks the zoom, which
-- has no event; every POLL it looks again in full, for a pause or a change
-- from outside; anything starting (an event, ApplyShoulderCam, the zoom, a
-- followed frame moved) wakes it. Awake, it runs as the two loops did.
-- offset: the Shoulder Cam's part on (the poller shown before); follow: the
-- frames' part on (the follower shown before). ticking: inside an awake
-- frame, when the zoom and the offset are read once (Zoom, OffsetSetting).
local OFFSET_CVAR = "test_cameraOverShoulder"
local drive = { offset = false, follow = false, resting = false, ticking = false, checking = false, REST_POLL = 0.5 }
local function Zoom()
	if not drive.ticking then return GetCameraZoom and GetCameraZoom() or 8 end
	if drive.zoomNow == nil then drive.zoomNow = GetCameraZoom and GetCameraZoom() or 8 end
	return drive.zoomNow
end
local function OffsetSetting()
	if not drive.ticking then return GetCVar(OFFSET_CVAR) end
	if drive.offsetNow == nil then drive.offsetNow = GetCVar(OFFSET_CVAR) or false end
	return drive.offsetNow or nil
end

local seenZoom, seenAt
local function SeenZoom()
	local target = Zoom()
	local now = GetTime()
	if not seenZoom or now - seenAt > 0.5 then
		seenZoom = target
	else
		seenZoom = target + (seenZoom - target) * math.exp(-(now - seenAt) / ZOOM_EASE)
	end
	seenAt = now
	return seenZoom
end

-- Your spot as you zoom (user 2026-11-17: "as you zoom in increase the
-- offset, as you zoom out decrease it", to keep the camera off walls, which
-- only catch it zoomed out). Side on screen up to SPOT_NEAR yards away,
-- easing to Side zoomed out (shoulderCamSpotFar) at Zoomed out at
-- (shoulderCamSpotFarAt) and beyond. It's a share of the screen as the near
-- one is, and the cap (SPOT_HOLD) still holds over it, so it only ever takes
-- the offset in: at its default (false: the near spot), nothing changes.
-- page: the page's sliders only (its little screen); else your form's own
-- spot, if it has one, and the zoomed-out one scaled with it.
function ns.ShoulderSpotAt(distance, page)
	local SPOT_NEAR = 5 -- yards away
	local db = ns.db or {}
	local near = db.shoulderCamSpot or 0.2
	local far = db.shoulderCamSpotFar or near
	if not page then
		local own = ns.ShoulderFormOffsets()
		near, far = own.spot, far * own.ratio
	end
	local farAt = math.max(SPOT_NEAR + 1, tonumber(db.shoulderCamSpotFarAt) or 15)
	local k = math.min(1, math.max(0, (distance - SPOT_NEAR) / (farAt - SPOT_NEAR)))
	return near + (far - near) * k * k * (3 - 2 * k)
end

local function SpotYards(side)
	local distance = SeenZoom()
	local scale = ns.ShoulderModelScale(side)
	local view = distance * ns.ShoulderViewWidth()
	local yards = math.min(ns.ShoulderSpotAt(distance) * view, ns.ShoulderFormOffsets().spot * SPOT_HOLD) / scale
	local from, to = drive.easeFrom or SPOT_EASE_FROM, drive.easeTo or SPOT_EASE_TO
	local k = math.min(1, math.max(0, (distance - from) / (to - from)))
	yards = math.min(OFFSET_MOST, yards * k * k * (3 - 2 * k))
	steadyYards = yards
	-- (Just into a form: past the new offset for a moment, SWAP_PUSH.)
	if boostUntil then
		if GetTime() < boostUntil then
			return math.max(0, math.min(OFFSET_MOST, yards + boostBy * (yards - boostFrom)))
		end
		boostUntil = nil
	end
	lastYards = yards
	return yards
end

-- (Another ease for a test run: /cine debug shoulderclose's A/B of where you
-- sit up close; nil, nil puts ours back. Kept on drive, not two more locals:
-- this file's main function is at Lua's 200 local cap.)
function ns.ShoulderTestEase(from, to)
	from = tonumber(from)
	drive.easeFrom = from
	drive.easeTo = from and math.max(from + 0.01, tonumber(to) or SPOT_EASE_TO) or nil
	return drive.easeFrom or SPOT_EASE_FROM, drive.easeTo or SPOT_EASE_TO
end

-- In and out gently: a pause (a mount, indoors, our cameras) and its end used
-- to write the whole offset at once, which the game crosses in about 0.3 s:
-- "so fast and jarring" (2026-11-13). So the offset's taken in and out over
-- BLEND_TIME, eased at both ends; turned on fresh, it eases in too.
-- One of our cameras' pauses: the seconds typed in its box on the Cameras
-- tab instead, out as it starts and back in as it ends (empty: BLEND_TIME).
local BLEND_TIME = 0.9
ns.SHOULDER_BLEND_TIME = BLEND_TIME
local blend, blendAt = 0, nil
local blendTime = BLEND_TIME
-- (Pauses that aren't one of our cameras: PauseReason's own words.)
local NOT_A_CAMERA = { mounted = true, indoors = true, ["show in"] = true, mounting = true,
	yourself = true, demo = true, waiting = true, cinemode = true }
local function TimeKey(key)
	return ALLOW_OF[key] and (ALLOW_OF[key]:gsub("Allow", "Time"))
end
ns.ShoulderTimeKey = TimeKey
local function PauseTime(reason)
	if reason == "yourself" then
		return math.max(0, tonumber(ns.db.shoulderCamSelfTime) or 1)
	end
	local key = reason == "dead" and "death" or reason == "flight" and "flight"
		or not NOT_A_CAMERA[reason] and CameraKey(reason)
	local seconds = key and tonumber(ns.db[TimeKey(key) or ""])
	if seconds and seconds >= 0 then return seconds end
	-- (Indoors, mounted, Show in: the slider's time, shoulderCamPauseTime.)
	if NOT_A_CAMERA[reason] then
		return math.max(0, tonumber(ns.db.shoulderCamPauseTime) or BLEND_TIME)
	end
	return BLEND_TIME
end
local function Blend(toward)
	local now = GetTime()
	local step = blendAt and math.min(0.25, now - blendAt) / math.max(0.01, blendTime) or 0
	-- (Resting all the way out, it's not asked every frame: no clock kept, so
	-- the way back in starts from its first frame, not with a jump.)
	blendAt = not (blend <= 0 and toward <= 0) and now or nil
	blend = toward > blend and math.min(toward, blend + step) or math.max(toward, blend - step)
	return blend * blend * (3 - 2 * blend)
end

-- (How far in the offset is, 0 to 1: the sim skips the ease's samples.)
function ns.ShoulderBlendShare() return blend end
-- Running, some of the offset still in, and its switches on (ns.PageSetting: asked without Allow
-- outside CineMode), so with ns.Setting off only CineMode holds it (ShoulderOn, PauseReason).
function ns.ShoulderCineHeld()
	return drive.offset and blend > 0 and ns.PageSetting("shoulderCam") == true
end

-- The tilt's pad that sits you where the tilt off would, at a zoom: no pad
-- is "off" (0 is, but 0.1 sits lowest of all, rule forever.dynamicpitch.
-- pad-curve), so the way out eases the pad to this, then turns the tilt off
-- with nothing left to move. Worked out from that rule's heights (Night Elf
-- female, on foot): at 4 yards off sits between pad 0.2 and 0.4 (0.298), at
-- 8 between 0.4 and 0.7 (0.616), at 15 past 0.7 (0.787, carried on from 0.4
-- and 0.7: no pad over 0.7 measured). Straight lines between, held past the
-- ends. (On the driver's table: the file's main chunk is at Lua's 200 locals.)
-- HIGH_PAD: the highest pad that still lifts you (rule
-- forever.dynamicpitch.pad-high-cap, runs qf193 and qaaea 2026-12-18: the pad
-- takes 0 to 1, 0.9 and up read the same as 0.85, pad 1 as the tilt off), and
-- HIGH_SLOPE how far up a pad over the tilt-off pad lifts you, 0.75 of half
-- the screen a whole pad (zoom 8: 0.4 to 0.85 moved 0.34). Vertical offset
-- under 0 uses both: the way to sit higher than the game does.
drive.tilt = { OFF = { { 4, 0.298 }, { 8, 0.616 }, { 15, 0.787 } }, words = {}, HIGH_PAD = 0.85, HIGH_SLOPE = 0.75 }
function drive.tilt.OffPad(zoom)
	local OFF = drive.tilt.OFF
	zoom = tonumber(zoom) or 8
	if zoom <= OFF[1][1] then return OFF[1][2] end
	for i = 2, #OFF do
		local a, b = OFF[i - 1], OFF[i]
		if zoom <= b[1] then return a[2] + (b[2] - a[2]) * (zoom - a[1]) / (b[1] - a[1]) end
	end
	return OFF[#OFF][2]
end
-- The pad written: Vertical offset's (0.4 at 0%, 0.2 at 100%) at k = 1, the
-- tilt-off pad at 0, eased between; its words kept per thousandth (made once
-- each: the checkup's nit, a string a call before). Thousandths, not
-- hundredths (the user, 2026-12-10, run qbef3: the idle camera's start "not
-- really a jump but wasn't smooth", small steps): a slow ease (the idle
-- camera's) wrote a new hundredth only every 0.3-0.6 s, each a ~0.3 s glide
-- of the game's (rule forever.dynamicpitch.write-glide), so you moved, stopped
-- and moved. In thousandths each POLL's write differs and the glides run into
-- each other. A whole hundredth keeps its two-place words ("0.20", as before).
-- (Cost: at most ~800 short strings, once each, ~350 in use; a write each
-- POLL only while it eases, as the offset already is.)
function drive.tilt.Pad(height, k, zoom)
	local tilt = drive.tilt
	local off = tilt.OffPad(zoom)
	-- (Under 0: higher than the tilt off, from its pad up to HIGH_PAD at -100%.)
	local want = height < 0 and off + (tilt.HIGH_PAD - off) * math.min(1, -height) or 0.4 - 0.2 * math.min(1, height)
	local n = math.floor((off + (want - off) * math.max(0, math.min(1, k))) * 1000 + 0.5)
	local words = tilt.words[n]
	if not words then
		words = n % 10 == 0 and ("%.2f"):format(n / 1000) or ("%.3f"):format(n / 1000)
		tilt.words[n] = words
	end
	return words
end
-- Whether the pause turns the tilt off at once instead of easing it out with
-- the offset: only you dead with our death camera playing (the pause says
-- "dead", the camera "death"): the user, 2026-12-10, "Flight eases, death
-- cuts". Every other camera of ours eases it out over its own time, as the
-- side offset (the user, 2026-12-10: "when starting a cam the new vertical
-- offset is not smooth"; 839a635d had them all cut it). Only asked while
-- paused, each POLL. (Cost: two compares, no garbage; the event's camera no
-- longer read here.)
function drive.tilt.Cuts(reason)
	return reason == "dead" and ns.activeCam == "death"
end
-- How far in the tilt is, 0 to 1, from the offset's share (blend): the same,
-- but 0 while a pause cuts it (cuts: our death camera, drive.tilt.Cuts), and
-- after one, from 0 at the share it came back at up to 1 with the share, so
-- it eases in however far out the offset got. (from: that share; cut: it was.)
function drive.tilt.Share(share, cuts)
	local tilt = drive.tilt
	if cuts then
		tilt.cut, tilt.from = true, nil
		return 0
	end
	if not tilt.cut then return share end
	-- (Its lowest since: another pause after it takes the offset further out.)
	tilt.from = math.min(tilt.from or share, share)
	if share >= 1 or tilt.from >= 0.999 then
		tilt.cut, tilt.from = nil, nil
		return share
	end
	return math.max(0, (share - tilt.from) / (1 - tilt.from))
end
-- How much lower the tilt sits you than the tilt off, all the way in, in
-- hundredths of half the screen (+ lower): rule forever.dynamicpitch.pad-curve
-- (run q292e, Human female, on foot, the chat bubble's height). Per zoom, the
-- pads 0.2, 0.3, 0.4 (Vertical offset 100%, 50%, 0%); straight lines between,
-- held past the ends. Frames follow you takes the frames down with you
-- (drive.tilt.Lift; the user, 2026-12-10: the Follow HUD's 330 was set with
-- no tilt, "follow, with floor").
drive.tilt.DROP = { { 4, 3.9, -2.9, -9.5 }, { 8, 25.6, 19.1, 12.5 }, { 15, 37.7, 31.1, 24.4 } }
-- The floor (the user, 2026-12-10, "a floor setting that defaults to action
-- bars top"): the followed frames go down no further than the top of the
-- action bars at the bottom, plus Lowest point (shoulderCamFramesFloor, UI
-- units, + up). A fixed 80 units first: on a 3440x1440 screen at UI scale
-- 0.64 (2250 units tall) that was 51 px, and the PRD sat over your legs at
-- 25%, run qec03. The bars: the game's, its vehicle bar (OverrideActionBar)
-- and FlareUI's own (7.3.4), shown, their bottom in the screen's lower half
-- (as CenterPanels.lua's rolls); and an action bar addon's standing in for
-- the Main bar and the Bottom left and right bars (BAR_ROWS: the names its
-- Support file gives those rows, ns.rowStandIns, AddonSupport.lua), so with
-- Bartender4, ElvUI or EllesmereUI hiding the game's bars the frames stop on
-- theirs, not at the screen's bottom (audit 2026-12-10). Not the vehicle
-- leave button's holder those rows name too (NOT_BARS): ElvUI's stays shown.
drive.tilt.BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
	"OverrideActionBar", "FlareUI_ActionBar1", "FlareUI_ActionBar2", "FlareUI_ActionBar3" }
drive.tilt.BAR_ROWS = { "mainbar", "bottomleft", "bottomright" }
drive.tilt.NOT_BARS = { BT4BarVehicle = true, VehicleLeaveButtonHolder = true }
drive.tilt.NO_BARS = {}
-- The pet and stance bars too, and an addon's for them (the user, 2026-12-13):
-- on top of bar 2, they were under the swing timers when the Cinematic
-- layout's frames came down to bar 2's top (run q19e3). Players move these
-- two aside more than the rest, so one counts only where it reaches into the
-- screen's middle half, where the followed frames are (Central).
drive.tilt.SMALL_BARS = { "PetActionBar", "StanceBar" }
drive.tilt.SMALL_ROWS = { "pet", "stance" }
-- A number a frame gives, plain, or nil (secret, restricted, none).
function drive.tilt.Plain(value)
	if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end
-- A frame's bottom or top in UIParent's units, or nil.
function drive.tilt.Edge(frame, top)
	local ok, edge = pcall(top and frame.GetTop or frame.GetBottom, frame)
	edge = ok and drive.tilt.Plain(edge)
	if not edge then return nil end
	local okScale, scale = pcall(frame.GetEffectiveScale, frame)
	scale = okScale and drive.tilt.Plain(scale)
	return scale and edge * scale / UIParent:GetEffectiveScale() or nil
end
-- Whether a frame reaches into the screen's middle half (unreadable: yes).
function drive.tilt.Central(frame)
	local Plain, width = drive.tilt.Plain, UIParent:GetWidth()
	local okL, left = pcall(frame.GetLeft, frame)
	local okR, right = pcall(frame.GetRight, frame)
	local okScale, scale = pcall(frame.GetEffectiveScale, frame)
	left, right, scale = okL and Plain(left), okR and Plain(right), okScale and Plain(scale)
	if not (left and right and scale) then return true end
	scale = scale / UIParent:GetEffectiveScale()
	return left * scale < width * 0.75 and right * scale > width * 0.25
end
-- top, or the bar's top if it's higher, shown, its bottom under middle
-- (central: and in the screen's middle half).
function drive.tilt.BarTop(name, top, middle, central)
	local tilt, bar = drive.tilt, _G[name]
	if type(bar) == "table" and bar.GetTop and ns.Flag(bar:IsVisible()) then
		local barTop, barBottom = tilt.Edge(bar, true), tilt.Edge(bar, false)
		if barTop and barBottom and barBottom < middle and (not top or barTop > top)
			and (not central or drive.tilt.Central(bar)) then
			return barTop
		end
	end
	return top
end
-- The highest top of the bottom action bars shown (UIParent's units), or 0
-- with none: the screen's bottom. (The name lists as they stand, no table
-- made: no garbage. DaylightUI's rows name each button: 36 more reads.)
function drive.tilt.BarsTop()
	local tilt, top = drive.tilt, nil
	local middle = UIParent:GetHeight() / 2
	for _, name in ipairs(tilt.BARS) do top = tilt.BarTop(name, top, middle) end
	for _, name in ipairs(tilt.SMALL_BARS) do top = tilt.BarTop(name, top, middle, true) end
	local standIns = ns.rowStandIns
	if standIns then
		for _, row in ipairs(tilt.BAR_ROWS) do
			for _, name in ipairs(standIns[row] or tilt.NO_BARS) do
				if not tilt.NOT_BARS[name] then top = tilt.BarTop(name, top, middle) end
			end
		end
		for _, row in ipairs(tilt.SMALL_ROWS) do
			for _, name in ipairs(standIns[row] or tilt.NO_BARS) do top = tilt.BarTop(name, top, middle, true) end
		end
	end
	return top or 0
end
-- How far the followed frames may go down from where the game has them
-- (UI units, 0 or more): the lowest shown one's bottom, less the tilt's
-- part already on it (applied), above the floor. frames: the follower's
-- frame -> entry. None shown (the cast bar between casts, the PRD out of a
-- fight): the hidden ones' places instead, so one coming up is already where
-- it'll stay, not sliding down from its own; none readable: 0. (Each
-- follower look: one edge read per frame and two per bar, no garbage.)
-- (And which frame: the debug's, Dev/ShoulderCamTest.lua's follow step.)
-- Only frames that go down with the drop (Carries, by the follower): not one
-- on a nameplate, as Forever's PRD can be. Room takes the drop already on
-- them off the lowest's bottom; one that stays put grew the room with the
-- drop, and the floor never held (audit 2026-12-10).
function drive.tilt.Lowest(frames, shownOnly)
	local tilt, lowest, which = drive.tilt, nil, nil
	local carries = tilt.Carries
	for frame in pairs(frames) do
		if (not carries or carries(frame))
			and (not shownOnly or (frame.IsVisible and ns.Flag(frame:IsVisible()))) then
			local bottom = tilt.Edge(frame, false)
			if bottom and (not lowest or bottom < lowest) then lowest, which = bottom, frame end
		end
	end
	return lowest, which
end
function drive.tilt.Room(frames, applied, gap)
	local tilt = drive.tilt
	local lowest = tilt.Lowest(frames, true)
	if not lowest then lowest = tilt.Lowest(frames, false) end
	if not lowest then return 0 end
	return math.max(0, lowest - applied - (tilt.BarsTop() + (tonumber(gap) or 0)))
end
-- One zoom's row at a height (0-1).
function drive.tilt.DropRow(row, height)
	local pos = (1 - math.max(0, math.min(1, height))) * 2 -- (0: pad 0.2, 2: pad 0.4)
	local i = math.min(1, math.floor(pos))
	return row[2 + i] + (row[3 + i] - row[2 + i]) * (pos - i)
end
function drive.tilt.Drop(height, zoom)
	local DROP, row = drive.tilt.DROP, drive.tilt.DropRow
	zoom = tonumber(zoom) or 8
	if height < 0 then
		-- (Higher: a negative drop, in hundredths of half the screen, as the pad lifts you.)
		local tilt = drive.tilt
		return -(tilt.HIGH_PAD - tilt.OffPad(zoom)) * math.min(1, -height) * tilt.HIGH_SLOPE * 100
	end
	if zoom <= DROP[1][1] then return row(DROP[1], height) end
	for i = 2, #DROP do
		local b = DROP[i]
		if zoom <= b[1] then
			local a = DROP[i - 1]
			local da = row(a, height)
			return da + (row(b, height) - da) * (zoom - a[1]) / (b[1] - a[1])
		end
	end
	return row(DROP[#DROP], height)
end
-- The followed frames' lift for the tilt (UI units, + up, so a drop's
-- negative), as far in as the tilt is (k, the driver's), at the camera's
-- zoom as it glides; the floor (Room) on top, by the follower. (Each
-- follower look: arithmetic only.)
function drive.tilt.Lift(zoom, strength)
	local tilt = drive.tilt
	if not (tilt.k and tilt.k > 0 and tilt.height and tilt.height ~= 0) then return 0 end
	return -tilt.Drop(tilt.height, zoom) / 100 * (UIParent:GetHeight() / 2) * tilt.k * (strength or 1)
end
ns.ShoulderTilt = drive.tilt -- (Tools/offline/shoulderheight.lua)

-- Swapping shoulders: the side as -1 (left) to 1 (right), crossing over
-- shoulderCamSwapTime seconds, eased at both ends. At 0 it's the new side at
-- once, and the game's own ease takes it across (about 0.3 s). Started
-- fresh, or after a while not asked (paused all the way out), it's the side
-- at once.
local sideNow, sideAt
local function SideFactor()
	local want = ((demo and demo.side) or ns.db.shoulderCamSide) == "left" and -1 or 1
	local now = GetTime()
	local time = tonumber(ns.db.shoulderCamSwapTime) or 1.5
	if not sideNow or time <= 0 or not sideAt or now - sideAt > 0.5 then
		sideNow = want
	else
		local step = (now - sideAt) * 2 / time
		sideNow = want > sideNow and math.min(want, sideNow + step) or math.max(want, sideNow - step)
	end
	sideAt = now
	local p = (sideNow + 1) / 2
	return 2 * p * p * (3 - 2 * p) - 1
end

-- Waking the driver: the glides' clocks as the poller left them, asked at the
-- driver's last frame (drive.lastAt), so the first step after a rest is a
-- frame's, not the rest's (up to POLL: a swap would jump a quarter of the
-- way, a zoom three quarters) nor none (a zoom's first frame unmoved held
-- the frames still for their REST_LOOK: the driver matrix, 2026-12-02).
-- Paused all the way out, the poller didn't ask them either: left as they are.
local function Freshen()
	if paused and blend <= 0 then return end
	local at = drive.lastAt or GetTime()
	if sideAt then sideAt = at end
	if seenAt then seenAt = at end
	if blendAt or blend >= 1 then blendAt = at end
end
local function Wake()
	-- (Resting on its timer, its frame hidden: shown again, its last frame
	-- now (nothing moved while it rested), so Freshen's clocks start here:
	-- from its last look a swap jumped across, the matrix. drive.Rouse, below.)
	if drive.asleep then drive.Rouse("woken") end
	if drive.resting then
		drive.resting, drive.restLooked = false, false
		Freshen()
	end
end

-- (The way back in never waits for your mouse: from 2026-11-15 it waited
-- where it got to while you moved the camera after one of our cameras ("my
-- mouse and the addon moving the camera were competing"); the user,
-- 2026-12-10: "if a camera is fully done we should bring back shoulder cam
-- all the way". Indoors and the rest stopped waiting that morning.)

local function ShoulderValue(again)
	if not again then
		paused = PauseReason()
		-- (Paused or not: selecting yourself goes by it, its look at once. 2026-12-03.)
		if paused ~= drive.selfPaused then
			drive.selfPaused = paused
			if drive.SelfSoon then drive.SelfSoon("the Shoulder Cam paused or not") end
		end
	end
	-- (A pause's time is kept as it ends, for the way back in.)
	-- (And which pause it was, drive.backFrom, for /cine debug's shoulder line.)
	if paused then
		blendTime = PauseTime(paused)
		drive.backFrom = paused
	elseif blend >= 1 then
		blendTime = BLEND_TIME
		drive.backFrom = nil
	end
	-- (Back in all the way once the pause is over, your mouse on the camera
	-- or not: no stop on the way, after indoors or one of our cameras alike.)
	local toward = paused and 0 or 1
	local k = Blend(toward)
	if k <= 0 then
		return "0"
	end
	-- (Each side by its own size, a mount's differ: crossing over in a swap,
	-- the side the offset's on now, so it passes 0 with no jump.)
	local s = SideFactor()
	return ("%.2f"):format(SpotYards(s < 0 and "left" or "right") * k * s)
end

-- Glides (the offset, and quiet ones: the talk and target turns' strengths)
-- are logged as one line once they settle, from where to where over how long,
-- not a line a frame (user, 2026-11-16: they filled 5,000-line logs). Settled
-- = no step for GLIDE_QUIET seconds; any other Shoulder Cam CVar line, and
-- the log being saved, write the open ones first so the order stays right.
local GLIDE_QUIET = 0.3
local glides, glideTicker = {}, nil
local function FlushGlides(all)
	local now, open = GetTime(), false
	for cvar, g in pairs(glides) do
		if all or now - g.last >= GLIDE_QUIET then
			glides[cvar] = nil
			ns.Log("cvar", ("Shoulder Cam: %s %s -> %s over %.2f s (%d steps)"):format(
				cvar, g.from, g.to, g.last - g.start, g.steps))
		else
			open = true
		end
	end
	if not open and glideTicker then
		glideTicker:Cancel()
		glideTicker = nil
	end
end
local function GlideStep(cvar, from, to)
	local now = GetTime()
	local g = glides[cvar]
	if not g then
		g = { from = from, start = now, steps = 0 }
		glides[cvar] = g
	end
	g.to, g.last, g.steps = to, now, g.steps + 1
	if not glideTicker then
		glideTicker = C_Timer.NewTicker(0.1, function() FlushGlides() end)
	end
end
do -- (a glide still going as you log out or /reload)
	local saver = CreateFrame("Frame")
	saver:RegisterEvent("PLAYER_LOGOUT")
	saver:SetScript("OnEvent", function() FlushGlides(true) end)
end

local function Write(yours, cvar, value, quiet)
	local now = cvar == OFFSET_CVAR and OffsetSetting() or GetCVar(cvar)
	-- (The offset: read afresh after a write; drive.written, as the game
	-- reads it back, for the driver resting to tell a change from outside.)
	if cvar == OFFSET_CVAR then drive.offsetNow, drive.written = nil, now end
	if now ~= nil and not Same(now, value) then
		if yours[cvar] == nil then
			yours[cvar] = now
		end
		if quiet or cvar == "test_cameraOverShoulder" then
			GlideStep(cvar, now, value)
		else
			FlushGlides(true)
			ns.Log("cvar", ("Shoulder Cam: %s %s -> %s"):format(cvar, now, value))
		end
		if ns.NoteOwnCameraWrite then ns.NoteOwnCameraWrite(cvar, value) end
		SetCVar(cvar, value)
		if cvar == OFFSET_CVAR then drive.written = GetCVar(cvar) end
	end
end

-- Vertical offset's tilt's pad (ns.ApplyShoulderCam each POLL, and
-- drive.tilt.Step each awake frame in between): for k (how far in, 0 to 1,
-- drive.tilt.Share smoothed) at this zoom; k 0 is the pad that sits you
-- where the tilt off would (drive.tilt.OffPad). (wrote: the words last
-- written, so a frame that changes nothing reads no CVar; forgotten each
-- POLL, which reads it back, so a write from outside is caught.)
function drive.tilt.WritePad(yours, height, k)
	local tilt = drive.tilt
	local pad = tilt.Pad(height, k, Zoom())
	if pad ~= tilt.wrote then
		tilt.wrote = pad
		Write(yours, "test_cameraDynamicPitchBaseFovPad", pad, k < 1)
	end
end
-- Each awake frame between the POLLs while the tilt eases in or out (k under
-- 1, over 0): the pad for this frame's share and zoom, as the offset is.
-- Written only each POLL, each write a glide of the game's ran 0.2 s apart
-- against our cameras' zoom moving you the other way: a sawtooth on their
-- way back (the sim's camall, 2026-12-10: the idle camera's 43 reversals).
-- (Cost: a few compares and a table look a frame while it eases; a
-- GetCVar + SetCVar only for a new thousandth; no garbage.)
function drive.tilt.Step(yours)
	local tilt = drive.tilt
	-- (While the tilt's ours and not all the way in: from k 0 too, as the
	-- Shoulder Cam turns on (the POLL saw the share at 0, and the sim's turn-on
	-- held the pad 0.2 s then dropped it 0.065 in one write). k kept each frame,
	-- so it stops at 1. Cost: a Share and a compare a frame while it eases.)
	if not (tilt.ours and (tilt.k or 0) < 1) then return end
	local k = tilt.Share(blend, paused and tilt.Cuts(paused))
	k = k * k * (3 - 2 * k)
	tilt.k = k
	if k > 0 then tilt.WritePad(yours, tilt.height, k) end
end

local UpdateFollow -- (below: the frames that follow you)

local function QuietWarning() ns.QuietCameraWarning("Shoulder Cam") end

-- (Tools/shoulder-sim: a new session, as a reload starts this file again.)
function ns.ResetShoulderSession() ns.cameraWarningQuiet = nil end

-- Our notice, once: Accept and it starts; Cancel turns it off.
local asking
-- (asking: true for the Shoulder Cam's, "turning" for Turning's on its own, 2026-12-22: Cancel there turns
-- the Turning tab off, not the Shoulder Cam, which it never asked for.)
local function Answered(yes)
	local turning = asking == "turning"
	asking = nil
	if yes then
		ns.db.shoulderCamNoticed = true
	elseif turning then
		ns.db[TURNING_TAB_KEY] = false
	else
		ns.db.shoulderCam = false
	end
	ns.ApplyShoulderCam()
	-- (Head Sway waits on the notice: accepted, it owes a reload now.)
	if ns.CheckHeadSwayReload then ns.CheckHeadSwayReload() end
	if ns.RefreshOptions then ns.RefreshOptions() end
end
-- The question answered yes without it: the welcome window's Shoulder Cam
-- card and its See it first test say why on themselves (Welcome.lua).
function ns.ShoulderCamAgree()
	if ns.db then ns.db.shoulderCamNoticed = true end
	-- (Head Sway waits on the notice: accepted, it owes a reload now.)
	if ns.CheckHeadSwayReload then ns.CheckHeadSwayReload() end
	if asking then
		if ns.HidePopup then
			ns.HidePopup("CINEMATIC_SHOULDER_NOTICE")
			ns.HidePopup("CINEMATIC_TURNING_NOTICE")
		end
		asking = nil
		-- (Held back for the question: on now.)
		ns.ApplyShoulderCam()
	end
end
local function AskNotice(turning)
	if asking then return end
	asking = turning and "turning" or true
	if turning then
		-- (Turning on its own: the same experimental settings, the focus ones.)
		if not StaticPopupDialogs.CINEMATIC_TURNING_NOTICE then
			StaticPopupDialogs.CINEMATIC_TURNING_NOTICE = {
				text = L["Turning uses some of Blizzard's experimental camera settings. The game would " ..
					"warn about them every time you log in, so Cinematic keeps that warning away while " ..
					"Turning is on. If the camera ever acts up, turn Turning off and your own camera " ..
					"settings come back."],
				button1 = ACCEPT or L["Accept"], button2 = CANCEL or L["Cancel"],
				OnAccept = function() Answered(true) end,
				OnCancel = function() Answered(false) end,
				timeout = 0, whileDead = true, hideOnEscape = false,
			}
		end
		ns.ShowPopup("CINEMATIC_TURNING_NOTICE")
		return
	end
	if not StaticPopupDialogs.CINEMATIC_SHOULDER_NOTICE then
		StaticPopupDialogs.CINEMATIC_SHOULDER_NOTICE = {
			text = L["The Shoulder Cam uses one of Blizzard's experimental camera settings. The game would " ..
				"warn about it every time you log in, so Cinematic keeps that warning away while the Shoulder " ..
				"Cam is on. If the camera ever acts up, turn the Shoulder Cam off and your own camera " ..
				"settings come back."],
			button1 = ACCEPT or L["Accept"], button2 = CANCEL or L["Cancel"],
			OnAccept = function() Answered(true) end,
			OnCancel = function() Answered(false) end,
			timeout = 0, whileDead = true, hideOnEscape = false,
		}
	end
	ns.ShowPopup("CINEMATIC_SHOULDER_NOTICE")
end

-- Turn to who you talk to (shoulderCamTalkTurn). The game's own interact
-- focus (test_cameraTargetFocusInteract...) turns the camera to whoever you
-- talk to, but in about 0.2 s, a snap, and nothing sets its speed (the "talk"
-- map run, 2026-11-11, Tools/shoulder-test-plan.md). Its strengths are a
-- straight share of the turn, and it follows them while the window's open
-- (the "ramp" run): so the focus stays on with them at 0, and as a window
-- opens they're stepped up to the game's own (talk.yaw, talk.pitch) over
-- shoulderCamTalkIn seconds, eased (back down: shoulderCamTalkOut). While one of Cinematic's cameras holds
-- the view (the quest or chat camera) they're held where they are, and glide
-- back as the window closes (stepped down under it till 2026-11-16, so the
-- close had nothing left to turn back: user). The way back as the window closes is
-- the game's 0.2 s, a snap: closed, the focus has no one to turn to, and
-- nothing turns the camera beforehand (the "back" run, 2026-11-12: camera
-- follow didn't move it), so the close is held while they glide back down
-- (ns.ShoulderTalkClose). (A time on them before gliding back with the window
-- still open, shoulderCamTalkHold, removed 2026-11-16: user.) A new
-- window (the quest's text after the gossip) turns to them again. They go
-- back to 0 talk.grace after the last window closes (from gossip to a quest's
-- text, one window closes before the next opens). Its own Show in row off
-- (shoulder:cam) turns it off too; mounted, indoors and the rest don't.
local talk = {
	enable = "test_cameraTargetFocusInteractEnable",
	yawCVar = "test_cameraTargetFocusInteractStrengthYaw",
	pitchCVar = "test_cameraTargetFocusInteractStrengthPitch",
	yaw = 1, pitch = 0.75, -- (the game's defaults)
	grace = 0.6,
	open = { "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW",
		"TRAINER_SHOW", "BANKFRAME_OPENED", "TAXIMAP_OPENED", "AUCTION_HOUSE_SHOW", "MAIL_SHOW",
		"GUILDBANKFRAME_OPENED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" },
	close = { "GOSSIP_CLOSED", "QUEST_FINISHED", "MERCHANT_CLOSED", "TRAINER_CLOSED", "BANKFRAME_CLOSED",
		"TAXIMAP_CLOSED", "AUCTION_HOUSE_CLOSED", "MAIL_CLOSED", "GUILDBANKFRAME_CLOSED",
		"PLAYER_INTERACTION_MANAGER_FRAME_HIDE" },
	on = false, closedAt = nil, share = 0, -- (a window open; when the last closed; how far the turn is, 0-1)
	back = false, fullAt = nil, -- (gliding back now; when the turn got all the way there)
	-- A held close waits this long before the glide back starts: going from
	-- one window to the next (a quest greeting to its text, Accept to the next
	-- quest), the panel's close comes first and the next window ~0.1-0.3 s
	-- after. Gliding back at once turned out and in again each time (user,
	-- 2026-11-14: "when you accept 2 quests it snaps out and in").
	swapWait = 0.4, backAt = nil, -- (when a held close's glide back starts)
	-- Accept and Complete end the talk on the game's side (QUEST_FINISHED),
	-- and the game's focus snaps back then, the next quest's window snapping
	-- it in again 0.25 s on (the log and the user, 2026-11-14). A drift back
	-- while you read (8 s) didn't help: Accept came 0.45-0.8 s in, the turn
	-- still 0.8-0.9 there. So those calls are held too (ns.ShoulderTalkClose with
	-- quick: the glide back at once, no swapWait), then they go. Over
	-- NPC turn back takes, as every close (user, 2026-11-16: "when i close the
	-- window i expect it to turn back over 3 seconds"); quickTime (0.5 s)
	-- till then. quickTime's only for walking off now.
	quickTime = 0.5, quick = false, -- (quick: a held Accept, Complete or Decline)
}

-- Seconds the turn toward them takes (shoulderCamTalkIn), and the glide back
-- (shoulderCamTalkOut), each its own slider since 2026-11-14.
local function TalkInTime() return math.max(0.1, ns.db.shoulderCamTalkIn or 3) end
local function TalkOutTime() return math.max(0.1, ns.db.shoulderCamTalkOut or 3) end

-- Turn to NPCs' Show in row (user, 2026-11-16: "turning inside can be a bit
-- much"): where it turns, not indoors or in fights to start with. Read 4 times a second,
-- as Turn to enemy's (rules aren't cheap). Its Always: shoulderCamTalkTurnAlways.
ns.SHOULDER_TALK_ROW = "shoulder:talkturn"
ns.CINE_SHOW_SETTING[ns.SHOULDER_TALK_ROW] = "shoulderCamTalkTurnAlways"
ns.RULE_DEFAULTS[ns.SHOULDER_TALK_ROW] = "not indoors and not combat"
for _, list in ipairs({ "combatShow", "worldShow", "cityShow", "bgShow", "instanceShow", "groupShow" }) do
	ns.LIST_DEFAULTS[list][ns.SHOULDER_TALK_ROW] = true
end
local talkRead = { at = -1, on = true }
local function TalkHere()
	local now = GetTime()
	if now - talkRead.at >= 0.25 then
		talkRead.at = now
		local ok, on = pcall(ns.RowOnNow, ns.SHOULDER_TALK_ROW, ns.db.shoulderCamTalkTurnAlways, true)
		talkRead.on = not ok or on and true or false
	end
	return talkRead.on
end

local function TalkOn()
	-- (Turning's own: not the Shoulder Cam's switch or its Show in pause, 2026-12-22.)
	return TurnAllowed() and ns.db.shoulderCamTalkTurn and TalkHere()
end
-- (MultiQuestFix.lua: its cover over the game's Accept only while this is on.)
function ns.ShoulderTalkOn() return TalkOn() and true or false end

-- Who the window's with, only a living creature: a mailbox, a wanted poster,
-- a chest (their GUIDs say GameObject, or there's no "npc" at all) and the
-- dead are left alone. (Read as plain values where it can be: anything secret
-- or unreadable counts as a creature, as before.)
local function TalkingToLiving()
	local okExists, exists = pcall(UnitExists, "npc")
	if okExists and not exists and not (issecretvalue and issecretvalue(exists)) then return false, "no one" end
	local okGuid, guid = pcall(function()
		local g = UnitGUID("npc")
		return type(g) == "string" and g:match("^(%a+)") or nil
	end)
	if okGuid and guid and guid ~= "Creature" and guid ~= "Vehicle" and guid ~= "Pet" then
		return false, guid
	end
	local okDead, dead = pcall(UnitIsDeadOrGhost, "npc")
	if okDead and ns.Flag(dead) then return false, "dead" end
	return true
end

-- The turns' strength along its eased curve, every frame's own (at 3
-- decimals, Write skips a value already there): ~180 writes a setting over a
-- 3 s turn, ~0.47 ms each (q0b21), only while a turn eases in or out.
-- NOT in steps: a strength is WHERE the view is, not how fast it gets there.
-- The game's focus follows it ~0.1-0.2 s behind (the "ramp" map run,
-- 2026-11-11, Tools/shoulder-test-plan.md), so each step was its own 0.2 s
-- snap. 20 steps (v2.1.45-v2.1.48, /perf 2026-12-06) made both turns
-- stutter: a player's report 2026-12-09, gone on rolling back to v2.1.41.
-- Fewer writes would need a test that shows the turn still glides.
-- (On ns, not a local: this file's at the 200 locals cap.)
function ns.ShoulderTurnStrength(share)
	return share * share * (3 - 2 * share)
end

local function SetTalkShare(yours, share)
	local k = ns.ShoulderTurnStrength(share)
	Write(yours, talk.yawCVar, ("%.3f"):format(k * talk.yaw), true)
	Write(yours, talk.pitchCVar, ("%.3f"):format(k * talk.pitch), true)
end

-- Yours back for these (the rest of the Shoulder Cam staying on).
local function GiveBack(yours, ...)
	for i = 1, select("#", ...) do
		local cvar = select(i, ...)
		if yours[cvar] ~= nil then
			if not Same(GetCVar(cvar), yours[cvar]) then
				FlushGlides(true)
				ns.Log("cvar", ("Shoulder Cam: %s back to %s"):format(cvar, yours[cvar]))
				SetCVar(cvar, yours[cvar])
			end
			yours[cvar] = nil
		end
	end
end
-- Vertical offset's tilt all the way out (ns.ApplyShoulderCam): the tilt
-- given back. Paused (one of our cameras, a flight path...), the pad stays
-- ours, kept at the pad that sits you where the tilt off would at this zoom
-- (k 0), so the way back eases from there, not from yours: written in the
-- frame the tilt comes back on, the pad may glide from the one before (rule
-- forever.dynamicpitch.write-glide), and from yours (0.4) the Shoulder Cam
-- sim dips you 40-76 px and back as our cameras' way back starts, and 6-11
-- px as the way out ends (yours given back under the tilt's glide off),
-- 2026-12-10. NOT KNOWN whether the game glides it so; nor whether the pad
-- moves you with the tilt off (the camera step's pitch probe asks both).
-- Yours both back when not paused (0%, the Shoulder Cam off: as before), or
-- when the tilt's on with it given back (yours had it on: your pad shows).
-- (Cost: each POLL while paused all the way out, a table look and a
-- GetCVar; a SetCVar for a new thousandth as the zoom moves.)
function drive.tilt.GiveBack(yours, height)
	GiveBack(yours, "test_cameraDynamicPitch")
	if paused and height ~= 0 and GetCVar("test_cameraDynamicPitch") == "0" then
		drive.tilt.WritePad(yours, height, 0)
	else
		GiveBack(yours, "test_cameraDynamicPitchBaseFovPad")
	end
end

-- Forever's gamepad UI and Keep Character Centered (rule
-- forever.gamepad.keeps-centered, run q223d 2026-12-10): the game's own UI
-- puts a TEMP value 1 on it (Blizzard_Gamepad/Core.lua SetupCVarsForInputMode,
-- at each load in gamepad mode and each switch into it), so a SetCVar 0 goes
-- under it and never shows. Ours, a temp 0, goes over it: nothing stored, so
-- your own value's untouched, and the game's RemoveTempCVar on leaving
-- gamepad mode clears ours too. Off: the game's temp 1 back.
-- Hold(true) says whether it's the gamepad UI's (no SetCVar then: under the
-- temp it'd only change your stored value). Refused once (a game that won't
-- take an addon's temp): not tried again this session, logged once.
-- Cost: a GetCVar per ApplyShoulderCam, a SetTempCVar only when the game set
-- its 1 again. (On drive: the file's at Lua's 200 locals.)
drive.pad = { held = false, CVAR = "CameraKeepCharacterCentered" }
function drive.pad.PadUI()
	local style, kinds = _G.C_InputInterfaceStyle, _G.Enum and _G.Enum.InputDeviceInterfaceType
	if ns.isRetail or not (style and kinds and C_CVar.SetTempCVar) then return false end
	local ok, now = pcall(style.GetCurrentStyle)
	return ok and now == kinds.Gamepad
end
function drive.pad.Hold(on)
	local pad = drive.pad
	if on and pad.PadUI() then
		if not pad.refused and not (pad.held and GetCVar(pad.CVAR) == "0") then
			local ok, err = pcall(C_CVar.SetTempCVar, pad.CVAR, "0")
			ns.Log("cvar", ok and "Shoulder Cam: the gamepad UI's centering held off (our temp 0 over the game's)"
				or ("Shoulder Cam: the gamepad UI's centering refused: " .. tostring(err)))
			pad.held, pad.refused = ok, not ok
			-- (Refused: the game's centering stays on in the gamepad UI and the offset does
			-- nothing there. Said once, as the old gamepad pause did. Checkup 2026-12-10.)
			if not ok then
				ns.Print(L["Shoulder Cam can't move the camera in the gamepad UI here: the game keeps your character centered."])
			end
		end
		return true
	end
	if pad.held then
		pad.held = false
		-- (Gamepad UI still on: the game's own temp 1 back. Off: the game's
		-- RemoveTempCVar took ours already.)
		if pad.PadUI() then pcall(C_CVar.SetTempCVar, pad.CVAR, "1") end
		ns.Log("cvar", "Shoulder Cam: the gamepad UI's centering given back to the game")
	end
	return false
end
ns.ShoulderPadHeld = function() return drive.pad.held end

-- Closing slowly. Closing the panel before the glide back's done still
-- snapped the rest (user, 2026-11-12: "it glides back in .5 seconds"; the
-- game's 0.2 s). So the call that ends the conversation is held back: the
-- conversation stays open while the turn glides back at its own pace, then
-- the held call goes. Walking off ends it on the game's side: that still
-- snaps. A new window meanwhile (another NPC, the vendor after the gossip)
-- drops the held calls (the game's moved on to it; ending it would close the
-- new one). Never in a fight; a timer ends it if the glide can't finish.
-- Each is logged ("shoulder").
-- Only through Cinematic's own quest bubble (QuestTalk.lua calls
-- ns.ShoulderTalkClose for its Goodbye, Accept and Complete). Till
-- 2026-11-14 the game's own CloseGossip, CloseQuest, AcceptQuest and
-- GetQuestReward were replaced to hold them from the game's windows too,
-- which taints every bit of the game's code that calls them (the user
-- chose this over it). The game's windows close at once and snap back.
-- Every NPC window since 2026-11-16 (user: no snap anywhere): held open
-- unseen it'd still take a click (an item sold or banked, a spell bought),
-- so gameEsc.Guard covers it and keeps your bags closed till it goes.
local closing = {
	held = {}, since = nil,
	-- (Which hold a safety timer's for: an old one, its calls dropped as the
	-- next window opened, ended a later hold 0.36 s in, a snap (the log,
	-- 2026-11-14).)
	token = 0,
}

local function CloseNow(why)
	local held = closing.held
	if #held == 0 then return end
	closing.held = {}
	ns.Log("shoulder", ("talk close: ending the conversation now (%s, turn at %.2f, %.2f s held)"):format(why,
		talk.share, GetTime() - (closing.since or GetTime())))
	closing.passing = true
	for _, call in ipairs(held) do
		local ok, err = pcall(call.fn, unpack(call.args, 1, call.n))
		if not ok then ns.Log("shoulder", ("talk close: %s failed: %s"):format(call.label, tostring(err))) end
	end
	closing.passing = nil
end

-- (A talk's end held now, for the camera's glide back: QuestTalk.lua fades
-- its bubble out at once then.)
function ns.ShoulderTalkHeld() return #closing.held > 0 end

-- The quest bubble's end of a talk (QuestTalk.lua): fn(...) now, or held
-- while the turn glides back. label: what it is, for the log; quick: Accept
-- or Complete, the quick glide back.
function ns.ShoulderTalkClose(label, fn, quick, ...)
	if type(fn) ~= "function" then return end
	if closing.passing or ns.shoulderTestHold or not (TalkOn() and talk.on and talk.share > 0.02)
		or InCombatLockdown() then
		return fn(...)
	end
	local held = closing.held
	-- (Accept clicked twice while held: once is enough.)
	for _, call in ipairs(held) do
		if call.label == label then return end
	end
	held[#held + 1] = { fn = fn, args = { ... }, n = select("#", ...), label = label }
	-- (Accept or Complete: the quick glide back, at once.)
	if quick then talk.quick, talk.back, talk.backAt = true, true, nil end
	if #held == 1 then
		closing.since = GetTime()
		if not quick then talk.backAt = GetTime() + talk.swapWait end
		closing.token = closing.token + 1
		local token = closing.token
		ns.Log("shoulder", ("talk close: %s held while the camera glides back (turn at %.2f)"):format(
			label, talk.share))
		local wait = (quick and 0 or talk.swapWait) + TalkOutTime() + 1
		C_Timer.After(wait, function()
			if closing.token == token then CloseNow("timer") end
		end)
	else
		ns.Log("shoulder", ("talk close: %s held too"):format(label))
	end
end

-- Escape in the game's own NPC windows (2026-11-15, no Quest Vision
-- needed): bound to a secure button while one's open and the talk turn is
-- on. Its /cleartarget clears your target (shoulderCamEscTarget; the game's
-- Escape would close the window first), and its PostClick closes the window
-- through the slow glide back (ns.ShoulderTalkClose), fading it out
-- meanwhile. The game's close is only called, never replaced (what tainted,
-- till 2026-11-14). With Cinematic's own dialogue up, Escape's left to it.
-- Every NPC window since 2026-11-16 (user: no snap anywhere), gossip and
-- quest text before (then a vendor too). A held window is kept from clicks
-- (gameEsc.Guard: a cover over it, your bags closed and kept closed), so
-- nothing's bought, sold, banked, sent or flown to while it fades. The
-- game's X, Goodbye, Decline and Complete Quest buttons have covers of ours over them
-- (gameEsc.Covers) that do the same, as MultiQuestFix.lua's over Accept.
-- The frame's name, the game's close call's name (for the log, and the
-- call) and the namespace the client may keep it in. Each call is looked up
-- where the client has it: its namespace first, else the old global. (WoW
-- Forever's bank and stables have only C_Bank.CloseBankFrame and
-- C_StableInfo.ClosePetStables: the global CloseBankFrame called here was
-- nil, a player's error at the bank, 2026-12-07. Known error
-- shoulder-talk-close-global-gone.) A window whose close the client has
-- neither way is left to the game's own Escape.
local GAME_TALK = {
	{ "GossipFrame", "CloseGossip", "C_GossipInfo" },
	{ "QuestFrame", "CloseQuest" },
	{ "MerchantFrame", "CloseMerchant" },
	{ "ClassTrainerFrame", "CloseTrainer" },
	{ "BankFrame", "CloseBankFrame", "C_Bank" },
	{ "GuildBankFrame", "CloseGuildBankFrame" },
	{ "TaxiFrame", "CloseTaxiMap" },
	{ "FlightMapFrame", "CloseTaxiMap" },
	{ "MailFrame", "CloseMail" },
	{ "AuctionHouseFrame", "CloseAuctionHouse", "C_AuctionHouse" },
	{ "AuctionFrame", "CloseAuctionHouse", "C_AuctionHouse" },
	{ "PetStableFrame", "ClosePetStables", "C_StableInfo" },
	{ "StableFrame", "ClosePetStables", "C_StableInfo" },
}
-- An entry's close call as the client has it, or nil. (No memory made: a
-- few lookups, from the poller each frame while a window's open.)
function GAME_TALK.Call(entry) -- (a field, not a local: this file is at Lua's 200 locals)
	local space = entry[3] and _G[entry[3]]
	local call = type(space) == "table" and space[entry[2]] or nil
	if type(call) ~= "function" then call = _G[entry[2]] end
	if type(call) == "function" then return call end
end
ns.ShoulderGameTalkCall = function(frameName) -- (Tools/offline/shouldertalkclose.lua)
	for _, entry in ipairs(GAME_TALK) do
		if entry[1] == frameName then return GAME_TALK.Call(entry) end
	end
end
local gameEsc = CreateFrame("Button", "CinematicShoulderEscapeButton", UIParent, "SecureActionButtonTemplate")
gameEsc:SetAttribute("type", "macro")
gameEsc:SetAttribute("macrotext", "")
gameEsc:RegisterEvent("PLAYER_LOGIN")
gameEsc:RegisterEvent("PLAYER_REGEN_ENABLED")
-- (Right-clicking them again while the close is held: the talk goes on,
-- ns.ShoulderTalkKeep. The window's still open, faded out, so the game
-- opens nothing new, and the close came after: user, 2026-11-15.)
pcall(gameEsc.RegisterEvent, gameEsc, "GLOBAL_MOUSE_UP")
ns.TimedSetScript("Camera/ShoulderCam.lua", gameEsc, "OnEvent", function(self, event, button)
	if event == "PLAYER_LOGIN" then
		-- (On key down or up as the game's action buttons are, not both: it'd go twice.)
		self:RegisterForClicks(GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
	elseif event == "PLAYER_REGEN_ENABLED" then
		-- (Out of a fight: a binding the fight kept, with the poller stopped
		-- (the Shoulder Cam turned off in it), given back now.)
		if self.Sync then self.Sync() end
	elseif button == "RightButton" and #closing.held > 0 then
		local ok, again = pcall(function()
			return UnitExists("mouseover") and UnitIsUnit("mouseover", "npc")
		end)
		if ok and ns.Flag(again) and ns.ShoulderTalkKeep then ns.ShoulderTalkKeep("right-clicked them again") end
	end
end)
gameEsc.bound = false
-- The open NPC window: its frame, name, close call's label and the call.
local function GameTalkWindow()
	for _, entry in ipairs(GAME_TALK) do
		local frame = _G[entry[1]]
		if frame and ns.Flag(frame:IsShown()) then
			local call = GAME_TALK.Call(entry)
			if call then return frame, entry[1], entry[2], call end
			if gameEsc.noCall ~= entry[1] then
				gameEsc.noCall = entry[1]
				ns.Log("shoulder", ("escape: the game's %s has no %s on this client, left to the game"):format(
					entry[1], entry[2]))
			end
		end
	end
end
-- Your bags closed while a close is held, and closed again if one opens
-- before it goes (a bag key). (Post-hooks only: nothing of the game's replaced.)
function gameEsc.HoldBags()
	gameEsc.bagsHeld = true
	if CloseAllBags then pcall(CloseAllBags) end
	if gameEsc.bagHooks then return end
	gameEsc.bagHooks = true
	local function Shut()
		if not gameEsc.bagsHeld then return end
		if #closing.held == 0 then
			gameEsc.bagsHeld = nil
			return
		end
		ns.Log("shoulder", "talk close: a bag opened while the close is held, closed again")
		if CloseAllBags then pcall(CloseAllBags) end
	end
	for _, name in ipairs({ "OpenAllBags", "ToggleAllBags", "OpenBag", "ToggleBag", "ToggleBackpack", "OpenBackpack" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, Shut) end
	end
end
-- A cover over the held (faded) window that takes its clicks, gone once
-- nothing's held. (Ours, over it: nothing of the game's window is changed.)
local guard = CreateFrame("Frame", "CinematicShoulderTalkGuard", UIParent)
guard:EnableMouse(true)
pcall(guard.EnableMouseWheel, guard, true)
guard:SetFrameStrata("FULLSCREEN")
guard:Hide()
guard:SetScript("OnUpdate", function(self)
	if #closing.held == 0 or not (self.window and self.window:IsVisible()) then
		self:Hide()
		self.window = nil
	end
end)
function gameEsc.Guard(frame)
	guard:ClearAllPoints()
	guard:SetAllPoints(frame)
	guard.window = frame
	guard:Show()
	gameEsc.HoldBags()
end
-- The window faded out over gameEsc.fadeTime while the camera glides back;
-- its alpha back as it hides. (Our own steps: the game's UIFrameFade on its
-- frames can spread taint.)
gameEsc.fadeTime = 0.2
local function FadeGameWindow(frame)
	if not frame.cinematicEscHooked then
		frame.cinematicEscHooked = true
		frame:HookScript("OnHide", function(self)
			gameEsc.fading = nil
			self:SetAlpha(1)
		end)
	end
	gameEsc.fading = frame
	ns.SetOnUpdate(gameEsc, function(_, elapsed)
		local fading = gameEsc.fading
		if not fading then
			ns.SetOnUpdate(gameEsc, nil)
			return
		end
		local alpha = math.max(0, (fading:GetAlpha() or 1) - elapsed / gameEsc.fadeTime)
		fading:SetAlpha(alpha)
		if alpha <= 0 then ns.SetOnUpdate(gameEsc, nil) end
	end)
end
-- A close through the glide back: held (ns.ShoulderTalkClose), the window
-- faded and kept from clicks; or at once if nothing holds it (no turn, a fight).
function gameEsc.HeldClose(frame, label, close, quick)
	ns.ShoulderTalkClose(label, close, quick)
	if #closing.held > 0 then
		FadeGameWindow(frame)
		gameEsc.Guard(frame)
	end
end
-- (A popup up over it, "Sell this?" and the like: Escape's the game's, for the popup.)
function gameEsc.PopupUp()
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup and ns.Flag(popup:IsShown()) then return true end
	end
	return false
end
-- (MultiQuestFix.lua: the game's Accept held for the glide back, its window
-- faded and guarded the same way.)
ns.ShoulderFadeGameWindow = function(frame)
	FadeGameWindow(frame)
	if #closing.held > 0 then gameEsc.Guard(frame) end
end
gameEsc:SetScript("PostClick", function()
	local frame, name, label, close = GameTalkWindow()
	if not frame then return end
	ns.Log("shoulder", ("escape: the game's %s, closing after the glide back"):format(name))
	gameEsc.HeldClose(frame, label, close)
end)

-- Covers over the game's own close buttons (X, Goodbye, Decline): plain
-- buttons of ours on top that close through the glide back. The game's button
-- under it is lit and pressed as ours is, so it looks the same. Each found by
-- its name on either client; the ones found are logged as the window opens.
-- { path from _G (dots for keys), the call's label, the call, quick } (no
-- call: the window's own close).
local COVER_BUTTONS = {
	all = { ".CloseButton", "CloseButton", ".BorderFrame.CloseButton" },
	GossipFrame = { { "GossipFrame.GreetingPanel.GoodbyeButton" }, { "GossipFrameGreetingGoodbyeButton" } },
	QuestFrame = { { "QuestFrameGoodbyeButton" }, { "QuestFrameGreetingGoodbyeButton" }, { "QuestFrameCancelButton" },
		-- (Decline: its glide back at once, as Accept's.)
		{ "QuestFrameDeclineButton", "DeclineQuest", function() DeclineQuest() end, true },
		-- (Complete Quest: the reward taken through the glide back, as the
		-- quest bubble's Complete is; it snapped till 2026-11-16, user. Only
		-- when the game's own click would take it straight away: a reward
		-- still to pick, or gold the quest costs (the game asks first), leaves
		-- the game's button uncovered.)
		{ "QuestFrameCompleteQuestButton", "GetQuestReward", function()
			GetQuestReward(gameEsc.RewardChoice())
		end, true, function() return gameEsc.RewardReady() end } },
	ClassTrainerFrame = { { "ClassTrainerCancelButton" } },
	TaxiFrame = { { "TaxiCloseButton" } },
	MailFrame = { { "InboxCloseButton" } },
}
local function Resolve(path)
	local node = _G
	for key in path:gmatch("[^%.]+") do
		if type(node) ~= "table" then return nil end
		node = node[key]
	end
	if type(node) ~= "table" or not node.IsObjectType then return nil end
	local ok, button = pcall(node.IsObjectType, node, "Button")
	return ok and button and node or nil
end
gameEsc.covers = {} -- [the game's button] = our cover
gameEsc.coveredFor = nil -- (the window and buttons covers were laid for, logged once)
local function Cover(target, frame, label, close, quick)
	local cover = gameEsc.covers[target]
	if not cover then
		cover = CreateFrame("Button", nil, UIParent)
		cover:RegisterForClicks("LeftButtonUp")
		cover:SetScript("OnEnter", function(self) pcall(self.target.LockHighlight, self.target) end)
		cover:SetScript("OnLeave", function(self)
			pcall(self.target.UnlockHighlight, self.target)
			pcall(self.target.SetButtonState, self.target, "NORMAL")
		end)
		cover:SetScript("OnMouseDown", function(self) pcall(self.target.SetButtonState, self.target, "PUSHED") end)
		cover:SetScript("OnMouseUp", function(self) pcall(self.target.SetButtonState, self.target, "NORMAL") end)
		cover:SetScript("OnClick", function(self)
			pcall(self.target.UnlockHighlight, self.target)
			ns.Log("shoulder", ("talk close: the game's %s, closing after the glide back"):format(self.which))
			gameEsc.HeldClose(self.frame, self.label, self.close, self.quick)
		end)
		-- (Gone with the button: never left over a closed window, taking clicks.)
		ns.TimedSetScript("Camera/ShoulderCam.lua", cover, "OnUpdate", function(self)
			if not self.target:IsVisible() then self:Hide() end
		end)
		cover.target = target
		gameEsc.covers[target] = cover
	end
	-- (Already over it for this window: nothing to do, every frame.)
	if cover:IsShown() and cover.frame == frame and cover.label == (label or cover.label) then return end
	cover.frame, cover.label, cover.close, cover.quick = frame, label, close, quick
	cover.which = target:GetName() or label
	cover:ClearAllPoints()
	cover:SetAllPoints(target)
	cover:SetFrameStrata(target:GetFrameStrata() or "HIGH")
	cover:SetFrameLevel((target:GetFrameLevel() or 1) + 20)
	cover:Show()
end
-- The reward the game's Complete would take: the one picked, or the only one.
function gameEsc.RewardChoice()
	local choice = _G.QuestInfoFrame and tonumber(_G.QuestInfoFrame.itemChoice) or 0
	if choice > 0 then return choice end
	local ok, choices = pcall(GetNumQuestChoices)
	return (ok and choices == 1) and 1 or 0
end
function gameEsc.RewardReady()
	local ok, ready = pcall(function()
		local choices = GetNumQuestChoices() or 0
		if choices > 0 and gameEsc.RewardChoice() == 0 then return false end
		local money = GetQuestMoneyToGet and GetQuestMoneyToGet() or 0
		return not (type(money) == "number" and money > 0)
	end)
	return ok and ready == true
end
function gameEsc.Covers(frame, name, label, close)
	local seen, laid = {}, {}
	local function Try(path, coverLabel, coverClose, quick, when)
		local target = Resolve(path)
		-- (Not now: the game's own button takes the click, our cover off it.)
		if target and when and not when() then
			local cover = gameEsc.covers[target]
			if cover and cover:IsShown() then cover:Hide() end
			return
		end
		if target and not seen[target] and ns.Flag(target:IsVisible()) then
			seen[target] = true
			Cover(target, frame, coverLabel or label, coverClose or close, quick)
			laid[#laid + 1] = path
		end
	end
	for _, suffix in ipairs(COVER_BUTTONS.all) do Try(name .. suffix) end
	for _, entry in ipairs(COVER_BUTTONS[name] or {}) do Try(entry[1], entry[2], entry[3], entry[4], entry[5]) end
	local key = name .. ":" .. table.concat(laid, ",")
	if gameEsc.coveredFor ~= key then
		gameEsc.coveredFor = key
		ns.Log("shoulder", ("covers over the game's %s buttons: %s"):format(name,
			#laid > 0 and table.concat(laid, ", ") or "none found"))
	end
end
function gameEsc.Uncover()
	for _, cover in pairs(gameEsc.covers) do cover:Hide() end
	gameEsc.coveredFor = nil
end

-- The held close called off: the window (faded out) back, the turn back
-- toward them, and the talk goes on as if Escape hadn't been pressed.
function ns.ShoulderTalkKeep(why)
	if #closing.held == 0 then return end
	closing.held = {}
	closing.token = closing.token + 1 -- (its safety timer ends nothing now)
	talk.back, talk.quick, talk.backAt, talk.fullAt = false, false, nil, nil
	local frame = gameEsc.fading
	if frame then
		gameEsc.fading = nil
		frame:SetAlpha(1)
	end
	if ns.QuestTalkKeep then ns.QuestTalkKeep() end
	ns.Log("shoulder", ("talk close: called off (%s), the talk goes on"):format(why))
end

-- (Every frame from the poller, and as the Shoulder Cam's applied: out of fights only.)
local function SyncGameEscape()
	if InCombatLockdown() then return end
	-- want: "talk" (an NPC window: the glide back), or false.
	local want, window, name, label, close = false, nil, nil, nil, nil
	if TalkOn() and talk.on and not (ns.QuestTalkActive and ns.QuestTalkActive()) then
		window, name, label, close = GameTalkWindow()
		if window ~= nil then want = "talk" end
	end
	-- (The game's buttons covered while it's open; a button that shows later,
	-- the next quest panel's Goodbye, covered as it does. Not while held.)
	if want and #closing.held == 0 then
		gameEsc.Covers(window, name, label, close)
	elseif not want and gameEsc.coveredFor then
		gameEsc.Uncover()
	end
	-- (A popup up, "Sell this?" and the like: Escape's the game's, for it.)
	if want and gameEsc.PopupUp() then want = false end
	if want == gameEsc.bound then return end
	gameEsc.bound = want
	if want then
		gameEsc:SetAttribute("macrotext", ns.Setting("shoulderCamEscTarget") and "/cleartarget" or "")
		SetOverrideBindingClick(gameEsc, true, "ESCAPE", gameEsc:GetName())
	else
		ClearOverrideBindings(gameEsc)
	end
	ns.Log("shoulder", want and ("escape: bound for the game's %s"):format(tostring(name))
		or "escape: back to the game's")
end
gameEsc.Sync = SyncGameEscape -- (its PLAYER_REGEN_ENABLED, above)

-- Keep the shoulder when selecting yourself (shoulderCamFakeSelf, off to
-- start with; both clients). With yourself targeted the
-- game centers you and doesn't use the offset at all (selftarget and
-- selfdodge runs, 13 settings tried, none help). So while the Shoulder Cam
-- plays, selecting yourself clears your target instead: your Target Self keys
-- and a left-click on your player frame go to a secure /cleartarget button.
-- With nothing targeted, heals and buffs land on you (auto self-cast: the
-- fakeself run, Thorns, 2026-11-20). The button sits over your player frame,
-- pinned to the screen (hung on it, it'd lock it in fights: protected anchor),
-- opens your menu itself on a right-click, and counts as your frame for a
-- hover (ns.hoverStandIn, Frames.lua). (It let the right-click through to your
-- frame till 2026-11-20: your frame is toplevel, so that click brought it in
-- front of the button, and every left-click after went to it and selected
-- you: "right click the panel and then left click the frame it doesn't work",
-- user. No click reaches your frame now.) Keys and the button
-- change out of fights only: what's set as one starts holds till it ends.
-- Not with Clique (it owns clicks on unit frames): the keys only then.
-- In front of your frame: any click on your frame (toplevel) brings it in
-- front of every frame of its strata, whatever their levels, till a /reload:
-- one with the option off (to select yourself, its menu) left it in front of
-- our button once ticked, and every click selected you ("works only after a
-- reload", user 2026-11-20: mouse on PlayerFrame, our button over it at level
-- 51 to its 1). So ours is toplevel too, brought in front as it's placed, and
-- again whenever the mouse finds your frame through it (FrameInFront).
do
	-- (In pieces round your pet frame where it overlaps yours: one box over
	-- the whole of your frame covered the top half of your pet frame, its name
	-- and health bar, so it couldn't be clicked: "i cant click my pet frame
	-- with this setting on", user 2026-12-01; the petclick run, 120x25 of its
	-- 120x49 under ours. The game's pet frame is over yours there. The first
	-- piece is the one your Target Self keys click; the rest, its copies.)
	local pieces = {}
	for i = 1, 4 do
		local piece = CreateFrame("Button", i == 1 and "CinematicShoulderSelfButton" or ("CinematicShoulderSelfButton" .. i),
			UIParent, "SecureActionButtonTemplate")
		piece:SetAttribute("*type1", "macro")
		piece:SetAttribute("*macrotext1", "/cleartarget")
		piece:SetAttribute("unit", "player")
		piece:SetAttribute("*type2", "togglemenu") -- (your menu, as your frame's right-click)
		piece:Hide()
		pieces[i] = piece
	end
	local fake = pieces[1]
	local function IsPiece(frame)
		for _, piece in ipairs(pieces) do if frame == piece then return true end end
		return false
	end
	-- (Your tooltip on hovering it, where the game puts a unit's, as hovering
	-- your frame shows it: it had none, so with it on your portrait showed no
	-- tooltip (the mousewords run, 2026-11-24: mouseover you, focus this
	-- button, no tooltip). Hooked, not the game's UnitFrame_OnEnter (taint);
	-- only the tooltip, so the secure clicks stay as they were.)
	local function TipOn(self)
		ns.Guard(function()
			local tip = _G.GameTooltip
			if not tip then return end
			if _G.GameTooltip_SetDefaultAnchor then
				_G.GameTooltip_SetDefaultAnchor(tip, self)
			else
				tip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
			end
			tip:SetUnit("player")
			tip:Show()
		end)
	end
	-- (Kept up to date while it stays, as the game's own unit frames do: the
	-- tooltip calls its owner's UpdateTooltip now and then. Only while it's ours.)
	local function TipUpdate(self)
		ns.Guard(function()
			local tip = _G.GameTooltip
			if tip and tip:GetOwner() == self then tip:SetUnit("player") end
		end)
	end
	local function TipAway(self)
		local tip = _G.GameTooltip
		if tip and tip:GetOwner() == self then tip:Hide() end
	end
	for _, piece in ipairs(pieces) do
		piece:HookScript("OnEnter", TipOn)
		piece.UpdateTooltip = TipUpdate
		piece:HookScript("OnLeave", TipAway)
		piece:HookScript("OnHide", TipAway) -- (put away under the mouse: its tooltip with it)
	end
	-- (ns.shoulderSelfHoldFront: /cine debug shoulder selffront holds this
	-- off, to show your frame in front first.)
	local function Front()
		if ns.shoulderSelfHoldFront then return false end
		for _, piece in ipairs(pieces) do
			if piece:IsShown() then
				if not piece:IsToplevel() then piece:SetToplevel(true) end
				piece:Raise()
			end
		end
		return true
	end
	-- Whether the mouse is on your frame (or a part of it) and not on ours:
	-- yours in front of ours. (Not your pet frame, the player frame's child:
	-- the mouse there brought ours in front of it again.)
	local function FrameInFront()
		local focus = ns.MouseFocus and ns.MouseFocus()
		local frame = _G.PlayerFrame
		if not (focus and frame) or IsPiece(focus) then return false end
		for _ = 1, 6 do
			if focus == _G.PetFrame then return false end
			if focus == frame then return true end
			-- (Any frame can be under the mouse: the game's ping listener, over the
			-- whole screen while you ping, refuses our calls. Error, 2026-12-14.)
			if not ns.Reachable(focus) then return false end
			focus = focus.GetParent and focus:GetParent() -- dont-ok: region-refuses-tainted-code (asked just above)
			if not focus then return false end
		end
		return false
	end
	local passThrough = false -- (ns.ShoulderFakeSelfState: none since 2026-11-20, above)
	local state = { want = false, rect = "", keys = "", why = "off" }
	local ownChangeAt = -math.huge
	local IsLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
	local function Wanted()
		local db = ns.db
		if not (db and db.shoulderCamFakeSelf) then return false, "off" end
		if not ShoulderOn() then return false, "Shoulder Cam off" end
		-- ("yourself" can't be ours, but a party frame click still gets there.)
		if paused and paused ~= "yourself" then return false, "paused: " .. tostring(paused) end
		if GetCVar("autoSelfCast") == "0" then return false, "auto self-cast off" end
		return true, "on"
	end
	-- Your player frame's fade entry (Frames.lua's ns.managed), found once.
	local entry
	local function FadeEntry(frame)
		if entry and entry.frame == frame then return entry end
		entry = nil
		for _, each in ipairs(ns.managed or {}) do
			if each.frame == frame then entry = each break end
		end
		return entry
	end
	-- Where your player frame is, as a key ("" for none to cover). Faded in
	-- CineMode it's shrunk and parked off the screen, its spot saved for the
	-- hover (Frames.lua): the button stays on that spot, so it's there as the
	-- frame comes back. Following the frame, it was off the screen till its
	-- next check, and a quick click went to the game's frame: "works
	-- sometimes", user 2026-11-20 (CineMode, mouse on PlayerFrame).
	local function FrameRect()
		local frame = _G.PlayerFrame
		if not (frame and ns.Flag(frame:IsVisible()) and frame:GetLeft()) then return "" end
		if IsLoaded and ns.Flag(IsLoaded("Clique")) then return "" end
		local parked = FadeEntry(frame)
		if parked and (parked.shrunk or parked.parkedFullSize) and parked.savedRect and parked.savedRect[1]
			and parked.savedEffectiveScale then
			local left, bottom, width, height = unpack(parked.savedRect)
			local scale = parked.savedEffectiveScale / UIParent:GetEffectiveScale()
			return ("%.1f %.1f %.1f %.1f %s %d parked"):format(left * scale, bottom * scale, width * scale, height * scale,
				frame:GetFrameStrata(), frame:GetFrameLevel())
		end
		local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local key = ("%.1f %.1f %.1f %.1f %s %d"):format(frame:GetLeft() * scale, frame:GetBottom() * scale,
			frame:GetWidth() * scale, frame:GetHeight() * scale, frame:GetFrameStrata(), frame:GetFrameLevel())
		-- (Your pet frame shown: where it takes clicks, its hit box, left out.)
		local pet = _G.PetFrame
		if pet and ns.Flag(pet:IsVisible()) and pet:GetLeft() then
			local k = pet:GetEffectiveScale() / UIParent:GetEffectiveScale()
			local l, r, t, b = 0, 0, 0, 0
			if pet.GetHitRectInsets then l, r, t, b = pet:GetHitRectInsets() end
			for _, v in ipairs({ l, r, t, b }) do
				if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then l, r, t, b = 0, 0, 0, 0 break end
			end
			key = key .. (" pet %.1f %.1f %.1f %.1f"):format((pet:GetLeft() + l) * k, (pet:GetBottom() + b) * k,
				(pet:GetRight() - r) * k, (pet:GetTop() - t) * k)
		end
		return key
	end
	-- Your frame's box less your pet frame's: up to 4 boxes round it (left,
	-- bottom, right, top in UIParent's units), the whole box with no overlap.
	local function Boxes(rect)
		local left, bottom, width, height = rect:match("^(%S+) (%S+) (%S+) (%S+)")
		left, bottom, width, height = tonumber(left), tonumber(bottom), tonumber(width), tonumber(height)
		local right, top = left + width, bottom + height
		local pl, pb, pr, pt = rect:match(" pet (%S+) (%S+) (%S+) (%S+)")
		pl, pb, pr, pt = tonumber(pl), tonumber(pb), tonumber(pr), tonumber(pt)
		if not pl then return { { left, bottom, right, top } } end
		pl, pr = math.max(pl, left), math.min(pr, right)
		pb, pt = math.max(pb, bottom), math.min(pt, top)
		if pl >= pr or pb >= pt then return { { left, bottom, right, top } } end
		local boxes = {}
		local function Add(l, b, r, t) if r - l >= 1 and t - b >= 1 then boxes[#boxes + 1] = { l, b, r, t } end end
		Add(left, pt, right, top) -- (above it)
		Add(left, bottom, right, pb) -- (under it)
		Add(left, pb, pl, pt) -- (beside it)
		Add(pr, pb, right, pt)
		return boxes
	end
	local function Place(rect)
		local boxes = rect ~= "" and Boxes(rect) or {}
		local frame = _G.PlayerFrame
		for i, piece in ipairs(pieces) do
			local box = boxes[i]
			if box then
				piece:ClearAllPoints()
				piece:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", box[1], box[2])
				piece:SetSize(box[3] - box[1], box[4] - box[2])
				piece:SetFrameStrata(frame:GetFrameStrata())
				piece:SetFrameLevel(frame:GetFrameLevel() + 50)
				piece:SetToplevel(not ns.shoulderSelfHoldFront)
				piece:Show()
				-- (A change: the hover probe asks every frame again, Frames.lua.)
				if ns.hoverStandIn[piece] ~= frame then ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1 end
				ns.hoverStandIn[piece] = frame
			else
				piece:Hide()
				if ns.hoverStandIn[piece] ~= nil then ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1 end
				ns.hoverStandIn[piece] = nil
			end
		end
		if #boxes > 0 then Front() end
	end
	local function Sync()
		if InCombatLockdown() then return end
		local want, why = Wanted()
		if want ~= state.want or state.dirty then
			ownChangeAt = GetTime()
			ClearOverrideBindings(fake)
			local keys = {}
			if want then
				for _, key in ipairs({ GetBindingKey("TARGETSELF") }) do
					if type(key) == "string" then
						SetOverrideBindingClick(fake, true, key, fake:GetName())
						keys[#keys + 1] = key
					end
				end
			end
			state.dirty = nil
			state.keys = table.concat(keys, ", ")
		end
		local rect = want and FrameRect() or ""
		if rect ~= state.rect then
			Place(rect)
			if want and (rect == "") ~= (state.rect == "") then
				ns.Log("shoulder", "selecting yourself: player frame " .. (rect ~= "" and "covered" or "not covered"))
			elseif want and rect ~= "" then
				ns.Log("shoulder", "selecting yourself: button placed again: " .. rect)
			end
			state.rect = rect
		end
		-- (Your frame came in front of ours anyway: ours in front again.)
		if rect ~= "" and fake:IsShown() and FrameInFront() and Front() then
			ns.Log("shoulder", "selecting yourself: your player frame was in front of our button: ours brought in front")
		end
		if want ~= state.want or why ~= state.why then
			ns.Log("shoulder", ("selecting yourself: %s (%s)%s"):format(want and "clears your target" or "the game's",
				why, want and (", keys %s, player frame %s"):format(state.keys ~= "" and state.keys or "none",
					rect ~= "" and "covered" or "not covered") or ""))
			state.want, state.why = want, why
		end
	end
	-- (Targeted anyway with it on: how, for /cine log. "Not working", user
	-- 2026-11-20: targeted with the frame covered and the key ours.)
	local function Rect(frame)
		if not (frame and frame:GetLeft()) then return "none" end
		local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		return ("%.0f,%.0f %.0fx%.0f%s"):format(frame:GetLeft() * scale, frame:GetBottom() * scale,
			frame:GetWidth() * scale, frame:GetHeight() * scale, ns.Flag(frame:IsVisible()) and "" or " hidden")
			.. (" %s %d%s"):format(frame:GetFrameStrata(), frame:GetFrameLevel(),
				frame.IsToplevel and frame:IsToplevel() and " toplevel" or "")
	end
	local function SelfTargeted()
		if not (state.want and UnitExists("target") and ns.Flag(UnitIsUnit("target", "player"))) then return end
		local focus = ns.MouseFocus and ns.MouseFocus()
		local name = ns.FrameName(focus)
		local over = UnitExists("mouseover") and ns.Flag(UnitIsUnit("mouseover", "player"))
		ns.Log("shoulder", ("selecting yourself: you're targeted anyway: mouse on %s, over you %s, our button %s at %s,"
			.. " player frame at %s, keys %s, in combat %s"):format(tostring(name or "the world"), tostring(over),
			fake:IsShown() and "shown" or "hidden", Rect(fake), Rect(_G.PlayerFrame), state.keys ~= "" and state.keys or "none",
			tostring(InCombatLockdown())) .. (" | our mouse %s, clicks %s, motion %s"):format(tostring(fake:IsMouseEnabled()),
			tostring(fake.IsMouseClickEnabled and fake:IsMouseClickEnabled()),
			tostring(fake.IsMouseMotionEnabled and fake:IsMouseMotionEnabled())))
	end
	-- A stand-in target frame of you while selecting yourself cleared your
	-- target: with no target the game shows no target frame ("the target frame
	-- no longer appears", user 2026-11-20). Look only (not clickable: clicks go
	-- to the world), drawn by us from the game's own atlases where the game's
	-- target frame puts them (ns.UnitFrameRecipe, Style/UnitFrameCopy.lua), at
	-- your target frame's spot, its alpha your player frame's. A copy of the
	-- game's own frame can't work: run by an addon its code errors on Forever's
	-- secret health and mana (the standin probe). Bars take secret values, never
	-- compared. No buffs, Esc doesn't close it, the game's look (user's picks).
	-- Up when our button clears your target, down when you target anything,
	-- select yourself again, or the option's not on.
	local stand = { at = "" }
	local TargetAlpha -- (below)
	local Auras -- (below)
	local POWER_ATLAS = { MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", FOCUS = "Focus",
		RUNIC_POWER = "RunicPower", INSANITY = "Insanity", MAELSTROM = "Maelstrom", FURY = "Fury", PAIN = "Pain",
		LUNAR_POWER = "LunarPower" }
	local function AtlasOK(atlas)
		return atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
	end
	local function SetAtlas(texture, atlas)
		if not atlas then return false end
		local ok, done = pcall(texture.SetAtlas, texture, atlas)
		return ok and done ~= false
	end
	-- A part where the recipe has it: false if it has no place. The recipe can
	-- mark a part hidden (retail's target frame has no level circle) or give
	-- one no place (a part read only by its side): hidden here too, or put at
	-- the built-in recipe's place. (Every part was taken to have one: the
	-- stand-in failed to build on retail and its loop was turned off, 2026-11-20.)
	-- Your power bar shows whatever the recipe says: its "hidden" is a target's
	-- with no power.
	local function Placed(e)
		return type(e) == "table" and type(e.x) == "number" and type(e.y) == "number" and type(e.w) == "number"
			and type(e.h) == "number"
	end
	-- (Besides a place: a text by its anchor point {anchor = {point, x, y}}, art
	-- units from the art's top-left, no width; or one whose side alone is known
	-- {onBar}, on the health bar's top edge on that side, as the Unit Frames
	-- preview puts it. The built-in recipe's place is WoW Forever's layout: on
	-- retail it'd put the name on the level, so a part with nothing there stays
	-- where it was. The recipe's own owner, 2026-11-20.)
	local function Spot(f, region, entry, role)
		if type(entry) == "table" and entry.hidden and role ~= "power" and role ~= "powerMask" then
			region:Hide()
			return false
		end
		local anchor = type(entry) == "table" and type(entry.anchor) == "table" and entry.anchor
		if anchor and type(anchor[2]) == "number" and type(anchor[3]) == "number" then
			region:ClearAllPoints()
			region:SetPoint(anchor[1] or "TOPLEFT", f, "TOPLEFT", anchor[2], -anchor[3])
			if region.Show then region:Show() end
			return true
		end
		if type(entry) == "table" and entry.onBar and stand.health then
			local right = entry.justify == "RIGHT"
			region:ClearAllPoints()
			region:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT", stand.health, right and "TOPRIGHT" or "TOPLEFT", 0, 2)
			if region.Show then region:Show() end
			return true
		end
		local base = role and not ns.isRetail and ns.UNIT_FRAME_RECIPES and ns.UNIT_FRAME_RECIPES.TARGET
		local spot = Placed(entry) and entry or (base and Placed(base[role]) and base[role]) or nil
		if not spot then return false end
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", f, "TOPLEFT", spot.x, -spot.y)
		region:SetSize(spot.w, spot.h)
		if region.Show then region:Show() end
		return true
	end
	-- (A bar's fill only once the bar has its texture: masking none errored and
	-- left the stand-in half built, no name or level, the first game run.)
	local function Mask(f, region, entry, owner)
		if not (region and Placed(entry) and entry.atlas) then return end
		local mask = (owner or f):CreateMaskTexture()
		Spot(f, mask, entry)
		if SetAtlas(mask, entry.atlas) then pcall(region.AddMaskTexture, region, mask) end
		return mask
	end
	-- Built once, the first time it's needed (the recipe's read by then); kept
	-- only once it's all built (a half-built one is dropped, made again). Its
	-- parts carry the game's target frame's names (unit, healthbar, manabar,
	-- name, portrait, TargetFrameContainer.FrameTexture and PortraitMask,
	-- TargetFrameContent.TargetFrameContentMain.ReputationColor): Style's unit
	-- frames dress it as your target frame (UnitStyle.lua's TARGET list), so
	-- it wears your theme, as the real one of you would.
	-- (Each part's place in the recipe as a key: a part is put in its place
	-- again only when its key changes. Put back each time it came up, it undid
	-- what a theme had made of it, the level badge (made once, as the frame's
	-- first dressed), the parts probe, 2026-11-20.)
	local SPOT_ROLES = { "art", "reaction", "portrait", "portraitMask", "health", "healthMask", "power", "powerMask",
		"circle", "name", "level" }
	local function SpotKey(e)
		if type(e) ~= "table" then return "-" end
		if e.hidden then return "h" end
		local anchor = type(e.anchor) == "table" and e.anchor or {}
		return ("%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s"):format(tostring(e.x), tostring(e.y), tostring(e.w), tostring(e.h),
			tostring(e.justify), tostring(e.onBar), tostring(e.atlas), tostring(e.size), tostring(anchor[1]),
			tostring(anchor[2]), tostring(anchor[3]))
	end
	-- (The level by the side of the game's box it's justified to, as wide as
	-- its words: in the game's box, 11 wide, "10" read "..."; in a box widened
	-- to 36 the words sat at its edge, so a theme's badge, centering the box
	-- on its ring, put the level beside the ring, the 2026-11-21 run.)
	local function PlaceLevel(f, recipe)
		local level = Placed(recipe.level) and recipe.level
			or (not ns.isRetail and ns.UNIT_FRAME_RECIPES and Placed(ns.UNIT_FRAME_RECIPES.TARGET.level)
				and ns.UNIT_FRAME_RECIPES.TARGET.level)
		if not level then return end
		-- (With a ring, on its middle as the game's: CENTER on its circle, 0.5
		-- down (Camelot TargetFrame.lua). By the box's right side it sat 0.9 to
		-- the right of the ring's middle, the game's dead on: "the level for my
		-- frame is a bit askew", badgespot run 2026-12-01.)
		if stand.circle then
			stand.level:ClearAllPoints()
			stand.level:SetSize(0, 0)
			stand.level:SetPoint("CENTER", stand.circle, "CENTER", 0, -0.5)
			stand.level:SetJustifyH("CENTER")
			return
		end
		local justify = level.justify or "RIGHT"
		local x = justify == "RIGHT" and level.x + level.w or justify == "CENTER" and level.x + level.w / 2 or level.x
		stand.level:ClearAllPoints()
		stand.level:SetSize(0, 0)
		stand.level:SetPoint(justify == "CENTER" and "CENTER" or justify, f, "TOPLEFT", x, -(level.y + level.h / 2))
		stand.level:SetJustifyH(justify)
	end
	local function Build()
		if stand.frame then return stand.frame end
		local recipe = ns.UnitFrameRecipe and ns.UnitFrameRecipe("TARGET")
		if not (recipe and recipe.art and recipe.health and recipe.power) then return nil end
		local f = CreateFrame("Frame", "CinematicShoulderSelfTarget", UIParent)
		-- (A place from the start, moved to your target frame's as it comes up: a
		-- theme dresses it as it's made, and with no place its sides can't be
		-- told, so its level badge went on the portrait's other corner, for
		-- good, the 2026-11-21 run.)
		f:SetPoint("CENTER", UIParent, "CENTER")
		stand.recipe = recipe
		f:SetSize(recipe.art.w, recipe.art.h)
		f:EnableMouse(false)
		f:Hide()
		f.unit = "player"
		local holder = CreateFrame("Frame", nil, f)
		holder:SetAllPoints()
		local art = holder:CreateTexture(nil, "BACKGROUND", nil, 2)
		Spot(f, art, recipe.art, "art")
		SetAtlas(art, recipe.art.atlas)
		holder.FrameTexture = art
		f.TargetFrameContainer = holder
		stand.art, stand.holder = art, holder
		local main = {}
		f.TargetFrameContent = { TargetFrameContentMain = main }
		if recipe.reaction then
			-- (Over the frame art, as the game's strip is (its content over its
			-- container): under it, the art's dark band dulled ours, the
			-- side-by-side run, 2026-11-21.)
			local over = CreateFrame("Frame", nil, f)
			over:SetAllPoints()
			over:SetFrameLevel(holder:GetFrameLevel() + 1)
			stand.reaction = over:CreateTexture(nil, "BACKGROUND", nil, 0)
			Spot(f, stand.reaction, recipe.reaction, "reaction")
			SetAtlas(stand.reaction, recipe.reaction.atlas)
			main.ReputationColor = stand.reaction
		end
		-- (On the holder, as the game's portrait is on its container: a theme's
		-- bridge from the bars runs in under a portrait that isn't the frame's
		-- own, to its middle; on the frame it stopped at its edge, 1 wide, the
		-- parts probe, 2026-11-20. Under the frame art, as the game's.)
		stand.portrait = holder:CreateTexture(nil, "BACKGROUND", nil, 1)
		Spot(f, stand.portrait, recipe.portrait, "portrait")
		holder.PortraitMask = Mask(f, stand.portrait, recipe.portraitMask, holder)
		f.portrait = stand.portrait
		stand.health = CreateFrame("StatusBar", nil, f)
		-- (Its numbers, in the game's bar text font, over its middle: Numbers.)
		stand.health.cineNumbers = stand.health:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
		stand.health.cineNumbers:SetPoint("CENTER", stand.health, "CENTER", 0, 0)
		stand.health.cineNumbers:Hide()
		-- (By the game's name for a bar's numbers too: Style sizes them to fit
		-- the bar, and a slab theme moves them to its end or hides them, as on
		-- the game's frame. As cineNumbers alone it didn't, the side-by-side
		-- run, 2026-11-21: ours centered and one size on every bar.)
		stand.health.TextString = stand.health.cineNumbers
		Spot(f, stand.health, recipe.health, "health")
		pcall(stand.health.SetStatusBarTexture, stand.health, recipe.health.atlas)
		stand.healthMask = Mask(f, stand.health:GetStatusBarTexture(), recipe.healthMask)
		f.healthbar = stand.health
		stand.power = CreateFrame("StatusBar", nil, f)
		stand.power.cineNumbers = stand.power:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
		stand.power.cineNumbers:SetPoint("CENTER", stand.power, "CENTER", 0, 0)
		stand.power.cineNumbers:Hide()
		stand.power.TextString = stand.power.cineNumbers
		Spot(f, stand.power, recipe.power, "power")
		pcall(stand.power.SetStatusBarTexture, stand.power, recipe.power.atlas)
		-- (Masked only by a mask the recipe read: a guessed one showed a strip in
		-- the bar's middle, the first themed run 2026-11-20.)
		stand.powerMask = Mask(f, stand.power:GetStatusBarTexture(), recipe.powerMask)
		f.manabar = stand.power
		-- (Both bars over the frame art, as the game's are (its bars above its
		-- container): at the art's own level ours could draw under it, the
		-- side-by-side probe, 2026-11-21.)
		stand.health:SetFrameLevel(holder:GetFrameLevel() + 1)
		-- (The power bar one over the health bar, as the game's: its top edge's
		-- line draws over the health bar's bottom; level with it, ours lost
		-- that line, the probe, 2026-11-21.)
		stand.power:SetFrameLevel(holder:GetFrameLevel() + 2)
		local top = CreateFrame("Frame", nil, f)
		top:SetAllPoints()
		top:SetFrameLevel(stand.health:GetFrameLevel() + 2)
		local circle
		if recipe.circle then
			-- (In the game's layer for it, OVERLAY: the probe, 2026-11-21.)
			circle = top:CreateTexture(nil, "OVERLAY", nil, 0)
			Spot(f, circle, recipe.circle, "circle")
			SetAtlas(circle, recipe.circle.atlas)
			main.LevelBackgroundCircle = circle
			stand.circle = circle
		end
		stand.name = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		Spot(f, stand.name, recipe.name, "name")
		stand.name:SetJustifyH(recipe.name.justify or "CENTER")
		f.name = stand.name
		stand.level = top:CreateFontString(nil, "OVERLAY", "GameNormalNumberFont")
		-- (At the recipe's size, as the game's: the template's own read smaller.)
		local file, _, flags = stand.level:GetFont()
		if file and recipe.level.size then pcall(stand.level.SetFont, stand.level, file, recipe.level.size, flags) end
		main.LevelText = stand.level
		-- (Your PvP flag by the portrait, as the game's target frame of you shows
		-- it: missing on ours, the side-by-side run 13 (a flagged character).
		-- Under the game's names, so the Show in rows reach it: Looks.)
		-- (The game draws it as PvpBackgroundIcon, a small circle in your
		-- faction's art, OVERLAY: its PvpIcon stays hidden, run 15's listing.)
		stand.pvp = top:CreateTexture(nil, "OVERLAY", nil, 0)
		stand.pvp:Hide()
		f.TargetFrameContent.TargetFrameContentContextual = { PvpBackgroundIcon = stand.pvp }
		PlaceLevel(f, recipe)
		stand.spotKeys = {}
		for _, role in ipairs(SPOT_ROLES) do stand.spotKeys[role] = SpotKey(recipe[role]) end
		stand.frame = f
		return f
	end
	-- Every part where the recipe has it now: as it comes up, the recipe read
	-- again (ns.UnitFrameRecipe: a part read off the game's target frame
	-- replaces its built-in guess; the target's power bar was one, so the
	-- stand-in's mana bar was too wide and unmasked: "mana frame looks off",
	-- user 2026-11-20). A mask the recipe has now is made once.
	local function Respot()
		local f = stand.frame
		local recipe = ns.UnitFrameRecipe and ns.UnitFrameRecipe("TARGET")
		if not (f and recipe and recipe.art and recipe.health and recipe.power) then return end
		stand.recipe = recipe
		-- (Only the parts whose place changed: SpotKey.)
		local keys, done = stand.spotKeys or {}, {}
		local function Changed(role)
			local key = SpotKey(recipe[role])
			if keys[role] == key then return false end
			keys[role], done[#done + 1] = key, role
			return true
		end
		stand.spotKeys = keys
		if Changed("art") then f:SetSize(recipe.art.w, recipe.art.h) end
		for _, pair in ipairs({ { stand.art, "art" }, { stand.reaction, "reaction" }, { stand.portrait, "portrait" },
			{ stand.holder and stand.holder.PortraitMask, "portraitMask" }, { stand.health, "health" },
			{ stand.healthMask, "healthMask" }, { stand.power, "power" }, { stand.powerMask, "powerMask" },
			{ stand.circle, "circle" }, { stand.name, "name" } }) do
			local region = pair[1]
			if (pair[2] == "art" and done[1] == "art") or (pair[2] ~= "art" and Changed(pair[2])) then
				if region then Spot(f, region, recipe[pair[2]], pair[2]) end
			end
		end
		if not stand.powerMask and recipe.powerMask then
			stand.powerMask = Mask(f, stand.power:GetStatusBarTexture(), recipe.powerMask)
		end
		if Changed("level") then PlaceLevel(f, recipe) end
		if #done > 0 then ns.LogDetail("shoulder", "selecting yourself: parts put in place again: " .. table.concat(done, ", ")) end
	end
	-- (The target's power bar still the recipe's guess: after a target change,
	-- out of a fight, the recipe's read asked for once the game's frame has
	-- drawn it, a target with power or not: the read keeps what it can see.)
	local powerAsked = 0
	local function AskPowerRead()
		local recipe = stand.recipe
		if not (recipe and recipe.power and recipe.power.guess) or InCombatLockdown() then return end
		if GetTime() - powerAsked < 2 or not UnitExists("target") then return end
		powerAsked = GetTime()
		C_Timer.After(0.5, function()
			if ns.UnitFrameRecipe and not InCombatLockdown() then
				local again = ns.UnitFrameRecipe("TARGET")
				stand.recipe = again or stand.recipe
				if again and again.power and not again.power.guess then
					ns.Log("shoulder", "selecting yourself: the target power bar's place read off the game's frame")
				end
			end
		end)
	end
	stand.AskPowerRead = AskPowerRead
	-- Your health and power on it, as they change (secret ones too: only the
	-- bars take them). Nothing of its look: that's Looks' and your theme's.
	-- Each bar's numbers, "now / most", as the game's target frame shows
	-- them: always with your status text on, else while the mouse is on it
	-- (the 2026-11-21 run's screenshot: "593 / 593" on the game's, nothing on
	-- ours). Set by the game's own text call, which takes values hidden in
	-- fights; where even that won't, no numbers, and the log says so.
	local function Numbers(bar, now, most)
		local text = bar and bar.cineNumbers
		if not text then return end
		local always = GetCVar and GetCVar("statusText") == "1"
		if not (always or stand.hover) then text:Hide() return end
		-- (With the game's thousands separators: "1,318", as its numbers; ours
		-- read "1318", the side-by-side run 13. Its own formatter, which takes
		-- a hidden value too; where it won't, the plain number.)
		local function Grouped(v)
			local okG, out = pcall(BreakUpLargeNumbers or tostring, v)
			if okG and out ~= nil then return out end
			return v
		end
		local ok = pcall(text.SetFormattedText, text, "%s / %s", Grouped(now), Grouped(most))
		text:SetShown(ok)
		if not ok and not stand.numbersLogged then
			stand.numbersLogged = true
			ns.Log("shoulder", "selecting yourself: the bars' numbers can't be shown (their values hidden)")
		end
		stand.numbersShown = ok
	end
	-- (Each bar's numbers where the game centers its own, off its bar's middle:
	-- its health text hangs on the bar holder, higher than the bar's middle,
	-- so ours sat 2.5 units low, the side-by-side run 10. Read off the game's
	-- anchor once, only while both sit at the game's own centered spot: a slab
	-- theme puts them at the bar's end. With health on it the anchor is
	-- secret too (comparing it errored, the side-by-side run 11): then the
	-- bar's holder's middle, where the game hangs it.)
	local function Secret(v) return issecretvalue and issecretvalue(v) end
	local function PlainNumbers(...)
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			if type(v) ~= "number" or Secret(v) then return false end
		end
		return true
	end
	local function TextSpot(bar, gameBar)
		stand.textSpots = stand.textSpots or {}
		if stand.textSpots[bar] or InCombatLockdown() then return end
		local text, game = bar and bar.cineNumbers, type(gameBar) == "table" and gameBar.TextString
		if not (text and type(game) == "table" and game.GetPoint) then return end
		local okMine, mine = pcall(text.GetPoint, text, 1)
		if not (okMine and type(mine) == "string" and not Secret(mine) and mine == "CENTER") then return end
		local okB, bx, by = pcall(gameBar.GetCenter, gameBar)
		if not (okB and PlainNumbers(bx, by)) then return end
		local ok, point, to, relative, x, y = pcall(game.GetPoint, game, 1)
		local dx, dy, from
		if ok and not (Secret(point) or Secret(relative) or Secret(to) or Secret(x) or Secret(y)) then
			if not (point == "CENTER" and relative == "CENTER" and type(to) == "table" and to.GetCenter) then return end
			local okC, tx, ty = pcall(to.GetCenter, to)
			if not (okC and PlainNumbers(tx, ty, x, y)) then return end
			dx, dy, from = tx + x - bx, ty + y - by, "its anchor"
		else
			local holder = gameBar.GetParent and gameBar:GetParent()
			local okH, hx, hy = pcall(function() return holder:GetCenter() end)
			if not (okH and PlainNumbers(hx, hy)) then return end
			dx, dy, from = hx - bx, hy - by, "its bar holder (the anchor's secret)"
			if math.abs(dx) > 6 or math.abs(dy) > 6 then return end
		end
		stand.textSpots[bar] = { dx, dy }
		text:ClearAllPoints()
		text:SetPoint("CENTER", bar, "CENTER", dx, dy)
		ns.LogDetail("shoulder", ("selecting yourself: numbers placed as the game's, %+.1f,%+.1f off the bar's middle, from %s"):format(
			dx, dy, from))
	end
	stand.TextSpot = TextSpot
	local function Values()
		local f = stand.frame
		if not (f and f:IsShown()) then return end
		local real = _G.TargetFrame
		-- (Guarded: a value of the game's turning out secret must never stop the frame's bars.)
		pcall(TextSpot, stand.health, real and real.healthbar)
		pcall(TextSpot, stand.power, real and real.manabar)
		local health, healthMost = UnitHealth("player"), UnitHealthMax("player")
		local power, powerMost = UnitPower("player"), UnitPowerMax("player")
		pcall(stand.health.SetMinMaxValues, stand.health, 0, healthMost)
		pcall(stand.health.SetValue, stand.health, health)
		pcall(stand.power.SetMinMaxValues, stand.power, 0, powerMost)
		pcall(stand.power.SetValue, stand.power, power)
		Numbers(stand.health, health, healthMost)
		Numbers(stand.power, power, powerMost)
	end
	stand.Values = Values
	-- Its look in the game's way (portrait, name, level, the name strip's color,
	-- the power bar's art), then your theme over it, as the game sets your
	-- target frame's and Style dresses it after. As it comes up, and when one of
	-- those changes; not with each health change (that'd undo the theme's colors).
	-- (Your PvP flag: the game's art for it (free-for-all, or your faction's),
	-- where the game's target frame has its own, read off it while it can be
	-- (its place, from its frame art's top-left), kept for when it can't.)
	local function Pvp()
		local icon = stand.pvp
		if not icon then return end
		local function Yes(v) return v == true and not (issecretvalue and issecretvalue(v)) end
		local atlas
		local okF, ffa = pcall(UnitIsPVPFreeForAll, "player")
		local okP, flagged = pcall(UnitIsPVP, "player")
		local okG, faction = pcall(UnitFactionGroup, "player")
		if okF and Yes(ffa) then
			atlas = "UI-HUD-UnitFrame-SmallCircle-FFA"
		elseif okP and Yes(flagged) and okG and (faction == "Alliance" or faction == "Horde") then
			atlas = "UI-HUD-UnitFrame-SmallCircle-" .. faction
		end
		local game = _G.TargetFrame
		local content = game and type(game.TargetFrameContent) == "table" and game.TargetFrameContent
		local context = content and type(content.TargetFrameContentContextual) == "table" and content.TargetFrameContentContextual
		local theirs = context and type(context.PvpBackgroundIcon) == "table" and context.PvpBackgroundIcon
		local holder = game and type(game.TargetFrameContainer) == "table" and game.TargetFrameContainer
		local art = holder and holder.FrameTexture
		if theirs and art and not InCombatLockdown() then
			-- (In the art's own units: the icon has a scale of its own. Taken
			-- as it was, ours stood 1.25 times too big and off the frame, the
			-- side-by-side run 16.)
			local ok, l, t, w, h, al, at, ps, as = pcall(function()
				return theirs:GetLeft(), theirs:GetTop(), theirs:GetWidth(), theirs:GetHeight(), art:GetLeft(), art:GetTop(),
					theirs:GetEffectiveScale(), art:GetEffectiveScale()
			end)
			local plain = ok
			for _, v in ipairs(ok and { l, t, w, h, al, at, ps, as } or {}) do
				if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then plain = false end
			end
			if plain and w > 1 and h > 1 and as > 0 then
				stand.pvpSpot = { (l * ps - al * as) / as, (at * as - t * ps) / as, w * ps / as, h * ps / as }
			end
		end
		local spot = stand.pvpSpot
		if not (atlas and spot and AtlasOK(atlas)) then icon:Hide() return end
		icon:SetAtlas(atlas)
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", stand.frame, "TOPLEFT", spot[1], -spot[2])
		icon:SetSize(spot[3], spot[4])
		icon:Show()
	end
	-- Your name as the game's unit frames write it (Blizzard_UnitFrame
	-- UnitFrame_Update): with your surname on WoW Forever unless you've set
	-- yours not to show. (UnitName alone is the first name: ours read "Sapo"
	-- beside the game's "Sapo Druid", q5107 2026-12-13.)
	function stand.YourName()
		local unique, info, util = _G.RegionalUniqueNamesEnabled, _G.C_PlayerInfo, _G.NameUtil
		if unique and unique() and info and info.ShouldDisplaySurname and not info.ShouldDisplaySurname()
			and util and util.GetUnitFirstName then
			return util.GetUnitFirstName("player")
		end
		return _G.GetUnitName and _G.GetUnitName("player")
	end
	local function Looks()
		local f = stand.frame
		if not (f and f:IsShown()) then return end
		pcall(Pvp)
		pcall(SetPortraitTexture, stand.portrait, "player")
		local named, yourName = pcall(stand.YourName)
		stand.name:SetText(named and yourName or UnitName("player"))
		stand.level:SetText(UnitLevel("player"))
		if stand.reaction then
			local ok, r, g, b = pcall(UnitSelectionColor, "player")
			if ok and r then pcall(stand.reaction.SetVertexColor, stand.reaction, r, g, b) end
		end
		local _, token = UnitPowerType("player")
		local name = POWER_ATLAS[token or ""]
		local atlas = name and ("UI-HUD-UnitFrame-Target-PortraitOn-Bar-" .. name)
		local fill
		if AtlasOK(atlas) then
			pcall(stand.power.SetStatusBarTexture, stand.power, atlas)
			fill = stand.power:GetStatusBarTexture()
			if fill then fill:SetDesaturated(false) end
			stand.power:SetStatusBarColor(1, 1, 1)
		else
			-- (No art of its own: the mana bar's, grey, in the game's color for it.)
			pcall(stand.power.SetStatusBarTexture, stand.power, stand.recipe.power.atlas)
			fill = stand.power:GetStatusBarTexture()
			if fill then fill:SetDesaturated(true) end
			local color = _G.PowerBarColor and _G.PowerBarColor[token or ""]
			if type(color) == "table" and type(color.r) == "number" then
				stand.power:SetStatusBarColor(color.r, color.g, color.b)
			end
		end
		stand.health:SetStatusBarColor(1, 1, 1)
		Values()
		if ns.RefreshUnitStyle then ns.RefreshUnitStyle() end
	end
	local LOOK_EVENTS = { UNIT_DISPLAYPOWER = true, UNIT_PORTRAIT_UPDATE = true, UNIT_LEVEL = true, UNIT_FACTION = true }
	-- Where the game's target frame art is (its top-left, in its own units) and
	-- its effective scale; from the art when the frame has a place, else the
	-- frame's top-left plus the offset last seen.
	-- An addon's own target frame in place of the game's (its Support file's
	-- Target row, ns.rowStandIns; FlareUI's, the user 2026-12-10): ours goes
	-- where it is, its top-left on that one's, at the game's size. In
	-- UIParent's units. Read while it has a place, kept for when it hasn't
	-- (hidden with no target); parked by CineMode's fade, its saved spot.
	-- (Only a frame showing "target": a row's other names aren't one.)
	function stand.AddonSpot()
		local names = ns.rowStandIns and ns.rowStandIns.target
		if not names then return nil end
		for _, name in ipairs(names) do
			local frame = _G[name]
			local ok, unit = false, nil
			if type(frame) == "table" and frame.GetAttribute then ok, unit = pcall(frame.GetAttribute, frame, "unit") end
			if ok and unit == "target" then
				local entry = stand.addonEntry
				if not (entry and entry.frame == frame) then
					entry = nil
					for _, each in ipairs(ns.managed or {}) do
						if each.frame == frame then entry = each break end
					end
					stand.addonEntry = entry
				end
				local l, t, s
				if entry and (entry.shrunk or entry.parkedFullSize) and entry.savedRect and entry.savedRect[1]
					and entry.savedEffectiveScale then
					local rect = entry.savedRect
					l, t, s = rect[1], rect[2] + rect[4], entry.savedEffectiveScale
				else
					l, t, s = frame:GetLeft(), frame:GetTop(), frame:GetEffectiveScale()
				end
				local ui = UIParent:GetEffectiveScale()
				local plain = type(l) == "number" and type(t) == "number" and type(s) == "number"
					and not (issecretvalue and (issecretvalue(l) or issecretvalue(t) or issecretvalue(s)))
				local spot = stand.addonSpot
				if plain then
					if not spot then spot = {} stand.addonSpot = spot end
					spot.name, spot.left, spot.top = name, l * s / ui, t * s / ui
				end
				if spot and spot.name == name then return spot.left, spot.top, ui end
			end
		end
	end
	local function TargetSpot()
		local aLeft, aTop, aScale = stand.AddonSpot()
		if aLeft then return aLeft, aTop, aScale end
		local frame = _G.TargetFrame
		if not frame then return nil end
		local container = type(frame.TargetFrameContainer) == "table" and frame.TargetFrameContainer
		local art = container and container.FrameTexture
		local left, top = art and art:GetLeft(), art and art:GetTop()
		local fl, ft = frame:GetLeft(), frame:GetTop()
		if left and top and fl and ft then
			stand.offset = { left - fl, top - ft }
			if ns.db then ns.db.shoulderSelfTargetOffset = stand.offset end
			return left, top, art:GetEffectiveScale()
		end
		local offset = stand.offset or (ns.db and ns.db.shoulderSelfTargetOffset) or { 0, 0 }
		if fl and ft then return fl + offset[1], ft + offset[2], frame:GetEffectiveScale() end
	end
	local function PlaceStand()
		local left, top, scale = TargetSpot()
		if not left then return false end
		-- (The side-by-side test's: under or over the game's frame of you.)
		top = top + (stand.beside or 0)
		local key = ("%.1f %.1f %.3f"):format(left, top, scale)
		if key ~= stand.at then
			stand.at = key
			local f = stand.frame
			f:SetScale(scale / UIParent:GetEffectiveScale())
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		return true
	end
	local function StandDown(why)
		if not (stand.frame and stand.frame:IsShown()) then return end
		stand.frame:Hide()
		stand.events:UnregisterAllEvents()
		ns.Log("shoulder", "selecting yourself: stand-in target frame down (" .. why .. ")")
	end
	local function StandUp()
		if not (Build() and PlaceStand()) then
			ns.Log("shoulder", "selecting yourself: no stand-in target frame (no recipe, or no target frame spot)")
			return
		end
		stand.frame:Show()
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
			"UNIT_DISPLAYPOWER", "UNIT_PORTRAIT_UPDATE", "UNIT_LEVEL", "UNIT_FACTION" }) do
			stand.events:RegisterUnitEvent(event, "player")
		end
		stand.alpha = nil
		Respot()
		stand.frame:SetAlpha(TargetAlpha())
		Looks()
		Auras()
		ns.Log("shoulder", "selecting yourself: stand-in target frame up at " .. stand.at)
		-- (Its quarter second look on now, not at the loops' next sweep: off
		-- while nothing's up since 2026-12-03, stand.watcher below.)
		if stand.watcher then ns.WakeFeatureLoop(stand.watcher) end
	end
	stand.events = CreateFrame("Frame")
	stand.events:SetScript("OnEvent", function(_, event) ns.Guard(LOOK_EVENTS[event] and Looks or Values) end)
	-- (Your Target Self key or a left-click: our button's click, after it ran.)
	-- (A select-yourself click, after it cleared your target: our button's, or
	-- a party or raid frame of you that's set up the same way, below.)
	-- (Selected again while it's up: it stays up, as the game keeps you
	-- targeted when you click yourself again. It toggled till 2026-11-21:
	-- the menu button's secure toggle and this one went out of step, so
	-- clicking on made it blink on and off, up with no menu button, so Esc
	-- couldn't put it away (user report).)
	local function SelectedYourself(_, mouse)
		if mouse ~= "LeftButton" or not state.want then return end
		stand.selects = (stand.selects or 0) + 1
		if not (stand.frame and stand.frame:IsShown()) and not UnitExists("target") then
			ns.Guard(StandUp)
		end
	end
	for _, piece in ipairs(pieces) do piece:HookScript("OnClick", SelectedYourself) end
	stand.SelectedYourself = SelectedYourself
	-- Your target frame's fade (Frames.lua's entry for it): while the stand-in
	-- is up the show rules count you as your own target (ns.ShoulderSelfTargetUp),
	-- so this is what your target frame would have. 1 with none (not faded).
	-- (Your player frame's till 2026-11-20: faded in CineMode, it hid the
	-- stand-in while your real target frame of you shows.)
	-- (Looked up each time, a few times a second: an entry kept would stay
	-- after its page went off.)
	function TargetAlpha()
		local frame = _G.TargetFrame
		for _, each in ipairs(ns.managed or {}) do
			if each.frame == frame then return tonumber(each.alpha) or 1 end
		end
		return 1
	end
	-- Your buffs, then your debuffs, under it as the game's target frame of you
	-- has them (user 2026-11-20): copies of the game's own buff and debuff
	-- icons (BuffFrame and DebuffFrame's auraFrames), picture and stack count
	-- set straight from theirs, so Forever's secret ones in fights draw too
	-- (as ns.MirrorBuffs' copies do, Frames.lua); each at its icon's own alpha
	-- (the game pulses one about to end). No timer swirl: its times are
	-- secret in fights. Sizes in the stand-in's own units, read off the game's
	-- plain target frame of you (selfframe runs 2026-11-20): 20 square, 4
	-- apart, 5 to a row, from 56 down the art (just under the bars, 52 touched:
	-- the art's lower part is clear), 2 in; debuffs on a row of their own
	-- after. (27, 6 and under the whole art till then, read off a themed one:
	-- too big, too low.)
	-- (AURA_TOP: the first row's top under the art's, measured on the game's
	-- target frame of you, the same in all 17 themes: 58.7; at 56 ours touched
	-- the frame's edge, at 59.5 it sat a pixel low, the side-by-side runs,
	-- 2026-11-21.)
	local AURA_BIG, AURA_SMALL, AURA_GAP, AURA_ROW_WIDE, AURA_MOST, AURA_TOP, AURA_LEFT = 21, 17, 3, 122, 20, 58.7, 5
	-- (With the target frame's Buffs on Top (Edit Mode; frame.buffsOnTop), the
	-- first row's bottom this far under the art's top, the rows going up from
	-- it, the icons sharing their bottom edge: measured off the game's in the
	-- side-by-side runs' shots, 2026-11-21 (4.8 sat a pixel high; its row's
	-- place can't be read on Forever, rule
	-- forever.targetframe.aura-container-place-secret). Lifted more over a
	-- theme's name plate, as Style lifts the game's (UnitAuraLift.lua): in Fel
	-- ours sat 3 units under it.)
	local AURA_ON_TOP = 5.6
	-- (Sizes since the parts probe, 2026-11-20, measured off the game's target
	-- frame of you in its screenshot: your own auras 21 square, others' 17, 3
	-- apart, from 5 in, a row as wide as 122 (Blizzard's own numbers); 20, 4
	-- and 2 till then.)
	-- What the game says of an aura, read out of fights by its aura id and
	-- kept for fights, where it won't say: whether it's yours or your pet's
	-- (its size), whether you cast it yourself and could cast it (its place:
	-- Order). Not known: yours, cast by you.
	local facts = {}
	local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end
	local function Facts(info)
		local id = info and info.auraInstanceID
		if not Plain(id) then return nil, nil end
		local read = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
		if facts[id] == nil and read and not InCombatLockdown() then
			local ok, data = pcall(read, "player", id)
			if ok and type(data) == "table" then
				local function Flag(v) if type(v) == "boolean" and not (issecretvalue and issecretvalue(v)) then return v end end
				local source = data.sourceUnit
				local byYou, mine
				if type(source) == "string" and not (issecretvalue and issecretvalue(source)) then
					local okUnit, same = pcall(UnitIsUnit, "player", source)
					byYou = okUnit and same == true
					-- (Big when you or your pet cast it, as the game's: "from a
					-- player" is any player's, so a mage's Arcane Intellect on
					-- you drew big on ours, small on the game's, 2026-11-21.)
					local owns = UnitIsOwnerOrControllerOfUnit
					local okPet, pet = pcall(owns or UnitIsUnit, owns and "player" or "pet", source)
					mine = byYou or (okPet and pet == true)
				elseif source == nil then
					byYou, mine = false, false
				end
				facts[id] = { yours = mine, byYou = byYou, canApply = Flag(data.canApplyAura) }
			end
		end
		return facts[id], id
	end
	local function Yours(info)
		local fact = Facts(info)
		return not (fact and fact.yours == false)
	end
	-- (The game's target frame's order, Blizzard's own for auras: the ones you
	-- cast first, then ones you could cast, then the order you got them in.
	-- Your aura list's order put your pet's Blood Pact before your own, the
	-- 2026-11-21 run's screenshots. Where it can't be told of each: the list.)
	local function Order(list, first)
		local keyed = {}
		for i = first, #list do
			local fact, id = Facts(list[i].buttonInfo)
			if not (fact and fact.byYou ~= nil and id) then return false end
			keyed[#keyed + 1] = { button = list[i], byYou = fact.byYou, canApply = fact.canApply == true, id = id }
		end
		table.sort(keyed, function(a, b)
			if a.byYou ~= b.byYou then return a.byYou end
			if a.canApply ~= b.canApply then return a.canApply end
			return a.id < b.id
		end)
		for k, each in ipairs(keyed) do list[first + k - 1] = each.button end
		return true
	end
	-- The game's buff or debuff icons with an aura on them, in the target
	-- frame's order (Order; the buff bar sorts its own way: the parts probe). Not a weapon enchant's (the target frame shows none);
	-- not an empty slot (the probe found six on the debuff bar, copied as
	-- blank squares you could hover).
	local function ShownIcons(frame, list)
		local icons = type(frame) == "table" and frame.auraFrames
		if type(icons) ~= "table" then return end
		local first = #list + 1
		for i = 1, #icons do
			local button = icons[i]
			local ok, shown = pcall(button.IsShown, button)
			local info = type(button.buttonInfo) == "table" and button.buttonInfo or nil
			if ok and (shown == true or (issecretvalue and issecretvalue(shown))) and type(button.Icon) == "table"
				and info and button.hasValidInfo ~= false and info.auraType ~= "TempEnchant"
				and (info.texture ~= nil or info.index ~= nil or info.auraInstanceID ~= nil) then
				list[#list + 1] = button
			end
		end
		if Order(list, first) then return end
		-- (Else by index where every one says it, plainly; else as the bar has them.)
		local ordered = true
		for i = first, #list do
			if not Plain(list[i].buttonInfo.index) then ordered = false break end
		end
		if ordered then
			local part = {}
			for i = first, #list do part[#part + 1] = list[i] end
			table.sort(part, function(a, b) return a.buttonInfo.index < b.buttonInfo.index end)
			for k, button in ipairs(part) do list[first + k - 1] = button end
		end
	end
	-- Its time left, as the game's target frame of you shows it: a swirl, set
	-- from the game's icon's own end time and length, the dark part the time
	-- gone (reversed, as the game's: the parts probe; forward, a long buff
	-- came out nearly all dark). Where its times are hidden (in fights on
	-- Forever, after an aura changes, every buff's), the icon plain: the game
	-- still draws its swirl there, which an addon can't; no countdown text, the
	-- game shows none on a target frame (user 2026-11-20). A buff with no time
	-- has none. Set again only when its icon or its times change: set each
	-- look, the swirl would start over.
	local function Timer(copy, button)
		local info = type(button.buttonInfo) == "table" and button.buttonInfo or nil
		local ends, length = info and info.expirationTime, info and info.duration
		local hidden = issecretvalue and (issecretvalue(ends) or issecretvalue(length)) or false
		local timed = not hidden and type(ends) == "number" and ends > 0 and type(length) == "number" and length > 0
		local key = hidden and "hidden" or (timed and (ends .. "/" .. length) or "none")
		if copy.timerOf == button and copy.timerKey == key then return end
		copy.timerOf, copy.timerKey = button, key
		if timed and copy.Swirl.SetCooldownFromExpirationTime
			and pcall(copy.Swirl.SetCooldownFromExpirationTime, copy.Swirl, ends, length) then
			copy.Swirl:Show()
			copy.timer = "swirl"
			return
		end
		copy.Swirl:Hide()
		copy.timer = hidden and "hidden" or "none"
	end
	-- A debuff's border, as the game's target frame draws it
	-- (TargetFrameDebuffButtonTemplate): its thin one, a unit past the icon,
	-- in the color of the debuff's type. The buff bar's (copied till
	-- 2026-12-13, squeezed into that spot) is another: thick, the type's
	-- symbol in it, 40 wide round a 30 icon, so it covered most of a small
	-- icon. Only where the type is hidden (fights on Forever) is the buff
	-- bar's still shown, its picture telling the type, at its own proportions.
	-- Set again only when the type or the size changes.
	local DEBUFF_BORDER, BAR_SPILL = "Interface\\Buttons\\UI-Debuff-Overlays", (40 - 30) / 30 / 2
	local function DebuffBorder(copy, button, from)
		local border = copy.Border
		local info = type(button.buttonInfo) == "table" and button.buttonInfo or nil
		local kind = info and info.debuffType
		local hidden = issecretvalue and issecretvalue(kind) or false
		local color
		if not hidden then
			if type(kind) ~= "string" then kind = "None" end
			if copy.borderKind == kind then return end
			local util = _G.AuraUtil
			local ok, got = pcall(function() return util.GetAuraBorderColor(kind) end)
			color = ok and type(got) == "table" and got.GetRGB and got or nil
		end
		if color then
			copy.borderKind, copy.borderSpill = kind, nil
			border:ClearAllPoints()
			border:SetPoint("TOPLEFT", -1, 1)
			border:SetPoint("BOTTOMRIGHT", 1, -1)
			border:SetTexture(DEBUFF_BORDER)
			border:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
			border:SetVertexColor(color:GetRGB())
			return
		end
		local spill = copy.size * BAR_SPILL
		if copy.borderSpill ~= spill then
			copy.borderKind, copy.borderSpill = nil, spill
			border:ClearAllPoints()
			border:SetPoint("TOPLEFT", -spill, spill)
			border:SetPoint("BOTTOMRIGHT", spill, -spill)
		end
		pcall(function() border:SetTexture(from:GetTexture()) end)
		pcall(function() border:SetTexCoord(from:GetTexCoord()) end)
		pcall(function() border:SetVertexColor(from:GetVertexColor()) end)
	end
	local function CopyIcon(copy, button)
		pcall(function() copy.Icon:SetTexture(button.Icon:GetTexture()) end)
		-- (The whole icon, its own edge too, as the target frame shows it: the
		-- buff bar's crop it was copied from cut the edge off, the side-by-side
		-- run, 2026-11-21. "bar": the buff bar's, for that run's A/B shot.)
		if stand.iconCrop == "bar" then
			pcall(function() copy.Icon:SetTexCoord(button.Icon:GetTexCoord()) end)
		else
			copy.Icon:SetTexCoord(0, 1, 0, 1)
		end
		-- (Not a hidden one: the game hides the count of a lone stack, the last
		-- aura's number still in it.)
		local count = type(button.Count) == "table" and button.Count
		if count then
			local ok, up = pcall(count.IsShown, count)
			if ok and not (issecretvalue and issecretvalue(up)) and not up then count = nil end
		end
		copy.Count:SetShown(count and true or false)
		if count then pcall(function() copy.Count:SetText(count:GetText()) end) end
		-- (A border on debuffs only, and only where the game shows one: every
		-- buff had one, the parts probe.)
		local border = copy.harmful and type(button.DebuffBorder) == "table" and button.DebuffBorder
		if border then
			local ok, up = pcall(border.IsShown, border)
			if not (ok and up == true) then border = nil end
		end
		copy.Border:SetShown(border and true or false)
		if border then DebuffBorder(copy, button, border) end
		-- (Full: the buff bar pulses one about to end, the target frame's don't;
		-- copied, ours went dim, the side-by-side run, 2026-11-21.)
		copy:SetAlpha(1)
		Timer(copy, button)
	end
	-- Its tooltip on hover, as the game's target frame's buffs have: the game's
	-- own for that buff, by its aura id, else by its place in your auras (the
	-- icon's index, plain in fights on Forever); a weapon enchant has neither:
	-- no tooltip. How it was shown, left on
	-- the copy for the tests: "aura id", "index" or "none". Never the game's
	-- buff icon's own hover script: that puts the tooltip by your buff bar.
	local function ShowTip(copy)
		local tip, button = _G.GameTooltip, copy.source
		if not (tip and button) then return end
		local info = type(button.buttonInfo) == "table" and button.buttonInfo or {}
		local filter = copy.harmful and "HARMFUL" or "HELPFUL"
		local id, index = info.auraInstanceID, info.index
		-- (Each way tried in turn, and what it did, for the tests and the log:
		-- the first run fell through all of them, unlogged, 2026-11-20.)
		local tries = {}
		local function Try(name, ...)
			local fn = tip[name]
			if type(fn) ~= "function" then tries[#tries + 1] = name .. " missing" return false end
			tip:SetOwner(copy, "ANCHOR_BOTTOMRIGHT", 15, -25)
			local ok, err = pcall(fn, tip, ...)
			local lines = ok and tip:NumLines() or 0
			tries[#tries + 1] = ("%s %s"):format(name, ok and (tostring(lines) .. " lines") or ("error " .. tostring(err)))
			return ok and type(lines) == "number" and lines > 0
		end
		local how = "none"
		if id ~= nil and Try(copy.harmful and "SetUnitDebuffByAuraInstanceID" or "SetUnitBuffByAuraInstanceID", "player", id, filter) then
			how = "aura id"
		elseif id ~= nil and Try("SetUnitAuraByAuraInstanceID", "player", id, filter) then
			how = "aura id"
		elseif index ~= nil and Try(copy.harmful and "SetUnitDebuff" or "SetUnitBuff", "player", index, filter) then
			how = "index"
		elseif index ~= nil and Try("SetUnitAura", "player", index, filter) then
			how = "index"
		end
		if how == "none" then
			tip:Hide()
			tries[#tries + 1] = ("its info: aura id %s, index %s"):format(tostring(id ~= nil), tostring(index ~= nil))
		else
			tip:Show()
		end
		copy.tipHow, copy.tipAt = how, GetTime()
		stand.tipHow, stand.tipShownAt = how, GetTime()
		stand.tipTries = table.concat(tries, "; ")
		if how == "none" or not copy.tipLogged then
			copy.tipLogged = true
			ns.Log("shoulder", ("selecting yourself: buff tooltip %s (%s)"):format(how, stand.tipTries))
		end
	end
	local function HideTip(copy)
		local tip = _G.GameTooltip
		if tip and tip:GetOwner() == copy then tip:Hide() end
		copy.tipAt = nil
	end
	local function AuraCopy(i)
		stand.auras = stand.auras or {}
		local copy = stand.auras[i]
		if not copy then
			copy = CreateFrame("Frame", nil, stand.frame)
			copy:SetSize(AURA_BIG, AURA_BIG)
			copy.Icon = copy:CreateTexture(nil, "ARTWORK")
			copy.Icon:SetAllPoints()
			copy.Border = copy:CreateTexture(nil, "OVERLAY") -- (placed by DebuffBorder)
			-- (A size up from the small one: the game's "3" stood a quarter
			-- taller, the side-by-side run 13; its aura buttons can't be read.)
			copy.Count = copy:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
			copy.Count:SetPoint("BOTTOMRIGHT", 2, -1)
			-- (The swirl without its own numbers, as the game's target frame's.)
			copy.Swirl = CreateFrame("Cooldown", nil, copy, "CooldownFrameTemplate")
			copy.Swirl:SetAllPoints()
			if copy.Swirl.SetHideCountdownNumbers then copy.Swirl:SetHideCountdownNumbers(true) end
			if copy.Swirl.SetReverse then copy.Swirl:SetReverse(true) end
			copy.Swirl:Hide()
			-- (Hover only: a click goes on through, to the world under it.)
			if copy.SetMouseMotionEnabled then
				copy:SetMouseMotionEnabled(true)
				if copy.SetMouseClickEnabled then copy:SetMouseClickEnabled(false) end
			else
				copy:EnableMouse(true)
			end
			copy:SetScript("OnEnter", function(self) ns.Guard(function() ShowTip(self) end) end)
			copy:SetScript("OnLeave", function(self) ns.Guard(function() HideTip(self) end) end)
			stand.auras[i] = copy
		end
		return copy
	end
	-- Its icons in rows under the bars, as the game lays them: each its size,
	-- a row as wide as AURA_ROW_WIDE, the next row under the row's biggest;
	-- debuffs on a row of their own after the buffs.
	function Auras()
		local f = stand.frame
		if not (f and f:IsShown()) then return end
		local buffs, debuffs = {}, {}
		ShownIcons(_G.BuffFrame, buffs)
		ShownIcons(_G.DebuffFrame, debuffs)
		local art = stand.recipe.art
		local frame = _G.TargetFrame
		local onTop = frame and frame.buffsOnTop == true
		stand.buffsOnTop = onTop
		-- (top: the row's edge nearest the frame, from the art's top: its top
		-- under the frame, its bottom over it.)
		local lift = onTop and ns.UnitAuraLiftNow and ns.UnitAuraLiftNow(frame) or 0
		if type(lift) ~= "number" or (issecretvalue and issecretvalue(lift)) then lift = 0 end
		stand.auraLift = lift
		local n, top = 0, onTop and AURA_ON_TOP - lift or AURA_TOP
		local step = onTop and -1 or 1
		for _, list in ipairs({ buffs, debuffs }) do
			local x, tallest = 0, 0
			for _, button in ipairs(list) do
				if n >= AURA_MOST then break end
				local size = Yours(button.buttonInfo) and AURA_BIG or AURA_SMALL
				if x > 0 and x + size > AURA_ROW_WIDE then
					top, x, tallest = top + step * (tallest + AURA_GAP), 0, 0
				end
				n = n + 1
				local copy = AuraCopy(n)
				copy.source, copy.harmful, copy.size = button, list == debuffs, size
				copy:SetSize(size, size)
				copy:ClearAllPoints()
				copy:SetPoint(onTop and "BOTTOMLEFT" or "TOPLEFT", f, "TOPLEFT", art.x + AURA_LEFT + x, -(art.y + top))
				CopyIcon(copy, button)
				copy:Show()
				-- (Its tooltip, while up, set again once a second: the time left.)
				if type(copy.tipAt) == "number" and GetTime() - copy.tipAt >= 1 and copy:IsMouseOver() then ShowTip(copy) end
				x, tallest = x + size + AURA_GAP, math.max(tallest, size)
			end
			if x > 0 then top = top + step * (tallest + AURA_GAP) end
		end
		for i = n + 1, #(stand.auras or {}) do stand.auras[i]:Hide() end
		stand.auraCount = n
	end
	-- (Each check: down when it's not wanted; its place and its alpha.)
	local function StandTick()
		local f = stand.frame
		if not (f and f:IsShown()) then return end
		if not stand.beside then
			if not state.want then return StandDown("option not on: " .. tostring(state.why)) end
			if UnitExists("target") then return StandDown("you targeted something") end
		end
		PlaceStand()
		local alpha = TargetAlpha()
		if alpha ~= stand.alpha then
			stand.alpha = alpha
			ns.LogDetail("shoulder", ("selecting yourself: stand-in alpha %.2f (your target frame's)"):format(alpha))
		end
		f:SetAlpha(alpha)
		-- (The game redraws its icons on the same aura change as us: copied each
		-- check, a few times a second, not on the event, which can come first.)
		Auras()
	end
	function ns.ShoulderSelfTargetUp() return stand.frame ~= nil and stand.frame:IsShown() end
	-- (The tests: how many times you've selected yourself with the option on.)
	function ns.ShoulderSelfTargetSelects() return stand.selects or 0 end
	stand.Tick = StandTick
	-- (The side-by-side test, /cine debug shoulder selfpair: up with you
	-- targeted, the game's frame of you on screen too, moved by down (in the
	-- target frame's units, minus = lower), redressed each call (a theme
	-- just put on). nil: down. Gives whether it's up.)
	-- (The side-by-side test's A/B: its icons cut as the buff bar's ("bar") or
	-- whole (nil); copied again on its next check.)
	function ns.ShoulderSelfTargetIconCrop(mode) stand.iconCrop = mode end
	function ns.ShoulderSelfTargetBeside(down)
		stand.beside = down
		stand.at = nil
		if down == nil then
			StandDown("the side-by-side test ended")
			return false
		end
		if stand.frame and stand.frame:IsShown() then
			PlaceStand()
			Respot()
			Looks()
			Auras()
		else
			StandUp()
		end
		return stand.frame ~= nil and stand.frame:IsShown()
	end
	function ns.ShoulderSelfTargetFrame() return stand.frame end
	-- (The tests: how many icon copies it shows, and how many of the game's
	-- buff and debuff icons are shown, capped as it caps them.)
	function ns.ShoulderSelfTargetAuras()
		local buffs, debuffs = {}, {}
		ShownIcons(_G.BuffFrame, buffs)
		ShownIcons(_G.DebuffFrame, debuffs)
		return stand.auraCount or 0, math.min(AURA_MOST, #buffs + #debuffs)
	end
	-- (The tests: how its last buff tooltip was shown, and whether one of its
	-- icons owns the game's tooltip now.)
	function ns.ShoulderSelfTargetTip()
		local tip, owned = _G.GameTooltip, false
		for i = 1, stand.auraCount or 0 do
			if tip and tip:IsShown() and tip:GetOwner() == stand.auras[i] then owned = true end
		end
		return stand.tipHow or "none", owned, tip and tip:IsShown() and tip:NumLines() or 0, stand.tipShownAt or 0,
			stand.tipTries or "none"
	end
	-- (The tests: whether its bars' numbers show now, and the health one's text.)
	function ns.ShoulderSelfTargetNumbers()
		local text = stand.health and stand.health.cineNumbers
		return text ~= nil and text:IsShown(), text and text:GetText()
	end
	-- (The tests: its icon copies now, and how many are up.)
	function ns.ShoulderSelfTargetAuraCopies() return stand.auras or {}, stand.auraCount or 0 end
	-- (The tests: how many of its icons show their time as a swirl, how many
	-- are plain with their times hidden (a fight), and how many have none.)
	function ns.ShoulderSelfTargetTimers()
		local count = { swirl = 0, hidden = 0, none = 0 }
		for i = 1, stand.auraCount or 0 do
			local kind = stand.auras[i] and stand.auras[i].timer or "none"
			count[kind] = (count[kind] or 0) + 1
		end
		return count.swirl, count.hidden, count.none
	end
	-- Your menu on a right-click of it, as the game's target frame of you has
	-- ("what right click is supposed to look like", user 2026-11-20). The
	-- stand-in itself takes no clicks: a secure button of its own, at its spot
	-- (pinned to the screen, not hung on it: that'd lock the stand-in in
	-- fights), right-click your menu, left-click nothing. Shown and hidden by
	-- the game's secure code, so in fights too: a select-yourself click (our
	-- button's, wrapped) puts it up or away as it does the stand-in, and a real
	-- target puts it away (an attribute driver). Placed, and armed (cineon:
	-- the option on, the stand-in built), out of fights only.
	-- Esc puts it away, as Esc clears the game's target of you ("esc does not
	-- clear the target frame when it is me", user 2026-11-20): while the menu
	-- button's up it holds Esc (bound in its secure show, let go in its hide:
	-- in fights too), an Esc click hides it, and its hide takes the stand-in
	-- down. (While it's up Esc closes it first, before any open window.)
	local menu = CreateFrame("Button", "CinematicShoulderSelfTargetMenu", UIParent,
		"SecureActionButtonTemplate, SecureHandlerAttributeTemplate, SecureHandlerShowHideTemplate")
	menu:SetAttribute("_onshow", [[ self:SetBindingClick(true, "ESCAPE", "CinematicShoulderSelfTargetMenu", "Escape") ]])
	menu:SetAttribute("_onhide", [[ self:ClearBindings() ]])
	menu:SetAttribute("unit", "player")
	menu:SetAttribute("*type2", "togglemenu")
	menu:Hide()
	menu:SetAttribute("_onattributechanged", [[
		if name == "state-hastarget" and tostring(value) == "1" then self:Hide() end
	]])
	if _G.RegisterAttributeDriver then _G.RegisterAttributeDriver(menu, "state-hastarget", "[@target,exists] 1; 0") end
	menu:WrapScript(menu, "OnClick", [[
		if button == "Escape" then
			self:Hide()
			return false
		end
	]])
	-- (Your tooltip on hovering it, where the game puts a unit's, as hovering
	-- the game's target frame of you shows it: the parts probe, 2026-11-20,
	-- found ours showed none.)
	menu:HookScript("OnEnter", function(self)
		ns.Guard(function()
			local tip = _G.GameTooltip
			if not tip then return end
			if _G.GameTooltip_SetDefaultAnchor then
				_G.GameTooltip_SetDefaultAnchor(tip, self)
			else
				tip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
			end
			tip:SetUnit("player")
			tip:Show()
			-- (And the bars' numbers while the mouse is on it.)
			stand.hover = true
			if stand.Values then stand.Values() end
		end)
	end)
	menu:HookScript("OnLeave", function(self)
		local tip = _G.GameTooltip
		if tip and tip:GetOwner() == self then tip:Hide() end
		stand.hover = false
		if stand.Values then ns.Guard(stand.Values) end
	end)
	menu:HookScript("OnHide", function()
		-- (Esc, a real target, or a select again: the stand-in goes with it.)
		if stand.frame and stand.frame:IsShown() then StandDown("its menu button put away (Esc or a target)") end
	end)
	-- (Up on each select, never put away by one: as the frame, above.)
	local MENU_ON_SELECT = [[
		if button ~= "LeftButton" then return end
		if owner:GetAttribute("cineon") then
			owner:Show()
		end
	]]
	for _, piece in ipairs(pieces) do menu:WrapScript(piece, "OnClick", MENU_ON_SELECT) end
	local function SyncMenu()
		if InCombatLockdown() then return end
		local on = state.want and Build() ~= nil
		if menu:GetAttribute("cineon") ~= (on or nil) then menu:SetAttribute("cineon", on or nil) end
		-- (Up only with the stand-in: put away with it, once out of a fight.)
		if menu:IsShown() and not (stand.frame and stand.frame:IsShown()) then menu:Hide() end
		if not on then return end
		local left, top, scale = TargetSpot()
		if not left then return end
		local key = ("%.1f %.1f %.3f"):format(left, top, scale)
		if key ~= stand.menuAt then
			stand.menuAt = key
			local k = scale / UIParent:GetEffectiveScale()
			menu:ClearAllPoints()
			menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * k, top * k)
			menu:SetSize(stand.recipe.art.w * k, stand.recipe.art.h * k)
			menu:SetFrameStrata(stand.frame:GetFrameStrata())
			menu:SetFrameLevel(stand.frame:GetFrameLevel() + 20)
		end
	end
	stand.SyncMenu = SyncMenu
	-- Yourself in the party and raid frames too (user 2026-11-20): a left-click
	-- there clears your target as on your player frame. The game's party and
	-- raid frames can't change who they show in a fight (protected: it waits for
	-- the fight's end; the partyself probe, retail follower dungeon, saw none
	-- change), so the frame showing you is set up out of fights, as click-cast
	-- addons set up unit frames: its left-click a /cleartarget macro (the exact
	-- key and the wildcard: the game asks "type1" before "*type1"), its old
	-- ones kept and put back when it's no longer you or the option's not on.
	-- Its click puts the stand-in and its menu button up or away, as ours does.
	-- Right-click and everyone else's frames stay the game's. Not with Clique.
	local PARTY_KEYS = { "*type1", "type1", "*macrotext1", "macrotext1" }
	local armedParty, partyHooked, partyClock = {}, {}, 0
	-- Other addons' frames of you too (the user 2026-12-10, FlareUI's player
	-- frame first): the names their Support files give the Player row
	-- (ns.rowStandIns, AddonSupport.lua), each set up the same way when it
	-- shows you. They're up solo too, so they don't keep the quarter second
	-- look going (stand.PartyArmed: party and raid frames only).
	-- (One list, filled again each look: a new one each second before.)
	stand.partyList, stand.rowFrame, stand.rowKids = {}, {}, {}
	local function PartyFrames()
		local list = stand.partyList
		wipe(list)
		for i = 1, 5 do list[#list + 1] = _G["CompactPartyFrameMember" .. i] end
		for i = 1, 40 do list[#list + 1] = _G["CompactRaidFrame" .. i] end
		for g = 1, 8 do
			for m = 1, 5 do list[#list + 1] = _G["CompactRaidGroup" .. g .. "Member" .. m] end
		end
		local names = ns.rowStandIns and ns.rowStandIns.player
		if names then
			for _, name in ipairs(names) do
				local frame = _G[name]
				if type(frame) == "table" then
					list[#list + 1] = frame
					stand.rowFrame[frame] = true
					-- Its own clickable children showing you too: FlareUI's ring
					-- and level disc stand outside its frame, each with an
					-- invisible button doing what the frame does, select you
					-- (Modules/UnitFramesRing.lua NewHitButton; the selfedge run
					-- q1c1b: the click went to one and selected you). Any child
					-- with a unit; SyncParty keeps those showing you. (Its
					-- children read again only when their count changes.)
					local kids = stand.rowKids[frame]
					local count = frame.GetNumChildren and frame:GetNumChildren() or 0
					if not kids or kids.n ~= count then
						kids = { n = count }
						for _, child in ipairs({ frame:GetChildren() }) do
							if type(child) == "table" and child.GetAttribute and child.SetAttribute then
								local ok, unit = pcall(child.GetAttribute, child, "unit")
								if ok and type(unit) == "string" then kids[#kids + 1] = child end
							end
						end
						stand.rowKids[frame] = kids
					end
					for _, child in ipairs(kids) do
						list[#list + 1] = child
						stand.rowFrame[child] = true
					end
				end
			end
		end
		return list
	end
	local function PartyUnit(frame)
		local ok, unit = pcall(frame.GetAttribute, frame, "unit")
		unit = ok and unit or frame.unit
		return type(unit) == "string" and unit or nil
	end
	local function PartyName(frame)
		local name = frame.GetName and frame:GetName()
		if name then return name end
		-- (An addon's unnamed child of its frame, FlareUI's ring button: by its parent.)
		local parent = frame.GetParent and frame:GetParent()
		return (parent and parent.GetName and parent:GetName() or "?") .. " (a button in it)"
	end
	local function ArmParty(frame)
		local kept = {}
		for _, key in ipairs(PARTY_KEYS) do kept[key] = frame:GetAttribute(key) or false end
		armedParty[frame] = kept
		for _, key in ipairs({ "*type1", "type1" }) do frame:SetAttribute(key, "macro") end
		for _, key in ipairs({ "*macrotext1", "macrotext1" }) do frame:SetAttribute(key, "/cleartarget") end
		pcall(menu.WrapScript, menu, frame, "OnClick", MENU_ON_SELECT)
		if not partyHooked[frame] then
			partyHooked[frame] = true
			frame:HookScript("OnClick", function(self, mouse)
				if armedParty[self] then SelectedYourself(self, mouse) end
			end)
		end
		ns.Log("shoulder", "selecting yourself: party frame covered: " .. PartyName(frame))
	end
	local function DisarmParty(frame)
		for key, value in pairs(armedParty[frame] or {}) do frame:SetAttribute(key, value or nil) end
		pcall(menu.UnwrapScript, menu, frame, "OnClick")
		armedParty[frame] = nil
		ns.Log("shoulder", "selecting yourself: party frame back to the game's: " .. PartyName(frame))
	end
	-- The gamepad UI's own way to select you (WoW Forever): friendly
	-- targeting's bottom face button, a secure button with type "target" and
	-- unit "player" (Blizzard_GamepadActionBars FriendlyTargetingActionBar.lua
	-- SetUpFaceBottom). Its unit "none" instead: the game's own target action
	-- clears your target then (SecureTemplates.lua), in fights too, and
	-- nothing else of the button changes. Swapping its sides (the CVar
	-- GamepadSwapFriendlyTargetActions) resets every button and gives "player"
	-- to another, so it's looked up each time, and put back only while it
	-- still reads ours. Its click hooked on PostClick: the swap sets OnClick
	-- again, which would drop a hook there. The button goes down and up: down
	-- counts, as the game's action does.
	-- The gamepad's Back button clears your target, so it puts the stand-in
	-- away too (Esc's part on a keyboard).
	-- Cost: with SyncParty, at most once a second out of fights, no garbage.
	function stand.PadClick(self, mouse, down)
		if down and stand.padButton == self then SelectedYourself(self, mouse) end
	end
	function stand.PadBack(_, _, down)
		if down then StandDown("the gamepad's Back button") end
	end
	stand.padHooked = {}
	function stand.SyncPad()
		local bar = state.want and drive.pad.PadUI() and _G.GamepadMainActionBarFramePageUnitFriendlyTargetingActionBar
		local button = bar and bar.faceBottomButton or nil
		local was = stand.padButton
		if was and was ~= button then
			stand.padButton = nil
			if was:GetAttribute("unit") == "none" then was:SetAttribute("unit", "player") end
			ns.Log("shoulder", "selecting yourself: the gamepad's button for it back to the game's")
		end
		if not button or button:GetAttribute("unit") ~= "player" then return end
		button:SetAttribute("unit", "none")
		stand.padButton = button
		if not stand.padHooked[button] then
			stand.padHooked[button] = true
			button:HookScript("PostClick", stand.PadClick)
		end
		local main = _G.GamepadMainActionBarFrame
		local bars = main and main.PageUnit and main.PageUnit.actionBars
		local back = bars and bars.topBar and bars.topBar.Right and bars.topBar.Right.ActionButton3
		if back and not stand.padHooked[back] then
			stand.padHooked[back] = true
			back:HookScript("PostClick", stand.PadBack)
		end
		ns.Log("shoulder", "selecting yourself: the gamepad's button for it covered")
	end
	-- (Out of fights, about once a second: the frames showing you now set up,
	-- any no longer you, or with the option off, put back.)
	local function SyncParty(elapsed)
		partyClock = partyClock + (elapsed or 1)
		if partyClock < 1 or InCombatLockdown() then return end
		partyClock = 0
		ns.Guard(stand.SyncPad)
		local mine = {}
		if state.want and not (IsLoaded and ns.Flag(IsLoaded("Clique"))) then
			for _, frame in ipairs(PartyFrames()) do
				if type(frame) == "table" and frame.IsVisible and ns.Flag(frame:IsVisible()) then
					local unit = PartyUnit(frame)
					if unit and ns.Flag(UnitIsUnit(unit, "player")) then mine[frame] = true end
				end
			end
		end
		for frame in pairs(armedParty) do
			if not mine[frame] then DisarmParty(frame) end
		end
		for frame in pairs(mine) do
			if not armedParty[frame] then ArmParty(frame) end
		end
	end
	stand.SyncParty = SyncParty
	function stand.PartyArmed()
		for frame in pairs(armedParty) do
			if not stand.rowFrame[frame] then return true end
		end
		return false
	end
	function stand.AnyArmed() return next(armedParty) ~= nil or stand.padButton ~= nil end
	function ns.ShoulderSelfPadButton() return stand.padButton end -- (the tests)
	function ns.ShoulderSelfPartyFrames()
		local names = {}
		for frame in pairs(armedParty) do names[#names + 1] = PartyName(frame) end
		table.sort(names)
		return names
	end
	function ns.ShoulderSelfTargetMenu() return menu end
	local watcher = CreateFrame("Frame")
	stand.watcher = watcher -- (StandUp wakes its loop)
	watcher:RegisterEvent("PLAYER_LOGIN")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	watcher:RegisterEvent("UPDATE_BINDINGS")
	watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
	watcher:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_TARGET_CHANGED" then
			if UnitExists("target") and not stand.beside then StandDown("you targeted something") end
			ns.Guard(stand.AskPowerRead)
			return ns.Guard(SelfTargeted)
		elseif event == "PLAYER_LOGIN" then
			-- (On key down or up as the game's action buttons are, not both: it'd go twice.)
			for _, piece in ipairs(pieces) do
				piece:RegisterForClicks(GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
			end
			-- (The stand-in's menu button as our button: on mouse up only, its
			-- right-click opened no menu, the first selfwhere run 2026-11-20.)
			menu:RegisterForClicks(GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
		elseif event == "UPDATE_BINDINGS" then
			-- (Ours fire it too: only yours, a key bound again, counts.)
			if GetTime() - ownChangeAt > 0.5 then
				state.dirty = true
				stand.Soon("a key bound") -- (its next look at once, not the next tick's)
			end
			return
		end
		ns.Guard(Sync)
		ns.Guard(stand.SyncMenu)
		ns.Guard(stand.SyncParty, 1)
	end)
	-- Woken rather than looking four times a second (the user, 2026-12-03:
	-- "at rest nothing of Cinematic wakes every frame"). The look (Sync:
	-- where your player frame is, as a FrameRect string; the menu; the party
	-- frames) runs once on the next frame after anything it goes by changes:
	--   your player frame or pet frame moved, sized, scaled, shown or hidden,
	--     or put in front (their SetPoint, ClearAllPoints, SetAllPoints,
	--     SetScale, SetSize, SetWidth, SetHeight, SetFrameStrata,
	--     SetFrameLevel hooked; OnShow, OnHide, OnEnter hooked; CineMode's
	--     fade parks it with SetScale and SetPoint too); UIParent shown or
	--     hidden; our pieces left by the mouse (your frame came in front);
	--   UNIT_PET, EDIT_MODE_LAYOUTS_UPDATED (where the client has it),
	--     UI_SCALE_CHANGED, DISPLAY_SIZE_CHANGED, CVAR_UPDATE (auto self-cast),
	--     UPDATE_BINDINGS, GROUP_ROSTER_UPDATE (the party frames), a setting;
	--   the Shoulder Cam on, off, paused or not (ApplyShoulderCam, ShoulderValue).
	-- What has no event (your frame moved by what it hangs on, the mouse
	-- coming onto your frame's children, a party frame shown) is caught by a
	-- slow look once a second ("Shoulder Cam self select (slow look)"). The
	-- quarter second look stays only while it has something moving to follow:
	-- the stand-in up (its icons, alpha, place) or in a group (the party
	-- frames). (ns.perfOld.selfSelectHooks: the quarter second look whenever
	-- it's on, as before.)
	-- (Fields, not locals: this file's main chunk is at the game's 200 locals.)
	function stand.SelfOld() return ns.perfOld and ns.perfOld.selfSelectHooks end
	-- (On at all: the old loop's own question, less the stand-in's.)
	function stand.SelfWanted()
		return ns.db and ns.db.shoulderCamFakeSelf or state.want or state.rect ~= "" or stand.AnyArmed()
	end
	stand.SoonRun = ns.Profiled("Shoulder Cam self select (woken)", function()
		stand.soon = false
		Sync()
		stand.SyncMenu()
		stand.SyncParty(stand.soonParty and 1 or 0)
		stand.soonParty = false
	end)
	stand.SoonRunGuarded = function() ns.Guard(stand.SoonRun) end
	-- (Once on the next frame, however often asked meanwhile.)
	function stand.Soon(why, party)
		if party then stand.soonParty = true end
		if stand.soon or stand.SelfOld() or not stand.SelfWanted() then return end
		stand.soon = true
		if ns.NoteLoopWake then ns.NoteLoopWake("Shoulder Cam self select", why) end
		C_Timer.After(0, stand.SoonRunGuarded)
		if not stand.hooked then stand.HookFrames() end
	end
	drive.SelfSoon = stand.Soon -- (the Shoulder Cam's pause and on/off: outside this block)
	-- (One function each, made once.)
	function stand.SoonFrame() stand.Soon("your frame") end
	function stand.SoonPet() stand.Soon("your pet frame") end
	stand.SELF_EVENTS = { "UNIT_PET", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
		"CVAR_UPDATE", "GROUP_ROSTER_UPDATE" }
	stand.selfEvents = CreateFrame("Frame")
	stand.selfEvents:SetScript("OnEvent", function(_, event, name)
		-- (A camera's own write: not a self-cast setting. ns.IsOwnCameraWrite.)
		if event == "CVAR_UPDATE" and ns.IsOwnCameraWrite and ns.IsOwnCameraWrite(name) then return end
		stand.Soon(event, event == "GROUP_ROSTER_UPDATE")
	end)
	function stand.HookFrames()
		stand.hooked = true
		for _, name in ipairs({ "PlayerFrame", "PetFrame" }) do
			local frame = _G[name]
			if type(frame) == "table" then
				local fn = name == "PlayerFrame" and stand.SoonFrame or stand.SoonPet
				for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetScale", "SetSize", "SetWidth",
					"SetHeight", "SetFrameStrata", "SetFrameLevel" }) do
					if type(frame[method]) == "function" then pcall(hooksecurefunc, frame, method, fn) end
				end
				if frame.HookScript then
					pcall(frame.HookScript, frame, "OnShow", fn)
					pcall(frame.HookScript, frame, "OnHide", fn)
					if name == "PlayerFrame" then pcall(frame.HookScript, frame, "OnEnter", fn) end
				end
			end
		end
		if UIParent and UIParent.HookScript then
			UIParent:HookScript("OnShow", stand.SoonFrame)
			UIParent:HookScript("OnHide", stand.SoonFrame)
		end
		for _, piece in ipairs(pieces) do piece:HookScript("OnLeave", stand.SoonFrame) end
		pcall(stand.selfEvents.RegisterUnitEvent, stand.selfEvents, "UNIT_PET", "player")
		for _, event in ipairs(stand.SELF_EVENTS) do
			if event ~= "UNIT_PET" then pcall(stand.selfEvents.RegisterEvent, stand.selfEvents, event) end
		end
		ns.Listen("SETTINGS_CHANGED", function() stand.Soon("a setting") end)
	end
	-- (A look every quarter second, on a game timer since 2026-12-02: an
	-- update loop counting time every frame before. Since 2026-12-03 only
	-- while the stand-in is up or you're in a group, above.)
	ns.FeatureLoop(watcher, ns.Profiled("Shoulder Cam self select", function()
		Sync()
		stand.Tick()
		stand.SyncMenu()
		stand.SyncParty(0.25)
	end), function()
		if not stand.SelfOld() then
			return (stand.frame and stand.frame:IsShown()) or stand.PartyArmed()
				or (ns.db and ns.db.shoulderCamFakeSelf and IsInGroup and ns.Flag(IsInGroup()) and true) or false
		end
		return ns.db and ns.db.shoulderCamFakeSelf or state.want or state.rect ~= ""
			or (stand.frame and stand.frame:IsShown())
			-- (Till a party frame set up is put back: off, the loop'd stop first.)
			or stand.AnyArmed()
	end, 0.25)
	-- (The slow look: once a second while it's on, for what has no event.
	-- The frames hooked on its first look.)
	stand.slowFrame = CreateFrame("Frame")
	ns.FeatureLoop(stand.slowFrame, ns.Profiled("Shoulder Cam self select (slow look)", function()
		if not stand.hooked then stand.HookFrames() end
		Sync()
		stand.SyncMenu()
		stand.SyncParty(1)
	end), function()
		return not stand.SelfOld() and stand.SelfWanted() and true or false
	end, 1)
	-- (The run and test commands: what it's doing now.)
	function ns.ShoulderFakeSelfState()
		return { want = state.want, why = state.why, keys = state.keys, covered = state.rect ~= "", rect = state.rect,
			passThrough = passThrough, button = fake, pieces = pieces,
			-- (Tools/offline/selfaddonframes.lua: other addons' frames of you, their target frame's spot.)
			partyArmed = stand.PartyArmed(), anyArmed = stand.AnyArmed(), addonSpot = stand.AddonSpot }
	end
end

-- Turn to your target (shoulderCamTargetTurn, off by default). The game's
-- enemy focus (test_cameraTargetFocusEnemy...) turns the camera toward an
-- enemy you target, but out of combat at fixed strengths it does nothing: it
-- moves only while its strengths are changing, and holds the turn after the
-- target's gone till they come back down (the "enemy" map run, retail dummy,
-- 2026-11-12, Tools/shoulder-test-plan.md). So, as with the talk turn, it's on
-- with them at 0, eased up to the game's own (aim.yaw, aim.pitch) over
-- shoulderCamTalkTime while an enemy's targeted, and down again over
-- a time of its own (shoulderCamTargetBack) once it isn't: a slow turn there and a glide back. In a fight it's
-- untested. A target the game won't say is an enemy (secret) counts as none.
local aim = {
	enable = "test_cameraTargetFocusEnemyEnable",
	yawCVar = "test_cameraTargetFocusEnemyStrengthYaw",
	pitchCVar = "test_cameraTargetFocusEnemyStrengthPitch",
	yaw = 0.5, pitch = 0.4, -- (the game's defaults, Forever and retail)
	share = 0, had = nil, -- (how far the turn is, 0-1; whether an enemy was targeted at the last frame)
}

local function AimOn()
	return TurnAllowed() and ns.db.shoulderCamTargetTurn
end

-- Whether its turn to your target has the game's enemy focus settings: not by
-- its Show in here, only on or off. Range Vision's Camera leans uses the same
-- ones, and leaves them to it.
function ns.ShoulderTurnsToTarget()
	return TurnAllowed() and ns.db.shoulderCamTargetTurn and true or false
end

local function SetAimShare(yours, share)
	local k = ns.ShoulderTurnStrength(share)
	Write(yours, aim.yawCVar, ("%.3f"):format(k * aim.yaw), true)
	Write(yours, aim.pitchCVar, ("%.3f"):format(k * aim.pitch), true)
end

-- (A dead one isn't: you target those to loot them, 2026-11-13.)
local function HasEnemy()
	return UnitExists("target") and ns.Flag(UnitCanAttack("player", "target"))
		and not ns.Flag(UnitIsDeadOrGhost("target")) or false
end

-- The game's soft enemy target, held on while the camera's turned (user,
-- 2026-11-16: "yes"). Esc clears your target and the game drops its turn at
-- once, a snap, whatever the strengths (the "soft" run, Forever trial 2:
-- kept full, gone by 0.2 s). With the soft target on that enemy, the turn
-- stays on it after the clear (Forever trial 2: still turned 1.2 s on), and
-- eases back with the strengths (retail tank dummy, same day). Clearing a
-- target can't be held (protected), so this is the only way to a glide.
-- Raised to these only where yours are lower, given back once the glide's
-- done (or a fight turns it back with the target kept: no glide to hold).
-- In those 1.5 s, attacks with no target can go to the soft one.
aim.soft = { SoftTargetEnemy = 3, SoftTargetEnemyArc = 2, SoftTargetEnemyRange = 45 }
-- And the game's outlines off meanwhile (user, 2026-11-17: "yes, try it"):
-- the soft enemy gets an outline on its body, and no setting hides just that
-- one (Forever's outline CVars: only the fade times are per kind), so it's the
-- Graphics menu's Outline Mode, every outline (your target's, mouseover's)
-- gone while held. Set to exactly these, not raised; given back with the rest.
aim.outline = { OutlineEngineMode = 0, RAIDOutlineEngineMode = 0 }
local function SoftHold(yours, on)
	-- SoftTarget CVars are protected in fights: a SetCVar there isn't an
	-- error pcall catches but an ADDON_ACTION_BLOCKED, once a frame (680 in
	-- 8 s, Forever 2026-11-16). Not touched in fights; given back after.
	if InCombatLockdown() then
		if not on and not aim.softSaid then
			for _, set in ipairs({ aim.soft, aim.outline }) do
				for cvar in pairs(set) do
					if yours[cvar] ~= nil then
						aim.softSaid = true
						ns.Log("cvar", "Shoulder Cam: soft target given back once the fight ends")
						break
					end
				end
			end
		end
		return
	end
	for cvar, want in pairs(aim.outline) do
		local now = GetCVar(cvar)
		if now == nil then
			-- (Not on this client.)
		elseif on then
			if not Same(now, want) then
				if yours[cvar] == nil then yours[cvar] = now end
				-- (A graphics setting: timed, for any hitch it costs.)
				local start = debugprofilestop()
				local ok = pcall(SetCVar, cvar, tostring(want))
				ns.Log("cvar", ("Shoulder Cam: %s %s -> %s, no outline on the soft target (%.1f ms)%s"):format(cvar,
					now, want, debugprofilestop() - start, ok and "" or " (refused)"))
			end
		elseif yours[cvar] ~= nil then
			local back = yours[cvar]
			local start = debugprofilestop()
			local ok = pcall(SetCVar, cvar, back)
			local took = debugprofilestop() - start
			if ok and Same(GetCVar(cvar), back) then
				yours[cvar] = nil
				ns.Log("cvar", ("Shoulder Cam: %s back to %s (%.1f ms)"):format(cvar, back, took))
			elseif not aim.softSaid then
				aim.softSaid = true
				ns.Log("cvar", ("Shoulder Cam: %s back to %s refused: tried again"):format(cvar, back))
			end
		end
	end
	for cvar, want in pairs(aim.soft) do
		local now = GetCVar(cvar)
		if now == nil then
			-- (Not on this client.)
		elseif on then
			-- (Not over the gamepad UI's own value: it'd never show, and "yours"
			-- read there is the game's. Core.lua's PAD_LAID.)
			if (tonumber(now) or 0) < want and not ns.PadLays(cvar) then
				if yours[cvar] == nil then yours[cvar] = now end
				local ok = pcall(SetCVar, cvar, tostring(want))
				ns.Log("cvar", ("Shoulder Cam: %s %s -> %s, the soft target for the glide back%s"):format(cvar, now,
					want, ok and "" or " (refused)"))
			end
		elseif yours[cvar] ~= nil then
			-- (Refused: it's tried again each frame, out of fights.)
			local back = yours[cvar]
			local ok = pcall(SetCVar, cvar, back)
			if ok and Same(GetCVar(cvar), back) then
				yours[cvar] = nil
				ns.Log("cvar", ("Shoulder Cam: %s back to %s"):format(cvar, back))
			elseif not aim.softSaid then
				aim.softSaid = true
				ns.Log("cvar", ("Shoulder Cam: %s back to %s refused (in a fight %s): tried again"):format(cvar, back,
					tostring(InCombatLockdown())))
			end
		end
	end
	if on then aim.softSaid = nil end
end
-- Turn to your target's Show in row (Frames.lua's rows): where it turns, and
-- whether in fights. Every place and fights ticked to start with (it turned
-- everywhere before); Not in fights, a box till 2026-11-13, is its Combat
-- tick now. Read 4 times a second (rules aren't cheap). Its Always
-- (shoulderCamTargetTurnAlways, on to start with, 2026-11-14) turns it
-- everywhere; the row had no Always column before, so an Always set by its
-- rule (cineShow) wasn't seen, its ticks all off: it never turned.
ns.SHOULDER_TURN_ROW = "shoulder:targetturn"
ns.CINE_SHOW_SETTING[ns.SHOULDER_TURN_ROW] = "shoulderCamTargetTurnAlways"
-- (Out of fights to start with, its Always off: user, 2026-11-15; and not indoors, 2026-11-16.)
ns.RULE_DEFAULTS[ns.SHOULDER_TURN_ROW] = "not indoors and not combat"
for _, list in ipairs({ "combatShow", "worldShow", "cityShow", "bgShow", "instanceShow", "groupShow" }) do
	ns.LIST_DEFAULTS[list][ns.SHOULDER_TURN_ROW] = true
end
local turnRead = { at = -1, on = true }
local function TurnHere()
	local now = GetTime()
	if now - turnRead.at >= 0.25 then
		turnRead.at = now
		if ns.db.shoulderCamTargetTurnNoFight then -- (the old box, once)
			ns.db.combatShow[ns.SHOULDER_TURN_ROW] = false
			ns.db.shoulderCamTargetTurnNoFight = nil
		end
		local ok, on = pcall(ns.RowOnNow, ns.SHOULDER_TURN_ROW, ns.db.shoulderCamTargetTurnAlways, true)
		turnRead.on = not ok or on and true or false
	end
	return turnRead.on
end

-- Frames follow you through the turn. The game won't say how far it turned
-- (or where the target is), but a click does: the target was under the
-- cursor. You slide the other way by about aim.slide of the click's x (both as
-- shares of the half-width), eased in with the turn ("aimclick" run, retail,
-- 2026-11-13: dummy at -0.8 or 0.85, you slid 13% of the width; in the middle,
-- none). Picked with a targeting key (Tab), from a unit frame or any other
-- way: no clue, so the frames stay where the offset puts you, as before.
aim.slide = 0.32
aim.turnBy = 0.47 -- (the share of the target's x the game's turn takes off, at full)
aim.farthest = 0.85 -- (the click's x it's never taken past: the furthest measured)
-- (Over the world or a nameplate: forbidden ones can't be asked, so count as a plate.)
function aim.OverWorld()
	local ok, focus = pcall(ns.MouseFocus)
	if not ok or focus == nil or focus == WorldFrame then return true end
	if not ns.Reachable(focus) then return true end
	-- (A secret name reads as none: not the world.)
	local okName, name = pcall(ns.Name, focus)
	return okName and type(name) == "string" and name:find("^NamePlate") ~= nil or false
end
aim.mouse = CreateFrame("Frame")
pcall(aim.mouse.RegisterEvent, aim.mouse, "GLOBAL_MOUSE_DOWN")
aim.mouse:SetScript("OnEvent", function(_, _, button)
	if button ~= "LeftButton" and button ~= "RightButton" then return end
	local x = GetCursorPosition()
	local width = UIParent:GetWidth() * UIParent:GetEffectiveScale()
	aim.downAt, aim.downX, aim.downWorld = GetTime(), (x / width - 0.5) * 2, aim.OverWorld()
	aim.downButton = button
end)
for _, name in ipairs({ "TargetNearestEnemy", "TargetNearestEnemyPlayer", "TargetNearest", "TargetNearestFriend",
	"TargetNearestPartyMember", "TargetNearestRaidMember", "TargetLastTarget", "TargetLastEnemy", "TargetUnit" }) do
	if type(_G[name]) == "function" then hooksecurefunc(name, function() aim.keyAt = GetTime() end) end
end
-- (At each target change: a click's x, or none.)
function aim.Picked()
	if not HasEnemy() then return end -- (cleared: the slide eases back with the turn)
	local now, how = GetTime(), "no click or key"
	if aim.keyAt and now - aim.keyAt < 0.5 then
		aim.clickX, how = nil, "a targeting key"
	elseif aim.downAt and now - aim.downAt < 1 then
		aim.clickX = aim.downWorld and aim.downX or nil
		how = aim.downWorld and "a click" or "a click off the world (a unit frame?)"
	else
		aim.clickX = nil
	end
	aim.dragged, aim.fixedX = nil, nil
	aim.Mark()
	ns.Log("shoulder", ("target turn: picked by %s (cursor x %s, so you slide %s of the half-width) | facing %s, " ..
		"at %s, guessed %s yards away"):format(how,
		aim.clickX and ("%.3f"):format(aim.clickX) or "-", aim.clickX and ("%.3f"):format(-aim.slide * aim.clickX) or "none",
		aim.facing0 and ("%.3f"):format(aim.facing0) or "can't be read",
		aim.spot and ("%.1f, %.1f"):format(aim.spot[1], aim.spot[2]) or "can't be read", tostring(aim.yards)))
end

-- Then, as you turn and move: where the target is from you now. At the click
-- it's put in the world: the cursor's x gives its direction (the camera looking
-- your way then), and how far it is is a guess (between your spells' ranges
-- that do and don't reach it; else the game's interact ranges, out of a
-- fight; else 20 yards). Your facing (GetPlayerFacing) and where you are
-- (UnitPosition: north first, then west; facing 0 north and counting to the left) then
-- give its direction from you as you go. Either one unreadable (in an
-- instance): turning only, or just the click.
function aim.Facing()
	local ok, facing = pcall(GetPlayerFacing)
	if not ok then return nil end
	local okNumber, number = pcall(function() return facing + 0 end)
	return okNumber and number or nil
end
function aim.Spot()
	-- (Its first number is the north one: a strafe left, facing 5.13, moved it
	-- 5.0 and the second 2.2, retail 2026-11-13; the other way round reads a
	-- strafe as walking toward or away.)
	local ok, north, west = pcall(UnitPosition, "player")
	if not ok then return nil end
	local okNumber, spot = pcall(function() return { north + 0, west + 0 } end)
	return okNumber and spot or nil
end
function aim.Yards()
	-- (Your spells' ranges first: they answer in a fight too, Frames.lua.)
	local spells = ns.TargetSpellYards and ns.TargetSpellYards()
	if spells then return spells end
	if InCombatLockdown() then return 20 end
	for _, band in ipairs({ { 3, 7 }, { 2, 10 }, { 4, 20 } }) do
		local ok, near = pcall(CheckInteractDistance, "target", band[1])
		if ok and near ~= nil and not (issecretvalue and issecretvalue(near)) then
			if near then return band[2] end
		else
			return 20
		end
	end
	return 35
end
function aim.Mark()
	aim.facing0, aim.spot, aim.yards, aim.where = nil, nil, nil, nil
	if not aim.clickX then return end
	aim.facing0, aim.spot, aim.yards = aim.Facing(), aim.Spot(), aim.Yards()
	if aim.facing0 and aim.spot then
		local toward = aim.facing0 - math.atan(aim.clickX * ns.ShoulderViewWidth())
		aim.where = { aim.spot[1] + aim.yards * math.cos(toward), aim.spot[2] + aim.yards * math.sin(toward) }
	end
end
-- The click's x as it would be now (shares of the half-width; nil: none).
-- The target's direction from your facing now (radians, + right, -pi to pi),
-- or nil: no click, or your facing can't be read. (Also for ShoulderCamTest.lua.)
function aim.Angle()
	if not aim.clickX then return nil end
	local width = ns.ShoulderViewWidth()
	local facing = aim.facing0 and aim.Facing()
	if not facing then return nil end
	local angle
	local spot = aim.where and aim.Spot()
	if spot then
		local toward = math.atan2(aim.where[2] - spot[2], aim.where[1] - spot[1])
		angle = facing - toward
	else
		angle = facing - aim.facing0 + math.atan(aim.clickX * width)
	end
	return (angle + math.pi) % (2 * math.pi) - math.pi
end
ns.ShoulderAimAngle = aim.Angle

-- How far you slide with the game's turn, by how far round the target is
-- (degrees off your facing, either side), in shares of the half-width:
-- measured ("angles" run, retail, 2026-11-13, zoom 9, turning with the keys
-- and holding still at each). It grows to about 75 degrees, holds to 110 and
-- eases off behind you (160 degrees: 0.17). But near straight behind, which
-- side the target's on is a few degrees either way, and the guess (its
-- distance only a guess) put it on the wrong one: the PRD went 0.3 the other
-- way from you (2026-11-13). So from 135 degrees it eases to nothing by 165:
-- on your spot there, never on the wrong side.
aim.CURVE = { { 0, 0 }, { 15, 0.04 }, { 30, 0.12 }, { 45, 0.16 }, { 60, 0.24 }, { 75, 0.29 }, { 90, 0.29 },
	{ 110, 0.30 }, { 135, 0.24 }, { 165, 0 }, { 180, 0 } }
function aim.Slide(degrees)
	local from = aim.CURVE[1]
	for i = 2, #aim.CURVE do
		local to = aim.CURVE[i]
		if degrees <= to[1] then
			return from[2] + (to[2] - from[2]) * (degrees - from[1]) / (to[1] - from[1])
		end
		from = to
	end
	return 0
end

-- The click's x as it would be now (shares of the half-width, the one the
-- slide's worked out from: aim.slide of it; nil: none).
function aim.NowX()
	if not aim.clickX then return nil end
	local angle = aim.Angle()
	-- (No facing to go by: the click as it was, read off the same curve.)
	if not angle then angle = math.atan(aim.clickX * ns.ShoulderViewWidth()) end
	local degrees = math.deg(angle)
	local x = aim.Slide(math.abs(degrees)) / aim.slide
	return degrees < 0 and -x or x
end

local function AimTick(elapsed)
	local yours = ns.db and ns.db.shoulderCamYours
	if not (yours and AimOn()) or ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn()) then
		return
	end
	-- (Its Show in row off here, e.g. Combat unticked in a fight: as if none
	-- were targeted, so it glides back, and turns again after.)
	local enemy = HasEnemy() and TurnHere()
	-- (The turn in and the glide back each their own time since 2026-11-16,
	-- as the NPC turn's: one time for both before.)
	local step = elapsed / math.max(0.1, (enemy and ns.db.shoulderCamTalkTime or ns.db.shoulderCamTargetBack) or 3)
	if enemy ~= aim.had then
		aim.had = enemy
		ns.Log("shoulder", ("target turn: %s (target %s, attackable %s; enemy focus %s, turn %s, tilt %s, share %.2f)"):format(
			enemy and "an enemy targeted, turning to it"
				or HasEnemy() and ("an enemy targeted but its Show in row is off here (%s), gliding back"):format(
					InCombatLockdown() and "in a fight" or "not here")
				or ("no enemy, gliding back (soft target %s)"):format(
					select(2, pcall(function() return tostring(ns.Flag(UnitExists("softenemy"))) end)) or "?"),
			UnitExists("target") and "yes" or "none", select(2, pcall(tostring, UnitCanAttack("player", "target"))) or "secret",
			tostring(GetCVar(aim.enable)), tostring(GetCVar(aim.yawCVar)), tostring(GetCVar(aim.pitchCVar)), aim.share))
	end
	if aim.share >= 1 and not aim.full and enemy then
		aim.full = true
		ns.Log("shoulder", ("target turn: full (enemy focus %s, turn %s, tilt %s)"):format(tostring(GetCVar(aim.enable)),
			tostring(GetCVar(aim.yawCVar)), tostring(GetCVar(aim.pitchCVar))))
	elseif not enemy then
		aim.full = nil
	end
	if enemy then
		aim.share = math.min(1, aim.share + step)
	else
		aim.share = math.max(0, aim.share - step)
		-- (Gone back for a fight with the target kept: its click kept for after.)
		if aim.share == 0 and not HasEnemy() then aim.clickX = nil end
	end
	-- (The left button held on the world: the camera's being turned by itself,
	-- which nothing tells an addon (your facing stays), so the guess is lost:
	-- the frames go back to the offset's place till the next click. A plain
	-- click's down for well under 0.3 seconds.)
	-- The right button too ("follow" run, retail 2026-11-13): turning with it
	-- drops the game's turn toward the target, the camera going straight
	-- behind you (you were back on your spot a second after), so the guess,
	-- which counted on the turn, went the wrong way.
	if aim.clickX and aim.downButton and aim.downWorld and aim.downAt
		and GetTime() - aim.downAt > 0.3 and IsMouseButtonDown and IsMouseButtonDown(aim.downButton) then
		ns.Log("shoulder", ("target turn: the camera turned with the mouse (%s), the frames let go of the guess"):format(
			aim.downButton))
		aim.clickX, aim.dragged = nil, true
	end
	-- Your mouse over your target: where it is on screen now, a fresh fix
	-- (picked with Tab, it's the only one). The cursor's x is where the target
	-- sits with the game's turn partway: that turn takes off aim.turnBy of its x
	-- at full ("aimclick": 0.86 went to 0.46), so the x without it is put back.
	-- Not after a drag: that undid the game's turn (the camera stays behind
	-- you), so there's no turn left to follow.
	aim.hoverClock = (aim.hoverClock or 0) + elapsed
	if enemy and not aim.dragged and aim.hoverClock >= 0.2 and IsMouseButtonDown
		and not IsMouseButtonDown("LeftButton") and not IsMouseButtonDown("RightButton") then
		aim.hoverClock = 0
		if UnitExists("mouseover") and ns.Flag(UnitIsUnit("mouseover", "target")) and aim.OverWorld() then
			local x = GetCursorPosition()
			local seen = (x / (UIParent:GetWidth() * UIParent:GetEffectiveScale()) - 0.5) * 2
			local k = aim.share * aim.share * (3 - 2 * aim.share)
			local without = seen / math.max(0.3, 1 - aim.turnBy * k)
			without = math.max(-aim.farthest, math.min(aim.farthest, without))
			local was = aim.NowX()
			aim.clickX = without
			aim.Mark()
			if not aim.fixedX or math.abs(aim.fixedX - without) > 0.05 then
				ns.Log("shoulder", ("target turn: your mouse is over it: seen at x %.3f with the turn at %.2f, so %.3f " ..
					"without it (the guess had %s) | %s yards"):format(seen, aim.share, without,
					was and ("%.3f"):format(was) or "none", tostring(aim.yards)))
			end
			aim.fixedX = without
		end
	end
	-- (Following a click: where it thinks the target is, twice a second.)
	aim.logClock = (aim.logClock or 0) + elapsed
	if aim.clickX and aim.logClock >= 0.5 then
		aim.logClock = 0
		local facing, spot, nowX = aim.Facing(), aim.Spot(), aim.NowX()
		ns.Log("shoulder", ("target turn: following, x now %s (click %.3f), share %.2f | facing %s, at %s"):format(
			nowX and ("%.3f"):format(nowX) or "-", aim.clickX, aim.share, facing and ("%.3f"):format(facing) or "-",
			spot and ("%.1f, %.1f"):format(spot[1], spot[2]) or "-"))
	end
	-- (The soft target: on while turned to an enemy; kept through the glide
	-- after a clear; off once it's all the way back, or with the target kept
	-- but the turn going back (a fight, its row off): nothing to hold then.)
	-- (Its own box, shoulderCamSoftGlide: off, the soft target's never touched.)
	if enemy and ns.db.shoulderCamSoftGlide then
		aim.softHeld = true
	elseif HasEnemy() or aim.share <= 0 or not ns.db.shoulderCamSoftGlide then
		aim.softHeld = nil
	end
	SoftHold(yours, aim.softHeld)
	SetAimShare(yours, aim.share)
end

-- Every frame while the Shoulder Cam's on.
local function TalkTick(elapsed)
	local yours = ns.db and ns.db.shoulderCamYours
	if not (yours and TalkOn()) or ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn()) then
		CloseNow("talk turn off")
		return
	end
	-- (The last window closed talk.grace ago: glide back from wherever the turn
	-- is, and it's over once it's all the way back. Dropped to 0 at once
	-- before, a snap: after Accept the game closes the quest itself
	-- (QUEST_FINISHED with the close still held), and 0.6 s on the glide back
	-- was cut off at 0.61 s held (the log, 2026-11-14).)
	if talk.on and talk.closedAt and GetTime() - talk.closedAt >= talk.grace then
		if talk.share <= 0 then
			talk.on, talk.closedAt = false, nil
		elseif not talk.back then
			talk.back, talk.backAt = true, nil
		end
	end
	if not talk.on then
		talk.share, talk.back, talk.fullAt, talk.backAt = 0, false, nil, nil
		talk.quick, talk.heldByCam = false, nil
	else
		-- (A held close with no new window after talk.swapWait: the glide back.)
		if talk.backAt and GetTime() >= talk.backAt then
			talk.back, talk.backAt = true, nil
		end
		local holder = ns.CameraHolder and ns.CameraHolder("talk")
		-- (Walking off with the window open: glide back now, at the quick
		-- pace. The game ends the talk once you're out of reach, and its
		-- 0.2 s snap then has nothing left to undo (user, 2026-11-15: "it
		-- will just instantly snap back"). Stopped with it still open: back
		-- toward them.)
		local ok, away = pcall(function() return GetUnitSpeed("player") > 0 end)
		away = ok and away == true
		if away ~= (talk.walkingOff or false) then
			talk.walkingOff = away
			ns.LogDetail("cvar", away and "Shoulder Cam: talk turn glides back, walking off"
				or "Shoulder Cam: stopped, talk turn back toward them")
		end
		-- (One of our cameras holding the view (the quest or chat camera): the
		-- turn's held where it is till the window closes, then glides back at
		-- NPC turn back takes. Stepped down under it before, so the window
		-- closed with nothing left to turn back (user, 2026-11-16: "Hold till
		-- close").)
		local held = holder ~= nil and holder ~= "you" -- (a plain true/false: nil ~= false logged every frame)
		if held ~= (talk.heldByCam or false) then
			talk.heldByCam = held
			ns.LogDetail("cvar", held and ("Shoulder Cam: talk turn held at %.2f, the %s camera has the view"):format(
				talk.share, tostring(holder)) or "Shoulder Cam: talk turn free again")
		end
		if talk.back or away then
			local time = away and talk.quickTime or TalkOutTime()
			talk.share = math.max(0, talk.share - elapsed / time)
		elseif not held then
			talk.share = math.min(1, talk.share + elapsed / TalkInTime())
		end
	end
	SetTalkShare(yours, talk.share)
	if #closing.held > 0 and talk.share <= 0 then CloseNow("glided back") end
end

local poller = CreateFrame("Frame")
poller:Hide()

-- (The driver's frame: shown while its offset part or its frames' part is on.)
-- (Hidden too while it rests on its timer, drive.asleep: its own look on the
-- timer (drive.checking) leaves it so; a wake shows it, drive.Rouse.)
local function DriveShown()
	local on = drive.offset or drive.follow or drive.turn
	if on then
		if drive.asleep then return end
		if not poller:IsShown() then drive.resting, drive.restLooked = false, false end
		poller:Show()
	else
		drive.asleep = false
		poller:Hide()
	end
end
-- Resting on a timer (the user, 2026-12-03: "at rest nothing of Cinematic
-- wakes every frame"): settled and resting, its frame is hidden (no update
-- loop) and the rest frame's look comes on a game timer instead: the full
-- look (RestLook) every REST_POLL as before, and the frames' look (the
-- follower's, your model's size: no event says it changed, engine rule
-- forever.overshoulder.model-scale) every SLEEP_LOOK rather than REST_LOOK.
-- What the rest frame read every frame, and what now brings the frame back
-- at once (drive.Rouse):
--   the zoom (GetCameraZoom): CameraZoomIn/Out, MoveViewIn/Out, SetView and
--     ResetView hooked, and our own camera calls (ns.CallCameraFunction);
--     a zoom by none of these (the game's own, a gamepad's stick) is seen
--     on the next timer look (REST_POLL); with a gamepad on it never rests;
--   a followed frame moved (followRest.moved, its hooks): MarkMoved;
--   the offset set from outside (read at the frames' look): CVAR_UPDATE;
--   your target (yourself or not, at the frames' look): PLAYER_TARGET_CHANGED
--     (ApplyShoulderCam, a wake, as before);
--   a camera of ours starting or stopping: ns.ShoulderRestWake.
-- (ns.perfOld.shoulderSleep: its frame every frame while resting, as before.)
drive.SLEEP_LOOK = 1 -- seconds between the frames' looks while it rests on the timer
drive.asleep, drive.dueAt, drive.padOn = false, 0, false
drive.timers, drive.early = 0, 0 -- (timers asked and not come yet; how many last ones came before their time)
function drive.Rouse(why)
	if not drive.asleep then return end
	-- (Its last frame now, as the rest frame kept it every frame: a wake's
	-- first step eases from here (Freshen), not from its last look. The time
	-- since that look counts toward the full look, drive.Step.)
	local now = GetTime()
	drive.asleep, drive.roused, drive.rousedGap = false, true, now - (drive.lastAt or now)
	drive.lastAt = now
	poller:Show()
	if ns.NoteLoopWake then ns.NoteLoopWake("Shoulder Cam driver", why) end
end
-- (One function each, made once: hooks and the timer.)
function drive.RouseZoom() if drive.asleep then drive.Rouse("zoom") end end
-- (Our own camera calls: only those that zoom or jump the view. The turns
-- (MoveViewLeft...) come many a second while a camera of ours plays.)
drive.ZOOM_CALLS = { CameraZoomIn = true, CameraZoomOut = true, MoveViewInStart = true, MoveViewOutStart = true,
	SetView = true, ResetView = true }
function drive.RouseOurZoom(name) if drive.asleep and drive.ZOOM_CALLS[name] then drive.Rouse("zoom") end end
-- (drive.MaySleep, drive.Sleep and drive.TimerStep: by the driver, below.)
function drive.HookZoom()
	drive.hooked = true
	for name in pairs(drive.ZOOM_CALLS) do
		if type(_G[name]) == "function" then hooksecurefunc(name, drive.RouseZoom) end
	end
	if type(ns.CallCameraFunction) == "function" then hooksecurefunc(ns, "CallCameraFunction", drive.RouseOurZoom) end
end

-- A Controls tab's switch flipped before the Shoulder Cam or Controls page was ever built (its hooks
-- are registered in the page's lazy body): Turning and Wheel apply at once, as the hooks do.
-- (Once per click: no garbage.)
function ns.ControlSwitchChanged(key)
	if key == TURNING_TAB_KEY or key == ns.WHEEL_ZOOM_TAB_KEY then ns.ApplyShoulderCam() end
end
function ns.ApplyShoulderCam()
	if not ns.db then
		return
	end
	-- (Called from anywhere but the driver's own look while resting: a change,
	-- wake, and your size and the view's width afresh. The look: compared only.)
	if drive.checking then
		sizes.Recheck()
	else
		Wake()
		sizes.Forget()
	end
	local yours = ns.db.shoulderCamYours
	drive.tilt.k, drive.tilt.ours = 0, nil -- (no tilt written below: none for Frames follow you either)
	-- (Turning with the Shoulder Cam off: one of its two turns ticked, its tab on, 2026-12-22.)
	local turnAlone = not ShoulderOn() and (ns.db.shoulderCamTalkTurn or ns.db.shoulderCamTargetTurn) and TurnAllowed() and true or false
	-- (Turning on its own asks the notice too, once: a turn ticked, its tab and the page on.)
	if not ns.db.shoulderCamNoticed and not ShoulderOn() and (ns.db.shoulderCamTalkTurn or ns.db.shoulderCamTargetTurn)
		and not ns.IsSuspended() and ns.Setting(TURNING_TAB_KEY) ~= false and ns.Setting("cameraControls") ~= false then
		AskNotice(true)
	end
	if ShoulderOn() and not ns.db.shoulderCamNoticed then
		AskNotice() -- (nothing written till it's answered)
	elseif ShoulderOn() then
		QuietWarning()
		yours = yours or {}
		ns.db.shoulderCamYours = yours
		-- (DialogueUI's camera sets the same offset for its talks, and puts
		-- back what it found: hands off till it's done. Support/DialogueUI.lua.)
		if not (ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn())) then
			-- (Gamepad UI on (Forever): our temp 0 over the game's temp 1,
			-- drive.pad above; a 0 written before it switched on goes back to
			-- yours under it. The game's own temp keeps Reduce at 0 there.)
			if drive.pad.Hold(true) then
				GiveBack(yours, "CameraKeepCharacterCentered")
			else
				Write(yours, "CameraKeepCharacterCentered", "0")
			end
			Write(yours, "CameraReduceUnexpectedMovement", "0")
			Write(yours, "test_cameraOverShoulder", ShoulderValue())
			drive.wroteBlend = blend -- (how far in it's written: Settled)
			-- Vertical offset (shoulderCamHeight): the game's tilt, its pad
			-- from 0.4 (the game's) down to 0.2, the lowest it put you (rule
			-- forever.dynamicpitch.pad-curve: 19% of the screen lower at 15
			-- yards, 13% at 8, 3% at 4). Given back at 0.
			-- In and out with the sideways offset since 2026-12-09 (the
			-- checkup of a606a8f4: given back at once on a pause, it slid you
			-- up in the game's 0.2 s while the offset took Off and on again
			-- takes): the pad eased by the same share (blend) from the pad
			-- that sits you where the tilt off would (tilt.OffPad), and the
			-- tilt off only once all the way out. Written each POLL while it
			-- eases (ApplyShoulderCam), each write a glide of the game's own
			-- (rule forever.dynamicpitch.write-glide). Cost: a table look for
			-- the pad's words, no string made per call.
			-- (Our cameras ease it out with the offset over their own time
			-- too (the user, 2026-12-10: "when starting a cam the new vertical
			-- offset is not smooth"); only our death camera gives it back at
			-- once (drive.tilt.Cuts, "Flight eases, death cuts"). After that
			-- one, it eases back in from the tilt-off pad over what's left of
			-- the offset's way in (drive.tilt.Share): a short camera, the
			-- offset 84% in still, came back at pad 0.23 in one write, run q878e.)
			local height = ns.ShoulderFormOffsets().height -- (your form's own, or the page's)
			-- (The welcome window's demo with the Shoulder Cam off shows the
			-- default's 25%, not a 0 of yours from before it: the user,
			-- 2026-12-10. On anyway: yours, as its side. Cost: none past a demo.)
			if demo and not ns.Setting("shoulderCam") then height = ns.DEFAULTS.shoulderCamHeight or 0 end
			local k = drive.tilt.Share(blend, paused and drive.tilt.Cuts(paused))
			k = k * k * (3 - 2 * k)
			-- (k and height kept for Frames follow you's drop, drive.tilt.Lift.)
			drive.tilt.k, drive.tilt.height = k, height
			-- (wrote forgotten: each POLL reads the pad back, as before, so a
			-- write from outside is caught.)
			drive.tilt.wrote = nil
			drive.tilt.ours = height ~= 0 and (k > 0 or not paused)
			if drive.tilt.ours then
				Write(yours, "test_cameraDynamicPitch", "1")
				drive.tilt.WritePad(yours, height, k)
			else
				drive.tilt.GiveBack(yours, height) -- (paused: the pad kept at the off pad)
			end
			-- (And the wheel's zoom spread over frames while the tilt's on: it
			-- jumps to each notch's end at once otherwise. Core.lua.)
			if ns.WantSmoothZoom then ns.WantSmoothZoom(height ~= 0 and (k > 0 or not paused)) end
			-- (Wheel Zoom: its own, asked below, on or off with the Shoulder Cam.)
			-- (The strengths at 0 before the focus goes on, so it can't snap.)
			if TalkOn() then
				SetTalkShare(yours, talk.share)
				Write(yours, talk.enable, "1")
			else
				talk.share = 0
				GiveBack(yours, talk.enable, talk.yawCVar, talk.pitchCVar)
			end
			-- (The same for the enemy focus: at 0 before it goes on.)
			if AimOn() then
				-- (Range Vision's lean lets go first: its values aren't yours.)
				if ns.RangeLeanOff then ns.RangeLeanOff() end
				SetAimShare(yours, aim.share)
				Write(yours, aim.enable, "1")
			else
				aim.share, aim.softHeld = 0, nil
				GiveBack(yours, aim.enable, aim.yawCVar, aim.pitchCVar)
				SoftHold(yours, false)
			end
		end
		drive.offset, drive.turn = true, false
		DriveShown()
	else
		-- (Turning on its own, 2026-12-22: its two focus settings stay ours below, and its
		-- turns keep easing: drive.turn. The rest of ours is given back.)
		if not turnAlone then CloseNow("Shoulder Cam off") end
		drive.pad.Hold(false) -- (the gamepad UI's centering the game's again)
		SyncGameEscape() -- (off: Escape the game's again)
		if ns.WantSmoothZoom then ns.WantSmoothZoom(false) end
		drive.offset = false
		blend, blendAt = 0, nil -- (none of it in now: on again, it eases in from the middle. B165)
		drive.turn = turnAlone
		if turnAlone then
			QuietWarning()
			yours = yours or {}
			ns.db.shoulderCamYours = yours
			if not (ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn())) then
				if TalkOn() then
					SetTalkShare(yours, talk.share)
					Write(yours, talk.enable, "1")
				else
					talk.share = 0
					GiveBack(yours, talk.enable, talk.yawCVar, talk.pitchCVar)
				end
				if AimOn() then
					if ns.RangeLeanOff then ns.RangeLeanOff() end
					SetAimShare(yours, aim.share)
					Write(yours, aim.enable, "1")
				else
					aim.share, aim.softHeld = 0, nil
					GiveBack(yours, aim.enable, aim.yawCVar, aim.pitchCVar)
					SoftHold(yours, false)
				end
			end
		end
		DriveShown()
		if yours then
			-- (The soft target and outlines are protected in fights: a SetCVar
			-- there is an ADDON_ACTION_BLOCKED. Kept in yours and given back as
			-- the fight ends, not dropped: the game saves them, so they'd stay
			-- yours no more for good. Audit 2026-11-22.)
			local fight = InCombatLockdown()
			local left = false
			for cvar, value in pairs(yours) do
				if turnAlone and (cvar == talk.enable or cvar == talk.yawCVar or cvar == talk.pitchCVar
					or cvar == aim.enable or cvar == aim.yawCVar or cvar == aim.pitchCVar
					or aim.soft[cvar] ~= nil or aim.outline[cvar] ~= nil) then
					-- (Turning's: it still holds them.)
				elseif Same(GetCVar(cvar), value) and not ns.PAD_LAID[cvar] then
					yours[cvar] = nil
				elseif fight and (aim.soft[cvar] ~= nil or aim.outline[cvar] ~= nil) then
					left = true
				else
					ns.Log("cvar", ("Shoulder Cam: %s back to %s"):format(cvar, value))
					SetCVar(cvar, value)
					yours[cvar] = nil
				end
			end
			if left then
				ns.Log("cvar", "Shoulder Cam off in a fight: soft target given back once the fight ends")
				aim.offWaiter = aim.offWaiter or CreateFrame("Frame")
				aim.offWaiter:RegisterEvent("PLAYER_REGEN_ENABLED")
				aim.offWaiter:SetScript("OnEvent", function(self)
					self:UnregisterAllEvents()
					if not ShoulderOn() then ns.ApplyShoulderCam() end
				end)
			elseif not turnAlone then
				ns.db.shoulderCamYours = nil
			end
		end
	end
	-- (Wheel Zoom: its own tab and the Controls page, not the Shoulder Cam's switch or its pause (its
	-- Show in row, a mount, a roof): a player's scroll and Camera speed went off on a mount,
	-- 2026-12-22, B123. Armed here on every look and every change, as it always was: only a change does
	-- anything.)
	if ns.WantWheelZoom then ns.WantWheelZoom(ns.WheelZoomWanted()) end
	if UpdateFollow then UpdateFollow() end
	-- (On or off: selecting yourself goes by it, its look at once. 2026-12-03.)
	if drive.offset ~= drive.selfOn then
		drive.selfOn = drive.offset
		if drive.SelfSoon then drive.SelfSoon("the Shoulder Cam on or off") end
	end
end
-- (A safety stop: off at once, the demo too, your settings back. ns.Resume
-- calls ApplyShoulderCam again.)
ns.OnSafetyStop(function()
	demo = nil
	ns.ApplyShoulderCam()
end)

-- (Picks up pauses, and the page's sliders and ticks, a moment later; the
-- offset follows your zoom every frame in between.)
local waited = 0
-- The welcome window's See it first test (ShowMe.lua's "shoulder"): the
-- Shoulder Cam on for a few seconds whatever its setting, wherever you are:
-- it eases in over your shoulder, swaps sides once (at Swap takes' pace),
-- then eases back out ("demo", a pause) and stops. Nothing saved changes:
-- the side swaps on the demo's own, and with the setting off your camera
-- settings come back after as they do whenever it goes off (a reload in the
-- middle too: shoulderCamYours). Picking it is the one-time question's yes.
local DEMO_IN, DEMO_SWAP_AT, DEMO_OUT_AT = 0.9, 2.2, 5.2 -- seconds from the start
function ns.ShoulderCamDemoBlocked()
	if ns.IsSuspended() then return L["Cinematic is stopped for this session: /cine resume starts it again."] end
	if InCombatLockdown() then return L["Not in a fight: try it once the fight ends."] end
	local who = ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam")
	if who == "DynamicCam" then
		return L["Another addon (DynamicCam) is running a shoulder camera, so the Shoulder Cam stays off."]
	elseif who then
		-- (Controller Forever's camera views: a row on Addons > Conflicts.)
		return L["%s's camera view is on, so the Shoulder Cam stays off. Addons > Conflicts can change that."]:format(who)
	end
end
function ns.ShoulderCamDemo()
	if demo or ns.ShoulderCamDemoBlocked() or not ns.db then return false end
	if ns.ShoulderCamAgree then ns.ShoulderCamAgree() end
	-- (Always the right shoulder first, the default, then the left: user,
	-- 2026-11-15. Your own side's untouched, and back after if it's on.)
	demo = { side = "right", swapTo = "left", began = GetTime() }
	ns.Log("shoulder", "demo: starts (the welcome window's test)")
	ns.ApplyShoulderCam()
	return true
end
function ns.ShoulderCamDemoRunning() return demo ~= nil end
-- (Ended early, Stop: eased out as at its end.)
function ns.StopShoulderCamDemo()
	-- (With the Shoulder Cam on anyway: no glide out and back in, just back
	-- to your side at Swap takes' pace: the first run, 2026-11-15.)
	if demo and ns.Setting("shoulderCam") then
		demo = nil
		ns.Log("shoulder", "demo: done, back to your side")
		ns.ApplyShoulderCam()
		return
	end
	if demo and not demo.ending then
		demo.ending = true
		ns.ApplyShoulderCam()
	end
end
local function DemoTick()
	if not demo then return end
	local at = GetTime() - demo.began
	if not demo.swapped and at >= DEMO_SWAP_AT then
		demo.swapped, demo.side = true, demo.swapTo
	end
	if not demo.ending and at >= DEMO_OUT_AT then
		ns.StopShoulderCamDemo()
		if not demo then return end
	end
	-- (All the way back out, or stuck past its time: done.)
	if demo.ending and (blend <= 0 or at >= DEMO_OUT_AT + 4) then
		demo = nil
		ns.Log("shoulder", "demo: done")
		ns.ApplyShoulderCam()
	end
end
ns.SHOULDER_DEMO_SECONDS = DEMO_OUT_AT + DEMO_IN + 1

-- The offset's part of an awake frame of the driver (below, after the frames
-- that follow you): the poller's every frame till 2026-12-02.
local function OffsetStep(elapsed)
	SyncGameEscape()
	DemoTick()
	TalkTick(elapsed)
	AimTick(elapsed)
	waited = waited + elapsed
	if waited >= POLL then
		waited = 0
		ns.ApplyShoulderCam()
		return
	end
	local yours = ns.db and ns.db.shoulderCamYours
	-- (Paused but still easing out: on, till it's all the way back.)
	if paused and blend <= 0 or not yours or ns.shoulderTestHold
		or (ns.DialogueUICameraOn and ns.DialogueUICameraOn()) then
		return
	end
	local value = ShoulderValue(true)
	if math.abs((tonumber(OffsetSetting()) or 0) - tonumber(value)) >= OFFSET_STEP then
		Write(yours, OFFSET_CVAR, value)
	end
	drive.tilt.Step(yours)
end

-- Turning's part of an awake frame while the Shoulder Cam itself is off (drive.turn): the
-- two turns' easing and the look every POLL, no offset written. (Cost: two small ticks a
-- frame while a turn eases; resting between, Settled.)
local function TurnStep(elapsed)
	SyncGameEscape()
	TalkTick(elapsed)
	AimTick(elapsed)
	waited = waited + elapsed
	if waited >= POLL then
		waited = 0
		ns.ApplyShoulderCam()
	end
end

-- The swap shoulders key: a button its key binding clicks, bound on the
-- Shoulder Cam page or in the game's Key Bindings (Bindings.xml, since
-- 2026-11-15). Its name's fixed, as Bindings.xml names it (the dev copy's
-- was CinematicDevShoulderSwapButton before: bound again once there).
ns.OnLanguage(function()
	_G["BINDING_NAME_CLICK CinematicShoulderSwapButton:LeftButton"] = L["Swap shoulders (Shoulder Cam)"]
end)
local swap = CreateFrame("Button", "CinematicShoulderSwapButton", UIParent)
swap:RegisterForClicks("AnyDown")
swap:SetScript("OnClick", function()
	if not ns.db then
		return
	end
	ns.db.shoulderCamSide = ns.db.shoulderCamSide == "left" and "right" or "left"
	ns.ApplyShoulderCam()
	if ns.RefreshOptions then ns.RefreshOptions() end
end)
local SWAP_ACTION = "CLICK " .. swap:GetName() .. ":LeftButton"
ns.ShoulderSwapButton = swap -- (ShoulderCamTest.lua's "today" run presses it)

-- The on/off key (Bindings.xml CINEMATIC_SHOULDERCAM, 2026-11-16): flips the
-- page's Enable switch, as clicking it does (the one-time question included).
local TOGGLE_ACTION = "CINEMATIC_SHOULDERCAM"
ns.OnLanguage(function()
	_G.BINDING_NAME_CINEMATIC_SHOULDERCAM = L["Toggle Shoulder Cam"]
end)
function Cinematic_ToggleShoulderCam() -- luacheck: ignore 111 (the key binding's global)
	local db = ns.db
	if not db or not ns.ShoulderCamUnlocked() then return end
	db.shoulderCam = not db.shoulderCam
	ns.ApplyShoulderCam()
	ns.Print((db.shoulderCam and L["%s on"] or L["%s off"]):format(L["Shoulder Cam"]))
	if ns.RefreshOptions then ns.RefreshOptions() end
end

-- Frames follow you (shoulderCamFrames): with you off to one side, the cast
-- bar and the Personal Resource Display slide over with you. Where you are
-- on screen can't be read (plates can't be measured), so it's worked out:
-- the game's offset now (test_cameraOverShoulder, 0 while paused) over the
-- camera's distance, as a share of half the screen's width at its field of
-- view (ns.ShoulderViewWidth). Right shoulder: you're left of the middle.
-- Measured with your chat bubble (Run 3): it holds for a standard model.
-- shoulderCamFramesStrength scales it.
-- A frame on a nameplate stays (retail's PRD on your own plate already
-- follows you), and of a chain (cast bar on the PRD, the PRD on the cooldowns:
-- Forever, Run 1) only the first of ours moves; the rest ride along. Points are kept as the game set them and
-- given back with the slide added; when the game sets them again (its
-- layout, Edit Mode), that's taken as their place from then on. Nothing
-- moves while Edit Mode is open, nor a protected frame in a fight (one
-- that a portrait hangs on: it holds still and catches up after). The
-- player, target and focus frames aren't offered: the game locks them in
-- every fight (tested on retail, 2026-11-13: /cine debug shoulder lock).
-- Which follow is the player's pick, a setting each (shoulderCamFollow<key>,
-- all on by default); one not picked that hangs on a picked
-- one still rides along with it.
local FOLLOW_GROUPS = {
	{ key = "shoulderCamFollowCast", frames = { "PlayerCastingBarFrame", "CastingBarFrame",
		"GamepadPlayerCastingBarFrame" } },
	{ key = "shoulderCamFollowPRD", frames = { "PersonalResourceDisplayFrame", "CinematicPersonalResource" } },
	-- (The swing timers, main hand, off hand and ranged: Edit Mode's, often
	-- chained one under the other, so the first slides the rest.)
	{ key = "shoulderCamFollowSwing", frames = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame",
		"SwingTimerRangedFrame" } },
	-- (Range Hint's mark under you, Visions/RangeHint.lua: the user, 2026-11-25.)
	-- (gate: only with Range Hint on; off, it's left where it is.)
	{ key = "shoulderCamFollowRangeHint", frames = { "CinematicRangeHint" },
		gate = function() return ns.RangeHintOn and ns.RangeHintOn() end },
	{ key = "shoulderCamFollowEssential", frames = { "EssentialCooldownViewer" } },
	{ key = "shoulderCamFollowUtility", frames = { "UtilityCooldownViewer" } },
	{ key = "shoulderCamFollowBuffIcons", frames = { "BuffIconCooldownViewer" } },
	{ key = "shoulderCamFollowBuffBars", frames = { "BuffBarCooldownViewer" } },
	-- (The proc alerts round the middle (Lava Surge's curves...): not protected.
	-- SpellActivationOverlay's frame stands in for the game's, the user,
	-- 2026-11-30: Support/SpellActivationOverlay.lua.)
	-- DaylightUI's proc alerts stand in for them too (the user, 2026-12-01):
	-- their holder only, its aura layer is anchored to it (Support/DaylightUI.lua).
	{ key = "shoulderCamFollowSpellAlerts", frames = { "SpellActivationOverlayFrame",
		"SpellActivationOverlayContainerFrame", "DaylightUIProcs" } },
	-- (The game's loss of control alert, "Feared 1.5 seconds": user, 2026-11-18.)
	{ key = "shoulderCamFollowLossOfControl", frames = { "LossOfControlFrame" } },
	-- (The game's floating combat text about you, "-26", "<3 Combo Points>":
	-- user, 2026-11-18. No frame to move: the game places each message
	-- itself as it climbs, so it's slid as it's placed, below.)
	{ key = "shoulderCamFollowCombatText", frames = {} },
	-- (The same on WoW Forever, where the game's text can't be moved: hidden,
	-- and a copy that looks the same drawn at your spot (Style/SelfTextStyle.lua,
	-- which asks ns.ShoulderTextFollows and ns.ShoulderTextSpot). Who had
	-- Frames follow you on before it came keeps theirs unticked (Migrations.lua's
	-- FollowTextKeep). While the Text on You page draws it, that page has its
	-- place: free says no then. The user, 2026-12-13: without the Style page.)
	{ key = "shoulderCamFollowSelfText", frames = {},
		free = function() return not (ns.SelfTextPageDraws and ns.SelfTextPageDraws()) end },
	-- (Craft Vision's hands and rings, Dev/CraftVision.lua, the user 2026-12-23: no frame; it draws round
	-- where you stand and asks ns.ShoulderCraftSpot, as Text on You does.)
	{ key = "shoulderCamFollowCraftVision", frames = {} },
}
local FOLLOW_EASE = 12     -- how quickly the frames catch up (per second; the game eases over in ~0.3 s)
local FOLLOW_MAX = 0.3     -- never more than this share of the screen's width
local FOLLOW_MIN_ZOOM = 3 -- (closer, as this: in a 2026-11-07 recording at ~1.5 yards the bar went
                           -- to where your head-top is, well past your body; first person has no side)
local followed = {}        -- frame -> { points = the game's, ours = what we put on, shift = ours in UI units }
local followShift = 0      -- the slide now (UIParent units, + right) of the HUD frame held back the most, to
                           -- report (each frame's own: its entry's slide, easing to its stop: drive.side)
-- Height (shoulderCamFramesHeight, UI units, + up): the picked frames lifted
-- together, each with its own on top (<key>Height), while the camera's over
-- your shoulder; share eases 0 to 1 and back with it. A frame riding along on
-- another gets only its own (the one it rides on brings the rest).
-- Each frame also has its own Left/right (<key>Across, UI units, + right on the
-- right shoulder): mirrored with the side (mirror, -1 left to 1 right, eased
-- as the camera swaps), so a layout holds on both shoulders (user, 2026-12-11).
-- Every frame goes from its own place, never another's (user, 2026-12-11:
-- "all elements should be based off a default anchor point not each other"):
-- one riding on another gets that one's own Height and Left/right taken back
-- off (ridesOn), and the PRD no longer lines up under the cast bar (it did
-- from 2026-11-15).
-- (tilt: Vertical offset's drop, UI units, eased to drive.tilt.Lift; with
-- the master height, so on the frames that move, not those riding along.)
local followLift = { share = 0, tilt = 0, mirror = 1, on = 0 } -- (on: the tilt's part as last put on the frames)
-- (Each group's own setting names, made once: a look read them by joining
-- strings, a frame each.)
local HEIGHT_KEY, ACROSS_KEY = {}, {}
for _, group in ipairs(FOLLOW_GROUPS) do
	HEIGHT_KEY[group.key], ACROSS_KEY[group.key] = group.key .. "Height", group.key .. "Across"
end
-- Resting while steady: with every frame at its place, nothing easing and the
-- camera's offset, zoom and your target as the last full look saw them, the
-- follower looks again only REST_LOOK apart (settings, your model's size). A
-- followed frame moved by anyone (its SetPoint, ClearAllPoints or
-- SetAllPoints, hooked: ours aside, placing) wakes it on the next frame. It
-- read every frame's anchors every frame for nothing standing still: 0.167
-- ms a frame, a quarter of our time, run q335a 2026-12-02.
-- Looking on hooks (the user, 2026-12-02: "Hooks-only look"): what each
-- frame hangs on and whether it's still where it was put are kept from look
-- to look, worked out again only for what a hook saw moved. They were
-- ~0.2 of a look's 0.27 ms, 4 looks a second (run q240f). dirty: a followed
-- frame moved by anyone since its last look (its points read again then);
-- rewalk: a frame of a chain moved, the picks changed, a frame newly found
-- or a fight started or ended (what hangs on what, worked out afresh). The
-- hooks fired 0 times in 20 s standing still (run qa801).
local followRest = { steady = false, moved = false, nextLook = 0, placing = false,
	hooked = setmetatable({}, { __mode = "k" }), REST_LOOK = 0.25, marks = 0,
	dirty = setmetatable({}, { __mode = "k" }), rewalk = true, unhooked = setmetatable({}, { __mode = "k" }),
	unhookedChain = false,
	free = 0 } -- (the slide of the frames on your body, never stopped: drive.side)
function followRest.MarkMoved(frame)
	followRest.marks = followRest.marks + 1
	if not followRest.placing then
		followRest.moved, followRest.rewalk = true, true
		if frame then followRest.dirty[frame] = true end
		-- (Resting on its timer: the frame's loop back for the look. 2026-12-03.)
		if drive.asleep then drive.Rouse("a followed frame moved") end
	end
end
-- (A frame a followed one hangs on, moved: which one moves may change; the
-- next look works it out. Not a wake: a look did that before, REST_LOOK on.)
function followRest.MarkChain()
	if not followRest.placing then followRest.rewalk = true end
end
-- (/cine debug perf 12: how often the hooks fired, ours and anyone's, and
-- how many frames are hooked.)
function ns.ShoulderFollowMarks()
	local hooked = 0
	for _ in pairs(followRest.hooked) do hooked = hooked + 1 end
	return followRest.marks, hooked
end
-- (Every way a frame's points are set or moved, where the client has it.)
local MOVE_METHODS = { "SetPoint", "ClearAllPoints", "SetAllPoints", "ClearPoint", "AdjustPointsOffset",
	"SetPointsOffset", "ClearPointsOffset" }
-- (chain: a frame a followed one hangs on, not followed itself.)
-- The game's own stacks (the cast bar, swing timers and Cooldown Manager rows left in their default place):
-- as one is laid out again, every frame in it goes back on the game's place. Laid out in the game's own update
-- while our loop sleeps, the loop it wakes first runs on the next frame, so they were drawn there for one: a
-- flicker the whole slide wide (run q76ea, 2026-12-13: 8 of 8 layouts asleep, 0 of 8 awake). So the look comes
-- as the layout ends (AtOnce, below). Hooked once a frame follows; a lookup or two a frame newly found.
function followRest.Laid() followRest.AtOnce() end
function followRest.HookStacks()
	for _, name in ipairs({ "BottomManagedFrameContainer", "PlayerBottomManagedFrameContainer" }) do
		local stack = _G[name]
		for i = 1, 2 do
			local at = type(stack) == "table" and (i == 1 and stack or stack.BottomManagedLayoutContainer)
			if type(at) == "table" and type(at.Layout) == "function" and not followRest.hooked[at] then
				followRest.hooked[at] = "stack"
				pcall(hooksecurefunc, at, "Layout", followRest.Laid)
			end
		end
	end
end
function followRest.Hook(frame, chain)
	local was = followRest.hooked[frame]
	if was == true or (was and chain) then return end
	followRest.hooked[frame] = not chain or "chain"
	local mark = chain and followRest.MarkChain or followRest.MarkMoved
	local set = false
	for _, method in ipairs(MOVE_METHODS) do
		if type(frame[method]) == "function" and pcall(hooksecurefunc, frame, method, mark) and method == "SetPoint" then
			set = true
		end
	end
	-- (Its SetPoint not hooked: looked at in full every look, as before.)
	if not set then
		if chain then followRest.unhookedChain = true else followRest.unhooked[frame] = true end
	end
	if not chain then followRest.HookStacks() end
end
-- (What a full look goes by that can change from one frame to the next.)
-- (The tilt's share and Vertical offset too: the frames' drop follows them.)
function followRest.Inputs()
	return Zoom(), OffsetSetting(),
		UnitIsUnit and ns.Flag(UnitIsUnit("target", "player")) or false, drive.tilt.k, drive.tilt.height
end
function followRest.Note()
	followRest.zoom, followRest.offset, followRest.self, followRest.k, followRest.height = followRest.Inputs()
end
function followRest.Same()
	local zoom, offset, self, k, height = followRest.Inputs()
	return zoom == followRest.zoom and offset == followRest.offset and self == followRest.self
		and k == followRest.k and height == followRest.height
end

local function EditModeOpen()
	local editMode = _G.EditModeManagerFrame
	return editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive()) or false
end

-- A frame's points, or nil if any can't be read plainly (secret, restricted).
-- Whether ReadPoints would give its points (each one readable), without
-- making a table: Mover asks it every frame. (It was ReadPoints itself,
-- thrown away: most of the follower's ~7 KB a frame of garbage with its
-- other reads, 2026-11-30 recordings.)
local function HasPoints(frame)
	local ok, count = pcall(frame.GetNumPoints, frame)
	if not ok or type(count) ~= "number" or count == 0 then return false end
	for i = 1, count do
		local okPoint, point, _, _, x, y = pcall(frame.GetPoint, frame, i)
		if not okPoint or type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then
			return false
		end
	end
	return true
end

-- A frame's points (nil if any can't be read). into: a points table of ours to
-- fill instead of a new one (its point tables reused), left as it was if nil.
local function ReadPoints(frame, into)
	if not HasPoints(frame) then return nil end
	local _, count = pcall(frame.GetNumPoints, frame)
	local points = into or {}
	for i = 1, count do
		local _, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, i)
		local p = points[i]
		if p then
			p[1], p[2], p[3], p[4], p[5] = point, relativeTo, relativePoint, x, y
		else
			points[i] = { point, relativeTo, relativePoint, x, y }
		end
	end
	for i = #points, count + 1, -1 do points[i] = nil end
	return points
end

-- Whether a frame's points are still these (as ReadPoints gave them), read
-- without making a table: the follower asks every frame.
local function StillAt(frame, points)
	if not points then return false end
	local ok, count = pcall(frame.GetNumPoints, frame)
	if not ok or count ~= #points then return false end
	for i = 1, count do
		local okPoint, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, i)
		local want = points[i]
		if not okPoint or point ~= want[1] or relativeTo ~= want[2] or relativePoint ~= want[3]
			or type(x) ~= "number" or type(y) ~= "number"
			or math.abs(x - want[4]) > 0.01 or math.abs(y - want[5]) > 0.01 then
			return false
		end
	end
	return true
end

-- The frames picked now (name -> its group's setting), from FOLLOW_GROUPS'.
-- (Picks not as the last look's: what hangs on what afresh, followRest.rewalk.)
local FOLLOWS, followsWas = {}, {}
local function PickFollows()
	local db = ns.db
	local before = 0
	for name in pairs(FOLLOWS) do
		followsWas[name] = FOLLOWS[name]
		FOLLOWS[name] = nil
		before = before + 1
	end
	for _, group in ipairs(FOLLOW_GROUPS) do
		if db and db[group.key] and (not group.gate or group.gate()) then
			for _, name in ipairs(group.frames) do FOLLOWS[name] = group.key end
		end
	end
	-- (The same picks: as many, each with the same key.)
	local after = 0
	for name, key in pairs(FOLLOWS) do
		after = after + 1
		if followsWas[name] ~= key then followRest.rewalk = true end
	end
	if after ~= before then followRest.rewalk = true end
	for name in pairs(followsWas) do followsWas[name] = nil end
end

-- What a frame hangs on, up its chain of anchors (first points): "plate" if
-- a nameplate (it follows you already), another picked one (it rides
-- along when that one moves: never moved twice), else nil (the screen, or a
-- frame that stays put, as Forever's PRD on EssentialCooldownViewer: Run 1).
-- (A frame's name, kept: it never changes. A look read each anchor's and
-- each followed frame's name every time, 18 a look: the lookbench,
-- 2026-12-02. One that can't be read plainly is asked again next time.)
local frameNames = setmetatable({}, { __mode = "k" })
local function NameOf(frame)
	local name = frameNames[frame]
	if name then return name end
	local ok, got = pcall(frame.GetName, frame)
	if ok and type(got) == "string" and not (issecretvalue and issecretvalue(got)) then
		frameNames[frame] = got
		return got
	end
	return ""
end
-- (What each frame hangs on, worked out once a look: a chained frame's
-- anchors were walked up to three times, once for itself and again as the
-- one another rides on. Emptied as each look starts, FollowStep.)
local hangsSeen = {}
local NOTHING = {} -- (hangsSeen's "hangs on nothing of ours")
local function HangsWalk(frame)
	local at = frame
	for _ = 1, 8 do
		local ok, _, to = pcall(at.GetPoint, at, 1)
		if not ok or type(to) ~= "table" or to == UIParent then return nil end
		local name = NameOf(to)
		if name:find("^NamePlate") or to.UnitFrame or to.namePlateUnitToken then return "plate" end
		if FOLLOWS[name] and to ~= frame then return to end
		followRest.Hook(to, true) -- (moved, what hangs on what's worked out again: looking on hooks)
		at = to
	end
end
local function Hangs(frame)
	local seen = hangsSeen[frame]
	if seen == nil then
		seen = HangsWalk(frame) or NOTHING
		hangsSeen[frame] = seen
	end
	if seen == NOTHING then return nil end
	return seen
end

-- Whether this frame is the one to move: not on a plate, and not riding
-- along with another of ours that moves.
-- (Kept for the look too, with hangsSeen: the cast bar's asked twice.)
local moverSeen = {}
-- (ridesOn: the picked frame this one is carried by when that one is moved,
-- for its own Height and Left/right to be taken back off; false: none. Kept
-- with moverSeen, set by Mover.)
local ridesOn = {}
local function Mover(frame)
	local seen = moverSeen[frame]
	if seen ~= nil then return seen end
	local hangs = Hangs(frame)
	local rides = false
	if hangs == "plate" then
		seen = false
	elseif hangs then
		local placed = HasPoints(hangs)
		seen = not (Hangs(hangs) ~= "plate" and placed)
		if placed then rides = hangs end
	else
		seen = true
	end
	moverSeen[frame], ridesOn[frame] = seen, rides
	return seen
end
-- Whether the frame goes down with Vertical offset's drop: moved itself or
-- riding on one that is, not on a nameplate (drive.tilt.Lowest). (Hangs:
-- kept for the look, no garbage.)
function drive.tilt.Carries(frame)
	return Hangs(frame) ~= "plate"
end

-- The slide's stop beside your player frame (2026-12-13, the user: the Follow
-- HUD's on any layout now, and the player frame can't slide with it: the game
-- locks it in fights). Each of the HUD's frames that moves (HUD, by group;
-- Mover) slides no further than where it, or what rides on it, would touch
-- yours, GAP units short; the rest (Range Vision's mark, the alerts round
-- you, combat text) are on your body, not in its way: they slide all the way
-- (followRest.free). Each stops on its own since 2026-12-13 (the user: the
-- cast bar seemed late): one stop for all, till then, held the cast bar at
-- -100 with you at -200 for the swing timer, 426 wide and see-through, on the
-- game's Modern layout. So one that has stopped can be in another's way: it
-- stops there too (Beside).
-- Your player frame: the game's, by its art (its box is 16 units wider than
-- what's drawn each side, and the swing timers fit in between, run q9859), and
-- another addon's standing in for it (ns.rowStandIns.player). Each counts
-- while it shows, or is only faded and comes up in fights: the stop's then
-- there before the fight.
-- Cost: only in a full look with the camera over your shoulder (4 a second
-- standing still): one rect read for each followed frame and one or two for
-- yours, no garbage; the frames weighed against each other (numbers only)
-- just while one of them is stopped.
-- (at, whose: each HUD frame's own place, four numbers, and its mover's entry;
-- look: this one's number, for which movers have a frame shown.)
drive.side = { GAP = 4, boxes = {}, n = 0, at = {}, whose = {}, look = 0,
	HUD = { shoulderCamFollowCast = true, shoulderCamFollowPRD = true, shoulderCamFollowSwing = true,
		shoulderCamFollowEssential = true, shoulderCamFollowUtility = true, shoulderCamFollowBuffIcons = true,
		shoulderCamFollowBuffBars = true },
	ART = { "FrameTexture", "AlternatePowerFrameTexture", "VehicleFrameTexture" } }
ns.ShoulderSide = drive.side -- (Tools/offline/shoulderfollowmatrix.lua)
-- A frame's left, bottom, right and top in UIParent's units, or nil. (on: the
-- frame whose scale it has, a texture's own frame.)
function drive.side.Rect(region, on)
	local Plain = drive.tilt.Plain
	local ok, left, bottom, width, height = pcall(region.GetRect, region)
	if not ok then return nil end
	left, bottom, width, height = Plain(left), Plain(bottom), Plain(width), Plain(height)
	local okScale, scale = pcall(on.GetEffectiveScale, on)
	scale = okScale and Plain(scale)
	if not (left and bottom and width and height and scale) then return nil end
	scale = scale / UIParent:GetEffectiveScale()
	return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
end
-- One more place not to touch (boxes: four numbers each, n of them, reused).
function drive.side.Add(left, bottom, right, top)
	if not left or right - left < 1 then return false end
	local side = drive.side
	local at, boxes = side.n * 4, side.boxes
	boxes[at + 1], boxes[at + 2], boxes[at + 3], boxes[at + 4] = left, bottom, right, top
	side.n = side.n + 1
	return true
end
function drive.side.Counts(frame)
	if type(frame) ~= "table" or not frame.GetRect or not ns.Flag(frame:IsVisible()) then return false end
	if ns.IsCombatShowOn("player") then return true end
	local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
	alpha = ok and drive.tilt.Plain(alpha)
	return not alpha and not drive.side.HiddenByUs(frame) or alpha and alpha > 0.05 or false
end
-- A frame whose alpha the game won't say (one that has faded by your secret
-- health: nil from then on, run q0e47): our own fade's. Its place in
-- ns.managed kept, so the list is walked only when that has changed.
function drive.side.HiddenByUs(frame)
	local managed, side = ns.managed, drive.side
	local entry = managed and side.managedAt and managed[side.managedAt]
	if not entry or entry.frame ~= frame then
		entry = nil
		for i = 1, managed and #managed or 0 do
			if managed[i].frame == frame then entry, side.managedAt = managed[i], i break end
		end
	end
	return entry ~= nil and entry.alpha == 0 and not entry.manaSecret
end
-- Your player frame's places now (into boxes).
function drive.side.Find()
	local side, frame = drive.side, _G.PlayerFrame
	side.n = 0
	if side.Counts(frame) then
		local art, drawn = frame.PlayerFrameContainer, false
		if type(art) == "table" then
			for _, name in ipairs(side.ART) do
				local texture = art[name]
				if type(texture) == "table" and texture.GetRect and ns.Flag(texture:IsVisible()) then
					drawn = side.Add(side.Rect(texture, art)) or drawn
				end
			end
		end
		if not drawn then side.Add(side.Rect(frame, frame)) end
	end
	local standIns = ns.rowStandIns and ns.rowStandIns.player
	if standIns then
		for _, name in ipairs(standIns) do
			local own = _G[name]
			if side.Counts(own) then side.Add(side.Rect(own, own)) end
		end
	end
	return side.n
end
-- What carries a HUD frame, and how far it is from its own place (onto its
-- entry): mover, the entry of the one that moves it (itself, if it does), nil
-- for none (on a plate, or riding on a frame on your body, which never
-- stops); on and raised, its shift and lift and those of the ones it rides on.
function drive.side.Carried(frame, entry)
	local on, raised, at, mover = 0, 0, frame, nil
	for _ = 1, 8 do
		local its = followed[at]
		if its then on, raised = on + its.shift, raised + (its.lift or 0) end
		if not mover and Mover(at) then mover = its end
		at = Hangs(at)
		if not at or at == "plate" then break end
	end
	entry.mover, entry.on, entry.raised = mover and drive.side.HUD[mover.key] and mover or nil, on, raised
end
-- Whether a hidden cast bar comes up with your next cast: not one another
-- addon has put away, its unit or its cast events taken or its parent hidden.
function drive.side.Comes(bar)
	local parent = bar:GetParent()
	return bar.unit ~= nil and ns.Flag(bar:IsEventRegistered("UNIT_SPELLCAST_START")) and parent ~= nil
		and ns.Flag(parent:IsShown())
end
-- Where the game will put a hidden cast bar left in its default position, of
-- this width and height: nil for one moved in Edit Mode, or locked to your
-- player frame, which is where it will be. It has no place till your first cast
-- and an old one after it, but the game's stack always has it on top of what's
-- shown (ManagedFrameSystem.lua, the lowest layoutIndex of all; its own spacing
-- and padding: 18 over the swing timer in run qe0e0). Frames of the stack we
-- slid don't move the stack itself.
function drive.side.Stacked(bar, width, height)
	local stack = _G.BottomManagedFrameContainer
	if not stack or not bar.isBottomManagedFrame or bar.ignoreFramePositionManager or not bar.IsInDefaultPosition
		or not bar:IsInDefaultPosition() then return nil end
	local left, bottom, right, top = drive.side.Rect(stack, stack)
	if not left then return nil end
	local middle = (left + right) / 2
	bottom = top + (top - bottom > 0.5 and stack.spacing or 0) + (bar.bottomPadding or 0)
	return middle - width / 2, bottom, middle + width / 2, bottom + height
end
-- Each mover's stop (its entry's stop, slide all the way before this): slide,
-- or less of it. across, share: the side and how far in, for what a frame's
-- Left/right adds. A frame's own place is where it is less what's on it; only
-- one clear of yours there can be stopped by it: one over it to start with (a
-- layout of the player's) slides as it is.
-- Of what a mover carries, the frames shown; with none shown, the hidden
-- ones' places: a cast bar's stop is there before the cast. Your cast bar
-- counts hidden too, whatever else is shown (Comes): riding on a narrower PRD
-- it made both shift as each cast began (2026-12-13).
-- master: all frames' height this look. Each is weighed at the height it's
-- about to get, not the one it has: a cast bar the game just placed was clear
-- above your frame, then dropped beside it and glided back (run qbccb).
function drive.side.Stop(slide, across, share, master)
	local side = drive.side
	if slide == 0 or side.Find() == 0 then return end
	local db, boxes, gap = ns.db, side.boxes, side.GAP
	local count, held, hidden = 0, false, false
	side.look = side.look + 1
	for pass = 1, 2 do
		for name, key in pairs(FOLLOWS) do
			local frame = side.HUD[key] and _G[name]
			local entry = frame and followed[frame]
			local use = false
			if entry and pass == 1 then
				side.Carried(frame, entry)
				entry.shown = ns.Flag(frame:IsVisible()) and true or false
				use = entry.mover and entry.shown
				if entry.mover and not entry.shown then hidden = true end
			elseif entry then
				use = entry.mover and not entry.shown
				if use and key == "shoulderCamFollowCast" then
					use = side.Comes(frame)
				else
					use = use and entry.mover.seen ~= side.look
				end
			end
			if use then
				local left, bottom, right, top = side.Rect(frame, frame)
				if left and right - left >= 1 then
					local mover, on, raised = entry.mover, entry.on, entry.raised
					if pass == 2 and key == "shoulderCamFollowCast" then
						local l, b, r, t = side.Stacked(frame, right - left, top - bottom)
						-- (Its own place, with nothing of ours on it.)
						if l then left, bottom, right, top, on, raised = l, b, r, t, 0, 0 end
					end
					-- (Just come up: at its stop at once, no glide there. A cast bar's hidden
					-- place isn't the cast's: the game stacks it afresh, 29 higher in run qe0e0.)
					if pass == 2 then
						if mover.seen ~= side.look then mover.down = true end
					else
						if mover.down then mover.down, mover.slide = false, nil end
						mover.seen = side.look
					end
					left, right = left - on, right - on
					local up = (master + (db[HEIGHT_KEY[key]] or 0)) * share - raised
					bottom, top = bottom + up, top + up
					local own = ((db[ACROSS_KEY[key]] or 0) + (db.shoulderCamFramesAcross or 0)) * across * share
					for i = 0, side.n - 1 do
						local yoursLeft, yoursRight = boxes[i * 4 + 1], boxes[i * 4 + 3]
						if bottom < boxes[i * 4 + 4] and top > boxes[i * 4 + 2] then
							if slide < 0 and left >= yoursRight then
								mover.stop = math.max(mover.stop, math.min(0, yoursRight + gap - left - own))
							elseif slide > 0 and right <= yoursLeft then
								mover.stop = math.min(mover.stop, math.max(0, yoursLeft - gap - right - own))
							end
						end
					end
					held = held or mover.stop ~= slide
					local at = count * 4
					side.at[at + 1], side.at[at + 2], side.at[at + 3], side.at[at + 4] = left + own, bottom, right + own, top
					count = count + 1
					side.whose[count] = mover
				end
			end
		end
		if not hidden then break end
	end
	if held and count > 1 then side.Beside(slide, count) end
end
-- One that has stopped, in the way of one beside it that goes on: that one
-- stops with it, GAP short of it, or as near as their own places have them.
-- Only frames side by side there (at one height, clear of each other): rows
-- above and below don't hold each other, nor do two the player has overlapping.
-- (Again until none changes: a third may stop at the second.)
function drive.side.Beside(slide, count)
	local side = drive.side
	local at, whose, gap = side.at, side.whose, side.GAP
	for _ = 1, count do
		local changed = false
		for i = 0, count - 2 do
			for j = i + 1, count - 1 do
				-- (A unit's overlap is a rounding, not one over the other.)
				if whose[i + 1] ~= whose[j + 1] and at[i * 4 + 2] < at[j * 4 + 4] - 1 and at[j * 4 + 2] < at[i * 4 + 4] - 1 then
					local l, r = i, j
					if at[i * 4 + 1] > at[j * 4 + 1] then l, r = j, i end
					local apart = at[r * 4 + 1] - at[l * 4 + 3]
					if apart >= -1 then
						local left, right = whose[l + 1], whose[r + 1]
						local nearest = left.stop - math.max(0, apart - gap)
						if right.stop < nearest - 0.01 then
							if slide < 0 then right.stop = nearest else left.stop = right.stop + math.max(0, apart - gap) end
							changed = true
						end
					end
				end
			end
		end
		if not changed then return end
	end
end

-- (shift across, lift up, in UI units. False: not moved, a protected frame in a fight.)
local function Place(frame, entry, shift, lift)
	if ns.Flag(frame:IsProtected()) and InCombatLockdown() then return false end
	lift = lift or 0
	local scale = UIParent:GetEffectiveScale() / math.max(0.01, frame:GetEffectiveScale())
	followRest.placing = true -- (ours: not a move that wakes the follower)
	frame:ClearAllPoints()
	for _, p in ipairs(entry.points) do
		frame:SetPoint(p[1], p[2] or UIParent, p[3], p[4] + shift * scale, p[5] + lift * scale)
	end
	followRest.placing = false
	-- (Read back: what the game reports for them, to see when it moves them.
	-- Into the last read back, not the game's points it may still share.)
	local reuse = entry.ours ~= entry.points and entry.ours or entry.spare
	entry.spare = nil
	local ours = ReadPoints(frame, reuse)
	if not ours then
		ours = {}
		for i, p in ipairs(entry.points) do
			ours[i] = { p[1], p[2], p[3], p[4] + shift * scale, p[5] + lift * scale }
		end
	end
	entry.ours, entry.shift, entry.lift = ours, shift, lift
	return true
end

local function Home(entry) return entry.shift == 0 and (entry.lift or 0) == 0 end

-- A frame's middle across the screen, in UI units from the screen's middle
-- (nil: can't be read). Taken as the game places it (an entry's homeX).
local function CenterX(frame)
	local ok, x = pcall(frame.GetCenter, frame)
	if not ok or type(x) ~= "number" or (issecretvalue and issecretvalue(x)) then return nil end
	return x * frame:GetEffectiveScale() / UIParent:GetEffectiveScale() - UIParent:GetWidth() / 2
end

-- The frames the game just put back on their own places, over again by what was on them: before
-- the floor is worked out, which goes by where the frames are. The game's stack (the cast bar,
-- swing timers and Cooldown Manager rows) is laid out again on every cast, buff and timer, 46 times
-- in 15 s of a fight (run q9ecf): its lowest frame read up there as room to spare, so every followed
-- frame dipped a few pixels and eased back each time (the user's video, 2026-12-13). True if any was.
-- (As many places read and set as when the look did it after: no more, and no garbage.)
function followRest.Again(frames)
	local any = false
	for frame in pairs(frames) do
		local entry = followed[frame]
		if entry and not Home(entry) and not StillAt(frame, entry.ours) then
			local now = ReadPoints(frame, entry.points)
			if now then
				if entry.ours ~= entry.points then entry.spare = entry.ours end
				local shift, lift = entry.shift, entry.lift
				entry.points, entry.ours, entry.shift, entry.lift, entry.homeX = now, now, 0, 0, CenterX(frame)
				any = Place(frame, entry, shift, lift) or any
			end
		end
	end
	return any
end

-- Every followed frame back where the game had it, and forgotten; with keep
-- (a set of names), all but those. One that can't move yet (protected, in a
-- fight) is kept, to go back once it can.
local function PutBack(keep)
	for frame, entry in pairs(followed) do
		if not (keep and keep[NameOf(frame)])
			and (Home(entry) or Place(frame, entry, 0, 0)) then
			followed[frame] = nil
		end
	end
	if not keep then
		followShift, followRest.free, followLift.share, followLift.tilt, followLift.on = 0, 0, 0, 0, 0
		for _, entry in pairs(followed) do entry.slide = nil end
	end
end

-- How wide the view is: the tangent of half the field of view across the
-- screen. cameraFov is across a 16:9 screen; a wider or narrower one keeps its
-- height (Run 3, Forever: a 2.39:1 ultrawide measured 0.73-0.77 of the plain
-- 16:9 sum, which says 0.74).
-- (Kept, sizes above: worked out afresh as the view's resized or cameraFov changes.)
function ns.ShoulderViewWidth()
	if sizes.view then return sizes.view end
	local fovText = GetCVar("cameraFov")
	local fov = math.min(120, math.max(30, tonumber(fovText) or 90))
	local aspect = WorldFrame:GetWidth() / math.max(1, WorldFrame:GetHeight())
	sizes.view, sizes.fov = math.tan(math.rad(fov / 2)) * aspect / (16 / 9), fovText
	return sizes.view
end
-- (The view resized, the letterbox's bars too: the width afresh, and the
-- offset and the frames follow from this frame, as when the poller looked
-- every frame.)
WorldFrame:HookScript("OnSizeChanged", function()
	sizes.view = nil
	Wake()
end)

-- Where you are across the screen (UIParent units, + right). turned: with the
-- turn toward a target you clicked, as the frames slide.
function drive.YouAcross(turned)
	local db = ns.db
	if not (db and ShoulderOn()) then return 0 end
	if YouAreTarget() then return 0 end
	local yards = tonumber(OffsetSetting()) or 0
	if yards == 0 then return 0 end
	-- (A shift's push past the new offset is for the game's ease, which it
	-- cancels: on screen you hardly move. Read as written, it slid the PRD a
	-- point the other way as you shifted, running: the moving shift run,
	-- 2026-11-14. So the push is left out here, and a moment past its end: the
	-- setting still held it for a frame then, and the PRD hopped 0.3.)
	if GetTime() < pushOver and steadyYards > 0 then
		yards = yards < 0 and -steadyYards or steadyYards
	end
	-- (The camera as it glides, as the offset follows it (SeenZoom): the
	-- zoom's end at once put the PRD where it'd be at zoom 4 while you were
	-- still small at 15, "prdcheck", Forever, 2026-11-13.)
	local distance = math.max(FOLLOW_MIN_ZOOM, SeenZoom())
	local half = UIParent:GetWidth() / 2
	local shift = -yards * ns.ShoulderModelScale(sizes.SideOf(yards)) / (distance * ns.ShoulderViewWidth()) * half
		* (db.shoulderCamFramesStrength or 1)
	-- (Turned toward a target you clicked: the other way by a share of the click's x, aim above.)
	local nowX = turned and aim.clickX and AimOn() and db.shoulderCamTargetFollow ~= false and aim.NowX()
	if nowX then
		local k = aim.share * aim.share * (3 - 2 * aim.share)
		shift = shift - aim.slide * nowX * k * half * (db.shoulderCamFramesStrength or 1)
	end
	local most = UIParent:GetWidth() * FOLLOW_MAX
	return math.max(-most, math.min(most, shift))
end
local function TargetShift()
	if not (ns.db and ns.db.shoulderCamFrames) then return 0 end
	return drive.YouAcross(true)
end

-- Where you are across the screen while the camera's over your shoulder
-- (UIParent units, + right), for Text on You (SelfTextStyle.lua): the
-- frames' slide, without Frames follow you's tick or the turn to a target.
function ns.ShoulderYouShift() return drive.YouAcross(false) end

-- How far Range Vision's spot under you is from where you are now (UIParent
-- units, + right, + up): 0, 0 while that spot follows you itself (Frames
-- follow you, its Range Vision ticked: the Cinematic layout's), else the
-- slide and Vertical offset's drop, without the followed frames' floor. For
-- the click line's landing (the user, 2026-12-12: over the shoulder without
-- the Cinematic layout, it landed mid-screen, not on you).
function ns.ShoulderYouFromSpot()
	local db = ns.db
	if not (db and ShoulderOn()) or (db.shoulderCamFrames and db.shoulderCamFollowRangeHint) or YouAreTarget() then
		return 0, 0
	end
	return drive.YouAcross(true), drive.tilt.Lift(SeenZoom(), db.shoulderCamFramesStrength)
end

-- The frames' part of the driver (below), a frame at a time: its own update
-- loop till 2026-12-02. (Timed: 2026-11-28 profiler audit; a part of the
-- driver's time since. /cine debug perf 9 times it alone: ns.ShoulderFollowStep.)
local FollowStep = ns.Profiled("Shoulder Cam follower", function(_, elapsed)
	if EditModeOpen() then
		followRest.steady = false
		PutBack()
		return
	end
	-- (Resting: see followRest. Not while a form swap, the offset's push,
	-- a turn to a clicked target or a shoulder swap is under way.)
	if followRest.steady and not followRest.moved and GetTime() < followRest.nextLook and not swapBy
		and GetTime() >= pushOver and not aim.clickX and not (sideNow and math.abs(sideNow) < 1 and blend > 0)
		and followRest.Same() and not (ns.perfOld and ns.perfOld.shoulder) then
		return
	end
	if ns.perfOld and ns.perfOld.shoulder then followRest.rewalk = true end -- (what hangs on what afresh, as before 47020a0)
	followRest.moved = false
	local placed = false
	local target = TargetShift() -- (all the way; the HUD's, below: up to your player frame)
	-- (Height: in while over your shoulder, at the slide's pace. Crossing to
	-- the other shoulder the offset's 0 at the middle: still over it then.)
	local db = ns.db
	local swapping = sideNow and math.abs(sideNow) < 1 and blend > 0
	local over = db and ShoulderOn() and db.shoulderCamFrames
		and ((tonumber(OffsetSetting()) or 0) ~= 0 or swapping) and 1 or 0
	followLift.share = followLift.share + (over - followLift.share) * math.min(1, elapsed * FOLLOW_EASE)
	if math.abs(over - followLift.share) < 0.01 then followLift.share = over end
	-- (Vertical offset's drop, eased as the slide is: the tilt's pad moves
	-- in hundredths, each POLL, and the game glides each write.)
	-- (No lower than the floor: the action bars' top plus Lowest point.)
	-- (Room read only while there's a drop.)
	local tiltTo = over == 1 and drive.tilt.Lift(SeenZoom(), db.shoulderCamFramesStrength) or 0
	if tiltTo < 0 then
		if followRest.Again(followRest.dirty) then placed = true end
		if next(followRest.unhooked) and followRest.Again(followRest.unhooked) then placed = true end
		-- (Less the drop that's on them, not the one they're due: under half a unit apart they aren't
		-- moved, and the sum was off by it, so they stepped up and down a pixel at each look at rest.)
		tiltTo = math.max(tiltTo, -drive.tilt.Room(followed, followLift.on, db.shoulderCamFramesFloor))
	end
	followLift.tilt = followLift.tilt + (tiltTo - followLift.tilt) * math.min(1, elapsed * FOLLOW_EASE)
	if math.abs(tiltTo - followLift.tilt) < 0.25 then followLift.tilt = tiltTo end
	local master = (db and db.shoulderCamFramesHeight or 0) + followLift.tilt
	-- (Left/right's mirror: the side as the camera's swap has it (sideNow,
	-- eased as SideFactor eases it), else the side set; at once while nothing's out.)
	local mirror = ((demo and demo.side) or (db and db.shoulderCamSide)) == "left" and -1 or 1
	if sideNow and followLift.share > 0 then
		local p = (math.max(-1, math.min(1, sideNow)) + 1) / 2
		mirror = 2 * p * p * (3 - 2 * p) - 1
	end
	followLift.mirror = mirror
	-- (All frames' Left/right, mirrored and eased in as the heights are: on the
	-- frames that move, as the master height, not those riding along.)
	local masterAcross = (db and db.shoulderCamFramesAcross or 0) * mirror * followLift.share
	PickFollows()
	-- (What hangs on what, and which move: kept from the last look unless a
	-- hook saw a frame of theirs moved, or the picks changed: looking on hooks.)
	if followRest.rewalk or followRest.unhookedChain then
		followRest.rewalk = false
		for frame in pairs(hangsSeen) do hangsSeen[frame] = nil end
		for frame in pairs(moverSeen) do moverSeen[frame] = nil end
		for frame in pairs(ridesOn) do ridesOn[frame] = nil end
	end
	-- (No longer picked: back on its place.)
	PutBack(FOLLOWS)
	-- (Where each is now, first: the stops go by every frame's own place.)
	for name, key in pairs(FOLLOWS) do
		local frame = _G[name]
		if type(frame) == "table" and frame.GetPoint then
			local entry = followed[frame]
			-- (Moved by the game since: its new place. Read only then; into its
			-- entry's own tables when it has one, a frame the game moves every
			-- frame making no garbage. Not still where we put it is not the same
			-- points: StillAt reads them as the old same-points check compared.)
			-- (Looking on hooks: a frame no hook saw moved since its last look is
			-- still where it was; read again only once one did.)
			local dirty = followRest.dirty[frame] or followRest.unhooked[frame]
			followRest.dirty[frame] = nil
			if not (entry and (not dirty or StillAt(frame, entry.ours))) then
				local now = ReadPoints(frame, entry and entry.points)
				if now and entry then
					-- (Its last read back kept for Place to fill again.)
					if entry.ours ~= entry.points then entry.spare = entry.ours end
					entry.points, entry.ours, entry.shift, entry.lift, entry.homeX = now, now, 0, 0, CenterX(frame)
				elseif now then
					entry = { points = now, ours = now, shift = 0, lift = 0, homeX = CenterX(frame), key = key }
					followed[frame] = entry
					followRest.Hook(frame)
					-- (A frame newly found: it may be what another hangs on.)
					followRest.rewalk = true
				else
					-- (No place yet: the cast bar's, left in the game's own, comes with your
					-- first cast. Hooked already, so it slides from that frame, not up to
					-- SLEEP_LOOK late. 2026-12-13. Hooked once: a lookup a look after.)
					followRest.Hook(frame)
				end
			end
			if entry then entry.stop = target end
		end
	end
	-- (The free slide, and each HUD frame's own, up to your player frame or to
	-- one that stopped there: the entry's slide, easing to its stop. One pace
	-- for all, so two side by side never cross on the way.)
	drive.side.Stop(target, mirror, followLift.share, master)
	local ease = math.min(1, elapsed * FOLLOW_EASE)
	local free = followRest.free + (target - followRest.free) * ease
	if math.abs(target - free) < 0.25 then free = target end
	followRest.free = free
	local settled, least = true, nil
	for name, key in pairs(FOLLOWS) do
		local frame = _G[name]
		if type(frame) == "table" and frame.GetPoint then
			local entry = followed[frame]
			-- (Riding along with another, or on a plate: only its own Height and
			-- Left/right, less the one it rides on's (ridesOn: each from its own
			-- place); none: back on its own place, kept till it can go if protected in a fight.)
			local mover = Mover(frame)
			local up = db and db[HEIGHT_KEY[key]] or 0
			local across = db and db[ACROSS_KEY[key]] or 0
			local carrier = ridesOn[frame]
			local carrierKey = carrier and FOLLOWS[NameOf(carrier)]
			if carrierKey then
				up = up - (db[HEIGHT_KEY[carrierKey]] or 0)
				across = across - (db[ACROSS_KEY[carrierKey]] or 0)
			end
			local slide = free
			if entry and not mover then
				entry.slide = nil
			elseif entry and drive.side.HUD[key] then
				local stop = entry.stop
				slide = entry.slide
				if not slide then
					-- (New, or no longer riding on another: where the rest are by now, no
					-- further than its stop. A cast bar that just came is at its stop.)
					slide = stop < 0 and math.max(stop, math.min(0, free)) or math.min(stop, math.max(0, free))
				else
					slide = slide + (stop - slide) * ease
					if math.abs(stop - slide) < 0.25 then slide = stop end
				end
				entry.slide = slide
				if slide ~= stop then settled = false end
				if not least or math.abs(slide) < math.abs(least) then least = slide end
			end
			local shift = (mover and slide + masterAcross or 0) + across * mirror * followLift.share
			local lift = ((mover and master or 0) + up) * followLift.share
			-- (Kept while home: forgotten, it was read afresh into a new entry
			-- every frame, a swing timer riding on another, 2026-11-30. PutBack
			-- lets it go once it's no longer picked, or all stop.)
			if entry and not mover and math.abs(lift) < 0.5 and math.abs(shift) < 0.5 then
				if not Home(entry) then Place(frame, entry, 0, 0) placed = true end
				entry = nil
			end
			if entry and (math.abs(entry.shift - shift) >= 0.5 or math.abs((entry.lift or 0) - lift) >= 0.5) then
				if Place(frame, entry, shift, lift) and mover then followLift.on = followLift.tilt * followLift.share end
				placed = true
			end
		end
	end
	-- (Steady: every frame at its place, nothing easing, the target where it
	-- was last look. Rest till REST_LOOK, or till something changes.)
	followShift = least or free
	followRest.steady = not placed and target == free and settled and followLift.share == over
		and followLift.tilt == tiltTo and followRest.target ~= nil and math.abs(target - followRest.target) < 0.01
	followRest.target = target
	if followRest.steady then
		followRest.Note()
		followRest.nextLook = GetTime() + followRest.REST_LOOK
	end
	-- (Back home and nothing more wanted: stop; not while one is still out.)
	-- (Not while Frames follow you is on: only ApplyShoulderCam wakes it again,
	-- so stopped behind you it stayed stopped once back over your shoulder. The
	-- PRD's line-up kept it awake till 2026-12-11; resting costs a look in 0.25 s.)
	local wanted = db and ShoulderOn() and db.shoulderCamFrames
	if not wanted and target == 0 and settled and free == 0 and followLift.share == 0 then
		PutBack()
		if not next(followed) then
			drive.follow = false
			DriveShown()
			ns.CombatTextFollow.Update()
		end
	end
end)
-- (The game's stack laid out: what it moved back over in the same frame, when that woke our loop from its
-- sleep; awake, the loop comes after the layout by itself. The look their move asked for still comes, next
-- frame. Cost: a check at each layout, a look at those that wake it, standing still.)
function followRest.AtOnce()
	if not (drive.roused and drive.follow and followRest.moved) or followRest.placing or EditModeOpen() then return end
	FollowStep(nil, drive.FRAME)
	followRest.moved = true
end
ns.ShoulderFollowStep = FollowStep -- (Dev/PerfTest.lua's step 9)
-- (Dev: each followed frame as the follower keeps it, one line each: its first
-- point, where it was found across (homeX), the shift and lift on it now, and
-- what it hangs on. WelcomeWinTest's prdplace step; a test's call, never a frame's.)
function ns.ShoulderFollowDebug()
	local lines = {}
	for frame, entry in pairs(followed) do
		local p = entry.points and entry.points[1]
		local hangs = Hangs(frame)
		lines[#lines + 1] = ("%s: home %s %s %s %s %s; homeX %s; shift %.1f lift %.1f; slide %s of %s; mover %s; hangs %s; now x %s"):format(
			NameOf(frame), tostring(p and p[1]), tostring(p and p[2] and NameOf(p[2])), tostring(p and p[3]),
			p and ("%.1f"):format(p[4]) or "-", p and ("%.1f"):format(p[5]) or "-",
			entry.homeX and ("%.1f"):format(entry.homeX) or "nil", entry.shift or 0, entry.lift or 0,
			entry.slide and ("%.1f"):format(entry.slide) or "-", entry.stop and ("%.1f"):format(entry.stop) or "-",
			tostring(Mover(frame)), hangs == "plate" and "plate" or (hangs and NameOf(hangs) or "nothing"),
			tostring(CenterX(frame) and ("%.1f"):format(CenterX(frame))))
	end
	table.sort(lines)
	return lines, followShift, followLift.mirror, followRest.free
end
-- (Dev: how far a followed frame is slid now and where it stops, by what carries
-- it; nil for one that isn't followed. The tests' call.)
function ns.ShoulderFollowSlide(name)
	local frame = _G[name]
	for _ = 1, 8 do
		local entry = frame and followed[frame]
		if entry and entry.slide then return entry.slide, entry.stop, NameOf(frame) end
		frame = entry and ridesOn[frame] or nil
	end
end
-- (Frames moved by Frames follow you now: the hover probe's boxes can't be
-- trusted while they are, Frames.lua's ns.HoverProbe. Resting at their
-- spots (followRest.steady): they stay put, the boxes hold. Run q9305: held
-- while resting too, no box was used.)
function ns.FramesFollowing() return next(followed) ~= nil and not followRest.steady end

-- Text on You's row on the Follow HUD tab (WoW Forever): whether it's on, and
-- its spot now (UI units from the game's own place: the body's slide, All
-- frames' and its own Left/right and Up/down, Vertical offset's drop).
-- Cost: the spot only while a text is up, a few numbers; no garbage.
function ns.ShoulderTextFollows()
	local db = ns.db
	return not ns.isRetail and db and db.shoulderCamFollowSelfText and db.shoulderCamFrames and ShoulderOn() or false
end
function ns.ShoulderTextSpot()
	local db = ns.db
	if not db or EditModeOpen() then return 0, 0 end
	local across = (db.shoulderCamFramesAcross or 0) + (db.shoulderCamFollowSelfTextAcross or 0)
	local up = (db.shoulderCamFramesHeight or 0) + (db.shoulderCamFollowSelfTextHeight or 0) + followLift.tilt
	return followRest.free + across * followLift.mirror * followLift.share, up * followLift.share
end
-- The same for Craft Vision's row (Dev/CraftVision.lua, while a craft shows: per frame, a few numbers, no garbage).
function ns.ShoulderCraftFollows()
	local db = ns.db
	return db and db.shoulderCamFollowCraftVision and db.shoulderCamFrames and ShoulderOn() or false
end
function ns.ShoulderCraftSpot()
	local db = ns.db
	if not db or EditModeOpen() then return 0, 0 end
	local across = (db.shoulderCamFramesAcross or 0) + (db.shoulderCamFollowCraftVisionAcross or 0)
	local up = (db.shoulderCamFramesHeight or 0) + (db.shoulderCamFollowCraftVisionHeight or 0) + followLift.tilt
	return followRest.free + across * followLift.mirror * followLift.share, up * followLift.share
end
-- (drive.textFollowed: as the copy was last told. A field: the file's at the 200 locals.)

function UpdateFollow()
	local text = ns.ShoulderTextFollows()
	if text ~= (drive.textFollowed or false) then
		drive.textFollowed = text
		if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
	end
	if ns.db and ShoulderOn() and ns.db.shoulderCamFrames or next(followed) then
		if not drive.follow then
			drive.follow = true
			DriveShown()
		end
	end
	ns.CombatTextFollow.Update()
end
-- The same after a setting of theirs changed (the Follow HUD tab's ticks, the layout
-- switch's in Profiles.lua): the frames' look on the next frame, as its sliders do. At the
-- resting driver's next look till 2026-12-13, up to 1 s later, and not in 2 s in run
-- q8ceb: unticked, the frames stayed over. Cost: a click only.
function ns.ShoulderUpdateFollow()
	UpdateFollow()
	ns.ShoulderFollowWake()
end

-- Settled: every part as the last awake frame left it would stay with no
-- frame stepped, so the driver can rest. Anything easing, held, followed by
-- the mouse or waiting on a clock keeps it awake.
local SOFT_SETS = { aim.soft, aim.outline }
local function SoftPending(yours)
	if InCombatLockdown() then return false end -- (given back once the fight ends: PLAYER_REGEN_ENABLED wakes it)
	for _, set in ipairs(SOFT_SETS) do
		for cvar in pairs(set) do
			if yours[cvar] ~= nil then return true end
		end
	end
	return false
end
local function Settled()
	-- (ns.perfOld.shoulder: never resting, every frame a full one as before
	-- 9348222 and 1928aa6: Dev/PerfTest.lua's turn step weighs it against today's.)
	if ns.perfOld and ns.perfOld.shoulder then return false end
	if drive.offset then
		if demo or ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn()) then return false end
		-- (The offset: all the way in or out, no form swap or push.)
		-- (And its last step written, not only counted: resting, that came up to
		-- 1 s later, the offset 0.01 short till then.)
		if blend ~= (paused and 0 or 1) or drive.wroteBlend ~= blend or swapBy or boostUntil or GetTime() < pushOver then
			return false
		end
		if not paused then
			local side = ns.db.shoulderCamSide == "left" and -1 or 1
			if sideNow ~= side or not seenZoom or math.abs(seenZoom - Zoom()) > 0.001 then return false end
		end
	end
	if drive.offset or drive.turn then
		-- (Turning on its own, drive.turn: the turns' part of the rest only.)
		if drive.turn and (ns.shoulderTestHold or (ns.DialogueUICameraOn and ns.DialogueUICameraOn())) then return false end
		-- (The talk turn: no window, no turn, nothing held, Escape the game's.)
		-- (talk.on with the turn off stays till the next zone, TalkTick not
		-- stepping it: nothing turns then.)
		if (talk.on and TalkOn()) or talk.share > 0 or #closing.held > 0 or gameEsc.bound or gameEsc.coveredFor then
			return false
		end
		-- (The turn to your target: all the way back, no click followed, the
		-- soft target given back. A click kept with the turn off: nothing reads it.)
		if aim.share > 0 or (aim.clickX and AimOn()) or aim.softHeld then return false end
		if AimOn() and HasEnemy() and TurnHere() then return false end
		local yours = ns.db.shoulderCamYours
		if yours and SoftPending(yours) then return false end
	end
	if drive.follow then
		-- (As the follower's own rest has it.)
		if not followRest.steady or followRest.moved or swapBy or GetTime() < pushOver or (aim.clickX and AimOn())
			or (sideNow and math.abs(sideNow) < 1 and blend > 0) or EditModeOpen() then
			return false
		end
	end
	return true
end

-- The full look while resting, every POLL: the Shoulder Cam applied as an
-- awake frame's POLL does (a pause, a change from outside: the offset written
-- as before), Escape's binding, then settled again or awake.
local function RestLook()
	drive.checking = true
	if drive.offset then
		Freshen()
		ns.ApplyShoulderCam()
		SyncGameEscape()
	elseif drive.turn then
		ns.ApplyShoulderCam()
		SyncGameEscape()
	end
	drive.checking = false
	return Settled()
end

-- (Resting on the timer, DriveShown above: whether it may, and its next look.)
function drive.MaySleep()
	-- (A frame of theirs moved, only while they follow: the Follow HUD off, nothing looks and
	-- takes the mark away, and the loop ran every frame till a /reload. Checkup 2026-12-13.)
	if (ns.perfOld and (ns.perfOld.shoulderSleep or ns.perfOld.shoulder)) or drive.follow and followRest.moved then return false end
	-- (The frames' first look since it settled done on the frame's own
	-- schedule (REST_LOOK): it takes up what's left of the zoom's glide, a
	-- part of a pixel; on the timer that came a second later, the matrix.)
	if drive.follow and not drive.restLooked then return false end
	-- (A gamepad in use: its stick zooms with no call to hook. Asked each time:
	-- a kept flag and one IsShown, Core.lua's ns.PadCameraLive; not
	-- GamePadEnable, 1 on Forever with the gamepad UI off. Kept a second
	-- before, a wake from the pad's event went back to sleep on the old answer.)
	drive.padOn = ns.PadCameraLive and ns.PadCameraLive() and true or false
	return not drive.padOn
end
function drive.Sleep(now)
	drive.asleep = true
	poller:Hide()
	-- (The full look's time as the rest frame counts it, or the frames' look, sooner.)
	local wait = ((ns.perfOld and ns.perfOld.shoulderPoll) and POLL or drive.REST_POLL * ns.PerfStretch("perfShoulderCam")) - waited
	if drive.follow then
		local look = followRest.nextLook + drive.SLEEP_LOOK * ns.PerfStretch("perfShoulderCam") - followRest.REST_LOOK - now
		if look < wait then wait = look end
	end
	if wait < 0.01 then wait = 0.01 end
	drive.dueAt = now + wait
	drive.timers = drive.timers + 1
	C_Timer.After(wait, drive.TimerStep)
	if not drive.hooked then drive.HookZoom() end
end
-- (A frame's time for what eases by it, on the timer: a look there moves as
-- a frame's would, not by the whole wait.)
drive.FRAME = 1 / 60
drive.Step = ns.Profiled("Shoulder Cam driver", function(_, elapsed)
	local now = GetTime()
	local timer = drive.timerRun
	drive.timerRun = false
	if drive.resting then
		-- (The frames' own rest: a full look REST_LOOK apart, or at once when
		-- the game moved one, as before. The offset not as we wrote it (set
		-- from outside, no event): an awake frame, the offset's part first, so
		-- it's put back before they look.)
		local zoom = GetCameraZoom and GetCameraZoom() or 8
		-- (On the timer: SLEEP_LOOK apart instead, for your model's size.)
		local due = followRest.nextLook
		if timer then due = due + drive.SLEEP_LOOK * ns.PerfStretch("perfShoulderCam") - followRest.REST_LOOK end
		local look = drive.follow and (followRest.moved or now >= due)
		if look and zoom == drive.zoom and not (drive.offset and GetCVar(OFFSET_CVAR) ~= drive.written) then
			-- (The zoom and the offset read once for the look, as in an awake frame.)
			drive.ticking, drive.zoomNow, drive.offsetNow = true, zoom, nil
			FollowStep(nil, timer and math.min(elapsed, drive.FRAME) or elapsed)
			drive.ticking = false
			look = not followRest.steady
			if not look then drive.restLooked = true end
		end
		if zoom == drive.zoom and not look then
			-- (Back from the timer's rest: the time since its last look.)
			if drive.roused then
				drive.roused = false
				elapsed = elapsed + (drive.rousedGap or 0)
			end
			waited = waited + elapsed
			if waited >= ((ns.perfOld and ns.perfOld.shoulderPoll) and POLL or drive.REST_POLL * ns.PerfStretch("perfShoulderCam")) then
				waited = 0
				if not RestLook() then Wake() end
			end
			drive.lastAt = now
			-- (Still resting: on the timer till its next look, the frame hidden.)
			if drive.resting then
				if drive.MaySleep() then drive.Sleep(now) elseif drive.asleep then drive.Rouse("busy") end
			end
			return
		end
		Wake() -- (zoomed, or the frames' look: an awake frame from this one)
		-- (On the timer: the awake frame is the frame's next, with a frame's time.)
		if timer then
			drive.lastAt = now
			return
		end
	end
	-- (Woken from the timer's rest straight into an awake frame: the time since
	-- its last look counts toward the next full look, as the rest frame's
	-- every-frame count had it; its waits count frame by frame again after.)
	if drive.roused then
		drive.roused = false
		waited = waited + (drive.rousedGap or 0)
	end
	drive.ticking, drive.zoomNow, drive.offsetNow = true, nil, nil
	if drive.offset then OffsetStep(elapsed) elseif drive.turn then TurnStep(elapsed) end
	if drive.follow then FollowStep(nil, elapsed) end
	drive.ticking = false
	if (drive.offset or drive.follow or drive.turn) and Settled() then
		drive.resting, drive.zoom = true, GetCameraZoom and GetCameraZoom() or 8
	end
	drive.lastAt = now
end)
ns.SetOnUpdate(poller, drive.Step)
-- (The rest timer's look: the rest frame's, as its frame would run it. One
-- function, made once; a timer from an earlier rest finds dueAt moved on.)
-- (The last one out, before its time by GetTime: asked again for what's left. Let go,
-- as an earlier rest's is, nothing would look again till a wake. 2026-12-13: twice in 6 s, run q34a1.)
function drive.TimerStep()
	drive.timers = drive.timers - 1
	if not drive.asleep then return end
	local now = GetTime()
	if now < drive.dueAt - 0.0005 then
		if drive.timers <= 0 then
			drive.early, drive.timers = drive.early + 1, 1
			C_Timer.After(math.max(drive.dueAt - now, 0.001), drive.TimerStep)
		end
		return
	end
	drive.timerRun = true
	ns.Guard(drive.Step, poller, now - (drive.lastAt or now))
end
-- A camera of ours started or stopped (the director's decision): the resting
-- driver's full look on its next frame, not up to REST_POLL later.
function ns.ShoulderRestWake()
	if drive.resting then waited = drive.REST_POLL * ns.PerfStretch("perfShoulderCam") end
	if drive.asleep then drive.Rouse("a camera of ours") end
end
-- The parts of the frames' look and of the driver's full look every POLL,
-- each on its own, for /cine debug perf 9 to time (dev: which one costs).
-- Asked standing still, settled: each leaves things as they were (the full
-- look as the driver's own, quiet; the frames' look forced, as at REST_LOOK).
function ns.ShoulderTimingParts()
	local yours = ns.db and ns.db.shoulderCamYours
	local function EachFollowed(fn) for frame, entry in pairs(followed) do fn(frame, entry) end end
	-- (The turns' strengths only where ApplyShoulderCam writes them, their
	-- turn on: off, timing one wrote it 0 and the next look gave it back,
	-- run q0c16 2026-12-02.)
	local talkOn, aimOn = yours and TalkOn() and true or false, yours and AimOn() and true or false
	return {
		-- (The timer's own cost, for reading the rest net of it.)
		{ "nothing (the timer's own cost)", function() end },
		-- (A third: the result's step, for the wholes PerfTest keeps.)
		{ "look: all of it (FollowStep, a full look)", function()
			followRest.nextLook = 0
			FollowStep(nil, 1 / 60)
		end, "shoulderlook" },
		{ "look: where you are on screen (TargetShift)", TargetShift },
		{ "look:   your model's size (ShoulderModelScale)", ns.ShoulderModelScale },
		{ "look:   the view's width (ShoulderViewWidth)", ns.ShoulderViewWidth },
		{ "look:   the zoom's glide (SeenZoom)", SeenZoom },
		{ "look: the picked frames (PickFollows)", PickFollows },
		{ "look: unpicked ones put back (PutBack)", function() PutBack(FOLLOWS) end },
		{ "look: each frame still where put (StillAt)", function()
			EachFollowed(function(frame, entry) StillAt(frame, entry.ours) end)
		end },
		{ "look: what each hangs on (Mover, worked out afresh)", function()
			for frame in pairs(hangsSeen) do hangsSeen[frame] = nil end
			for frame in pairs(moverSeen) do moverSeen[frame] = nil end
			EachFollowed(function(frame) Mover(frame) end)
		end },
		{ "look: Edit Mode open? (EditModeOpen)", EditModeOpen },
		{ "look: what it rests on (followRest.Note)", followRest.Note },
		{ "check: all of it (ApplyShoulderCam, quiet)", function()
			drive.checking = true
			Freshen()
			ns.ApplyShoulderCam()
			drive.checking = false
		end, "shouldercheck" },
		{ "check: the pause (PauseReason)", PauseReason },
		{ "check:   its Show in row (RowOnNow)", function() pcall(ns.RowOnNow, ROW_KEY, false, true) end },
		{ "check: the offset (ShoulderValue)", function() ShoulderValue(true) end },
		{ talkOn and "check: the talk turn's strengths (SetTalkShare)" or "check: the talk turn's strengths (off here: none)",
			function() if talkOn then SetTalkShare(yours, talk.share) end end },
		{ aimOn and "check: the target turn's strengths (SetAimShare)" or "check: the target turn's strengths (off here: none)",
			function() if aimOn then SetAimShare(yours, aim.share) end end },
		{ "check: Escape's binding (SyncGameEscape)", SyncGameEscape },
		{ "check: settled? (Settled)", Settled },
		{ "rest frame: the zoom (GetCameraZoom)", function() return GetCameraZoom() end, "shoulderzoom" },
	}
end

-- (How the driver is now, for /cine debug perf 12 and the offline tests.)
function ns.ShoulderDriveState()
	-- (shown: on, its frame shown or resting on its timer; asleep: the latter.)
	-- (dueAt, nextLook, steady, restLooked: the rest timer's next look and the
	-- follower's, for run qcba4's stall (4 s with no look after r:Set, 2026-12-11).)
	return { offset = drive.offset, follow = drive.follow, resting = drive.resting,
		shown = poller:IsShown() or drive.asleep, asleep = drive.asleep, dueAt = drive.dueAt, now = GetTime(),
		nextLook = followRest.nextLook, steady = followRest.steady, restLooked = drive.restLooked,
		zoomSame = drive.zoom == (GetCameraZoom and GetCameraZoom() or 8), padOn = drive.padOn,
		timers = drive.timers, early = drive.early }
end
-- (A Follow HUD slider moved: the frames' look on the next frame, as a hook's
-- move does, not at the resting driver's next look. Cost: a drag step only.)
function ns.ShoulderFollowWake()
	followRest.moved = true
	ns.ShoulderRestWake()
end
-- (Resting this frame, no table made: /cine debug perf 16 reads it each frame.)
function ns.ShoulderDriveResting() return drive.resting and (poller:IsShown() or drive.asleep) end

-- The game's floating combat text (Blizzard_CombatText, loaded when it's
-- turned on): each message is a text on its CombatText frame that the game
-- places again every frame as it climbs, with a secret place in fights (and
-- a secret text: the amount). Each one's SetPoint is followed, and how it's
-- then moved is ns.CombatTextFollow.method:
--   "sum"    put again with the slide added to the game's x, y (not when secret)
--   "adjust" AdjustPointsOffset by the slide (the game sums it)
--   "stand"  hung on a stand-in over the game's frame, slid (hid the text: Forever, 2026-11-18)
--   ("frame" and "table", moving the game's frame or its places, are only tried by /cine debug cttest.)
-- nil: not moved. "adjust" is the one that works (/cine debug cttest,
-- Dev/CombatTextTest.lua, Forever 2026-11-18: every place secret even out of
-- a fight, so "sum" never could; the frame and table ways moved nothing, the
-- texts hang on WorldFrame and there's no COMBAT_TEXT_LOCATIONS).
-- Only while the row moves them (follow.on, Update): retail, the Shoulder
-- Cam, Frames follow you and the row on. Till then no event is listened for
-- and no text hooked; turned off again, the events go and a hook (it can't be
-- taken off) returns on its first line. (2026-12-13: it ran on every move of
-- every text with the Shoulder Cam off, and on Forever, where it can't move
-- one.)
do
	local hooked, busy = {}, false
	local follow = { method = "adjust", normal = "adjust", stats = {} }
	ns.CombatTextFollow = follow
	function follow.ResetStats()
		follow.stats = { seen = 0, slid = 0, secret = 0, skipped = 0, err = nil, anchor = nil }
	end
	follow.ResetStats()
	local function Offset()
		if follow.testShift then return follow.testShift, 0 end
		local db = ns.db
		if not (db and db.shoulderCamFrames and db.shoulderCamFollowCombatText) or EditModeOpen() then return 0, 0 end
		local lift = ((db.shoulderCamFramesHeight or 0) + (db.shoulderCamFollowCombatTextHeight or 0)) * followLift.share
		local across = (db.shoulderCamFramesAcross or 0) + (db.shoulderCamFollowCombatTextAcross or 0)
		return followRest.free + across * followLift.mirror * followLift.share, lift
	end
	local function Secret(v) return issecretvalue and issecretvalue(v) end
	local function AnchorName(to)
		if to == nil then return "none" end
		if to == WorldFrame then return "WorldFrame" end
		if to == UIParent then return "UIParent" end
		if to == _G.CombatText then return "CombatText" end
		local ok, name = pcall(function() return to.GetName and to:GetName() end)
		return ok and name and not Secret(name) and tostring(name) or "other"
	end
	-- (One invisible stand-in per frame the game hangs texts on.)
	local stands = {}
	local function Stand(over)
		if type(over) ~= "table" or not over.GetObjectType then return end
		local stand = stands[over]
		if not stand then
			stand = CreateFrame("Frame", nil, UIParent)
			stand.over = over
			stands[over] = stand
		end
		return stand
	end
	local function Slid(text, point, relativeTo, relativePoint, x, y)
		if not (follow.on or follow.testShift) or busy then return end
		local stats = follow.stats
		stats.seen = stats.seen + 1
		-- (SetPoint(point, x, y): no frame named.)
		if type(relativeTo) == "number" or Secret(relativeTo) then
			relativeTo, relativePoint, x, y = nil, nil, relativeTo, relativePoint
		end
		stats.anchor = AnchorName(relativeTo)
		local secret = Secret(x) or Secret(y)
		if secret then stats.secret = stats.secret + 1 end
		local method = follow.method
		if method ~= "sum" and method ~= "adjust" and method ~= "stand" then return end
		if type(point) ~= "string" then return end
		-- (Never on a secret place: our move taints the text's place, and the
		-- game then compares its secret bottom with the next message's and
		-- errors, "compare local 'lowestMessage'", CombatText.lua:364, Forever
		-- dungeon 2026-11-19. Taint alone is harmless here: no protected call.)
		if secret then
			stats.skipped = stats.skipped + 1
			return
		end
		local shift, lift = Offset()
		if math.abs(shift) < 0.5 and math.abs(lift) < 0.5 then return end
		local scale = UIParent:GetEffectiveScale() / math.max(0.01, text:GetEffectiveScale())
		local ok, err = true, nil
		busy = true
		if method == "sum" then
			if secret or type(x) ~= "number" or type(y) ~= "number" then
				stats.skipped = stats.skipped + 1
				busy = false
				return
			end
			ok, err = pcall(text.SetPoint, text, point, relativeTo or text:GetParent(), relativePoint or point,
				x + shift * scale, y + lift * scale)
		elseif method == "adjust" then
			ok, err = pcall(text.AdjustPointsOffset, text, shift * scale, lift * scale)
		else
			local stand = Stand(relativeTo or text:GetParent())
			if stand then
				stand:ClearAllPoints()
				stand:SetPoint("TOPLEFT", stand.over, "TOPLEFT", shift, lift)
				stand:SetPoint("BOTTOMRIGHT", stand.over, "BOTTOMRIGHT", shift, lift)
				ok, err = pcall(text.SetPoint, text, point, stand, relativePoint or point, x, y)
			end
		end
		busy = false
		stats.slid = stats.slid + 1
		if not ok then stats.err = Secret(err) and "secret" or tostring(err) end
	end
	-- (Every text on it, hooked once; looked at again as it loads and as you
	-- take a hit, for a client that makes more as they're needed.)
	function follow.HookTexts()
		local frame = _G.CombatText
		if type(frame) ~= "table" or not frame.GetRegions then return 0 end
		local count = 0
		for _, region in ipairs({ frame:GetRegions() }) do
			if region.GetObjectType and region:GetObjectType() == "FontString" then
				count = count + 1
				if not hooked[region] then
					hooked[region] = true
					hooksecurefunc(region, "SetPoint", Slid)
				end
			end
		end
		return count
	end
	function follow.Hooked(region) return hooked[region] or false end
	-- On or off as the settings have it: from UpdateFollow (every ApplyShoulderCam,
	-- a profile's and the welcome window's too, and the ticks), a few lookups;
	-- and as the follower stops: turned off, a text still goes back with the
	-- frames till then.
	local watch
	follow.on = false
	function follow.Update()
		local db = ns.db
		local on = ns.isRetail and db and db.shoulderCamFrames and db.shoulderCamFollowCombatText
			and (drive.follow or ShoulderOn()) and true or false
		if on == follow.on then return end
		follow.on = on
		if on then
			if not watch then
				watch = CreateFrame("Frame")
				watch:SetScript("OnEvent", function() ns.Guard(follow.HookTexts) end)
			end
			watch:RegisterEvent("ADDON_LOADED")
			watch:RegisterEvent("PLAYER_ENTERING_WORLD")
			watch:RegisterUnitEvent("UNIT_COMBAT", "player")
			ns.Guard(follow.HookTexts)
		else
			watch:UnregisterAllEvents()
		end
	end
end

-- For /cine debug shoulder.
function ns.GetShoulderCamDebug()
	local db = ns.db
	return {
		setting = db and db.shoulderCam, applied = db and db.shoulderCamYours ~= nil, turnAlone = drive.turn,
		shoulder = GetCVar("test_cameraOverShoulder"), centered = GetCVar("CameraKeepCharacterCentered"),
		side = db and db.shoulderCamSide, spot = db and db.shoulderCamSpot, model = ns.ShoulderModelKey(),
		spotFar = db and db.shoulderCamSpotFar, spotFarAt = db and db.shoulderCamSpotFarAt,
		spotNow = db and ns.ShoulderSpotAt(GetCameraZoom and GetCameraZoom() or 8),
		backAfter = db and db.shoulderCamBackAfter,
		backIn = backIn.from and math.max(0, (tonumber(db and db.shoulderCamBackAfter) or 0) - (GetTime() - backIn.from)) or nil,
		-- (The pause it's coming back from.)
		backFrom = drive.backFrom,
		-- (Your side's: a mount's sides differ.)
		scale = (ns.ShoulderModelScale(db and db.shoulderCamSide == "left" and "left" or "right")),
		scaleFrom = select(2, ns.ShoulderModelScale(db and db.shoulderCamSide == "left" and "left" or "right")),
		follow = db and db.shoulderCamFrames, followShift = followShift, followTarget = TargetShift(),
		followLift = followLift.share, followHeight = db and db.shoulderCamFramesHeight, followTilt = followLift.tilt,
		-- (The lowest followed frame shown, the floor's: UIParent's units, and its name.)
		followLowest = drive.tilt.Lowest(followed, true),
		followLowestName = (function()
			local _, frame = drive.tilt.Lowest(followed, true)
			return frame and frame.GetName and frame:GetName() or nil
		end)(),
		youTarget = YouAreTarget(),
		picked = (function()
			local keys = {}
			for _, group in ipairs(FOLLOW_GROUPS) do
				if db and db[group.key] then keys[#keys + 1] = group.key:gsub("^shoulderCamFollow", "") end
			end
			return #keys > 0 and table.concat(keys, ", ") or "none"
		end)(),
		followed = (function()
			local names = {}
			for frame in pairs(followed) do names[#names + 1] = frame:GetName() or "?" end
			return #names > 0 and table.concat(names, ", ") or "none"
		end)(),
		paused = db and PauseReason() or "no", always = db and db.shoulderCamAlways, key = GetBindingKey(SWAP_ACTION) or "none",
		talkTurn = db and db.shoulderCamTalkTurn, talking = talk.on, talkShare = talk.share, talkBack = talk.back, talkQuick = talk.quick,
		targetTurn = db and db.shoulderCamTargetTurn, aimShare = aim.share, enemyTargeted = HasEnemy(), aimClickX = aim.clickX, aimNowX = aim.NowX(),
		enemyFocus = GetCVar(aim.enable), enemyYaw = GetCVar(aim.yawCVar), enemyPitch = GetCVar(aim.pitchCVar),
		focus = GetCVar(talk.enable), focusYaw = GetCVar(talk.yawCVar), focusPitch = GetCVar(talk.pitchCVar),
	}
end

-- The warning's Disable: the game has put the experimental settings back
-- itself, so the switch goes off and the rest of yours come back.
if ResetTestCvars then
	hooksecurefunc("ResetTestCvars", function()
		if ns.db and ns.db.shoulderCam then
			ns.db.shoulderCam = false
			if ns.db.shoulderCamYours then
				ns.db.shoulderCamYours.test_cameraOverShoulder = nil
			end
			ns.ApplyShoulderCam()
			ns.Print(L["Shoulder Cam turned off: the game's experimental camera warning was disabled."])
			if ns.RefreshOptions then ns.RefreshOptions() end
		end
	end)
end

-- Logging out or reloading: Keep Character Centered and the motion sickness
-- option go back to yours as the game saves them, and come off again as the
-- next session starts (the offset's written fresh each session anyway). So
-- they're never left off by Cinematic not loading again (disabled,
-- uninstalled, a crash before then aside). yours keeps them meanwhile.
local ACCESSIBILITY = { "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" }
local function GiveBackForLogout()
	local yours = ns.db and ns.db.shoulderCamYours
	if not yours then return end
	for _, cvar in ipairs(ACCESSIBILITY) do
		-- (Each on its own: a refused one mustn't stop the rest. Audit 2026-11-25: no pcall.)
		if yours[cvar] ~= nil and not Same(GetCVar(cvar), yours[cvar]) then
			pcall(SetCVar, cvar, yours[cvar])
		end
	end
	-- (The soft target too: a logout mid-glide mustn't keep it on.)
	for _, set in ipairs({ aim.soft, aim.outline }) do
		for cvar in pairs(set) do
			-- (Refused, in a fight: kept, given back at the next login's
			-- ApplyShoulderCam rather than dropped. Audit 2026-11-22.)
			if yours[cvar] ~= nil and not InCombatLockdown() and pcall(SetCVar, cvar, yours[cvar])
				and Same(GetCVar(cvar), yours[cvar]) then
				yours[cvar] = nil
			end
		end
	end
	-- (Load Cameras unticked: no Cameras code after this reload to write the
	-- offset fresh or give anything back, so all the rest goes back now: the
	-- offset and the focus too. Audit 2026-11-25.)
	if ns.ModuleWanted("cameras") then return end
	-- (Each on its own: one refused (a Lua error, or a write that doesn't take)
	-- is kept for when Cameras loads again, the rest still go back. Audit
	-- 2026-11-25: no pcall, so one refused stopped the loop.)
	local back = {}
	for cvar, value in pairs(yours) do
		if aim.soft[cvar] == nil and aim.outline[cvar] == nil then
			if not Same(GetCVar(cvar), value) then pcall(SetCVar, cvar, value) end
			if Same(GetCVar(cvar), value) then back[#back + 1] = cvar end
		end
	end
	for _, cvar in ipairs(back) do yours[cvar] = nil end
	if next(yours) == nil then ns.db.shoulderCamYours = nil end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
-- (Going in or out: at once, not at the next poll.)
pcall(events.RegisterEvent, events, "ZONE_CHANGED_INDOORS")
pcall(events.RegisterEvent, events, "ZONE_CHANGED")
-- (Into or out of a form: the game moves you at once, so the new offset goes
-- in at once too, not at the next poll.)
pcall(events.RegisterEvent, events, "UPDATE_SHAPESHIFT_FORM")
-- (On or off a mount, or its look changed: your size afresh, sizes. The
-- driver's look every POLL compares whether you're mounted too.)
pcall(events.RegisterEvent, events, "PLAYER_MOUNT_DISPLAY_CHANGED")
pcall(events.RegisterUnitEvent, events, "UNIT_MODEL_CHANGED", "player")
-- (A window open with an NPC, or something to use: the talk turn.)
local TALK_EVENT = {}
for _, event in ipairs(talk.open) do
	if pcall(events.RegisterEvent, events, event) then TALK_EVENT[event] = "open" end
end
for _, event in ipairs(talk.close) do
	if pcall(events.RegisterEvent, events, event) then TALK_EVENT[event] = "close" end
end
-- (The driver woken by these, resting: a fight starting or ending (the turns'
-- Show in rows, the soft target given back), and one of the settings it
-- writes changed, by anyone. CVAR_UPDATE comes with our own writes on Forever
-- (engine rule forever.cvar.cvar-update-on-change); from the console or the
-- game, not known: the driver's look every POLL still catches those.)
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(events.RegisterEvent, events, "CVAR_UPDATE")
local WAKE_CVARS = {}
for _, cvar in ipairs({ OFFSET_CVAR, "CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement", talk.enable,
	talk.yawCVar, talk.pitchCVar, aim.enable, aim.yawCVar, aim.pitchCVar, "cameraFov" }) do
	WAKE_CVARS[cvar:lower()] = true
end
for _, set in ipairs({ aim.soft, aim.outline }) do
	for cvar in pairs(set) do WAKE_CVARS[cvar:lower()] = true end
end
-- (Edit Mode opening: the frames go home at once, not at the next look.)
local function HookEditMode()
	local editMode = _G.EditModeManagerFrame
	if editMode and editMode.HookScript and not drive.editHooked then
		drive.editHooked = true
		editMode:HookScript("OnShow", Wake)
	end
end
events:SetScript("OnEvent", function(_, event, name)
	if event == "PLAYER_LOGOUT" then
		GiveBackForLogout()
		return
	end
	if event == "CVAR_UPDATE" then
		if type(name) == "string" and WAKE_CVARS[name:lower()] then
			if name:lower() == "camerafov" then sizes.view = nil end
			Wake()
		elseif drive.asleep and not (ns.IsOwnCameraWrite and ns.IsOwnCameraWrite(name)) then
			-- (Resting on its timer: any other setting (the zoom's limits)
			-- brings the rest frame's zoom look back. 2026-12-03. A camera's
			-- own speed write doesn't, 2026-12-06.)
			drive.Rouse("a setting")
		end
		return
	end
	Wake()
	if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
		-- (A frame's points can turn unreadable in a fight and back after:
		-- what hangs on what, and which frames move, afresh at the next look.)
		followRest.rewalk = true
		return
	end
	if TALK_EVENT[event] == "open" then
		local living, why = TalkingToLiving()
		if not living then
			ns.LogDetail("cvar", ("Shoulder Cam: no talk turn (%s: %s)"):format(event, tostring(why)))
			return
		end
		if not talk.on then ns.LogDetail("cvar", ("Shoulder Cam: talk turn starts (%s)"):format(event)) end
		if #closing.held > 0 then
			ns.Log("shoulder", ("talk close: %d held call(s) dropped, %s opened"):format(#closing.held, event))
			closing.held = {}
		end
		-- (A new window: toward them again, from wherever the turn is.)
		talk.on, talk.closedAt, talk.back, talk.fullAt, talk.backAt, talk.quick = true, nil, false, nil, nil, false
	elseif TALK_EVENT[event] == "close" then
		if talk.on and not talk.closedAt then talk.closedAt = GetTime() end
	elseif event == "UNIT_MODEL_CHANGED" then
		ModelSwapped()
		ns.ApplyShoulderCam()
	elseif event == "PLAYER_TARGET_CHANGED" then
		-- (Yourself targeted or not: the pause for it at once, not at the next
		-- poll (the game's own full offset for a moment first), and the frames.)
		if AimOn() then aim.Picked() end
		ns.ApplyShoulderCam()
	else
		if event == "PLAYER_ENTERING_WORLD" then
			talk.on, talk.closedAt = false, nil
			pcall(HookEditMode)
		end
		ns.ApplyShoulderCam()
	end
end)

-- Head Sway (2026-12-11, a player's wish; Tools/head-sway-plan.md): the
-- game's head movement settings, so the camera follows your character's head
-- and bobs with your steps. The game reads them only as the UI loads: written
-- later they change nothing, and a reload puts them back to its defaults
-- (rule forever.camera.head-movement-at-load, runs qf975, qf711, q6901,
-- qa6f5). So Core.lua's ADDON_LOADED calls this once; a change on the page
-- asks for a reload. Off: nothing written, the game's own defaults stay.
-- Under the Shoulder Cam page's switch and its tab (a page switch gates all).
-- DynamicCam about to load: left to its Head Tracking. Both clients since
-- 2026-12-12 (Forever only before): written at load it sways on retail too
-- (run q4292).
-- Cost: once per load, eight SetCVar calls when on; nothing per frame.
local HEAD_SWAY_CVARS = {
	{ "headSwayStrength", "test_cameraHeadMovementStrength" },
	{ "headSwayMoving", "test_cameraHeadMovementMovingStrength" },
	{ "headSwayStanding", "test_cameraHeadMovementStandingStrength" },
	{ "headSwayRange", "test_cameraHeadMovementRangeScale" },
	{ "headSwayDeadZone", "test_cameraHeadMovementDeadZone" },
	{ "headSwayMovingDamp", "test_cameraHeadMovementMovingDampRate" },
	{ "headSwayStandingDamp", "test_cameraHeadMovementStandingDampRate" },
	{ "headSwayFirstDamp", "test_cameraHeadMovementFirstPersonDampRate" },
}
ns.HEAD_SWAY_CVARS = HEAD_SWAY_CVARS -- (Dev/ShoulderCamTest.lua, Tools/offline/headsway.lua)
-- Its on/off: the Head Sway tab's own switch (its right-click), off to start
-- (Core.lua's DEFAULTS). A box on the tab till 2026-12-11 (headSway), the
-- user: "why the top head sway toggle button?": two switches for one thing.
local HEAD_SWAY_TAB_KEY = "tabOn:Shoulder Cam/page:headsway"
ns.HEAD_SWAY_TAB_KEY = HEAD_SWAY_TAB_KEY
-- What this load did: "off", "dynamiccam" or "on", and on, each value it
-- wrote (by setting), to tell whether a reload is still owed. Set at every
-- load, so a reload, a logout or a login clears what was owed.
-- (One string of all eight till 2026-12-11: a string per change, and it
-- couldn't say which changed. The user: "track if they have reloaded better".)
local headSwayLoaded
local headSwayLoadedValues = {} -- setting -> the number this load wrote
local function HeadSwayWanted()
	if not ns.PageSetting(HEAD_SWAY_TAB_KEY) then return "off" end
	-- (Experimental settings, as the Shoulder Cam's offset: nothing written
	-- till our notice is accepted, as its own writes. Review 2026-12-11.)
	if not ns.db.shoulderCamNoticed then return "off" end
	if ns.AddonWillLoad and ns.AddonWillLoad("DynamicCam") then return "dynamiccam" end
	return "on"
end
ns.HeadSwayWanted = HeadSwayWanted -- (the tab's DynamicCam line; Tools/offline/headsway.lua)
function ns.ApplyHeadSwayAtLoad()
	headSwayLoaded = HeadSwayWanted()
	if headSwayLoaded ~= "on" then return end
	-- (The game's experimental warning quieted before the first write, not
	-- later at ApplyShoulderCam: this runs at ADDON_LOADED, before it. On
	-- here means the Shoulder Cam is on and its notice accepted, so it's
	-- quieted then anyway. Review 2026-12-11.)
	QuietWarning()
	local db = ns.db
	for _, pair in ipairs(HEAD_SWAY_CVARS) do
		local value = tonumber(db[pair[1]])
		headSwayLoadedValues[pair[1]] = value
		if value then SetCVar(pair[2], value) end
	end
end
-- The number this load wrote for a setting (nil: none written).
function ns.HeadSwayLoadedValue(key)
	return headSwayLoaded == "on" and headSwayLoadedValues[key] or nil
end
-- Whether a setting differs from what this load wrote (on, both times).
-- (Within a hair: a slider saves floor(v / step + 0.5) * step, so 0.3 dragged
-- away and back is 0.30000000000000004, owing a reload for nothing. Checkup
-- 2026-12-11, card Tools/audits/2026-12-11-head-sway-compare.md. Per call: a
-- subtraction, no garbage.)
local function SwayValueChanged(key)
	local now, was = tonumber(ns.GetDB()[key]), headSwayLoadedValues[key]
	if now == nil or was == nil then return now ~= was end
	return math.abs(now - was) > 1e-6
end
-- Whether the page's settings differ from what this load did, and how:
-- "on" (turned on), "off" (turned off or left to DynamicCam), or the number
-- of settings changed. (Off and left to DynamicCam both write nothing: no
-- reload between them.) Cost: 8 number compares, no tables or strings.
function ns.HeadSwayReloadOwed()
	if headSwayLoaded == nil then return false end
	local want = HeadSwayWanted()
	if want ~= headSwayLoaded then
		if want ~= "on" and headSwayLoaded ~= "on" then return false end
		return true, want == "on" and "on" or "off"
	end
	if want ~= "on" then return false end
	local changed = 0
	for _, pair in ipairs(HEAD_SWAY_CVARS) do
		if SwayValueChanged(pair[1]) then changed = changed + 1 end
	end
	if changed == 0 then return false end
	return true, changed
end
function ns.HeadSwayLoadedState() return headSwayLoaded end
-- The reload owed, or none, into our one Reload box (Modules.lua): quiet, so
-- the box comes up on the tab's Reload button or as the settings close, not
-- at each slider step. Then the tab's line, if it's made. Called on every
-- change on the tab, its switch, a page Reset, a profile switch and as the
-- settings close. changed: the player changed one on the tab just now, so
-- closing the settings asks again even after a Later (otherwise only once
-- what's owed differs: a profile switch). Returns what HeadSwayReloadOwed does.
local ShowHeadSwayOwed -- (the tab's, once made)
local lastHow
function ns.CheckHeadSwayReload(changed)
	local owed, how = ns.HeadSwayReloadOwed()
	if owed then
		if ns.NoteReload then
			ns.NoteReload("headsway", L["apply your Head Sway settings"], nil, changed == true or how ~= lastHow)
		end
	elseif ns.DropReloadReason then
		ns.DropReloadReason("headsway")
	end
	lastHow = owed and how or nil
	if ShowHeadSwayOwed then ShowHeadSwayOwed(owed, how) end
	return owed, how
end
local function HeadSwayChanged() ns.CheckHeadSwayReload(true) end
if ns.settingsClosedHooks then
	table.insert(ns.settingsClosedHooks, function() ns.CheckHeadSwayReload() end)
end

-- The Wheel Zoom tab (2026-12-17, a player's wish, Tools/wheel-zoom-plan.md):
-- how far each mouse wheel notch zooms and how long it glides there. Its
-- tab's switch is its on/off; Core.lua's zoom keys do the rest.
function ns.BuildShoulderWheelZoomTab(host, kit)
	local top = CreateFrame("Frame", nil, host)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 1)
	local stack = kit.Stack(top, "check", true)
	-- (No paragraph under it: its words are the header's tip, the user 2026-12-17:
	-- "tighten up the menu". A FontString takes no mouse: a frame over it does.)
	local header = stack:Header(host, L["Wheel Zoom"])
	local tip = CreateFrame("Frame", nil, host)
	tip:SetAllPoints(header)
	tip:EnableMouse(true)
	kit.Tooltip(tip, L["A smooth mouse wheel zoom: you choose how far each notch goes and how long it glides there."])
	header.tipFrame = tip -- (the tests)
	-- (2026-12-20, a retail player: Camera speed 5 did nothing. With DynamicCam
	-- loaded the Shoulder Cam, and Wheel Zoom with it, stands aside and the wheel
	-- goes to its zoom (ShoulderOn, Core.lua's zoom keys), so the sliders below
	-- change nothing: grey, and a line saying whose zoom it is. Asked when the
	-- page is drawn: a few calls, nothing a frame.)
	local function Aside() return ns.FeatureYieldedTo and ns.FeatureYieldedTo("shoulderCam") end
	local asideNote
	do
		local who = Aside()
		if who then
			asideNote = stack:Note(host, L["%s is zooming the camera, so Wheel Zoom stays off while it's loaded. These settings do nothing until it's off."]:format(who), 330)
		end
	end
	local function On()
		return ns.PageSetting(ns.WHEEL_ZOOM_TAB_KEY) == true and not Aside()
	end
	-- (Every slider here reaches Off at its least, the user 2026-12-18. Off by
	-- slider: Each notch the game's own 1 yard, Glide the game's own zoom, Camera
	-- speed the game's own speed (1, or less, writes nothing), Extra each notch none.)
	local function Yards(value) return value <= 0 and L["Off"] or L["%.1f yards"]:format(value) end
	-- (Two cards, Smooth and Action, 2026-12-21, the user: not a tick box. Only
	-- the picked one's settings show: each set on a frame of its own, laid under
	-- the cards. recordAs: Reset page counts them as this tab's.)
	local cards = ns.BuildWheelZoomCards(host, kit, On)
	stack:Add(cards, "check")
	local function Part()
		local part = CreateFrame("Frame", nil, host)
		part:SetAllPoints(host)
		part.recordAs = host.recordAs or host
		local under = CreateFrame("Frame", nil, part)
		under:SetSize(1, 1)
		under:SetPoint("TOPLEFT", cards, "BOTTOMLEFT", 0, 0)
		return part, kit.Stack(under, "check", true)
	end
	local smooth, action
	smooth, stack = Part()
	local actionStack
	action, actionStack = Part()
	local line, pause, speed = ns.BuildWheelZoomAction(action, actionStack, kit, On)
	cards.smooth, cards.action = smooth, action
	local step = stack:Add(kit.Slider(smooth, "wheelZoomStep", L["Each notch"], 0, 10, 0.5, Yards), "slider")
	kit.Tooltip(step, L["How far one notch of the mouse wheel zooms. At Off, the game's own 1 yard."])
	kit.GreyUnless(step, On)
	local glide = stack:Add(kit.Slider(smooth, "wheelZoomGlide", L["Glide"], 0, 1, 0.05,
		function(value) return value <= 0 and L["Off"] or L["%.2f sec"]:format(value) end), "slider")
	kit.Tooltip(glide, L["How long the camera takes to glide to each notch. At Off, the game's own zoom."])
	kit.GreyUnless(glide, On)
	-- (Camera speed, 2026-12-18, a player's report: the game's camera eases to
	-- each zoom goal and Glide can't shorten that. 1 writes nothing.)
	local rate = stack:Add(kit.Slider(smooth, "wheelZoomRate", L["Camera speed"], 0, 5, 0.1,
		function(value) return value <= 1 and L["Off"] or L["%.1fx"]:format(value) end), "slider")
	kit.Tooltip(rate, L["Higher zooms farther and faster when you scroll quickly. A single scroll stays fine. At Off (1 or less), the game's own."])
	kit.GreyUnless(rate, On)
	stack:Header(smooth, L["Scrolling fast"])
	local fast = stack:Add(kit.Check(smooth, "wheelZoomFast", L["Faster when you scroll fast"],
		L["A notch soon after the last one goes further."], function(value)
			ns.GetDB().wheelZoomFast = value
			if ns.RefreshOptions then ns.RefreshOptions() end
		end), "check")
	kit.GreyUnless(fast, On)
	local extra = stack:Add(kit.Slider(smooth, "wheelZoomFastStep", L["Extra each notch"], 0, 10, 0.5, Yards),
		"slider", 16)
	kit.Tooltip(extra, L["How much further each notch goes when you scroll fast. At Off, none."])
	kit.GreyUnless(extra, function() return On() and ns.GetDB().wheelZoomFast ~= false end)
	ns.wheelZoomTab = { step = step, glide = glide, rate = rate, fast = fast, extra = extra, header = header, tip = tip, note = asideNote,
		cards = cards, line = line, pause = pause, speed = speed, smooth = smooth, action = action } -- (the tests: Find, r:Overlaps)
	cards:Refresh()
end

-- A round dot of one color.
local function WheelDot(parent, size, r, g, b, layer)
	local dot = parent:CreateTexture(nil, layer or "ARTWORK")
	dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
	dot:SetVertexColor(r, g, b)
	dot:SetSize(size, size)
	return dot
end
local function WheelBar(parent, w, h, r, g, b, a, layer)
	local bar = parent:CreateTexture(nil, layer or "ARTWORK")
	bar:SetColorTexture(r, g, b, a or 1)
	bar:SetSize(w, h)
	return bar
end
-- A tile to pick one of a few: dark, gold-edged when picked.
local function WheelTile(parent, w, h, text)
	local tile = CreateFrame("Button", nil, parent)
	tile:SetSize(w, h)
	local back = WheelBar(tile, w, h, 0.1, 0.1, 0.12, 0.9, "BACKGROUND")
	back:SetAllPoints(tile)
	local edges = {}
	for i, at in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
		{ "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = WheelBar(tile, 2, 2, 0.91, 0.73, 0.14, 1, "BORDER")
		edge:SetPoint(at[1])
		edge:SetPoint(at[2])
		edges[i] = edge
	end
	local words = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	words:SetText(text)
	tile.words = words
	function tile:Pick(on)
		for _, edge in ipairs(edges) do edge:SetShown(on) end
		back:SetColorTexture(on and 0.14 or 0.1, on and 0.12 or 0.1, on and 0.08 or 0.12, 0.9)
		words:SetFontObject(on and "GameFontNormal" or "GameFontHighlight")
	end
	return tile
end

-- The two cards, each with its camera moving on its line: Smooth gliding,
-- Action hopping from stop to stop and back. Cost: two SetPoints a frame while the tab
-- is on screen, nothing otherwise.
local WHEEL_CARD_PATH = { 0, 1, 2, 3, 2, 1 } -- (the Action card's marker, stop by stop)
function ns.BuildWheelZoomCards(host, kit, On)
	local row = CreateFrame("Frame", nil, host)
	row:SetSize(440, 74)
	local list = {}
	for i, each in ipairs({ { false, L["Smooth"], L["Every notch of the wheel zooms a little."] },
		{ true, L["Action"], L["A scroll goes to the next stop, and the one after waits."] } }) do
		local card = WheelTile(row, 214, 74, each[2])
		card:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * 226, 0)
		card.words:SetPoint("BOTTOM", card, "BOTTOM", 0, 12)
		local rail = WheelBar(card, 170, 2, 0.35, 0.33, 0.29)
		rail:SetPoint("TOP", card, "TOP", 0, -22)
		if each[1] then
			for stop = 0, 3 do
				local dot = WheelDot(card, 7, 0.6, 0.57, 0.51, "OVERLAY")
				dot:SetPoint("CENTER", rail, "LEFT", stop * 56.6, 0)
			end
		end
		card.rail = rail
		card.marker = WheelBar(card, 14, 10, 0.91, 0.73, 0.14, 1, "OVERLAY")
		card.marker:SetPoint("CENTER", rail, "LEFT", 0, 0)
		card.value = each[1]
		card:SetScript("OnClick", function()
			if not On() then return end
			ns.GetDB().wheelZoomAction = each[1]
			row:Refresh() -- (the cards and which settings show, at once)
			if ns.RefreshOptions then ns.RefreshOptions() end
		end)
		kit.Tooltip(card, each[3])
		card.searchLabel = each[2]
		card.searchEdges = { top = card, bottom = card, left = card, right = card }
		list[i] = card
	end
	local t = 0
	row:SetScript("OnUpdate", function(_, elapsed)
		t = (t + elapsed) % 6
		-- (Smooth: there and back. Action: a quick hop, then a rest, four stops.)
		local glide = 1 - math.abs(t / 3 - 1)
		list[1].marker:SetPoint("CENTER", list[1].rail, "LEFT", glide * 170, 0)
		local beat = t -- (a second a stop)
		local from = math.floor(beat)
		local part = math.min(1, (beat - from) / 0.12)
		-- (Up the stops and back down one at a time: 1 2 3 4 3 2, then round again.)
		local back = WHEEL_CARD_PATH[(from - 1) % 6 + 1]
		local stop = back + (WHEEL_CARD_PATH[from % 6 + 1] - back) * part
		list[2].marker:SetPoint("CENTER", list[2].rail, "LEFT", stop * 56.6, 0)
	end)
	row.list = list
	row.settingKey = "wheelZoomAction"
	kit.RecordKey(host, "wheelZoomAction")
	function row:Refresh()
		local action = ns.GetDB().wheelZoomAction == true
		for _, card in ipairs(list) do
			card:Pick(card.value == action)
			card:SetAlpha(On() and 1 or 0.4)
		end
		if self.smooth then self.smooth:SetShown(not action) end
		if self.action then self.action:SetShown(action) end
	end
	kit.AddControl(row)
	return row
end

-- Action's settings: the stops on a line out from you (drag a dot to set how
-- far, the camera going there as you drag; click one to turn it off), the
-- pause and the camera speed. The stop the camera is on has a gold ring. Cost:
-- while the line is on screen one GetCameraZoom a frame; the dots are redone
-- only when the camera moves on or off a stop.
local WHEEL_STOP_WORDS = { L["First person"], L["Behind"], L["Medium"], L["Far"], L["Max"] }
function ns.BuildWheelZoomAction(part, stack, kit, On)
	local WIDTH, LEFT, SPAN, GAP = 440, 56, 344, 50
	local line = CreateFrame("Frame", nil, part)
	line:SetSize(WIDTH, 96)
	local stops = ns.WHEEL_ZOOM_STOPS
	local function Far() return 15 * math.max(1, tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) end
	local function Yards(i)
		local stop = stops[i]
		return stop.at or math.min(tonumber(stop.key and ns.GetDB()[stop.key]) or Far(), Far())
	end
	local function X(yards) return LEFT + math.sqrt(math.max(0, yards) / Far()) * SPAN end
	local rail = WheelBar(line, SPAN, 4, 0.3, 0.28, 0.24)
	rail:SetPoint("LEFT", line, "TOPLEFT", LEFT, -40)
	local head = WheelDot(line, 12, 0.44, 0.71, 1)
	head:SetPoint("CENTER", line, "TOPLEFT", 18, -32)
	local body = WheelDot(line, 20, 0.44, 0.71, 1)
	body:SetPoint("CENTER", line, "TOPLEFT", 18, -46)
	local dots, held, lit = {}, nil, nil -- (lit: the stop the camera is on, its ring gold)
	local function Lay()
		local at = {}
		for i = 1, #stops do at[i] = X(Yards(i)) end
		-- (Never on top of each other, a short farthest zoom say.)
		for i = #stops - 1, 2, -1 do at[i] = math.min(at[i], at[i + 1] - GAP) end
		local db = ns.GetDB()
		for i, dot in ipairs(dots) do
			local on = db[stops[i].skip] ~= true
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", line, "TOPLEFT", at[i], -40)
			if i == lit then
				dot.ring:SetVertexColor(0.91, 0.73, 0.14)
			else
				dot.ring:SetVertexColor(on and 0.95 or 0.35, on and 0.93 or 0.33, on and 0.9 or 0.29)
			end
			dot.hole:SetShown(not on)
			dot.name:SetFontObject(on and "GameFontHighlightSmall" or "GameFontDisableSmall")
			dot.yards:SetText(stops[i].key and L["%d yd"]:format(math.floor(Yards(i) + 0.5)) or "")
		end
	end
	local function Drag(dot)
		local scale = line:GetEffectiveScale()
		local x = GetCursorPosition() / scale - (line:GetLeft() or 0)
		if not held.moved and math.abs(x - held.x) < 4 then return end
		held.moved = true
		local i, db = dot.index, ns.GetDB()
		if not stops[i].key then return end
		local share = math.max(0, math.min(1, (x - LEFT) / SPAN))
		local low = math.floor(Yards(i - 1)) + 1
		local high = math.max(low, math.ceil(Yards(i + 1)) - 1)
		local yards = math.max(low, math.min(high, math.floor(share * share * Far() + 0.5)))
		if yards == db[stops[i].key] and db[stops[i].skip] ~= true then return end
		db[stops[i].key], db[stops[i].skip] = yards, false
		held.sent = ns.WheelZoomShow(yards, held.sent)
		Lay()
	end
	local function Let(dot)
		if not held then return end
		local moved = held.moved
		held = nil
		dot:SetScript("OnUpdate", nil)
		if not moved and On() then
			local db = ns.GetDB()
			db[stops[dot.index].skip] = db[stops[dot.index].skip] ~= true
		end
		Lay()
	end
	for i = 1, #stops do
		local dot = CreateFrame("Button", nil, line)
		dot:SetSize(28, 28)
		dot.index = i
		dot.ring = WheelDot(dot, 18, 1, 1, 1)
		dot.ring:SetPoint("CENTER")
		dot.hole = WheelDot(dot, 12, 0.08, 0.08, 0.1, "OVERLAY")
		dot.hole:SetPoint("CENTER")
		-- (The words on the line, not the little button: on it they were cut.)
		dot.name = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		dot.name:SetPoint("TOP", dot, "CENTER", 0, -16)
		dot.name:SetText(WHEEL_STOP_WORDS[i])
		dot.yards = line:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		dot.yards:SetPoint("TOP", dot.name, "BOTTOM", 0, -2)
		dot:SetScript("OnMouseDown", function(self, button)
			if button ~= "LeftButton" or not On() then return end
			held = { x = GetCursorPosition() / line:GetEffectiveScale() - (line:GetLeft() or 0) }
			self:SetScript("OnUpdate", Drag)
		end)
		dot:SetScript("OnMouseUp", Let)
		dot:SetScript("OnHide", function(self) held = nil self:SetScript("OnUpdate", nil) end)
		kit.Tooltip(dot, stops[i].key and L["Drag to set how far this stop is. Click to turn it off or on."]
			or L["Click to turn this stop off or on."])
		dots[i] = dot
	end
	line:SetScript("OnUpdate", function()
		-- (The dot the camera is on turns gold; the dots are redone only when that changes.)
		local zoom, now = GetCameraZoom(), nil
		if type(zoom) == "number" then
			for i = 1, #stops do
				if math.abs(zoom - Yards(i)) < 0.5 then now = i break end
			end
		end
		if now ~= lit then
			lit = now
			Lay()
		end
	end)
	line.dots = dots
	line.searchLabel = L["Stops"]
	line.searchEdges = { top = line, bottom = line, left = line, right = line }
	for _, stop in ipairs(stops) do
		kit.RecordKey(part, stop.skip)
		if stop.key then kit.RecordKey(part, stop.key) end
	end
	function line:Refresh()
		self:SetAlpha(On() and 1 or 0.4)
		Lay()
	end
	kit.AddControl(line)
	stack:Add(line, "check")

	local pause = CreateFrame("Frame", nil, part)
	pause:SetSize(WIDTH, 24)
	local words = pause:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	words:SetPoint("LEFT", pause, "LEFT", 2, 0)
	words:SetText(L["Pause"])
	pause.tiles = {}
	local box -- (the seconds, right of the tiles: any pause typed over)
	for i, each in ipairs({ { 0.3, L["Short"] }, { 1, L["Normal"] }, { 2.5, L["Long"] } }) do
		local tile = WheelTile(pause, 78, 24, each[2])
		tile:SetPoint("LEFT", pause, "LEFT", 150 + (i - 1) * 82, 0)
		tile.words:SetPoint("CENTER")
		tile.value = each[1]
		tile:SetScript("OnClick", function()
			if not On() then return end
			-- (Half-typed in the box: dropped, not saved over this as it loses focus.)
			if box:HasFocus() then
				box.cancelled = true
				box:ClearFocus()
			end
			ns.GetDB().wheelZoomPause = each[1]
			pause:Refresh()
		end)
		kit.Tooltip(tile, L["How long before another scroll the same way moves on again."])
		pause.tiles[i] = tile
	end
	box = ns.SkinEditBox(CreateFrame("EditBox", nil, pause, "InputBoxTemplate"))
	box:SetSize(40, 20)
	box:SetAutoFocus(false)
	box:SetMaxLetters(4)
	box:SetJustifyH("RIGHT")
	box:SetPoint("LEFT", pause, "LEFT", 406, 0)
	local unit = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	unit:SetPoint("LEFT", box, "RIGHT", 4, 0)
	unit:SetText(L["sec"])
	local function Now() return tostring(tonumber(ns.GetDB().wheelZoomPause) or 1) end
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEscapePressed", function(self)
		self.cancelled = true
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusLost", function(self)
		-- (A comma counts as the point. Not a number above 0: as it was.)
		local typed = not self.cancelled and On() and tonumber((self:GetText():gsub(",", ".")))
		self.cancelled = nil
		if typed and typed > 0 then
			ns.GetDB().wheelZoomPause = math.floor(math.max(0.1, math.min(5, typed)) * 100 + 0.5) / 100
		end
		self:SetText(Now())
		pause:Refresh()
	end)
	kit.Tooltip(box, L["How long before another scroll the same way moves on again."])
	pause.box = box
	pause.searchLabel = L["Pause"]
	pause.searchEdges = { top = pause, bottom = pause, left = pause, right = pause }
	pause.settingKey = "wheelZoomPause"
	kit.RecordKey(part, "wheelZoomPause")
	function pause:Refresh()
		local now = tonumber(ns.GetDB().wheelZoomPause) or 1
		self:SetAlpha(On() and 1 or 0.4)
		for _, tile in ipairs(self.tiles) do tile:Pick(math.abs(tile.value - now) < 0.01) end
		if not self.box:HasFocus() then self.box:SetText(Now()) end
	end
	kit.AddControl(pause)
	stack:Add(pause, "check")

	local speed = stack:Add(kit.Slider(part, "wheelZoomActionSpeed", L["Camera speed"], 1, 5, 0.5,
		function(value) return L["%.1fx"]:format(value) end), "slider")
	kit.Tooltip(speed, L["How fast the camera gets to the next stop."])
	kit.GreyUnless(speed, On)
	return line, pause, speed
end

function ns.CreateShoulderCamPanel(kit)
	if not ns.ShoulderCamUnlocked() then return end -- (no page: locked, above)
	-- (A check given its own change function saves nothing itself: this saves, then runs it.)
	-- (Saved, then the page refreshed: a control greyed by another one follows
	-- it at once.)
	local function SaveThen(key, fn)
		return function(value)
			ns.GetDB()[key] = value
			fn()
			if ns.RefreshOptions then ns.RefreshOptions() end
		end
	end
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Shoulder Cam"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title,
		L["The camera sits over your shoulder, with you to one side of the screen."])
	-- (No Experimental notice since 2026-12-10, the user: "get rid of the
	-- experimental section". It had been added 2026-11-20.)
	local switch = kit.PageSwitch(content, "shoulderCam", L["Enable Page"],
		L["Moves the camera over your shoulder, using one of Blizzard's experimental camera settings."], intro, function()
			ns.ApplyShoulderCam()
			-- (No profile offered any more: the camera works on any profile, and
			-- the Follow HUD tab puts the frames that follow you on yours.)
		end)
	-- The Follow HUD tab's rows: (Floating combat text: not on WoW Forever,
	-- where it can never move: the game's text has a secret place there, even
	-- out of a fight (engine rule forever.combattext.copy-secret-words). Text
	-- on You is its row there. Retail keeps this one, untested there.)
	local function RowShown(key)
		if key == "shoulderCamFollowRangeHint" then -- (Range Vision: a Vision, only with Visions loaded)
			return not ns.ModuleLoaded or ns.ModuleLoaded("visions") and true or false
		end
		if key == "shoulderCamFollowCraftVision" then return ns.CraftVisionFollowsShoulder == true end -- (dev: Craft Vision loaded)
		if key == "shoulderCamFollowSelfText" then -- (the copy that can move: Style's code, Forever's)
			return not ns.isRetail and (not ns.ModuleLoaded or ns.ModuleLoaded("style")) and true or false
		end
		return ns.isRetail or key ~= "shoulderCamFollowCombatText"
	end
	ns.ShoulderFollowRowShown = RowShown -- (Tools/offline/selftextpage.lua)

	-- The Controls page (2026-12-22, the user: the camera menu as a folder): Turning, Sway, Mouse
	-- and Wheel, four tabs that run with the Shoulder Cam on or off. Its frames here at login; its
	-- tabs are built with the Shoulder Cam page's (MakeBody makes both, whichever opens first).
	local ccanvas, ccontent = kit.CreateScrollPage()
	local ctitle = kit.Label(ccontent, "GameFontNormalLarge", L["Controls"])
	ctitle:SetPoint("TOPLEFT", 16, -16)
	-- (The "?" by the title: the page's switch in the top line goes past it, Options.lua's MakeHeaderSwitch.)
	local cintro = kit.PageIntro(ccontent, ctitle,
		L["How the camera turns, sways and zooms, and what the mouse does, with or without the Shoulder Cam."])
	local cswitch = kit.PageSwitch(ccontent, "cameraControls", L["Enable Page"],
		L["Turns Turning, Sway, Mouse Look and Wheel Zoom on or off."], cintro, function()
			ns.ApplyShoulderCam()
		end)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Its form and mount
	-- events (the Calibrate tab's, ShoulderCalibrate.lua) only redraw that tab
	-- while it shows. Not indented a step more, to keep the change small.)
	local function MakeBody()
	local function IfOn() return ns.PageSetting("shoulderCam") end
	-- (Three folder tabs: the camera's settings, built on content as before and
	-- moved onto the first tab (Adopt, below), the frames that follow you, and
	-- which of our cameras it stays on through.)
	-- (Turning its own tab since 2026-12-09, the user: "i want turning in its
	-- own tab". Each tab's switch keeps the name it had by its old place
	-- (switchId): put in second, Turning would have taken Follow HUD's.)
	local tabList = {
		{ L["Shoulder"], L["Where you sit on the screen, and when the camera steps back behind you."],
			title = L["Shoulder Cam"] },
		{ L["Follow HUD"], L["Which frames slide with you while the camera is over your shoulder."],
			noSwitch = true, off = function() return not ns.GetDB().shoulderCamFrames end }, -- (its switch: below)
		{ L["Cameras"], L["Which of Cinematic's cameras keep the Shoulder Cam on while they play."] },
	}
	-- (Last: measuring your race, sex and form, ShoulderCalibrate.lua.)
	tabList[#tabList + 1] = { L["Calibrate"], L["Measure where you sit for your race, sex and form, and share it."] }
	for i, tab in ipairs(tabList) do tab.switchId = i end
	-- (Forever's Gamepad tab, 4th, went 2026-12-10 (the Shoulder Cam works
	-- with the gamepad UI now): Calibrate keeps its switch's name, 5 there.)
	if not ns.isRetail then tabList[#tabList].switchId = 5 end
	-- (Turning, Sway, Mouse and Wheel are the Controls page's tabs since 2026-12-22, the user: the
	-- camera menu as a folder, and they don't need the Shoulder Cam. Built below, their switches
	-- keep the names they had: tabOn:Shoulder Cam/page:turning, headsway, mouselook, wheelzoom.)
	-- (Head Sway after Turning, 2026-12-11, the user: its own tab. Its tip
	-- says a reload's needed before any change: the user, the same day.)
	-- (The tabs' names short so the row fits one line, 2026-12-17, the user: "Shoulder. Sway. Mouse. Wheel."
	-- title: the full name, first in the tab's tip.)
	-- (Mouse Look after Head Sway, 2026-12-16, the user: MouseLook.lua builds it.)
	-- (Wheel Zoom after Mouse Look, 2026-12-17.)
	local controlTabs = {
		{ L["Turning"], L["When the camera turns toward an NPC you talk to or the enemy you target."],
			switchId = "turning" },
		{ L["Sway"],
			L["The camera follows your character's head, so the view bobs with your steps. Changes here apply after a reload or your next login."],
			switchId = "headsway", title = L["Head Sway"] },
		{ L["Mouse"],
			L["A key hides the cursor and turns the camera with the mouse, with no button held."], switchId = "mouselook",
			title = L["Mouse Look"] },
		{ L["Wheel"],
			L["How far each mouse wheel notch zooms, and how smoothly."], switchId = "wheelzoom", title = L["Wheel Zoom"] },
		-- (Follow after Wheel, 2026-12-23, the user: the Auto-run and RP Walk Cams' turn follow, FollowTurns.lua.)
		-- (Follow Turns in full, 2026-12-24, the user: "Follow" alone didn't say follow what.)
		{ L["Follow Turns"], L["The camera holds still while you turn with a key, then glides back behind you."],
			switchId = "followturns" },
		stateId = "Controls/page", -- (its open tab kept apart from the Shoulder Cam page's)
	}
	local TURNING_TAB, HEAD_SWAY_TAB, MOUSE_LOOK_TAB, WHEEL_ZOOM_TAB, FOLLOW_TAB = 1, 2, 3, 4, 2
	local CAMERAS_TAB = FOLLOW_TAB + 1
	local calibrateTab = #tabList
	local tabHosts, PickTab, TabsShown, Adopt, _, _, tabFrames = ns.PageTabsBelow(content, switch, tabList, "Shoulder Cam/page", nil, nil, 1)
	-- (The Follow HUD tab's own switch is whether frames follow you, its
	-- right-click: no box of its own on it since 2026-12-13, the user: "do we
	-- need this top setting if the tab manages it?")
	ns.tabSwitchHooks["shoulderCamFrames"] = function() ns.ShoulderUpdateFollow() end
	ns.TabContainer(tabFrames[FOLLOW_TAB], tabHosts[FOLLOW_TAB], "shoulderCamFrames", "shoulderCam")
	-- (The Controls page's four tabs, in their own row: their switches keep their old names, the
	-- id of this call. No adopted tab, nothing placed on its content first.)
	local controlHosts, ControlPick, ControlTabsShown, _, _, _, controlFrames =
		ns.PageTabsBelow(ccontent, cswitch, controlTabs, "Shoulder Cam/page")
	-- (For Dev/ShoulderCamTest.lua's shoulderpage: the tabs and the little screen.)
	ns.shoulderCamPage = { hosts = tabHosts, Pick = PickTab, CALIBRATE_TAB = calibrateTab,
		FOLLOW_TAB = FOLLOW_TAB, followTab = tabFrames[FOLLOW_TAB], tabs = tabFrames }
	ns.controlsPage = { hosts = controlHosts, Pick = ControlPick, tabs = controlFrames, canvas = ccanvas,
		TURNING_TAB = TURNING_TAB, HEAD_SWAY_TAB = HEAD_SWAY_TAB, MOUSE_LOOK_TAB = MOUSE_LOOK_TAB,
		WHEEL_ZOOM_TAB = WHEEL_ZOOM_TAB, FOLLOW_TURNS_TAB = 5 }
	-- (Its tab flipped: the wheel's keys follow at once.)
	ns.tabSwitchHooks[ns.WHEEL_ZOOM_TAB_KEY] = function() ns.ApplyShoulderCam() end
	-- (Turning's tab flipped: its turns start or give back at once, with or without the Shoulder Cam.)
	ns.tabSwitchHooks[TURNING_TAB_KEY] = function() ns.ApplyShoulderCam() end
	-- (Follow's tab flipped: its row is read again at once.)
	ns.tabSwitchHooks["tabOn:Shoulder Cam/page:followturns"] = function() if ns.FollowTurnsAsk then ns.FollowTurnsAsk() end end
	local stack = kit.Stack(switch, "check", true)

	-- Show in first (the user, 2026-12-11: "can we put the show in row at the
	-- top?"), then Position (2026-12-09: "the 1st two things a person sees is
	-- vertical offset and horizontal offset").
	local header = stack:Header(content, L["Show in"])
	local lastRow = ns.ShowTable(content, header, {
		opts = { quiet = true, cam = true, anyFight = true }, underHeader = true,
		{ key = ROW_KEY, label = L["Shoulder Cam"], alwaysKey = "shoulderCamAlways",
			alwaysOn = function() return ns.GetDB().shoulderCamAlways end,
			setAlways = function(value) ns.GetDB().shoulderCamAlways = value ns.ApplyShoulderCam() end,
			alwaysTip = L["Over your shoulder everywhere, so the other columns don't matter."],
			apply = ns.ApplyShoulderCam },
	}, L["Shoulder Cam"])
	stack:Continue(lastRow, "label")

	-- (Horizontal offset: Side on screen till 2026-12-09, Spot before that;
	-- Vertical offset: Height on screen. The settings keep their names.)
	-- Each applies as it's dragged (ns.ApplyShoulderCam: the driver woken, the
	-- offset written now). Before, the slider only saved it, and the driver
	-- read it at its next look, up to REST_POLL (0.5 s) later while settled.
	-- Cost: a drag step only, one ApplyShoulderCam (a few CVar reads and
	-- writes, your size worked out again: ~0.03 ms), no tables.
	local preview -- (the little screen beside them, below)
	local function OffsetChanged()
		ns.ApplyShoulderCam()
		if preview then preview:Paint() end
	end
	stack:Header(content, L["Position"])
	local spot = stack:Add(kit.Slider(content, "shoulderCamSpot", L["Horizontal offset"], 5, 40, 1, "%d%%", 100,
		OffsetChanged), "slider")
	kit.Tooltip(spot, L["How far from the middle of the screen you sit."])
	kit.GreyUnless(spot, IfOn)
	-- (User 2026-12-09: a player's "a little lower".)
	local heightSlider = stack:Add(kit.Slider(content, "shoulderCamHeight", L["Vertical offset"], -100, 100, 5, "%d%%", 100,
		OffsetChanged), "slider")
	kit.Tooltip(heightSlider, L["Over 0 you sit lower on the screen and see more of the sky ahead, most when zoomed out. Under 0 you sit higher than the game puts you."])
	kit.GreyUnless(heightSlider, IfOn)
	-- (The floor for Vertical offset's drop, drive.tilt.Room: the user, 2026-12-10.
	-- Under it, indented, since mock C (the user, 2026-12-11): on the Follow HUD tab
	-- till then, where what it bounds wasn't.)
	local floor = stack:Add(kit.Slider(content, "shoulderCamFramesFloor", L["Lowest point"], -100, 400, 5, "%+d", nil,
		function() if ns.ShoulderFollowWake then ns.ShoulderFollowWake() end end),
		"slider", 16)
	kit.Tooltip(floor, L["How low the frames that follow you can go as Vertical offset sits you lower: this far above the top of your action bars."])
	kit.GreyUnless(floor, function() return IfOn() and ns.GetDB().shoulderCamFrames end)
	-- (One tick for the side, user 2026-11-15: ticked over the left shoulder.)
	local left = kit.Check(content, "shoulderCamSide", L["Left shoulder"],
		L["Puts the camera over your left shoulder instead of your right."], function(value)
			ns.GetDB().shoulderCamSide = value and "left" or "right"
			OffsetChanged()
		end)
	left.Refresh = function(self) self:SetChecked(ns.GetDB().shoulderCamSide == "left") end
	kit.GreyUnless(stack:Add(left, "check"), IfOn)
	-- (The swap key on the tick's line, user 2026-11-15.)
	local key = kit.CreateKeybindButton(content, SWAP_ACTION, 1)
	key:SetPoint("LEFT", left, "LEFT", 200, 0)
	-- The on/off key (user 2026-11-16), the same binding as the Keybinds page's
	-- row: an inline row, its button in the sliders' column. Never greyed: it's
	-- how the camera comes on.
	local toggleKey = kit.CreateKeybindButton(content, TOGGLE_ACTION, 1)
	toggleKey.inlineName = L["Toggle Shoulder Cam"]
	stack:Add(toggleKey, "dropdown")

	-- The little screen (2026-12-09, the user's "i need it to look nicer"):
	-- where you sit at 8 yards, your portrait on a sky and ground, moved as
	-- the sliders are. Sideways: the share of the screen's width the offset
	-- keeps there (ns.ShoulderSpotAt, held by SPOT_HOLD as SpotYards holds
	-- it). Down: the tilt's, rule forever.dynamicpitch.pad-curve at 8 yards,
	-- 12.5% of half the screen at the pad's 0.4 to 25.6% at 0.2, none at 0.
	-- Cost: painted as the page refreshes or a slider moves, two SetPoints.
	do
		-- (Past the sliders' values (room for "100%"), as wide as the page has
		-- room for, 96 to 160: at 176 wide it ran past the page's edge in
		-- English and German, and at the page's right edge Russian's values
		-- sat on it, their names push the sliders right. The Menu Lab, 2026-12-09.)
		local W, H, ZOOM, MOST, LEAST, EDGE = 160, 90, 8, 160, 96, 24
		preview = CreateFrame("Frame", nil, content)
		preview:SetSize(W + 2, H + 2)
		preview:SetPoint("TOPLEFT", spot, "TOPRIGHT", 58, 6)
		local edge = preview:CreateTexture(nil, "BACKGROUND")
		edge:SetAllPoints()
		edge:SetColorTexture(0.35, 0.3, 0.18, 1)
		local sky = preview:CreateTexture(nil, "BORDER")
		sky:SetPoint("TOPLEFT", 1, -1)
		sky:SetPoint("BOTTOMRIGHT", -1, 1)
		sky:SetColorTexture(0.16, 0.22, 0.29, 1)
		local ground = preview:CreateTexture(nil, "ARTWORK")
		ground:SetPoint("BOTTOMLEFT", 1, 1)
		ground:SetPoint("BOTTOMRIGHT", -1, 1)
		ground:SetHeight(H * 0.42)
		ground:SetColorTexture(0.22, 0.27, 0.16, 1)
		local across = preview:CreateTexture(nil, "ARTWORK", nil, 1)
		across:SetColorTexture(1, 1, 1, 0.18)
		across:SetPoint("LEFT", 1, 0)
		across:SetPoint("RIGHT", -1, 0)
		across:SetHeight(1)
		local down = preview:CreateTexture(nil, "ARTWORK", nil, 1)
		down:SetColorTexture(1, 1, 1, 0.18)
		down:SetPoint("TOP", 0, -1)
		down:SetPoint("BOTTOM", 0, 1)
		down:SetWidth(1)
		local you = preview:CreateTexture(nil, "OVERLAY")
		you:SetSize(24, 24)
		preview.you = you
		ns.shoulderCamPage.preview = preview
		local caption = kit.Label(content, "GameFontDisableSmall", L["Where you sit at 8 yards."])
		caption:SetPoint("TOP", preview, "BOTTOM", 0, -4)
		caption.searchSkip = true
		-- (No wider than the screen, on two lines if need be: Spanish's ran
		-- left onto the sliders' values, the Menu Lab 2026-12-11.)
		caption:SetWidth(W + 2)
		function preview.Paint()
			local left, right = preview:GetLeft(), content:GetRight()
			if left and right then
				W = math.floor(math.max(LEAST, math.min(MOST, right - EDGE - left)))
				H = math.floor(W * 9 / 16 + 0.5)
				preview:SetSize(W + 2, H + 2)
				caption:SetWidth(W + 2)
				ground:SetHeight(H * 0.42)
			end
			local db = ns.GetDB()
			local near = tonumber(db.shoulderCamSpot) or 0.2
			local share = math.min(ns.ShoulderSpotAt(ZOOM, true), near * SPOT_HOLD / ZOOM)
			local side = db.shoulderCamSide == "left" and 1 or -1 -- (over the right shoulder: you sit left)
			local height = tonumber(db.shoulderCamHeight) or 0
			-- (Under 0 higher: the measured lift, 0.125 of half the screen at -100%, rule forever.dynamicpitch.pad-high-cap.)
			local lower = height > 0 and (0.125 + 0.131 * math.min(1, height)) or height < 0 and 0.125 * math.max(-1, height) or 0
			you:ClearAllPoints()
			you:SetPoint("CENTER", preview, "CENTER", side * share * W, -lower * H / 2)
			SetPortraitTexture(you, "player")
		end
		preview.Refresh = preview.Paint
		function preview.SetEnabled(self, enabled)
			self:SetAlpha(enabled and 1 or 0.45)
			caption:SetAlpha(enabled and 1 or 0.45)
		end
		kit.AddControl(preview)
		kit.GreyUnless(preview, IfOn)
	end

	-- Zoomed out: nearer the middle far out, where walls catch the camera
	-- (user 2026-11-17). Unset, false: it follows Horizontal offset, so one
	-- moved there stays as it was zoomed out too.
	stack:Header(content, L["Zoomed out"])
	stack:Note(content, L["Sit nearer the middle zoomed out, so walls catch the camera less."], 440)
	local spotFar = stack:Add(kit.Slider(content, { key = "shoulderCamSpotFar",
		get = function() return ns.db.shoulderCamSpotFar or ns.db.shoulderCamSpot or 0.2 end,
		set = function(value) ns.db.shoulderCamSpotFar = value end }, L["Horizontal offset zoomed out"], 0, 40, 1,
		"%d%%", 100, OffsetChanged), "slider")
	kit.Tooltip(spotFar, L["How far from the middle you sit when zoomed out. Set it lower than Horizontal offset to keep the camera from catching on walls, which only happens zoomed out."])
	kit.GreyUnless(spotFar, IfOn)
	local spotFarAt = stack:Add(kit.Slider(content, "shoulderCamSpotFarAt", L["Zoomed out at"], 8, 30, 1,
		L["%d yards"], nil, OffsetChanged), "slider")
	kit.Tooltip(spotFarAt, L["The camera distance where you reach Horizontal offset zoomed out. Between 5 yards and this distance, you slide from Horizontal offset to Horizontal offset zoomed out."])
	kit.GreyUnless(spotFarAt, IfOn)

	stack:Header(content, L["Timing"])
	local swapTime = stack:Add(kit.Slider(content, "shoulderCamSwapTime", L["Swap takes"], 0, 3, 0.1,
		L["%.1f sec"]), "slider")
	kit.Tooltip(swapTime, L["How long the camera takes to swap to your other shoulder."])
	kit.GreyUnless(swapTime, IfOn)
	local pauseTime = stack:Add(kit.Slider(content, "shoulderCamPauseTime", L["Off and on again takes"], 0, 3,
		0.1, L["%.1f sec"]), "slider")
	kit.Tooltip(pauseTime, L["How long the camera takes to move behind you when the Shoulder Cam pauses, and back."])
	kit.GreyUnless(pauseTime, IfOn)
	-- (A wait before coming back in, user 2026-11-17: straight back on stepping outside was jarring.)
	local backAfter = stack:Add(kit.Slider(content, "shoulderCamBackAfter", L["Back after"], 0, 10, 0.5,
		L["%.1f sec"]), "slider")
	kit.Tooltip(backAfter, L["How long the Shoulder Cam waits to come back over your shoulder after you step outside or get off your mount. Going back in or mounting again during the wait starts it over."])
	kit.GreyUnless(backAfter, IfOn)

	-- (Above its slider, user 2026-11-20. On retail too since its tests there:
	-- the party frames, the stand-in, its buffs, 2026-11-20.)
	stack:Header(content, L["Selecting yourself"])
	do
		local fakeSelf = stack:Add(kit.Check(content, "shoulderCamFakeSelf", L["Keep the shoulder when selecting yourself"],
			L["Selecting yourself clears your target instead, so the camera stays over your shoulder. Heals and buffs still land on you."]),
			"check")
		kit.GreyUnless(fakeSelf, IfOn)
		-- A red "!" after its name, what it can't do in its tip (as the minimap's
		-- workaround tick, Options.lua): the target frame of you it shows is our
		-- own copy, so it looks like the game's or one of our themes, not
		-- another addon's frames (user 2026-11-20).
		local warn = CreateFrame("Frame", nil, content)
		warn:SetSize(16, 18)
		warn:SetPoint("LEFT", fakeSelf.Text or fakeSelf.text or fakeSelf, "RIGHT", 6, 0)
		local bang = warn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		bang:SetPoint("CENTER")
		bang:SetText("!")
		bang:SetTextColor(1, 0.3, 0.25)
		warn:EnableMouse(true)
		kit.Tooltip(warn, L["Shows our own copy of your target frame, so it matches only the game's look or a Cinematic theme."])
		fakeSelf.warnMark = warn
	end
	local selfTime = stack:Add(kit.Slider(content, "shoulderCamSelfTime", L["Back from targeting yourself"], 0, 3,
		0.1, L["%.1f sec"]), "slider")
	kit.Tooltip(selfTime, L["How long the camera takes to go back over your shoulder after you stop targeting yourself."])
	kit.GreyUnless(selfTime, IfOn)

	Adopt(switch) -- (all of the above onto the first tab)

	-- The Turning tab (its own since 2026-12-09, a section of the first tab
	-- before): Turn to NPCs and Turn to enemy, each under its own header.
	-- Show in rows, each one's box before the name (on at all), Combat and the
	-- places after (where it turns). (Turn to NPCs a plain tick till
	-- 2026-11-16: user, "turning inside can be a bit much".)
	local turning = controlHosts[TURNING_TAB]
	local turningTop = CreateFrame("Frame", nil, turning)
	turningTop:SetSize(1, 1)
	turningTop:SetPoint("TOPLEFT", turning, "TOPLEFT", 0, 1)
	local tstack = kit.Stack(turningTop, "check", true)
	local TURN_LABEL_WIDTH = 270
	local talkHeader = tstack:Header(turning, L["NPCs you talk to"])
	local function IfTalk() return ns.PageSetting(TURNING_TAB_KEY) and ns.GetDB().shoulderCamTalkTurn end
	local talkRow = ns.ShowTable(turning, talkHeader, {
		-- (Names wider than a table's usual: in Russian both rows' names were
		-- cut and the header ran into Always, the Menu Lab, 2026-12-09.)
		opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT, labelWidth = TURN_LABEL_WIDTH,
		{ key = ns.SHOULDER_TALK_ROW, label = L["Turn to NPCs you talk to"], showKey = "shoulderCamTalkTurn",
			alwaysKey = "shoulderCamTalkTurnAlways",
			alwaysOn = function() return ns.GetDB().shoulderCamTalkTurnAlways end,
			setAlways = function(value) ns.GetDB().shoulderCamTalkTurnAlways = value talkRead.at = -1 end,
			alwaysTip = L["Turns to who you talk to everywhere, so the other columns don't matter."],
			showTip = L["The camera turns toward the NPC you talk to while their window is open."],
			showChanged = function() if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end end,
			apply = function() talkRead.at = -1 end,
			tip = L["Where the camera turns toward who you talk to."] },
	}, "Shoulder Cam")
	tstack:Continue(talkRow, "label")
	-- (Under it, indented: Escape in a talk window, the game's or Cinematic's own, 2026-11-15.)
	local escTarget = tstack:Add(kit.Check(turning, "shoulderCamEscTarget", L["Clear target on Esc while interacting with an NPC"],
		L["Escape clears your target and closes an NPC's window in one press."]), "check", 16)
	kit.GreyUnless(escTarget, IfTalk)
	-- (Dev copy only, a test: MultiQuestFix.lua, user 2026-11-15.)
	if ns.isDev then
		local multiQuest = tstack:Add(kit.Check(turning, "shoulderCamMultiQuestFix", L["Multi Quest fix"],
			L["Dev test: at a quest giver with more quests, Accept clears your target first."]), "check", 16)
		kit.GreyUnless(multiQuest, IfTalk)
	end
	-- (The NPC turn's times with it, under its ticks: under Turn to enemy till
	-- 2026-11-16, they read as its own.)
	local talkIn = tstack:Add(kit.Slider(turning, "shoulderCamTalkIn", L["NPC turn takes"], 0.5, 4, 0.5,
		L["%.1f sec"]), "slider")
	kit.Tooltip(talkIn, L["How long the turn toward who you talk to takes as the window opens."])
	kit.GreyUnless(talkIn, IfTalk)
	local talkOut = tstack:Add(kit.Slider(turning, "shoulderCamTalkOut", L["NPC turn back takes"], 0.5, 4, 0.5,
		L["%.1f sec"]), "slider")
	kit.Tooltip(talkOut, L["How long the camera takes to glide back over your shoulder after you close the window."])
	kit.GreyUnless(talkOut, IfTalk)
	-- Turn to enemy: its own header and table under the NPC turn's, back out
	-- at the first header's edge (the stack carries on from the NPC row's
	-- name, set in from it: the Menu Lab drew it 16 px in).
	local above = tstack.last.stackSpot or tstack.last
	local turnHeader = tstack:Header(turning, L["Your enemy"])
	turnHeader:ClearAllPoints()
	turnHeader:SetPoint("LEFT", talkHeader, "LEFT")
	turnHeader:SetPoint("TOP", above, "BOTTOM", 0, -18)
	local turnRow = ns.ShowTable(turning, turnHeader, {
		-- (Names wider than a table's usual: in Russian both rows' names were
		-- cut and the header ran into Always, the Menu Lab, 2026-12-09.)
		opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_EDIT_LAYOUT, labelWidth = TURN_LABEL_WIDTH,
		{ key = ns.SHOULDER_TURN_ROW, label = L["Turn to enemy"], showKey = "shoulderCamTargetTurn",
			alwaysKey = "shoulderCamTargetTurnAlways",
			alwaysOn = function() return ns.GetDB().shoulderCamTargetTurnAlways end,
			setAlways = function(value) ns.GetDB().shoulderCamTargetTurnAlways = value turnRead.at = -1 end,
			alwaysTip = L["Turns to your target everywhere, in fights too."],
			showTip = L["The camera turns slowly toward the enemy you target."],
			showChanged = function() if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end end,
			apply = function() turnRead.at = -1 end,
			tip = L["Where the camera turns toward your target."] },
	}, "Shoulder Cam")
	tstack:Continue(turnRow, "label")
	local talkTime = tstack:Add(kit.Slider(turning, "shoulderCamTalkTime", L["Enemy turn takes"], 0.5, 4, 0.5,
		L["%.1f sec"]), "slider")
	kit.Tooltip(talkTime, L["How long the turn toward your target takes."])
	local function IfTurn() return ns.PageSetting(TURNING_TAB_KEY) and ns.GetDB().shoulderCamTargetTurn end
	kit.GreyUnless(talkTime, IfTurn)
	local turnBack = tstack:Add(kit.Slider(turning, "shoulderCamTargetBack", L["Enemy turn back takes"], 0.5, 4, 0.5,
		L["%.1f sec"]), "slider")
	kit.Tooltip(turnBack, L["How long the camera takes to glide back after you clear your target."])
	kit.GreyUnless(turnBack, IfTurn)
	-- (The soft target trick, SoftHold: its own box so it can be turned off. User, 2026-11-16.)
	local softGlide = tstack:Add(kit.Check(turning, "shoulderCamSoftGlide", L["Glide back when you clear your target"],
		L["Glides back instead of snapping when you clear your target, briefly using soft enemy targeting."]), "check", 16)
	kit.GreyUnless(softGlide, IfTurn)
	-- (Follow HUD's frames through this turn: here, with what it needs, not on
	-- the Follow HUD tab. The user, 2026-12-13. That tab off: why it's greyed,
	-- said beside it.)
	local turnFollow = tstack:Add(kit.Check(turning, "shoulderCamTargetFollow", L["Follow HUD moves with the turn"],
		L["The frames ticked on the Follow HUD tab slide along as the camera turns to your target."],
		SaveThen("shoulderCamTargetFollow", ns.ShoulderUpdateFollow)), "check", 16)
	kit.GreyUnless(turnFollow, function() return IfTurn() and ns.GetDB().shoulderCamFrames end)
	local turnWhy = CreateFrame("Frame", nil, turning)
	turnWhy:SetSize(1, 1)
	turnWhy:SetPoint("LEFT", turnFollow.labelText, "RIGHT", 12, 0)
	local turnWhyText = turnWhy:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	turnWhyText:SetPoint("LEFT")
	turnWhyText:SetText(L["Needs the Follow HUD tab on"])
	turnWhy.Refresh = function() turnWhy:SetShown(not ns.GetDB().shoulderCamFrames) end
	kit.AddControl(turnWhy)
	ns.shoulderCamPage.turnRow = { check = turnFollow, why = turnWhy } -- (the tests)

	-- The Head Sway tab (2026-12-11): the reload line, then the
	-- game's head movement settings in three sections: Sway (what players
	-- need), Fine tuning and Smoothing (for the user to play with, to be
	-- trimmed before release, Tools/head-sway-plan.md). It's turned on and off
	-- by the tab's own switch (its right-click, HEAD_SWAY_TAB_KEY above), no
	-- box of its own. Each only saves: the
	-- game takes them at the next reload, so once they differ from what this
	-- load did (ns.CheckHeadSwayReload, above) the line at the top turns gold
	-- and says what's waiting (turned on, off, or how many settings changed),
	-- with a Reload button; each changed slider says the value in use, and the
	-- tab's name gets a gold dot. The reload goes into our one Reload box,
	-- quietly: it comes up on the button or as the settings close (the user,
	-- 2026-12-11: "on Reload or close"). Its own popup till then, which could
	-- show beside the parts' box.
	-- The line is always there (grey till then), so nothing under it moves.
	-- No Show in row (the user, 2026-12-11): off written live can't be turned
	-- back on without a reload (run q24dd), so a row could only turn it off.
	-- (Cost: a change on the tab: 8 number compares and the line's, the dot's
	-- and 8 notes' SetText/SetShown; no tables, nothing per frame.)
	do
		local sway = controlHosts[HEAD_SWAY_TAB]
		local swayTop = CreateFrame("Frame", nil, sway)
		swayTop:SetSize(1, 1)
		swayTop:SetPoint("TOPLEFT", sway, "TOPLEFT", 0, 1)
		local hstack = kit.Stack(swayTop, "check", true)
		local owedLine, owedButton -- (below)
		local notes = {} -- { slider's setting, its "in use" text, its format }
		-- The tab's name: a gold dot at its corner while a reload's owed, seen
		-- from the page's other tabs too.
		local tabFrame = controlFrames and controlFrames[HEAD_SWAY_TAB]
		local dot = tabFrame and tabFrame:CreateTexture(nil, "OVERLAY")
		if dot then
			dot:SetSize(5, 5)
			dot:SetPoint("TOPRIGHT", tabFrame, "TOPRIGHT", -3, -3)
			dot:SetColorTexture(1, 0.82, 0, 1)
			dot:Hide()
		end
		local NO_RELOAD = L["Changes here apply after a reload or your next login."]
		ShowHeadSwayOwed = function(owed, how)
			local text = NO_RELOAD
			if how == "on" then
				text = L["Head Sway turns on after a reload or your next login."]
			elseif how == "off" then
				text = L["Head Sway turns off after a reload or your next login."]
			elseif how == 1 then
				text = L["1 setting changed: it applies after a reload or your next login."]
			elseif type(how) == "number" then
				text = L["%d settings changed: they apply after a reload or your next login."]:format(how)
			elseif not owed and not ns.db.shoulderCamNoticed and ns.PageSetting(HEAD_SWAY_TAB_KEY) then
				-- (Nothing written till the Shoulder Cam's notice is accepted: say
				-- so, not "changes apply after a reload". Checkup 2026-12-11, card
				-- Tools/audits/2026-12-11-head-sway-notice-line.md.)
				text = L["Head Sway starts once you accept the Shoulder Cam's notice."]
			elseif not owed and HeadSwayWanted() == "dynamiccam" then
				-- (Nothing written: say why, not "changes apply after a
				-- reload", which they never would. Review 2026-12-11.)
				text = L["DynamicCam is loaded: its Head Tracking is used instead of these settings."]
			end
			owedLine:SetFontObject(owed and "GameFontNormalSmall" or "GameFontDisableSmall")
			owedLine:SetText(text)
			owedButton:SetShown(owed and true or false)
			if dot then dot:SetShown(owed and true or false) end
			-- (Each changed slider: the value the game uses now. Only with
			-- settings changed: turned on or off, every value waits.)
			for _, note in ipairs(notes) do
				local loaded = type(how) == "number" and ns.HeadSwayLoadedValue(note[1])
				local show = loaded and SwayValueChanged(note[1])
				if show then note[2]:SetText(L["in use: %s"]:format(note[3]:format(loaded))) end
				note[2]:SetShown(show and true or false)
			end
		end
		local function IfSway() return ns.PageSetting(HEAD_SWAY_TAB_KEY) end
		-- (The tab's switch flipped: the line says whether a reload's owed now.)
		ns.tabSwitchHooks[HEAD_SWAY_TAB_KEY] = HeadSwayChanged
		-- The reload line, at the top: its text, the button after it.
		local slot = CreateFrame("Frame", nil, sway)
		slot:SetSize(560, 22)
		owedLine = kit.Label(slot, "GameFontDisableSmall", NO_RELOAD)
		owedLine:SetPoint("LEFT", slot, "LEFT", 0, 0)
		owedButton = CreateFrame("Button", nil, slot, "UIPanelButtonTemplate")
		owedButton:SetSize(120, 22)
		owedButton:SetText(L["Reload to apply"])
		owedButton:SetPoint("LEFT", owedLine, "RIGHT", 12, 0)
		-- (Our one box, every reason in it: on Forever only its secure button
		-- can reload.)
		owedButton:SetScript("OnClick", function()
			ns.CheckHeadSwayReload()
			ns.AskModulesReload()
		end)
		hstack:Add(slot, "label")
		local SECTIONS = {
			{ L["Sway"],
				{ "headSwayStrength", L["Strength"], 0, 5, 0.1, "%.1f",
					L["How strongly the camera follows your head. The game's own strong setting is 2."] },
				{ "headSwayMoving", L["While moving"], 0, 1, 0.05, "%.2f",
					L["How much of your head's movement the camera follows while you walk or run."] },
				{ "headSwayStanding", L["Standing still"], 0, 1, 0.05, "%.2f",
					L["How much it follows while you stand still."] } },
			{ L["Fine tuning"],
				{ "headSwayRange", L["Up to"], 0, 50, 1, L["%d yards"],
					L["Zoomed out past this many yards, it follows your head less."] },
				{ "headSwayDeadZone", L["Dead zone"], 0, 0.5, 0.005, "%.3f",
					L["Small head movements inside this are ignored."] } },
			{ L["Smoothing"],
				{ "headSwayMovingDamp", L["While moving"], 1, 20, 1, "%d",
					L["How quickly the camera catches up with your head while you move. Lower is softer."] },
				{ "headSwayStandingDamp", L["Standing still"], 1, 20, 1, "%d",
					L["How quickly it catches up while you stand still. Lower is softer."] },
				{ "headSwayFirstDamp", L["In first person"], 1, 20, 1, "%d",
					L["How quickly it catches up zoomed all the way in. Lower is softer."] } },
		}
		local headers = {}
		for _, section in ipairs(SECTIONS) do
			headers[#headers + 1] = hstack:Header(sway, section[1])
			for i = 2, #section do
				local s = section[i]
				local slider = hstack:Add(kit.Slider(sway, s[1], s[2], s[3], s[4], s[5], s[6], nil,
					HeadSwayChanged), "slider")
				kit.Tooltip(slider, s[7])
				kit.GreyUnless(slider, IfSway)
				-- (After its value: "in use: 2.0" while it differs from the load's.)
				local note = kit.Label(sway, "GameFontDisableSmall", "")
				note:SetPoint("LEFT", slider.title, "RIGHT", 10, 0)
				note.searchSkip = true
				note:Hide()
				notes[#notes + 1] = { s[1], note, s[6] }
			end
		end
		sway:HookScript("OnShow", function() ns.CheckHeadSwayReload() end)
		ns.CheckHeadSwayReload()
		ns.ShowHeadSwayOwed = function() ns.CheckHeadSwayReload() end -- (Dev/ShoulderCamTest.lua: the line read)
		-- (For Tools/offline/headsway.lua and the kit's tab step.)
		ns.headSwayTab = { line = owedLine, button = owedButton, slot = slot, headers = headers, dot = dot, notes = notes,
			tip = controlTabs[HEAD_SWAY_TAB][2] }
	end

	-- The Frames tab: built on its own frame, from its top.
	local frames = tabHosts[FOLLOW_TAB]
	local top = CreateFrame("Frame", nil, frames)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", frames, "TOPLEFT", 0, 1)
	local fstack = kit.Stack(top, "check", true)
	local function IfFollow() return ns.PageSetting("shoulderCam") and ns.GetDB().shoulderCamFrames end
	-- (On or off by the tab's own switch, above: only the slide. Its Your health
	-- and power menu, which had your player frame or the display come up in
	-- fights, went before its release: those are Standard Frames' rows. The
	-- user, 2026-12-13.)
	local FRAME_TIP = L["Slides with you."]
	local labels = {
		shoulderCamFollowCast = L["Cast bar"],
		shoulderCamFollowPRD = L["Personal Resource Display"],
		shoulderCamFollowSwing = L["Swing timers"],
		shoulderCamFollowRangeHint = L["Range Vision"],
		shoulderCamFollowEssential = L["Cooldowns: essential"],
		shoulderCamFollowUtility = L["Cooldowns: utility"],
		shoulderCamFollowBuffIcons = L["Tracked buffs: icons"],
		shoulderCamFollowBuffBars = L["Tracked buffs: bars"],
		shoulderCamFollowSpellAlerts = L["Spell alerts"],
		shoulderCamFollowLossOfControl = L["Loss of control"],
		shoulderCamFollowCombatText = L["Floating combat text"],
		shoulderCamFollowSelfText = L["Text on You"],
		shoulderCamFollowCraftVision = L["Craft Vision"],
	}
	local tips = {
		shoulderCamFollowSelfText = L["The game's combat text about you slides with you, looking the same."],
	}
	-- One table (mock C, the user 2026-12-11): Frame | Up/down | Left/right; its
	-- first row All frames (Height (all) and its Left/right), each frame's own
	-- on top. (Follow strength went to the Calibrate tab, Lowest point under
	-- Vertical offset on the Shoulder Cam tab, the same day.)
	local OWN_TIP = L["This frame's own height, added to All frames."]
	local ACROSS_TIP = L["This frame's own place left or right, added to All frames. It flips when you swap shoulders."]
	local UP_X, ACROSS_X, OWN_W, NAME_X = 250, 430, 120, 42
	local head = CreateFrame("Frame", nil, frames)
	head:SetSize(ACROSS_X + OWN_W + 16, 14)
	fstack:Add(head, "label")
	local frameHead = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frameHead:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", NAME_X, 0)
	frameHead:SetText(L["Frame"])
	for _, column in ipairs({ { UP_X, L["Up/down"] }, { ACROSS_X, L["Left/right"] } }) do
		local text = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		text:SetPoint("BOTTOM", head, "BOTTOMLEFT", 16 + column[1] + OWN_W / 2, 0)
		text:SetText(column[2])
	end
	-- (at: the row's frame and how far its left is from a tick row's.)
	local function OwnSlider(at, shift, settingKey, x, tip, least, most, IfUsable)
		local own = kit.Slider(frames, settingKey, "", least, most, 5, "%+d", nil, ns.ShoulderFollowWake)
		own:SetWidth(OWN_W)
		own:SetPoint("LEFT", at, "LEFT", shift + x, 0)
		own.title:ClearAllPoints()
		own.title:SetPoint("LEFT", own, "RIGHT", 8, 0)
		kit.Tooltip(own, tip)
		kit.GreyUnless(own, IfUsable)
		return own
	end
	local allRow = CreateFrame("Frame", nil, frames)
	allRow:SetSize(ACROSS_X + OWN_W + 16, 22)
	fstack:Add(allRow, "label")
	local allName = allRow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	allName:SetPoint("LEFT", allRow, "LEFT", NAME_X, 0)
	allName:SetText(L["All frames"])
	-- (14: a label row sits 14 left of a tick row; Menu Lab had 16 two past the rows'.)
	OwnSlider(allRow, 14, "shoulderCamFramesHeight", UP_X,
		L["Raises or lowers all the ticked frames while the camera is over your shoulder."], -200, 200, IfFollow)
	OwnSlider(allRow, 14, "shoulderCamFramesAcross", ACROSS_X,
		L["Moves all the ticked frames left or right while the camera is over your shoulder. It flips when you swap shoulders."],
		-200, 200, IfFollow)
	-- (Which rows: RowShown, above the body.)
	for _, group in ipairs(FOLLOW_GROUPS) do
		local key = group.key
		if RowShown(key) then
		local check = fstack:Add(kit.Check(frames, key, labels[key], tips[key] or FRAME_TIP,
			SaveThen(key, function()
				ns.ShoulderUpdateFollow()
				kit.Refresh() -- (its height slider greys out or back)
			end)), "check", 16)
		kit.GreyUnless(check, function() return IfFollow() and (not group.free or group.free()) end)
		-- (Its own height and Left/right, on its row: each value to its slider's right.)
		-- (±300 since 2026-11-25, ±100 before: the user, Range hint at +100 still sat low.)
		local function IfRow() return IfFollow() and ns.GetDB()[key] end
		local up = OwnSlider(check, 0, HEIGHT_KEY[key], UP_X, OWN_TIP, -300, 300, IfRow)
		local across = OwnSlider(check, 0, ACROSS_KEY[key], ACROSS_X, ACROSS_TIP, -300, 300, IfRow)
		if key == "shoulderCamFollowPRD" then
			-- (The game's display off: nothing there to slide, said in the sliders' place.)
			local off = CreateFrame("Frame", nil, frames)
			off:SetSize(1, 1)
			off:SetPoint("LEFT", check, "LEFT", UP_X, 0)
			local offText = off:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			offText:SetPoint("LEFT")
			offText:SetText(L["Off in the game"])
			off.Refresh = function()
				local on = ns.PersonalDisplayOn()
				off:SetShown(not on)
				up:SetShown(on)
				across:SetShown(on)
			end
			kit.AddControl(off)
			ns.shoulderCamPage.prdRow = { check = check, up = up, across = across, off = off } -- (the tests)
		end
		if group.free then
			-- (Its page has it: where its place is set, in the sliders' place.)
			local why = CreateFrame("Frame", nil, frames)
			why:SetSize(1, 1)
			why:SetPoint("LEFT", check, "LEFT", UP_X, 0)
			local whyText = why:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			whyText:SetPoint("LEFT")
			whyText:SetText(L["Set on Style's Text on You page"])
			why.Refresh = function()
				local free = group.free()
				why:SetShown(not free)
				up:SetShown(free)
				across:SetShown(free)
			end
			kit.AddControl(why)
			ns.shoulderCamPage.textRow = { check = check, up = up, across = across, why = why } -- (the tests)
		end
		end
	end

	-- Beside each camera's tick: the seconds it takes to go back behind you as
	-- that camera starts, and back over your shoulder as it ends. Empty: the
	-- usual time (shown greyed in it). Greyed while ticked: no pause then.
	local TIME_TIP = L["How many seconds the camera takes to move behind you for this camera. Leave it empty to use %s."]:format(BLEND_TIME)
	local function TimeBox(parent, check, timeKey, allowKey)
		kit.RecordKey(parent, timeKey)
		local box = ns.SkinEditBox(CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
		box:SetSize(40, 20)
		box:SetAutoFocus(false)
		box:SetMaxLetters(5)
		box:SetJustifyH("RIGHT")
		box:SetPoint("LEFT", check, "LEFT", 250, 0)
		box.settingKey, box.searchLabel = timeKey, L["Transition"]
		local unit = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		unit:SetPoint("LEFT", box, "RIGHT", 4, 0)
		unit:SetText(L["sec"])
		local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		hint:SetPoint("RIGHT", box, "RIGHT", -2, 0)
		hint:SetText(tostring(BLEND_TIME))
		local function Now()
			local seconds = tonumber(ns.GetDB()[timeKey])
			return seconds and tostring(seconds) or ""
		end
		local function Save(self)
			local typed = self:GetText():match("^%s*(.-)%s*$")
			local seconds = tonumber(typed)
			if typed == "" then
				ns.GetDB()[timeKey] = false
			elseif seconds and seconds >= 0 then
				ns.GetDB()[timeKey] = math.min(30, seconds)
			end
			self:SetText(Now())
		end
		box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEscapePressed", function(self)
			self.cancelled = true
			self:ClearFocus()
		end)
		box:SetScript("OnEditFocusLost", function(self)
			if self.cancelled then
				self.cancelled = nil
				self:SetText(Now())
			else
				Save(self)
			end
		end)
		box:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
		local setEnabled = box.SetEnabled
		function box.SetEnabled(self, enabled)
			if setEnabled then setEnabled(self, enabled) end
			local alpha = enabled and 1 or 0.5
			self:SetAlpha(alpha)
			unit:SetAlpha(alpha)
		end
		box.Refresh = function(self)
			if not self:HasFocus() then self:SetText(Now()) end
		end
		kit.Tooltip(box, TIME_TIP)
		kit.AddControl(box)
		kit.GreyUnless(box, function(db) return IfOn() and not db[allowKey] end)
		return box
	end

	-- The Cameras tab: a tick each for the cameras it stays on through (ALLOW_OF).
	local cams = tabHosts[CAMERAS_TAB]
	local camTop = CreateFrame("Frame", nil, cams)
	camTop:SetSize(1, 1)
	camTop:SetPoint("TOPLEFT", cams, "TOPLEFT", 0, 1)
	local cstack = kit.Stack(camTop, "check", true)
	local allowHead = cstack:Header(cams, L["Allow the Shoulder Cam"])
	cstack:Note(cams, L["When unticked, the camera moves behind you while that camera plays and comes back over your " ..
		"shoulder when it ends. When ticked, it stays over your shoulder and you keep your spot on the " ..
		"screen as the camera turns around you."],
		440)
	local ALLOW_TIP = L["Keeps the camera over your shoulder while this camera plays."]
	local timeHead
	for _, row in ipairs({
		{ "shoulderCamAllowVista", L["Vista camera"] },
		{ "shoulderCamAllowFish", L["Fish camera"] },
		{ "shoulderCamAllowCozy", L["Cozy camera"] },
		{ "shoulderCamAllowAFK", L["AFK camera"] },
		{ "shoulderCamAllowTele", L["Tele camera"], L["Your Hearthstone and teleports."] },
		{ "shoulderCamAllowFlight", L["Flight camera"], L["Flight paths and their fly-bys."] },
		{ "shoulderCamAllowDeath", L["Death camera"], L["While you're dead, until you release."] },
		{ "shoulderCamAllowWalk", L["Walk camera"] },
		{ "shoulderCamAllowRun", L["Auto-run camera"] },
		{ "shoulderCamAllowQuest", L["Quest camera"], L["While you talk to a quest giver."] },
		{ "shoulderCamAllowChat", L["Chat camera"] },
		{ "shoulderCamAllowYours", L["Your own cameras"], L["Your scripts and shots, and cameras started from " ..
			"the camera wheel or a key."] },
	}) do
		local key = row[1]
		local check = kit.Check(cams, key, row[2], row[3] and (ALLOW_TIP .. " " .. row[3]) or ALLOW_TIP,
			SaveThen(key, ns.ApplyShoulderCam))
		kit.GreyUnless(cstack:Add(check, "check"), IfOn)
		local box = TimeBox(cams, check, (key:gsub("Allow", "Time")), key)
		if not timeHead then -- (the column's name, over its first box)
			timeHead = kit.Label(cams, "GameFontNormal", L["Transition"])
			-- (Level with the section's header: the note's between it and the rows.)
			timeHead:SetPoint("TOP", allowHead, "TOP", 0, 0)
			timeHead:SetPoint("LEFT", box, "LEFT", -4, 0)
		end
	end

	if ns.BuildShoulderCalibrateTab then ns.BuildShoulderCalibrateTab(tabHosts[calibrateTab], kit) end
	if ns.BuildShoulderMouseLookTab then ns.BuildShoulderMouseLookTab(controlHosts[MOUSE_LOOK_TAB], kit) end
	ns.BuildShoulderWheelZoomTab(controlHosts[WHEEL_ZOOM_TAB], kit)
	if ns.BuildFollowTurnsTab then ns.BuildFollowTurnsTab(controlHosts[5], kit) end

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		kit.RefreshKeybinds()
		TabsShown()
	end, content))
	ccanvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		kit.RefreshKeybinds()
		ControlTabsShown()
	end, ccontent))
	end
	local MakeShoulder = ns.LazyPageBody(canvas, "Shoulder Cam", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Shoulder Cam")
	-- (The Controls page's body is the same build: its tabs come with the Shoulder Cam page's.)
	ns.LazyPageBody(ccanvas, "Controls", function() MakeShoulder("with the Controls page") end)
	ccanvas:Hide()
	kit.RegisterSubpage(ccanvas, "Controls")
end
end) -- (ns.Module "cameras")

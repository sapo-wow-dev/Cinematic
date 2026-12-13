-- /cine debug followtest: one run checking the Follow HUD in the game
-- (FollowHud.lua), both roots, on the profile you're on. Each Set Up makes
-- its Edit Mode layout again, which needs a reload (Layouts.lua madeNow), so
-- the run goes across two reloads (CinematicDB.followTest keeps what was
-- noted): you click Reload (the kit's, or the game's window's) and the kit
-- picks up after the login. A kit test (Dev/TestKit.lua), steps:
--   1 start:        what you have now noted (profile, layout, the layout's
--                   every frame), then Set Up with the personal resource
--                   display root, and the reload;
--   2 prd still:    out of a fight, no target: where the frames are, and
--                   which of the layout's frames differ from yours (only the
--                   Follow HUD's should);
--   3 prd enemy:    an enemy targeted: the personal resource display up, your
--                   portrait down;
--   4 player setup: Set Up with the player frame, and the reload;
--   5 player still: the player frame's place, clear of the swing timers and
--                   cast bar;
--   6 player enemy: the player frame up;
--   7 put back:     put back as it was (Undo, or your own Set Up again), and
--                   checked: your own layout on again and untouched, the
--                   settings back.
-- The checks (2, 3, 5, 6) turn CineMode on themselves, 4 s to get ready, then
-- 10 s; a screenshot each, a verdict per check (CAN'T TELL: a SKIP with
-- why). A run cut off puts your Follow HUD back at the next login (the
-- kit's putBack). Into CinematicDB.followTestLog. Dev copy only.
local _, ns = ...

local WAIT, STEP = 4, 14 -- seconds: to read the box, each step
local RESUME = 4 -- seconds after the reload before it goes on (the kit waits 2 more)

local kit -- (the kit's run: its log, its verdicts)

local function Saved() return CinematicDB and CinematicDB.followTest end

local function Log(text)
	if not kit then return end
	local saved = Saved()
	kit:Log(("%s %s"):format(saved and saved.stage or "-", text))
end

local function Bool(value) return value and "yes" or "no" end
local function Num(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.1f"):format(value) end
	return tostring(value)
end
local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

-- ok nil: CAN'T TELL, a SKIP with why.
local function Verdict(name, ok, detail)
	local text = name .. (detail and (" (" .. detail .. ")") or "")
	if ok == nil then kit:Skip("CAN'T TELL " .. text) else kit:Verdict(ok and true or false, text) end
end

local function Shot(what)
	kit:Shot(what)
end

-- A frame's place on the screen in UI units from the bottom middle: its
-- middle x, its bottom and top, its width; nil when it can't be read.
local function Place(frame)
	if not (frame and frame.GetRect) then return nil end
	local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
	left, bottom, width, height = Plain(left), Plain(bottom), Plain(width), Plain(height)
	if not (ok and left and bottom and width and height) then return nil end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local middle = UIParent:GetWidth() / 2
	return { x = (left + width / 2) * scale - middle, bottom = bottom * scale, top = (bottom + height) * scale,
		width = width * scale }
end
local function PlaceText(place)
	if not place then return "not readable" end
	return ("x %s, bottom %s, top %s, width %s"):format(Num(place.x), Num(place.bottom), Num(place.top),
		Num(place.width))
end
local function Alpha(frame)
	if not frame then return nil end
	local okShown, shown = pcall(frame.IsVisible, frame)
	local okAlpha, alpha = pcall(frame.GetEffectiveAlpha, frame)
	if not (okShown and okAlpha) then return nil end
	if shown ~= true then return 0 end
	return Plain(alpha)
end

local FRAMES = {
	{ "PRD", "PersonalResourceDisplayFrame" },
	{ "cast bar", "PlayerCastingBarFrame" },
	{ "essential row", "EssentialCooldownViewer" },
	{ "utility row", "UtilityCooldownViewer" },
	{ "main hand swing", "SwingTimerMainHandFrame" },
	{ "off hand swing", "SwingTimerOffHandFrame" },
	{ "ranged swing", "SwingTimerRangedFrame" },
	{ "player frame", "PlayerFrame" },
	{ "target frame", "TargetFrame" },
}
local function LogPlaces()
	local places = {}
	for _, entry in ipairs(FRAMES) do
		local frame = _G[entry[2]]
		places[entry[1]] = Place(frame)
		Log(("  %s: %s, shown %s, alpha %s"):format(entry[1], PlaceText(places[entry[1]]),
			frame and Bool(frame:IsShown()) or "no frame", Num(Alpha(frame))))
	end
	return places
end

-- A layout's frames as text, one line each by system:index (nil: not one of
-- the saved ones, a preset).
local function Frames(name)
	if not (C_EditMode and C_EditMode.GetLayouts and name) then return nil end
	for _, layout in ipairs(C_EditMode.GetLayouts().layouts) do
		if ns.LayoutKey(layout) == name then
			local out = {}
			for _, system in ipairs(layout.systems or {}) do
				local anchor = system.anchorInfo or {}
				local settings = {}
				for _, setting in ipairs(system.settings or {}) do
					settings[#settings + 1] = tostring(setting.setting) .. "=" .. tostring(setting.value)
				end
				table.sort(settings)
				out[tostring(system.system) .. ":" .. tostring(system.systemIndex)] = ("%s %s %s %s %s|%s"):format(
					tostring(anchor.point), tostring(anchor.relativeTo), tostring(anchor.relativePoint),
					Num(anchor.offsetX), Num(anchor.offsetY), table.concat(settings, ","))
			end
			return out
		end
	end
	return nil
end

-- The Follow HUD's frames differing from yours: only its own should.
local function CheckLayout(picks)
	local base = ns.chardb and ns.chardb.followHudBase
	local ours, theirs = Frames("Follow HUD"), Frames(base)
	Log(("layout: on %s, made on %s"):format(tostring(ns.ActiveLayoutName()), tostring(base)))
	Verdict("on the Follow HUD layout", ns.ActiveLayoutName() == "Follow HUD", tostring(ns.ActiveLayoutName()))
	if not (ours and theirs) then
		Verdict("only the Follow HUD's frames changed", nil,
			not ours and "no Follow HUD layout" or (tostring(base) .. " is one of the game's own: not compared"))
		return
	end
	local expected = {}
	for _, row in ipairs(ns.FollowHudDesign(picks)) do expected[tostring(row[1]) .. ":" .. tostring(row[2])] = true end
	local changed, wrong = {}, {}
	for key, text in pairs(ours) do
		if theirs[key] ~= text then
			changed[#changed + 1] = key
			if not expected[key] then wrong[#wrong + 1] = key end
			Log(("  %s: yours %s, Follow HUD %s"):format(key, tostring(theirs[key]), text))
		end
	end
	table.sort(changed)
	table.sort(wrong)
	Verdict("only the Follow HUD's frames changed", #wrong == 0,
		("changed %s; not its own: %s"):format(table.concat(changed, " "), #wrong > 0 and table.concat(wrong, " ") or "none"))
end

-- The run's state each step: CineMode, the fight, the target.
local function LogState()
	local hostile = UnitExists("target") and UnitCanAttack("player", "target")
	Log(("CineMode %s, Shoulder Cam %s, in combat %s, target %s (enemy %s), profile %s, prdOn %s, nameplateShowSelf %s"):format(
		Bool(ns.lastCinematic), Bool(ns.db.shoulderCam), Bool(InCombatLockdown()), tostring(UnitName("target")), Bool(hostile),
		tostring(ns.ActiveProfile()), tostring(ns.db.prdOn), tostring(GetCVar("nameplateShowSelf"))))
	return hostile
end

local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
local function SetCine(on)
	if CineOn() ~= on and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		Log("CineMode turned " .. (on and "ON" or "OFF") .. " by the test")
	end
end

local function NoFight(r, what)
	if InCombatLockdown() then
		r:WaitFor(("Leave the fight to go on (%s waits for it)."):format(what),
			{ check = function() return not InCombatLockdown() end })
	end
end

-- Set Up, then its reload (the kit's Reload button, or the game's own
-- window's): the kit picks up at the next step after the login.
local function SetUp(r, picks, nextStage)
	local saved = Saved()
	if not (saved and saved.before) then return r:Skip("nothing noted at the start (step 1 left out)") end
	NoFight(r, "Set Up")
	local ok, reason = ns.FollowHudSetUp(picks)
	Log(("set up root %s: %s"):format(tostring(picks.root), ok and "done" or ("not done, " .. tostring(reason))))
	if not ok then
		saved.stage = nil
		return r:Fail("the Follow HUD couldn't be set up: " .. tostring(reason))
	end
	saved.stage = nextStage
	r:SaveResume() -- (the game's own Reload too)
	r:WaitFor("Click Reload (or Reload on the game's window): Set Up made its Edit Mode layout again.",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end

-- Put back as it was, then checked once the layout's switched back.
local function PutBack(r)
	local saved = Saved()
	if not (saved and saved.before) then return r:Skip("nothing noted at the start (step 1 left out)") end
	NoFight(r, "putting it back")
	local ok, reason
	if saved.oldPicks then
		ok, reason = ns.FollowHudSetUp(saved.oldPicks)
	else
		ok, reason = ns.FollowHudUndo()
	end
	Log(("put back (%s): %s"):format(saved.oldPicks and "your own Set Up again" or "Undo",
		ok and "done" or ("not done, " .. tostring(reason))))
	r:Prompt("Hands off: putting things back as they were...", "Stand still for a few seconds.", nil, nil, true)
	r:Sleep(1)
	local before = saved.before
	if not saved.oldPicks then
		local limit = GetTime() + 20
		r:WaitFor(nil, { check = function() return ns.ActiveLayoutName() == before.layout or GetTime() >= limit end })
	end
	local active = ns.ActiveLayoutName()
	Log(("after: profile %s, layout %s, prdOn %s"):format(tostring(ns.ActiveProfile()), tostring(active),
		tostring(ns.db.prdOn)))
	Verdict("your layout on again", saved.oldPicks and nil or active == before.layout,
		("was %s, now %s"):format(tostring(before.layout), tostring(active)))
	local now = Frames(before.layout)
	local same = true
	if now and before.frames then
		for key, text in pairs(before.frames) do
			if now[key] ~= text then same = false; Log(("  %s: was %s, now %s"):format(key, text, tostring(now[key]))) end
		end
	end
	Verdict("your layout untouched", (now and before.frames) and same or nil,
		not (now and before.frames) and "one of the game's own: not compared" or nil)
	local back = true
	for key, value in pairs(before.settings) do
		local value2 = ns.SerialValue(ns.db[key])
		if value2 ~= value then back = false; Log(("  %s: was %s, now %s"):format(key, value, value2)) end
	end
	Verdict("settings back as they were", saved.oldPicks and nil or back)
	CinematicDB.followTest = nil
end

local SETTINGS = { "prdOn", "combatShow", "enemyShow", "prHealthPlayer", "prPowerPlayer", "prHealthPrd", "prPowerPrd",
	"shoulderCamFrames", "editModeLayout" }

local CHECKS = {
	{ say = "Stand STILL, OUT OF A FIGHT, with NO TARGET (Escape clears it).",
		check = function(picks)
			LogState()
			CheckLayout(picks)
			local places = LogPlaces()
			local prd, cast = places["PRD"], places["cast bar"]
			-- (Lined up, not "in the middle": over your shoulder Frames follow you slides them aside.)
			Verdict("cast bar lined up over the PRD", (prd and cast) and math.abs(cast.x - prd.x) < 2
				and cast.bottom >= prd.top - 1 or nil, (prd and cast) and ("x %s and %s"):format(Num(prd.x), Num(cast.x)) or nil)
			Shot("1 prd still")
		end },
	{ say = "TARGET AN ENEMY (a red name) but DON'T attack it. Stand still.",
		check = function(picks)
			local hostile = LogState()
			LogPlaces()
			local prd, player = Alpha(_G.PersonalResourceDisplayFrame), Alpha(_G.PlayerFrame)
			local tell = hostile and ns.lastCinematic
			Verdict("PRD up with an enemy targeted", tell and (prd or 0) > 0.5 or nil, Num(prd))
			-- (Only with In place of your portrait picked: else your portrait's the profile's.)
			if picks and picks.noPortrait then
				Verdict("your portrait down with an enemy targeted", tell and (player or 1) < 0.5 or nil, Num(player))
			else
				Log(("your portrait (the profile's to say): alpha %s"):format(Num(player)))
			end
			Shot("2 prd enemy")
		end },
	{ say = "CLEAR YOUR TARGET (Escape) and stand STILL, out of a fight.",
		check = function(picks)
			LogState()
			CheckLayout(picks)
			local places = LogPlaces()
			local player, cast = places["player frame"], places["cast bar"]
			local lowest = cast and cast.bottom
			for _, name in ipairs({ "main hand swing", "off hand swing", "ranged swing" }) do
				local swing = places[name]
				if swing and swing.width > 1 and (not lowest or swing.bottom < lowest) then lowest = swing.bottom end
			end
			Verdict("player frame in the middle", player and math.abs(player.x) < 2 or nil, player and Num(player.x) or nil)
			Verdict("player frame clear under the cast bar and swing timers", (player and lowest) and player.top <= lowest or nil,
				player and lowest and ("its top %s, lowest above it %s"):format(Num(player.top), Num(lowest)) or nil)
			Shot("3 player still")
		end },
	{ say = "TARGET AN ENEMY (a red name) but DON'T attack it. Stand still.",
		check = function()
			local hostile = LogState()
			LogPlaces()
			local player = Alpha(_G.PlayerFrame)
			Verdict("player frame up with an enemy targeted", hostile and ns.lastCinematic and (player or 0) > 0.5 or nil,
				Num(player))
			Shot("4 player enemy")
		end },
}

-- A check: the box up WAIT s to get ready, then the rest of STEP s, then
-- its check; CineMode on for it. stage: the Set Up it needs.
local function RunCheck(r, stage, index)
	local spec = CHECKS[index]
	kit = r
	local saved = Saved()
	if not (saved and saved.stage == stage) then
		return r:Skip(("not set up with the %s root (its Set Up step left out, or it failed)"):format(stage))
	end
	if not r.settled then
		-- (Just after the login: the layout and frames settle first.)
		r.settled = true
		Log(("go on after the reload: layout %s"):format(tostring(ns.ActiveLayoutName())))
		r:Sleep(RESUME)
	end
	SetCine(true)
	r:Prompt(spec.say, "GET READY: CineMode on, then the check", WAIT)
	r:Sleep(WAIT)
	SetCine(true)
	r:Prompt(spec.say, "CHECKING: stay as you are", STEP - WAIT)
	r:Sleep(STEP - WAIT)
	local picks = ns.FollowHudPicks()
	Log(("set up: %s"):format(ns.SerialValue(picks)))
	spec.check(picks)
end

ns.TestKit.Define({
	name = "followtest",
	key = "followTest",
	title = "Follow HUD",
	about = "the Follow HUD set up with each root and checked, across two reloads, then put back",
	needs = "Out of a fight, an enemy near you to target (not attack), on the profile you play",
	cineMode = true, -- (the checks turn it on themselves)
	files = { "Profiles/FollowHud.lua", "Profiles/Layouts.lua" },
	putBack = function(extra)
		local said = {}
		local saved = Saved()
		if saved then
			-- (A run cut off before its last step: your Follow HUD as it was.)
			local ok, done, reason = pcall(function()
				if saved.oldPicks then return ns.FollowHudSetUp(saved.oldPicks) end
				return ns.FollowHudUndo()
			end)
			said[#said + 1] = ("Follow HUD put back (%s): %s"):format(saved.oldPicks and "your own Set Up again" or "Undo",
				ok and done and "done" or ("not done, " .. tostring(ok and reason or done)))
			CinematicDB.followTest = nil
		end
		local was = extra and extra.cineWas
		if was ~= nil and was ~= "<nil>" and CineOn() ~= was then
			SetCine(was)
			said[#said + 1] = "CineMode " .. (was and "on" or "off") .. " again"
		end
		kit = nil
		return #said > 0 and table.concat(said, ", ") or "nothing of its own to put back"
	end,
	steps = {
		{ key = "start", title = "what you have now, then Set Up with the PRD root", run = function(r)
			kit = r
			if not ns.EDIT_MODE_LAYOUTS["Follow HUD"] then return r:Skip("no Follow HUD on this client") end
			r:Keep("cineWas", CineOn())
			local settings = {}
			for _, key in ipairs(SETTINGS) do settings[key] = ns.SerialValue(ns.db[key]) end
			local layout = ns.ActiveLayoutName()
			local oldPicks = ns.FollowHudPicks()
			-- (Set up already: the layout it was made on is yours.)
			local mine = oldPicks and ns.chardb.followHudBase or layout
			CinematicDB.followTest = { stage = "start", oldPicks = oldPicks,
				before = { layout = layout, frames = Frames(mine), settings = settings } }
			Log(("start: %s, profile %s, layout %s (yours %s), set up already %s, Shoulder Cam %s"):format(
				date("%Y-%m-%d %H:%M"), tostring(ns.ActiveProfile()), tostring(layout), tostring(mine),
				ns.SerialValue(oldPicks), Bool(ns.db.shoulderCam)))
			SetUp(r, ns.FollowHudDefaultPicks(), "prd")
		end },
		{ key = "prd still", title = "the PRD root, standing still", run = function(r) RunCheck(r, "prd", 1) end },
		{ key = "prd enemy", title = "the PRD root, an enemy targeted", run = function(r) RunCheck(r, "prd", 2) end },
		{ key = "player setup", title = "Set Up with the player frame root", run = function(r)
			kit = r
			local picks = ns.FollowHudDefaultPicks()
			picks.root = "player"
			SetUp(r, picks, "player")
		end },
		{ key = "player still", title = "the player frame root, standing still",
			run = function(r) RunCheck(r, "player", 3) end },
		{ key = "player enemy", title = "the player frame root, an enemy targeted",
			run = function(r) RunCheck(r, "player", 4) end },
		{ key = "put back", title = "put back as it was, and checked", run = function(r)
			kit = r
			PutBack(r)
		end },
	},
})

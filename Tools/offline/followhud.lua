-- Follow HUD test (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/followhud.lua [forever|retail] < /dev/null
-- Profiles/FollowHud.lua: the Shoulder Cam page's Follow HUD tab. On and off
-- with each health pick (player frame, personal resource display), from every
-- start (the game's PRD off, the player's own, turned on by us; the player's
-- rows for fights on or off): what comes up in fights, every other setting
-- left alone, and off puts all of it back. Then: the pick changed while on, a
-- row the player changed meanwhile kept, a profile's choice made beneath it,
-- the profile saved and loaded with it on, the page reset, a player from
-- before with no record, an older dev record, and a broken one.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local cvars = { nameplateShowSelf = "0" }
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local realGet, realSet = GetCVar, SetCVar
-- luacheck: push ignore 111 112 113 121 122
GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return realGet(name) end
SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) return end return realSet(name, value) end
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
-- luacheck: pop

local fails, checks = 0, 0
local function Check(name, ok, detail)
	checks = checks + 1
	if not ok then fails = fails + 1 end
	if not ok or not name:find("^cell") then
		print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	end
end
local function Deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = Deep(x) end
	return o
end
ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
local db = ns.db
db.profileChosen, db.offUntilPicked, db.shoulderCam = true, nil, true

-- Every profile setting as it is, the Follow HUD's own two left out.
local function Snapshot()
	local out = {}
	for key in pairs(ns.DEFAULTS) do
		if key ~= "shoulderCamFrames" and key ~= "followHud" then out[key] = Deep(db[key]) end
	end
	return out
end
local function Differs(a)
	local out = {}
	for key, value in pairs(a) do
		local now = db[key]
		if type(value) == "table" and type(now) == "table" then
			for row, v in pairs(value) do
				if ns.SerialValue(now[row]) ~= ns.SerialValue(v) then out[#out + 1] = key .. "." .. tostring(row) end
			end
			for row in pairs(now) do if value[row] == nil then out[#out + 1] = key .. "." .. tostring(row) .. " added" end end
		elseif ns.SerialValue(now) ~= ns.SerialValue(value) then
			out[#out + 1] = key
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end
local function InFights() return ns.IsCombatShowOn("player"), ns.IsCombatShowOn("prd") end

Check("off to start with", ns.DEFAULTS.shoulderCamFrames == false)

-- 1: on and off, every start, each pick.
local start = Deep({ combatShow = db.combatShow, enemyShow = db.enemyShow })
for _, prd in ipairs({ "off", "own", "ours" }) do
	for _, rows in ipairs({ "player", "prd", "both", "neither" }) do
		for _, pick in ipairs({ "default", "player", "prd" }) do
			db.combatShow, db.enemyShow = Deep(start.combatShow), Deep(start.enemyShow)
			db.followHud, db.shoulderCamFrames = nil, false
			db.prdOn = prd == "ours"
			cvars.nameplateShowSelf = prd == "off" and "0" or "1"
			local marks = ns.ProfileSwitchMarks()
			marks.prdLeftAlone = nil
			marks.prdOn = prd == "ours" or nil
			db.combatShow.player = rows == "player" or rows == "both"
			db.combatShow.prd = rows == "prd" or rows == "both"
			db.enemyShow.prd = db.combatShow.prd
			ns.SaveProfile()
			local where = ("cell prd=%s rows=%s pick=%s: "):format(prd, rows, pick)
			local before, cvarBefore = Snapshot(), cvars.nameplateShowSelf
			local want = pick ~= "default" and pick or ns.OwnPrdOn() and "prd" or "player"
			ns.SetFollowHud(true, pick ~= "default" and pick or nil)
			local player, display = InFights()
			Check(where .. "on", db.shoulderCamFrames == true and ns.FollowHudRoot() == want, ns.FollowHudRoot())
			Check(where .. "the picked one comes up in fights, alone", player == (want == "player") and display == (want == "prd"),
				tostring(player) .. "/" .. tostring(display))
			Check(where .. "the game's PRD on for the PRD pick", want ~= "prd" or cvars.nameplateShowSelf == "1")
			Check(where .. "layout left alone", db.editModeLayout == before.editModeLayout)
			ns.SetFollowHud(false)
			local left = Differs(before)
			Check(where .. "off: every setting back", left == "", left)
			Check(where .. "off: no record", db.followHud == nil and db.shoulderCamFrames == false)
			Check(where .. "off: the game's PRD as it was", cvars.nameplateShowSelf == cvarBefore,
				cvarBefore .. " -> " .. cvars.nameplateShowSelf)
		end
	end
end
print(("%d cells checked"):format(checks))

-- 2: the pick changed while on; a row of it changed by the player stays.
local function Fresh(prd)
	db.combatShow, db.enemyShow = Deep(start.combatShow), Deep(start.enemyShow)
	db.followHud, db.shoulderCamFrames, db.prdOn = nil, false, false
	cvars.nameplateShowSelf = prd or "0"
	ns.ProfileSwitchMarks().prdLeftAlone, ns.ProfileSwitchMarks().prdOn = nil, nil
	db.combatShow.player, db.combatShow.prd, db.enemyShow.prd = false, false, false
	ns.SaveProfile()
	return Snapshot()
end
local before = Fresh()
ns.SetFollowHud(true, "prd")
ns.SetFollowHud(true, "player")
Check("PRD, then the player frame: the player frame alone", ns.FollowHudRoot() == "player"
	and ns.IsCombatShowOn("player") and not ns.IsCombatShowOn("prd") and db.prdOn == false)
Check("...and the game's PRD off again", cvars.nameplateShowSelf == "0", cvars.nameplateShowSelf)
ns.SetFollowHud(false)
Check("...off: all back", Differs(before) == "", Differs(before))

Fresh()
ns.SetFollowHud(true, "prd")
db.enemyShow.prd = "custom"
ns.SaveProfile()
ns.SetFollowHud(false)
Check("changed meanwhile: yours kept, the rest back", db.enemyShow.prd == "custom" and db.combatShow.prd == false
	and db.prdOn == false, tostring(db.enemyShow.prd))

-- 3: a profile's choice made beneath it: put under it, and matched as if it wasn't there.
Fresh()
local function Matching()
	local out = {}
	for _, choice in ipairs(ns.SlotChoices("frames")) do
		if ns.SlotPartMatches("frames", choice.part) then out[#out + 1] = choice.part end
	end
	return table.concat(out, ",")
end
ns.ApplyPart("frames", "standard")
local framesBefore = Matching()
ns.SetFollowHud(true, "prd")
Check("the frames choice still matches", framesBefore ~= "" and Matching() == framesBefore, framesBefore .. " > " .. Matching())
ns.PadValuesBegin()
ns.ApplyPart("frames", "pure")
ns.PadValuesEnd()
Check("a choice beneath it: it's still on", ns.FollowHudRoot() == "prd" and db.combatShow.prd == true
	and db.combatShow.player == false and ns.SlotPartMatches("frames", "pure"))
ns.SetFollowHud(false)
Check("...off: the choice's own", ns.SlotPartMatches("frames", "pure") and db.combatShow.prd ~= true)

-- 4: saved and loaded with it on, to a profile without and back.
before = Fresh()
local name = ns.ActiveProfile()
ns.SetFollowHud(true, "prd")
ns.SetProfile(name == "Subtle" and "Balanced" or "Subtle")
Check("another profile: off there", db.shoulderCamFrames == false and db.followHud == nil and db.prdOn == false)
Check("...and the game's PRD off", cvars.nameplateShowSelf == "0", cvars.nameplateShowSelf)
ns.SetProfile(name)
Check("back: on with its pick", db.shoulderCamFrames == true and ns.FollowHudRoot() == "prd" and db.combatShow.prd == true)
ns.SetFollowHud(false)
Check("...off: all back", Differs(before) == "", Differs(before))

-- 5: the page reset (its settings at their defaults, the record left): settled.
before = Fresh()
ns.SetFollowHud(true, "prd")
db.shoulderCamFrames = false
ns.SettingsChanged(true)
Check("page reset: the pick's settings back", db.followHud == nil and Differs(before) == "", Differs(before))

-- 6: on from before this version, no record: nothing changed, nothing to put back.
before = Fresh()
db.shoulderCamFrames = true
ns.SettingsChanged(true)
Check("on from before: left as it is", db.followHud == nil and Differs(before) == "" and db.shoulderCamFrames == true, Differs(before))
Check("...shows the player frame", ns.FollowHudRoot() == "player")
ns.SetFollowHud(false)
Check("...off: only the slide", Differs(before) == "" and db.shoulderCamFrames == false, Differs(before))

-- 7: a record from the dev copy's Set Up: its layout and slide entries only go back with off.
before = Fresh()
db.shoulderCamFrames, db.combatShow.prd, db.editModeLayout = true, true, "Follow HUD"
db.followHud = { picks = { root = "prd", frames = true }, undo = {
	{ key = "shoulderCamFrames", old = false, new = true },
	{ key = "editModeLayout", old = before.editModeLayout, new = "Follow HUD" },
	{ key = "combatShow", row = "prd", old = false, new = true } } }
ns.SetFollowHud(true, "player")
Check("an older record: its layout kept as the pick changes", db.editModeLayout == "Follow HUD" and ns.IsCombatShowOn("player"))
ns.SetFollowHud(false)
Check("...off: all back, its layout too", Differs(before) == "" and db.shoulderCamFrames == false, Differs(before))

-- 8: broken records (an imported profile's can be anything).
for label, record in pairs({ text = "x", empty = {}, undo = { undo = "x" }, picks = { picks = 3 },
	entries = { picks = { root = {} }, undo = { 1, { key = "profiles", old = 1, new = 1 }, { key = "combatShow", row = {}, old = 1 } } } }) do
	before = Fresh()
	db.followHud, db.shoulderCamFrames = record, true
	local ok, err = pcall(function()
		ns.FollowHudRoot()
		ns.SettingsChanged(true)
		ns.SetFollowHud(true, "player")
		ns.SetFollowHud(false)
	end)
	Check("a broken record (" .. label .. ")", ok and Differs(before) == "" and db.followHud == nil and type(db.profiles) == "table",
		ok and Differs(before) or err)
end

-- 9: picked in a fight (run q0e47: the display picked in one with the game's
-- off left neither up, the game turns it on only after). Yours stays up and
-- the menu shows the pick; the fight over, it's on. Not if it's been changed,
-- turned off or another profile's on meanwhile; the game's already on: at once.
do
	local fight, real = false, InCombatLockdown
	rawset(_G, "InCombatLockdown", function() return fight end)
	local function Ends() fight = false wow.Fire("PLAYER_REGEN_ENABLED") end
	local function Says() local player, prd = InFights() return ("%s player %s prd %s"):format(ns.FollowHudPicked(), tostring(player), tostring(prd)) end
	for _, start_ in ipairs({ "off", "player" }) do
		before = Fresh()
		if start_ == "player" then ns.SetFollowHud(true, "player") end
		fight = true
		ns.SetFollowHud(true, "prd")
		Check(start_ .. ", the display picked in a fight: yours up till it ends", Says() == "prd player true prd false", Says())
		Ends()
		Check("...the fight over: the display, the game's on", Says() == "prd player false prd true" and cvars.nameplateShowSelf == "1",
			Says() .. " " .. cvars.nameplateShowSelf)
		ns.SetFollowHud(false)
		Check("...off: all back", Differs(before) == "" and cvars.nameplateShowSelf == "0", Differs(before))
	end
	before = Fresh()
	fight = true
	ns.SetFollowHud(true, "prd")
	ns.SetFollowHud(true, "player")
	Ends()
	Check("picked, then yours again in the same fight: yours stays", Says() == "player player true prd false", Says())
	fight = true
	ns.SetFollowHud(true, "prd")
	ns.SetFollowHud(false)
	Ends()
	Check("picked, then off in the same fight: off stays", db.shoulderCamFrames == false and db.followHud == nil
		and Differs(before) == "", Differs(before))
	Fresh("1")
	fight = true
	ns.SetFollowHud(true, "prd")
	Check("the game's already on: at once, in the fight", Says() == "prd player false prd true", Says())
	Ends()
	ns.SetFollowHud(false)
	rawset(_G, "InCombatLockdown", real)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))

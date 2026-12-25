-- Follow HUD test (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/followhud.lua [forever|retail] < /dev/null
-- The Shoulder Cam page's Follow HUD tab is only the slide since
-- 2026-12-13 (the user): its right-click, its only switch, changes no other setting, whatever your
-- personal resource display and its rows are. And what the tab's old Your
-- health and power menu changed goes back once (ns.FollowHudPicksBack,
-- Migrations.lua): live, in saved profiles, reset points and the other
-- input's copy; a row changed since stays, the frames keep sliding, an older
-- dev record's Edit Mode layout stays, a broken record does no harm.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local cvars = { nameplateShowSelf = "0" }
local ns, wow = dofile("Tools/offline/load.lua")(client)
local realGet, realSet = GetCVar, SetCVar
GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return realGet(name) end
SetCVar = function(name, value) if cvars[name] ~= nil then cvars[name] = tostring(value) return end return realSet(name, value) end
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function Deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = Deep(x) end
	return o
end
ns.SwitchProfileLayout = function() end -- (no Edit Mode here)
local db = ns.db
Check("the once-only update ran at login", db.followHudPicksV1 == true)
db.profileChosen, db.offUntilPicked, db.shoulderCam = true, nil, true
db.cameraModes = true -- (Camera Modes off, as in the stand-in, a click on the greyed tab goes to its switch instead: 56fa8936)

-- Every profile setting as it is, the slide's own left out.
local function Snapshot()
	local out = {}
	for key in pairs(ns.DEFAULTS) do if key ~= "shoulderCamFrames" then out[key] = Deep(db[key]) end end
	for _, key in ipairs(ns.PROFILE_TABLES) do out[key] = Deep(db[key]) end
	return out
end
local function Differs(was)
	local out = {}
	for key, value in pairs(was) do
		if ns.SerialValue(db[key]) ~= ns.SerialValue(value) then out[#out + 1] = key end
	end
	table.sort(out)
	return table.concat(out, " ")
end

-- 1: the tab right-clicked as a player does, from every start.
ns.MakeLazyPages("test", { { canvas = ns.settingsCanvases["Shoulder Cam"] } })
local tab = ns.shoulderCamPage.followTab
local function Click() tab:GetScript("OnClick")(tab, "RightButton") end
for _, self in ipairs({ "0", "1" }) do
	for _, rows in ipairs({ "player", "prd", "both", "neither" }) do
		cvars.nameplateShowSelf = self
		wow.Fire("CVAR_UPDATE", "nameplateShowSelf", self)
		db.shoulderCamFrames = false
		db.combatShow.player = rows == "player" or rows == "both"
		db.combatShow.prd = rows == "prd" or rows == "both"
		local before = Snapshot()
		Click()
		local on = db.shoulderCamFrames == true and Differs(before)
		Click()
		local off = db.shoulderCamFrames == false and Differs(before)
		Check(("turned on and off, the game's display %s, %s up in fights: nothing else changes"):format(self, rows),
			on == "" and off == "" and cvars.nameplateShowSelf == self, tostring(on) .. "/" .. tostring(off))
	end
end

-- 2: a pick's record, as the menu's display pick left it. start: what was there.
local function Picked(store, start)
	store.prdOn = true
	store.combatShow = { player = false, prd = true, minimap = true }
	store.shoulderCamFrames = true
	store.followHud = { picks = { root = "prd" }, undo = {
		{ key = "prdOn", old = start.prdOn, new = true },
		{ key = "combatShow", row = "prd", old = start.prd, new = true },
		{ key = "combatShow", row = "player", old = start.player, new = false },
	} }
	return store
end
local function Say(store)
	local show = store.combatShow or {}
	return ("prdOn %s prd %s player %s minimap %s follow %s record %s"):format(tostring(store.prdOn), tostring(show.prd),
		tostring(show.player), tostring(show.minimap), tostring(store.shoulderCamFrames), tostring(store.followHud))
end
local START = { prdOn = false, prd = false, player = nil }
local BACK = "prdOn false prd false player nil minimap true follow true record nil"
local mine = Picked({}, START)
ns.FollowHudPicksBack(mine)
Check("live: what it changed goes back, the frames keep sliding", Say(mine) == BACK, Say(mine))
ns.FollowHudPicksBack(mine)
Check("...and a second time changes nothing", Say(mine) == BACK, Say(mine))
mine = Picked({}, START)
mine.combatShow.prd = "custom"
ns.FollowHudPicksBack(mine)
Check("a row changed since stays, the rest goes back", mine.combatShow.prd == "custom" and mine.combatShow.player == nil
	and mine.prdOn == false, Say(mine))

-- 3: saved profiles (a copy of the settings, or one with them inside) and reset points.
local all = { profiles = { Mine = Picked({}, START), Inside = { settings = Picked({}, START) } },
	profileResetPoints = { Mine = Picked({}, START) } }
ns.FollowHudPicksBack(all)
for where, store in pairs({ ["a saved profile"] = all.profiles.Mine, ["one with its settings inside"] = all.profiles.Inside.settings,
	["a reset point"] = all.profileResetPoints.Mine }) do
	Check(where .. ": back", Say(store) == BACK, Say(store))
end
-- (A setting the copy leaves out is its base's: what the pick set there is the base's own value.)
local base = ns.RawProfileBase("Mine")
local left = { followHud = { picks = { root = "prd" }, undo = { { key = "mouseover", old = not base.mouseover, new = base.mouseover } } } }
ns.FollowHudPicksBack({ profiles = { Mine = left } })
Check("...a setting it left out: read from its base", left.mouseover == not base.mouseover, left.mouseover)

-- 4: the other input's copy (padStash): its own record.
local stash = { padStash = { mouse = { rows = { combatShow = { player = false, prd = true }, enemyShow = { prd = true } },
	keys = { prHealthPlayer = 0, shoulderCamFrames = true }, hud = { picks = { root = "prd" }, undo = {
		{ key = "combatShow", row = "player", old = true, new = false },
		{ key = "combatShow", row = "prd", old = false, new = true },
		{ key = "enemyShow", row = "prd", old = false, new = true },
		{ key = "prHealthPlayer", old = 1, new = 0 } } } } } }
ns.FollowHudPicksBack(stash)
local mouse = stash.padStash.mouse
Check("the other input's copy: back, its frames still sliding", mouse.hud == nil and mouse.rows.combatShow.player == true
	and mouse.rows.combatShow.prd == false and mouse.rows.enemyShow.prd == false and mouse.keys.prHealthPlayer == 1
	and mouse.keys.shoulderCamFrames == true)

-- 5: the dev copy's old Set Up: its Edit Mode layout and the slide stay.
local old = { shoulderCamFrames = true, editModeLayout = "Follow HUD", prdOn = true, followHud = { undo = {
	{ key = "shoulderCamFrames", old = false, new = true }, { key = "editModeLayout", old = "", new = "Follow HUD" },
	{ key = "prdOn", old = false, new = true } } } }
ns.FollowHudPicksBack(old)
Check("an older record: its layout and the slide stay", old.shoulderCamFrames == true and old.editModeLayout == "Follow HUD"
	and old.prdOn == false and old.followHud == nil)

-- 6: broken ones (an imported profile's can be anything): no error, no account setting written.
for label, record in pairs({ text = "x", empty = {}, undo = { undo = "x" }, entries = { undo = { 1, { old = 1, new = 2 },
	{ key = "enabled", old = false, new = true }, { key = "profiles", old = 1, new = 1 }, { key = "combatShow", row = {}, old = 1 } } } }) do
	local store = { enabled = true, profiles = { A = 3, B = { settings = "x" } }, padStash = { mouse = 3, pad = { hud = record } },
		followHud = record }
	local ok, err = pcall(ns.FollowHudPicksBack, store)
	Check("a broken record (" .. label .. ")", ok and store.enabled == true and store.followHud == nil and store.profiles.A == 3, err)
end

-- 7: none anywhere: the settings left exactly as they are.
local before = Snapshot()
ns.FollowHudPicksBack(db)
Check("no record: nothing changes", Differs(before) == "", Differs(before))

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end

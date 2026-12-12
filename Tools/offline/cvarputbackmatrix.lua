-- Logging out puts back every game setting a feature writes on its own,
-- outside the shared holds (ns.CVarSet / ns.SaveCVar, which have
-- logoutletgomatrix.lua). The audit kit's matrix; fix card
-- Tools/audits/2026-12-12-cvar-put-back.md:
--   python -I Tools/offline/run.py Tools/offline/cvarputbackmatrix.lua [forever|retail] < /dev/null
-- Each writer started for real, the game's settings read right after
-- PLAYER_LOGOUT (what the game saves, as if Cinematic never loads again) and
-- compared with yours, every one it wrote. A writer that changes nothing says
-- so and fails: a test that wrote nothing proves nothing. Every file that
-- writes on its own is in Tools/cvars-owned.txt, which names its test; a new
-- one there without a test fails Tools/cvarcheck.py.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local now, cvars, wrote, W = 1000, {}, {}, nil
local yours = {}
local refuse -- { [setting] = "error" or "blocked" }: what the game won't take
local FISHING = 7620

local function Key(name) return tostring(name):lower() end
local function Get(name)
	local value = cvars[Key(name)]
	if value == nil then return yours.all end
	return value
end
local function Set(name, value)
	local key = Key(name)
	local was = Get(name)
	if refuse and refuse[key] == "error" then error("refused: " .. name) end
	if refuse and refuse[key] then return end
	value = tostring(value)
	cvars[key] = value
	if was ~= value then
		wrote[key] = wrote[key] or { name = name, was = was }
		W.Fire("CVAR_UPDATE", name, value)
	end
end
local function Install(w)
	W = w
	CinematicDB, CinematicCharDB = { loadQoL = true, resetKept = true }, nil
	C_CVar = {
		GetCVar = Get, SetCVar = Set, GetCVarDefault = function() return yours.all end,
		GetCVarInfo = function(name) return Get(name), yours.all, true, false, false, false, false end,
		GetCVarBitfield = function(name, index) return Get(name .. "#" .. index) == "1" end,
		SetCVarBitfield = function(name, index, on) Set(name .. "#" .. index, on and "1" or "0") end,
	}
	GetCVar, GetCVarDefault = Get, C_CVar.GetCVarDefault
	GetCVarBool = function(name) return Get(name) == "1" end
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitExists = function() return false end
	IsInInstance = function() return false, "none" end
	IsMounted, IsFlying = function() return false end, function() return false end
	GetCameraZoom = function() return 8 end
	C_PlayerInfo = { GetGlidingInfo = function() return false, false, 0 end }
	C_ChatBubbles = { GetAllChatBubbles = function() return {} end }
	Screenshot = function() end
	PlaySound = function() return true, 7 end
	PlaySoundFile = PlaySound
	StopSound, PlayMusic, StopMusic = function() end, function() end, function() end
end
local ns

-- A local of a file's, found through the functions that use it.
local function Local(fn, want, seen, depth)
	seen, depth = seen or {}, depth or 0
	if type(fn) ~= "function" or seen[fn] or depth > 4 then return nil end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == want then return value end
		local found = Local(value, want, seen, depth + 1)
		if found ~= nil then return found end
	end
end
local function FromHandlers(want, file)
	for _, frame in ipairs(W.frames) do
		for _, fn in pairs(frame._scripts) do
			fn = W.Unwrap(fn)
			local info = type(fn) == "function" and debug.getinfo(fn, "S")
			if info and info.source:find(file, 1, true) then
				local found = Local(fn, want)
				if found ~= nil then return found end
			end
		end
	end
	error("no local " .. want .. " in " .. file)
end

-- The Shoulder Cam on before a calibration: its settings over yours, yours
-- in its own note (as shoulderlogoutmatrix.lua sets it up).
local function ShoulderCamOn()
	ns.db.shoulderCamYours = { test_cameraOverShoulder = yours.all, CameraKeepCharacterCentered = yours.all,
		CameraReduceUnexpectedMovement = yours.all }
	SetCVar("test_cameraOverShoulder", "1.2")
	SetCVar("CameraKeepCharacterCentered", "0")
	SetCVar("CameraReduceUnexpectedMovement", "0")
end
-- A calibration with the game refusing, at the logout, one it wrote.
local function Refused(how)
	ns.ShoulderCalibrateStart()
	refuse = { [yours.all == "1" and "camerakeepcharactercentered" or "chatbubbles"] = how }
end

-- The writers: what starts each, as the player would.
local WRITERS = {
	calibrate = function() ns.ShoulderCalibrateStart() end,
	-- (The same with the Shoulder Cam on, and with Load Cameras unticked since.)
	calibrate_cam = function() ShoulderCamOn() ns.ShoulderCalibrateStart() end,
	calibrate_unticked = function()
		ShoulderCamOn()
		ns.ShoulderCalibrateStart()
		ns.SetModuleWanted("cameras", false)
	end,
	-- (With the Chat bubbles page holding chat bubbles the other way.)
	calibrate_bubbles = function()
		ns.SaveCVar("chatBubbles")
		SetCVar("chatBubbles", yours.all == "1" and "0" or "1")
		ns.ShoulderCalibrateStart()
	end,
	calibrate_fight = function()
		ns.ShoulderCalibrateStart()
		InCombatLockdown = function() return true end
	end,
	calibrate_error = function() Refused("error") end,
	calibrate_blocked = function() Refused("blocked") end,
	probefov = function() ns.SkyrideDebug("probe fov") end,
	probefollow = function() ns.SkyrideDebug("probe follow") end,
	themeshots = function() ns.ThemeShots("") end,
	multiquest = function() FromHandlers("SoftBack", "MultiQuestFix.lua") FromHandlers("SoftOn", "MultiQuestFix.lua")() end,
	fishing = function()
		ns.db.handleFishing, ns.db.fishVolume, ns.db.fishVolumeBackground = true, true, true
		ns.db.fishMasterVolume, ns.db.fishSfxVolume = 0.9, 0.9
		W.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", nil, FISHING)
	end,
	combatcue = function()
		cvars.sound_enableambience, cvars.sound_ambiencevolume = "1", "0.4"
		ns.PlayAmbienceFile(1, 2, 3)
	end,
	speeds = function()
		for _, cvar in ipairs({ "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "cameraZoomSpeed" }) do
			ns.SetHeldSpeed("test", cvar, 33)
		end
	end,
	deathsong = function()
		ns.db.musicInCinematic, ns.db.deathSong, ns.db.deathSongFiles = true, true, "53210"
		Local(ns.SetDeathSong, "deathSong").file = 53210
		Local(ns.StopDeathSongNow, "UpdateDeathSong")()
	end,
	profileswitch = function()
		ns.db.enabled, ns.db.cooldownManagerOn, ns.db.prdOn = true, true, true
		ns.ApplyProfileSwitches()
	end,
	plateticks = function()
		ns.db.styleGeneral = true
		ns.MasterOff = function() return false end
		ns.StyleOn = function() return true end
		for _, entry in ipairs(ns.GAME_PLATE_SETTINGS) do
			for _, tick in ipairs(entry.ticks or {}) do ns.db[tick[2]] = yours.all == "1" and "off" or "on" end
			if entry.key then ns.db[entry.key] = "3" end
		end
		ns.ApplyStyleHolds()
	end,
}
-- (What yours is, where a writer does nothing over 0 or 1.)
local ONLY = { profileswitch = "0", themeshots = "0", fishing = "0", deathsong = "0" }
local names = {}
for name in pairs(WRITERS) do names[#names + 1] = name end
table.sort(names)

dofile("Tools/offline/matrix.lua").Run({
	name = "cvar-put-back",
	fixed = { client = client },
	dims = { { "writer", names }, { "yours", { "0", "1" } } },
	cell = function(c)
		yours.all = c.yours
		if c.writer:find("^probe") and client ~= "retail" then return "not on this client" end
		cvars, wrote, refuse = {}, {}, nil
		ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", Install)
		ns.db.profileChosen = true
		ns.IsSuspended = function() return false end
		-- (Only what the writer itself writes counts: the login's own done first.)
		cvars, wrote = {}, {}
		WRITERS[c.writer]()
		if next(wrote) == nil then return "wrote nothing" end
		local n, left = 0, {}
		W.Fire("PLAYER_LOGOUT")
		for key, entry in pairs(wrote) do
			n = n + 1
			local is = cvars[key]
			if is ~= entry.was and (tonumber(is) == nil or tonumber(is) ~= tonumber(entry.was)) then
				left[#left + 1] = entry.name
			end
		end
		table.sort(left)
		if #left == 0 then return "all yours" end
		-- (One refused: is yours still noted, for the next login?)
		local held = refuse and ns.db.shoulderCalibrateHeld
		local noted = held and (refuse.chatbubbles and held.bubbles or refuse.camerakeepcharactercentered and held.centered)
		return "left ours: " .. table.concat(left, ", ") .. (refuse and (noted == c.yours and "; yours noted" or "; yours lost") or "")
	end,
	expect = function(c)
		if c.writer:find("^probe") and client ~= "retail" then return "not on this client" end
		if c.writer == "calibrate_error" or c.writer == "calibrate_blocked" then
			return "left ours: " .. (c.yours == "1" and "CameraKeepCharacterCentered" or "chatBubbles") .. "; yours noted"
		end
		if ONLY[c.writer] and ONLY[c.writer] ~= c.yours then return "wrote nothing" end
		return "all yours"
	end,
})

-- Every set's settings as the addon really made them (loops and all) are in
-- the ledger, none as only read: what Tools/cvarcheck.py can't see in the text.
if os.getenv("MATRIX_NOPINS") ~= "1" then -- (the old code has no ledger)
	local how = {}
	for line in io.lines("Tools/cvars-owned.txt") do
		local name, way = line:match("^name | (%S+) | (%S+)")
		if name then how[name:lower()] = way end
	end
	local missing, sets = {}, 0
	for _, set in ipairs(ns.cvarSets) do
		sets = sets + 1
		for cvar in pairs(set.values) do
			local way = how[cvar:lower()]
			if way == nil or way == "read" then missing[cvar] = way or "not in it" end
		end
	end
	local list = {}
	for cvar, why in pairs(missing) do list[#list + 1] = cvar .. " (" .. why .. ")" end
	table.sort(list)
	local ok = #list == 0 and sets > 20
	print(("%s every held setting is in Tools/cvars-owned.txt (%s, %d sets)%s"):format(ok and "PASS" or "FAIL", client,
		sets, #list > 0 and ": " .. table.concat(list, ", ") or ""))
end
-- luacheck: pop

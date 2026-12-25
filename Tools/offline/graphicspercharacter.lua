-- Graphics+ and the settings the game keeps per character (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/graphicspercharacter.lua [forever|retail] < /dev/null
-- The nameplate distance (nameplateMaxDistance) is in each character's own config-cache.wtf (read
-- 2026-12-03: Forever's characters at 41, 45, 60 and 100; retail's too), not the machine's Config.wtf
-- like the rest of Graphics+. Its "game's own" value was noted account-wide, so one character's went to
-- another: ticked on a druid (own 60), the mage (own 41) logged in and its 41 was noted over the 60;
-- unticked there, the druid kept ours for good, or got the mage's 41. Here two characters take turns,
-- each with its own CinematicCharDB and its own value of that setting; a machine-wide one (terrain)
-- stays shared. PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local PER_CHAR = "nameplateMaxDistance"
local machine, perChar = {}, { druid = {}, mage = {} }
local who = "druid"
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetCVar = function(name)
		local here = name == PER_CHAR and perChar[who] or machine
		return here[name] or "0"
	end
	SetCVar = function(name, value)
		local here = name == PER_CHAR and perChar[who] or machine
		here[name] = tostring(value)
	end
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = GetCVar
	C_CVar.SetCVar = SetCVar
	InCombatLockdown = function() return false end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local chars = { druid = {}, mage = {} }
-- (A login: that character's CinematicCharDB, then Graphics+ applied as at PLAYER_LOGIN.)
local function Login(name)
	who = name
	CinematicCharDB = chars[name] -- luacheck: ignore 111
	ns.chardb = chars[name]
	ns.ApplyGraphicsPlus()
end
local function Plate(name) return perChar[name][PER_CHAR] end
local function Start()
	if ns.GraphicsPlusPutBack then ns.GraphicsPlusPutBack() end
	ns.SetModuleWanted("atmosphere", true)
	chars.druid, chars.mage = {}, {}
	db.graphicsPlusSaved, db.graphicsPlusWritten = {}, {}
	perChar.druid[PER_CHAR], perChar.mage[PER_CHAR] = "60", "41"
	machine.terrainLodDist = "650"
	db.visualEffects, db.graphicsPlus = true, true
	db.graphicsPlusPlateDistanceOn, db.graphicsPlusPlateDistance = false, 80
	db.graphicsPlusTerrainOn, db.graphicsPlusTerrain = false, 1500
	Login("druid")
end
local function Tick(on)
	db.graphicsPlusPlateDistanceOn = on
	ns.ApplyGraphicsPlus()
end

-- Ticked on the druid, the mage logs in, unticked there, the druid back.
Start()
Tick(true)
Check("ticked on the druid: ours on it", Plate("druid") == "80", Plate("druid"))
Login("mage")
Check("the mage logs in: ours on it too", Plate("mage") == "80", Plate("mage"))
Tick(false)
Check("unticked on the mage: the mage's own back", Plate("mage") == "41", Plate("mage"))
Login("druid")
Check("the druid logs in after: its own back (old: kept ours for good)", Plate("druid") == "60", Plate("druid"))

-- Ticked on the druid, the mage visits, unticked on the druid.
Start()
Tick(true)
Login("mage")
Login("druid")
Tick(false)
Check("unticked on the druid after the mage: the druid's own, not the mage's (old: 41)", Plate("druid") == "60",
	Plate("druid"))
Login("mage")
Check("the mage logs in after: its own back", Plate("mage") == "41", Plate("mage"))

-- The page's switch off, then Reset's put back, on one character: that character's own.
Start()
Tick(true)
Login("mage")
db.graphicsPlus = false
ns.ApplyGraphicsPlus()
Check("the page off on the mage: the mage's own", Plate("mage") == "41", Plate("mage"))
db.graphicsPlus = true
ns.ApplyGraphicsPlus()
ns.GraphicsPlusPutBack()
Check("Reset's put back on the mage: the mage's own, nothing noted", Plate("mage") == "41"
	and next(chars.mage.graphicsPlusSaved or {}) == nil, Plate("mage"))

-- What the slider shows as the game's own: this character's.
Start()
Tick(true)
Login("mage")
local own = ns.GraphicsPlusOwn({ cvar = PER_CHAR })
Check("the game's own shown on the mage: the mage's 41", tostring(own) == "41", own)

-- A machine-wide setting stays shared: ticked on the druid, unticked on the mage, the game's own back.
Start()
db.graphicsPlusTerrainOn = true
ns.ApplyGraphicsPlus()
Login("mage")
Check("terrain (the machine's): ours on the mage too", machine.terrainLodDist == "1500", machine.terrainLodDist)
db.graphicsPlusTerrainOn = false
ns.ApplyGraphicsPlus()
Check("terrain unticked on the mage: the game's own back", machine.terrainLodDist == "650", machine.terrainLodDist)

-- Noted account-wide by the old version: the character still holding ours takes it.
Start()
perChar.druid[PER_CHAR] = "80"
db.graphicsPlusSaved[PER_CHAR], db.graphicsPlusWritten[PER_CHAR] = "60", "80"
db.graphicsPlusPlateDistanceOn = true
Login("druid")
Tick(false)
Check("an old account-wide note: the druid holding ours gets 60 back", Plate("druid") == "60", Plate("druid"))
Login("mage")
Check("an old account-wide note: the mage, never written, keeps its own", Plate("mage") == "41", Plate("mage"))

-- The game's own at, past or under the slider's most: exactly that back, every setting and what's written alongside
-- it (old: at the most it was taken for a leftover, retail's grass density 256 came back as 48, 2026-12-25).
Start()
for _, setting in ipairs(ns.GRAPHICS_PLUS) do
	for _, own in ipairs({ setting.max, setting.max * 2, setting.min }) do
		local all = { setting.cvar, unpack(setting.also or {}) }
		for _, cvar in ipairs(all) do SetCVar(cvar, tostring(own)) end
		db[setting.key], db[setting.key .. "On"] = own == setting.min and setting.max or setting.min, true
		ns.ApplyGraphicsPlus()
		local wrote = tonumber(GetCVar(setting.cvar)) == db[setting.key]
		ns.ApplyGraphicsPlus() -- (a login or a menu change while it's ours)
		db[setting.key .. "On"] = false
		ns.ApplyGraphicsPlus()
		local back = true
		for _, cvar in ipairs(all) do back = back and GetCVar(cvar) == tostring(own) end
		Check(("%s: the game's own %s back exactly"):format(setting.cvar, tostring(own)), wrote and back, GetCVar(setting.cvar))
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

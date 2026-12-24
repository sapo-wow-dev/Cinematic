-- The campfire card (QoL/Campfire.lua, Emote Vision's card) never comes while
-- you're already down by the fire, and goes if you get down any other way:
-- sitting, lying or kneeling (our own tracking), or only the Welcoming
-- Campfire buff saying so (an addon's emote, a reload while sat).
--   python -I Tools/offline/run.py Tools/offline/campfireseated.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local made = {}
local function Install()
	local create = CreateFrame
	CreateFrame = function(...) -- luacheck: ignore 121
		local frame = create(...)
		local info = debug.getinfo(2, "Sl")
		if info then made[#made + 1] = { frame = frame, at = tostring(info.source):gsub("\\", "/") .. ":" .. info.currentline } end
		return frame
	end
	local No = function() return false end
	for _, name in ipairs({ "UnitOnTaxi", "UnitAffectingCombat", "InCombatLockdown", "UnitIsAFK", "IsMounted",
		"UnitIsDeadOrGhost", "UnitIsDead", "IsFlying", "IsSwimming", "UnitInVehicle", "UnitCastingInfo",
		"UnitChannelInfo", "IsMouselooking", "IsMouseButtonDown", "UnitExists", "IsResting", "IsFalling",
		"IsStealthed", "issecretvalue" }) do
		_G[name] = No
	end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.enabled = true
local driver
do
	local n = 0
	for line in io.lines("QoL/Campfire.lua") do
		n = n + 1
		if line:find("^local driver = CreateFrame") then
			for _, each in ipairs(made) do
				if each.at:find("QoL/Campfire.lua:" .. n, 1, true) then driver = each.frame end
			end
		end
	end
end
assert(driver, "campfire seated: the campfire loop not found")

-- The cursor in the middle of the screen, on a fire's tooltip, you standing still.
local width, height = UIParent:GetSize()
local scale = UIParent:GetEffectiveScale()
ns.CursorPosition = function() return width / 2 * scale, height / 2 * scale end
rawset(GameTooltip, "GetOwner", function() return nil end)
rawset(_G, "GameTooltipTextLeft1", { GetText = function() return "Basic Campfire" end })
ns.playerMoving = false
ns.CampfireButtonOn = function() return false end

local rests, sats, lefts = 0, 0, 0
ns.listeners.CAMPFIRE_REST = nil
ns.Listen("CAMPFIRE_REST", function() rests = rests + 1 end, function() return true end)
ns.Listen("CAMPFIRE_SAT", function() sats = sats + 1 end, function() return true end)
ns.Listen("CAMPFIRE_LEFT", function() lefts = lefts + 1 end, function() return true end)

local resting, buff = false, false
ns.IsResting = function() return resting end
ns.SeatedAtCampfire = function() return buff end

local now = 5000
GetTime = function() return now end -- luacheck: ignore 121
local function Run(seconds)
	GameTooltip:Show()
	ns.SyncFeatureLoops()
	GameTooltip._scripts.OnShow(GameTooltip)
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		local update = driver._scripts.OnUpdate
		if update then update(driver, 0.1) end
	end
end

local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local function Counts() return ("rest %d, sat %d, left %d"):format(rests, sats, lefts) end

-- 1: standing by the fire, the cursor on it: the card's signal, once.
Run(2)
Check(rests == 1 and sats == 0, "standing, cursor on the fire: the card comes: " .. Counts())

-- 2: down any other way (/sit, the key, an addon's emote) with the card up:
-- it goes, once.
resting = true
Run(2)
Check(sats == 1, "sat by /sit with the card up: it goes, once: " .. Counts())
Run(3)
Check(sats == 1 and rests == 1, "...and stays quiet while sat: " .. Counts())

-- 3: up and the cursor on the fire again: a fresh card.
resting = false
Run(1)
now = now + 2.6 -- (the rest wait after a card)
Run(2)
Check(rests == 2, "stood up, cursor still on the fire: the card can come again: " .. Counts())

-- 4: moved away: left, and no stray sat.
ns.playerMoving = true
Run(1)
Check(lefts >= 1 and sats == 1, "moved away: left: " .. Counts())
ns.playerMoving = false

-- 5: only the buff says you're down (our emote tracking lost it): no card.
buff = true
local before = rests
Run(3)
Check(rests == before, "buff only, cursor on the fire: no card: " .. Counts())
buff = false

-- 6: kneeling counts as down (IsResting); and a fresh stay: no card while kneeling.
resting = true
Run(3)
Check(rests == before, "kneeling or lying, cursor on the fire: no card: " .. Counts())

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end

-- Damage Vision's demo (the welcome window's play button, ns.ShowMe("damage"))
-- with or without the game's damage meter (the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/damagedemonometer.lua [forever|retail] < /dev/null
-- The meter: missing on this client (no C_DamageMeter), its Gameplay
-- Enhancements tick off (damageMeterEnabled 0), ticked but not available
-- here, or on. Damage Vision's page on or off (the welcome window starts it
-- with force). Each cell: whether the demo started, whether its frame shows
-- with its made-up fight (a place like #2, alpha up), where it sits (no meter
-- window: its own X and Y), and whether it's gone once the demo's time is up.
-- The rule (the user 2026-12-08): the demo never needs the meter, since its
-- rows are made up and Allowed() lets the test through before the meter's checks.
local client = arg and arg[1] or "forever"
local now = 100
local meter = "on"
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	UnitAffectingCombat = function() return false end
	C_CVar = { GetCVar = function(name)
		if name == "damageMeterEnabled" then return meter == "off" and "0" or "1" end
		return "0"
	end }
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db = ns.db
db.enabled = true

-- luacheck: push ignore 111 112 113 121 122
local METER = {
	GetCombatSessionFromType = function() return { combatSources = {} } end,
	GetCombatSessionFromID = function() return { combatSources = {} } end,
	IsDamageMeterAvailable = function() return meter ~= "unavailable" end,
}
local realEnum = Enum
local function SetMeter(state)
	meter = state
	if state == "missing" then
		C_DamageMeter = nil
		return
	end
	C_DamageMeter = METER
	if type(realEnum) ~= "table" or rawget(realEnum, "DamageMeterSessionType") == nil then
		Enum = setmetatable({ DamageMeterSessionType = { Overall = 0, Current = 1, Expired = 2 },
			DamageMeterType = { DamageDone = 0, Dps = 1, HealingDone = 2, Hps = 3 } },
			{ __index = function(_, k) return type(realEnum) == "table" and realEnum[k] or nil end })
	end
end
-- luacheck: pop

local frame
for _, each in ipairs(wow.frames) do
	if each.GetName and each:GetName() == "CinematicDamageVision" then frame = each end
end
assert(frame, "no CinematicDamageVision frame")

local function Run(seconds)
	local update = frame._scripts and frame._scripts.OnUpdate
	for _ = 1, seconds * 10 do
		now = now + 0.1
		if not update then return end
		update(frame, 0.1)
		update = frame._scripts.OnUpdate
	end
end

-- (Where it's put: the frame its last SetPoint anchored to. The demo sits
-- beside the window that plays it, the user 2026-12-08: by the meter or its X
-- and Y it was too far from the welcome window to see.)
local anchoredTo
local setPoint = frame.SetPoint
frame.SetPoint = function(self, point, rel, ...)
	anchoredTo = rel
	return setPoint(self, point, rel, ...)
end
local window = CreateFrame("Frame", nil, UIParent)
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "damage-demo-no-meter",
	fixed = { client = client },
	dims = {
		{ "meter", { "missing", "off", "unavailable", "on" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		ns.StopShowMe()
		Run(2) -- (the last cell's gone)
		SetMeter(c.meter)
		db.damageVision = c.page == "on"
		-- (as the new welcome window's play button: forced, the window faded)
		local started = ns.ShowMe("damage", window, true, nil, true)
		Run(2)
		local place = frame.place and frame.place:GetText() or ""
		local shows = frame:IsShown() and frame:GetAlpha() > 0.5
		local spot = anchoredTo == window and "beside" or frame.over and "meter" or "own"
		Run(40) -- (past its 25 s fight and the demo's 30)
		ns.StopShowMe()
		Run(2)
		local after = (frame:IsShown() and frame:GetAlpha() > 0) and "left" or "gone"
		local back = anchoredTo == window and "beside" or "own"
		return ("started=%s shows=%s place=%s spot=%s after=%s back=%s"):format(tostring(started),
			shows and "yes" or "no", (place:gsub("%d+", "N")), spot, after, back)
	end,
	pins = {
		{ "", "started=true shows=yes place=#N spot=beside after=gone back=own" },
	},
})

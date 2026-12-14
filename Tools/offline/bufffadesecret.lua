-- The dev copy's buff watcher (Dev/BuffFadeTest.lua, "buffwatch" lines) with
-- the game's buff timer text secret, as in a fight (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/bufffadesecret.lua < /dev/null
-- 2026-12-09: its Read(text) compared the secret timer text (text == "") and
-- errored every frame (x572, BuffFadeTest.lua:479 from ForEachBuffIcon).
-- Plain Lua can't make == on a secret error, so the stand-in secret errors on
-- tostring and on being joined into text instead: the old code handed it on to
-- format and failed the same frame. Known error: buffwatch-secret-timer-text.
-- PASS or FAIL per check.

local function Refuse() error("a secret was used", 2) end
local SECRET = setmetatable({}, { __tostring = Refuse, __concat = Refuse, __eq = Refuse, __lt = Refuse,
	__le = Refuse })
local made = {} -- every frame the addon makes
local ns, wow
-- luacheck: push ignore 111 112 113 121 122
ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	issecretvalue = function(value) return rawequal(value, SECRET) end
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		made[#made + 1] = frame
		return frame
	end
end)
UnitIsUnit = function() return false end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByAuraInstanceID = function() return nil end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local lines = {}
local origLog = ns.Log
ns.Log = function(kind, text)
	if kind == "buffwatch" then lines[#lines + 1] = text end
	return origLog and origLog(kind, text)
end

-- One buff icon: its picture plain or secret, its timer text secret.
local function Icon(picture)
	local timer = {
		IsVisible = function() return true end,
		GetText = function() return SECRET end,
	}
	return {
		buttonInfo = { texture = picture },
		Duration = timer,
		GetName = function() return nil end,
		GetEffectiveAlpha = function() return 1 end,
	}
end
local icons
ns.ForEachBuffIcon = function(fn)
	for _, button in ipairs(icons) do fn(button) end
end
ns.buffMirrors = {}

local function Watchers()
	local list = {}
	for _, frame in ipairs(made) do
		local fn = frame.GetScript and frame:GetScript("OnUpdate")
		if fn and frame:IsEventRegistered("UNIT_AURA") then list[#list + 1] = { frame = frame, fn = fn } end
	end
	return list
end

-- 1. Another's buff comes; its icon's timer text is secret.
icons = { Icon(136000) }
wow.Fire("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = 7, name = "Blessing", icon = 136000,
	sourceUnit = "party1", isHarmful = false, duration = 60, expirationTime = 200 } } })
local watchers = Watchers()
Check("1: the watcher started", #watchers > 0, #watchers)
local allOk, problem = true, nil
for _, w in ipairs(watchers) do
	local ok, err = pcall(w.fn, w.frame, 0.02)
	if not ok then allOk, problem = false, err end
end
Check("1: a frame's look runs with the timer text secret", allOk, problem)
local said
for _, line in ipairs(lines) do
	if line:find("game true secret", 1, true) then said = line end
end
Check("1: the line says the timer text is secret", said ~= nil, lines[#lines])

-- 2. The icon's picture secret too (retail in a fight): never compared.
icons = { Icon(SECRET) }
lines = {}
allOk, problem = true, nil
for _, w in ipairs(Watchers()) do
	local ok, err = pcall(w.fn, w.frame, 0.02)
	if not ok then allOk, problem = false, err end
end
Check("2: a secret picture isn't compared", allOk, problem)

-- 3. An update whose list of buffs is itself secret, as in a fight
-- (2026-12-14: "bad argument #1 to 'pairs' (table expected, got secret)"),
-- then a plain list: the watcher skips the first, reads the second. Plain
-- Lua's pairs takes the stand-in secret, so it refuses here as the game's does.
-- luacheck: push ignore 122 121
local realPairs = pairs
pairs = function(t)
	if rawequal(t, SECRET) then error("bad argument #1 to 'pairs' (table expected, got secret)", 2) end
	return realPairs(t)
end
lines = {}
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = SECRET })
Check("3: a secret list of updated buffs is skipped", #lines == 0, lines[1])
lines = {}
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { SECRET, 7 } })
Check("3: a plain list is still read", #lines == 1 and lines[1]:find("updated", 1, true) ~= nil, lines[1])
pairs = realPairs
-- luacheck: pop

for _, warning in ipairs(wow.warnings or {}) do
	if tostring(warning):find("BuffFadeTest", 1, true) then Check("load: " .. tostring(warning), false) end
end
print(fails == 0 and "all passed" or (fails .. " failed"))
if fails > 0 then os.exit(1) end

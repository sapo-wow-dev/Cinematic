-- The target's and focus's threat percent, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua; Tools/tests/threat-percent.md):
--   python -I Tools/offline/run.py Tools/offline/threatpercentmatrix.lua [forever|retail] < /dev/null
-- The Target's Threat percent row (unused, Always, In combat only, a rule, the
-- Style hub's override hiding or showing it), its Threat row on or off, your
-- own threatShowNumeric 0 or 1, the focus by the target's rows or its own
-- (unused), in a fight or not, the HUD page on or off. Each cell: the game's
-- setting, and what's up on the target (number, glow) and the focus (number),
-- were there threat. The rules:
--   not in use, or the page off: all as before the row existed: your setting
--   as it was, the number with the Threat row;
--   in use: the setting on, the number by its own row, the glow by Threat's;
--   the focus apart and unused: no number, unless your own setting had it.
-- After it: yours put back once let go, no loop kept awake by an unused row,
-- one write a change, none in a fight, a change of yours standing, Same as
-- target unticked.
-- luacheck: ignore 111 112 113 121 122

local client = arg and arg[1] or "forever"
local cvars, writes = { threatshownumeric = "0" }, 0
local frames = {}
local function Region(parent)
	local region = parent:CreateTexture()
	region._alpha = 1
	rawset(region, "SetAlpha", function(self, alpha) self._alpha = alpha end)
	rawset(region, "GetAlpha", function(self) return self._alpha end)
	return region
end
local function Install(wow)
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local frame = wow.CreateFrame("Frame", name, UIParent)
		frames[name] = { number = Region(frame), glow = Region(frame) }
		rawset(frame, "threatNumericIndicator", frames[name].number)
		rawset(frame, "threatIndicator", frames[name].glow)
	end
	GetCVar = function(name) return cvars[tostring(name):lower()] or "0" end
	SetCVar = function(name, value)
		name = tostring(name):lower()
		if name == "threatshownumeric" then writes = writes + 1 end
		cvars[name] = tostring(value)
	end
	C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.db.enabled, ns.db.handleFrames = true, true
ns.db.savedCVars = ns.db.savedCVars or {}

local fight = false
InCombatLockdown = function() return fight end
UnitAffectingCombat = function() return fight end
UnitExists = function() return false end
ns.db.calmTime = 0
local now = 1000
GetTime = function() return now end

local KEY, FOCUS = "unitPartTargetThreatPercent", "unitPartFocusThreatPercent"
local page = true
local pageOn = ns.PageOn
ns.PageOn = function(key, ...) if key == "showInUnits" then return page end return pageOn(key, ...) end
local over
ns.StyleOverride = function(key) if key == KEY then return over end end

local function Up(name, what) return (frames[name][what]._alpha or 1) > 0.5 end
local function Settle()
	ns.ApplyUnitFrameParts()
	-- (A part by more than Always fades: run its loop out.)
	local FRAMES
	for i = 1, 30 do
		local name, value = debug.getupvalue(ns.HoldUnitParts, i)
		if not name then break end
		if name == "FRAMES" then FRAMES = value end
	end
	for _ = 1, 10 do FRAMES.StepFades(5) end
	return FRAMES
end
local function Set(c)
	ns.db[KEY] = c.row == "always"
	ns.db.combatShow[KEY] = c.row == "combat" or nil
	ns.db.frameRules = ns.db.frameRules or {}
	ns.db.frameRules[KEY] = c.row == "rule" and "combat" or nil
	over = c.row == "stylehide" and "hide" or c.row == "styleshow" and "show" or nil
	ns.db.unitPartTargetThreat = c.threat == "on"
	ns.db.unitPartFocusThreat = true
	ns.db.unitPartsFocusSame = c.focus == "same"
	page, fight = c.page == "on", c.fight == "yes"
	now = now + 100
end
local function Clean(yours)
	Set({ row = "unused", threat = "on", focus = "same", page = "on", fight = "no" })
	Settle()
	ns.db.savedCVars.threatShowNumeric = nil
	cvars.threatshownumeric = yours
end

local function Expect(c)
	local used = c.page == "on" and c.row ~= "unused"
	local setting = (used and c.row ~= "stylehide") and "1" or c.yours
	local threat = c.page == "off" or c.threat == "on"
	local own
	if c.row == "always" or c.row == "styleshow" then own = true
	elseif c.row == "combat" or c.row == "rule" then own = c.fight == "yes"
	else own = false end
	local function Shown(on) return setting == "1" and on end
	local number = Shown(used and own or not used and threat)
	local focus
	if c.focus == "same" then focus = number
	else focus = c.yours == "1" end -- (its own Threat row on, its percent row unused)
	return ("setting %s, target %s%s, focus %s"):format(setting, number and "number" or "none", threat and "+glow" or "",
		focus and "number" or "none")
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "threat-percent",
	fixed = { client = client },
	dims = {
		{ "row", { "unused", "always", "combat", "rule", "stylehide", "styleshow" } },
		{ "threat", { "on", "off" } },
		{ "yours", { "0", "1" } },
		{ "focus", { "same", "own" } },
		{ "fight", { "no", "yes" } },
		{ "page", { "on", "off" } },
	},
	cell = function(c)
		Clean(c.yours)
		Set(c)
		Settle()
		local setting = cvars.threatshownumeric
		local function Number(name) return setting == "1" and Up(name, "number") end
		local out = ("setting %s, target %s%s, focus %s"):format(setting, Number("TargetFrame") and "number" or "none",
			Up("TargetFrame", "glow") and "+glow" or "", Number("FocusFrame") and "number" or "none")
		Clean(c.yours)
		return out
	end,
	expect = Expect,
})

local fails = cells.fails or 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local BASE = { row = "unused", threat = "on", focus = "same", page = "on", fight = "no" }
local function With(changes)
	local c = {}
	for k, v in pairs(BASE) do c[k] = v end
	for k, v in pairs(changes or {}) do c[k] = v end
	Set(c)
	return Settle()
end

Check("the rows start unticked", ns.DEFAULTS[KEY] == false and ns.DEFAULTS[FOCUS] == false)
for _, yours in ipairs({ "0", "1" }) do
	Clean(yours)
	With({ row = "always" })
	Check("on, yours " .. yours, cvars.threatshownumeric == "1")
	With()
	Check("let go: yours back, " .. yours, cvars.threatshownumeric == yours, cvars.threatshownumeric)
end
Clean("0")
local FRAMES = With()
Check("an unused row keeps no loop awake", FRAMES.dynamic == false)
writes = 0
With() With({ fight = "yes" }) With()
Check("unused: the setting never written", writes == 0, writes)
With({ row = "combat" })
Check("in use: written once", writes == 1, writes)
for _ = 1, 5 do With({ row = "combat", fight = "yes" }) With({ row = "combat" }) end
Check("five fights: not written again", writes == 1, writes)
Check("in use by more than Always: its loop runs", FRAMES.dynamic == true)

-- Your own change while ours is on stands.
Clean("0")
With({ row = "always" })
C_CVar.SetCVar("threatShowNumeric", "0")
if ns.heldCVarCheck then ns.heldCVarCheck("threatShowNumeric") end
With({ row = "always" })
Check("you turned it off yourself: left off", cvars.threatshownumeric == "0", cvars.threatshownumeric)

-- The addon off: let go.
Clean("0")
With({ row = "always" })
ns.db.enabled = false
Settle()
Check("Cinematic off: yours back", cvars.threatshownumeric == "0")
ns.db.enabled = true

-- Same as target unticked: the focus starts as the target has it.
Clean("0")
With({ row = "always" })
ns.db[FOCUS] = false
ns.CopyTargetParts("Focus", { "Name", "Threat", "ThreatPercent" })
Check("Same as target unticked: the focus's row starts as the target's", ns.db[FOCUS] == true, ns.db[FOCUS])
ns.db[FOCUS] = false
ns.db.unitPartFocusName = false
ns.CopyTargetParts("Focus", { "Name", "Threat", "ThreatPercent" })
Check("a focus with choices of its own is left as it is", ns.db[FOCUS] == false)
ns.db.unitPartFocusName = true

-- The Why window: no line of its own while unused.
local function Why()
	for _, part in ipairs(ns.UnitPartsWhy("TargetFrame")) do if part.part == "ThreatPercent" then return part end end
end
Clean("0")
Check("Why: no line while unused", Why() == nil)
With({ row = "combat" })
Check("Why: hidden out of a fight", Why() ~= nil and Why().hidden == true)

-- What it costs: a whole pass with the row unused and in use.
for _, row in ipairs({ "unused", "always" }) do
	Clean("0")
	With({ row = row })
	local all = os.clock()
	for _ = 1, 5000 do ns.ApplyUnitFrameParts() end
	all = os.clock() - all
	local part = os.clock()
	for _ = 1, 5000 do FRAMES.ThreatNumbers(true) end
	part = os.clock() - part
	collectgarbage("collect") collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 1000 do FRAMES.ThreatNumbers(true) end
	print(("cost, row %s: a pass %.1f us, of it the threat percent %.1f us, %.0f bytes of garbage"):format(row, all / 5000 * 1e6,
		part / 5000 * 1e6, (collectgarbage("count") - before) * 1024 / 1000))
	collectgarbage("restart")
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

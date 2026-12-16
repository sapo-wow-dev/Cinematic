-- Names over heads: the pixel measure a name is sized by (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-15-name-measure-order.md):
--   python -I Tools/offline/run.py Tools/offline/namemeasurematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/namemeasurematrix.lua --base <ref>
-- The REAL draw (OwnName > DrawName), a name text on a plate, in the state the
-- text is in as it is drawn: how the game would scale it (ignoring its plate's
-- scale or not, its own scale) and the plate's scale. The outcome is the
-- measure the name is sized by (text.pxPer) against what it really draws at:
-- 1.00 right, 1.56 = Forever's measure taken before the counter set the text's
-- scale (the user's q3b87 run, 2026-12-15: pxPer 28 for a name drawn at 16 px).
-- Retail's text is set to the UI's scale after the measure and keeps its own
-- rule, so its cells are the same before and after.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local UI = 0.64
UIParent.GetEffectiveScale = function() return UI end
GetPhysicalScreenSize = function() return 1024, 768 end
GetTime = function() return 100 end
InCombatLockdown = function() return false end

local byUnit = {}
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
C_NamePlate.GetNamePlates = function()
	local list = {}
	for _, plate in pairs(byUnit) do list[#list + 1] = plate end
	return list
end
UnitName = function(unit) return "Unit " .. tostring(unit) end
ns.Reachable = function() return true end
ns.namesTestNoSight = true
ns.db.styleGeneral, ns.db.plateNameStyle, ns.db.handleNames = true, true, true
ns.StyleOn = function() return true end
ns.GameOwnsObjectPlate = function() return false end
ns.db.plateNameSizeBy, ns.db.plateNameFarStep = "fixed", 1
if ns.PlateNameZoom then ns.PlateNameZoom(4) end

-- A plate whose effective scale we set, with a unit frame whose name text we draw over.
local plateScale = UI
local function NewPlate()
	return { GetAlpha = function() return 1 end, IsVisible = function() return true end,
		IsShown = function() return true end, IsForbidden = function() return false end,
		GetEffectiveScale = function() return plateScale end, _children = {}, _regions = {} }
end
-- The game's scale model on a font string: ignoring its parent, its effective
-- scale is its own; else its plate's times its own.
local function Model(text)
	if text.modelled then return end
	text.modelled, text.set, text.ignore = true, 1, false
	function text:SetScale(s) self.set = s end
	function text:GetScale() return self.set end
	function text:SetIgnoreParentScale(on) self.ignore = on end
	function text:GetEffectiveScale() return self.ignore and self.set or plateScale * self.set end
end

local n = 0
local frame = wow.CreateFrame("Button")
frame.name = frame:CreateFontString()
frame.name:SetText("game name")
local plate = NewPlate()
n = n + 1
local unit = "nameplate" .. n
plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, unit, unit
frame:SetParent(plate)
byUnit[unit] = plate
wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
local function Draw()
	ns.SetPlateBody(plate, 1, 0, nil, nil, 0) -- (the plate full again: the next call is a change)
	ns.SetPlateBody(plate, 0, 1, nil, nil, 0)
end

-- (Drawn once, so the text exists; the font's pixels per unit of size read off it.)
plateScale = UI
Draw()
local text = ns.PlateNameText(plate)
assert(text, "no name text drawn")
Model(text)
ns.HidePlateOwnName(frame)

-- States: the text's scale as it comes to the draw, against its plate's.
--   fresh:      not ignoring, scale 1, on a plate the game has not scaled down yet (1.0)
--   ignoring1:  ignoring, own scale 1 (the counter not run since it was last hidden), plate at 1.0
--   settled:    ignoring, own scale 0.64: the counter's own end state
--   small:      not ignoring, a plate the game made smaller (0.5 of the UI's): no counter
local STATES = {
	fresh = { plate = 1.0, ignore = false, set = 1, counter = nil },
	ignoring1 = { plate = 1.0, ignore = true, set = 1, counter = true },
	settled = { plate = 1.0, ignore = true, set = UI, counter = true },
	small = { plate = UI * 0.5, ignore = false, set = 1, counter = nil },
}

Matrix.Run({
	name = client == "retail" and "name-measure-retail" or "name-measure",
	fixed = { client = client },
	dims = { { "state", client == "retail" and { "fresh", "small" } or { "fresh", "ignoring1", "settled", "small" } },
			-- when: "direct" a first measure; "parked" drawn once at another plate scale, parked (shown at
			-- alpha 0), the plate's scale changing while parked, then revealed: measured again on the
			-- reveal (PlateParts' OwnName), not kept from before the park (2026-12-16 plan).
			{ "when", { "direct", "parked" } } },
	cell = function(c)
		local s = STATES[c.state]
		ns.HidePlateOwnName(frame)
		-- (A first measure: forgotten here too, so the old code's hide, which kept it, gives the same cell.)
		if c.when == "direct" then
			text.pxPer, text.px, text.scaleRatio, text.pxAt = nil, nil, nil, nil
		else
			-- (Drawn once at the opposite scale and parked, its measure left as it is.)
			plateScale = s.plate == 1.0 and UI * 0.5 or 1.0
			text.ignore, text.set, text.counterIgnore = false, 1, nil
			pcall(Draw)
			ns.HidePlateOwnName(frame)
			if text.drawn ~= false then return "not parked" end
			if not text:IsShown() then return "hidden, not parked" end
		end
		plateScale = s.plate
		text.ignore, text.set, text.counterIgnore = s.ignore, s.set, s.counter
		local ok, err = pcall(Draw)
		if not ok then return "error: " .. tostring(err) end
		local t = ns.PlateNameText(plate)
		if not (t and t.pxPer and t.pxBase) then return "no measure" end
		-- (What the name really draws at: its font's pixels at the scale it ends at.)
		local drawn = t.pxBase * t:GetEffectiveScale()
		return ("pxPer %.2f of drawn"):format(t.pxPer / drawn)
	end,
	-- Right: the measure is what the name draws at, in every state. (Retail
	-- measures before it sets the text's scale and keeps that: its own rule.)
	expect = function(c)
		-- (Retail never ignores its plate's scale; its text is scaled to the UI's
		-- right after the measure (Fixed size), the measure taken on the plate's
		-- scale as before: unchanged by this fix, pinned as it is.)
		if client == "retail" then return c.state == "fresh" and "pxPer 1.56 of drawn" or "pxPer 1.00 of drawn" end
		return "pxPer 1.00 of drawn"
	end,
})
-- luacheck: pop

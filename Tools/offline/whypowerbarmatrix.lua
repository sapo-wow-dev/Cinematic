-- The Why window's Personal resource bar row: on screen or not, every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-why-power-bar.md):
--   python -I Tools/offline/run.py Tools/offline/whypowerbarmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/whypowerbarmatrix.lua --base <ref>
-- The row's entry is a stand-in with no size (CinematicPersonalPower), so the window
-- said NOT ON SCREEN with the bar up (a player's picture, 2026-11-25). bar: the game's
-- power bar shown, hidden, or none made; place=secret: its place can't be read, as in
-- fights on WoW Forever; row: the row up or faded out. Each cell: whether the row
-- counts as on screen, and whose place it gives (none when it can't be read).
-- Retail's Cine Mana Bar row (CinematicPersonalMana) has a stand-in too: same cells.

local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })

-- luacheck: push ignore 111 112 113 121 122 212
local display
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	display = CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
	display:SetSize(200, 40)
	display:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
	display:Show()
	for _, key in ipairs({ "UnitFrame", "healthBar", "HealthBarsContainer", "AlternatePowerBar", "ClassFrameContainer",
		"powerBar", "classPowerBar", "PowerBar" }) do display[key] = false end
	rawset(_G, "NamePlateDriverFrame", false)
	-- (The stand-in's game has the display switched off.)
	local Was = GetCVar
	GetCVar = function(name, ...) if name == "nameplateShowSelf" then return "1" end return Was(name, ...) end
end)
issecretvalue = function(value) return rawequal(value, SECRET) end
assert(ns.PersonalDisplayOn(), "the personal resource display is off")
-- luacheck: pop

local NAMES = { prdpower = "CinematicPersonalPower", prdmana = "CinematicPersonalMana" }
local manaBar
ns.PersonalManaBar = function() return manaBar end
local function Cell(c)
	local standIn = rawget(_G, NAMES[c.which])
	if not standIn then return "no row" end
	-- (A display of its own each time: what was found in the last cell is looked for again.)
	display = CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
	display:SetSize(200, 40)
	display:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -300)
	for _, key in ipairs({ "UnitFrame", "healthBar", "HealthBarsContainer", "AlternatePowerBar", "ClassFrameContainer",
		"powerBar", "classPowerBar", "PowerBar" }) do display[key] = false end
	display:SetShown(c.display == "shown")
	manaBar = nil
	if c.bar ~= "none" then
		local bar = CreateFrame("StatusBar", nil, display)
		bar:SetSize(200, 10)
		bar:SetPoint("BOTTOMLEFT", display, "BOTTOMLEFT", 0, 0)
		bar:SetShown(c.bar == "shown")
		bar:SetAlpha(c.row == "up" and 1 or 0)
		if c.place == "secret" then
			rawset(bar, "GetRect", function() return SECRET, SECRET, SECRET, SECRET end)
		end
		if c.which == "prdmana" then manaBar = bar else display.PowerBar = bar end
	end
	local entry = { frame = standIn, name = NAMES[c.which], group = c.which, alpha = c.row == "up" and 1 or 0 }
	ns.managed = { entry }
	local _, first = ns.why.RowEntries()
	local info = first[c.which]
	local ok, left, _, _, height = pcall(ns.why.EntryRect, entry)
	if not ok then return "error " .. tostring(left) end
	return (info and info.onScreen and "on screen" or "not on screen")
		.. (left and (height / standIn:GetEffectiveScale() < 20 and ", the bar's place" or ", the display's place") or "")
end

local cells = Matrix.Run({
	name = "why-power-bar",
	fixed = { client = client },
	dims = { { "which", { "prdpower", "prdmana" } }, { "display", { "shown", "hidden" } }, { "bar", { "shown", "hidden", "none" } },
		{ "place", { "clean", "secret" } }, { "row", { "up", "faded" } } },
	cell = Cell,
	pins = {
		{ "", "not on screen" },
		{ "display=shown bar=shown place=clean", "on screen, the bar's place" },
		{ "display=shown bar=shown place=secret", "on screen" },
		-- (A secret place: as every other row, not counted.)
		{ "which=prdmana display=shown bar=shown place=secret", "not on screen" },
		{ "client=forever which=prdmana", "no row" },
	},
})
os.exit((cells.fails or 0) == 0 and 0 or 1)

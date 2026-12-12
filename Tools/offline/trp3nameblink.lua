-- Total RP 3's own nameplate file against our held plate name (offline):
--   python -I Tools/offline/run.py Tools/offline/trp3nameblink.lua < /dev/null
-- A player, 2026-12-12 (Forever): the game's plate name, in TRP3's color, blinks
-- over ours as the mouse goes onto a roleplayer. The game repaints every
-- plate's name on UPDATE_MOUSEOVER_UNIT (CompactUnitFrame_UpdateName:
-- SetVertexColor with no alpha); TRP3's hook on it puts its own color back,
-- alpha 1 with it, over the 0 we hold the name at.
-- Runs the installed TRP3's real NamePlatesBlizzard.lua; SKIP without it.
-- Checked: a held name stays at 0 right after the game's repaint and after
-- TRP3's own update of the plate, with and without its color. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local PATH = "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/totalRP3/"
	.. "Modules/NamePlates/NamePlatesBlizzard.lua"
local file = loadfile(PATH)
if not file then return print("SKIP Total RP 3 isn't installed for Forever") end
local wow = dofile("Tools/offline/wow.lua")
wow.Install("forever")
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local now = 100
GetTime = function() return now end
ns.Reachable = function() return true end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. detail .. ")") or ""))
end

-- A widget as the game's: its methods on the metatable (TRP3 calls those past
-- its hooks), its color's alpha its alpha. A color set with no alpha: keepAlpha
-- says whether it stays (what the game does isn't known yet: run "blink").
local keepAlpha = true
local M = {}
function M:GetAlpha() return self.a end
function M:SetAlpha(a) self.a = a end
function M:SetVertexColor(r, g, b, a)
	self.r, self.g, self.b = r, g, b
	if a ~= nil then self.a = a elseif not keepAlpha then self.a = 1 end
end
M.SetStatusBarColor = M.SetVertexColor
function M:GetVertexColor() return self.r, self.g, self.b, self.a end
M.GetStatusBarColor = M.GetVertexColor
function M:SetText(t) self.text = t end
M.SetFormattedText = M.SetText
function M:GetText() return self.text end
function M:IsTruncated() return false end
function M:SetShown(s) self.shown = s and true or false end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:IsShown() return self.shown end
for _, name in ipairs({ "SetFontObject", "ClearAllPoints", "SetPoint", "SetTextHeight", "SetSize" }) do
	M[name] = function() end
end
local function Widget() return setmetatable({ a = 1, r = 1, g = 1, b = 1, shown = true }, { __index = M }) end
M.CreateFontString, M.CreateTexture = Widget, Widget
function M.ShouldShowName() return true end
hooksecurefunc = function(a, b, c)
	local tbl, name, fn = a, b, c
	if type(a) == "string" then tbl, name, fn = _G, a, b end
	local orig = tbl[name]
	tbl[name] = function(...)
		local r = { orig(...) }
		fn(...)
		return unpack(r)
	end
end
canaccessvalue = function() return true end

local plates = {}
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function() return plates end
NamePlateDriverFrame = { OnNamePlateCreated = function() end, UpdateNamePlateOptions = function() end }
NamePlateSetupOptions, NamePlateConstants = { unitNameAnchorStyle = 1 }, { NAME_ANCHOR_STYLES = { InsideHealthBar = 2 } }
TRP3_CVarCache, TRP3_CVarConstants = { RegisterCallback = function() end }, {}
TRP3_NamePlates = { RegisterCallback = function() end }
TRP3_NamePlatesSettings = {}
TRP3_NamePlatesUtil = { IsNameOnlyModeEnabled = function() return true end, IsSubtextDisabled = function() return true end }
local api = { loc = {}, Colors = { Grey = { GetRGBA = function() return 1, 1, 1, 1 end } },
	module = { registerModule = function() end, status = {} } }
TRP3_API, TRP3_Addon = api, {}
file("totalRP3", api)
local trp = TRP3_BlizzardNamePlates
wow.Fire("ADDON_LOADED", "totalRP3")
trp:OnModuleEnable()

local function Plate(unit)
	local plate = Widget()
	local u = Widget()
	u.unit, u.name, u.healthBar, u.CastBarsContainer = unit, Widget(), Widget(), Widget()
	u.CastBarsContainer.castBar = Widget()
	plate.UnitFrame, plate.SetUnit, plate.ClearUnit = u, function() end, function() end
	plates[#plates + 1] = plate
	trp:OnNamePlateCreated(plate)
	plate:SetUnit(unit)
	return plate, u
end
-- (The game's name repaint as the mouse moves: CompactUnitFrame_UpdateName.)
local function GameRepaint(u)
	u.name:SetText("Zsendoria")
	u.name:SetVertexColor(0.5, 0.5, 1)
end
local PINK = { r = 0.96, g = 0.55, b = 0.73, a = 1 }
local rpPlate, rp = Plate("nameplate1")
local _, plain = Plate("nameplate2")
trp:OnNamePlateDataUpdated(nil, rpPlate, "nameplate1", { isPlayerUnit = true, name = "Zsendoria Wyldhart",
	shouldColorName = true, color = PINK })
Check("1 TRP3's color on its name", rp.name.r == PINK.r)
for _, u in ipairs({ rp, plain }) do ns.platePartsKept.Fade(u.name, 0, false, u) end
Check("2 both names held at 0", rp.name.a == 0 and plain.name.a == 0)
GameRepaint(rp)
GameRepaint(plain)
Check("3 the mouse moves: a roleplayer's held name stays hidden", rp.name.a == 0, ("alpha %.2f"):format(rp.name.a))
Check("4 ...a name TRP3 doesn't color too", plain.name.a == 0, ("alpha %.2f"):format(plain.name.a))
ns.platePartsKept.SweepNow()
Check("5 the half-second sweep hides it again", rp.name.a == 0)
trp:UpdateNamePlate(rpPlate)
Check("6 TRP3 updates the plate itself: stays hidden", rp.name.a == 0, ("alpha %.2f"):format(rp.name.a))
ns.platePartsKept.Fade(rp.name, 1, false, rp)
GameRepaint(rp)
Check("7 let go: TRP3's name shows in its color", rp.name.a == 1 and rp.name.r == PINK.r)
-- A name faded part way keeps that, not all or nothing.
ns.platePartsKept.Fade(rp.name, 0.3, false, rp)
GameRepaint(rp)
Check("8 held part way: stays there", math.abs(rp.name.a - 0.3) < 1e-6, ("alpha %.2f"):format(rp.name.a))
-- The test's before half: the hold off, the bug back.
ns.platePartsKept.Fade(rp.name, 0, false, rp)
ns.trp3NameHoldOff = true
GameRepaint(rp)
Check("9 the hold off (the in-game test's before half): TRP3's name is back", rp.name.a == 1)
ns.trp3NameHoldOff = nil
-- A pooled plate given its next unit: the name hooked once.
local sets = 0
local real = M.SetAlpha
M.SetAlpha = function(self, a) sets = sets + 1 real(self, a) end
for _ = 1, 5 do rpPlate:SetUnit("nameplate1") end
sets = 0
GameRepaint(rp)
Check("10 five units later: put back once a repaint", sets == 1, sets .. " SetAlpha")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)

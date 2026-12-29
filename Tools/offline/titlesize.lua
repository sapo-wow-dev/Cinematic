-- A title (or guild) stays its name's size (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/titlesize.lua forever
-- The user's two screenshots, 2026-12-15 (Myizz Luckycatch, Superior
-- Fisherman): the title bigger than the name in one, smaller in the other.
-- Plates/PlateParts.lua's per-frame watch sizes a name again by itself (28
-- yards from you crossed, the camera's zoom, its row changed), and the line
-- under it (PlateGuild.lua), which copies the name's font, kept the old size
-- till its plate was next laid out.
-- Checked, through the watch's own OnUpdate: going far from the camera and
-- back, with the second line's Size at 100% and at 80%; zooming with Size by
-- Zoom; a row change. After each: name and title sizes in step, and the name
-- really did change size. And nothing resized: the title not drawn again.
-- PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local clock, near, cameraZoom = 100, true, 5
GetTime = function() return clock end
CheckInteractDistance = function() return near end
-- (Far names go by the camera since 2026-12-25, read off the plate's scale: 2% smaller at the far end.)
local FAR_CVARS = { nameplateMinScale = "0.98", nameplateMaxScale = "1", nameplateMinScaleDistance = "0", nameplateMaxScaleDistance = "0" }
local realGet = GetCVar
GetCVar = function(name) return FAR_CVARS[name] or realGet(name) end
GetCameraZoom = function() return cameraZoom end
InCombatLockdown = function() return false end
GetPhysicalScreenSize = function() return 2560, 1440 end
-- (A font family that says the height it was made at, as the game's does.)
CreateFontFamily = function(_, members)
	local family = {}
	function family.GetFont() return members[1].file, members[1].height, members[1].flags end
	function family.GetFontObjectForAlphabet() return family end
	return family
end
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")

local plate
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "nameplate1" and plate or nil end
C_NamePlate.GetNamePlates = function() return { plate } end
UnitName = function() return "Myizz Luckycatch" end
UnitGUID = function(unit) return "Player-1-" .. tostring(unit) end
GetGuildInfo = function() return "Superior Fisherman" end
-- luacheck: pop
ns.Reachable = function() return true end
ns.namesTestNoSight = true
ns.db.styleGeneral, ns.db.plateNameStyle, ns.db.handleNames = true, true, true
ns.db.plateNameMinPx = 8 -- (a picked one, so far names step down here: names draw ~8.5 px in this stand-in)
ns.StyleOn = function() return true end
ns.GameOwnsObjectPlate = function() return false end
ns.plateGuildLevel = 1

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- The watch's frame, from the function that shows it.
local watch
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.WatchFarNames, i)
	if not name then break end
	if name == "farWatch" then watch = value end
end
local OnUpdate = watch and watch:GetScript("OnUpdate")
Check(type(OnUpdate) == "function", "the names' per-frame watch found")
if failed > 0 then return print(failed .. " FAILED") end
local function Wait(seconds)
	for _ = 1, math.ceil(seconds / 0.05) do
		clock = clock + 0.05
		OnUpdate(watch, 0.05)
	end
end

-- A plate whose texts keep the font they're given.
local fontSets = setmetatable({}, { __mode = "k" })
local function RealFont(text, size)
	local object, file, height, flags = nil, "Fonts\\FRIZQT__.TTF", size, ""
	local function Set(_, newFile, newHeight, newFlags)
		file, height, flags = newFile, newHeight, newFlags or ""
		fontSets[text] = (fontSets[text] or 0) + 1
		return true
	end
	rawset(text, "GetFont", function() return file, height, flags end)
	rawset(text, "GetFontObject", function() return object end)
	rawset(text, "SetFont", Set)
	rawset(text, "SetTextHeight", function(_, newHeight) height = newHeight end)
	rawset(text, "SetFontObject", function(_, newObject)
		object = newObject
		Set(nil, newObject:GetFont())
	end)
	return text
end
local frame = wow.CreateFrame("Button")
frame.name = RealFont(frame:CreateFontString(), 14)
frame.name:SetText("game name")
local Make = frame.CreateFontString
rawset(frame, "CreateFontString", function(...) return RealFont(Make(...), 14) end)
plate = { GetAlpha = function() return 1 end, IsVisible = function() return true end,
	IsShown = function() return true end, IsForbidden = function() return false end, _children = {}, _regions = {},
	GetScale = function() return UIParent:GetEffectiveScale() * (near and 0.998 or 0.985) end,
	UnitFrame = frame, namePlateUnitToken = "nameplate1" }
frame.unit = "nameplate1"
frame:SetParent(plate)
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
ns.SetPlateBody(plate, 0, 1, nil, nil, 0)
Wait(2)

local function Sizes()
	local name, title = ns.PlateNameText(plate), ns.PlateLine2Text(plate)
	if not (name and title) then return nil end
	return select(2, name:GetFont()), select(2, title:GetFont())
end
local name0, title0 = Sizes()
Check(name0 ~= nil, "setup: our name and the line under it both drawn")
if not name0 then return print(failed .. " FAILED") end

-- One change: the name must have moved, the title be share of it.
local share = 1
local function Step(what, Change)
	local before = Sizes()
	Change()
	Wait(2)
	local name, title = Sizes()
	Check(math.abs(name - before) > 0.3, ("%s: the name changed size (%.1f to %.1f)"):format(what, before, name))
	Check(math.abs(title - name * share) < 0.06, ("%s: the title is %d%% of it (%.1f of %.1f)"):format(what, share * 100,
		title, name))
end

Check(math.abs(title0 - name0) < 0.06, ("at first: the title is the name's size (%.1f of %.1f)"):format(title0, name0))
local function Out() near = false end
local function In() near = true end
if client ~= "retail" then
	Step("far from the camera", Out)
	Step("near again", In)
end

-- The second line's own Size: its share of the name kept too.
local Value = ns.NameLookValue
ns.NameLookValue = function(row, setting)
	if setting == "Line2Size" then return 0.8 end
	return Value(row, setting)
end
share = 0.8
ns.RefreshPlateNameStyle()
if client ~= "retail" then
	Step("second line at 80%, far from the camera", Out)
	Step("second line at 80%, back within", In)
end
ns.NameLookValue, share = Value, 1

if client ~= "retail" then
	ns.db.plateNameSizeBy = "zoom"
	ns.RefreshPlateNameStyle()
	Wait(1)
	Step("Size by Zoom, zoomed out", function() cameraZoom = 12 end)
	Step("Size by Zoom, zoomed in", function() cameraZoom = 2 end)
end

-- Its look marked changed with no layout of its plate: the watch's quarter
-- second pass draws the name anew, so the title too.
Step("its row's Size changed", function()
	ns.NameLookValue = function(row, setting)
		-- (Smaller on retail: its name is at its Max size already, 24 px, and stops there.)
		if setting == "Size" then return client == "retail" and 0.7 or 1.4 end
		return Value(row, setting)
	end
	ns.DirtyPlateName(plate)
end)

-- The Min and Max size settings (the user, 2026-12-16, a title far bigger than
-- its name in CineMode): the name held at a pixel size, the title its share of
-- the name's held size, not of the size it would have been.
local base = ns.NameLookValue
local function Limits(maxPx, minPx)
	ns.NameLookValue = function(row, key)
		if key == "MaxPx" then return maxPx end
		if key == "MinPx" then return minPx end
		return base(row, key)
	end
	ns.RefreshPlateNameStyle()
end
Step("its row's Max size 7", function() Limits(7, 0) end)
Step("its row's Min size 30", function() Limits(0, 30) end)
-- (Both off: the name goes back to its own size, which on retail is the one Min 30
-- raised it to, so it needn't move: the title is checked against it only.)
Limits(0, 0)
Wait(2)
do
	local name, title = Sizes()
	Check(math.abs(title - name) < 0.06, ("Max and Min size off: the title is the name's size (%.1f of %.1f)"):format(title, name))
end

-- The scale on screen (q3ec9, Forever, 2026-12-16): a plate drawn at 0.64 of the
-- UI's, the name's effective scale 0.64 and the title's 1 (same font height, same
-- GetScale, same ignore): the title drew 1.56x its name. The mock's title is made
-- to read as the game's did, its effective scale just its own; after the title is
-- drawn again, the two must match.
do
	local nameText, line = ns.PlateNameText(plate), ns.PlateLine2Text(plate)
	local lineScale = 1
	rawset(nameText, "GetEffectiveScale", function() return 0.64 end)
	-- (The UI's scale 0.64 too, as on the user's: the name's scale chain finds the
	-- name already at it and leaves the title alone.)
	rawset(UIParent, "GetEffectiveScale", function() return 0.64 end)
	rawset(line, "SetScale", function(_, scale) lineScale = scale end)
	rawset(line, "GetScale", function() return lineScale end)
	rawset(line, "GetEffectiveScale", function() return lineScale end)
	ns.NameLookValue = function(row, setting)
		if setting == "Line2Size" then return 0.9 end
		return base(row, setting)
	end
	ns.RefreshPlateNameStyle()
	Wait(2)
	Check(math.abs(line:GetEffectiveScale() / nameText:GetEffectiveScale() - 1) < 0.01,
		("the title is drawn at the name's scale on screen (name %.2f, title %.2f)"):format(nameText:GetEffectiveScale(),
		line:GetEffectiveScale()))
	ns.NameLookValue = base
end

-- Cost: nothing resized, the title's font not set again.
local title = ns.PlateLine2Text(plate)
local sets = fontSets[title]
Wait(5)
Check(fontSets[title] == sets, ("standing still 5 s: the title's font set %d more times"):format(fontSets[title] - sets))

for _, warning in ipairs(wow.warnings) do
	if warning:find("PlateParts") or warning:find("PlateGuild") then print("WARN " .. warning) end
end
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))

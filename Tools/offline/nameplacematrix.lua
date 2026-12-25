-- Where our name and the title under it stand (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/nameplacematrix.lua forever|retail < /dev/null
-- A player, 2026-12-25: names on the NPC's face. WoW Forever: the lowest line on the plate's bottom edge
-- (rule forever.plate.pinned-by-bottom), the name over it; never hung on the game's plate name, whose place
-- goes by plate size and style. Your own Close / Far raise kept as how far you moved it. The name and the line
-- never anchored to each other both ways. Retail: from the game's name, the title under ours, as before.
-- luacheck: push ignore 111 112 113 121 122 432
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
GetTime = function() return 100 end
CheckInteractDistance = function() return true end
GetCameraZoom = function() return 5 end
InCombatLockdown = function() return false end
GetPhysicalScreenSize = function() return 2560, 1440 end
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, why = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. ": " .. tostring(why)) else
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- A text that remembers where it's put.
local function Placed(text)
	local at
	rawset(text, "ClearAllPoints", function() at = nil end)
	rawset(text, "SetPoint", function(_, point, to, toPoint, x, y) at = { point = point, to = to, toPoint = toPoint, x = x, y = y } end)
	rawset(text, "At", function() return at end)
	local file, size, flags = "Fonts\\FRIZQT__.TTF", 14, ""
	rawset(text, "GetFont", function() return file, size, flags end)
	rawset(text, "SetFont", function(_, f, s, o) file, size, flags = f, s, o or "" return true end)
	rawset(text, "SetTextHeight", function(_, s) size = s end)
	rawset(text, "SetFontObject", function(_, object)
		if object and object.GetFont then
			local f, s, o = object:GetFont()
			if f and s then file, size, flags = f, s, o or "" end
		end
	end)
	return text
end
local frame = wow.CreateFrame("Button")
frame.name = Placed(frame:CreateFontString())
frame.name:SetText("Gothor Brumn")
local Make = frame.CreateFontString
rawset(frame, "CreateFontString", function(...) return Placed(Make(...)) end)
frame.unit = "nameplate1"
local plate = { GetAlpha = function() return 1 end, IsVisible = function() return true end, IsShown = function() return true end,
	IsForbidden = function() return false end, _children = {}, _regions = {}, UnitFrame = frame, namePlateUnitToken = "nameplate1" }
frame:SetParent(plate)
local guild = "Armorers"
C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "nameplate1" and plate or nil end
C_NamePlate.GetNamePlates = function() return { plate } end
UnitName = function() return "Gothor Brumn" end
UnitGUID = function() return "Player-1-1" end
UnitIsPlayer = function() return true end
GetGuildInfo = function() return guild end
ns.Reachable = function() return true end
ns.namesTestNoSight = true
ns.db.styleGeneral, ns.db.plateNameStyle, ns.db.handleNames = true, true, true
ns.StyleOn = function() return true end
ns.GameOwnsObjectPlate = function() return false end
ns.plateGuildLevel = 1
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")

local function Lay(share)
	ns.DirtyPlateName(plate)
	ns.SetPlateBody(plate, 0, share or 1, nil, nil, 0)
	ns.ApplyPlateNow(plate)
	return ns.PlateNameText(plate), ns.PlateLine2Text(plate)
end
local function Where(text)
	local at = text and text.At()
	return at and ("%s to %s %s, %s"):format(at.point, at.to == frame and "the unit frame's" or at.to == frame.name and "the game name's"
		or "another's", at.toPoint, tostring(at.y)) or "nowhere"
end

if client == "retail" then
	local name, line = Lay()
	Check(name and name.At().to == frame.name, "retail: the name from the game's name: " .. Where(name))
	Check(line and line.At().to == name and line.At().point == "TOP", "retail: the title hangs under it")
else
	guild = nil
	ns.plateGuildLevel = 0
	ns.RefreshPlateGuilds()
	local name, line = Lay()
	Check(name and name.At().to == frame and name.At().toPoint == "BOTTOM" and name.At().y == 0 and not line,
		"no title: the name on the plate's bottom edge: " .. Where(name))
	-- A title or guild under it.
	guild, ns.plateGuildLevel = "Armorers", 1
	wow.Fire("UNIT_NAME_UPDATE", "nameplate1")
	name, line = Lay()
	local _, high = nil, nil
	if line then _, high = line:GetFont() end
	Check(line and line.At().to == frame and line.At().point == "BOTTOM" and line.At().y == 0,
		"a line under it: on the edge itself: " .. Where(line))
	Check(high and name.At().to == frame and math.abs(name.At().y - (high + 1)) < 0.11,
		"the name over it, a line up: " .. Where(name) .. ", the line " .. tostring(high) .. " high")
	-- The guild row fading: lifted by as much as it shows.
	ns.plateGuildLevel = 0.5
	ns.RefreshPlateGuilds()
	Check(high and math.abs(name.At().y - (high + 1) / 2) < 0.11, "half faded in: half the lift: " .. Where(name))
	ns.plateGuildLevel = 0
	ns.RefreshPlateGuilds()
	Check(name.At().y == 0, "faded out: the name on the edge again: " .. Where(name))
	-- Yours kept: moved by as much as you moved it, at any plate size.
	ns.db.plateNameCloseY, ns.db.plateNameFarY = ns.DEFAULTS.plateNameCloseY + 12, ns.DEFAULTS.plateNameFarY + 12
	name = Lay()
	local ui = UIParent:GetEffectiveScale()
	Check(math.abs(name.At().y - 12 * 0.64 / ui) <= 0.51, "your own height, 12 up from the usual: " .. Where(name))
	ns.plateGuildLevel = 1
	name, line = Lay()
	Check(line and math.abs(line.At().y - 12 * 0.64 / ui) <= 0.51 and name.At().y > line.At().y, "and the line with it: " .. Where(line))
	ns.db.plateNameCloseY, ns.db.plateNameFarY = ns.DEFAULTS.plateNameCloseY, ns.DEFAULTS.plateNameFarY
	-- Nothing hangs on the game's own plate name.
	name, line = Lay()
	Check(name.At().to ~= frame.name and line.At().to ~= frame.name and line.At().to ~= name and name.At().to ~= line,
		"neither hangs on the game's name or on the other")
	-- A plain redraw moves nothing.
	local moves, Set = 0, name.SetPoint
	rawset(name, "SetPoint", function(...) moves = moves + 1 return Set(...) end)
	for _ = 1, 20 do ns.RefreshPlateGuilds() end
	Check(moves == 0, "20 redraws with nothing changed: the name placed 0 times (" .. moves .. ")")
end
print(failed == 0 and "ALL PASS" or failed .. " FAILED")
if failed > 0 then os.exit(1) end
-- luacheck: pop

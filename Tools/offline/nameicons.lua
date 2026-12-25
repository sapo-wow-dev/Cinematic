-- A player's class and role icon in front of their name (Plates/NameIcons.lua; plan Tools/name-icons-plan.md):
--   python -I Tools/offline/run.py Tools/offline/nameicons.lua forever   (and retail)
-- Off by itself; each kind's own; role, class, name; the name never moved; the guild line kept; the crossfade with the
-- bar's icons; an answer the game hides (secret) asked again; the glow and band round all of it; a pooled unit frame;
-- the cost of a plate laid out, off and on.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
local who, byUnit = {}, {}
local classReads = 0
local function Install()
	issecretvalue = function(value) return value == SECRET end
	InCombatLockdown = function() return false end
	CLASS_ICON_TCOORDS = { MAGE = { 0.25, 0.5, 0, 0.25 }, PRIEST = { 0.5, 0.75, 0.25, 0.5 }, ROGUE = { 0.5, 0.75, 0, 0.25 } }
	UnitIsPlayer = function(unit) return who[unit] and who[unit].player or false end
	UnitClass = function(unit)
		if not who[unit] then return "Druid", "DRUID", 11 end
		classReads = classReads + 1
		return who[unit].class, who[unit].class, 1
	end
	UnitGroupRolesAssigned = function(unit) return who[unit] and who[unit].role or "NONE" end
	UnitCanAttack = function(_, unit) return who[unit] and who[unit].foe or false end
	UnitReaction = function(unit) return who[unit] and (who[unit].foe and 2 or 5) or nil end
	UnitIsFriend = function(_, unit) return who[unit] and not who[unit].foe or false end
	UnitPlayerControlled = UnitIsPlayer
	UnitPlayerOrPetInParty = function(unit) return who[unit] and who[unit].group or false end
	UnitPlayerOrPetInRaid = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitExists = function(unit) return who[unit] ~= nil or unit == "player" end
	UnitName = function(unit) return "Alysse" end
	UnitGUID = function(unit) return (who[unit] and who[unit].player and "Player-1-" or "Creature-0-1-2-3-4-") .. tostring(unit) end
	GetGuildInfo = function(unit) return who[unit] and who[unit].guild end
	C_NamePlate = C_NamePlate or {}
	C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end
	C_NamePlate.GetNamePlates = function()
		local list = {}
		for _, plate in pairs(byUnit) do list[#list + 1] = plate end
		return list
	end
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- luacheck: pop
C_NamePlate.GetNamePlateForUnit = function(unit) return byUnit[unit] end -- luacheck: ignore 122
ns.Reachable = function() return true end
ns.namesTestNoSight = true
ns.StyleOn = function() return true end
ns.GameOwnsObjectPlate = function() return false end
ns.PlateAsleep = function() return false end
ns.PlateKind = function(unit)
	local info = who[unit]
	return info and (info.player and (info.foe and "Enemies" or "Friends") or "FriendlyNPCs") or nil
end
local db = ns.db
db.styleGeneral, db.plateNameStyle, db.handleNames, db.handlePlates, db.handlePlateIcons = true, true, true, true, true
ns.plateGuildLevel = 1

local fails = 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or ""))
end
local n = 0
local function NewFrame()
	local frame = wow.CreateFrame("Button")
	frame.name = frame:CreateFontString()
	frame.name:SetText("game name")
	return frame
end
local function Arrive(info, plate, frame)
	n = n + 1
	local unit = "nameplate" .. n
	who[unit] = info
	plate = plate or { GetAlpha = function() return 1 end, IsVisible = function() return true end, IsShown = function() return true end,
		IsForbidden = function() return false end, _children = {}, _regions = {} }
	frame = frame or NewFrame()
	plate.UnitFrame, plate.namePlateUnitToken, frame.unit = frame, unit, unit
	frame:SetParent(plate)
	byUnit[unit] = plate
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
	return plate, unit
end
local function Leave(plate, unit)
	if client == "forever" then plate.UnitFrame.unit, plate.UnitFrame = nil, nil end
	wow.Fire("NAME_PLATE_UNIT_REMOVED", unit)
	byUnit[unit], plate.UnitFrame, plate.namePlateUnitToken = nil, nil, nil
end
local function Body(plate, body) ns.SetPlateBody(plate, body, 1, nil, nil, 0) end
local function Changed()
	ns.NameRowsChanged()
	ns.RefreshPlateNameStyle()
end
local function Set(key, value) db[key] = value Changed() end
-- (The stand-in keeps neither: where a text's put and its alpha, from here on.)
local function Keep(piece)
	if not piece or rawget(piece, "kept") then return end
	rawset(piece, "kept", {})
	rawset(piece, "SetPoint", function(self, ...) self.kept.point = { ... } end)
	rawset(piece, "SetAlpha", function(self, alpha) self.kept.alpha = alpha end)
end
-- What a plate's icons say: "role class" by the art used, in order.
local function Icons(plate)
	local text = ns.PlateNameIconText(plate)
	local words = text and text:GetText()
	if not words then return "none" end
	local out = {}
	for each in words:gmatch("|T(.-)|t") do out[#out + 1] = each:find("ROLES", 1, true) and "role" or "class" end
	return table.concat(out, " "), text
end

local friend = Arrive({ player = true, class = "MAGE", guild = "Night Watch" })
local mate, mateUnit = Arrive({ player = true, class = "PRIEST", role = "HEALER", group = true })
local dps = Arrive({ player = true, class = "ROGUE", role = "DAMAGER", group = true })
local foe = Arrive({ player = true, class = "ROGUE", foe = true })
local npc = Arrive({})
local all = { friend, mate, dps, foe, npc }
for _, plate in ipairs(all) do Body(plate, 0) end
Check(ns.PlateNameText(friend) ~= nil, "setup: our name's drawn")
local function Now() local out = {} for i, plate in ipairs(all) do out[i] = (Icons(plate)) end return table.concat(out, ", ") end

Check(not ns.NameIconsOn() and Now() == "none, none, none, none, none", "nothing until it's turned on", Now())
local madeOff = 0
for _, plate in ipairs(all) do if ns.NameIconsBox(plate.UnitFrame) then madeOff = madeOff + 1 end end
Check(madeOff == 0, "off: no box for the glow and band")

Set("nameLookFriendsClassIcon", true)
Check(Now() == "class, class, class, none, none", "Friendly players' class: friends and, following them, your group; no enemy, no NPC", Now())
Set("nameLookGroupMembersRoleIcon", "tankheal")
Check(Now() == "class, role class, class, none, none", "Tanks and healers: the healer's role, before the class; not the damage dealer's", Now())
Set("nameLookGroupMembersRoleIcon", "all")
Check(Now() == "class, role class, role class, none, none", "All: every role", Now())
Set("nameLookGroupMembersClassIcon", false)
Check(Now() == "class, role, role, none, none", "a kind's own Off over what it follows", Now())
Set("nameLookGroupMembersClassIcon", nil)
Set("nameLookEnemiesClassIcon", true)
Check(select(1, Icons(foe)) == "class", "enemy players' class")

-- Where they are, and the guild under the name.
local _, text = Icons(friend)
Keep(text)
Changed()
local point, to, other = unpack(text.kept.point or {})
Check(point == "RIGHT" and to == ns.PlateNameText(friend) and other == "LEFT", "held to the name's left edge", tostring(point) .. ">" .. tostring(other))
local line = ns.PlateLine2Text(friend)
Check(line and tostring(line:GetText()):find("Night Watch", 1, true), "the guild stays under the name", line and line:GetText())
local small = text.width
Set("nameLookFriendsIconScale", 2)
Check(select(2, Icons(friend)).width > small * 1.8, "Size 200%: twice as big", small .. " > " .. select(2, Icons(friend)).width)
Set("nameLookFriendsIconScale", nil)

-- A name that ignores its plate's scale (Forever's near names: own scale 0.66, drawn as big as the plate's units):
-- its box by how big it's drawn, not by its own scale (qc80e: the band a third short).
do
	local icon, name = ns.PlateNameIconText(friend), ns.PlateNameText(friend)
	local line = ns.PlateLine2Text(friend)
	local frame = friend.UnitFrame
	local function Scaled(own, drawn, owner)
		rawset(frame, "GetEffectiveScale", function() return owner end)
		for _, text in ipairs({ icon, name, line }) do
			rawset(text, "GetScale", function() return own end)
			rawset(text, "GetEffectiveScale", function() return drawn end)
		end
		return ns.PlateTextScale(name), ns.NameIconsBox(frame).width / icon.width, ns.PlateLine2Box(frame).height
	end
	local s, icons, high = Scaled(0.66, 0.64, 0.64)
	local _, _, plain = Scaled(1, 0.64, 0.64)
	Check(s == 1 and icons == 1 and high == plain, "a scale of its own, drawn as big as the plate: full size", s .. ", " .. icons)
	s, icons = Scaled(0.66, 0.64, 0.768)
	Check(math.abs(s - 0.8333) < 0.001 and math.abs(icons - s) < 0.001, "the plate grown (your target): its box smaller in the plate's units", s)
	s = Scaled(0.5, SECRET, 0.64)
	Check(s == 0.5, "the drawn scale hidden: its own", s)
	for _, text in ipairs({ frame, icon, name, line }) do rawset(text, "GetEffectiveScale", nil) rawset(text, "GetScale", nil) end
end

-- The glow and band.
local function Dress(front)
	local at = {}
	local function Piece() return { SetShown = function() end, SetVertexColor = function() end, ClearAllPoints = function() end, SetColorTexture = function() end,
		SetPoint = function(_, _, _, _, x, y) at.x, at.y = x, y end, SetSize = function(_, w, h) at.w, at.h = w, h end } end
	local values = { Glow = "none", Back = "band", BackAlpha = 1, BackAround = front.around or "both", BackBorder = "none" }
	ns.DressNameParts(nil, { glow = Piece(), back = Piece() }, nil, 100, 20, function(s) return values[s] end, function() return 1, 1, 1 end,
		front.below, front.front)
	return at
end
local F = { width = 40, height = 20, gap = 5 }
local a = Dress({ front = F })
Check(a.w == 145 + 14 and a.h == 26 and a.x == -22.5, "the band goes round icons and name", a.w .. " wide, " .. a.h .. " tall, " .. a.x)
a = Dress({ front = F, below = { width = 60, height = 16, nameHidden = false } })
Check(a.w == 159 and a.h == 37 + 6 and a.y == -8.5, "...and the guild under them", a.w .. " wide, " .. a.h .. " tall, " .. a.y)
a = Dress({ front = F, below = { width = 300, height = 16 } })
Check(a.w == 314 and a.x == 0, "a guild wider than all of it: as wide as the guild", a.w)
a = Dress({ front = F, around = "name" })
Check(a.w == 114 and a.x == 0, "Name only: the name's own box", a.w)

-- The rest of the plate coming in: the name's go first, then the bar's.
db.plateIconAlwaysClassFriendly = true
for _ = 1, 5 do ns.UpdatePlateParts(false, 60, false) end
local function Bar(plate) local icon = ns.PlateIconFrames(plate) Keep(icon) ns.RefreshPlateLook(plate) return icon and icon:IsShown() and icon.kept.alpha or 0 end
local steps, both = {}, 0
for i = 0, 10 do
	Body(friend, i / 10)
	local up = ns.PlateNameIconText(friend)
	local front, bar = up and up.kept.alpha or 0, Bar(friend)
	if front > 0.01 and bar > 0.01 then both = both + 1 end
	steps[#steps + 1] = ("%.1f/%.1f"):format(front, bar)
end
Check(both == 0 and steps[1] == "1.0/0.0" and steps[11] == "0.0/1.0", "name's icons out, then the bar's in, never both", table.concat(steps, " "))
Set("nameLookFriendsClassIcon", nil)
Body(friend, 0)
Body(friend, 0.4)
Check(math.abs(Bar(friend) - 0.4) < 0.01, "no name icons: the bar's fade as before", Bar(friend))
Set("nameLookFriendsClassIcon", true)
Body(friend, 0)

-- An answer the game hides: none now, there once it says.
local hidden = { player = true, class = SECRET, role = SECRET, group = true }
local late = Arrive(hidden)
Body(late, 0)
Check(Icons(late) == "none", "class and role hidden: no icon, no error")
hidden.class, hidden.role = "PRIEST", "TANK"
wow.Fire("PLAYER_REGEN_ENABLED")
Check(Icons(late) == "role class", "there once the game says, as the fight ends", (Icons(late)))

-- The group changes; a plate's next unit; the pool.
who[mateUnit].role = "NONE"
wow.Fire("GROUP_ROSTER_UPDATE")
Check(Icons(mate) == "class", "role gone with the group's change", (Icons(mate)))
Leave(mate, mateUnit)
Check(ns.PlateNameIconText(mate) == nil and not ns.NameHasIcons(mate), "a plate let go of: its icons gone")
local again = NewFrame()
Arrive({ player = true, class = "MAGE" }, mate, again)
Body(mate, 0)
local _, moved = Icons(mate)
Check(moved and moved:GetParent() == again, "another unit frame from the pool: the icons moved onto it")
Set("plateNameStyle", false)
Check(Now() == "none, none, none, none, none", "Name Style off: none", Now())
Set("plateNameStyle", true)
for _, plate in ipairs(all) do Body(plate, 0) end

-- Cost: a plate laid out, 40 times over.
local function Cost()
	collectgarbage("collect")
	collectgarbage("stop")
	local kb, reads, t = collectgarbage("count"), classReads, os.clock()
	for _ = 1, 4000 do ns.ApplyPlateNow(friend) end
	local ms, garbage = (os.clock() - t) * 1000 / 4000, (collectgarbage("count") - kb) * 1024 / 4000
	collectgarbage("restart")
	return ms, garbage, classReads - reads
end
local onMs, onB, onReads = Cost()
for _, key in ipairs({ "nameLookFriendsClassIcon", "nameLookGroupMembersRoleIcon", "nameLookEnemiesClassIcon" }) do db[key] = nil end
Changed()
local offMs, offB, offReads = Cost()
print(("COST a plate laid out: off %.4f ms %.0f B %d class reads, on %.4f ms %.0f B %d"):format(offMs, offB, offReads, onMs, onB, onReads))
Check(onReads == 0 and offReads == 0, "the class isn't asked again while a plate stays")
Check(onB - offB < 200, "on: next to no garbage a plate", ("%.0f B"):format(onB - offB))
for _, warning in ipairs(wow.warnings) do if warning:find("Name") or warning:find("Plate") then fails = fails + 1 print("FAIL warned: " .. warning) end end
print(fails == 0 and "ALL PASS" or fails .. " FAIL")
os.exit(fails == 0 and 0 or 1)

-- A player's class and role icon in front of their name, while a nameplate shows just the name
-- (Tools/name-icons-plan.md): role, class, name, as they sit beside the health bar (PlateParts.lua). Each kind of
-- player's own on Names > Style, Icons: ClassIcon, RoleIcon and IconScale (NameRowLook.lua), all off to start.
-- One text of ours per plate, its right edge held to the name's left: the name never moves, and nothing's measured
-- (WoW Forever won't say where a plate's text is: rule forever.plate.region-restricted). A service NPC's icon is
-- PlateGuild.lua's line, a player's guild too: apart from these, so a player can have both.
-- Cost: off, one kept answer and one table read a plate laid out. On, the class once a player and the role once a group
-- change (PlateParts keeps them), each icon text once; a fade sets only the alpha. Nothing runs by itself.
local _, ns = ...

local GAP = 5 -- (between the icons and the name, as a service NPC's)
local CLASSES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local ROLES = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_PART = { TANK = "RoleTank", HEALER = "RoleHealer", DAMAGER = "RoleDamager" }

local texts = {} -- [plate] = our text
local shares = {} -- [plate] = how far its name shows alone (as PlateGuild's)
local has = {} -- [plate] = its name has icons (kept as the rest of the plate comes in: PlateParts' bar icons wait)

local function Known(value) return not (issecretvalue and issecretvalue(value)) end
local function Wants(role, which)
	return role and (which == "all" or which == "tankheal" and role ~= "DAMAGER") and role or nil
end

-- Whether any kind has icons on; worked out again after a change (ns.NameRowsChanged).
local any
function ns.NameIconsChanged() any = nil end
function ns.NameIconsOn()
	if any == nil then
		any = false
		local db = ns.db or {}
		for _, row in ipairs(ns.NAME_ROWS) do
			local role = db[ns.NameLookKey(row.key, "RoleIcon")]
			if db[ns.NameLookKey(row.key, "ClassIcon")] == true or role ~= nil and role ~= "inherit" and role ~= "none" then
				any = true
				break
			end
		end
	end
	return any
end

-- The icons as words for a text, size units high, how many, how wide and how tall (nil, 0: none). Kept: a name's size changes as you zoom.
local made, count = {}, 0
function ns.NameIconText(class, role, size)
	size = math.max(4, math.floor(size + 0.5))
	local key = (class or "") .. (role or "") .. size
	local kept = made[key]
	if not kept then
		local words, n = "", 0
		local r = role and ns.PLATE_ROLE_COORDS[ROLE_PART[role]]
		if r then
			words, n = ("|T%s:%d:%d:0:0:64:64:%d:%d:%d:%d|t"):format(ROLES, size, size, r[1], r[2], r[3], r[4]), 1
		end
		local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
		if c then
			words = words .. ("|T%s:%d:%d:0:0:256:256:%d:%d:%d:%d|t"):format(CLASSES, size, size, c[1] * 256, c[2] * 256,
				c[3] * 256, c[4] * 256)
			n = n + 1
		end
		if count >= 400 then
			wipe(made)
			count = 0
		end
		kept = { n > 0 and words or nil, n, n * size, size }
		made[key], count = kept, count + 1
	end
	return kept[1], kept[2], kept[3], kept[4]
end
-- Which icons a kind's settings give a player: class, role.
function ns.NameIconsFor(row, class, role)
	return (ns.NameLookValue(row, "ClassIcon")) == true and class or nil, Wants(role, (ns.NameLookValue(row, "RoleIcon")))
end

local function Redress(plate, text, key)
	if text.dressKey == key then return end
	text.dressKey = key
	if ns.RedressPlateName then ns.RedressPlateName(plate.UnitFrame) end
end
local function Hide(plate)
	local text = texts[plate]
	if text and text.drawn then
		-- (Parked at alpha 0, as our name and its line: no first frame after a Show, drawn at the wrong scale.)
		text.drawn = false
		text:SetAlpha(ns.plateNameParkAlpha or 0)
		Redress(plate, text, nil)
	end
end

local function Refresh(plate)
	local share = shares[plate]
	local unitFrame = plate.UnitFrame
	-- (Only beside our own text: with Name Style off names are the game's.)
	local name = share and unitFrame and ns.PlateNameText(plate)
	local unit = name and (plate.namePlateUnitToken or unitFrame.unit)
	if not (unit and ns.NameIconsOn() and ns.NameStyleOn()) then return Hide(plate) end
	local row = ns.NameRowOf(unitFrame, unit)
	local class, role = ns.NameIconsFor(row, ns.PlateUnitClass(plate), ns.PlateUnitRole(plate))
	has[plate] = (class or role) and true or nil
	if not has[plate] then return Hide(plate) end
	local _, high = name:GetFont()
	high = Known(high) and tonumber(high) or 12
	local words, _, width, tall = ns.NameIconText(class, role, high * (tonumber((ns.NameLookValue(row, "IconScale"))) or 1))
	if not words then return Hide(plate) end
	local text = texts[plate]
	if not text then
		text = unitFrame:CreateFontString(nil, "OVERLAY")
		text:SetAlpha(ns.plateNameParkAlpha or 0)
		text:Show()
		texts[plate] = text
	end
	-- (WoW Forever hands a plate another unit frame from its pool: moved onto the one it has now.)
	if text:GetParent() ~= unitFrame then text:SetParent(unitFrame) end
	text:ClearAllPoints()
	text:SetPoint("RIGHT", name, "LEFT", -GAP, 0)
	local object = name.GetFontObject and name:GetFontObject()
	local file, size, flags = name:GetFont()
	if object then text:SetFontObject(object) elseif file then pcall(text.SetFont, text, file, size, flags) end
	-- (At the name's scale, in its own colors: PlateGuild's, an icon's.)
	pcall(ns.DressPlateLine, text, name, nil, nil, row, true)
	text:SetShadowOffset(0, 0)
	text:SetText(words)
	text.width, text.height = width, tall
	text:SetAlpha(share)
	text.drawn, text.shareDrawn = true, share
	Redress(plate, text, words)
end

-- From PlateGuild, each time a plate's laid out: how far its name shows alone (0: not).
function ns.SetPlateNameIcons(plate, share)
	share = share > 0 and share or nil
	if not share and not shares[plate] then return end
	local text = texts[plate]
	local fading = share and text and text.drawn and shares[plate] and text.shareDrawn ~= share
	shares[plate] = share
	if not share then return Hide(plate) end
	if not (text or ns.NameIconsOn()) then return end
	-- (Fading: its alpha alone. Settled, laid out in full.)
	if fading and text:GetParent() == plate.UnitFrame and ns.PlateNameText(plate) then
		text.shareDrawn = share
		text:SetAlpha(share)
		return
	end
	Refresh(plate)
end
-- Its name sized anew (28 yards crossed, the zoom), or its unit's name read late.
function ns.RefreshPlateNameIcons(plate)
	if shares[plate] and (texts[plate] or ns.NameIconsOn()) then Refresh(plate) end
end
-- The group or its roles changed, or a fight ended (an answer hidden in it).
function ns.RefreshAllNameIcons()
	if not ns.NameIconsOn() then return end
	for plate in pairs(shares) do Refresh(plate) end
end
-- The plate has another unit, or none.
function ns.ForgetNameIcons(plate, gone)
	has[plate] = nil
	if gone then
		shares[plate] = nil
		Hide(plate)
	end
end
function ns.NameHasIcons(plate) return has[plate] == true end

-- The icons in front of a plate's name while they show, for its glow and band: how wide and tall, and the gap.
local box = {}
function ns.NameIconsBox(unitFrame)
	local plate = unitFrame and unitFrame.GetParent and unitFrame:GetParent()
	local text = plate and texts[plate]
	if not (text and text.drawn) then return nil end
	local scale = ns.PlateTextScale(text)
	box.width, box.height, box.gap = text.width * scale, text.height * scale, GAP * scale
	return box
end
ns.NAME_ICON_GAP = GAP
-- (For the test, Dev/NameStylePageTest.lua: the text on a plate while it shows.)
function ns.PlateNameIconText(plate)
	local text = texts[plate]
	return text and text.drawn and text or nil
end

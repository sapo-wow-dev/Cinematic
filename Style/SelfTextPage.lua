-- Text on You's quick looks and positions, and what applies them (the Style Studio's frame uses them too,
-- Style/Studio/Frames/FloatingText.lua). The page itself: Style/SelfTextMenu.lua. (SelfTextStyle.lua draws the texts.)
local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L

-- Quick looks: each sets these parts at once.
local LOOKS = {
	{ id = "game", label = L["The game's"], font = "game", edge = "game", size = 1, crit = 1.5, motion = "game" },
	{ id = "clean", label = L["Clean"], font = "rajdhani", edge = "edge", size = 1.1, crit = 1.4, motion = "up" },
	{ id = "bold", label = L["Bold"], font = "lilita", edge = "both", size = 1.25, crit = 1.9, motion = "pop" },
	{ id = "comic", label = L["Comic"], font = "titan", edge = "both", size = 1.2, crit = 2.1, motion = "arc" },
	{ id = "small", label = L["Small"], font = "bebas", edge = "game", size = 0.8, crit = 1.3, motion = "up" },
}
ns.SELF_TEXT_LOOKS = LOOKS
-- Quick positions: each sets Side, Height and Across at once. pic: its tile's
-- picture, where heals, damage and the rest sit (-1 left, 0 over you, 1 right),
-- as over your shoulder (you left of the middle: your free side is left).
local POSITIONS = {
	{ id = "over", label = L["Over you"], side = "over", height = 0, pic = { 0, 0, 0 } },
	{ id = "free", label = L["Free side"], side = "free", height = 0, pic = { -1, -1, -1 } },
	{ id = "split", label = L["Split"], side = "split", height = 0, pic = { 1, -1, 1 } },
	{ id = "lanes", label = L["Lanes"], side = "lanes", height = 0, pic = { -1, 1, 0 } },
	{ id = "high", label = L["High"], side = "over", height = 80, pic = { 0, 0, 0 }, lift = true },
}
ns.SELF_TEXT_POSITIONS = POSITIONS
local LOOK_KEYS = { font = "selfTextFont", edge = "selfTextEdge", size = "selfTextSize", crit = "selfTextCrit",
	motion = "selfTextMotion" }

local page = {}
ns.selfTextPage = page
local function DB() return ns.GetDB() or {} end

-- Puts a kind back to its group's look (every part).
function page.ClearKind(id)
	local db = DB()
	for _, part in ipairs(ns.SELF_TEXT_PARTS) do
		local key = "selfText_" .. id .. part
		db[key] = ns.DEFAULTS[key]
	end
end
function page.ApplyLook(id)
	for _, look in ipairs(LOOKS) do
		if look.id == id then
			local db = DB()
			for part, key in pairs(LOOK_KEYS) do db[key] = look[part] end
			db.selfTextLook = id
			return true
		end
	end
	return false
end

local function PositionOf(id)
	for _, place in ipairs(POSITIONS) do if place.id == id then return place end end
end
function page.ApplyPosition(id)
	local place = PositionOf(id)
	if not place then return false end
	local db = DB()
	db.selfTextSide, db.selfTextHeight, db.selfTextAcross = place.side, place.height, 0
	return true
end
-- (Lit by the settings as they are, not the last click: dragged away from
-- it, or Side changed below, no tile says it's in use.)
function page.PositionOn(id)
	local place, db = PositionOf(id), DB()
	return place ~= nil and (db.selfTextSide or ns.DEFAULTS.selfTextSide) == place.side
		and (db.selfTextHeight or 0) == place.height and (db.selfTextAcross or 0) == 0
end
end) -- (ns.Module "style")

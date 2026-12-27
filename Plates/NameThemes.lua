-- Name themes: a whole look for Name Style's names in one pick, a step
-- under All names (row -> All names -> the name theme -> the game's:
-- NameRowLook.lua). One per main theme, made from its own data
-- (StyleThemes.lua), and a few that stand alone; the Name Style page's old
-- presets are among them (Bold, Subtle; Like the game's names is The
-- game's). db.nameTheme picks one; "main" the main theme's own.
-- Kept out of the main theme's own settings (a main theme never writes it:
-- a name theme picked by hand stays), only in its Undo.
-- Two are offered since 2026-12-25 (the user: "really just want game and
-- cinematic"): Game, which new players start on, and Cinematic. The rest are
-- still drawn for whoever has one, their "Yours" card on the page.

local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)

-- ("main" till 2026-12-25: those from before keep it, Migrations.lua's ns.NameThemeKeepMain.)
ns.DEFAULTS.nameTheme = "game"
-- (The dropped theme you had, once you pick another: its card stays. "none".)
ns.DEFAULTS.nameThemeKept = "none"
-- (Service NPCs' Show as it was before Cinematic turned their names on. "none".)
ns.DEFAULTS.nameServiceShowKept = "none"
-- (Text picked for NPC titles while the theme gives icons: till that theme is picked again.)
ns.DEFAULTS.nameServiceTextOwn = false

-- (A color the way to another: the game's reaction colors pulled toward a
-- theme's own, so they keep their meaning in its palette.)
local function Toward(from, to, share)
	return from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, from[3] + (to[3] - from[3]) * share
end
local function SetColor(look, setting, r, g, b)
	look[setting .. "R"], look[setting .. "G"], look[setting .. "B"] = r, g, b
end

-- Themes with a glow behind names (in their ornament's color), and the
-- flat modern ones with a dark band.
-- (Glow off in every main theme since 2026-11-17: it read as a blob over
-- names and titles. Was fel, void, glade, forge. Lantern keeps its own.)
local GLOW = {}

-- A main theme's names: its small names font (Friz; a slab theme's own, as
-- the themes do for unit frame names), its reaction colors, a grey second
-- line toward its ornament, and its glow or band.
local function FromTheme(theme)
	local s = theme.settings or {}
	local look = { Font = theme.layout == "slab" and s.styleFont or "friz", Hostile = "custom", Neutral = "custom",
		Friendly = "custom", Line2Color = "grey" }
	SetColor(look, "Hostile", Toward({ 1, 0, 0 }, theme.stop or { 1, 0, 0 }, 0.35))
	SetColor(look, "Neutral", Toward({ 1, 1, 0 }, theme.cast or { 1, 1, 0 }, 0.35))
	SetColor(look, "Friendly", Toward({ 0, 1, 0 }, theme.health or { 0, 1, 0 }, 0.45))
	-- (A theme's own names, over what's made from it: nameLook, as NameRowLook's settings.)
	for setting, value in pairs(theme.nameLook or {}) do look[setting] = value end
	if GLOW[theme.key] and theme.ornament then
		look.Glow = "soft"
		SetColor(look, "Glow", theme.ornament[1], theme.ornament[2], theme.ornament[3])
	elseif theme.layout == "slab" then
		look.Back, look.BackAlpha = "band", 0.55
		SetColor(look, "Back", 0.04, 0.04, 0.05)
	end
	return look
end

-- The themes that stand alone, after the main themes' own.
local OWN = {
	{ key = "bold", name = "Bold", tip = "Colored, with a thin black outline, a little bigger.",
		look = { Outline = 1, Shadow = false, Size = 1.1 } },
	{ key = "subtle", name = "Subtle", tip = "Colored, a little smaller and see-through.",
		look = { Size = 0.9, Alpha = 0.75 } },
	{ key = "storybook", name = "Storybook", tip = "Warm colors in a hand-lettered font with a light shadow.",
		look = { Font = "almendra", Shadow = true, ShadowAlpha = 0.8, Hostile = "custom", HostileR = 0.92,
			HostileG = 0.36, HostileB = 0.28, Neutral = "custom", NeutralR = 0.96, NeutralG = 0.82, NeutralB = 0.48,
			Friendly = "custom", FriendlyR = 0.64, FriendlyG = 0.86, FriendlyB = 0.46 } },
	{ key = "subtitle", name = "Subtitle", tip = "White on a dark band, like movie subtitles. Easy to read over anything.",
		look = { Colour = "one", ColourR = 1, ColourG = 1, ColourB = 1, Back = "band", BackR = 0, BackG = 0, BackB = 0,
			BackAlpha = 0.55 } },
	{ key = "lantern", name = "Lantern", tip = "A warm, lantern-like glow behind each name.",
		look = { Glow = "soft", GlowR = 1, GlowG = 0.72, GlowB = 0.3 } },
	{ key = "game", name = "Game", look = {} },
	-- (Calm colors, one for every friend, and service NPCs' icons in front of their names. icons, iconPx:
	-- ns.NameServiceIcons below. allies: recent allies take its friends' color, not their own light blue
	-- (NameRowLook.lua's Raw). Enemies "custom": enemy players in its Hostile color (PlateParts' PaintName);
	-- only a theme gives it.)
	{ key = "cinematic", name = "Cinematic", icons = "front", iconPx = 26, allies = true,
		look = { Outline = 1, Friends = "custom", FriendsR = 0.788, FriendsG = 0.839, FriendsB = 1, Enemies = "custom",
			Hostile = "custom", HostileR = 1, HostileG = 0.42, HostileB = 0.369,
			Neutral = "custom", NeutralR = 1, NeutralG = 0.851, NeutralB = 0.467,
			Friendly = "custom", FriendlyR = 0.945, FriendlyG = 0.918, FriendlyB = 0.851,
			Line2Px = 15, Line2Color = "custom", Line2ColorR = 0.769, Line2ColorG = 0.769, Line2ColorB = 0.769 } },
}
local OFFERED = { "game", "cinematic" }

-- The list (made once the main themes are known): { key, name, tip, look =
-- { setting = value } as NameRowLook's settings, family }.
local list, byKey
local function List()
	if list then return list end
	list, byKey = {}, {}
	for _, info in ipairs(ns.StyleThemeList and ns.StyleThemeList() or {}) do
		local theme = ns.StyleThemeByKey(info.key)
		if theme and theme.key ~= "game" then
			list[#list + 1] = { key = theme.key, name = theme.name, family = theme.key, look = FromTheme(theme) }
		end
	end
	for _, theme in ipairs(OWN) do list[#list + 1] = theme end
	for _, theme in ipairs(list) do byKey[theme.key] = theme end
	return list
end
function ns.NameThemeAll() return List() end -- (the dropped ones too)
local offered
function ns.NameThemeList()
	if not offered then
		List()
		offered = {}
		for i, key in ipairs(OFFERED) do offered[i] = byKey[key] end
	end
	return offered
end
function ns.NameThemeByKey(key)
	List()
	return byKey[key]
end

-- The name theme a key gives: "main", the main theme's own (none on the
-- game's look). Enable Style on or off (2026-12-25).
local function ThemeOf(key)
	if key == "main" then
		local main = ns.ActiveStyleTheme and ns.ActiveStyleTheme("names")
		if not main or main.plain then return nil end -- (plain: the game's, or one of yours on it)
		return ns.NameThemeByKey(main.names or main.key)
	end
	return ns.NameThemeByKey(key)
end
-- The name theme in use (nil: none) and its look ({ setting = value }).
function ns.NameThemeNow()
	local db = ns.db
	return ThemeOf(db and db.nameTheme or ns.DEFAULTS.nameTheme)
end
-- Service NPCs' titles as icons: whether, and in front of the name ("front") rather than under it. By the
-- Show as setting, or the theme's while you haven't picked Text; nil with Name Style off. All who ask go
-- through this (PlateGuild.lua, the page). A few table reads, nothing made.
function ns.NameServiceIcons()
	if not ns.NameStyleOn() then return nil end
	local db, theme = ns.db, ns.NameThemeNow()
	local gives = theme and theme.icons
	if not (db.nameServiceIcons or gives and not db.nameServiceTextOwn) then return nil end
	return true, gives == "front", gives and theme.iconPx or nil
end

-- The card for a player on a theme no longer offered, or following a main theme that styles names: its key
-- and the theme, nil for the rest.
local function Dropped(key)
	if key == "none" or key == "game" or key == "cinematic" then return nil end
	local theme = ThemeOf(key)
	return theme and theme.key ~= "game" and key or nil, theme
end
function ns.NameThemeYours()
	local db = ns.db
	local key, theme = Dropped(db.nameTheme or ns.DEFAULTS.nameTheme)
	if key then return key, theme end
	return Dropped(db.nameThemeKept or "none")
end
-- The card picked: "game", "cinematic" or "yours".
function ns.NameThemePicked()
	local db = ns.db
	if db.nameTheme == "cinematic" then return "cinematic" end
	return Dropped(db.nameTheme or ns.DEFAULTS.nameTheme) and "yours" or "game"
end
-- What picking a card writes ({ key, value }...; nil: it's picked already), one Undo for all of it. Cinematic
-- turns service NPCs' names on where only their titles showed (an icon alone has no name beside it); another
-- card puts that back, unless Show was changed by hand since (Options.lua clears nameServiceShowKept).
-- It always brings its icons too: Text picked for NPC titles is cleared, picked already or not (2026-12-27).
function ns.NameThemeWrites(card)
	local db, key = ns.db, card
	local texted = card == "cinematic" and db.nameServiceTextOwn
	if card == ns.NameThemePicked() then return texted and { { "nameServiceTextOwn", false } } or nil end
	local yours = ns.NameThemeYours()
	if card == "yours" then key = yours end
	if not key then return nil end
	local writes = { { "nameTheme", key } }
	if card ~= "yours" and yours and db.nameThemeKept ~= yours then writes[#writes + 1] = { "nameThemeKept", yours } end
	if card == "cinematic" then
		if texted then writes[#writes + 1] = { "nameServiceTextOwn", false } end
		if db.nameServiceShow == "title" then
			writes[#writes + 1] = { "nameServiceShow", "name" }
			writes[#writes + 1] = { "nameServiceShowKept", "title" }
		end
	elseif (db.nameServiceShowKept or "none") ~= "none" then
		if db.nameServiceShow == "name" then writes[#writes + 1] = { "nameServiceShow", db.nameServiceShowKept } end
		writes[#writes + 1] = { "nameServiceShowKept", "none" }
	end
	return writes
end
function ns.NameThemeLook(key)
	local theme
	if key then theme = ThemeOf(key) else theme = ns.NameThemeNow() end
	return theme and theme.look or nil
end

-- D12: a profile on the game's own look keeps the game's names when a main
-- theme comes, as they had: its name theme "game". Once, every profile.
-- fresh: a new install, only marked done.
function ns.MigrateNameTheme(fresh)
	local db = ns.db
	if not db or db.nameThemeGameV1 then return end
	if fresh then
		db.nameThemeGameV1 = true
		return
	end
	local function Move(t)
		if type(t) ~= "table" then return end
		if (t.styleTheme == nil or t.styleTheme == "game") and t.nameTheme == nil then t.nameTheme = "game" end
	end
	Move(db)
	for _, saved in pairs(db.profiles or {}) do
		if type(saved) == "table" then Move(type(saved.settings) == "table" and saved.settings or saved) end
	end
	db.nameThemeGameV1 = true
end
end) -- (ns.Module "style")

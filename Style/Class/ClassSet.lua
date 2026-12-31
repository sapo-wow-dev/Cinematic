-- The Style page's sets (the user, 2026-12-29; Tools/theme-sets-plan.md): the 13 class looks are the Class set, every other theme the
-- Basic set, or the game's look. This file: the settings, what they come to, and the class look put on or off as they change.
-- The page itself: StyleBuilder.lua. The looks: ClassFrames.lua, ClassKit.lua.
--
-- One set at a time. Class on: the style theme is The game's under it, so what Class has no art for wears the game's look, unless it's
-- your own. A part of yours (its Style page on) is never worn over. Basic's theme is kept beside (styleBasicTheme) for the way back.
-- "auto" is saved as that, never the class it finds: one profile, every character in its own class.
-- A new part: one row in PARTS, and what dresses it asks for it by its id (ns.WearClass's parts).
--
-- Cost: at login, and one short look a frame after settings changed (a dozen settings, one text); nothing is put on unless it came
-- out different. Off: nothing listens for anything in the game.
local _, ns = ...
ns.Module("style", function()

local Set = {}
ns.ClassSet = Set

-- id: as ns.WearClass has it. own: the page switch that makes it yours. row: the Style page's sample it goes with.
local PARTS = {
	{ id = "player", key = "styleClassPlayer", name = "Player", own = "ufStyle", row = "Unit Frames" },
	{ id = "target", key = "styleClassTarget", name = "Target & Focus", own = "ufStyle", row = "Unit Frames" },
	{ id = "pet", key = "styleClassPet", name = "Pet", own = "ufStyle", row = "Unit Frames" },
	{ id = "party", key = "styleClassParty", name = "Party", own = "ufStyle", row = "Unit Frames" },
	{ id = "minimap", key = "styleClassMinimap", name = "Minimap" }, -- (its own and the cast bar's: ClassKit.lua asks)
	{ id = "cast", key = "styleClassCast", name = "Cast Bar" },
	{ id = "bar", key = "styleClassBars", name = "Action Bars", own = "abStyle", row = "Action Bars" },
}
Set.PARTS = PARTS
-- The strip's order; "auto" goes before them.
Set.CLASSES = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid", "deathknight", "monk", "demonhunter", "evoker" }
local NAMES = { warrior = "Warrior", paladin = "Paladin", hunter = "Hunter", rogue = "Rogue", priest = "Priest", shaman = "Shaman", mage = "Mage",
	warlock = "Warlock", druid = "Druid", deathknight = "Death Knight", monk = "Monk", demonhunter = "Demon Hunter", evoker = "Evoker" }
local KNOWN = {}
for _, key in ipairs(Set.CLASSES) do KNOWN[key] = true end

local DEFAULTS = {
	styleClassOn = false, styleClassTheme = "auto",
	styleClassLook = "auto", -- (or "HD", "SD": Theme Look)
	styleClassMoves = true, styleClassOthers = "class", styleClassRares = "dragon", -- (or "mine", both)
	styleBasicTheme = "", styleBasicPages = "", -- (Basic's last theme; the pages The game's look turned off, on again with it)
}
for _, part in ipairs(PARTS) do DEFAULTS[part.key] = true end
for key, value in pairs(DEFAULTS) do ns.DEFAULTS[key] = value end
Set.DEFAULTS = DEFAULTS

local function Get(key)
	local value = ns.db and ns.db[key]
	if value == nil then value = DEFAULTS[key] end
	return value
end
Set.Get = Get

local own -- (your class: the same all session)
function Set.Yours()
	if not own then
		local _, class = UnitClass("player")
		own = class and KNOWN[class:lower()] and class:lower() or nil
	end
	return own or "warrior"
end
-- A theme's class: "auto" yours, one it doesn't know too (a word from a share code).
function Set.ClassOf(theme) return KNOWN[theme] and theme or Set.Yours() end
function Set.NameOf(theme) return KNOWN[theme] and ns.L[NAMES[theme]] or ns.L["Auto"] end
function Set.On() return Get("styleClassOn") == true and ns.StyleOn(nil) end
-- Theme Look: SD, the coarse pictures, while the class picked has them (else all stay HD, the creatures' frames too). Auto as Menu look's: with Forever's Character Models on
-- Standard Definition. (That setting comes a moment after login: HD till then, SETTINGS_LOADED below.)
function Set.SD()
	if not Set.HasSD(Set.ClassOf(Get("styleClassTheme"))) then return false end
	local look = Get("styleClassLook")
	if look == "HD" or look == "SD" then return look == "SD" end
	return not ns.isRetail and ns.StandardModels() == true
end
function Set.HasSD(class) return ns.ThemesTwoKit.LOOKS[class].sd == true end
-- Which of the three is on.
function Set.Now()
	if Get("styleClassOn") == true then return "class" end
	return (ns.db.styleTheme or "game") == "game" and "game" or "basic"
end
-- What it comes to now, for ns.WearClass.
function Set.Pick()
	local pick = { parts = {} }
	if not Set.On() then return pick end
	pick.key = Set.ClassOf(Get("styleClassTheme"))
	pick.others, pick.rares, pick.still = Get("styleClassOthers"), Get("styleClassRares"), not Get("styleClassMoves")
	for _, part in ipairs(PARTS) do
		pick.parts[part.id] = Get(part.key) and not (part.own and ns.StyleOn(part.own)) and true or false
	end
	return pick
end

-- A pick put on: your frame, the others', the rest of the screen. No key: all of it off, the game's own back.
function ns.WearClass(pick)
	local key, parts = pick.key, pick.parts
	local Theme = key and ns.CLASS_FRAMES[key]
	if not (_G.PlayerFrame and _G.PlayerFrame.PlayerFrameContainer) then return false, "no PlayerFrameContainer" end
	-- (Off before on: both take the game's look off your frame.)
	for _, other in pairs(ns.CLASS_FRAMES) do if other ~= Theme then other.Wear(false) end end
	ns.ThemesTwoTargets.Wear(Theme ~= nil, key, parts, pick)
	if Theme then
		Theme.Still(pick.still)
		Theme.Wear(not parts or parts.player)
	end
	ns.ThemesTwoKit.Wear(Theme ~= nil, key, parts)
	return true
end

-- Put on, if it came out different from what's on (or always). (Set.Over, Set.Dress: the dev copy's own page of looks not to ship.)
local worn = ""
local OFF = "off" -- (Class off, and nothing of it on)
local fight = CreateFrame("Frame")
local function Sign(pick)
	if not pick.key then return OFF end
	local sign = ("%s %s %s %s"):format(tostring(pick.key), tostring(pick.others), tostring(pick.rares), tostring(pick.still))
	for _, part in ipairs(PARTS) do sign = sign .. (pick.parts[part.id] and "1" or "0") end
	return sign .. (ns.ClassSD() and " SD" or "")
end
function ns.ApplyClassSet(always)
	if not ns.db then return end
	ns.SetClassSD(Set.SD()) -- (the frames at once, a fight too: only their pictures; the rest with what's put on below)
	if worn == OFF and not always and not Set.On() then return end -- (off, as it was: no table, no text)
	local pick = Set.Pick()
	local sign = Sign(pick)
	if sign == worn and not always then return end
	if not always and InCombatLockdown() then return fight:RegisterEvent("PLAYER_REGEN_ENABLED") end
	worn = sign
	if Set.Over and Set.Over() then return end
	-- (None at login: nothing of ours was ever put on.)
	if pick.key or Set.dressed then
		Set.dressed = true
		return (Set.Dress or ns.WearClass)(pick)
	end
end
fight:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	ns.ApplyClassSet()
end)
local waiting = false
local function Later()
	waiting = false
	ns.ApplyClassSet()
end
ns.Listen("SETTINGS_CHANGED", function()
	if waiting or not ns.db then return end
	waiting = true
	C_Timer.After(0, Later)
end)

local models = CreateFrame("Frame")
models:RegisterEvent("SETTINGS_LOADED")
models:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	if ns.isRetail then return end
	ns.ApplyClassSet()
	pcall(Settings.SetOnValueChangedCallback, "PROXY_CHARACTER_MODELS_TOGGLE", function() ns.ApplyClassSet() end)
end)

-- A set picked, onto writes ({ { key, value } ... }, one step of Undo): what goes with the theme's own. was: the settings before.
-- (Pages at the game's look go off with it, ns.SettleStyleToGame: the ones no theme turns on again are kept by name.)
local function Pages()
	local list = {}
	for _, switch in ipairs(ns.STYLE_GAME_OFF) do if ns.db[switch] == true then list[#list + 1] = switch end end
	return table.concat(list, " ")
end
function Set.Writes(set, theme, writes)
	local now, taken = Set.Now(), {}
	for _, each in ipairs(writes) do taken[each[1]] = each end
	local function Put(key, value)
		if taken[key] then taken[key][2] = value else writes[#writes + 1] = { key, value } end
	end
	if set ~= "basic" and now == "basic" then
		Put("styleBasicTheme", ns.db.styleTheme)
		Put("styleBasicPages", Pages())
	elseif set == "basic" then
		Put("styleBasicTheme", theme)
		if now ~= "basic" then
			local was = " " .. Get("styleBasicPages") .. " "
			for _, switch in ipairs(ns.STYLE_GAME_OFF) do
				local part = ns.ThemePartOf(switch) -- (one turned off or made yours since: left so)
				if was:find(" " .. switch .. " ", 1, true) and not (part and ns.db["styleThemeReach" .. part] == false) then Put(switch, true) end
			end
		end
	end
	Put("styleClassOn", set == "class")
	return writes
end
-- (A theme put on elsewhere, Your themes, a demo, the game's too: Class goes off with it, and what's kept to put back has it.)
do
	local Apply, Snapshot = ns.ApplyStyleTheme, ns.StyleSnapshot
	function ns.StyleSnapshot()
		local kept = Snapshot()
		kept.styleClassOn = Get("styleClassOn")
		return kept
	end
	function ns.ApplyStyleTheme(...)
		local done = Apply(...)
		if done and ns.db.styleClassOn then
			ns.db.styleClassOn = false
			ns.BumpSettings()
		end
		return done
	end
end
-- (What's picked goes on again, whatever it was before.)
function Set.Again() worn, Set.dressed = "", true end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function(self)
	self:UnregisterAllEvents()
	ns.ApplyClassSet(true)
end)
end) -- (ns.Module "style")

-- Translations. The code shows text through ns.L["English text"]; the
-- language picked on the main settings page (or the game's own) fills in what
-- it has, and anything it doesn't have stays in English. Loaded before
-- everything else.
--
-- The choice is a saved setting, and saved settings only arrive once every
-- file has run (ADDON_LOADED). Until then L gives English; text built while
-- the files run (tables of labels, mostly) is translated again then, by the
-- functions files hand to ns.OnLanguage. So changing language needs a /reload.
-- (Code in an ns.Module function runs after L is filled: its texts need no such list.)
--
-- To try another language from the .toc instead, add a line such as
-- "## X-Cinematic-Locale: esES" and /reload.
--
-- Fonts: text uses the game's font objects (GameFontHighlight and the like),
-- never a font file. Those hold one font per alphabet (Latin, Cyrillic,
-- Korean, Chinese) and the game picks the one the text needs as it's set, so
-- 한국어, 简体中文 or Русский show on any client. Copying a font by file
-- (SetFont) keeps only the Latin one and shows boxes, and so does swapping the
-- font object after the text is set (Options.lua's SetLabelFont sets it again).
local ADDON_NAME, ns = ...

ns.LANGUAGES = {} -- locale -> { English = translation }, from Locales/<locale>.lua
ns.L = setmetatable({}, { __index = function(_, text) return text end })
ns.locale = "enUS"
-- The dot between two pieces of a line ("Stranglethorn · about 2 min"). Always ns.DOT, never the sign itself: the game's
-- Russian font has no "·" and draws a box, so it's a bullet there (rule forever.font.russian-no-middle-dot). Set below,
-- once the language is known: a file outside ns.Module reads it as it's used, or in ns.OnLanguage.
ns.DOT = " · "
-- The arrow on a link to another page ("All styles »"), and the one between a page and its tab ("Style › Chat"). The same
-- way: the game's Chinese font has neither (rule forever.font.chinese-no-angle-quotes).
ns.GO, ns.INTO = "»", "›"

-- Languages that share a table.
local SAME_AS = { esMX = "esES" }

local onLanguage = {}
-- fn runs once the language is set, before anything is shown.
function ns.OnLanguage(fn)
	onLanguage[#onLanguage + 1] = fn
end

-- Translates the given fields of each entry in a list, in place.
function ns.TranslateFields(list, ...)
	for _, entry in pairs(list) do
		for i = 1, select("#", ...) do
			local field = select(i, ...)
			if type(entry[field]) == "string" then
				entry[field] = ns.L[entry[field]]
			end
		end
	end
end

-- The language in use: the .toc's, the one picked in settings, or the game's.
local function ChosenLocale()
	local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local forced = GetMetadata and GetMetadata(ADDON_NAME, "X-Cinematic-Locale")
	if forced and forced ~= "" then
		return forced
	end
	return (CinematicDB and CinematicDB.language) or GetLocale()
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON_NAME then
		return
	end
	self:UnregisterEvent("ADDON_LOADED")
	ns.locale = ChosenLocale()
	local game = GetLocale()
	local swap -- sign -> the one drawn in its place
	if ns.locale == "ruRU" or game == "ruRU" then
		ns.DOT = " • "
		swap = { ["·"] = "•" }
	elseif ns.locale == "zhCN" or ns.locale == "zhTW" or game == "zhCN" or game == "zhTW" then
		ns.GO, ns.INTO = ">>", ">"
		swap = { ["»"] = ">>", ["›"] = ">" }
	end
	if swap then
		-- (A text with no translation, or all of them with Cinematic in English on a Russian or Chinese game: its signs too.)
		local meta = getmetatable(ns.L)
		local before = meta.__index
		meta.__index = function(list, text)
			local shown = before(list, text)
			if type(shown) ~= "string" then return shown end
			local drawn = shown
			for sign, other in pairs(swap) do
				if drawn:find(sign, 1, true) then drawn = drawn:gsub(sign, other) end
			end
			if drawn ~= shown then rawset(list, text, drawn) end
			return drawn
		end
	end
	local strings = ns.LANGUAGES[SAME_AS[ns.locale] or ns.locale]
	if strings then
		for english, translated in pairs(strings) do
			rawset(ns.L, english, translated)
		end
	else
		-- (In English the player picks the word for distances, on the Settings page: Locales/meters.lua.)
		ns.distanceUnit = CinematicDB and CinematicDB.distanceUnit == "meters" and "meters" or "yards"
		if ns.distanceUnit == "meters" then ns.METERS(ns.L) end
	end
	ns.LANGUAGES, ns.METERS = nil, nil
	-- (The parts that can be left out, Modules.lua: once L is filled, as the texts their code reads as it runs are
	-- kept. Run before it, they stayed English in every language: bug B246, Tools/offline/partslang.lua. Before the
	-- lists below: a part's own are among them.)
	if ns.RunModules then ns.RunModules() end
	for _, fn in ipairs(onLanguage) do
		fn()
	end
end)

-- What an existing player sees of the letterbox, the weather's tint and Graphics Boost, before and after their pages
-- became one page each (ns.EffectPagesForOld, Tools/visuals-audio-menu-plan.md): the audit kit's matrix
-- (Tools/offline/matrix.lua):
--   python -I Tools/audit.py diff "Tools/offline/effectpagesmatrix.lua forever" "Tools/offline/effectpagesmatrix.lua retail" --base <ref>
-- The saves: every mix of Enable Style, the two Style tabs, the Letterbox page, its row's hidden switch, bars for new
-- places and Chat Cam's Ultra immersive, each written out or left to its default; as profiles, the live settings and
-- shared codes. Each cell: whether bars come (in CineMode, at a new place, in a talk), how they look, each weather's
-- color, and the graphics settings the live profile holds.
-- The rule: nothing an existing player sees changes (no pins but that no cell errors, and the rules under it).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local SWITCHES = { "styleGeneral", "letterboxStyle", "weatherStyle", "letterboxPage", "letterbox", "letterboxOnDiscover",
	"chatCamImmersive" }
local WAS = { true, true, true, true, false, false, false } -- (each one's default before the update)
local LOOK = { letterboxSizeBy = "aspect", letterboxAspect = 1.85, letterboxSize = 0.2, letterboxSizeBottom = 0.1, letterboxLinked = false,
	letterboxColor = "custom", letterboxR = 0.3, letterboxAlpha = 0.5, letterboxEdge = "soft", letterboxFeather = 40, letterboxLine = "gold",
	letterboxMotion = "fade", letterboxTime = 2, weatherRainR = 0.2, weatherSnowG = 0.3, weatherSandstormB = 0.4, weatherBlendTime = 15 }
local ORDER, profiles, codes = {}, { Live = {} }, {}
local function Made(mix, sparse)
	local s = {}
	for key, value in pairs(LOOK) do s[key] = value end
	for i, key in ipairs(SWITCHES) do
		local on = math.floor(mix / 2 ^ (i - 1)) % 2 == 1
		if not (sparse and on == WAS[i]) then s[key] = on end
	end
	return s
end
for mix = 0, 2 ^ #SWITCHES - 1 do
	-- (A saved copy leaves out what its base has; written out too, every fourth.)
	local name = ("save%03d"):format(mix)
	profiles[name], ORDER[#ORDER + 1] = Made(mix, mix % 4 ~= 3), name
	codes["code" .. name:sub(5)] = Made(mix, true)
	if mix % 5 == 0 then ORDER[#ORDER + 1] = "code" .. name:sub(5) end
end
CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, profiles = profiles }
-- (Saved by the version right before this one: every older once-only step done, ours not.)
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
	if key ~= "effectPagesV1" then CinematicDB[key] = true end
end
steps:close()
for key, value in pairs(Made(2 ^ 3 + 1, false)) do CinematicDB[key] = value end -- (the page on, its row off, no looks)
CinematicDB.graphicsPlusClutter, CinematicDB.graphicsPlusView, CinematicDB.graphicsPlusSky = 200, 3000, 1
CinematicDB.graphicsPlusViewOn = false
CinematicDB["tabOn:Graphics+/tab:2"] = false
ORDER[#ORDER + 1] = "live"

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- (The game's weather types: the stand-in's stubs are all one value.)
	local E = rawget(_G, "Enum")
	if type(E) ~= "table" then E = {} rawset(_G, "Enum", E) end
	rawset(E, "WeatherType", { None = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 })
end)
assert(not ns.newInstall, "loaded as a new install")
local db, live = ns.db, {}
for key, value in pairs(db) do live[key] = value end
local SHOWN = {}
for key in pairs(LOOK) do SHOWN[#SHOWN + 1] = key end
for _, key in ipairs(SWITCHES) do SHOWN[#SHOWN + 1] = key end
SHOWN[#SHOWN + 1] = "letterboxKeyAlone"
local shown
local function Put(save)
	if shown == save then return end
	shown = save
	local from = live
	if save:find("^code") then
		local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
			defaultsSince = 20261227, settings = codes[save] })).settings
		from = setmetatable({}, { __index = function(_, key)
			if read[key] ~= nil then return read[key] end
			return ns.DEFAULTS[key]
		end })
	elseif save ~= "live" then
		from = ns.ProfileSettings(save)
	end
	for _, key in ipairs(SHOWN) do db[key] = from[key] end
	db.visualEffects = true
	if ns.BumpSettings then ns.BumpSettings() end
end
table.sort(SHOWN)
local function Say(...)
	local words = {}
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		words[i] = type(value) == "number" and ("%.3g"):format(value) or tostring(value)
	end
	return table.concat(words, " ")
end
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "effectpages", fixed = { client = client },
	dims = { { "save", ORDER }, { "what", { "bars", "key", "look", "weather", "graphics" } } },
	cell = function(c)
		Put(c.save)
		local page = ns.PageSetting("letterboxPage") and true or false
		if c.what == "bars" then
			return Say("cinemode=" .. tostring(page and db.letterbox), "newplace=" .. tostring(page and db.letterboxOnDiscover),
				"talk=" .. tostring(page and db.chatCamImmersive))
		elseif c.what == "key" then
			-- (The letterbox key pressed with no bars up; its pick let go by CineMode's change after.)
			local Print = ns.Print
			ns.Print = function() end
			ns.LetterboxExtra(false, false, true)
			ns.LetterboxExtra(false, false, false)
			Cinematic_ToggleLetterbox()
			local up = ns.LetterboxExtra(false, false, false)
			ns.Print = Print
			return up and "bars" or "none"
		elseif c.what == "look" then
			local look, words = ns.LetterboxLook(), {}
			for _, key in ipairs(SHOWN) do
				if key:find("^letterbox%u") and LOOK[key] ~= nil then words[#words + 1] = key:sub(10) .. "=" .. tostring(look[key]) end
			end
			return table.concat(words, " ")
		elseif c.what == "weather" then
			local words = {}
			for _, kind in ipairs(ns.PreviewWeatherTypes()) do
				local color = ns.WeatherColor(kind[1])
				words[#words + 1] = Say(color[1], color[2], color[3])
			end
			return table.concat(words, ", ") .. " over " .. Say(ns.WeatherBlendTime())
		end
		if c.save ~= "live" then return "the computer's, not a profile's" end
		return Say(ns.Setting("graphicsPlusClutterOn") and db.graphicsPlusClutter, ns.Setting("graphicsPlusViewOn") and db.graphicsPlusView,
			ns.Setting("graphicsPlusSkyOn") and db.graphicsPlusSky)
	end,
})
local fails = 0
local function Check(ok, text)
	if not ok then fails = fails + 1 print("FAIL effectpages: " .. text) end
end
for _, cell in ipairs(cells) do Check(not cell.outcome:find("^error:"), cell.outcome) end
-- And, now, the page's switch says whether bars come in CineMode (but where the page is on for something else).
if ns.EffectPagesForOld and not os.getenv("MATRIX_NOPINS") then
	for _, save in ipairs(ORDER) do
		Put(save)
		Check(not db.letterboxPage or db.letterbox or db.letterboxOnDiscover or db.chatCamImmersive, save .. ": page on, nothing shows")
		Check(db.letterboxStyle and db.weatherStyle, save .. ": a look with no switch on the page is off")
	end
	Check(ns.DEFAULTS.letterboxPage == false and ns.DEFAULTS.letterbox == true, "a new install's page is off, its row ready")
	db.letterboxPage, db.letterbox = true, false
	ns.RunMigrations()
	Check(db.letterboxPage == true and db.letterbox == false, "once only")
end
print(fails == 0 and "PASS effectpages" or ("FAIL effectpages: %d"):format(fails))
-- luacheck: pop

-- Range Vision in the copy players get (Cinematic.toc), offline (Lua 5.1 via
-- run.py). It ships since v2.1.56 (the user, 2026-12-12: "no longer dev only",
-- "i dont want this on the default cine welcome page", "user will be able to
-- see it in the menu and turn it on"):
--   python -I Tools/offline/run.py Tools/offline/rangehintplayer.lua [forever|retail]
-- It's all there: its files in the same order as the dev copy's, its key, its
-- pages with no dev mark, its place in the Visions, its Shoulder Cam row. Off
-- for a new player, and not on the welcome window. Its two pages open, every
-- row's popups too. On: each look out of range and back in, with no error and
-- every picture it asks for on disk and in the package; off: nothing left up.
-- Up to v2.1.55 this checked players had none of it.
-- luacheck: push ignore 111 112 113 122
RANGE_ENV_TOC = "Cinematic.toc"
RANGE_ENV_RECORD = true
-- luacheck: pop
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check, wow = env.ns, env.Check, env.wow
local db = ns.db
local function Lines(file)
	local list, at = {}, {}
	for line in io.lines(file) do
		line = line:gsub("\r", "")
		list[#list + 1] = line
		at[line] = #list
	end
	return list, at
end
-- (Errors: the stand-in's, and those Cinematic catches itself, ns.Guard's.)
local report = ns.ReportError
ns.ReportError = function(err, ...)
	wow.Warn(tostring(err))
	return report(err, ...)
end
env.cvars.findYourselfAnywhere = "0" -- (a client with the game's Self Highlight)
-- (The game's own art, numbers as it gives them: the stand-in's are stubs.)
C_Texture.GetAtlasInfo = function(atlas) -- luacheck: ignore 122
	return { file = "atlas:" .. tostring(atlas), width = 32, height = 32, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0,
		bottomTexCoord = 1 }
end
local function Errors(since)
	local found = {}
	for i = since + 1, #wow.warnings do found[#found + 1] = tostring(wow.warnings[i]):match("^[^\n]*") end
	return #found, found[1] or ""
end

Check(not ns.isDev, "(the player copy)")
Check(env.startedOn == false, "a new player: off (" .. tostring(env.startedOn) .. ")")
Check(db.visionsAll ~= false, "Visions themselves on, so one switch turns it on")

-- Its files, in both load lists.
local _, player = Lines("Cinematic.toc")
local _, dev = Lines("CinematicDev.toc")
for _, file in ipairs({ "Visions\\RangeHint.lua", "Visions\\RangeLooks.lua", "Style\\RangeHintStyle.lua",
	"Style\\Studio\\Frames\\RangeLooks.lua" }) do
	Check(player[file] and dev[file], file .. " in both load lists")
end
Check(ns.RangeHint and ns.RangeLooks and ns.RangeHintChoices and true, "its code loaded")

-- The package leaves nothing of it out (Dev/RangeHintTest.lua goes with Dev).
local left = {}
for _, line in ipairs((Lines(".pkgmeta"))) do
	if line:find("^%s*%-") and line:find("Range") then left[#left + 1] = line end
end
Check(#left == 0, "the package leaves none of it out " .. (left[1] or ""))

-- The menu: both pages, no dev mark, the Visions hub's.
for _, page in ipairs({ "Range Vision", "Range Hint Style" }) do
	local path = ns.PagePath(page)
	Check(#path.crumbs > 1 and not path.dev and ns.SettingsPageCanvas(page) ~= nil,
		("%s: in the menu (%s), no dev mark"):format(page, table.concat(path.crumbs, " > ")))
end

-- The Visions' list: there (its key, the wheel), not on the welcome window.
local entry
for _, vision in ipairs(ns.VISION_LIST) do if vision.key == "range" then entry = vision end end
Check(entry and entry.setting == "handleRangeHint" and entry.notWelcome == true, "one of the Visions, not on the welcome window")
local onWelcome = false
for _, row in ipairs(ns.WelcomeForever and ns.WelcomeForever.Visions or {}) do
	if row.setting == "handleRangeHint" or row.key == "range" then onWelcome = true end
end
Check(not onWelcome, "no switch for it on the welcome window")
Check(rawget(_G, "BINDING_NAME_CINEMATIC_VISION_RANGE") == "Toggle Range Vision", "its key has its name")
local xml = table.concat((Lines("Bindings.xml")), "\n")
local key = xml:find('name="CINEMATIC_VISION_RANGE"', 1, true)
Check(key and not xml:find("do-not-package", 1, true), "Bindings.xml ships its key")
Check(ns.ShoulderFollowRowShown("shoulderCamFollowRangeHint") == true, "its row under Shoulder Cam's Frames follow you")

-- Its pages, made as opening them makes them, and every row's popups.
local was = #wow.warnings
for _, page in ipairs({ "Range Vision", "Range Hint Style" }) do
	local ok, err = pcall(ns.MakeLazyPages, "rangehintplayer", { { canvas = ns.SettingsPageCanvas(page) } })
	Check(ok, page .. " opens " .. (ok and "" or tostring(err)))
end
local opened, refused = 0, {}
db.rangeLookClick = "ring" -- (its Range and When are gray on None)
if ns.RefreshOptions then ns.RefreshOptions() end
for _, place in ipairs(ns.RANGE_PLACES) do
	for _, part in ipairs({ "look", "range", "when" }) do
		local ok, pop = pcall(ns.rangePlaceOpen, place, part)
		if ok and pop then opened = opened + 1 else refused[#refused + 1] = place .. " " .. part .. " " .. tostring(pop) end
	end
end
ns.rangePlaceClose()
Check(opened > 0 and #refused == 0, ("every row's popups open (%d) %s"):format(opened, table.concat(refused, "; ")))
for tab = 1, 2 do Check((pcall(ns.rangeVisionPickTab, tab)), "its tab " .. tab) end
local count, first = Errors(was)
Check(count == 0, "no error from its pages " .. first)

-- Every picture asked for from here on, by name. The looks ask for the core
-- and the rim, so a picture that isn't there, or isn't in the package, shows.
local asked = {}
local setTexture = wow.Methods.SetTexture
function wow.Methods.SetTexture(self, path, ...)
	local name = type(path) == "string" and path:match("RangeArt_[%w_]+")
	if name then asked[name] = path end
	return setTexture(self, path, ...)
end

-- On by its key, as a player would: each look, in each of its line weights.
was = #wow.warnings
db.handleRangeHint = false
Cinematic_ToggleVision("range")
Check(db.handleRangeHint == true and ns.RangeHintOn(), "its key turns it on")
env.RL.frames.clickLayer.GetHeight = function() return 768 end -- (the screen's: a click's flight is timed by it)
local drawn, still = {}, {}
local function UpNow()
	local n = 0
	for _, region in ipairs(env.Regions()) do
		if region.look ~= "frame" and env.Visible(region.region) then n = n + 1 end
	end
	return n
end
local looks = 0
for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do
	for _, value in ipairs(choice.list) do
		if value ~= "none" then
			looks = looks + 1
			for weight, line in ipairs({ "thin", "normal", "bold" }) do
				env.Only()
				db[choice.key] = value
				for _, id in pairs(ns.RANGE_LOOK_STYLE_OF) do
					if ns.DEFAULTS["rangeLook" .. id .. "Line"] ~= nil then db["rangeLook" .. id .. "Line"] = line end
				end
				db.rangeLookBracketsThick = weight * 2 - 1 -- (1-2 thin, 3-4 normal, 5-6 bold)
				ns.RangeLooksRefresh()
				env.answer[116], env.answer[133], env.answer[2136] = false, false, false
				env.Target(true)
				if choice.key == "rangeLookClick" then env.RL.Click(600, 500, false) end
				env.Run(0.6)
				if UpNow() > 0 then drawn[choice.key] = true end
				env.answer[116], env.answer[133], env.answer[2136] = true, true, true
				env.Run(0.6)
				env.Target(false)
				env.Run(2.5)
			end
			local up = UpNow()
			if up > 0 then still[#still + 1] = choice.key .. " " .. value .. " " .. up end
		end
	end
end
Check(looks > 10, looks .. " looks turned on, out of range and back in")
for _, key2 in ipairs({ "rangeLookYou", "rangeLookPlate", "rangeLookEdge", "rangeLookClick" }) do
	Check(drawn[key2], key2 .. ": something on screen while out of range")
end
Check(#still == 0, "no target: nothing left up " .. table.concat(still, "; "))
env.Only("rangeLookTrail:chevrons")
env.answer[116], env.answer[133] = false, false
env.Target(true)
env.Run(0.6)
Check(UpNow() > 0, "a target out of range: chevrons up")
Cinematic_ToggleVision("range")
env.Run(1.5)
Check(db.handleRangeHint == false and UpNow() == 0, "its key turns it off: nothing left up")
count, first = Errors(was)
Check(count == 0, "no error on, drawn and off " .. first)

-- The pictures.
local gone, names = {}, 0
for name, path in pairs(asked) do
	names = names + 1
	local file = io.open("Textures/" .. name .. ".tga", "rb")
	if file then file:close() else gone[#gone + 1] = name end
	if not path:find("Interface\\AddOns\\Cinematic\\", 1, true) then gone[#gone + 1] = path end
end
Check(names > 10 and #gone == 0, ("%d of its pictures asked for, all there, from Cinematic's folder %s"):format(names,
	table.concat(gone, ", ")))
env.Done("rangehintplayer")

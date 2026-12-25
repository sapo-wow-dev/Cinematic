-- Every unit frame's and cast bar's look an existing player has, before and after Unit Frames' one page
-- (ns.OwnLooksForOld, Tools/unit-frames-one-page-plan.md): the audit kit's matrix (Tools/offline/matrix.lua):
--   python -I Tools/audit.py diff "Tools/offline/ownlooksmatrix.lua forever" "Tools/offline/ownlooksmatrix.lua retail" --base <ref>
--   ... "Tools/offline/ownlooksmatrix.lua forever <SavedVariables file>": a real save's profiles instead.
-- The saves: made up (the same each run), frames and bars with looks of their own or parked ones, themes, General
-- values, switches off; as profiles, as the live settings, and with a theme pick undone after the update.
-- Each cell: every setting of that frame's or bar's look as it's drawn, and a bar's width.
-- The rule: nothing an existing player sees changes (no pins but that no cell errors).
-- luacheck: push ignore 111 112 113 121 122
local client, savedPath = arg and arg[1] or "forever", arg and arg[2]
local FRAMES = { "PLAYER", "TARGET", "FOCUS", "PET", "TOT", "PARTY" }
local BARS = { "PLAYER", "TARGET", "BOSS", "PLATE" }
local UF = { ufTexture = { "general", "game", "flat", "smooth" }, ufBorder = { "general", "game", "none", "thin", "custom" }, ufBorderSize = { 1, 3 },
	ufBorderR = { 0, 0.5 }, ufBorderG = { 0, 0.4 }, ufBorderB = { 0, 0.3 }, ufBack = { 0.5, 0.8 }, ufHealthColor = { "game", "class", "custom", "health" },
	ufHealthR = { 0.2, 0.9 }, ufHealthG = { 0.8, 0.1 }, ufHealthB = { 0.4 }, ufHealthMidR = { 1, 0.3 }, ufHealthLowG = { 0.15, 0.5 },
	ufGradient = { "off", "shade", "on" }, ufGradR = { 0.1, 0.6 }, ufGradDir = { "right", "down" }, ufPowerGradient = { "off", "on" },
	ufNameColor = { "game", "class", "white" }, ufFont = { "general", "game", "morpheus" }, ufOutline = { -1, 0, 2 }, ufNameSize = { 1, 1.3 },
	ufShadow = { "general", "on", "none" }, ufNameCut = { "game", "first" }, ufPortrait = { "game", "class" }, ufShape = { "game", "hex", "none" },
	ufNameBack = { "auto", "hide", "custom" }, ufNameBackR = { 0.1, 0.7 } }
local CAST = { plateCastFill = { "general", "game", "flat" }, plateCastR = { 1, 0.2 }, plateCastChannelG = { 0.75, 0.1 }, plateCastLockedB = { 0.65, 0.2 },
	plateCastStopR = { 0.85, 0.3 }, plateCastBack = { 0.6, 0.2 }, plateCastBorder = { "general", "game", "thin", "custom" }, plateCastBorderSize = { 1, 2 },
	plateCastBorderR = { 0, 0.5 }, plateCastSpark = { true, false }, plateCastIcon = { true, false }, plateCastIconSize = { 1, 1.5 },
	plateCastShield = { true, false }, plateCastText = { true, false }, plateCastFont = { "general", "game", "morpheus" }, plateCastTextSize = { 1, 1.4 },
	plateCastOutline = { "general", "none", "thick" }, plateCastShadow = { "general", "none" }, plateCastTextColor = { "game", "custom" },
	plateCastTextR = { 1, 0.4 }, plateCastTimer = { false, true } }
local seed = 7
local function Roll(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local function One(list) return list[Roll(#list)] end
local function Sorted(t) local list = {} for key in pairs(t) do list[#list + 1] = key end table.sort(list) return list end
local function OwnKey(key, id)
	local part = key:match("^ufBorder(%u%l*)$")
	return part and "ufBorder_" .. id .. part or key .. "_" .. id
end
local function Made(i)
	local s = { ufStyle = Roll(6) > 1, styleGeneral = Roll(12) > 1, unitCastStyle = Roll(5) > 1, playerCastStyle = Roll(5) > 1 }
	if Roll(3) == 1 then s.styleTexture, s.styleBorder, s.styleBorderSize, s.styleBorderR = "smooth", One({ "game", "custom", "thick" }), 2, 0.6 end
	if Roll(4) == 1 then s.styleFont, s.styleOutline, s.styleShadow = "morpheus", 1, "on" end
	for _, list in ipairs({ UF, CAST }) do
		for _, key in ipairs(Sorted(list)) do if Roll(3) == 1 then s[key] = One(list[key]) end end
	end
	local function Own(list, gate, ids)
		for _, id in ipairs(ids) do
			local how = Roll(4) -- (1: none, 2: parked, 3 and 4: its own)
			if how > 1 then
				if how > 2 then s[gate .. id] = true end
				local most = Roll(3)
				for _, key in ipairs(Sorted(list)) do
					local value = s[key]
					if Roll(4) <= most then value = One(list[key]) end
					if i % 2 == 0 or value ~= nil then s[OwnKey(key, id)] = value end
				end
			end
		end
	end
	Own(UF, "ufOwn_", FRAMES)
	Own(CAST, "plateCastOwn_", { "PLAYER", "TARGET", "BOSS" })
	for _, id in ipairs({ "PLAYER", "TARGET", "BOSS" }) do
		if Roll(4) > 1 then s["plateCastOn_" .. id] = true end
		if Roll(6) == 1 then s["plateCastGameAs_" .. id] = true end
		if id ~= "BOSS" and Roll(5) == 1 then s["plateCastFrame_" .. id] = true end
	end
	if Roll(3) == 1 then s.plateCastPlayerWidth = 1.5 end
	if Roll(5) == 1 then s.plateCastPlayerWidthUnit, s.plateCastPlayerWidthPx = "px", 300 end
	if Roll(3) == 1 then s.playerCastName, s.playerCastTimer = "inbar", true end
	return s
end
local ORDER, profiles = {}, { Live = {} }
if savedPath then
	local saved = {}
	local chunk = assert(loadfile(savedPath))
	setfenv(chunk, saved)
	chunk()
	CinematicDB = assert(saved.CinematicDB or saved.CinematicDevDB, "no settings in " .. savedPath)
	CinematicDB.ownLooksV1 = nil
	for name in pairs(CinematicDB.profiles or {}) do if name ~= (CinematicDB.liveProfile or CinematicDB.profile) then ORDER[#ORDER + 1] = name end end
	table.sort(ORDER)
else
	profiles.untouched = {}
	ORDER[1] = "untouched"
	for i = 1, 100 do
		local name = ("save%03d"):format(i)
		profiles[name], ORDER[#ORDER + 1] = Made(i), name
	end
	-- (The live settings: everything filled in, as every login did; a theme picked over them, undone after the update.)
	CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, playerCastTabV1 = true, castPlateFollowsV1 = true, profiles = profiles }
	-- (Saved by the version right before this one: every older once-only step done, ours not.)
	local steps = assert(io.open("Migrations.lua", "rb"))
	for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
		if key ~= "ownLooksV1" then CinematicDB[key] = true end
	end
	steps:close()
	for key, value in pairs(Made(101)) do CinematicDB[key] = value end
	CinematicDB.styleGeneral, CinematicDB.ufStyle, CinematicDB.unitCastStyle, CinematicDB.playerCastStyle = true, true, true, true
	local kept = { styleTheme = "game", styleGeneral = true }
	for _, id in ipairs(FRAMES) do
		kept["ufOwn_" .. id] = CinematicDB["ufOwn_" .. id] or false
		for _, key in ipairs({ "ufTexture", "ufBorder", "ufFont", "ufOutline", "ufShadow", "ufBorderSize", "ufBorderR" }) do
			local own = OwnKey(key, id)
			if CinematicDB[own] ~= nil then kept[own] = CinematicDB[own] CinematicDB[own] = key == "ufOutline" and -1 or key:find("^ufBorder%u") and CinematicDB[own] or "general" end
		end
		CinematicDB["ufOwn_" .. id] = false
	end
	for _, key in ipairs(Sorted(UF)) do
		kept[key] = CinematicDB[key] -- (left out: as it is, the same before and after)
	end
	CinematicDB.ufTexture, CinematicDB.ufShape, CinematicDB.ufHealthColor = "general", "square", "class"
	CinematicDB.styleThemeKept = kept
	ORDER[#ORDER + 1] = "undone"
end
ORDER[#ORDER + 1] = "live"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
assert(not ns.newInstall, "loaded as a new install")
local db, live = ns.db, {}
for key, value in pairs(db) do live[key] = value end
local function Up(fn, wanted)
	for i = 1, 255 do
		local name, value = debug.getupvalue(fn, i)
		if not name then return nil end
		if name == wanted then return value end
	end
end
local Look = assert(Up(ns.RefreshPlateCastStyle, "Look") or Up(ns.PlateCastLook, "Look"), "Look not found")
local SizedAs = assert(Up(assert(Up(ns.MakeCastLookSample, "SizedAs") and ns.MakeCastLookSample or Up(ns.MakeCastLookSample, "bar"), "sized"), "SizedAs"), "SizedAs not found")
local ufKeys, castKeys = Sorted(UF), Sorted(CAST)
local on
local function Put(save)
	if on == save then return end
	on = save
	local from = (save == "live" or save == "undone") and live or ns.ProfileSettings(save)
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^uf%u") or key:find("^plateCast") or key:find("^playerCast") or key:find("^style") or key == "unitCastStyle")
			and not key:find("V1$") then db[key] = nil end
	end
	for key, value in pairs(from) do if key ~= "profiles" and key ~= "profile" and key ~= "liveProfile" then db[key] = value end end
	if save == "undone" then ns.UndoStyleTheme() end
	if ns.BumpSettings then ns.BumpSettings() end
end
local function Say(view, keys, border)
	local words, kind = {}, view[border]
	for _, key in ipairs(keys) do
		local value = view[key]
		if key:find("^" .. border .. "%u") and kind ~= "custom" then value = "-" end
		words[#words + 1] = key:gsub("^plateCast", ""):gsub("^uf", "") .. "=" .. tostring(value)
	end
	return table.concat(words, " ")
end
local WHAT = {}
for _, id in ipairs(FRAMES) do WHAT[#WHAT + 1] = "frame-" .. id end
for _, id in ipairs(BARS) do WHAT[#WHAT + 1] = "bar-" .. id end
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "ownlooks", fixed = { client = client },
	dims = { { "save", ORDER }, { "what", WHAT } },
	cell = function(c)
		Put(c.save)
		local kind, id = c.what:match("^(%a+)%-(%u+)$")
		if kind == "frame" then return (ns.StyleOn("ufStyle") and "on " or "off ") .. Say(ns.UnitStyleView(id), ufKeys, "ufBorder") end
		local sized = SizedAs(id, db)
		local wide = "game's"
		if type(sized) == "table" and sized.px then wide = sized.px .. "px" elseif type(sized) == "table" and sized.scale ~= 1 then wide = sized.scale end
		return Say(Look(id), castKeys, "plateCastBorder") .. " as=" .. tostring(Look(id).plateCastGameAs) .. " wide=" .. tostring(wide)
			.. (id == "PLAYER" and " quick=" .. tostring(ns.CastPlayerQuickOn(db)) or "")
	end,
})
local fails = 0
for _, cell in ipairs(cells) do if cell.outcome:find("^error:") then fails = fails + 1 end end
print(fails == 0 and "PASS ownlooks: no cell errors" or ("FAIL ownlooks: %d cells error"):format(fails))
-- luacheck: pop

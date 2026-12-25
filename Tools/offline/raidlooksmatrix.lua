-- Every raid frame group's look an existing player has, before and after Raid Frames' one page (ns.RaidLooksForImport,
-- Tools/raid-frames-one-page-plan.md): the audit kit's matrix (Tools/offline/matrix.lua), as ownlooksmatrix.lua's:
--   python -I Tools/audit.py diff "Tools/offline/raidlooksmatrix.lua forever" "Tools/offline/raidlooksmatrix.lua retail" --base <ref>
-- The saves: made up (the same each run), groups with looks of their own or parked ones, themes, General values,
-- switches off; as profiles, as the live settings, and with a theme pick undone after the update.
-- Each cell: every setting of that group's look as it's drawn.
-- The rule: nothing an existing player sees changes (no pins but that no cell errors, and that the update ran).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local IDS = { "RAID", "PARTY", "ARENA" }
local RF = { rfTexture = { "general", "game", "flat", "smooth" }, rfBorder = { "general", "game", "none", "thin", "custom" }, rfBorderSize = { 1, 3 },
	rfBorderR = { 0, 0.5 }, rfBorderG = { 0, 0.4 }, rfBorderB = { 0, 0.3 }, rfBack = { 0.5, 0.8 }, rfHealthColor = { "game", "class", "custom", "health" },
	rfHealthR = { 0.2, 0.9 }, rfHealthG = { 0.8, 0.1 }, rfHealthB = { 0.4 }, rfHealthMidR = { 1, 0.3 }, rfHealthLowG = { 0.15, 0.5 },
	rfGradient = { "off", "shade", "on" }, rfGradR = { 0.1, 0.6 }, rfGradDir = { "right", "down" }, rfGround = { 1, 0.4 },
	rfGroundColor = { "game", "custom" }, rfGroundR = { 0.1, 0.7 }, rfNameColor = { "game", "class", "white", "theme" },
	rfFont = { "general", "game", "morpheus" }, rfOutline = { -1, 0, 2 }, rfNameSize = { 1, 1.3 }, rfShadow = { "general", "on", "none" } }
local seed = 11
local function Roll(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
local function One(list) return list[Roll(#list)] end
local function Sorted(t) local list = {} for key in pairs(t) do list[#list + 1] = key end table.sort(list) return list end
local KEYS = Sorted(RF)
local function OwnKey(key, id)
	local part = key:match("^rfBorder(%u%l*)$")
	return part and "rfBorder_" .. id .. part or key .. "_" .. id
end
local function Made(i)
	local s = { rfStyle = Roll(6) > 1, styleGeneral = Roll(12) > 1 }
	if Roll(3) == 1 then s.styleTexture, s.styleBorder, s.styleBorderSize, s.styleBorderR = "smooth", One({ "game", "custom", "thick" }), 2, 0.6 end
	if Roll(4) == 1 then s.styleFont, s.styleOutline, s.styleShadow = "morpheus", 1, "on" end
	for _, key in ipairs(KEYS) do if Roll(3) == 1 then s[key] = One(RF[key]) end end
	for _, id in ipairs(IDS) do
		local how = Roll(4) -- (1: none, 2: parked, 3 and 4: its own)
		if how > 1 then
			if how > 2 then s["rfOwn_" .. id] = true end
			local most = Roll(3)
			for _, key in ipairs(KEYS) do
				local value = s[key]
				if Roll(4) <= most then value = One(RF[key]) end
				if i % 2 == 0 or value ~= nil then s[OwnKey(key, id)] = value end
			end
			s["rfStarted_" .. id] = true
			-- (Written by an older version, read by nothing: the size and color under their other name.)
			if Roll(3) == 1 then s["rfBorderSize_" .. id] = 3 end
		end
	end
	return s
end
local profiles, ORDER = { Live = {}, untouched = {} }, { "untouched" }
for i = 1, 100 do
	local name = ("save%03d"):format(i)
	profiles[name], ORDER[#ORDER + 1] = Made(i), name
end
-- (The live settings: a theme picked over them, undone after the update.)
CinematicDB = { profile = "Live", liveProfile = "Live", profileChosen = true, playerCastTabV1 = true, castPlateFollowsV1 = true, profiles = profiles }
-- (Saved by the version right before this one: every older once-only step done, ours not.)
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("ns%.db%.([%a]+V%d+) = true") do
	if key ~= "raidLooksV1" then CinematicDB[key] = true end
end
steps:close()
for key, value in pairs(Made(101)) do CinematicDB[key] = value end
CinematicDB.styleGeneral, CinematicDB.rfStyle = true, true
local kept = { styleTheme = "game", styleGeneral = true }
for _, id in ipairs(IDS) do
	kept["rfOwn_" .. id] = CinematicDB["rfOwn_" .. id] or false
	for _, key in ipairs({ "rfTexture", "rfBorder", "rfFont", "rfOutline", "rfShadow", "rfBorderSize", "rfBorderR" }) do
		local own = OwnKey(key, id)
		if CinematicDB[own] ~= nil then
			kept[own] = CinematicDB[own]
			CinematicDB[own] = key == "rfOutline" and -1 or key:find("^rfBorder%u") and CinematicDB[own] or "general"
		end
	end
	CinematicDB["rfOwn_" .. id] = false
end
for _, key in ipairs(KEYS) do kept[key] = CinematicDB[key] end -- (left out: as it is, the same before and after)
CinematicDB.rfTexture, CinematicDB.rfHealthColor = "general", "class"
CinematicDB.styleThemeKept = kept
ORDER[#ORDER + 1] = "undone"
ORDER[#ORDER + 1] = "live"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
assert(not ns.newInstall, "loaded as a new install")
local db, live = ns.db, {}
for key, value in pairs(db) do live[key] = value end
local on
local function Put(save)
	if on == save then return end
	on = save
	local from = (save == "live" or save == "undone") and live or ns.ProfileSettings(save)
	for key in pairs(db) do
		if type(key) == "string" and (key:find("^rf%u") or key:find("^style")) and not key:find("V1$") then db[key] = nil end
	end
	for key, value in pairs(from) do if key ~= "profiles" and key ~= "profile" and key ~= "liveProfile" then db[key] = value end end
	if save == "undone" then ns.UndoStyleTheme() end
	if ns.BumpSettings then ns.BumpSettings() end
end
local cells = dofile("Tools/offline/matrix.lua").Run({
	name = "raidlooks", fixed = { client = client },
	dims = { { "save", ORDER }, { "group", IDS } },
	cell = function(c)
		Put(c.save)
		local view = ns.RaidStyleView(c.group)
		local words, kind = {}, view.ufBorder
		for _, key in ipairs(KEYS) do
			local value = view[(key:gsub("^rf", "uf"))]
			if key:find("^rfBorder%u") and kind ~= "custom" then value = "-" end
			words[#words + 1] = key:gsub("^rf", "") .. "=" .. tostring(value)
		end
		return (ns.StyleOn("rfStyle") and "on " or "off ") .. table.concat(words, " ")
	end,
})
local fails = 0
for _, cell in ipairs(cells) do if cell.outcome:find("^error:") then fails = fails + 1 end end
-- (The update did its work: no copy left beside what it's the same as, no old markers. Not on the code before it.)
if ns.RaidLooksForImport then
	if not live.raidLooksV1 then fails = fails + 1 print("FAIL raidlooks: the update ran") end
	local same = 0
	for _, save in ipairs(ORDER) do
		if save ~= "undone" then
			local from = save == "live" and live or CinematicDB.profiles[save]
			from = type(from.settings) == "table" and from.settings or from
			for _, id in ipairs(IDS) do
				if from["rfStarted_" .. id] ~= nil or from["rfBorderSize_" .. id] ~= nil then same = same + 1 end
				if not from["rfOwn_" .. id] and save ~= "live" then
					for _, key in ipairs(KEYS) do if from[OwnKey(key, id)] ~= nil then same = same + 1 end end
				end
			end
		end
	end
	if same > 0 then fails = fails + 1 print("FAIL raidlooks: " .. same .. " copies left that nothing reads") end
end
print(fails == 0 and "PASS raidlooks: no cell errors" or ("FAIL raidlooks: %d"):format(fails))
-- luacheck: pop

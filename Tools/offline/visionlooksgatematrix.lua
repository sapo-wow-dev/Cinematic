-- The Visions' looks by Style's gates (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-06-vision-looks-without-style.md):
--   python -I Tools/offline/run.py Tools/offline/visionlooksgatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/visionlooksgatematrix.lua forever --base <ref>
-- Each Vision's look (its Style page: Damage Vision Look, Vitals Style, Quest
-- Talk Style, Quest Item Style, Roll Style, Emote Vision Style, Card Styles,
-- Range Hint Style) by every switch the gate reads: the Style part loaded or
-- left out (Load Style; LEFT_OUT_SWITCHES.styleGeneral, as the part's own
-- ModuleLeftOut sets it), Enable Style on/off, the look page's own switch
-- on/off, Enable Visions on/off, Visions Style on/off. Each cell:
--   look=  one of its settings as the Vision draws it (ns.StyleLook): saved or default
--   page=  its page's switch as the options grey by it (ns.PageSetting): on or grey
--   shared= its font on "general" (a shared setting): visions (Visions Style's),
--          general (Style General's), own (its own default), - (it has none)
--   scale= Visions Style's text size on every Vision (ns.VisionTextScale)
-- The rule (2026-12-06, the user: "we still need to style our visions because
-- we make them"): with Style left out a Vision's look still goes by its page,
-- under Enable Visions (Style's master is gone with it); Visions Style still
-- applies; only Style General's own values fall back to each Vision's own.
-- With Style loaded nothing changes: Enable Style still holds them.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db

-- name, its page's switch, how its settings' keys start, how its code reads its look.
local VISIONS = {
	{ "damage", "damageVisionLook", "damageVision" },
	{ "vitals", "lowHealthStyle", "lowHealth" },
	{ "questtalk", "questTalkStyled", "questTalk" },
	{ "questitem", "questItemStyle", "questItem" },
	{ "roll", "rollStyle", "roll" },
	{ "emote", "emoteStyle", "emote", read = function()
		return ns.StyleLook("emoteVision", ns.db ~= nil and not ns.StyleOn("emoteStyle")) end },
	{ "cards", "cards", "card" },
	{ "range", "rangeHintStyle", "rangeHint" },
}
local SWITCHES = {}
for _, v in ipairs(VISIONS) do SWITCHES[v[2]] = true end
SWITCHES.emoteVision, SWITCHES.visionsStyle = true, true
local SIZES = { damageVisionTextSize = true, questTalkTextSize = true, rollTextSize = true }

-- A plain setting of each (a string, none of the shared ones, no switch), and
-- its shared font if it has one: picked the same way on old code and new.
local byName = {}
for _, v in ipairs(VISIONS) do
	local keys, font = {}, nil
	for key, value in pairs(ns.DEFAULTS) do
		if key:sub(1, #v[3]) == v[3] and type(value) == "string" and not SWITCHES[key] and not SIZES[key]
			and not (ns.SHARED_STYLE and ns.SHARED_STYLE[key]) and not key:find("^.-Tab")
			and not ns.PageSwitchOf(key) then -- (none under a tab: the page's own switch alone)
			keys[#keys + 1] = key
		end
	end
	table.sort(keys)
	for key, entry in pairs(ns.SHARED_STYLE or {}) do
		if entry.kind == "font" and entry.visions and key:sub(1, #v[3]) == v[3] and (not font or key < font) then
			font = key
		end
	end
	v.key, v.font = keys[1], font
	byName[v[1]] = v
end

local names = {}
for _, v in ipairs(VISIONS) do if v.key then names[#names + 1] = v[1] end end

local SAVED_KEYS = { "styleGeneral", "visionsAll", "visionsStyle", "visionStyleFont", "styleFont", "visionStyleTextSize" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "vision-looks-gate-retail" or "vision-looks-gate",
	fixed = { client = client },
	dims = {
		{ "vision", names },
		{ "module", { "loaded", "out" } },
		{ "styleGeneral", { "on", "off" } },
		{ "look", { "on", "off" } },
		{ "visions", { "on", "off" } },
		{ "visionsStyle", { "on", "off" } },
	},
	cell = function(c)
		local v = byName[c.vision]
		local was = {}
		for _, key in ipairs(SAVED_KEYS) do was[key] = db[key] end
		local wasEmote = db.emoteVision
		local wasSwitch, wasKey, wasFont = db[v[2]], db[v.key], v.font and db[v.font]
		db.styleGeneral = c.styleGeneral == "on"
		db.visionsAll = c.visions == "on"
		db.visionsStyle = c.visionsStyle == "on"
		db[v[2]] = c.look == "on"
		db.emoteVision = true -- (Emote Vision itself on: its look reads under it; off on a fresh install)
		db[v.key] = "SAVED"
		db.visionStyleFont, db.styleFont, db.visionStyleTextSize = "VFONT", "GFONT", 1.2
		if v.font then db[v.font] = "general" end
		ns.LEFT_OUT_SWITCHES.styleGeneral = c.module == "out" or nil
		local out
		local ok, err = pcall(function()
			local look = v.read and v.read() or ns.StyleLook(v[2])
			local value = look[v.key]
			local shared = "-"
			if v.font then
				local font = look[v.font]
				shared = font == "VFONT" and "visions" or font == "GFONT" and "general" or "own"
			end
			out = ("look=%s page=%s shared=%s scale=%s"):format(value == "SAVED" and "saved" or "default",
				ns.PageSetting(v[2]) and "on" or "grey", shared, tostring(ns.VisionTextScale()))
		end)
		ns.LEFT_OUT_SWITCHES.styleGeneral = nil
		for _, key in ipairs(SAVED_KEYS) do db[key] = was[key] end
		db[v[2]], db[v.key] = wasSwitch, wasKey
		db.emoteVision = wasEmote
		if v.font then db[v.font] = wasFont end
		if not ok then return "error: " .. tostring(err) end
		return out
	end,
	-- What's right: with Style loaded, as it was (Enable Style holds them; Card
	-- and Emote Vision's looks under Enable Visions too, their own switches);
	-- with Style left out, each look by its page under Enable Visions,
	-- Visions Style on top, Style General's values the Visions' own.
	pins = (function()
		-- (Each rule for every Vision: one with no shared font says "-" for it.)
		local rules = {
			{ "", "default", "grey", "own", "1" },
			-- (Loaded, Enable Style on: the scale whatever the page; the look by its page.)
			{ "module=loaded styleGeneral=on visionsStyle=on", "default", "grey", "own", "1.2" },
			{ "module=loaded styleGeneral=on look=on visionsStyle=on", "saved", "on", "visions", "1.2" },
			{ "module=loaded styleGeneral=on look=on visionsStyle=off", "saved", "on", "general", "1" },
			-- (Left out: Visions Style's scale whatever the page.)
			{ "module=out visionsStyle=on", "default", "grey", "own", "1.2" },
			{ "module=out look=on visions=on visionsStyle=on", "saved", "on", "visions", "1.2" },
			{ "module=out look=on visions=on visionsStyle=off", "saved", "on", "own", "1" },
		}
		-- (Card and Emote Vision: their own switches are under Enable Visions,
		-- loaded or not. Emote Vision Style's page greys by Enable Style alone.)
		for _, name in ipairs({ "cards", "emote" }) do
			local page = name == "emote" and "on" or "grey"
			rules[#rules + 1] = { "module=loaded styleGeneral=on look=on visions=off visionsStyle=on",
				"default", page, "own", "1.2", only = name }
			rules[#rules + 1] = { "module=loaded styleGeneral=on look=on visions=off visionsStyle=off",
				"default", page, "own", "1", only = name }
		end
		-- (Card Vision's switch is the Vision's own, under Enable Visions, not
		-- Enable Style: its page isn't greyed by Enable Style.)
		for _, size in ipairs({ { "on", "1" }, { "off", "1" } }) do
			rules[#rules + 1] = { "module=loaded styleGeneral=off look=on visions=on visionsStyle=" .. size[1],
				"default", "on", "own", size[2], only = "cards" }
		end
		-- (Damage Vision's look is on its own page since 2026-12-26: under Enable Visions, not Enable Style, loaded or
		-- not. Style General's shared font still needs Enable Style.)
		for _, rule in ipairs({
			{ "module=loaded styleGeneral=on look=on visions=off visionsStyle=on", "default", "grey", "own", "1.2" },
			{ "module=loaded styleGeneral=on look=on visions=off visionsStyle=off", "default", "grey", "own", "1" },
			{ "module=loaded styleGeneral=off look=on visions=on", "saved", "on", "own", "1" },
		}) do
			-- (The dialogue's and the quest item button's too, on Quest Vision's page since 2026-12-25.)
			for _, name in ipairs({ "damage", "questtalk", "questitem" }) do
				local copy = { only = name }
				for i, value in ipairs(rule) do copy[i] = value end
				rules[#rules + 1] = copy
			end
		end
		-- (Range Hint Style's switch is under no other (Visions/RangeHint.lua):
		-- its page greys and its look goes by its own switch alone, loaded or not;
		-- Enable Visions off turns Range Vision itself off.)
		-- (8e5c7a42: Range Style greys with Enable Style off; left out with
		-- Visions off, its look is the default. Pins updated at the checkup of
		-- 2026-12-11, OK'd by the user.)
		for _, rule in ipairs({
			{ "module=loaded styleGeneral=off look=on", "default", "grey", "-", "1" },
			{ "module=out look=on visions=off visionsStyle=on", "default", "grey", "-", "1.2" },
			{ "module=out look=on visions=off visionsStyle=off", "default", "grey", "-", "1" },
		}) do
			rule.only = "range"
			rules[#rules + 1] = rule
		end
		local pins = {}
		for _, name in ipairs(names) do
			local fontless = not byName[name].font
			for _, r in ipairs(rules) do
				if not r.only or r.only == name then
					pins[#pins + 1] = { ("vision=%s %s"):format(name, r[1]), ("look=%s page=%s shared=%s scale=%s"):format(
						r[2], r[3], fontless and "-" or r[4], r[5]) }
				end
			end
		end
		return pins
	end)(),
})

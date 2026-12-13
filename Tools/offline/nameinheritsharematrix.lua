-- Name Style's settings whose default is "inherit" (NameRowLook.lua), taken from an import or a
-- backup whatever kind their values are (Profiles/Profiles.lua: ns.KnownProfileSetting; the
-- audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/nameinheritsharematrix.lua [forever|retail] < /dev/null
-- It asked for the default's type, a word, so every number and on/off of theirs was dropped.
-- Every setting (ns.NAME_LOOK_GAME: what the game's look gives it, so its kind), on Default
-- (plateName<setting>) and on a kind's row (nameLookFriends<setting>); the last two rows are
-- Recent allies', whose own default isn't "inherit". Each cell: taken or refused.
-- luacheck: push ignore 111 112 113

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local settings = {}
for setting in pairs(ns.NAME_LOOK_GAME) do settings[#settings + 1] = setting end
table.sort(settings)

-- (A value of each kind the page saves for a setting: the game's kind, changed.)
local function Value(setting, kind)
	local game = ns.NAME_LOOK_GAME[setting]
	if kind == "inherit" then return "inherit" end
	if kind == "wrong" then return type(game) == "number" and true or 1.2 end
	if type(game) == "number" then return game + 1 end
	if type(game) == "boolean" then return not game end
	return "custom"
end
local PREFIX = { all = "plateName", friends = "nameLookFriends", recent = "nameLookRecentAllies" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "name-inherit-share",
	fixed = { client = client },
	dims = {
		{ "row", { "all", "friends", "recent" } },
		{ "setting", settings },
		{ "value", { "own", "inherit", "wrong" } },
	},
	cell = function(c)
		local key = PREFIX[c.row] .. c.setting
		if ns.DEFAULTS[key] == nil and ns.NameRowDefault(key) == nil then return "no such row" end
		return ns.KnownProfileSetting(key, Value(c.setting, c.value)) and "taken" or "refused"
	end,
	expect = function(c)
		local key = PREFIX[c.row] .. c.setting
		if ns.DEFAULTS[key] == nil and ns.NameRowDefault(key) == nil then return "no such row" end
		return c.value == "wrong" and "refused" or "taken"
	end,
})
-- luacheck: pop

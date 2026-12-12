-- A style theme picked before Range Vision came: does it read "(changed)", and
-- does Range Vision take its colors (the audit kit's matrix; fix card
-- Tools/audits/2026-12-12-range-vision-theme.md):
--   python -I Tools/offline/run.py Tools/offline/rangethemematrix.lua [forever|retail] < /dev/null
-- Saved settings as an update finds them: the theme, every setting of it but
-- Range Vision's (none yet), or one of them yours already; the once-only
-- updates, then the defaults filled in, as at login. What: the live settings,
-- or a saved profile holding the theme, loaded after.
local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.RunMigrations()
local db = ns.db
for k, v in pairs(ns.DEFAULTS) do if db[k] == nil then db[k] = v end end

local function Login()
	ns.newInstall = false
	db.rangeThemeFillV1 = nil
	ns.RunMigrations()
	for k, v in pairs(ns.DEFAULTS) do if db[k] == nil then db[k] = v end end
end
local function Strip(store)
	for key in pairs(store) do
		if type(key) == "string" and key:find("^rangeHint") then store[key] = nil end
	end
end

Matrix.Run({
	name = "range-theme", fixed = { client = client },
	dims = { { "theme", { "game", "reel", "last" } }, { "where", { "live", "profile" } }, { "own", { "none", "red" } } },
	cell = function(c)
		local key = c.theme
		if key == "last" then
			for _, theme in ipairs(ns.StyleThemeList()) do
				if theme.key ~= "game" and theme.key ~= "reel" then key = theme.key end
			end
		end
		db.profiles = {}
		ns.ApplyStyleTheme(key)
		Strip(db)
		if c.own == "red" then db.rangeHintR = 0.123 end
		if c.where == "profile" then
			-- (Another theme live, this one in a saved copy: its keys read back over the live ones.)
			local copy = {}
			for k, v in pairs(db) do if type(v) ~= "table" then copy[k] = v end end
			db.profiles = { Mine = { settings = copy } }
			ns.ApplyStyleTheme("game")
			Login()
			for k, v in pairs(db.profiles.Mine.settings) do db[k] = v end
		else
			Login()
		end
		db.profiles = {}
		local theirs = false -- (one color can be the default's: Silver Screen's red is)
		for _, part in ipairs({ "R", "G", "B" }) do
			if db["rangeHint" .. part] ~= ns.DEFAULTS["rangeHint" .. part] then theirs = true end
		end
		return ("%s, color %s"):format(ns.StyleThemeEdited() and "changed" or "as picked",
			db.rangeHintR == 0.123 and "yours" or theirs and "the theme's" or "default")
	end,
	expect = function(c)
		if c.own == "red" then return "changed, color yours" end
		return c.theme == "game" and "as picked, color default" or "as picked, color the theme's"
	end,
})

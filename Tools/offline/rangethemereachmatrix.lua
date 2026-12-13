-- The Pages tab's Theme tick for Visions and Range Vision's own style keys
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-range-theme-tick.md):
--   python -I Tools/offline/run.py Tools/offline/rangethemereachmatrix.lua [forever|retail] < /dev/null
-- tick: themes reach Visions (as it comes), or don't. how: a theme picked with
-- Range Vision's keys there, or picked before it came (the once-only update
-- fills its keys). own: one of its colors yours. Each cell: whether Range
-- Vision took the theme's color, and whether the theme reads "(changed)".
local client = arg and arg[1] or "forever"
local Matrix = dofile("Tools/offline/matrix.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.RunMigrations()
local db = ns.db
local function Fill()
	for k, v in pairs(ns.DEFAULTS) do if db[k] == nil then db[k] = v end end
end
local function Strip()
	for key in pairs(db) do
		if type(key) == "string" and key:find("^rangeHint") then db[key] = nil end
	end
end
Fill()

Matrix.Run({
	name = "range-theme-reach", fixed = { client = client },
	dims = { { "tick", { "on", "off" } }, { "how", { "picked", "update" } }, { "own", { "none", "red" } } },
	cell = function(c)
		db.styleThemeReachVisions = nil
		ns.ApplyStyleTheme("game")
		Strip()
		Fill()
		if c.tick == "off" then db.styleThemeReachVisions = false end
		if c.own == "red" then db.rangeHintR = 0.123 end
		ns.ApplyStyleTheme("reel")
		if c.how == "update" then
			Strip()
			if c.own == "red" then db.rangeHintR = 0.123 end
			ns.newInstall, db.rangeThemeFillV1 = false, nil
			ns.RunMigrations()
			Fill()
		end
		local theirs = false
		for _, part in ipairs({ "R", "G", "B" }) do
			if db["rangeHint" .. part] ~= ns.DEFAULTS["rangeHint" .. part] then theirs = true end
		end
		local out = ("%s, color %s"):format(ns.StyleThemeEdited() and "changed" or "as picked",
			db.rangeHintR == 0.123 and "yours" or theirs and "the theme's" or "default")
		db.styleThemeReachVisions = nil
		return out
	end,
	expect = function(c)
		if c.tick == "off" then return "as picked, color " .. (c.own == "red" and "yours" or "default") end
		if c.own == "red" and c.how == "update" then return "changed, color yours" end
		return "as picked, color the theme's"
	end,
})

-- Reset page and the Show in lists' rows: what's yours stays, the page's own
-- goes back, a part's rule too. The audit kit's matrix:
--   python -I Tools/offline/run.py Tools/offline/resetyoursmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/resetyoursmatrix.lua forever --base <ref>
-- Found by the checkup of 2026-12-12: the Scenes page's reset cleared the When
-- of your own triggers and added copies (their rows stayed, with nowhere to
-- play), and a unit frame part's rule outlived its page's reset.
-- row: own (a trigger of yours), copy (a second row of a built-in one),
-- builtin, part (the Target's threat), other (a row no page has). Its setting
-- changed, then its page reset: "kept" or "reset". twice: reset a second time.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local mine = assert(ns.AddCustomTrigger("key:1", "move", "cozy", "yours"), "no trigger added")
if ns.MakeLazyPages then ns.MakeLazyPages("reset yours matrix") end

local builtin
for _, trigger in ipairs(ns.CAMERA_TRIGGERS) do
	if not trigger.custom and not builtin then builtin = trigger.key end
end
local PART = "unitPartTargetThreat"
local ROWS = { own = ns.CameraRowKey(mine), copy = ns.CameraRowKey(builtin .. "2"),
	builtin = ns.CameraRowKey(builtin), part = PART, other = "offline:no page's row" }

-- The page a row is on: by its In combat tick, kept there before and after the fix.
local function PageOf(row)
	for name, page in pairs(ns.PageSettings()) do
		local canvas = ns.settingsCanvases[name]
		if canvas and canvas.content and page.rows.combatShow and page.rows.combatShow[row] ~= nil then
			return canvas.content
		end
	end
end
local scenes, parts = assert(PageOf(ROWS.builtin), "no Scenes page"), assert(PageOf(PART), "no parts' page")

local LISTS = { "combatShow", "calmShow", "worldShow", "cityShow", "instanceShow", "frameRules", "rowFollow" }
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "reset-yours",
	fixed = { client = client },
	dims = { { "row", { "own", "copy", "builtin", "part", "other" } }, { "list", LISTS }, { "reset", { "once", "twice" } } },
	cell = function(c)
		local row = ROWS[c.row]
		local list = db[c.list]
		local was = list[row]
		local values = c.list == "frameRules" and { "combat", "target" } or c.list == "rowFollow" and { "player", "target" }
			or { true, false }
		local kept = 0
		for _, value in ipairs(values) do
			db[c.list][row] = value
			for _ = 1, c.reset == "twice" and 2 or 1 do
				StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, c.row == "part" and parts or scenes)
			end
			if db[c.list][row] == value then kept = kept + 1 end
		end
		db[c.list][row] = was
		return kept == #values and "kept" or "reset"
	end,
	pins = {
		{ "", "kept" },
		{ "row=builtin", "reset" },
		{ "row=part", "reset" },
		{ "row=part list=rowFollow", "kept" }, -- (a part can't follow a row: nothing writes it)
	},
})
if (cells.fails or 0) > 0 then os.exit(1) end

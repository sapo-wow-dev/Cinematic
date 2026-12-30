-- The title under a name takes the name's color as it changes (the audit kit's matrix; card
-- Tools/audits/2026-12-29-title-color.md):
--   python -I Tools/offline/run.py Tools/offline/titlecolormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/titlecolormatrix.lua forever --base <ref>
-- A reputation gone up turns an NPC's name from yellow to green with no event for its plate: the name follows on its own, its
-- title stayed yellow. source: where the name takes its color, its reaction (UnitSelectionColor: how names start) or the
-- game's own text on the plate. line: the title's color its name's, or the title's own. change: the name's color changes, or not.
-- Each cell: the title's color, and how many times it was laid out again in the 3 s after (its cost).
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local clock, SELECTION, source = 100, { 1, 1, 0 }, nil
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return clock end
	InCombatLockdown = function() return false end
	UnitClass, UnitIsPlayer = function() return nil end, function() return false end
	UnitGUID = function() return "Creature-0-1-2-3-11502-5" end
	UnitPlayerControlled = function() return false end
	UnitSelectionColor = function() return SELECTION[1], SELECTION[2], SELECTION[3], 1 end
end)
-- luacheck: pop
-- (Names in the game's own color: what a reputation changes.)
local look = ns.NameLookValue
ns.NameLookValue = function(row, setting, ...)
	if setting == "Colour" then return source == "reaction" end
	return look(row, setting, ...)
end
local Matrix = dofile("Tools/offline/matrix.lua")
local COLOR = { yellow = { 1, 1, 0 }, green = { 0, 1, 0 } }
local color = COLOR.yellow
-- (DrawName itself, its own reading of the game's color stood in for: the step under test is what follows it.)
local laid, title = 0, nil
local refresh = ns.RefreshPlateGuild
Matrix.Run({
	name = "title-color",
	fixed = { client = client },
	dims = { { "source", { "reaction", "game" } }, { "change", { "none", "green" } }, { "line", { "name's", "own" } } },
	cell = function(c)
		local parent = CreateFrame("Frame")
		local text, name = parent:CreateFontString(), parent:CreateFontString()
		text.plate, text.size, text.y = parent, 12, 0
		local r, g, b = 1, 1, 1
		rawset(text, "SetTextColor", function(_, nr, ng, nb) r, g, b = nr, ng, nb end)
		rawset(text, "GetTextColor", function() return r, g, b, 1 end)
		rawset(text, "GetAlpha", function() return 1 end)
		rawset(name, "GetTextColor", function() return color[1], color[2], color[3], 1 end)
		rawset(name, "GetText", function() return "Myizz Luckycatch" end)
		ns.RefreshPlateGuild = function(plate)
			if plate ~= parent then return refresh(plate) end
			laid = laid + 1
			title = c.line == "own" and "own" or (text.baseR == 1 and "yellow" or "green")
		end
		source = c.source
		color, SELECTION = COLOR.yellow, COLOR.yellow
		text.dirty = true
		ns.platePartsDrawLines(text, name, "nameplate1")
		laid = 0
		if c.change == "green" then
			if c.source == "reaction" then SELECTION = COLOR.green else color = COLOR.green end
		end
		for _ = 1, 12 do -- (4 a second)
			clock = clock + 0.25
			ns.platePartsDrawLines(text, name, "nameplate1")
		end
		ns.RefreshPlateGuild = refresh
		return ("%s, laid out %d"):format(title, laid)
	end,
	pins = {
		{ "line=name's change=none", "yellow, laid out 0" }, { "line=own change=none", "own, laid out 0" },
		{ "line=name's change=green", "green, laid out 1" }, { "line=own change=green", "own, laid out 1" },
	},
})
wow.Fire("PLAYER_LOGOUT")

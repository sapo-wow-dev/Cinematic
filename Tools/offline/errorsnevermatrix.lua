-- Menus & Info > Error Messages with its switch off: clicking one of its answers turns the switch on with only that answer
-- (S.Need), the others off. The audit kit's matrix, 2026-12-26 checkup:
--   python -I Tools/offline/run.py Tools/offline/errorsnevermatrix.lua [forever|retail] < /dev/null
-- Each cell: what's hidden after, or the error (the hidden errors were left as a list, which the error text can't read).
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return false end
	-- (Four of the game's messages, their numbers as on WoW Forever: errortext.lua.)
	local KINDS = { [173] = "ERR_OUT_OF_RANGE", [217] = "ERR_NO_ATTACK", [244] = "ERR_GENERIC_NO_TARGET", [61] = "ERR_SPELL_COOLDOWN" }
	for id, name in pairs(KINDS) do
		rawset(_G, "LE_GAME_" .. name, id)
		rawset(_G, name, name:sub(5):lower())
	end
	GetGameMessageInfo = function(id) return KINDS[id], 1 end
	BLACK_LISTED_MESSAGE_TYPES = {}
end)
local S, db, Errors = ns.ShowRow, ns.db, ns.ErrorText
ns.MakeLazyPages("errorsnevermatrix")
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "errors-never-" .. client,
	fixed = { client = client },
	dims = { { "switch", { "on", "off" } }, { "had", { "none", "one" } }, { "click", { "outside", "never" } } },
	cell = function(c)
		local entries = Errors.Common()
		db.handleErrors, db.hideErrorTypes, db.errorsHideOutside = true, "", false
		if c.had == "one" then Errors.SetHidden(entries[1], true) end
		db.handleErrors = c.switch == "on"
		ns.BumpSettings()
		S.Need("handleErrors", c.click)
		if c.click == "never" then Errors.SetHidden(entries[2], true) end
		ns.BumpSettings()
		local first, second = Errors.State(entries[1]) == "on", Errors.State(entries[2]) == "on"
		return ("%s %s first=%s second=%s"):format(db.handleErrors and "on" or "off", type(db.hideErrorTypes), tostring(first), tostring(second))
	end,
	expect = function(c)
		-- (Switch off, Hide outside clicked: only that one comes on. Its own chip clicked: what was hidden comes along.)
		local first = c.had == "one" and (c.switch == "on" or c.click == "never")
		return ("on string first=%s second=%s"):format(tostring(first), tostring(c.click == "never"))
	end,
})

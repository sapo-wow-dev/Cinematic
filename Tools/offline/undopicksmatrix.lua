-- Undo of "Use ours" and "Keep yours" on the Game Settings page (fix card Tools/audits/2026-12-29-undo-game-settings.md; the
-- audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/undopicksmatrix.lua [forever|retail] < /dev/null
-- before: how the setting stood: ours (Cinematic's value in use), changed (you changed it since), kept (Keep yours picked
-- before). pick: the button. then_: undone, or undone and redone. Each cell: the game's value (yours 1, ours 0, your change 5),
-- "kept" when it's marked as yours for good, and what goes back as Cinematic lets go of it.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local NAME = "ObjectSelectionCircle"
local cvars = setmetatable({}, { __index = function() return "1" end })
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_CVar = { SetCVar = function(name, value) cvars[name] = tostring(value) end, GetCVar = function(name) return cvars[name] end,
		GetCVarDefault = function() return "1" end }
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	debugstack = function() return "Interface/AddOns/CinematicDev/Core.lua:1: in function 'WriteCVar'" end
end)
local db = ns.db
db.cvarsLeftAlone, db.savedCVars = db.cvarsLeftAlone or {}, db.savedCVars or {}
local SET = ns.CVarSet("Offline circle", "undopicksmatrix.lua", { playerWins = true, values = { [NAME] = "0" } })
ns.SettingIds() -- (builds the pages)
local page = ns.GameSettingsPage
local function Click(key)
	page.SetFilter(NAME)
	for _, line in ipairs(page.lines) do
		if line:IsShown() and line.settingKey == "cvar:" .. NAME then line[key]:GetScript("OnClick")(line[key]) return end
	end
	error("no row")
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({ name = "undo-picks", fixed = { client = client },
	dims = { { "before", { "ours", "changed", "kept" } }, { "pick", { "ours", "yours" } }, { "after", { "undo", "undo+redo" } } },
	cell = function(c)
		ns.ApplyCVarSet(SET, false)
		db.cvarsLeftAlone[NAME], db.savedCVars[NAME] = nil, nil
		cvars[NAME] = "1"
		ns.ApplyCVarSet(SET, true)
		if c.before == "changed" then SetCVar(NAME, "5") elseif c.before == "kept" then ns.KeepYourCVar(NAME) end
		ns.ClearEdits()
		-- (Only the buttons the row has.)
		if c.before == "ours" and c.pick == "ours" or c.before == "kept" and c.pick == "yours" then return "no button" end
		Click(c.pick)
		ns.UndoEdit()
		if c.after == "undo+redo" then ns.RedoEdit() end
		local now, kept = cvars[NAME], db.cvarsLeftAlone[NAME] and " kept" or ""
		ns.ApplyCVarSet(SET, false)
		return now .. kept .. ", then " .. cvars[NAME]
	end,
	pins = {
		{ "before=ours", "0, then 1" },
		{ "before=ours after=undo+redo", "1 kept, then 1" },
		{ "before=ours pick=ours", "no button" },
		{ "before=changed", "5, then 5" },
		{ "before=changed pick=ours after=undo+redo", "0, then 5" },
		{ "before=changed pick=yours after=undo+redo", "5 kept, then 5" },
		{ "before=kept pick=ours after=undo", "1 kept, then 1" },
		{ "before=kept pick=ours after=undo+redo", "0, then 1" },
		{ "before=kept pick=yours", "no button" },
	},
})
-- luacheck: pop

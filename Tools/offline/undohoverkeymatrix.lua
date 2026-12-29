-- Undo and a Mouseover group's first Hide/show key (fix card Tools/audits/2026-12-29-undo-hover-key.md; the audit kit's
-- matrix):
--   python -I Tools/offline/run.py Tools/offline/undohoverkeymatrix.lua [forever|retail] < /dev/null
-- groups: the defaults, never changed, or the player's own copy. walk: what's done on the page. Each cell: whether F9 is the
-- group's ("works"), a key of no group ("dead key"), or not set ("no key"); and the group's name.
-- Deleted or reset, then undone (B314): fix card Tools/audits/2026-12-29-undo-deleted-group-key.md.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local keys = {}
local clock = dofile("Tools/offline/checkkit.lua").Clock()
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return false end
	IsShiftKeyDown, IsControlKeyDown, IsAltKeyDown = InCombatLockdown, InCombatLockdown, InCombatLockdown
	GetBindingKey = function(action)
		local list = {}
		for key, each in pairs(keys) do if each == action then list[#list + 1] = key end end
		table.sort(list)
		return unpack(list)
	end
	GetBindingAction = function(key) return keys[key] or "" end
	SetBinding = function(key, action) keys[key] = action return true end
	SaveBindings, GetCurrentBindingSet = function() end, function() return 1 end
	GetBindingText = function(key) return key end
	IsMouseButtonDown = function() return false end
end)
ColorPickerFrame = nil
clock.Install()
local function Settle() clock.RunWaiting(5) end
local db = ns.db
db.mouseover = true
ns.BumpSettings()
ns.MakeLazyPages("undohoverkeymatrix")
local P = ns.showPages["Mouseover groups"]
ns.UndoPageShown = function() return "Mouseover groups" end
ns.SettingsChanged = function() ns.BumpSettings() end
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
local start = Copy(ns.GetHoverGroups())
P.Layout()
for _, card in ipairs(P.cards or {}) do for _, line in ipairs(card.lines or {}) do if line.sub or line.body then pcall(P.Open, line, true) end end end
local button, deleter
for _, frame in ipairs(wow.frames) do
	if not button and rawget(frame, "delete") and rawget(frame, "keys") then button, deleter = frame.keys[1], frame.delete end
end
local function Group() return ns.GetHoverGroups()[1] end
local function Edit(fn) fn() ns.LookForEdits(true) Settle() end
local WALKS = {
	["key"] = "k", ["key, other, undo"] = "kou", ["key, other, undo, redo"] = "kour", ["key, undo"] = "ku", ["key, undo, redo"] = "kur",
	["key, delete"] = "kd", ["key, delete, undo"] = "kdu", ["key, delete, undo, redo"] = "kdur", ["key, delete, undo 2"] = "kduu",
	["key, delete, key taken, undo"] = "kdtu", ["key, reset, undo"] = "kRu", ["key, reset, undo, redo"] = "kRur",
	["name, key, undo 2"] = "nkuu", ["name, key, undo 2, redo 2"] = "nkuurr", ["other, key, undo"] = "oku",
}
local STEPS = {
	k = function() button:GetScript("OnKeyDown")(button, "F9") Settle() end,
	o = function() Edit(function() db.mouseoverHold = (db.mouseoverHold or 0) + 1 end) end,
	n = function() Edit(function()
		if not db.hoverGroups then db.hoverGroups = ns.CopyHoverGroups() end
		db.hoverGroups[1].name = "Named"
	end) end,
	-- (Deleted, and the page's Reset, which puts the list back: a step each. t: F9 bound to something of the game's since.)
	d = function() Edit(function() deleter:GetScript("OnClick")(deleter) end) end,
	R = function() Edit(function()
		local was = db.hoverGroups
		ns.NameEdit("Reset page")
		db.hoverGroups = nil
		ns.ForgetLostHoverKeys(was)
	end) end,
	t = function() keys.F9 = "JUMP" end,
	u = function() ns.UndoEdit() Settle() end,
	r = function() ns.RedoEdit() Settle() end,
}
local Matrix = dofile("Tools/offline/matrix.lua")
local names = {}
for name in pairs(WALKS) do names[#names + 1] = name end
table.sort(names)
Matrix.Run({ name = "undo-hover-key", fixed = { client = client }, dims = { { "groups", { "default", "own" } }, { "walk", names } },
	cell = function(c)
		ns.WatchEdits(false)
		for key in pairs(keys) do keys[key] = nil end
		db.hoverGroups, db.hoverKeyTop, db.mouseoverHold = c.groups == "own" and Copy(start) or nil, nil, 1
		ns.BumpSettings()
		ns.ClearEdits()
		ns.WatchEdits(true)
		Settle()
		for step in WALKS[c.walk]:gmatch(".") do STEPS[step]() end
		local action = keys.F9
		local state = not action and "no key" or action == ns.HoverKeyAction(Group()) and "works" or "dead key"
		return state .. (Group().name == "Named" and ", named" or "")
	end,
	expect = function(c)
		local w = WALKS[c.walk]
		if w == "kdtu" then return "dead key" end -- (the game's now: it stays)
		local gone = w == "ku" or w == "nkuu" or w == "oku" or w == "kd" or w == "kdur" or w == "kduu" or w == "kRur"
		return (gone and "no key" or "works") .. (w == "nkuurr" and ", named" or "")
	end,
})
-- luacheck: pop

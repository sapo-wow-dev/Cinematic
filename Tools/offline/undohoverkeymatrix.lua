-- Undo and a Mouseover group's first Hide/show key (fix card Tools/audits/2026-12-29-undo-hover-key.md; the audit kit's
-- matrix):
--   python -I Tools/offline/run.py Tools/offline/undohoverkeymatrix.lua [forever|retail] < /dev/null
-- groups: the defaults, never changed, or the player's own copy. walk: what's done on the page. Each cell: whether F9 is the
-- group's ("works"), a key of no group ("dead key"), or not set ("no key"); and the group's name.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local keys, later = {}, {}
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
C_Timer.After = function(_, fn) later[#later + 1] = fn end
local function Settle()
	for _ = 1, 5 do
		local now = later
		later = {}
		for _, fn in ipairs(now) do fn() end
	end
end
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
local button
for _, frame in ipairs(wow.frames) do
	if not button and rawget(frame, "delete") and rawget(frame, "keys") then button = frame.keys[1] end
end
local function Group() return ns.GetHoverGroups()[1] end
local function Edit(fn) fn() ns.LookForEdits(true) Settle() end
local WALKS = {
	["key"] = "k", ["key, other, undo"] = "kou", ["key, other, undo, redo"] = "kour", ["key, undo"] = "ku", ["key, undo, redo"] = "kur",
	["name, key, undo 2"] = "nkuu", ["name, key, undo 2, redo 2"] = "nkuurr", ["other, key, undo"] = "oku",
}
local STEPS = {
	k = function() button:GetScript("OnKeyDown")(button, "F9") Settle() end,
	o = function() Edit(function() db.mouseoverHold = (db.mouseoverHold or 0) + 1 end) end,
	n = function() Edit(function()
		if not db.hoverGroups then db.hoverGroups = ns.CopyHoverGroups() end
		db.hoverGroups[1].name = "Named"
	end) end,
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
		local gone = w == "ku" or w == "nkuu" or w == "oku"
		return (gone and "no key" or "works") .. (w == "nkuurr" and ", named" or "")
	end,
})
-- luacheck: pop

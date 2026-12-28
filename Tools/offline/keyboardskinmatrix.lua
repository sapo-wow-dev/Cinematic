-- The Keyboard Map's window as it opens: its look put on, its events listened to (B288; the audit kit's matrix, fix card
-- Tools/audits/2026-12-28-keyboard-map-skin.md):
--   python -I Tools/offline/run.py Tools/offline/keyboardskinmatrix.lua [forever|retail] < /dev/null
-- time: the first time it opens, or again. how: to stay, or while its key's held.
-- Each cell: whether the look left for it (ns.ApplyMenuSkin) ran as it opened, whether it listens open and shut.
-- luacheck: push ignore 111 112 113 121 122 212
local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CinematicDB", { loadQoL = true })
	w.Methods.HasFocus = function() return false end
	w.Methods.IsTruncated = function() return false end
end)
rawset(_G, "GetBindingAction", function() return "" end)
rawset(_G, "GetShapeshiftFormInfo", function() end)
rawset(_G, "GetNumShapeshiftForms", function() return 0 end)
for _, name in ipairs({ "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown" }) do rawset(_G, name, function() return false end) end
ns.db.keyboardMap, ns.db.kbLayout = true, "us"
local function Listens(map) return (rawget(map, "_events") or {}).UPDATE_BINDINGS and true or false end
local skinned = 0
local Apply = ns.ApplyMenuSkin
ns.ApplyMenuSkin = function(...) skinned = skinned + 1 return Apply(...) end
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "keyboard-map-skin",
	fixed = { client = client },
	dims = { { "time", { "first", "again" } }, { "how", { "stay", "held" } } },
	cell = function(c)
		ns.KeyboardMapClose()
		if c.time == "again" then ns.KeyboardMapOpen(true) ns.KeyboardMapClose() end
		skinned = 0
		ns.KeyboardMapOpen(c.how == "stay")
		local map = _G.CinematicKeyboardMap
		local open = Listens(map) and "listens" or "deaf"
		local put = skinned > 0 and "look put on" or "look left"
		ns.KeyboardMapClose()
		map:GetScript("OnHide")(map) -- (the stand-in's Hide tells no one)
		return ("%s, %s, shut %s"):format(put, open, Listens(map) and "listens" or "quiet")
	end,
	pins = { { "", "look put on, listens, shut quiet" } },
})

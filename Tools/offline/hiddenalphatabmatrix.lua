-- Opacity while hidden under the CineMode tab's Settings switch, as drawn
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-hidden-alpha-tab-switch.md):
--   python -I Tools/offline/run.py Tools/offline/hiddenalphatabmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hiddenalphatabmatrix.lua --base <ref>
-- The Chat menu button faded all the way into CineMode, with the CineMode
-- tab's Settings switch on or off, its slider at 0% or 30%, and the row's own
-- value (its Rule editor's) none or 50%. Each cell: the alpha the button is
-- drawn at (ns.DrawnAlpha) and what ns.RowHiddenAlpha gives the row (the
-- menus' value too). The user, 2026-12-10: the tab's switch off turns off the
-- tab's slider only; a row's own value stays ("Row's own stays").
-- (Before the fix the drawing read db.hiddenAlpha raw: the switch off still
-- left the frames at the slider's level.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	-- (A chat button and chat window 1's button column: their alpha kept as set.)
	for _, name in ipairs({ "ChatFrameMenuButton", "ChatFrame1ButtonFrame" }) do
		local frame = rawget(_G, name) or CreateFrame("Frame", name, UIParent)
		frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
		frame.GetAlpha = function(self) return self.testAlpha or 1 end
		frame.CinematicDrift = false
	end
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
-- luacheck: pop

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.cineShow = db.cineShow or {}
db.cineShow.chatmenu = false
ns.BumpSettings()
ns.BuildManagedList()
local button = _G.ChatFrameMenuButton
local entry
for _, e in ipairs(ns.managed) do
	if e.frame == button then entry = e end
end
assert(entry, "the chat button is managed")
local row = "chatmenu" -- (the Chat menu button's row)

local function Passes(cine, seconds, step)
	for _ = 1, math.floor(seconds / step) do
		now = now + step
		ns.UpdateFrames(cine, step)
	end
end
local TAB = "tabOn:CineMode/settings:1"

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hidden-alpha-tab-switch",
	fixed = { client = client },
	dims = {
		{ "tab", { "on", "off" } },
		{ "slider", { "0", "30" } },
		{ "own", { "none", "50" } },
	},
	cell = function(c)
		db[TAB] = c.tab == "on"
		db.hiddenAlpha = tonumber(c.slider) / 100
		db.rowHiddenAlpha = c.own == "50" and { [row] = 0.5 } or {}
		db.rowFollow = {}
		ns.BumpSettings()
		-- (Up out of CineMode, then all the way into it.)
		Passes(false, 3, 0.25)
		Passes(true, 6, 0.25)
		if entry.alpha > 0 then return ("not hidden (%.2f)"):format(entry.alpha) end
		return ("drawn=%d%% row=%d%%"):format(ns.DrawnAlpha(entry) * 100 + 0.5, ns.RowHiddenAlpha(row) * 100 + 0.5)
	end,
	pins = {
		{ "own=none slider=0", "drawn=0% row=0%" },
		{ "own=none slider=30 tab=on", "drawn=30% row=30%" },
		{ "own=none slider=30 tab=off", "drawn=0% row=0%" },
		{ "own=50", "drawn=50% row=50%" },
	},
})

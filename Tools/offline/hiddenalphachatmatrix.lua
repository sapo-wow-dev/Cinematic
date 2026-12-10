-- Opacity while hidden and the chat windows' button columns (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-hidden-alpha-chat-strip.md):
--   python -I Tools/offline/run.py Tools/offline/hiddenalphachatmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/hiddenalphachatmatrix.lua --base <ref>
-- A chat window's button column draws a strip of its dark background that
-- comes and goes with the chat buttons. The chat buttons fade (into CineMode,
-- or out of it), with no Opacity while hidden, the CineMode tab's 30% or the
-- chat buttons row's own 30%; looked at after a whole frames pass and after
-- the passes in between (ns.UpdateFadingFrames, every frame while it fades).
-- Each cell: whether the strip is at the buttons' drawn alpha (their floor up
-- to full, ns.DrawnAlpha) or at their raw fade (below the floor).
-- (Before the fix the steps used the raw fade: with a floor, the strip went
-- floor, raw, floor... as a chat window faded.)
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
local button, column = _G.ChatFrameMenuButton, _G.ChatFrame1ButtonFrame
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
local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.005 end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "hidden-alpha-chat-strip",
	fixed = { client = client },
	dims = {
		{ "floor", { "none", "tab30", "row30" } },
		{ "fade", { "out", "in" } },
		{ "after", { "pass", "steps" } },
	},
	cell = function(c)
		db.hiddenAlpha = c.floor == "tab30" and 0.3 or 0
		db.rowHiddenAlpha = c.floor == "row30" and { [row] = 0.3 } or {}
		db.rowFollow = {}
		ns.BumpSettings()
		-- (From where the fade starts: up out of CineMode, or hidden in it.)
		Passes(c.fade == "in", 6, 0.25)
		-- One whole pass a little into the fade, then (steps) the frames in between.
		now = now + 0.05
		ns.UpdateFrames(c.fade == "out", 0.05)
		if c.after == "steps" then
			for _ = 1, 3 do
				now = now + 0.05
				ns.UpdateFadingFrames(0.05)
			end
		end
		local raw, drawn, strip = entry.alpha, ns.DrawnAlpha(entry), column:GetAlpha()
		if raw <= 0 or raw >= 1 then return ("not fading (%.2f)"):format(raw) end
		if Near(strip, drawn) then return "strip=drawn" end
		if Near(strip, raw) then return "strip=raw" end
		return ("strip=%.2f raw=%.2f drawn=%.2f"):format(strip, raw, drawn)
	end,
	pins = {
		{ "", "strip=drawn" },
	},
})

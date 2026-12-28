-- Where the game's loot roll frames (GroupLootContainer) end up, every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-rolls-above-bars.md):
--   python -I Tools/offline/run.py Tools/offline/rollliftmatrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rollliftmatrix.lua forever --base <ref>
-- Forever stacks the roll frames above the action bars it counts, and counts
-- only bars in their Edit Mode default spot: with them moved it counts none,
-- and the holder comes up at 35, over bars that reach 134 (runs q7da5,
-- qd4b7, Tools/tests/roll-spot.md). Each cell: Drag windows on or off, a
-- spot dropped or not, the bars moved (the game's spot low) or in their
-- default spot (its spot above them), in a fight or not. The game shows the
-- holder and places it; the outcome is where it ends up. Right: a dropped
-- spot (Drag windows on) wins; Drag windows on and none dropped, Cinematic's
-- own spot (left of the middle); Drag windows off, the game's spot unless
-- it's over the bars, then just above them (the bars' top + 15).
-- Roll Vision's panels under them (Popup location Down, card
-- Tools/audits/2026-12-10-rolls-lift-roll-vision.md): the lift counts their
-- bottom too, so they clear the bars; with no room for that under the
-- screen's top, the game's frames alone clear them, as before. (The panels'
-- bottom is a stand-in here, PANEL_DEPTH under the holder's: the kit test
-- rollspot measures the real one.)

local client = arg and arg[1] or "forever"
local BARS_TOP = 134
local PANEL_DEPTH = { down = 120, huge = 1100 }
local box, holderY

-- The holder's stand-in: its anchor, and its bottom worked out from it.
local function Box()
	local f = CreateFrame("Frame", "GroupLootContainer", UIParent)
	f._pts = {}
	rawset(f, "ClearAllPoints", function(self) self._pts = {} end)
	rawset(f, "SetPoint", function(self, p, rel, rp, x, y) self._pts[#self._pts + 1] = { p, rel, rp, x or 0, y or 0 } end)
	rawset(f, "GetPoint", function(self) local a = self._pts[1] if a then return a[1], a[2], a[3], a[4], a[5] end end)
	rawset(f, "GetNumPoints", function(self) return #self._pts end)
	rawset(f, "GetBottom", function(self)
		local a = self._pts[1]
		if not a then return nil end
		if a[2] == "holder" then return holderY - 1 end -- (TOP on the holder's TOP, 1 tall)
		if a[1] == "BOTTOM" then return a[5] end
		if a[1] == "TOP" or a[1] == "TOPLEFT" then return (a[3] == "BOTTOMLEFT" and 0 or 1200) + a[5] - 1 end
		return nil
	end)
	rawset(f, "GetTop", function(self) local b = self:GetBottom() return b and b + 1 end)
	rawset(f, "GetLeft", function() return 1305.35 end) -- (centered, 256 wide)
	rawset(f, "GetRight", function() return 1561.35 end)
	rawset(f, "GetWidth", function() return 256 end)
	rawset(f, "GetHeight", function() return 1 end)
	rawset(f, "IsProtected", function() return false end)
	rawset(f, "IsMouseOver", function() return false end)
	return f
end

-- Where the bars sit: moved/default low and across the middle; top: moved to
-- the screen's top; side: up the right edge (checkup 2026-12-10).
local layout = "moved"
local SPOTS = {
	low = function(top) return top, top - 44, 1000, 1866 end,
	top = function(top) return 1200 - 134 + top, 1200 - 134 + top - 44, 1000, 1866 end,
	side = function(top) return 300 + top * 4, 300, 2800, 2866 end,
}
local function Bar(name, top)
	local f = CreateFrame("Frame", name, UIParent)
	f._shown = true
	local function At(i) return select(i, SPOTS[(layout == "top" or layout == "side") and layout or "low"](top)) end
	rawset(f, "GetTop", function() return (At(1)) end)
	rawset(f, "GetBottom", function() return (At(2)) end)
	rawset(f, "GetLeft", function() return (At(3)) end)
	rawset(f, "GetRight", function() return (At(4)) end)
	rawset(f, "IsVisible", function() return true end)
	return f
end

local fight = false
local qol = false
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	CinematicDB = { loadQoL = qol } -- (Quality of life loaded: Drag windows can be on)
	hooksecurefunc = function(t, name, fn)
		if type(t) == "table" then
			local old = t[name]
			rawset(t, name, function(...) local r = { old(...) } fn(...) return unpack(r) end)
		elseif type(t) == "string" and type(_G[t]) == "function" then
			local old = _G[t]
			_G[t] = function(...) local r = { old(...) } name(...) return unpack(r) end
		end
	end
	GetUIPanel = GetUIPanel or function() return nil end
	InCombatLockdown = function() return fight end
	IsMouseButtonDown = function() return false end
	UIParent.GetWidth = function() return 2866.7 end
	UIParent.GetHeight = function() return 1200 end
	box = Box()
	Bar("MainActionBar", 87)
	Bar("MultiBarBottomLeft", BARS_TOP)
	Bar("MultiBarBottomRight", BARS_TOP)
	-- luacheck: pop
end

local function Round(v) return type(v) == "number" and math.floor(v * 10 + 0.5) / 10 or v end

local Matrix = dofile("Tools/offline/matrix.lua")
-- (Cinematic's own: 0.25 across, 0.12 down, the top-left area since
-- 2026-12-11; was 0.26 / 0.32, "TOP UIParent TOPLEFT 745.3 -384")
local LEFT_THIRD = "TOP UIParent TOPLEFT 716.7 -144"
local pins = {
	-- Drag windows off: the game's spot, lifted only when it's over the bars.
	{ "drag=off bars=default", "game's spot" },
	{ "drag=off bars=moved", "BOTTOM UIParent BOTTOM 0 149" },
	-- Bars moved to the top or up a side aren't under the rolls: the game's
	-- spot (checkup 2026-12-10: they were lifted off the screen, or beside a side bar's top).
	{ "drag=off bars=top", "game's spot" },
	{ "drag=off bars=side", "game's spot" },
	-- Drag windows on: the dropped spot, else Cinematic's own.
	{ "drag=on spot=none", LEFT_THIRD },
	{ "drag=on spot=saved", "TOPLEFT UIParent BOTTOMLEFT 1000 500" },
	-- Roll Vision's panels 120 under the holder: lifted till they clear the
	-- bars (134 + 15 + 120), bars unmoved too (the player's shot).
	{ "drag=off bars=default panel=down", "BOTTOM UIParent BOTTOM 0 269" },
	{ "drag=off bars=moved panel=down", "BOTTOM UIParent BOTTOM 0 269" },
	-- No room under the screen's top: the game's frames alone, as before.
	{ "drag=off bars=default panel=huge", "game's spot" },
	{ "drag=off bars=moved panel=huge", "BOTTOM UIParent BOTTOM 0 149" },
	-- Bars at the top or up a side (none under the rolls): the screen's
	-- bottom is the floor, so the panels stay on the screen; before, they hung
	-- off it and the clamp pushed them onto the game's rolls (card
	-- Tools/audits/2026-12-10-windows-clear-bars.md, OK'd by the user 2026-12-10).
	{ "drag=off bars=top panel=down", "BOTTOM UIParent BOTTOM 0 120" },
	{ "drag=off bars=side panel=down", "BOTTOM UIParent BOTTOM 0 120" },
	{ "drag=off bars=top panel=huge", "BOTTOM UIParent BOTTOM 0 1100" },
	{ "drag=off bars=side panel=huge", "BOTTOM UIParent BOTTOM 0 1100" },
	-- Roll Vision on (ns.RollsTopLeft): Cinematic's own top-left spot with
	-- Drag windows off or Quality of Life left out too (the user, 2026-12-11;
	-- run qdbc6: QoL left out, the rolls sat low in the game's spot). A dropped
	-- spot wins there, Drag windows on or off (the user, 2026-12-11; card
	-- Tools/audits/2026-12-11-rolls-drag-roll-vision.md).
	{ "vision=on spot=none", LEFT_THIRD },
	{ "vision=on spot=saved", "TOPLEFT UIParent BOTTOMLEFT 1000 500" },
}

Matrix.Run({
	name = "roll-lift",
	fixed = { client = client },
	dims = {
		{ "drag", { "on", "off" } },
		{ "spot", { "none", "saved" } },
		{ "bars", { "moved", "default", "top", "side" } },
		{ "fight", { "no", "yes" } },
		{ "panel", { "none", "down", "huge" } },
		{ "vision", { "off", "on" } },
	},
	cell = function(c)
		qol = c.drag == "on"
		local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
		ns.db.dragPanels = c.drag == "on"
		ns.db.handleQuality = c.drag == "on" -- (v2.1.78's page switch, off to start with there: for a diff against that code; nothing reads it now.)
		ns.db.centerPanels = false
		local depth = PANEL_DEPTH[c.panel]
		ns.RollPanelBottom = depth and function()
			local b = box:GetBottom()
			return b and b - depth
		end or function() return nil end
		ns.RollsTopLeft = function() return c.vision == "on" end
		ns.db.panelSpots = c.spot == "saved" and { GroupLootContainer = { "TOPLEFT", "BOTTOMLEFT", 1000, 500 } } or nil
		fight = c.fight == "yes"
		layout = c.bars
		holderY = c.bars == "default" and 169 or 35
		-- (The game shows it, then lays it out on its holder.)
		box._shown = true
		local onShow = box:GetScript("OnShow")
		if onShow then pcall(onShow, box) end
		box:ClearAllPoints()
		box:SetPoint("TOP", "holder", "TOP", 0, 0)
		fight = false
		local p, rel, rp, x, y = box:GetPoint(1)
		if rel == "holder" then return "game's spot" end
		return ("%s %s %s %s %s"):format(tostring(p), rel == UIParent and "UIParent" or tostring(rel), tostring(rp), tostring(Round(x)), tostring(Round(y)))
	end,
	pins = pins,
})

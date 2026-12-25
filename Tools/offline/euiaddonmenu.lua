-- EllesmereUI's addon buttons menu and the minimap (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/euiaddonmenu.lua forever < /dev/null
--   python -I Tools/offline/run.py Tools/offline/euiaddonmenu.lua retail < /dev/null
--   ... forever without < /dev/null     (the addon not on: nothing of ours runs)
-- Support/EllesmereUI.lua with a stand-in of its group button and menu (made at
-- the first click, as its EUI_Minimap_Flyout.lua does): found in that click, the
-- mouse on a button in it hovers the Minimap, the map and our button kept up
-- while it's open and let go when it closes. PASS or FAIL per check.
-- luacheck: push ignore 121 122
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local F = dofile("Tools/style-lab/frames.lua")
local toggle, panel, focus
local now = 100
local module = {}
local ns = dofile("Tools/offline/load.lua")(client, nil, function(w)
	F.Install(w)
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "EllesmereUIMinimap" and not without end)
	GetTime = function() return now end -- (moving: the mouse's frame is kept for one frame drawn)
	GetMouseFoci = function() return { focus } end
	-- (Hiding runs OnHide, as the game's does; the world's own reads for the frames pass.)
	local hide = w.Methods.Hide
	w.Methods.Hide = function(self, ...)
		local was = self:IsShown()
		hide(self, ...)
		local fn = was and self:GetScript("OnHide")
		if fn then fn(self) end
	end
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function(self) return self == focus end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	IsMouselooking = function() return false end
	GetCursorPosition = function() return focus and 100 or 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	toggle = CreateFrame("Button", nil, Minimap)
	toggle:SetScript("OnClick", function()
		if not panel then panel = CreateFrame("Frame", nil, UIParent) panel:Hide() end
		if panel:IsShown() then panel:Hide() else panel:Show() end
	end)
	module.MinimapRowButtons = function() return nil, nil, toggle, panel, nil end
	rawset(_G, "EllesmereUI", { _ModuleNS = { EllesmereUIMinimap = module } })
end)
if without then
	Check("the addon not on: no keep-up", ns.KEEP_UP.Minimap == nil and ns.KEEP_UP.CinematicMinimapButton == nil)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	return
end
local wakePass = ns.WakeFramesPass
local woke = 0
ns.WakeFramesPass = function() woke = woke + 1 end
local keep = ns.KEEP_UP.Minimap
Check("a keep-up for the map and our button", type(keep) == "function" and ns.KEEP_UP.CinematicMinimapButton == keep)
if type(keep) ~= "function" then print("1 FAILED") return end
Check("before its first open: nothing kept up", keep() == nil)
ns.BuildManagedList()
Check("scanned before its first open: still nothing", keep() == nil and next(ns.hoverStandIn) == nil)
local version = ns.hoverStandInVersion or 0
toggle:GetScript("OnClick")(toggle)
Check("the first click finds the menu, no scan needed", panel ~= nil and ns.hoverStandIn[panel] == Minimap)
Check("the stand-in's version moved, the pass woken", (ns.hoverStandInVersion or 0) == version + 1 and woke >= 1, woke)
Check("open: kept up, with words", type(keep()) == "string", keep())
local inMenu = CreateFrame("Button", nil, panel)
local other = CreateFrame("Button", nil, UIParent)
local entry = { frame = Minimap, group = "minimap", name = "Minimap" }
rawset(Minimap, "IsVisible", function() return true end)
rawset(Minimap, "IsMouseOver", function() return false end)
ns.HoverRowBlocked = function() return false end
local function Over(frame)
	now, focus = now + 0.1, frame
	return ns.FrameEntryHovered(entry, frame)
end
Check("the mouse on a button in the menu: on the minimap", Over(inMenu) == true)
Check("the mouse on another frame: not", Over(other) == false)
local standIn = ns.hoverStandIn[panel]
ns.hoverStandIn[panel] = nil
Check("without the stand-in (as before the fix): not", Over(inMenu) == false)
ns.hoverStandIn[panel] = standIn
panel:Hide()
Check("closed: let go", keep() == nil)
version = ns.hoverStandInVersion
toggle:GetScript("OnClick")(toggle)
ns.BuildManagedList()
Check("opened again: kept up, not taken twice", keep() ~= nil and ns.hoverStandInVersion == version)
module.MinimapRowButtons = function() error("gone") end
Check("its function erroring later: no error of ours", pcall(ns.BuildManagedList))

-- The real frames pass, CineMode on, the map's rows on Mouseover alone: up while
-- the menu is open wherever the mouse is, gone once it's closed (run q8e29's last check).
rawset(Minimap, "IsVisible", nil)
rawset(Minimap, "IsMouseOver", nil)
ns.WakeFramesPass = wakePass
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover, db.minimapKeepOpen, db.alwaysShowMinimap = 0, true, false, false
for _, key in ipairs({ "minimapRevealOnPing", "minimapRevealNodes", "minimapRevealTurnIns", "minimapRevealAreas",
	"minimapRevealIcons", "minimapRevealMapPin" }) do db[key] = false end
db.cineShow, db.frameRules = db.cineShow or {}, db.frameRules or {}
for _, item in ipairs(ns.COMBAT_SHOW) do
	if item.key:find("^minimap") then db.cineShow[item.key], db.frameRules[item.key] = false, "" end
end
panel:Hide()
ns.BumpSettings()
ns.BuildManagedList()
local map
for _, each in ipairs(ns.managed) do if each.frame == Minimap then map = each end end
Check("the map is a managed frame", map ~= nil)
if map then
	local function Run(seconds)
		for _ = 1, seconds / 0.05 do
			now = now + 0.05
			ns.UpdateFrames(true, 0.05)
		end
		return map.alpha
	end
	focus = nil
	Check("pass: the mouse away, the menu closed: gone", Run(12) == 0, map.alpha)
	toggle:GetScript("OnClick")(toggle)
	focus = inMenu
	Check("pass: the mouse on a button in the menu: up after 15 s", Run(15) == 1, map.alpha)
	focus = nil
	Check("pass: the mouse off it, the menu open: up after 15 s", Run(15) == 1, map.alpha)
	ns.framesWake = nil
	panel:Hide()
	Check("pass: closing it wakes the pass", ns.framesWake == "ellesmereui addon buttons menu", ns.framesWake)
	Check("pass: closed: gone", Run(12) == 0, map.alpha)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop

-- Polestar Tracker Dock under EllesmereUI's quest tracker (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/dockignore.lua [forever] < /dev/null
-- The dock holds the tracker at 0 under its own window and paints its content with
-- the last alpha asked of the tracker (Polestartrackerdock/Integration.lua :218, :371,
-- :629). Run qc530 (2026-12-17, a player's report): once the Quest tracker row hid the
-- tracker, ours took the dock's 0 as the tracker's own alpha and the content stayed at 0
-- after the row was shown. Here the real fades (Frames.lua) and the real
-- Support/Polestartrackerdock.lua run on a stand-in of the dock; the row hides, shows,
-- three times. Case "without the ignore" is the old behaviour and must FAIL (the test
-- shows the bug); the others must PASS. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local now = 100
local F = dofile("Tools/style-lab/frames.lua")
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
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
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name)
		return name == "EllesmereUIQuestTracker" or name == "Polestartrackerdock"
	end)
	CreateFrame("Frame", "EUI_CustomQuestTracker", UIParent)
	CreateFrame("Frame", "PolestartrackerdockContent", UIParent)
end)
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
rawset(_G, "ChatFrame1", nil)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

-- luacheck: pop
local tracker, content = _G.EUI_CustomQuestTracker, _G.PolestartrackerdockContent
Check("the support told the fades its ignore rule", type(ns.IgnoreOwnAlpha) == "function")
ns.db.hiddenAlpha = 0
ns.BuildManagedList()

-- The dock (its Integration.lua): content shown with the Polestar tab; a hook on the
-- tracker's SetAlpha keeps the alpha asked for and writes 0 back; every 0.2 s its
-- content is painted with it.
local desired, writing, active = 1, false, false
tracker:SetAlpha(1)
hooksecurefunc(tracker, "SetAlpha", function(self, alpha)
	if writing then return end
	desired = alpha
	if not active then return end
	writing = true
	self:SetAlpha(0)
	writing = false
end)
local paintAt = 0
local function Dock(on)
	active = on
	if on then
		content:Show()
		writing = true
		tracker:SetAlpha(0)
		writing = false
	else
		content:Hide()
		writing = true
		tracker:SetAlpha(desired)
		writing = false
	end
end

local function Pass()
	for _ = 1, 8 do
		now = now + 0.05
		ns.UpdateFrames(false, 0.05)
		if ns.SyncOwnAlphas then ns.SyncOwnAlphas() end
		if now >= paintAt then
			paintAt = now + 0.2
			content:SetAlpha(desired)
		end
	end
end
local function Row(state)
	ns.db.frameForce.quests = state
	ns.RefreshFrameForce()
	for _ = 1, 8 do Pass() end
end

local function Cycle(label, n)
	local shownAt
	for i = 1, n do
		Row("hide")
		local hidden = content:GetAlpha()
		Check(label .. ": cycle " .. i .. ": the content hides with the row", hidden < 0.05, hidden)
		Row("show")
		shownAt = content:GetAlpha()
		Check(label .. ": cycle " .. i .. ": the content comes back with the row", shownAt > 0.95, shownAt)
	end
	Row(nil)
	Check(label .. ": the row released: the content is up", content:GetAlpha() > 0.95, content:GetAlpha())
end

-- (The row's frames come from the EllesmereUI support: the tracker is on it.)
Dock(true)
Pass()
Cycle("with the ignore (the fix)", 3)
-- The Quests tab: the dock hands the tracker its alpha back.
Dock(false)
Pass()
Row("hide")
Check("the tracker is faded with the Quest tracker row", ns.IsFaded(tracker))
Check("Quests tab: the tracker hides with the row", tracker:GetAlpha() < 0.05, tracker:GetAlpha())
Row("show")
Check("Quests tab: the tracker comes back", tracker:GetAlpha() > 0.95, tracker:GetAlpha())
Row(nil)

-- The old behaviour: no ignore rule: the bug must show (so this check can fail).
ns.IgnoreOwnAlpha(tracker, nil)
Dock(true)
desired = 1
Pass()
Row("hide")
Row("show")
Check("without the ignore rule the bug shows (old behaviour, must stay stuck)", content:GetAlpha() < 0.05, content:GetAlpha())
Row(nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

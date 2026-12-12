-- Whisper Messenger support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/whispermessenger.lua forever < /dev/null
--   python -I Tools/offline/run.py Tools/offline/whispermessenger.lua retail < /dev/null
--   ... forever without < /dev/null     (the addon not on: nothing of ours runs)
-- Support/WhisperMessenger.lua on Cinematic's real frames pass (Frames.lua's
-- ns.UpdateFrames) with a stand-in of its icon (a glow, its badge, a lock and
-- a preview inside, as it makes them): the row fades in CineMode, the Chat
-- hover group brings it up, an unread badge or its open window keeps it up
-- and wakes the pass, the Chat page's setting off doesn't. Then the saved
-- Hover Groups' once-only update. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, over = 100, nil
local F = dofile("Tools/style-lab/frames.lua")
local icon, badge, chat
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function(self) return self == over end
	-- (Hiding runs OnHide, as the game's does.)
	local hide = w.Methods.Hide
	w.Methods.Hide = function(self, ...)
		local was = self:IsShown()
		hide(self, ...)
		local fn = was and self:GetScript("OnHide")
		if fn then fn(self) end
	end
	rawset(_G, "WhisperMessengerWindow", false) -- (not made yet: the stub answers any name)
	chat = CreateFrame("Frame", "ChatFrame1", UIParent)
	chat:SetSize(400, 200)
	chat:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 30, 30)
	chat:EnableMouse(true)
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function(frame) return frame == over end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	IsMouselooking = function() return false end
	GetMouseFoci = function() return { over } end
	GetCursorPosition = function() return over and 100 or 900, 100 end -- (the pass asks again as it moves)
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "WhisperMessenger" and not without end)
	icon = CreateFrame("Button", "WhisperMessengerToggleIcon", UIParent)
	icon:SetSize(42, 42)
	icon:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
	icon:EnableMouse(true)
	icon:CreateTexture()
	CreateFrame("Frame", nil, icon):CreateTexture() -- (its glow)
	badge = CreateFrame("Frame", nil, icon)
	badge:CreateTexture()
	badge:CreateTexture()
	badge:CreateFontString()
	badge:Hide()
	CreateFrame("Frame", nil, icon):CreateTexture() -- (its lock)
	local preview = CreateFrame("Frame", nil, icon)
	for _ = 1, 3 do preview:CreateFontString() end
	preview:Hide()
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

if without then
	Check("the addon not on: no keep-up", next(ns.KEEP_UP) == nil)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
end

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover = 0, true
db.chatUntilWhisperRead = true
db.addonFrames.wmIcon = true
ns.BumpSettings()
ns.BuildManagedList()
local entry
for _, each in ipairs(ns.managed) do
	if each.frame == icon then entry = each end
end
Check("its icon is faded by its own row", entry and entry.group == "addon:wmIcon", entry and entry.group)
if not entry then os.exit(1) end

local function Run(seconds)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		ns.UpdateFrames(true, 0.05)
	end
	return entry.alpha
end
local function Woke(fn)
	ns.framesWake = nil
	fn()
	return ns.framesWake
end

Check("gone in CineMode", Run(6) == 0, entry.alpha)
Check("its badge shown wakes the pass", Woke(function() badge:Show() end) == "whisper messenger")
Check("unread: up", Run(4) == 1, entry.alpha)
Check("unread: still up after 2 minutes", Run(120) == 1, entry.alpha)
local why, page, key = ns.KEEP_UP.WhisperMessengerToggleIcon()
Check("Inspect's line: the Chat page's setting", type(why) == "string" and page == "Chat" and key == "chatUntilWhisperRead", why)
db.chatUntilWhisperRead = false
ns.BumpSettings()
Check("the setting off: gone", Run(6) == 0, entry.alpha)
db.chatUntilWhisperRead = true
ns.BumpSettings()
Check("on again: up", Run(4) == 1, entry.alpha)
Check("its badge hidden wakes the pass", Woke(function() badge:Hide() end) == "whisper messenger")
Check("read: gone", Run(6) == 0, entry.alpha)

-- Its window, made the first time it's opened: the icon moves into it.
local window = CreateFrame("Frame", "WhisperMessengerWindow", UIParent)
window:Show()
Check("moving into its window wakes the pass", Woke(function() icon:SetFrameStrata("HIGH") end) == "whisper messenger")
Check("its window open: up", Run(4) == 1, entry.alpha)
Check("its window closed wakes the pass", Woke(function() window:Hide() end) == "whisper messenger")
Check("closed: gone", Run(6) == 0, entry.alpha)

-- Its own alpha set while faded.
icon:SetAlpha(1)
Run(0.1)
Check("its own alpha set while faded: still gone", icon:GetAlpha() == 0, icon:GetAlpha())

over = chat
Check("the mouse on chat: up", Run(2) == 1, entry.alpha)
over = nil
Check("off it again: gone", Run(12) == 0, entry.alpha)
local chatEntry
for _, each in ipairs(ns.managed) do if each.frame == chat then chatEntry = each end end
over = icon
Run(2)
Check("the mouse on the icon: up, and chat with it", entry.alpha == 1 and chatEntry and chatEntry.alpha == 1,
	chatEntry and chatEntry.alpha)
over = nil
Run(12)
Check("off it: both gone", entry.alpha == 0 and chatEntry and chatEntry.alpha == 0, chatEntry and chatEntry.alpha)

-- The saved groups' update.
local function Groups(...) return { { name = "Mine", members = { ... } }, { name = "Bars", members = { "mainbar" } } } end
local function Has(groups, at)
	local n = 0
	for _, member in ipairs(groups[at].members) do if member == "addon:wmIcon" then n = n + 1 end end
	return n
end
local old = { hoverGroups = Groups("chat"), profiles = { A = { hoverGroups = Groups("chat", "chattabs") }, B = {},
	C = { hoverGroups = Groups("minimap") } }, profileResetPoints = { A = { hoverGroups = Groups("chat") } },
	profileBackups = { A = { { settings = { hoverGroups = Groups("chat") } } } },
	deletedProfiles = { { backups = { { settings = { hoverGroups = Groups("chat") } } } } } }
ns.AddWhisperIconRow(old)
ns.AddWhisperIconRow(old)
Check("update: live groups with chat get it once", Has(old.hoverGroups, 1) == 1 and Has(old.hoverGroups, 2) == 0)
Check("update: a saved profile's", Has(old.profiles.A.hoverGroups, 1) == 1 and old.profiles.B.hoverGroups == nil)
Check("update: groups without chat left", Has(old.profiles.C.hoverGroups, 1) == 0)
Check("update: reset points", Has(old.profileResetPoints.A.hoverGroups, 1) == 1)
Check("update: backups, deleted profiles' too", Has(old.profileBackups.A[1].settings.hoverGroups, 1) == 1
	and Has(old.deletedProfiles[1].backups[1].settings.hoverGroups, 1) == 1)
local inChat = false
for _, group in ipairs(ns.GetHoverGroups()) do
	local has = {}
	for _, member in ipairs(group.members) do has[member] = true end
	if has.chat and has["addon:wmIcon"] then inChat = true end
end
Check("a new install's Chat group has it", inChat)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

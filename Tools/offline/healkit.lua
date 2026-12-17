-- HealKit support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/healkit.lua forever < /dev/null
--   ... forever without < /dev/null     (the addon not on: nothing of ours runs)
-- Support/HealKit.lua on Cinematic's real frames pass (Frames.lua's
-- ns.UpdateFrames) with stand-ins of its frames as it makes them (1x1 holders
-- with a click button inside, an unnamed cooldown icon with its own fields):
-- each fades by its row in CineMode, the mouse on a button inside a 1x1
-- holder brings it up, an icon's own alpha set every frame stays under our
-- fade, and Heal Vision stands aside only while its frames replace the
-- game's. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local HOLDERS = {
	HealKitParty = "party", HealKitPets = "party", HealKitRaid = "raidplayers", HealKitRaidPets = "raidpets",
	HealKitTarget = "addon:healkitTarget", HealKitTot = "addon:healkitTot", HealKitFocus = "addon:healkitFocus",
	HealKitFocusTot = "addon:healkitFocusTot", HealKitSpot = "addon:healkitTanks",
	HealKitBuffButton = "addon:healkitBuff",
}
local now, over = 100, nil
local F = dofile("Tools/style-lab/frames.lua")
local icon, other
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function(self) return self == over end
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
	GetCursorPosition = function() return over and 100 or 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == "HealKit" and not without end)
	rawset(_G, "HealKitDB", { showFrames = "always", keepBlizzard = false })
	local anchor = CreateFrame("Frame", "HealKitAnchor", UIParent)
	anchor:SetSize(1, 1)
	anchor:SetPoint("CENTER", UIParent, "CENTER", -420, 160)
	for name in pairs(HOLDERS) do
		local holder = CreateFrame("Frame", name, name == "HealKitBuffButton" and UIParent or anchor)
		holder:SetSize(1, 1)
		holder:SetPoint("TOPLEFT")
		local cell = CreateFrame("Button", name .. "1", holder)
		cell:SetSize(110, 54)
		cell:SetPoint("TOPLEFT")
		cell:EnableMouse(true)
		cell:CreateTexture()
	end
	icon = CreateFrame("Frame", nil, UIParent) -- (a cooldown icon, placed)
	icon:SetSize(15, 15)
	icon:CreateTexture()
	icon.hkRow, icon.hkCell = 1, _G.HealKitParty1
	other = CreateFrame("Frame", nil, UIParent) -- (its low mana glow: no such fields)
	other:CreateTexture()
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

local function EntryOf(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover = 0, true
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.addon == "HealKit" then db.addonFrames[known.key] = true end
end
ns.BumpSettings()
ns.BuildManagedList()

if without then
	local any
	for name in pairs(HOLDERS) do any = any or EntryOf(_G[name]) and name end
	Check("the addon not on: none of its frames faded", not any and not EntryOf(icon), any)
	Check("the addon not on: Heal Vision isn't told to stand aside", ns.FeatureYieldedTo("healVisionFrames") == nil)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	os.exit(fails == 0 and 0 or 1)
end

for name, group in pairs(HOLDERS) do
	local entry = EntryOf(_G[name])
	Check(name .. " fades in " .. group, entry and entry.group == group, entry and entry.group)
end
local iconEntry = EntryOf(icon)
Check("an unnamed cooldown icon is found by its fields", iconEntry and iconEntry.group == "addon:healkitCooldowns",
	iconEntry and iconEntry.group)
Check("its other unnamed frames are left alone", EntryOf(other) == nil)
Check("the icons' row is never let be (they set alpha every frame by design)", (function()
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.key == "healkitCooldowns" then return known.noBackoff == true and known.hookAlpha == true end
	end
end)())

-- Nothing ticked, so only the mouse brings anything up.
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }) do
	db[list] = db[list] or {}
	for _, item in ipairs(ns.COMBAT_SHOW) do db[list][item.key] = false end
end
ns.BumpSettings()
local function Run(seconds, each)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		if each then each() end
		ns.UpdateFrames(true, 0.05)
	end
end
Run(12)
for name in pairs(HOLDERS) do
	local entry = EntryOf(_G[name])
	if entry then Check(name .. ": gone in CineMode", entry.alpha == 0, entry.alpha) end
end
over = _G.HealKitParty1
Run(2)
local party = EntryOf(_G.HealKitParty)
Check("the mouse on a button in the 1x1 holder: up", party and party.alpha == 1, party and party.alpha)
over = nil
Run(12)
Check("off it: gone", party and party.alpha == 0, party and party.alpha)

local most = 0
Run(3, function()
	icon:SetAlpha(0.7)
	most = math.max(most, icon:GetAlpha())
end)
Check("a cooldown icon setting its own alpha every frame stays gone", most == 0, most)

local saved = _G.HealKitDB
-- (Both is the default now, Heal Vision on its frames: healkitvision.lua. Theirs is the stand-aside.)
Check("by default Heal Vision doesn't stand aside (it fades its frames)", ns.FeatureYieldedTo("healVisionFrames") == nil)
ns.db.conflictPicks = { ["HealKit:healVisionFrames"] = "theirs" }
Check("picked Theirs, Heal Vision stands aside", ns.FeatureYieldedTo("healVisionFrames") == "HealKit")
saved.keepBlizzard = true
local row
for _, each in ipairs(ns.CONFLICTS or {}) do
	if each.key == "healVisionFrames" and each.addon == "HealKit" then row = each end
end
Check("its Ours says HealKit's setting, not that its frames are hidden",
	row and row.tips and row.tips.ours:find("Also show Blizzard's group frames", 1, true) ~= nil)
Check("not with the game's frames kept", ns.FeatureYieldedTo("healVisionFrames") == nil)
saved.keepBlizzard, saved.showFrames = false, "never"
Check("not with its own frames on Never", ns.FeatureYieldedTo("healVisionFrames") == nil)
saved.showFrames = "group"
Check("aside again", ns.FeatureYieldedTo("healVisionFrames") == "HealKit")
rawset(_G, "HealKitDB", false)
Check("no saved settings yet: not aside, no error", ns.FeatureYieldedTo("healVisionFrames") == nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)

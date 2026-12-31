-- DaylightUI 3.4's healer mana list, battle res icon, boss frames, warnings
-- and timeline, and its unit frames' pieces with a fade of their own (bug
-- B307; offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/daylightuiown.lua [forever|retail] < /dev/null
-- Stand-ins of its frames, set as its code sets them, on Cinematic's real
-- frames pass:
--  * each has one row of its own, and starts as meant: the boss warnings and
--    timeline with the Raid warnings row (on Always), whatever the Default row
--    says, the rest as any new addon row;
--  * told to fade: gone, stays gone through its own tween, Always puts it back;
--  * a battle res icon part faded doesn't dip as DaylightUI asks for full
--    alpha again each second;
--  * a class resource, power bar or portrait with its own fade, on at login or
--    turned on later, goes and comes with its unit's row, a secret alpha too;
--  * its drawing of the gamepad bars (Forever, on to start with) fades with the
--    Gamepad action bars row, as the game's bar under it, and a button press
--    brings both up.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
local F = dofile("Tools/style-lab/frames.lua")
local made = {}
local LOADED = { DaylightUI = true, DaylightUI_UnitFrames = true, DaylightUI_QoL = true,
	DaylightUI_ActionBars = true }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function() return false end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	IsMouselooking = function() return false end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return LOADED[name] == true end)
	-- (Hooks run, as in the game.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	DaylightUI = { Fade = { Register = function() end } }
	for i, name in ipairs({ "DaylightUIHealerMana", "DaylightUIBattleRes", "DaylightUIBossHolder",
		"DaylightUIBossWarnings", "DaylightUIBossTimeline", "DaylightUIResource_runes", "DaylightUIPowerBar_player",
		"DaylightUIPowerBar_target", "DaylightUIPortrait_player", "DaylightUIPadBars", "GamepadMainActionBarFrame" }) do
		local frame = CreateFrame("Frame", name, UIParent)
		frame:SetSize(60, 40)
		frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20 + 70 * i, -100)
		frame:CreateTexture()
		frame.CinematicDrift = false -- (a real frame has none; the stand-in's would answer a stub)
		made[name] = frame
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

local function EntryOf(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end
local function Run(seconds, each)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		if each then each() end
		ns.UpdateFrames(true, 0.05)
	end
end
local function Rebuild()
	ns.BumpSettings()
	ns.BuildManagedList()
end
-- Its fade areas, registered at login: the player's (its pieces in it till
-- they leave), a resource's own fade on already, the others' not yet.
local function Area(key, ...)
	local list = { ... }
	DaylightUI.Fade.Register({ key = key, frames = function() return list end })
	return list
end
local playerPieces = Area("UnitFrames.player", made.DaylightUIPowerBar_player)
Area("UnitFrames.target")
Area("UnitFrames.healermana", made.DaylightUIHealerMana)
Area("UnitFrames.res.runes", made.DaylightUIResource_runes)
Area("UnitFrames.power.target", made.DaylightUIPowerBar_target)
Area("UnitFrames.portrait.player", made.DaylightUIPortrait_player)
Area("ActionBars.padBars", made.GamepadMainActionBarFrame, made.DaylightUIPadBars)
Area("UnitFrames.unknown.player", CreateFrame("Frame", "DaylightUIUnknownPiece", UIParent))

local ROWS = {
	{ "dlHealerMana", "DaylightUIHealerMana", false, "DaylightUI_UnitFrames" },
	{ "dlBattleRes", "DaylightUIBattleRes", false, "DaylightUI_QoL" },
	{ "dlBoss", "DaylightUIBossHolder", false, "DaylightUI_UnitFrames" },
	{ "dlBossWarnings", "DaylightUIBossWarnings", true, "DaylightUI" },
	{ "dlBossTimeline", "DaylightUIBossTimeline", true, "DaylightUI" },
}
local AddOnInstalled = ns.AddOnInstalled
ns.AddOnInstalled = function(addon) return LOADED[addon] or AddOnInstalled(addon) end
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover = 0, true
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }) do
	db[list] = db[list] or {}
	for _, item in ipairs(ns.COMBAT_SHOW) do db[list][item.key] = false end
end
db.cineShow.raidwarning = true -- (as it starts)
ns.BumpSettings()

for _, row in ipairs(ROWS) do
	local key, name, always, addon = row[1], row[2], row[3], row[4]
	local frame, known, rows = made[name], nil, 0
	for _, each in ipairs(ns.ADDON_FRAMES) do
		for _, own in ipairs(each.names or {}) do
			if own == name then known, rows = each, rows + 1 end
		end
	end
	Check(name .. ": one row of its own", rows == 1 and known.key == key and #known.names == 1 and known.addon == addon, rows)
	-- How it starts: DaylightUI had before the row, the Default row on Always
	-- or off, and a first login with nothing saved.
	local function Met(defaultAlways, byHand)
		db.addonFrames[key], db.ignoredFrames = nil, {}
		db.extraFrames = byHand and { [name] = true } or {}
		db.addonDefaultAlways, db.addonsSeen = defaultAlways, {}
		for _, each in ipairs(ns.ADDON_FRAMES) do
			if each.key ~= key then db.addonsSeen[each.key] = true end
		end
		ns.BumpSettings()
		for _ = 1, 2 do ns.PruneBuiltInExtras() ns.DefaultNewAddons() end
		ns.BumpSettings()
		return ns.IsAddonFramesOn(key)
	end
	db.addonFrames[key] = nil
	Check(name .. (always and ": starts on Always" or ": starts fading"), ns.IsAddonFramesOn(key) == not always)
	if always then
		Check(name .. ": new to a DaylightUI player, on Always whatever their Default row says",
			Met(true) == false and Met(false) == false)
		db.cineShow.raidwarning = false
		ns.BumpSettings()
		Check(name .. ": not set, goes with the Raid warnings row", ns.IsAddonFramesOn(key) == true)
		db.cineShow.raidwarning = true
		ns.BumpSettings()
	else
		Check(name .. ": new to a DaylightUI player, as their Default row says", Met(true) == false and Met(false) == true)
	end
	Check(name .. ": added by hand before, fades on", Met(true, true) == true)
	db.extraFrames, db.ignoredFrames = {}, {}

	ns.SetAddonFramesOn(key, false)
	Rebuild()
	Check(name .. ": on Always, not faded by us", EntryOf(frame) == nil)
	db.addonFrames[key] = true
	Rebuild()
	Run(12)
	local entry = EntryOf(frame)
	Check(name .. ": told to fade, by its own row", entry and entry.group == "addon:" .. key, entry and entry.group)
	Check(name .. ": gone in CineMode", frame:GetAlpha() == 0, frame:GetAlpha())
	local most, step = 0, 0
	Run(1, function()
		step = math.min(1, step + 0.1)
		frame:SetAlpha(step)
		most = math.max(most, frame:GetAlpha())
	end)
	Check(name .. ": its own tween while faded, stays gone", most == 0, most)
	ns.SetAddonFramesOn(key, false)
	Run(1)
	Check(name .. ": Always ticked, back up", frame:GetAlpha() > 0.99, frame:GetAlpha())
end

-- The battle res icon part faded: DaylightUI's Motion.AlphaTo(f, 1) each
-- second starts from the alpha it reads back.
do
	local icon = made.DaylightUIBattleRes
	-- (Opacity while hidden at 30%, whatever its page's switch says here.)
	local TabHiddenAlpha = ns.TabHiddenAlpha
	ns.TabHiddenAlpha = function() return 0.3 end
	db.addonFrames.dlBattleRes = true
	Rebuild()
	Run(12)
	local rest, least, from, t = icon:GetAlpha(), 1, nil, 0
	Run(3, function()
		if t % 20 == 0 then from = icon:GetAlpha() end
		local part = math.min(1, (t % 20) / 3)
		if t % 20 <= 3 then icon:SetAlpha(from + (1 - from) * part) end
		least = math.min(least, icon:GetAlpha())
		t = t + 1
	end)
	Check("battle res part faded: rests at the hidden alpha", math.abs(rest - 0.3) < 0.01, rest)
	Check("battle res part faded: no dip as it's asked for each second", least > 0.29, least)
	ns.TabHiddenAlpha = TabHiddenAlpha
end

-- The pieces with their own fade.
for _, each in ipairs({ { "DaylightUIResource_runes", "player" }, { "DaylightUIPortrait_player", "player" },
	{ "DaylightUIPowerBar_target", "target" }, { "DaylightUIPowerBar_player", "player" } }) do
	local frame = made[each[1]]
	Rebuild()
	Run(12)
	local entry = EntryOf(frame)
	Check(each[1] .. ": fades with the " .. each[2] .. " frame", entry and entry.group == each[2], entry and entry.group)
	frame:SetAlpha(1)
	Check(each[1] .. ": gone, and its own fade doesn't bring it up", frame:GetAlpha() == 0, frame:GetAlpha())
end
-- (Its own fade turned on mid-session: out of the player's area, into its own.)
playerPieces[1] = nil
Area("UnitFrames.power.player", made.DaylightUIPowerBar_player)
Rebuild()
Run(2)
do
	local entry = EntryOf(made.DaylightUIPowerBar_player)
	Check("own fade turned on later: still the player's row", entry and entry.group == "player", entry and entry.group)
	Check("own fade turned on later: still gone", made.DaylightUIPowerBar_player:GetAlpha() == 0)
end
-- (A resource's Fade when empty in a fight: the game picks a secret alpha.)
do
	local frame = made.DaylightUIResource_runes
	local SECRET = 0.77
	issecretvalue = function(v) return v == SECRET end
	local ok, why = pcall(function()
		frame:SetAlpha(SECRET)
		Run(1)
	end)
	Check("a secret alpha on a faded resource row: no error", ok, why)
	Check("a secret alpha on a faded resource row: ours stays on", frame:GetAlpha() == 0, frame:GetAlpha())
	issecretvalue = function() return false end
end
Check("an area we don't know: left alone", EntryOf(DaylightUIUnknownPiece) == nil)

-- Its gamepad bars.
if client == "forever" then
	local known
	ns.EachGroupName(function(name, group) known = known or name == "DaylightUIPadBars" and group end)
	Check("its gamepad bars: known from its load, not a scan later", known == "gamepadbars", known)
	ns.GamepadUIOn = function() return true end
	local game, copies = made.GamepadMainActionBarFrame, made.DaylightUIPadBars
	Rebuild()
	Run(12)
	for name, frame in pairs({ ["the game's gamepad bar"] = game, ["its drawing of it"] = copies }) do
		local entry = EntryOf(frame)
		Check(name .. ": in the Gamepad action bars row", entry and entry.group == "gamepadbars", entry and entry.group)
		Check(name .. ": gone in CineMode", frame:GetAlpha() == 0, frame:GetAlpha())
		frame:SetAlpha(1) -- (its own fade, through our hook)
		Check(name .. ": its own fade doesn't bring it up", frame:GetAlpha() == 0, frame:GetAlpha())
	end
	db.frameForce.gamepadbars = "show"
	ns.RefreshFrameForce()
	Run(4)
	Check("the row shown: both up", game:GetAlpha() > 0.99 and copies:GetAlpha() > 0.99, copies:GetAlpha())
	db.frameForce.gamepadbars = nil
	ns.RefreshFrameForce()
	Run(12)
	Check("the row let go: both gone", game:GetAlpha() == 0 and copies:GetAlpha() == 0, copies:GetAlpha())
	db.gamepadPressReveal = true
	db["tabOn:Gamepad/tab:2"] = true
	GetBindingAction = function() return "ACTIONBUTTON1" end
	ns.IsFishingNow = function() return false end
	ns.IsGamePadOn = function() return false end -- (the pad's state not read: the stand-in's held every button)
	IsFalling = function() return false end
	LootFrame = CreateFrame("Frame", nil, UIParent)
	LootFrame:Hide()
	local pad
	for _, frame in ipairs(wow.frames) do
		if (rawget(frame, "_events") or {}).GAME_PAD_BUTTON_DOWN then pad = frame end
	end
	pad:GetScript("OnEvent")(pad, "GAME_PAD_BUTTON_DOWN", "PAD1")
	local top, topCopies = 0, 0
	Run(3, function()
		pad:GetScript("OnUpdate")(pad, 0.05)
		top, topCopies = math.max(top, game:GetAlpha()), math.max(topCopies, copies:GetAlpha())
	end)
	Check("a button press: the game's bar and its drawing come up", top > 0.99 and topCopies > 0.99,
		top .. ", " .. topCopies)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)

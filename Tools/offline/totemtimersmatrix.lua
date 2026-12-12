-- The totem timers' own Show in row (totemtimers, Unit Frames), every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-totem-timers-row.md):
--   python -I Tools/offline/run.py Tools/offline/totemtimersmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/totemtimersmatrix.lua forever --base <ref>
-- TotemFrame sits in the player frame (the game's TotemFrame.xml), so a cell
-- is what's drawn: its alpha times its parents', up to one it ignores.
--   totem-timers: the row as it starts (it follows the Player frame), under
--     each Player frame, Totem bar and section switch state. Old and new the same.
--   totem-timers-own: the row given its own settings. The old code has no such
--     row: the timers went with the player frame whatever was set.
--   totem-timers-parent: another addon holding them in a frame of its own.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100

local function Real(name, parent)
	local f = CreateFrame("Frame", name, parent)
	f.testParent = parent
	f.CinematicDrift = false -- (the stand-in's answer to any unknown field isn't nil)
	f.SetAlpha = function(self, alpha) self.testAlpha = alpha end
	f.GetAlpha = function(self) return self.testAlpha or 1 end
	f.GetParent = function(self) return self.testParent end
	f.SetIgnoreParentAlpha = function(self, on) self.testIgnore = on and true or false end
	f.IsIgnoringParentAlpha = function(self) return self.testIgnore or false end
	return f
end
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
	Real("PlayerFrame", UIParent)
	-- (The game's holder of what hangs under the portrait, between the two.)
	Real("PlayerBottomManagedFrameContainer", PlayerFrame)
	Real("TotemFrame", PlayerBottomManagedFrameContainer)
	Real("MultiCastActionBarFrame", UIParent)
	Real("SomeAddonTotemHolder", UIParent)
	Real("FadedAddonTotemHolder", UIParent)
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.IsGamePadOn = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
local Matrix = dofile("Tools/offline/matrix.lua")

local function Passes(cine, seconds)
	ns.lastCinematic = cine
	for _ = 1, math.floor(seconds / 0.25) do
		now = now + 0.25
		if ns.FramesPassWanted(false) ~= false then ns.UpdateFrames(cine, 0.25) end
	end
end
local function Settle(cine)
	if ns.BumpSettings then ns.BumpSettings() end
	Passes(cine, 3)
	ns.BuildManagedList()
	Passes(cine, 6)
end
local function Drawn(name)
	local frame, alpha = _G[name], 1
	while frame and frame ~= UIParent do
		alpha = alpha * frame:GetAlpha()
		if frame.testIgnore then break end
		frame = frame:GetParent()
	end
	return alpha > 0.99 and "up" or alpha < 0.01 and "gone" or ("%.2f"):format(alpha)
end
-- Nothing ticked anywhere, every switch on, the timers' row as it starts.
local function Clean()
	for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
	db.showInUnits, db.showInBars, db.handleFrames, db.mouseover = true, true, true, false
	db.cineShow = {}
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key ~= "totemtimers" then db.cineShow[item.key] = false end
	end
	for _, setting in pairs(ns.CINE_SHOW_SETTING) do db[setting] = false end
	db.frameRules, db.rowFollow, db.rowHiddenAlpha, db.frameForce = {}, {}, {}, {}
	db.hiddenAlpha = 0
	ns.RefreshFrameForce()
	ns.KeepYourFrameUp = function() return false end
	TotemFrame.testParent = PlayerBottomManagedFrameContainer
end
local function Set(key, how)
	if how == "ticked" then db.cineShow[key] = true end
	if how == "rule" then db.frameRules[key] = "always" end
	if how == "floor" then db.rowHiddenAlpha[key] = 0.5 end
	if how == "key" then db.frameForce[key] = "hide" ns.RefreshFrameForce() end
	if how == "health" then
		ns.KeepYourFrameUp = function(_, entry) return entry.name == "PlayerFrame" end
	end
end

Matrix.Run({
	name = "totem-timers",
	fixed = { client = client },
	dims = {
		{ "frame", { "timers", "bar" } },
		{ "player", { "off", "ticked", "rule", "floor", "key", "health" } },
		{ "bar", { "off", "ticked", "rule", "key" } },
		{ "section", { "on", "unitsOff", "barsOff" } },
		{ "cine", { "on", "off" } },
	},
	cell = function(c)
		Clean()
		Settle(c.cine == "on")
		Set("player", c.player)
		Set("totems", c.bar)
		db.showInUnits, db.showInBars = c.section ~= "unitsOff", c.section ~= "barsOff"
		Settle(c.cine == "on")
		return Drawn(c.frame == "timers" and "TotemFrame" or "MultiCastActionBarFrame")
	end,
	pins = {
		{ "", "gone" },
		{ "cine=off", "up" },
		-- The timers: as the player frame is, whatever Totem bar says.
		{ "frame=timers player=ticked", "up" },
		{ "frame=timers player=rule", "up" },
		{ "frame=timers player=health", "up" },
		{ "frame=timers player=floor cine=on", "0.50" },
		{ "frame=timers section=unitsOff", "up" },
		{ "frame=timers player=key", "gone" },
		-- The bar: its own row and section.
		{ "frame=bar bar=ticked", "up" },
		{ "frame=bar bar=rule", "up" },
		{ "frame=bar section=barsOff", "up" },
		{ "frame=bar bar=key", "gone" },
	},
})

-- The timers' row on its own: rowFollow false (its own settings), or following
-- another row; then what it says, under the player frame up or down.
Matrix.Run({
	name = "totem-timers-own",
	fixed = { client = client },
	dims = {
		{ "player", { "off", "ticked", "health" } },
		{ "timers", { "unset", "offTick", "ticked", "rule", "never", "floor", "key", "followBar" } },
		{ "section", { "on", "unitsOff" } },
		{ "switched", { "before", "during" } }, -- (set out of CineMode, or while it's on)
	},
	cell = function(c)
		Clean()
		Settle(c.switched == "during")
		db.rowFollow.totemtimers = false
		Set("player", c.player)
		if c.timers == "offTick" then db.cineShow.totemtimers = false end
		if c.timers == "never" then db.frameRules.totemtimers = "never" end
		if c.timers == "followBar" then db.rowFollow.totemtimers, db.cineShow.totems = "totems", true end
		if c.timers == "floor" then db.cineShow.totemtimers = false end
		Set("totemtimers", c.timers)
		db.showInUnits = c.section == "on"
		Settle(true)
		return Drawn("TotemFrame")
	end,
	pins = {
		{ "", "gone" },
		{ "timers=ticked", "up" },
		{ "timers=rule", "up" },
		{ "timers=followBar", "up" },
		{ "timers=floor", "0.50" },
		{ "timers=unset player=ticked", "up" }, -- (no tick of its own yet: the Player frame row's)
		{ "section=unitsOff", "up" },
		{ "timers=key", "gone" },
	},
})

-- Put elsewhere by another addon: on a spot of their own (loose, DaylightUI's
-- way) the Totem bar's row decides to start with, as before they had a row; in
-- a frame of the addon's that fades itself (faded, EllesmereUI's and FlareUI's
-- way), that frame's fade is what shows, whatever the timers' row says.
ns.FadeWithRow("totems", "totems", { "FadedAddonTotemHolder" }, true, true)
Matrix.Run({
	name = "totem-timers-parent",
	fixed = { client = client },
	dims = {
		{ "holder", { "loose", "faded" } },
		{ "player", { "off", "ticked" } },
		{ "bar", { "off", "ticked", "rule" } },
		{ "timers", { "follow", "ownOff", "ownTicked" } },
	},
	cell = function(c)
		Clean()
		TotemFrame.testParent = c.holder == "loose" and SomeAddonTotemHolder or FadedAddonTotemHolder
		if c.timers ~= "follow" then
			db.rowFollow.totemtimers, db.cineShow.totemtimers = false, c.timers == "ownTicked"
		end
		Set("player", c.player)
		Set("totems", c.bar)
		Settle(true)
		local out = Drawn("TotemFrame") .. (TotemFrame.testIgnore and " apart from its holder" or "")
		Clean()
		return out
	end,
	pins = {
		{ "", "gone" },
		{ "timers=follow bar=ticked", "up" },
		{ "timers=follow bar=rule", "up" },
		{ "timers=ownTicked", "up" },
		{ "holder=faded bar=off", "gone" },
		{ "holder=faded bar=ticked", "up" },
		{ "holder=faded bar=rule", "up" },
	},
})
-- luacheck: pop

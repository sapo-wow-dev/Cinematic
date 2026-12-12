-- A Show in section switched off lets every frame in it go, whichever fade
-- group it shares (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-section-gate-shared-groups.md):
--   python -I Tools/offline/run.py Tools/offline/sectiongatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/sectiongatematrix.lua forever --base <ref>
-- The fade groups bars, sidebars and questtimer were in no section: no row
-- has them as its key or in its groups. "bars" holds frames of two sections,
-- Action Bars (the bars) and Menus & Info (micro menu, bags, XP and rep bars).
-- Every cell is what's on screen: the frame's alpha after 6 s of real passes
-- (ns.UpdateFrames), every row with nothing ticked, so a handled frame is
-- gone in CineMode and one let go is up.
--   section-gate: each frame, with one section off (or none), the HUD's
--     switch (handleFrames) on or off, CineMode on or off.
--   section-gate-pad: the XP and rep bars' slots, in gamepad mode or out, or
--     going in or out of it with the switch already off. In gamepad mode the
--     Gamepad page's rows have them (Forever), not Menus & Info's.
--   section-gate-key: the bags hidden by their own key (Keybinds page): gone
--     with any switch off, and no other frame of their fade group goes along.
-- (Not here: TotemFrame, whose row is Action Bars' but whose fade group,
-- player, is Unit Frames': noted on the card.)
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local forever = client == "forever"
local now = 100
local padOn = false

-- frame -> its section's switch.
local SECTION = {
	MainActionBar = "bars", MainMenuBarVehicleLeaveButton = "bars", MultiBarBottomLeft = "bars",
	MultiBarBottomRight = "bars", MultiBar5 = "bars", MultiBar6 = "bars", MultiBar7 = "bars",
	MultiBarLeft = "bars", MultiBarRight = "bars", StanceBar = "bars", PetActionBar = "bars",
	ExtraActionBarFrame = "bars", ZoneAbilityFrame = "bars", PossessActionBar = "bars", -- (the last: no row)
	MicroMenuContainer = "interface", BagsBar = "interface",
	CinematicStatusSlot1 = "interface", CinematicStatusSlot2 = "interface",
	-- (The queue eye, no row: Forever's by the minimap, retail's by the micro menu.)
	QueueStatusButton = forever and "minimap" or "interface",
	-- (Neighbors whose groups had a section already.)
	MultiCastActionBarFrame = "bars", DurabilityFrame = "interface", ObjectiveTrackerFrame = "quests",
	PlayerFrame = "units",
	-- (Other addons' frames on those rows, as their Support files add them
	-- once loaded: after the sections were first asked.)
	TestAddonBar = "bars", TestAddonMicro = "interface", TestAddonPossess = "bars",
}
if forever then SECTION.QuestTimerFrame = "quests" end -- (no row; retail has none)
local SWITCH = { bars = "showInBars", interface = "showInInterface", quests = "showInQuests", units = "showInUnits",
	minimap = "showInMinimap" }

local function KeepAlpha(frame)
	frame.SetAlpha = function(self, alpha) self.testAlpha = alpha end
	frame.GetAlpha = function(self) return self.testAlpha or 1 end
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
	for name in pairs(SECTION) do
		if not name:find("^Cinematic") then KeepAlpha(CreateFrame("Frame", name, UIParent)) end
	end
end)
local db = ns.db
KeepAlpha(_G.CinematicStatusSlot1)
KeepAlpha(_G.CinematicStatusSlot2)
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.IsGamePadOn = function() return padOn end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
local Matrix = dofile("Tools/offline/matrix.lua")

for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
-- Nothing ticked, no rule: a handled frame goes in CineMode.
db.cineShow = {}
for _, item in ipairs(ns.COMBAT_SHOW) do db.cineShow[item.key] = false end
for _, setting in pairs(ns.CINE_SHOW_SETTING) do db[setting] = false end
ns.RuleShows = function() return nil end -- (rows with a rule to start with: the damaged gear figure's)
db.questTimerShow = false
db.mouseover = false
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end
Bump()
ns.BuildManagedList()
ns.FadeWithRow("mainbar", "bars", { "TestAddonBar" })
ns.FadeWithRow("micro", "bars", { "TestAddonMicro" })
ns.FadeWithRow(false, "bars", { "TestAddonPossess" })

local function Passes(cine, seconds)
	ns.lastCinematic = cine
	for _ = 1, math.floor(seconds / 0.25) do
		now = now + 0.25
		if ns.FramesPassWanted(false) ~= false then ns.UpdateFrames(cine, 0.25) end
	end
end
-- (The switches as given, the passes, the regular scan between them.)
local function Settle(cine)
	Bump()
	Passes(cine, 3)
	ns.BuildManagedList()
	Passes(cine, 6)
end
local function Seen(name)
	local alpha = _G[name]:GetAlpha()
	return alpha > 0.99 and "up" or alpha < 0.01 and "gone" or ("%.2f"):format(alpha)
end
local function AllOn()
	for _, key in pairs(SWITCH) do db[key] = true end
	db.handleFrames, padOn = true, false
	db.frameForce = {}
	ns.RefreshFrameForce()
	Settle(false)
end

local names = {}
for name in pairs(SECTION) do names[#names + 1] = name end
table.sort(names)

-- (Each set of switches run once, every frame read from it.)
local ran = {}
local function Run(off, hud, cine)
	local key = off .. hud .. cine
	if not ran[key] then
		AllOn()
		-- (In CineMode with all on first, so a switch lets go of faded frames.)
		Settle(cine == "on")
		if off ~= "none" then db[SWITCH[off]] = false end
		db.handleFrames = hud == "on"
		Settle(cine == "on")
		local got = {}
		for _, name in ipairs(names) do got[name] = Seen(name) end
		ran[key] = got
		AllOn()
	end
	return ran[key]
end
local pins = { { "", "gone" }, { "cine=off", "up" }, { "hud=off", "up" } }
for _, name in ipairs(names) do
	pins[#pins + 1] = { ("frame=%s off=%s"):format(name, SECTION[name]), "up" }
end
Matrix.Run({
	name = "section-gate",
	fixed = { client = client },
	dims = {
		{ "frame", names },
		{ "off", { "none", "bars", "interface", "quests", "units", "minimap" } },
		{ "hud", { "on", "off" } },
		{ "cine", { "on", "off" } },
	},
	cell = function(c) return Run(c.off, c.hud, c.cine)[c.frame] end,
	pins = pins,
})

Matrix.Run({
	name = "section-gate-pad",
	fixed = { client = client },
	dims = {
		{ "frame", { "CinematicStatusSlot1", "CinematicStatusSlot2", "BagsBar" } },
		{ "pad", { "off", "on", "turnedOn", "turnedOff" } },
		{ "section", { "on", "off" } },
	},
	cell = function(c)
		AllOn()
		padOn = c.pad == "on" or c.pad == "turnedOff"
		db.showInInterface = c.section == "on"
		Settle(true)
		if c.pad == "turnedOn" or c.pad == "turnedOff" then
			padOn = c.pad == "turnedOn"
			-- (No scan and no setting changed: the passes alone.)
			Passes(true, 6)
		end
		local out = Seen(c.frame)
		AllOn()
		return out
	end,
	pins = {
		{ "section=on", "gone" },
		{ "section=off", "up" },
		-- (The Gamepad page's rows have the slots then, Forever only.)
		{ "client=forever frame=CinematicStatusSlot1 pad=on", "gone" },
		{ "client=forever frame=CinematicStatusSlot2 pad=on", "gone" },
		{ "client=forever frame=CinematicStatusSlot1 pad=turnedOn", "gone" },
		{ "client=forever frame=CinematicStatusSlot2 pad=turnedOn", "gone" },
	},
})

Matrix.Run({
	name = "section-gate-key",
	fixed = { client = client },
	dims = {
		{ "frame", { "BagsBar", "MicroMenuContainer", "MainActionBar", "MultiBarRight", "PossessActionBar" } },
		{ "off", { "none", "bars", "interface", "hud" } },
		{ "cine", { "on", "off" } },
	},
	cell = function(c)
		AllOn()
		if c.off == "hud" then db.handleFrames = false elseif c.off ~= "none" then db[SWITCH[c.off]] = false end
		db.frameForce = { bags = "hide" }
		ns.RefreshFrameForce()
		Settle(c.cine == "on")
		local out = Seen(c.frame)
		AllOn()
		return out
	end,
	pins = {
		{ "", "gone" },
		{ "cine=off", "up" },
		{ "off=hud", "up" },
		{ "off=bars frame=MainActionBar", "up" },
		{ "off=bars frame=MultiBarRight", "up" },
		{ "off=bars frame=PossessActionBar", "up" },
		{ "off=interface frame=MicroMenuContainer", "up" },
		{ "frame=BagsBar", "gone" }, -- (its key: hidden in CineMode and out, whatever's off)
	},
})
-- luacheck: pop

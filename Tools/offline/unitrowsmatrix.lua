-- Where a unit frame's rows sit beside a portrait shape of ours when the game keeps
-- the bars' heights secret, every state (the audit kit's matrix, Tools/offline/
-- matrix.lua; fix card Tools/audits/2026-12-12-unit-rows-secret-height.md):
--   python -I Tools/offline/run.py Tools/offline/unitrowsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/unitrowsmatrix.lua --base <ref>
-- A player's target (Discord, 2026-11-23, WoW Forever, out of a fight): its name and
-- bars 16 too low by its portrait, both bars with no readable height. The frames are
-- laid out as the game's files have Forever's target (Camelot/TargetFrame.lua): the
-- portrait's middle 48 under the frame's top, the health bar's top 41 under it.
-- when=first: the heights are secret from the first fit on; later: from the second.
-- Each cell: the health bar's top under the frame's after the last fit.

local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })

local function GameFrame(name, unit, left)
	local frame = CreateFrame("Button", name, UIParent)
	frame:SetSize(232, 100)
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, -20)
	frame:Show()
	frame.unit = unit
	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints()
	frame.PlayerFrameContainer, frame.TargetFrameContainer, frame.TargetFrameContent = false, false, false
	frame.PlayerFrameContent = false
	frame.FrameTexture, frame.HealthBar, frame.ManaBar, frame.Name, frame.Portrait = false, false, false, false, false
	frame.portrait = holder:CreateTexture(nil, "BACKGROUND")
	frame.portrait:SetSize(58, 58)
	frame.portrait:SetPoint("TOPLEFT", 24, -19)
	frame.healthbar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar:SetSize(124, 20)
	frame.healthbar:SetPoint("TOPRIGHT", -22, -41)
	frame.manabar = CreateFrame("StatusBar", nil, frame)
	frame.manabar:SetSize(124, 10)
	frame.manabar:SetPoint("TOP", frame.healthbar, "BOTTOM", 0, -1)
	-- (No masks on the fills: the stand-in's answer is a stub, not a count, and the
	-- dressing stopped on it before it moved a number.)
	for _, bar in ipairs({ frame.healthbar, frame.manabar }) do
		bar:SetStatusBarTexture("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health")
		bar:GetStatusBarTexture().GetNumMaskTextures = function() return 0 end
	end
	frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.name:SetPoint("BOTTOMLEFT", frame.healthbar, "TOPLEFT", 0, 4)
	frame.name:SetText("Sapo")
end

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	rawset(_G, "AlternatePowerBar", false) -- (no second power bar: a stub one stopped the dressing)
	GameFrame("PlayerFrame", "player", 20)
	GameFrame("TargetFrame", "target", 300)
	GameFrame("FocusFrame", "focus", 600)
	GameFrame("PetFrame", "pet", 900)
end)
local fighting = false
InCombatLockdown = function() return fighting end
issecretvalue = function(value) return rawequal(value, SECRET) end
-- luacheck: pop

local db = ns.db
local function Refresh()
	ns.settingsStamp = (ns.settingsStamp or 0) + 1
	ns.RefreshUnitStyle()
end

-- What's secret of a bar now: its height, alone or with its size.
local function Hide(bar, on)
	rawset(bar, "GetHeight", on and function() return SECRET end or nil)
	rawset(bar, "GetSize", on and function() return SECRET, SECRET end or nil)
end

-- (Frames are kept between cells, so is what the code remembers of them: each cell
-- has a frame with bars of its own.)
local made = 0
local function Cell(c)
	made = made + 1
	GameFrame(c.frame, ({ PlayerFrame = "player", TargetFrame = "target", FocusFrame = "focus" })[c.frame], 20)
	local frame = _G[c.frame]
	local health, power = frame.healthbar, frame.manabar
	local up, steps = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
	db.styleGeneral = true
	while up and steps < 10 do db[up], up, steps = true, ns.PageSwitchOf(up), steps + 1 end
	local hideHealth = c.secret == "health" or c.secret == "both"
	local hidePower = c.secret == "power" or c.secret == "both"
	power:SetShown(c.mana == "shown")
	if c.when == "first" then
		Hide(health, hideHealth)
		Hide(power, hidePower)
	end
	fighting = false
	-- (After the hiding: the theme dresses the frames at once, and reads them.)
	ns.ApplyStyleTheme("neon", true)
	db.ufStyle, db.ufShape = true, "petal"
	Refresh()
	Hide(health, hideHealth)
	Hide(power, hidePower)
	fighting = c.fight == "yes"
	Refresh()
	fighting = false
	local _, rel, _, x, y = health:GetPoint(1)
	local out = rel == frame and type(x) == "number" and ("top %.0f"):format(y) or "not fitted"
	Hide(health, false)
	Hide(power, false)
	db.ufStyle, db.ufShape = false, "game"
	Refresh()
	return out
end

local cells = Matrix.Run({
	name = "unit-rows",
	fixed = { client = client },
	dims = { { "frame", { "PlayerFrame", "TargetFrame", "FocusFrame" } }, { "mana", { "shown", "none" } },
		{ "secret", { "nothing", "health", "power", "both" } }, { "when", { "later", "first" } }, { "fight", { "no", "yes" } } },
	cell = Cell,
	-- (The rows' middle on the portrait's: the strip 16, health 20, mana 10, 2 between. With
	-- no mana bar they're 12 shorter, so they start 6 lower.)
	pins = {
		{ "mana=shown", "top -41" },
		{ "mana=none", "top -47" },
		-- (A height never once read: the game's own spot for the bar.)
		{ "when=first mana=none secret=health", "top -41" },
		{ "when=first mana=none secret=both", "top -41" },
	},
})
os.exit((cells.fails or 0) == 0 and 0 or 1)

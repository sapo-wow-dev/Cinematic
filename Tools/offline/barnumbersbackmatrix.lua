-- A unit frame's bar numbers once a portrait shape or a bar theme comes off, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-bar-numbers-put-back.md):
--   python -I Tools/offline/run.py Tools/offline/barnumbersbackmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/barnumbersbackmatrix.lua --base <ref>
-- The numbers are put where the game's own files put them (Blizzard_UnitFrame:
-- PlayerFrame.xml, PetFrame.xml, Camelot/TargetFrame.lua), then a look of ours
-- goes on and off. place=secret is WoW Forever's once a number held your health
-- (run qadf1): its place reads secret, and SetPoint refuses a secret one, which
-- leaves the number with no place at all. Each cell: where the health bar's and
-- the power bar's numbers are after, "lost" for one with no place.

local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })

-- (The game's frames' own places, by frame: LeftText, RightText, TextString.)
local PLACES = {
	PlayerFrame = { health = { 2, -2, 0 }, power = { 2, -2, 0 } },
	TargetFrame = { health = { 2, -3, 0 }, power = { 6, -7, 0 } },
	FocusFrame = { health = { 2, -3, 0 }, power = { 6, -7, 0 } },
	PetFrame = { health = { 0, 0, 0 }, power = { 4, 0, 2 } },
}
local KEYS = { { "LeftText", "LEFT" }, { "RightText", "RIGHT" }, { "TextString", "CENTER" } }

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
	frame.portrait:SetSize(60, 60)
	frame.portrait:SetPoint("TOPLEFT", 24, -19)
	frame.healthbar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar:SetSize(124, 20)
	frame.healthbar:SetPoint("TOPRIGHT", -22, -40)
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
InCombatLockdown = function() return false end
issecretvalue = function(value) return rawequal(value, SECRET) end
-- luacheck: pop

local db = ns.db
local function Refresh()
	ns.settingsStamp = (ns.settingsStamp or 0) + 1
	ns.RefreshUnitStyle()
end

-- New numbers on a bar, where the game has them; secret: their place can't be read,
-- and a secret one is refused, as on WoW Forever.
local function Numbers(bar, places, secret)
	for i, key in ipairs(KEYS) do
		local text = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
		text:SetPoint(key[2], bar, key[2], places[i], 0)
		text:SetText("1,310")
		if secret then
			local Get, Set = text.GetPoint, text.SetPoint
			rawset(text, "GetPoint", function(self, n)
				if Get(self, n) then return SECRET, SECRET, SECRET, SECRET, SECRET end
			end)
			rawset(text, "SetPoint", function(self, ...)
				for n = 1, select("#", ...) do
					if rawequal((select(n, ...)), SECRET) then error("FontString:SetPoint(): Usage: (\"point\" ...)", 2) end
				end
				return Set(self, ...)
			end)
		end
		bar[key[1]] = text
	end
end
-- (Where they are, by the stand-in's own record: the game can't say a secret one.)
local function Where(bar)
	local words = {}
	for _, key in ipairs(KEYS) do
		local points = rawget(bar[key[1]], "_points")
		local p = points and points[1]
		words[#words + 1] = not p and "lost" or p[1]:sub(1, 1) .. (p[2] == bar and "" or "?") .. tostring(p[4])
	end
	return table.concat(words, " ")
end

local themed = false
local function Cell(c)
	local frame = _G[c.frame]
	db.styleGeneral, db.ufStyle, db.ufShape = true, false, "game"
	local up, steps = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
	while up and steps < 10 do db[up], up, steps = true, ns.PageSwitchOf(up), steps + 1 end
	Refresh()
	Numbers(frame.healthbar, PLACES[c.frame].health, c.place == "secret")
	Numbers(frame.manabar, PLACES[c.frame].power, c.place == "secret")
	if c.look == "slab" then
		ns.ApplyStyleTheme("slate", true)
		db.ufStyle, themed = true, true
	else
		db.ufStyle, db.ufShape = true, "circle"
	end
	Refresh()
	-- (The look must have moved something, or the cell says nothing.)
	local at = Where(frame.healthbar)
	local on = at == (c.look == "circle" and "L4 R-4 C0" or at:match("^L%-?%d+ R%-7 R%-7$"))
	if c.off == "look" then
		if themed then ns.ApplyStyleTheme("game", true) end
		db.ufStyle, db.ufShape = true, "game"
	else
		db.ufStyle = false
	end
	Refresh()
	local out = Where(frame.healthbar) .. " / " .. Where(frame.manabar)
	if themed then ns.ApplyStyleTheme("game", true) themed = false end
	db.ufStyle, db.ufShape = false, "game"
	Refresh()
	return (on and "" or "look not on: ") .. out
end

local cells = Matrix.Run({
	name = "bar-numbers-back",
	fixed = { client = client },
	dims = { { "frame", { "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame" } }, { "look", { "circle", "slab" } },
		{ "off", { "look", "style" } }, { "place", { "clean", "secret" } } },
	cell = Cell,
	-- (Where the game has them, for each frame, whatever they read. Retail's that
	-- can't be read keep the spots they've gone to since 2026-11-06, the player
	-- frame's: no retail game files here to say a target's or a pet's.)
	pins = {
		{ "frame=PlayerFrame", "L2 R-2 C0 / L2 R-2 C0" },
		{ "frame=TargetFrame", "L2 R-3 C0 / L6 R-7 C0" },
		{ "frame=FocusFrame", "L2 R-3 C0 / L6 R-7 C0" },
		{ "frame=PetFrame", "L0 R0 C0 / L4 R0 C2" },
		{ "client=retail look=circle place=secret", "L2 R-2 C0 / L2 R-2 C0" },
		{ "client=retail look=slab place=secret frame=TargetFrame", "L2 R-2 C0 / L6 R-7 C0" },
		{ "client=retail look=slab place=secret frame=FocusFrame", "L2 R-2 C0 / L6 R-7 C0" },
		{ "client=retail look=slab place=secret frame=PetFrame", "L0 R-2 C0 / L4 R0 C2" },
	},
})
os.exit((cells.fails or 0) == 0 and 0 or 1)

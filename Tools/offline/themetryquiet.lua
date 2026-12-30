-- A theme only tried (the Style page's small cards, one pointed at) never touches your real frames (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/themetryquiet.lua <forever|retail> < /dev/null
-- Your own unit frame look, Style opened: the Game card told everyone the settings changed, the real player frame went
-- to the game's layout till the settling pass 0.4 s on, and the big sample was drawn from it: a smaller portrait, a big
-- level badge, the power bar over the health bar (the user's video, 2026-12-26). Checks, with the strip drawn again:
--   the real player frame stays as your look has it, and so does the sample;
--   nobody's told the settings changed, but kept answers are asked again;
--   nothing measured is kept under a theme that's only tried;
--   a real change still tells everyone.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local F = dofile("Tools/style-lab/frames.lua")
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local timers = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
end)
C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
InCombatLockdown = function() return false end
UnitExists = function(unit) return unit == "player" end
-- luacheck: pop
local function RunTimers()
	for _ = 1, 20 do
		if #timers == 0 then return end
		local list = timers
		timers = {}
		for _, fn in ipairs(list) do fn() end
	end
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (The game's player frame, as unitmatch.lua's.)
local frame = CreateFrame("Button", "PlayerFrame", UIParent)
frame:SetSize(232, 100)
frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20)
frame:Show()
local holder = CreateFrame("Frame", nil, frame)
holder:SetAllPoints()
for _, key in ipairs({ "TargetFrameContainer", "TargetFrameContent", "PlayerFrameContent", "FrameTexture", "HealthBar", "ManaBar",
	"Name", "Portrait" }) do frame[key] = false end
frame.unit = "player"
frame.PlayerFrameContainer = holder
holder.FrameTexture = holder:CreateTexture(nil, "BORDER")
holder.FrameTexture:SetAllPoints()
frame.portrait = holder:CreateTexture(nil, "BACKGROUND")
frame.portrait:SetSize(60, 60)
frame.portrait:SetPoint("TOPLEFT", 24, -19)
frame.healthbar = CreateFrame("StatusBar", nil, frame)
frame.healthbar:SetSize(124, 20)
frame.healthbar:SetPoint("TOPRIGHT", -22, -40)
frame.manabar = CreateFrame("StatusBar", nil, frame)
frame.manabar:SetSize(124, 10)
frame.manabar:SetPoint("TOP", frame.healthbar, "BOTTOM", 0, -1)
frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
frame.name:SetPoint("BOTTOMLEFT", frame.healthbar, "TOPLEFT", 0, 4)
frame.name:SetWidth(116)
frame.name:SetText("Sapo")

-- (Your own look, no theme: as the user's.)
local db = ns.GetDB()
db.styleGeneral, db.ufStyle, db.styleTheme, db.styleThemeReachUnit = true, true, "game", false
db.ufShape, db.ufPortraitSize, db.ufTexture = "cut", 1, "felfire"
db.unitFrameHangs = nil
ns.BumpSettings()
ns.RefreshUnitStyle()
RunTimers()

local function Places()
	local list = {}
	for _, region in ipairs({ frame.portrait, frame.healthbar, frame.manabar }) do
		list[#list + 1] = ("%.1f,%.1f %.1fx%.1f"):format(region:GetLeft() or -1, region:GetTop() or -1, region:GetWidth(), region:GetHeight())
	end
	return table.concat(list, " | ")
end
local yours = Places()
Check("your look is on the player frame", frame.portrait:GetWidth() > 61, yours)

if ns.MakeLazyPages then ns.MakeLazyPages("themetryquiet") end
ns.OpenOptions("Style General")
local P = ns.stylePage
Check("the Style page is made", P and P.stage and P.cards and #P.cards > 0)
if not (P and P.stage) then os.exit(1) end
local up = P.stage
while up and up ~= UIParent do
	up:Show()
	if up:GetNumPoints() == 0 then
		up:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		if (up:GetWidth() or 0) <= 0 then up:SetSize(800, 2000) end
	end
	up = up:GetParent()
end
RunTimers()
P.Draw()
RunTimers()
db.unitFrameHangs = nil -- (only what's kept from here on)
P.DrawStage()

local sample
for _, piece in ipairs(P.pieces) do if piece.sample.unit and piece.sample.unit.id == "PLAYER" then sample = piece.sample.unit end end
Check("your unit frame's sample is on it", sample ~= nil)
if not sample then os.exit(1) end
local function Sample()
	return ("portrait %.1f of %.1f, power %.1f under"):format(sample.portrait:GetWidth(), sample.health:GetWidth(),
		(sample.health:GetTop() or 0) - (sample.power:GetTop() or 0))
end
local before = Sample()

local told = 0
ns.Listen("SETTINGS_CHANGED", function() told = told + 1 end)

-- The strip again, as the page opening draws it, at each end of the themes.
local list = ns.StyleThemeList(true)
local tried = {}
for from = 1, #list, #P.cards do
	P.from = from
	P.DrawStrip(true)
	for _, card in ipairs(P.cards) do if card.theme then tried[card.theme.key] = true end end
	Check(("cards from %d: the real player frame stays yours"):format(from), Places() == yours, Places() ~= yours and Places() or nil)
	P.DrawStage()
	Check(("cards from %d: the sample too"):format(from), Sample() == before, Sample() ~= before and before .. " -> " .. Sample() or nil)
	RunTimers()
end
-- (The game's is a card of its own since the sets, 2026-12-29, not on the strip: pointed at below.)
local missed = {}
for _, theme in ipairs(list) do if theme.key ~= "game" and not tried[theme.key] then missed[#missed + 1] = theme.key end end
Check("every theme on the strip was tried", tried.codex and #missed == 0, table.concat(missed, ", "))

-- One pointed at.
for _, key in ipairs({ "game", "codex", "hearth" }) do
	P.try = key
	P.DrawStage()
	P.try = nil
	Check("pointed at " .. key .. ": the real player frame stays yours", Places() == yours)
	P.DrawStage()
	Check("pointed at " .. key .. ": then your sample again", Sample() == before, Sample() ~= before and Sample() or nil)
	RunTimers()
end
Check("nobody told the settings changed", told == 0, told)

local looks = {}
for _, client_ in pairs(db.unitFrameHangs or {}) do for look in pairs(client_) do looks[#looks + 1] = look end end
Check("measured for your look only", #looks == 1 and looks[1] == ns.UnitLookKey("PLAYER"), table.concat(looks, ", "))

-- Inside a try kept answers are asked again; after an error in one too, and it's over.
local was, inside = ns.settingsStamp, nil
ns.WithStyleTheme("codex", nil, function() inside = ns.settingsStamp end)
Check("a try: kept answers asked again, there and back", inside > was and ns.settingsStamp > inside)
Check("a try that errors says so", not pcall(ns.WithStyleTheme, "codex", nil, function() error("no") end))
Check("and your settings are back", db.styleTheme == "game" and db.ufShape == "cut")
told = 0
ns.BumpSettings()
Check("a real change still tells everyone", told == 1, told)

if fails > 0 then print(("%d FAIL"):format(fails)) os.exit(1) end
print("all PASS")

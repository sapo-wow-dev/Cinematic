-- Themes 2.0 (Dev/ThemesTwo.lua), offline: every piece's box lies inside its file, the crests' tiles meet with no gap or
-- overlap, a theme shows its own pieces and None hides all of them, no texture made twice, live theme settings untouched.
--   python -I Tools/offline/run.py Tools/offline/themestwo.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local made = 0
local function Texture()
	made = made + 1
	local t = { shown = true }
	function t:SetTexture(file) self.file = file end
	function t:SetTexCoord(l, r, top, b) self.coord = { l, r, top, b } end
	function t:SetSize(w, h) self.w, self.h = w, h end
	function t:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub end
	function t:ClearAllPoints() self.point = nil end
	function t:SetPoint(...) self.point = { ... } end
	function t:Show() self.shown = true end
	function t:Hide() self.shown = false end
	function t:SetShown(on) self.shown = on end
	function t:IsShown() return self.shown end
	return t
end
-- (The game's player frame: a real stand-in frame, its container's textures watched.)
local frame = CreateFrame("Button", nil, UIParent)
frame:SetSize(232, 100)
local content = CreateFrame("Frame", nil, frame)
local holder = CreateFrame("Frame", nil, frame)
holder.CreateTexture = Texture
frame.PlayerFrameContainer, frame.PlayerFrameContent = holder, content
content.PlayerFrameContentMain, content.PlayerFrameContentContextual = CreateFrame("Frame", nil, content), CreateFrame("Frame", nil, content)
content.PlayerFrameContentContextual.PlayerPortraitCornerIcon = content:CreateTexture()
for _, region in ipairs({ holder, content.PlayerFrameContentMain }) do -- (the stand-in's GetAlpha is always 1)
	local alpha = 1
	region.SetAlpha = function(_, value) alpha = value end
	region.GetAlpha = function() return alpha end
end
local insets
frame.SetHitRectInsets = function(_, ...) insets = { ... } end
_G.PlayerFrame = frame
SetPortraitTexture = function() end
UnitHealthPercent = function() return 82 end
UnitPowerPercent = function() return 40 end
local cvars = { statusText = "1", statusTextDisplay = "NUMERIC" }
local GetCVarWas = GetCVar
GetCVar = function(name) return cvars[name] or GetCVarWas(name) end
local GetAtlas = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function() return { width = 198, height = 71 } end
CurveConstants = { ScaleTo100 = {} }
CinematicDB = CinematicDB or {}
local was = ns.GetDB().styleTheme

-- The others: the parts Honor touches, their alpha and points watched.
local function Part(at, key)
	local part = CreateFrame("Frame", nil, at)
	local alpha = 1
	part.SetAlpha = function(_, value) alpha = value end
	part.GetAlpha = function() return alpha end
	part.SetPoint = function(self, ...) self.point = { ... } end
	if key then at[key] = part end
	return part
end
local function Host(name, unit)
	local host = CreateFrame("Button", name, UIParent)
	host.unit = unit
	host.SetHitRectInsets = function(self, ...) self.insets = { ... } end
	return host
end
-- (The game's picture on a part, and whether it's up: what Honor follows.)
local function Art(at, key, atlas)
	local part, up = Part(at, key), true
	part.GetAtlas = function() return part.atlas end
	part.IsShown = function() return up end
	part.SetShown = function(_, on) up = on end
	part.atlas = atlas or key
	return part
end
local target = Host("TargetFrame", "target")
local box = Part(target, "TargetFrameContainer")
Art(box, "FrameTexture", "normal")
Art(box, "Portrait")
Art(box, "BossPortraitFrameTexture"):SetShown(false)
target.TargetFrameContent = CreateFrame("Frame", nil, target)
local inner = Part(target.TargetFrameContent, "TargetFrameContentMain")
Art(Art(inner, "HealthBarsContainer"), "HealthBar")
Art(inner.HealthBarsContainer, "HealthBarMask")
Art(Art(inner, "ManaBar"), "ManaBarMask")
Art(inner, "LevelBackgroundCircle"):SetShown(client == "forever")
Art(inner, "LevelText")
target.CheckClassification = function() end
-- (The stand-in's hook does nothing: a real one here, after the call as in the game.)
hooksecurefunc = function(target, name, post)
	local old = target[name]
	target[name] = function(...)
		old(...)
		post(...)
	end
end
Part(Part(target.TargetFrameContent, "TargetFrameContentContextual"), "HighLevelTexture")
local pet = Host("PetFrame", "pet")
for _, name in ipairs({ "PetPortrait", "PetFrameTexture", "PetFrameFlash", "PetAttackModeTexture", "PetName", "PetFrameHealthBar", "PetFrameManaBar",
	"PetFrameHappiness", "PetFrameHealthBarMask", "PetFrameManaBarMask" }) do _G[name] = Art(pet, nil, name) end
local member = Host(nil, "party1")
member.unitToken, member.petUnitToken, member.layoutIndex = "party1", "partypet1", 1
for _, key in ipairs({ "Portrait", "Texture", "VehicleTexture", "Flash", "Name", "HealthBarContainer", "ManaBar", "NotPresentIcon" }) do Art(member, key) end
member.VehicleTexture:SetShown(false)
Art(member.HealthBarContainer, "HealthBar")
Art(member.HealthBarContainer, "HealthBarMask")
Art(member.ManaBar, "ManaBarMask")
Part(Part(member, "PartyMemberOverlay"), "Status")
Part(member.PartyMemberOverlay, "RoleIcon")
_G.PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return pairs({ [member] = true }) end } }
local raid = true
ns.RaidStyleParty = function() return raid end
local world = { reaction = 2, tapped = false, online = true, level = 12, rank = "normal" }
UnitExists = function() return true end
UnitHealth, UnitHealthMax = function() return 82 end, function() return 100 end
UnitPower, UnitPowerMax = function() return 40 end, function() return 100 end
UnitPowerType = function() return 0, "MANA" end
UnitName = function(unit) return unit end
UnitReaction = function() return world.reaction end
UnitIsTapDenied = function() return world.tapped end
UnitIsConnected = function() return world.online end
UnitLevel = function() return world.level end
UnitClassification = function() return world.rank end
UnitCanAttack = function() return true end

local seen = {}
for _, theme in ipairs(ns.THEMES_TWO) do
	Check(not seen[theme.key], theme.key .. ": its key is its own")
	seen[theme.key] = true
	local inside = #theme.pieces > 0 or theme.whole ~= nil
	for _, p in ipairs(theme.pieces) do
		inside = inside and p.left >= 0 and p.top >= 0 and p.right <= p.w and p.bottom <= p.h and p.left < p.right and p.top < p.bottom
	end
	Check(inside, theme.key .. ": every piece inside its file")
	if #theme.pieces >= 4 and theme.pieces[1].file:find("CREDITS") then
		local a, b = theme.pieces[1], theme.pieces[2]
		Check(math.abs((b.x - a.x) - 256 * a.scale) < 1e-6 and a.y == b.y, theme.key .. ": its tiles meet")
	end
end
ns.ApplyThemesTwo()
Check(made == 0, "nothing picked: no texture made")
for pass = 1, 2 do
	for _, theme in ipairs(ns.THEMES_TWO) do
		CinematicDB.devThemesTwo = { theme = theme.key }
		ns.ApplyThemesTwo()
		local pool, panel = ns.ThemesTwoState()
		local shown, under = 0, true
		for _, t in ipairs(pool) do
			if t.shown then
				shown = shown + 1
				if t.layer == "BACKGROUND" and t.sub >= -1 then under = false end
			end
		end
		if pass == 1 then Check(shown == #theme.pieces and under and (panel == nil or panel.shown == not theme.whole), theme.key .. ": its pieces shown, under the panel and frame") end
	end
	if pass == 1 then seen.made = made end
end
Check(made == seen.made, "a second round makes no new texture (" .. made .. ")")
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
local pool, panel = ns.ThemesTwoState()
local left = panel.shown
for _, t in ipairs(pool) do left = left or t.shown end
Check(not left, "None: everything hidden")
CinematicDB.devThemesTwo.theme = "gone"
Check(ns.ApplyThemesTwo() and not panel.shown, "a theme no longer in the list: nothing shown, no error")
-- Honor: a frame of its own over the game's, and the game's back after.
local Honor = ns.ThemesTwoHonor
local mine, on = Honor.State()
local main = content.PlayerFrameContentMain
Check(mine ~= nil and not on and not mine:IsShown() and holder:GetAlpha() == 1 and main:GetAlpha() == 1, "Honor off: hidden, the game's frame back")
CinematicDB.devThemesTwo.theme = "honor"
local ok = ns.ApplyThemesTwo()
Check(ok and mine:IsShown() and holder:GetAlpha() == 0 and main:GetAlpha() == 0 and not panel.shown, "Honor on: ours shown, the game's see-through, no crest panel")
Check(insets == nil, "Honor on: the click area stays the game's, it's the game's size")
local inside = true
for _, b in pairs(mine.spec.box) do inside = inside and b[1] >= 85 and b[1] + b[3] <= 211 and b[2] >= 27 and b[2] + b[4] <= 83 end
Check(inside and mine.rim == nil and mine.cloth == nil, "Honor on: the game's frame, every box inside it, no panel of ours")
Check(#mine.band == 1, "Honor on: one band, no copies over each other (an even fade)")
Check(mine.health:GetParent() == mine and mine.power:GetParent() == mine, "Honor on: the bars are the panel's own children (in a clipping frame it's drawn over them)")
local _, _, own = Honor.State()
local function Says() return mine.healthText:GetText(), mine.powerText:GetText() end
local function Set(display)
	cvars.statusText, cvars.statusTextDisplay = display == "NONE" and "0" or "1", display
	own.events:GetScript("OnEvent")(own.events, "CVAR_UPDATE", "statusTextDisplay")
	return Says()
end
local hp, mp = Set("NUMERIC")
Check(hp == "82 / 100" and mp == "40 / 100", "its texts, numbers: " .. tostring(hp) .. ", " .. tostring(mp))
hp, mp = Set("PERCENT")
Check(hp == "82%" and mp == "40%", "its texts, percent: " .. tostring(hp) .. ", " .. tostring(mp))
hp, mp = Set("NONE")
Check((hp or "") == "" and (mp or "") == "", "its texts, none")
Set("NUMERIC")
local second = CreateFrame("StatusBar", nil, UIParent)
second.powerType, second.powerName = 0, "MANA"
_G.AlternatePowerBar = second
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
CinematicDB.devThemesTwo.theme = "honor"
ns.ApplyThemesTwo()
Check(mine.grown and mine.second:IsShown(), "a second power bar: a third bar of ours")
-- Target, pet and party with it.
local aim, _, aimed = Honor.State("target")
Check(aim and aim:IsShown() and target.TargetFrameContainer:GetAlpha() == 0 and target.TargetFrameContent.TargetFrameContentMain:GetAlpha() == 0,
	"target: ours shown, the game's see-through")
Check(target.TargetFrameContent.TargetFrameContentContextual:GetAlpha() == 1, "target: its icons stay")
local function Look() Honor.Refresh(aimed) return aim.worn end
Check(#aim.band == 1, "target: one band, no copies over each other (an even fade)")
Check(aim.frame.atlas == "normal" and aim.power:IsShown() and not aim.dragon:IsShown() and aim.disc:IsShown() == (client == "forever"),
	"target: the game's picture, power bar, level circle; no dragon")
box.FrameTexture.atlas = "minus"
inner.ManaBar:SetShown(false)
box.BossPortraitFrameTexture:SetShown(true)
target:CheckClassification()
Check(aim.frame.atlas == "minus" and not aim.power:IsShown() and aim.dragon:IsShown(), "target: another shape follows as the game picks it")
inner.ManaBar:SetShown(true)
box.BossPortraitFrameTexture:SetShown(false)
box.FrameTexture.atlas = "normal"
target:CheckClassification()
Check(aim.frame.atlas == "normal" and aim.power:IsShown() and not aim.dragon:IsShown(), "target: and back")
Check(Look() == Honor.RED and aim.level:GetText() == "12", "target, an enemy: red band, its level")
world.reaction, world.rank = 4, "rareelite"
Check(Look() == Honor.GRAY and aim.level:GetText() == "12+", "target, neutral and elite: gray band, 12+")
world.reaction, world.level = 5, -1
Check(Look() == Honor.GREEN and aim.level:GetText() == "??", "target, a friend; a skull's level: green band, ??")
world.reaction, world.tapped = 2, true
Check(Look() == Honor.GRAY, "target, someone else's kill: gray band")
box.FrameTexture.atlas = "UI-HUD-UnitFrame-Target-MinusMob-PortraitOn"
target:CheckClassification()
Check((aim.frame.atlas == "UI-HUD-UnitFrame-Target-PortraitOn") == (client == "forever") and (aim.celled == aim.spec.small) == (client == "retail"),
	"target, a small mob: the full frame on Forever, its own on retail")
box.FrameTexture.atlas = "normal"
target:CheckClassification()
local dog = Honor.State("pet")
Check(dog and dog:IsShown() and _G.PetPortrait:GetAlpha() == 0 and _G.PetFrameHealthBar:GetAlpha() == 0 and _G.PetFrameHappiness.point == nil
	and pet.insets == nil, "pet: ours shown, its happiness and its click area left alone")
Check(Honor.State("party") == nil and member.Portrait:GetAlpha() == 1, "raid-style party frames: left alone")
raid = false
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
Check(not aim:IsShown() and target.TargetFrameContainer:GetAlpha() == 1 and _G.PetPortrait:GetAlpha() == 1, "None: target and pet are the game's again")
CinematicDB.devThemesTwo.theme = "honor"
ns.ApplyThemesTwo()
local mate, _, mated = Honor.State("party")
Check(mate and mate:IsShown() and member.HealthBarContainer:GetAlpha() == 0 and member.NotPresentIcon.point == nil and member.insets == nil,
	"party, the game's own frames: ours shown, its side icon and click area left alone")
member.VehicleTexture:SetShown(true)
Honor.Refresh(mated)
Check(mate.frame.atlas == "VehicleTexture", "party: a vehicle's frame while driving one")
member.VehicleTexture:SetShown(false)
Honor.Refresh(mated)
Check(mate.frame.atlas == "Texture", "party: and its own after")
local color
mate.health.SetStatusBarColor = function(_, red) color = red end
world.online = false
mated.events:GetScript("OnEvent")(mated.events, "UNIT_CONNECTION", "party1")
Check(color == 0.5, "party, offline: a gray bar")
local power
mate.power.SetValue = function(_, value) power = value end
mated.events:GetScript("OnEvent")(mated.events, "UNIT_POWER_FREQUENT", "partypet1")
Check(power == nil, "party: its pet's mana changes nothing")
mated.events:GetScript("OnEvent")(mated.events, "UNIT_POWER_FREQUENT", "party1")
Check(power == 40, "party: its own mana goes in the bar")
local busy = 0
for _, o in ipairs({ aimed, mated }) do for _ in pairs(o.events._events) do busy = busy + 1 end end
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
for _, o in ipairs({ aimed, mated }) do for _ in pairs(o.events._events) do busy = busy - 100 end end
Check(busy > 0, "None: every event let go")
CinematicDB.devThemesTwo.theme = "honor"
ns.ApplyThemesTwo()
local Locked = InCombatLockdown
InCombatLockdown = function() return true end
insets = nil
CinematicDB.devThemesTwo.theme = "glade"
ns.ApplyThemesTwo()
Check(insets == nil and holder:GetAlpha() == 1 and panel.shown, "another theme in a fight: put on, the click area waits")
InCombatLockdown = Locked
local GetFile = GetFileIDFromPath
GetFileIDFromPath = function() return nil end
CinematicDB.devThemesTwo.theme = "honor"
local worn, why = ns.ApplyThemesTwo()
Check(worn == false and why ~= nil and holder:GetAlpha() == 1, "no art on a client: the game's frame stays (" .. tostring(why) .. ")")
GetFileIDFromPath = GetFile
C_Texture.GetAtlasInfo = function() end
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
CinematicDB.devThemesTwo.theme = "honor"
worn = ns.ApplyThemesTwo()
Check(worn == false and holder:GetAlpha() == 1, "no such frame on a client: the game's stays")
C_Texture.GetAtlasInfo = GetAtlas
CinematicDB.devThemesTwo.theme = nil
ns.ApplyThemesTwo()
Check(ns.GetDB().styleTheme == was, "the live theme is untouched")

-- Action bar 1: hung on the first button's holder (never the bar, which measures all it holds), the game's parts back after.
local strip = CreateFrame("Frame", nil, UIParent)
strip:SetSize(562, 45)
Part(strip, "BorderArt")
Part(strip, "EndCaps")
local out = {}
local function Pool() return { EnumerateActive = function() return pairs(out) end } end
strip.HorizontalDividersPool, strip.VerticalDividersPool = Pool(), { EnumerateActive = function() return pairs({}) end }
strip.UpdateDividers = function() end
out[Part(strip)] = true
local before
_G.MainActionBar = strip
for i = 1, 12 do
	local box = CreateFrame("Frame", nil, strip)
	local button = CreateFrame("CheckButton", nil, box)
	button:SetSize(45, 45)
	local normal = Part(button, "SlotArt") and Part(button, "SlotBackground") and Part(button)
	button.GetNormalTexture = function() return normal end
	_G["ActionButton" .. i] = button
end
before = select("#", strip:GetChildren()) + select("#", strip:GetRegions())
local function Pick(key)
	CinematicDB.devThemesTwo.theme = key
	ns.ApplyThemesTwo()
end
InCombatLockdown = function() return true end
Pick("honor")
Check(Honor.Bar() == nil, "bar 1, picked in a fight: waits for its end")
InCombatLockdown = Locked
Pick(nil)
local StyleOn = ns.StyleOn
ns.StyleOn = function(key) return key == "abStyle" end
Pick("honor")
Check(Honor.Bar() == nil and Honor.BarTaken() ~= nil, "bar 1 with Action Bars Style on: left alone")
ns.StyleOn = StyleOn
Pick(nil)
strip.BorderArt:SetAlpha(0.6) -- (CineMode, half faded)
Pick("honor")
local steel = Honor.Bar()
local first = _G.ActionButton1
Check(steel and steel.on and steel.panel:IsShown() and #steel.rims == 12, "bar 1: steel on, a rim on all 12 buttons")
Check(steel.panel:GetParent() == first:GetParent() and select("#", strip:GetChildren()) + select("#", strip:GetRegions()) == before,
	"bar 1: nothing of ours on the bar itself")
Check(strip.BorderArt:GetAlpha() == 0 and strip.EndCaps:GetAlpha() == 0 and next(out):GetAlpha() == 0 and first:GetNormalTexture():GetAlpha() == 0
	and first.SlotArt:GetAlpha() == 0, "bar 1: the game's border, griffins, dividers and button frames see-through")
strip.BorderArt:SetAlpha(0.8)
Check(strip.BorderArt:GetAlpha() == 0, "bar 1: CineMode fading its border doesn't bring it back")
local late = Part(strip)
out[late] = true
strip:UpdateDividers()
Check(late:GetAlpha() == 0, "bar 1: a divider made later is see-through too")
Pick(nil)
Check(not steel.panel:IsShown() and strip.BorderArt:GetAlpha() == 0.8 and strip.EndCaps:GetAlpha() == 1 and late:GetAlpha() == 1
	and first:GetNormalTexture():GetAlpha() == 1, "None: bar 1 is the game's again, its border as faded as it was last set")
strip.BorderArt:SetAlpha(1)
Check(strip.BorderArt:GetAlpha() == 1, "None: the border's alpha is the game's to set")
Pick("honor")
Check(Honor.Bar() == steel and steel.on and strip.BorderArt:GetAlpha() == 0, "bar 1 on again: nothing made twice")
Pick(nil)

-- The Dev hub's list: a line for every page of the hub this client makes (read from Options.lua's HUBS), each opening it.
local list = ns.AddonsPage.BuildTools(UIParent, 560)
list.Refresh()
local without = list.toolsShown
ns.OpenOptions("Addon Support Tools")
local canvas = ns.PageCanvas("Addon Support Tools")
for _ = 1, 2 do if canvas:GetScript("OnShow") then canvas:GetScript("OnShow")(canvas) end end
list = ns.AddonsPage.toolsView
local lines, listed = {}, 0
local opened
for _, row in ipairs(list.more) do if row:IsShown() then lines[row.tool.key] = row end end
ns.OpenOptions = function(name) opened = name end
local file = io.open("Options.lua", "rb")
local hub = file:read("*a"):match('{ name = "Dev", pages = {(.-)\n\t\t} },')
file:close()
for name in hub:gmatch('\n%s*{ "([^"]+)"') do
	if name ~= "Addon Support Tools" then
		local made, row = ns.PageCanvas(name) ~= nil, lines[name]
		opened = nil
		if row then row:GetScript("OnClick")(row, "LeftButton") end
		if made then listed = listed + 1 end
		Check(made == (row ~= nil) and opened == (made and name or nil),
			("Dev list, %s: %s"):format(name, made and "its line opens it" or "not on this client, no line"))
	end
end
Check(listed == (client == "retail" and 7 or 8) and list.toolsShown == without + listed, ("%d lines in all, %d pages"):format(list.toolsShown, listed))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

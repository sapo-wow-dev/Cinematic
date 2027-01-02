-- Themes 2.0 (Dev/ThemesTwo.lua), offline: every piece's box lies inside its file, the crests' tiles meet with no gap or
-- overlap, a theme shows its own pieces and None hides all of them, no texture made twice, live theme settings untouched.
--   python -I Tools/offline/run.py Tools/offline/themestwo.lua [forever|retail] [release] < /dev/null
--   (release: only the files a player has, Cinematic.toc: every class on and off by the settings alone.)
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
local release = arg and arg[2] == "release"
local ns = dofile("Tools/offline/load.lua")(client, release and "Cinematic.toc" or "CinematicDev.toc")
ns.RefreshPlateCastStyle = function() end -- (the cast bar page's own work: not checked here, only that the kit hears it)
local Matrix = dofile("Tools/offline/matrix.lua")
local function States(spec) -- (the audit kit's cells, their pins counted with the rest)
	spec.fixed = { client = client }
	fails = fails + (Matrix.Run(spec).fails or 0)
end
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
-- (Focus: the target's shape. A target of target and a party pet: the parts Honor follows.)
local function Copy(host)
	local container = Part(host, "TargetFrameContainer")
	for _, key in ipairs({ "FrameTexture", "Portrait", "BossPortraitFrameTexture" }) do Art(container, key) end
	host.TargetFrameContent = CreateFrame("Frame", nil, host)
	local middle = Part(host.TargetFrameContent, "TargetFrameContentMain")
	Art(Art(middle, "HealthBarsContainer"), "HealthBar")
	Art(middle.HealthBarsContainer, "HealthBarMask")
	Art(Art(middle, "ManaBar"), "ManaBarMask")
	Art(middle, "LevelBackgroundCircle")
	Art(middle, "LevelText")
	Part(Part(host.TargetFrameContent, "TargetFrameContentContextual"), "HighLevelTexture")
end
local focus = Host("FocusFrame", "focus")
Copy(focus)
local tot = CreateFrame("Button", nil, target)
target.totFrame, tot.unit = tot, "targettarget"
for _, key in ipairs({ "Portrait", "FrameTexture", "Name", "HealthBar", "ManaBar" }) do Art(tot, key) end
Art(tot.HealthBar, "HealthBarMask")
Art(tot.ManaBar, "ManaBarMask")
-- (The game's DEAD and UNCONSCIOUS, on the target and its target.)
for _, on in ipairs({ inner.HealthBarsContainer, tot.HealthBar }) do
	on.DeadText, on.UnconsciousText = on:CreateFontString(), on:CreateFontString()
	on.DeadText:SetText("DEAD")
	on.UnconsciousText:SetText("UNCONSCIOUS")
	on.DeadText:Hide()
	on.UnconsciousText:Hide()
end
target.CheckDead = function() end
local pet = Host("PetFrame", "pet")
for _, name in ipairs({ "PetPortrait", "PetFrameTexture", "PetFrameFlash", "PetAttackModeTexture", "PetName", "PetFrameHealthBar", "PetFrameManaBar",
	"PetFrameHappiness", "PetFrameHealthBarMask", "PetFrameManaBarMask" }) do _G[name] = Art(pet, nil, name) end
_G.PetFrameTexture.SetDesaturated = function(self, on) self.gray = on end
_G.PetFrameTexture.IsDesaturated = function(self) return self.gray == true end
_G.PetFrameTexture.SetVertexColor = function(self, ...) self.tint = { ... } end
_G.PetFrameTexture.GetVertexColor = function(self) return unpack(self.tint or { 1, 1, 1, 1 }) end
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
member.PetFrame = CreateFrame("Button", nil, member)
member.PetFrame.unitToken, member.PetFrame.unit = "partypet1", "partypet1"
for _, key in ipairs({ "Portrait", "Texture", "Flash", "HealthBar" }) do Art(member.PetFrame, key) end
local raid = true
ns.RaidStyleParty = function() return raid end
local world = { reaction = 2, tapped = false, online = true, level = 12, rank = "normal" }
UnitExists = function() return true end
UnitGetIncomingHeals = function() end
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
UnitIsPlayer = function() return world.player or false end -- (a creature, till the targets' part below)

-- (The stand-in's catch-all answers any name, and its lists never end: the panels' frames aren't here till made below.)
for _, name in ipairs({ "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "BagsBar", "MicroMenu", "MinimapCluster",
	"ContainerFrameCombinedBags", "Minimap", "PlayerCastingBarFrame", "ActionButton1", "MainActionBar" }) do _G[name] = false end
for i = 1, 13 do _G["ContainerFrame" .. i] = false end

if release then
	local Set, db = ns.ClassSet, ns.db
	raid = false
	Check(ns.THEMES_TWO == nil and ns.ApplyThemesTwo == nil and ns.ThemesTwoHonor == nil, "release: no dev page, no Honor")
	Check(db.styleClassOn == false and ns.DEFAULTS.styleClassOn == false, "release: Class is off to start")
	db.styleGeneral, db.ufStyle, db.abStyle, db.styleTheme = true, false, false, "game"
	ns.ApplyClassSet(true)
	Check(holder:GetAlpha() == 1 and made == 0, "release: Class off, the game's frame, no texture made")
	-- (Yours can't be drawn: the game's stays, the error told once; drawn the next time.)
	local textures, told, Told = ns.TEXTURES, 0, geterrorhandler
	geterrorhandler = function() return function() told = told + 1 end end
	ns.TEXTURES = nil
	ns.ThemesTwoWarrior.Wear(true)
	Check(told == 1 and holder:GetAlpha() == 1 and not ns.ThemesTwoWarrior.State(), "yours can't be drawn: the game's frame stays, and the error's told")
	ns.TEXTURES = textures
	for _, key in ipairs(Set.CLASSES) do
		db.styleClassOn, db.styleClassTheme = true, key
		local worn, why = ns.ApplyClassSet(true)
		local ours, on = ns.CLASS_FRAMES[key].State()
		Check(worn and ours and on and ours:IsShown() and holder:GetAlpha() == 0 and _G.PetPortrait:GetAlpha() == 0, "release: " .. key .. " on" .. (why and ": " .. tostring(why) or ""))
		for other, Theme in pairs(ns.CLASS_FRAMES) do
			if other ~= key and Theme.State() then Check(not Theme.State():IsShown(), "release: " .. other .. "'s is gone") end
		end
		db.styleClassOn = false
		ns.ApplyClassSet(true)
		Check(not ours:IsShown() and holder:GetAlpha() == 1 and _G.PetPortrait:GetAlpha() == 1, "release: " .. key .. " off, the game's back")
	end
	Check(#Set.CLASSES == 13, "release: 13 classes")

	-- What a frame of the game's shows that ours must too (the review of 2026-12-30): your third bar, shields, the parts you hid, a party
	-- that comes back from raid-style, and the game's frame when one of ours can't be drawn.
	local Targets, PartyFrame = ns.ThemesTwoTargets, _G.PartyFrame
	PartyFrame.UpdatePartyFrames = function() end
	local area, stagger = CreateFrame("Frame"), CreateFrame("StatusBar")
	local low, high, value = 0, 100, 25
	stagger.powerName, stagger.overrideArtInfo = "STAGGER", { r = 1, g = 0.5, b = 0.25 }
	stagger.SetValue, stagger.GetValue = function(_, v) value = v end, function() return value end
	stagger.SetMinMaxValues, stagger.GetMinMaxValues = function(_, a, b) low, high = a, b end, function() return low, high end
	stagger.SetStatusBarColor = function() end
	_G.PlayerFrameAlternatePowerBarArea = area
	db.styleClassOn, db.styleClassTheme = true, "monk"
	raid = true
	UnitGetTotalAbsorbs = function() return 30 end
	ns.ApplyClassSet(true)
	local ours = ns.ThemesTwoMonk.State()
	Check(ours.third == nil, "third bar: none made without one")
	frame.activeAlternatePowerBar = stagger
	ns.ThemesTwoMonk.Refresh()
	local bar, got = ours.third, {}
	Check(bar ~= nil and bar:IsShown(), "third bar: there with the game's")
	bar.SetValue = function(_, v) got.value = v end
	bar.SetMinMaxValues = function(_, _, most) got.most = most end
	bar.SetStatusBarColor = function(_, r, g) got.r, got.g = r, g end
	stagger:SetValue(60)
	stagger:SetMinMaxValues(0, 400)
	stagger:SetStatusBarColor(1, 1, 1)
	Check(got.value == 60 and got.most == 400 and got.r > got.g, "third bar: what the game's is given, and its color")
	stagger:Hide()
	ns.ThemesTwoMonk.Refresh()
	got = {}
	stagger:SetValue(10)
	Check(not bar:IsShown() and got.value == nil, "third bar: gone with the game's, and no longer told")
	stagger:Show()
	ns.ThemesTwoMonk.Refresh()
	Check(bar:IsShown() and ours.third == bar, "third bar: the same one again")

	-- Numbers: the game's own words, left, right and middle, on yours and the third bar; gone with Class off.
	local function Words(on, ...)
		on.TextString, on.LeftText, on.RightText = on:CreateFontString(), on:CreateFontString(), on:CreateFontString()
		on.TextString:SetText((select(1, ...)))
		on.LeftText:SetText((select(2, ...)))
		on.RightText:SetText((select(3, ...)))
		return on
	end
	local function Read(texts) return ("%s|%s|%s"):format(texts[1]:GetText() or "", texts[2]:GetText() or "", texts[3]:GetText() or "") end
	Check(ours.healthText:GetText() == "82 / 100" and not ours.copied, "numbers: a bar of the game's with no texts, ours by the setting")
	db.styleClassOn = false
	ns.ApplyClassSet(true)
	frame.healthbar, frame.manabar = Words(CreateFrame("StatusBar"), "", "100%", "554 K"), Words(CreateFrame("StatusBar"), "", "", "26")
	Words(stagger, "", "40%", "250 K")
	db.styleClassOn = true
	ns.ApplyClassSet(true)
	Check(Read(ours.healthTexts) == "|100%|554 K" and Read(ours.powerTexts) == "||26", "numbers: the game's, left and right: " .. Read(ours.healthTexts))
	Check(Read(ours.thirdTexts) == "|40%|250 K", "numbers: the third bar's too: " .. Read(ours.thirdTexts))
	frame.healthbar.LeftText:SetText("")
	frame.healthbar.RightText:SetText("")
	frame.healthbar.TextString:SetText("277 K / 554 K")
	stagger.RightText:SetText("90 K")
	ns.ThemesTwoMonk.Refresh()
	Check(Read(ours.healthTexts) == "277 K / 554 K||" and Read(ours.thirdTexts) == "|40%|90 K", "numbers: as the game writes them, a refresh of ours leaves them")
	stagger:Hide()
	ns.ThemesTwoMonk.Refresh()
	stagger.RightText:SetText("80 K")
	Check(Read(ours.thirdTexts) == "||", "numbers: none with the third bar gone, and no longer told")
	stagger:Show()
	ns.ThemesTwoMonk.Refresh()
	Check(Read(ours.thirdTexts) == "|40%|80 K", "numbers: back with it")
	db.styleClassTheme = "shaman"
	ns.ApplyClassSet(true)
	local other = ns.ThemesTwoShaman.State()
	frame.healthbar.TextString:SetText("1 K / 554 K")
	Check(Read(other.healthTexts) == "1 K / 554 K||" and Read(ours.healthTexts) == "||", "numbers: another class's look: on it, not on the one before")
	db.styleClassOn = false
	ns.ApplyClassSet(true)
	frame.healthbar.TextString:SetText("2 K / 554 K")
	Check(Read(other.healthTexts) == "||" and Read(other.thirdTexts) == "||", "numbers: Class off, no longer told")
	frame.healthbar, frame.manabar, stagger.TextString, stagger.LeftText, stagger.RightText = nil, nil, nil, nil, nil
	db.styleClassOn, db.styleClassTheme = true, "monk"
	ns.ApplyClassSet(true)

	-- Shields: on yours at once and as they change; none on the small quiet ones.
	local shield
	ours.shield.SetValue = function(_, v) shield = v end
	ns.ThemesTwoMonk.Refresh()
	Check(shield == 30, "shield: yours, as the frame's brought up to date")
	UnitGetTotalAbsorbs = function() return 12 end
	local _, _, own = ns.ThemesTwoMonk.State()
	own.events:GetScript("OnEvent")(own.events, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
	Check(shield == 12, "shield: and as it changes")
	Targets.Pretend("MAGE") -- (your target and the rest: a mage)
	Check(Targets.State("target").shield ~= nil and Targets.State("pet").shield ~= nil and Targets.State("tot").shield == nil, "shield: your target's and pet's, not a target's target's")

	-- The parts you hid: ours go with the game's, and come back.
	db.enabled, db.handleFrames = true, true
	local FRAMES
	for i = 1, 20 do
		local name, held = debug.getupvalue(ns.HoldUnitParts, i)
		if name == "FRAMES" then FRAMES = held end
	end
	local alpha = {}
	for _, key in ipairs({ "name", "level", "health", "healthText", "power", "powerText", "face", "art" }) do
		local region = ours[key]
		alpha[key] = 1
		region.SetAlpha = function(_, a) alpha[key] = a end
		region.GetAlpha = function() return alpha[key] end
	end
	local cut = ours.cuts
	for _, mask in ipairs(cut) do
		mask.file = "Holes"
		mask.SetTexture = function(_, file) mask.file = file end
	end
	local function Cuts(what)
		local n = 0
		for _, mask in ipairs(cut) do if mask.file:find(what) then n = n + 1 end end
		return n
	end
	for part, keys in pairs({ Name = { "name" }, Level = { "level" }, Numbers = { "healthText", "powerText" }, Health = { "health", "healthText" },
		Power = { "power", "powerText" }, Portrait = { "face" }, Art = { "art" } }) do
		db["unitPartPlayer" .. part] = false
		ns.ApplyUnitFrameParts()
		for _ = 1, 40 do FRAMES.StepFades(0.1) end -- (faded, as the game's)
		local hid, others, mine = true, true, {}
		for _, key in ipairs(keys) do hid, mine[key] = hid and alpha[key] == 0, true end
		for key, a in pairs(alpha) do if not mine[key] then others = others and a == 1 end end
		Check(hid and others, "hidden " .. part .. ": ours too, and nothing else")
		if part == "Art" then
			local up = 0
			for _, flame in ipairs(ours.flames) do if flame:IsShown() then up = up + 1 end end
			Check(#ours.flames > 0 and up == 0, "hidden Art: what moves on it too")
			Check(#cut > 2 and Cuts("Holes") == 0, "hidden Art: the face and bars whole, not cut to it")
		end
		db["unitPartPlayer" .. part] = true
		ns.ApplyUnitFrameParts()
		for _ = 1, 40 do FRAMES.StepFades(0.1) end
		local back = true
		for _, a in pairs(alpha) do back = back and a == 1 end
		Check(back, part .. " ticked again: back")
		if part == "Art" then
			local up = 0
			for _, flame in ipairs(ours.flames) do if flame:IsShown() then up = up + 1 end end
			Check(up == #ours.flames, "Art ticked again: what moves too")
			Check(Cuts("Holes") == #cut, "Art ticked again: cut to it again")
		end
	end

	-- DEAD and UNCONSCIOUS on your target and its target: the game's word, gone with the rows that hide it (card 2026-12-31-class-dead-words).
	local function Settled()
		ns.ApplyUnitFrameParts()
		for _ = 1, 40 do FRAMES.StepFades(0.1) end
	end
	local ToT = _G.TargetFrameToT
	_G.TargetFrameToT = tot
	States({
		name = "class-dead-words",
		dims = { { "on", { "target", "tot" } }, { "is", { "alive", "dead", "unconscious" } }, { "hidden", { "nothing", "word", "health" } } },
		cell = function(c)
			local small = c.on == "tot"
			local f, _, o = Targets.State(c.on)
			local theirs = small and tot.HealthBar or inner.HealthBarsContainer
			for _, text in ipairs(f.fallen or {}) do
				if not text.faint then -- (the stand-in's texts keep no alpha)
					text.faint = 1
					text.SetAlpha = function(self, a) self.faint = a end
					text.GetAlpha = function(self) return self.faint end
				end
			end
			db.unitPartTargetDeadText, db.unitPartTargetHealth = c.hidden ~= "word", c.hidden ~= "health"
			Settled()
			theirs.DeadText:SetShown(c.is == "dead")
			theirs.UnconsciousText:SetShown(c.is == "unconscious")
			if small then o.Soon() else target:CheckDead() end
			local out = {}
			for _, text in ipairs(f.fallen or {}) do
				if text:IsShown() and text.faint > 0 then out[#out + 1] = text:GetText() end
			end
			theirs.DeadText:Hide()
			theirs.UnconsciousText:Hide()
			db.unitPartTargetDeadText, db.unitPartTargetHealth = true, true
			Settled()
			return #out > 0 and table.concat(out, " ") or "no word"
		end,
		pins = { { "", "no word" }, { "is=dead", "DEAD" }, { "is=unconscious", "UNCONSCIOUS" },
			{ "on=target hidden=word", "no word" }, { "hidden=health", "no word" } }, -- (a target's target has no row for the word)
	})
	_G.TargetFrameToT = ToT

	-- A hidden part as the class on your target changes: the new frame's at once, no pass between; the old one's let go, so nothing
	-- counts as hidden once the row's back (card 2026-12-31-class-parts-swap).
	local fresh = { "PRIEST", "WARRIOR", "DRUID", "WARLOCK" }
	States({
		name = "class-parts-swap",
		dims = { { "portrait", { "hidden", "shown" } }, { "then", { "new-class", "class-worn-before", "class-off" } } },
		cell = function(c)
			local function Held(f) return ns.unitPartsHidden[f.face] ~= nil end
			wipe(ns.unitPartsHidden)
			db.styleClassOn, db.unitPartTargetPortrait = true, true
			ns.ApplyClassSet(true)
			local next_ = c["then"] == "new-class" and table.remove(fresh, 1) or "SHAMAN"
			if c["then"] == "class-worn-before" then Targets.Pretend(next_) end
			Targets.Pretend("MAGE")
			db.unitPartTargetPortrait = c.portrait == "shown"
			Settled()
			local mage = Targets.State("target")
			local before = Held(mage)
			if c["then"] == "class-off" then
				db.styleClassOn = false
				ns.ApplyClassSet(true)
			else Targets.Pretend(next_) end
			local now = c["then"] ~= "class-off" and Targets.State("target")
			local out = ("worn %s, new %s, old %s"):format(before and "hidden" or "shown", now and (Held(now) and "hidden" or "shown") or "gone",
				Held(mage) and "held" or "let go")
			if now == mage then out = "the same frame" end
			db.unitPartTargetPortrait = true
			Settled()
			return out .. (ns.AnyUnitPartHidden() and ", something held for good" or ", nothing held after")
		end,
		pins = { { "portrait=shown", "worn shown, new shown, old let go, nothing held after" },
			{ "portrait=shown then=class-off", "worn shown, new gone, old let go, nothing held after" },
			{ "portrait=hidden", "worn hidden, new hidden, old let go, nothing held after" },
			{ "portrait=hidden then=class-off", "worn hidden, new gone, old let go, nothing held after" } },
	})
	wipe(ns.unitPartsHidden)
	db.styleClassOn = true
	ns.ApplyClassSet(true)

	-- Its side's color behind a creature's name (a class's panel, a dragon's strip): gone with the name, by the name background's own row
	-- and with the art, as the game's strip is (card 2026-12-31-class-name-panel). made: the row hidden before or after the panel's made.
	do
		local Guid, Rank, was, name = UnitGUID, UnitClassification, world.player, _G.TargetFrameToT
		_G.TargetFrameToT = tot
		UnitGUID, world.player = function() return "Creature-0-1" end, false
		Targets.Pretend(nil)
		local looks = { "priest", "warrior", "druid", "warlock", "paladin", "hunter", "rogue", "monk", "evoker" }
		local function Aimed(on)
			local _, _, o = Targets.State(on)
			o.events:GetScript("OnEvent")(o.events, "PLAYER_TARGET_CHANGED")
			return (Targets.State(on))
		end
		States({
			name = "class-name-panel",
			dims = { { "on", { "class", "dragon", "tot" } }, { "row", { "none", "Name", "NameBack", "Art", "Portrait" } }, { "made", { "before", "after" } } },
			cell = function(c)
				local on = c.on == "tot" and "tot" or "target"
				for _, part in ipairs({ "Name", "NameBack", "Art", "Portrait" }) do db["unitPartTarget" .. part] = true end
				Settled()
				UnitClassification = function() return c.on == "dragon" and "elite" or "normal" end
				if c.made == "after" and #looks > 0 then db.styleClassTheme = table.remove(looks, 1) end
				if c.made == "after" then
					if c.row ~= "none" then db["unitPartTarget" .. c.row] = false end
					Settled()
				end
				ns.ApplyClassSet(true)
				local f = Aimed(on)
				if c.made == "before" and c.row ~= "none" then db["unitPartTarget" .. c.row] = false end
				Settled()
				local side = f.strip or f.panel
				local out = ("name %s, color %s"):format(ns.unitPartsHidden[f.name] and "hidden" or "shown", ns.unitPartsHidden[side] and "hidden" or "shown")
				if c.row ~= "none" then db["unitPartTarget" .. c.row] = true end
				Settled()
				return out .. (ns.AnyUnitPartHidden() and ", something held for good" or ", nothing held after")
			end,
			pins = { { "", "name shown, color shown, nothing held after" }, { "row=Name", "name hidden, color hidden, nothing held after" },
				{ "row=NameBack", "name shown, color hidden, nothing held after" }, { "row=Art", "name shown, color hidden, nothing held after" },
				{ "on=tot row=NameBack", "name shown, color shown, nothing held after" } }, -- (a target's target has no row for it)
		})
		UnitGUID, UnitClassification, world.player, _G.TargetFrameToT = Guid, Rank, was, name
		db.styleClassTheme = "auto"
		wipe(ns.unitPartsHidden)
		ns.ApplyClassSet(true)
	end
	Targets.Pretend("MAGE")

	-- Raid-style turned off with no one joining: the game puts its party frames up, ours go on.
	Check(member.Portrait:GetAlpha() == 1, "raid-style: the party's left alone")
	raid = false
	PartyFrame:UpdatePartyFrames()
	Check(Targets.State(member) ~= nil and member.Portrait:GetAlpha() == 0, "raid-style off: ours on the party at once")
	member.PetFrame.unitToken = "partypet3"
	PartyFrame:UpdatePartyFrames()
	local _, _, theirs = Targets.State(member.PetFrame)
	Check(theirs.listens == "partypet3", "a party pet dealt another number: listened to by it")
	member.PetFrame.unitToken = "partypet1"

	-- One of ours that can't be drawn: the game's frame stays, or comes back; and it's not tried over and over.
	local main = target.TargetFrameContainer
	Check(main:GetAlpha() == 0, "your target: ours on it")
	ns.TEXTURES, told = nil, 0
	Targets.Pretend("ROGUE")
	Check(told > 1 and main:GetAlpha() == 1 and Targets.State("target") == nil, "frames that can't be drawn: the game's back, one doesn't stop the next (" .. told .. " told)")
	told = 0
	Targets.Pretend("ROGUE")
	Check(told == 0 and main:GetAlpha() == 1, "and not tried again")
	geterrorhandler = Told
	ns.TEXTURES = textures
	Targets.Pretend("MAGE")
	Check(main:GetAlpha() == 0, "another look on it: drawn")
	db.styleClassOn = false
	ns.ApplyClassSet(true)
	got = {}
	stagger:SetValue(5)
	Check(got.value == nil and main:GetAlpha() == 1, "Class off: the third bar's not told, the target the game's")
	Targets.Pretend(nil)
	frame.activeAlternatePowerBar = nil
	print(fails == 0 and "ALL PASS" or fails .. " FAILED")
	os.exit(fails == 0 and 0 or 1)
end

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
local far, near = Honor.State("focus"), Honor.State("tot")
Check(far and far:IsShown() and focus.TargetFrameContainer:GetAlpha() == 0, "focus: ours shown, the game's see-through")
Check(near and near:IsShown() and tot.FrameTexture:GetAlpha() == 0 and near.healthText == nil and near.name:GetText() == "targettarget",
	"target of target: ours shown, its name, no numbers")
local _, _, nearest = Honor.State("tot")
Check(nearest.listens == "target" and nearest.looks ~= nil, "target of target: hears its target's events, looks at its health while shown")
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
local small = Honor.State("partypet")
Check(small and small:IsShown() and small.power == nil and not small.name:IsShown() and member.PetFrame.Texture:GetAlpha() == 0,
	"a party pet: ours shown, one bar, no name")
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

-- Every class's: your own frame only, over the game's; from and to Honor; its values, its events, and all of it back.
for _, class in ipairs({
	{ "warrior", "Warrior", ns.ThemesTwoWarrior, "WarriorFrameSmall", "WarriorFrameSmall", "WarriorFrameTiny", "WarriorHoles", "ClassHealthFill", "ClassPowerFill" },
	{ "warlock", "Warlock", ns.ThemesTwoWarlock, "WarlockFrameSmall", "WarlockFrameSmall", "WarlockFrameTiny", "WarlockHoles" },
	{ "druid", "Druid", ns.ThemesTwoDruid, "DruidFrameSmall", "DruidFrameSmall", "DruidFrameTiny", "DruidHoles" },
	{ "paladin", "Paladin", ns.ThemesTwoPaladin, "PaladinFrameSmall", "PaladinFrameSmall", "PaladinFrameTiny", "PaladinHoles" },
	{ "mage", "Mage", ns.ThemesTwoMage, "MageFrameSmall", "MageFrameSmall", "MageFrameTiny", "MageHoles" },
	{ "hunter", "Hunter", ns.ThemesTwoHunter, "HunterFrameSmall", "HunterFrameSmall", "HunterFrameTiny", "HunterHoles" },
	{ "shaman", "Shaman", ns.ThemesTwoShaman, "ShamanFrameSmall", "ShamanFrameSmall", "ShamanFrameTiny", "ShamanHoles" },
	{ "rogue", "Rogue", ns.ThemesTwoRogue, "RogueFrameSmall", "RogueFrameSmall", "RogueFrameTiny", "RogueHoles" },
	{ "priest", "Priest", ns.ThemesTwoPriest, "PriestFrameSmall", "PriestFrameSmall", "PriestFrameTiny", "PriestHoles" },
	{ "evoker", "Evoker", ns.ThemesTwoEvoker, "EvokerFrameSmall", "EvokerFrameSmall", "EvokerFrameTiny", "EvokerHoles" },
	{ "monk", "Monk", ns.ThemesTwoMonk, "MonkFrameSmall", "MonkFrameSmall", "MonkFrameTiny", "MonkHoles" },
	{ "deathknight", "Death Knight", ns.ThemesTwoDeathKnight, "DeathKnightFrameSmall", "DeathKnightFrameSmall", "DeathKnightFrameTiny", "DeathKnightHoles" },
	{ "demonhunter", "Demon Hunter", ns.ThemesTwoDemonHunter, "DemonHunterFrameSmall", "DemonHunterFrameSmall", "DemonHunterFrameTiny", "DemonHunterHoles" },
}) do
	local key, title, Theme = class[1], class[2], class[3]
	local function Wear(key)
		CinematicDB.devThemesTwo.theme = key
		return ns.ApplyThemesTwo()
	end
	local worn = Wear(key)
	local blade, wearing, record = Theme.State()
	Check(worn and wearing and blade:IsShown() and holder:GetAlpha() == 0 and main:GetAlpha() == 0 and not panel.shown,
		title .. " on: ours shown, the game's see-through, no crest panel")
	local small = ns.ThemesTwoTargets.State("pet")
	Check(target.TargetFrameContainer:GetAlpha() == 1 and insets == nil, title .. " on: target and the click area are the game's")
	Check(small and small:IsShown() and small.look.key == key and _G.PetPortrait:GetAlpha() == 0, title .. " on: the pet frame wears it, the game's see-through")
	Check(blade.healthText:GetText() == "82 / 100" and blade.powerText:GetText() == "40 / 100" and blade.name:GetText() ~= nil,
		title .. ": name and numbers")
	Check(blade.health.ground ~= nil and blade.health:GetParent() == blade and blade.health:GetFrameLevel() == blade:GetFrameLevel(),
		title .. ": its bars are on its own level, under the art's layer")
	-- (Its name in the panel's middle; a long one smaller, down to 8.5, and a short one back at 10. A stand-in's letter: half its size.)
	local letters = 10
	-- (Its font by ns.SetTextFont, every alphabet kept; SetFont alone shows a Russian, Korean or Chinese name as boxes.)
	local SetTextFont, raw = ns.SetTextFont, false
	function ns.SetTextFont(text, _, size) text.size = size end
	function blade.name:SetFont() raw = true end
	function blade.name:GetUnboundedStringWidth() return letters * (self.size or 10) / 2 end
	local room, sizes = blade.look.name[3], {}
	for i, wide in ipairs({ room - 1, room * 10 / 9.4, room * 2, room - 1 }) do
		letters = wide / 5
		Theme.FitName(blade)
		sizes[i] = blade.nameSize
	end
	ns.SetTextFont = SetTextFont
	Check(not raw, title .. ": its name is never sized with SetFont")
	Check(table.concat(sizes, " ") == "10 9 8.5 10", title .. ": a long name gets smaller, a short one doesn't (" .. table.concat(sizes, " ") .. ")")
	-- (Only the Warrior, the Death Knight, the Rogue and the Hunter have something that moves: its files are there at every size, and it goes with the picture's size.)
	-- (The other nine play make_class_moves.py's pieces.)
	local pieces = blade.look.moves and blade.look.moves.pieces
	local moves = true
	Check((pieces ~= nil) == not (key == "warrior" or key == "deathknight" or key == "rogue" or key == "hunter"), title .. ": moves its own way")
	for _, one in ipairs(pieces or {}) do
		local wrong
		for i = 3, #one do
			local round = one[i]
			local x, y, turned, gx, gy, last = 0, 0, 0, 1, 1, one.alpha or 1
			for j = 3, #round do
				local step = round[j]
				if step[2] < 0 or step[2] + step[3] > round[1] + 0.012 then wrong = "a step runs over its round's end" end
				if step[1] == "move" then x, y = x + step[4], y + step[5] end
				if step[1] == "turn" then turned = turned + step[4] end
				if step[1] == "grow" then gx, gy = gx * step[4], gy * step[5] end
				if step[1] == "fade" then
					if math.abs(step[4] - last) > 0.35 and not (step[3] <= 1 or one.alpha == 0 or one.alpha == 1) then wrong = "its light jumps" end
					last = step[5]
				end
			end
			if math.abs(last - (one.alpha or 1)) > 0.002 and one.alpha ~= nil and round[3][1] == "fade" and round[2] == 0 then wrong = "its light ends elsewhere" end
			-- (Unseen as its round ends: it may start again from its place. Seen: it must be back there.)
			if last > 0.01 and (math.abs(x) > 0.03 or math.abs(y) > 0.03 or math.abs(turned) % 360 > 0.03 or math.abs(gx - 1) > 0.005 or math.abs(gy - 1) > 0.005) then wrong = "it jumps as its round starts again" end
			if round[2] < 0 or round[2] >= round[1] then wrong = "it starts outside its round" end
		end
		if one.mask then
			local tga = io.open("Textures/" .. one.mask .. ".tga", "rb")
			if tga then tga:close() else wrong = "no mask file" end
		end
		if wrong then Check(false, title .. ": " .. one[1] .. ": " .. wrong) end
	end
	Check((blade.flames ~= nil) == moves, title .. (moves and ": something moves" or ": nothing moves"))
	-- (With what the flames let go, inside the flame's own round.)
	local drifting = {}
	for _, bit in ipairs(blade.look.moves and blade.look.moves.bits or {}) do drifting[#drifting + 1] = bit end
	for _, one in ipairs(blade.look.moves and blade.look.moves.flames or {}) do
		if not (one[3] or blade.look.moves.loop) or (one[5] and one[5][8] > one[3]) then Check(false, title .. ": a flame has no round, or its drop outlasts it") end
		drifting[#drifting + 1] = one[5]
		-- (A swing fills its round and ends where it began, or it jumps as the round starts again.)
		if one.swing then
			local seconds, turned = 0, 0
			for _, step in ipairs(one.swing) do seconds, turned = seconds + step[1], turned + step[2] end
			Check(math.abs(seconds - one[3]) < 0.001 and math.abs(turned) < 0.001, title .. ": " .. one[1] .. " swings back to where it began")
		end
	end
	Check(not moves or #blade.bits == #drifting, title .. ": every bit is made")
	for i, bit in ipairs(drifting) do
		local tga = io.open("Textures/" .. bit[1] .. ".tga", "rb")
		if tga then tga:close() end
		-- (Its round holds its life, and it starts inside it.)
		local life = bit[1]:find("Spark") and 1.3 or bit[1]:find("Flake") and 2.2 or bit[1]:find("Drop") and 0.75 or 3.4
		if not (tga and bit[8] >= life and bit[9] < bit[8]) then Check(false, title .. ": bit " .. i .. " has no file or no room in its round") end
	end
	for at, flame in ipairs(blade.flames or {}) do
		local suffixes = {}
		for i, picture in ipairs(blade.look.pictures) do
			local tga = io.open("Textures/" .. flame.file .. picture[3] .. ".tga", "rb")
			suffixes[i] = tga and picture[2] == blade.look.holes:gsub("Holes$", "Frame") .. picture[3] and picture[3] or "missing"
			if tga then tga:close() end
		end
		Check(table.concat(suffixes, ",") == (#suffixes == 3 and ",Small,Tiny" or "Small,Tiny"), title .. ": " .. flame.file .. " in the frame's sizes") -- (the largest is out once a class is packed: Media/pack_textures.py)
		local box, art = pieces and pieces[at][2] or blade.look.moves.flames[at][2], blade.look.art
		-- (The nine's halos, leaf, fire and glints reach out of it: 16 points over its top and 3 past its left at most.)
		Check(box[1] > art[1] - (pieces and 3 or 0) and box[2] > art[2] - (pieces and 16 or 3) and box[1] + box[3] < art[1] + art[3], title .. ": " .. flame.file .. " lies inside the picture")
	end
	local value
	blade.power.SetValue = function(_, now) value = now end
	record.events:GetScript("OnEvent")(record.events, "UNIT_POWER_FREQUENT", "party1")
	Check(value == nil, title .. ": another's power changes nothing")
	record.events:GetScript("OnEvent")(record.events, "UNIT_POWER_FREQUENT", "player")
	Check(value == 40, title .. ": yours goes in the bar")
	Wear("honor")
	Check(not blade:IsShown() and mine:IsShown() and holder:GetAlpha() == 0 and next(record.events._events) == nil,
		title .. " to Honor: one off, the other on, the game's still see-through, its events let go")
	Wear(key)
	Check(blade:IsShown() and not mine:IsShown() and holder:GetAlpha() == 0 and target.TargetFrameContainer:GetAlpha() == 1 and Theme.State() == blade,
		"Honor to " .. title .. ": and back, nothing made twice")
	Wear("glade")
	Check(ns.ThemesTwoTargets.State("pet") == nil and not small:IsShown() and _G.PetPortrait:GetAlpha() == 1, title .. " off: the pet frame is the game's again")
	Check(not blade:IsShown() and holder:GetAlpha() == 1 and panel.shown, title .. " to a crest: the game's frame back under it")
	-- (The other class's: one off, the other on, and the picture for its size on screen.)
	local other = key == "warrior" and "warlock" or "warrior"
	Wear(key)
	Wear(other)
	Check(not blade:IsShown() and holder:GetAlpha() == 0 and next(record.events._events) == nil, title .. " to " .. other .. ": one off, the game's still see-through")
	local Dots, picked, dots = Honor.Dots, {}, nil
	Honor.Dots = function() return dots end
	for _, now in ipairs({ 1, 2, 3 }) do
		dots = now
		Wear(nil)
		Wear(key)
		picked[now] = blade.picture
	end
	Honor.Dots = Dots
	Check(picked[1] == class[6] and picked[2] == class[5] and picked[3] == class[4],
		("%s: its picture by its size on screen, %s, %s, %s"):format(title, picked[1], picked[2], picked[3]))
	Wear(nil)
	Check(not blade:IsShown() and holder:GetAlpha() == 1 and main:GetAlpha() == 1, title .. " off: the game's frame back")
	-- (A release must carry its pictures.)
	local file = io.open(".pkgmeta", "rb")
	local left = file:read("*a")
	file:close()
	for _, name in ipairs({ select(4, unpack(class)) }) do
		local art = io.open("Textures/" .. name .. ".tga", "rb")
		Check(art ~= nil and not left:find("Textures/" .. name .. ".tga", 1, true), name .. ": there, and in a release")
		if art then art:close() end
	end
end

-- Action bar 1: hung on the first button's holder (never the bar, which measures all it holds), the game's parts back after.
local strip = CreateFrame("Frame", nil, UIParent)
strip:SetSize(562, 45)
Part(strip, "BorderArt")
Part(strip, "EndCaps")
strip.EndCaps.LeftEndCap = false -- (no griffins: the kits, below, have a bar of their own)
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

-- The panels: the game's own art gray and tinted, and its own colors back. A live theme's or another look's: left alone.
local Panels = ns.ThemesTwoPanels
local function Paint(at, key, red)
	local tex = { gray = false, color = { red or 1, 1, 1, 0.7 }, sets = 0 }
	function tex:SetDesaturated(on) self.gray, self.sets = on, self.sets + 1 end
	function tex:IsDesaturated() return self.gray end
	function tex:SetVertexColor(...) self.color = { ... } end
	function tex:GetVertexColor() return unpack(self.color) end
	function tex:GetObjectType() return "Texture" end
	if at then at[key] = tex end
	return tex
end
local Reachable = ns.Reachable
ns.Reachable = function() return true end
local ring = Paint(_G, "MinimapCompassTexture", 0.5)
local xp = CreateFrame("Frame", nil, UIParent)
local xpFrame, line = Paint(xp, "BarFrameTexture"), Paint()
local laid = {}
xp.HorizontalDividersPool = { EnumerateActive = function() return pairs(laid) end }
xp.VerticalDividersPool = false
xp.UpdateDividers = function() laid[{ GetRegions = function() return line end }] = true end
_G.MainStatusTrackingBarContainer = xp
local second2 = CreateFrame("CheckButton", nil, UIParent)
local rim = Paint()
second2.GetNormalTexture = function() return rim end
_G.MultiBarBottomLeftButton1 = second2
Pick("honor")
Check(Panels.State() and ring.gray and ring.color[1] == Panels.STEEL[1] and ring.color[4] == 0.7, "panels: the minimap's ring in steel, its alpha kept")
Check(xpFrame.gray and rim.gray and rim.color[2] == Panels.RED[2], "panels: the XP bar's frame in steel, a button's on bar 2 red")
xp:UpdateDividers()
Check(line.gray, "panels: a line the game lays out later too")
local sets = ring.sets
Pick("honor")
Check(ring.sets == sets, "panels: on again changes nothing")
Pick(nil)
Check(not ring.gray and ring.color[1] == 0.5 and ring.color[4] == 0.7 and not rim.gray and not line.gray, "None: every panel has its own color back")
line.sets = 0
xp:UpdateDividers()
Check(line.sets == 0, "None: the hooks do nothing")
ns.StyleOn = function(key) return key == "abStyle" end
Pick("honor")
Check(ring.gray and not rim.gray, "panels, Action Bars Style on: its buttons left alone")
Pick(nil)
ns.StyleOn = StyleOn
local Ring = ns.ThemeRing
ns.ThemeRing = function() return { 1, 1, 1 } end
Pick("honor")
Check(not Panels.State() and not ring.gray, "panels with a live theme on: left alone")
Pick(nil)
ns.ThemeRing = Ring
-- The game test's own panels step, run through on stand-ins: a slip in it stopped a whole run (q55d1).
local function Slice(at)
	at.NineSlice = CreateFrame("Frame", nil, at)
	for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }) do
		Paint(at.NineSlice, key)
	end
	return at
end
local function Box(name) _G[name] = CreateFrame("Frame", nil, UIParent) return _G[name] end
Box("MinimapCluster").ZoneTextButton = CreateFrame("Button", nil, UIParent)
_G.MinimapCluster.Tracking, _G.MinimapCluster.DielFrame = false, false
Paint(_G.MinimapCluster.ZoneTextButton, "StateTexture")
for _, name in ipairs({ "MicroMenu", "BagsBar" }) do
	Paint(Box(name), "BorderArt")
	_G[name].GetChildren = function() end
	_G[name].HorizontalDividersPool, _G[name].VerticalDividersPool = false, false
end
Paint(Box("PlayerCastingBarFrame"), "Border")
Paint(_G.PlayerCastingBarFrame, "TextBorder")
Box("ObjectiveTrackerFrame").Header = CreateFrame("Frame", nil, UIParent)
Paint(_G.ObjectiveTrackerFrame.Header, "Background")
for _, name in ipairs({ "GameTooltip", "CharacterFrame", "ContainerFrame1", "ContainerFrameCombinedBags" }) do Slice(Box(name)):Hide() end
local bag, slot = _G.ContainerFrameCombinedBags, Paint()
bag.EnumerateItems = function() return ipairs({ { GetNormalTexture = function() return slot end } }) end
_G.ContainerFrame1.EnumerateItems = bag.EnumerateItems
_G.ContainerFrame1.MoneyFrame, bag.MoneyFrame = false, false
local soon = {}
local After = C_Timer.After
C_Timer.After = function(_, fn) soon[#soon + 1] = fn end
local function Open(frame)
	frame:Show()
	local shown = frame:GetScript("OnShow")
	if shown then shown(frame) end
end
OpenAllBags, CloseAllBags = function() Open(bag) end, function() bag:Hide() end
local tests
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.TestKit.PutBack, i)
	if name == "defs" then tests = value end
end
local step
for _, one in ipairs(tests.themestwo.steps) do if one.key == "panels" then step = one end end
local bad, passed, shots = {}, 0, 0
local run = { Keep = function() end, Log = function() end, Shot = function() shots = shots + 1 end }
function run.Sleep()
	local now = soon
	soon = {}
	for _, fn in ipairs(now) do fn() end
end
function run.Verdict(_, good, text) if good then passed = passed + 1 else bad[#bad + 1] = text end end
function run.Fail(_, text) bad[#bad + 1] = text end
function run.WaitFor() end
function run.Proven() return false end
function run.Skip(_, text) bad[#bad + 1] = "skipped: " .. text end
local ran, slip = pcall(step.run, run)
Check(ran and #bad == 0 and passed == 5 and shots == 5, ("the game test's panels step runs to its end: %d good, %d shots %s %s"):format(passed, shots,
	table.concat(bad, "; "), ran and "" or tostring(slip)))
Check(not slot.gray, "and None gives a bag slot its color back")
-- A player as your target and focus: their class's frame, flipped; a creature, a secret class and None: the game's.
do
	local Targets, GUID, Class, Secret = ns.ThemesTwoTargets, UnitGUID, UnitClass, issecretvalue
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		return ns.ApplyThemesTwo()
	end
	local function Now() -- (as the game: another target)
		for _, key in ipairs({ "target", "focus" }) do
			local _, _, o = Targets.State(key)
			o.events:GetScript("OnEvent")(o.events, key == "target" and "PLAYER_TARGET_CHANGED" or "PLAYER_FOCUS_CHANGED")
		end
	end
	UnitPlayerControlled = function() return world.driven or world.player or false end
	local function Its() return target.TargetFrameContainer:GetAlpha() == 1 and focus.TargetFrameContainer:GetAlpha() == 1 and not Targets.State("target") end
	Wear("mage")
	UnitGUID = function() return "Creature-0-1" end
	local high = world.level
	world.level = 12
	-- (A creature: its rank's frame, its side's strip, the skull; what the game won't tell keeps the game's.)
	local Is, Rank, Level = UnitIsPlayer, UnitClassification, UnitLevel
	for rank, want in pairs({ rare = "rare", rareelite = "rareelite", elite = "elite", worldboss = "elite" }) do
		world.rank = rank
		Now()
		local f, _, o = Targets.State("target")
		Check(ns.UnitAuraEdgeLift(target, false) == nil, rank .. ": its buffs where the game has them")
		Check(f and f:IsShown() and o.look.creature and o.look.key == want and target.TargetFrameContainer:GetAlpha() == 0, rank .. " targeted: the " .. want .. " frame, the game's see-through")
		Check(f.skull:IsShown() == (rank == "worldboss") and f.level:IsShown() ~= f.skull:IsShown(), ("%s: the skull for a boss only, or its level (%s, %s)"):format(rank, tostring(f.skull:IsShown()), tostring(f.level:IsShown())))
		for _, name in ipairs({ f.look.holes, f.look.pictures[1][2], f.look.pictures[2][2], "CreatureStrip" }) do
			local tga = io.open("Textures/" .. name .. ".tga", "rb")
			Check(tga ~= nil, rank .. ": " .. name .. " is there")
			if tga then tga:close() end
		end
	end
	-- (A normal one: the look you picked, its side in its name's color; a player of that class right after it has none of that left.)
	local color
	world.reaction, world.tapped = 2, false
	for _, rank in ipairs({ "normal", "trivial", "minus" }) do
		world.rank = rank
		Now()
		local f, _, o = Targets.State("target")
		Check(f and f:IsShown() and o.look.key == "mage" and not o.look.creature and not f.strip and f.side == "foe" and target.TargetFrameContainer:GetAlpha() == 0, ("%s targeted: your look, the game's see-through (%s, %s, %s, %s, %s)"):format(rank, tostring(f and f:IsShown()), tostring(o.look and o.look.key), type(f and f.strip), tostring(f and f.side), tostring(target.TargetFrameContainer:GetAlpha())))
	end
	world.rank = "normal"
	local names, colors, tints, tint = {}, 0, {}, nil
	Targets.State("target").panel.SetVertexColor = function(_, red, green, blue) tint = ("%.2f %.2f %.2f"):format(red, green, blue) end
	Targets.State("target").name.SetTextColor = function(_, red, green, blue) color = ("%.2f %.2f %.2f"):format(red, green, blue) end
	for _, want in ipairs({ { 2, false, "foe" }, { 4, false, "neutral" }, { 5, false, "friend" }, { 2, true, "taken" } }) do
		world.reaction, world.tapped = want[1], want[2]
		Now()
		local f = Targets.State("target")
		if not names[color] then names[color], colors = true, colors + 1 end
		Check(f.side == want[3] and f.panel and f.panel:IsShown() and not (f.shade and f.shade:IsShown()), "a normal creature, " .. want[3] .. ": its name panel says it, no dark over it")
		Check(color == "1.00 0.97 0.91", want[3] .. ": the name white on it")
		tints[tint or "none"] = true
	end
	local said = 0
	for _ in pairs(tints) do said = said + 1 end
	Check(said == 4 and colors == 1, ("four sides, four colors of panel, one of name (%d, %d)"):format(said, colors))
	do -- (what it costs: the same side again makes nothing new)
		local f, made = Targets.State("target"), 0
		local Make = f.CreateTexture
		f.CreateTexture = function(...) made = made + 1 return Make(...) end
		for _ = 1, 5 do Now() end
		f.CreateTexture = Make
		Check(made == 0, "a creature looked at again: no new picture")
	end
	for _, key in ipairs({ "warrior", "warlock", "druid", "paladin", "mage", "hunter", "shaman", "rogue", "priest", "evoker", "monk", "deathknight", "demonhunter" }) do
		Wear(key)
		Now()
		local f = Targets.State("target")
		local box, art = f.look.panel, f.look.art
		Check(box and f.panel and f.panel:IsShown() and box[1] > art[1] and box[2] > art[2] and box[1] + box[3] < f.look.faceAt[1] and box[2] + box[4] < f.look.health[2] + 1,
			key .. ": its own panel, over its health bar and left of the face")
		Check(box and f.look.name[2] > box[2] and f.look.name[2] < box[2] + box[4], key .. ": the name on it")
		for _, look in ipairs({ "", "SD" }) do
			local tga = io.open("Textures/" .. f.look.panelFile .. look .. ".tga", "rb")
			Check(tga ~= nil, key .. ": " .. f.look.panelFile .. look .. " is there")
			if tga then tga:close() end
		end
	end
	Wear("mage")
	world.player, world.reaction, world.tapped = false, 2, false
	Now()
	do -- (dark right to the ends of a long name, an enemy player's: qa206's Gordunni Battlemaster)
		local Kept, Attack = UnitClass, UnitCanAttack
		UnitClass, UnitCanAttack, world.player = function() return "Mage", "MAGE", 8 end, function() return true end, true
		local f = Targets.State("target")
		local was, Make, wide, high = f.shade, f.CreateTexture, nil, nil
		f.shade = nil -- (made again, its size caught: the stand-in's textures keep none)
		f.CreateTexture = function(...)
			local made = Make(...)
			made.SetSize = function(_, w, h) wide, high = w, h end
			return made
		end
		Now()
		Check(f.shade and wide and wide >= f.look.name[3] and high <= 14, ("the dark is as wide as the name's room, no higher than its panel (%s x %s, room %s)"):format(tostring(wide), tostring(high), tostring(f.look.name[3])))
		f.shade, f.CreateTexture = was or f.shade, Make
		UnitClass, UnitCanAttack, world.player = Kept, Attack, false
		Now()
	end
	world.reaction, world.tapped = 2, false
	local worn = Targets.State("target")
	Wear("druid")
	local _, _, changed = Targets.State("target")
	Check(changed.look.key == "druid" and not worn:IsShown() and changed.f:IsShown(), "another look picked with a creature targeted: its frame changes at once")
	Wear("mage")
	local Kept = UnitClass
	UnitClass = function() return "Mage", "MAGE", 8 end
	world.player = true
	local Attack = UnitCanAttack
	UnitCanAttack = function() return true end
	Now()
	Check(worn.shade:IsShown() and not worn.panel:IsShown(), "an enemy player: the dark behind the red name, the panel as painted")
	UnitCanAttack = function() return false end
	Now()
	Check(not worn.shade:IsShown() and not worn.panel:IsShown(), "a friend: gold, no dark behind it, the panel as painted")
	UnitCanAttack = Attack
	Now()
	Check(Targets.State("target") == worn and worn.side == nil and (color == "1.00 0.87 0.45" or UnitCanAttack("player", "target")), "a mage after it, in the same frame: no side")
	world.player, UnitClass = false, Kept
	world.rank = "elite"
	for _, want in ipairs({ { 2, false, "foe" }, { 4, false, "neutral" }, { 5, false, "friend" }, { 2, true, "taken" }, { 2, true, "foe", true } }) do
		world.reaction, world.tapped, world.driven = want[1], want[2], want[4]
		Now()
		Check(Targets.State("target").side == want[3], ("reaction %d%s%s: its strip says %s"):format(want[1], want[2] and ", tapped" or "", want[4] and ", a player's pet" or "", want[3]))
	end
	world.reaction, world.tapped, world.driven = 2, false, nil
	UnitLevel = function() return -1 end
	Now()
	Check(Targets.State("target").skull:IsShown(), "an elite too high to tell: the skull, as the game")
	UnitLevel = Level
	local Shut = issecretvalue
	issecretvalue = function(value) return value == "elite" end
	Now()
	Check(Its(), "a rank kept secret: the game's")
	UnitGUID = function() return "secret" end
	issecretvalue = function(value) return value == "secret" end
	Now()
	Check(Targets.State("target") ~= nil, "a secret GUID, nobody driving it: a creature")
	world.driven = true
	Now()
	Check(Its(), "a secret GUID, a player driving it: the game's")
	world.driven = nil
	UnitIsPlayer = function() return "secret" end
	Now()
	Check(Its(), "won't say if it's a player: the game's")
	issecretvalue, UnitGUID, UnitIsPlayer, UnitClassification, world.rank = Shut, function() return "Creature-0-1" end, Is, Rank, "normal"
	world.level = high
	Now()
	local creature = Targets.State("target")
	Check(creature.powerText:GetText() == "40 / 100", "a creature with power: its numbers, as the game's setting has them")
	local Most = UnitPowerMax
	UnitPowerMax = function() return 0 end
	Now()
	Check((creature.powerText:GetText() or "") == "", "a creature with no power: no 0 / 0, as the game")
	-- (The same with its most kept secret, as in the game: q10c8 still showed 0 / 0.)
	local Hides, Strings = issecretvalue, C_StringUtil
	C_StringUtil = {
		TruncateWhenZero = function(number) return number == 0 and "" or tostring(number) end,
		WrapString = function(text, before, after) return text == "" and "" or (before or "") .. text .. (after or "") end,
	}
	issecretvalue = function(value) return value == 0 or value == 77 end
	UnitPowerMax = function() return 0 end
	Now()
	Check((creature.powerText:GetText() or "") == "", "its most power secret and 0: nothing written")
	UnitPowerMax = function() return 77 end
	Now()
	Check(creature.powerText:GetText() == UnitPower("target") .. " / 77", "secret and not 0: its numbers")
	issecretvalue, C_StringUtil = Hides, Strings
	UnitPowerMax = Most
	Now()
	world.player = true
	for _, key in ipairs({ "warrior", "warlock", "druid", "paladin", "mage", "hunter", "shaman", "rogue", "priest", "evoker", "monk", "deathknight", "demonhunter" }) do
		UnitClass = function() return key, key:upper(), 1 end
		Now()
		local f, _, o = Targets.State("target")
		Check(f and f:IsShown() and o.look.key == key and Targets.State("focus") ~= f and target.TargetFrameContainer:GetAlpha() == 0, key .. " targeted: its frame, the game's see-through")
		-- (Plain: inside the game's own box but for the ring and the level's plate, nothing hanging off it.)
		local art = f.look.art
		Check(art[1] > -8 and art[1] + art[3] < 232 and art[2] > 0 and art[2] + art[4] < 100 and f.look.moves == nil and f.flames == nil, key .. ": plain, still, inside the game's frame")
		-- (Its buffs flush against it: its edges told, the lift up to them, the bars from one line.)
		local edge, bars = f.look.auras, f.look.power
		Check(edge and edge[1] > bars[2] + bars[4] and edge[1] < 72 and edge[2] < f.look.name[2] - 5
			and math.abs((ns.UnitAuraEdgeLift(target, false) or 0) - (75 - edge[1])) < 0.6, key .. ": its buffs up to its lower edge")
		Check(f.look.health[1] == bars[1], key .. ": health and power start on one line")
		local inside = true
		for _, box in ipairs({ f.look.health, f.look.power }) do inside = inside and box[1] > art[1] and box[1] + box[3] < 178 end
		Check(inside and f.look.name[1] < 100 and f.look.level[1] > 190, key .. ": bars and name left of the face, the level right")
		for _, name in ipairs({ f.look.holes, f.look.pictures[1][2], f.look.pictures[2][2] }) do
			local tga = io.open("Textures/" .. name .. ".tga", "rb")
			Check(tga ~= nil, key .. ": " .. name .. " is there")
			if tga then tga:close() end
		end
	end
	local before = Targets.State("target")
	UnitClass = function() return "x", "WARRIOR", 1 end
	Now()
	Check(Targets.State("target") ~= before and not before:IsShown(), "another class: the one before goes")
	UnitClass = function() return "x", "DEMONHUNTER", 1 end
	Now()
	Check(Targets.State("target") == before, "and back: the same frame, nothing made twice")
	world.player = false
	UnitGUID = function() return "Player-1-0000" end
	Now()
	Check(Targets.State("target") == before, "a friend you buffed (UnitIsPlayer says no): still a player")
	UnitGUID = GUID
	Now()
	Check(Targets.State("target") == creature and creature:IsShown() and not before:IsShown(), "a creature after a player: its own again, the same frame")
	-- (In your look here: flush against that. On a dragon's frame, below: where the game has them.)
	local lift = ns.UnitAuraEdgeLift(target, false)
	Check((creature.look.creature and lift == nil) or (creature.look.auras and math.abs(lift - (75 - creature.look.auras[1])) < 0.6), "a creature after a player: its buffs by its own frame")
	world.player = true
	issecretvalue = function(value) return value == "DEMONHUNTER" end
	Now()
	Check(Its(), "a class kept secret: the game's")
	issecretvalue = Secret
	Now()
	Wear("honor")
	Check(not before:IsShown() and target.TargetFrameContainer:GetAlpha() == 0 and select(2, Targets.State("target")) == false, "to Honor: its own on the target, ours off")
	Wear("mage")
	Check(before:IsShown(), "and back to a class: ours")
	Wear("glade")
	Check(Its() and not before:IsShown(), "to a crest: the game's")
	Check(ns.UnitAuraEdgeLift(target, false) == nil and ns.UnitAuraEdgeLift(focus, false) == nil, "and the buffs back in the game's place, focus too")
	local _, _, o = Targets.State("target")
	Check(next(o.events._events) == nil, "and it listens to nothing")
	world.player, UnitClass = false, Class
end

-- The small ones: a target's target, a party member and its pet; raid-style, a secret class and None: the game's.
do
	local Targets, Class, GUID, Secret = ns.ThemesTwoTargets, UnitClass, UnitGUID, issecretvalue
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		return ns.ApplyThemesTwo()
	end
	world.player = true
	UnitClass = function() return "x", "SHAMAN" end
	UnitGUID = function() return "Player-1-1" end
	raid = true
	Wear("mage")
	Check(Targets.State(member) == nil and member.Portrait:GetAlpha() == 1, "raid-style party frames: left alone")
	Wear("glade")
	raid = false
	Wear("mage")
	local f, _, o = Targets.State(member)
	Check(f and f:IsShown() and f.look.key == "shaman" and member.Portrait:GetAlpha() == 0 and f.healthText:GetText() ~= nil, "a party member: its own class, the game's see-through")
	local dog = Targets.State(member.PetFrame)
	Check(dog and dog.look.creature and not dog.name:IsShown() and dog.healthText == nil and member.PetFrame.Portrait:GetAlpha() == 0, "its pet: plain, no name, no numbers")
	local his = Targets.State("tot")
	Check(his and his.look.key == "shaman" and his.healthText == nil and tot.Portrait:GetAlpha() == 0, "a target's target: its own class, no numbers")
	do -- (a creature there: your look with no class's emblem, the player's own after it; the user, 2026-12-31: a Firemane Scout with a Druid's)
		local _, _, his = Targets.State("tot")
		local was, rank, mine, Guid = world.player, world.rank, Targets.State("pet").look.key, UnitGUID
		UnitGUID = function() return "Creature-0-1" end
		local function Again() his.events:GetScript("OnEvent")(his.events, "PLAYER_TARGET_CHANGED") return Targets.State("tot") end
		for _, one in ipairs({ "normal", "minus", "elite" }) do
			world.player, world.rank = false, one
			local f = Again()
			Check(f and f:IsShown() and f.side ~= nil and f.look.key == mine and f.look.pictures[1][2]:find("LittleBare$") ~= nil and f.look.holes == f.look.pictures[1][2] .. "Holes",
				("a target's target, a creature (%s): %s, no class's emblem"):format(one, tostring(f and f.look.pictures[1][2])))
		end
		do -- (its name strip in its side's color, the name white on it, as on the big one)
			local f, side, tint, words = Targets.State("tot"), world.reaction, nil, nil
			f.panel.SetVertexColor = function(_, red, green, blue) tint = ("%.2f %.2f %.2f"):format(red, green, blue) end
			f.name.SetTextColor = function(_, red, green, blue) words = ("%.2f %.2f %.2f"):format(red, green, blue) end
			for _, one in ipairs({ { 2, "foe", "1.00 0.14 0.09" }, { 4, "neutral", "0.87 0.63 0.07" }, { 5, "friend", "0.19 0.68 0.14" } }) do
				world.reaction = one[1]
				Again()
				Check(f.side == one[2] and f.panel:IsShown() and tint == one[3] and words == "1.00 0.97 0.91" and not (f.shade and f.shade:IsShown()),
					("a target's target, %s: its name strip says it (%s), the name white"):format(one[2], tostring(tint)))
			end
			world.reaction, f.panel.SetVertexColor, f.name.SetTextColor = side, nil, nil
		end
		Check(not Targets.State("pet").look.panel, "your pet's: no colored strip")
		Check(not Targets.State("pet").look.pictures[1][2]:find("Bare"), "your pet: your look's emblem stays")
		world.player, world.rank, UnitGUID = was, rank, Guid
		Check(Again().look.pictures[1][2] == "ShamanLittle" and not Targets.State("tot").panel, "a player there after it: their class's, with its emblem")
	end
	for _, class in ipairs({ "Warrior", "Warlock", "Druid", "Paladin", "Mage", "Hunter", "Shaman", "Rogue", "Priest", "Evoker", "Monk", "DeathKnight", "DemonHunter" }) do
		for _, one in ipairs({ "", "Tiny", "SD", "Holes", "Panel", "PanelSD" }) do
			local tga = io.open("Textures/" .. class .. "LittleBare" .. one .. ".tga", "rb")
			if not tga then Check(false, class .. "LittleBare" .. one .. " is missing") else tga:close() end
		end
	end
	Check(Targets.State("pet").look.key == "mage", "your pet: the look you picked")
	local count = 0
	f.health.SetValue = function() count = count + 1 end
	local OnEvent = o.events:GetScript("OnEvent")
	OnEvent(o.events, "UNIT_HEALTH", "partypet1")
	Check(count == 0, "a party member's pet hurt: its own bar isn't touched")
	OnEvent(o.events, "UNIT_HEALTH", "party1")
	Check(count == 1, "the member hurt: its bar is")
	f.health.SetValue = nil
	member.PartyMemberOverlay.RoleIcon:SetShown(true)
	OnEvent(o.events, "PLAYER_ROLES_ASSIGNED")
	Check(f.room == 13, "a role icon: the name makes room")
	member.PartyMemberOverlay.RoleIcon:SetShown(false)
	OnEvent(o.events, "PLAYER_ROLES_ASSIGNED")
	Check(f.room == 0, "and takes it back")
	-- A heal on its way: its piece as much as the heal, against the same most; none again after it; nothing told apart when it's secret.
	do
		local heal, asked, put, most = 30, nil, nil, nil
		UnitGetIncomingHeals = function(unit) asked = unit return heal end
		f.coming.SetValue = function(_, value) put = value end
		f.coming.SetMinMaxValues = function(_, _, top) most = top end
		OnEvent(o.events, "UNIT_HEAL_PREDICTION", "partypet1")
		Check(put == nil, "a heal on its pet: not on its bar")
		OnEvent(o.events, "UNIT_HEAL_PREDICTION", "party1")
		Check(put == 30 and most == 100 and asked == "party1", "a heal on the member: its preview")
		heal = nil
		OnEvent(o.events, "UNIT_HEAL_PREDICTION", "party1")
		Check(put == 0, "none on the way: gone")
		local you = ns.ThemesTwoMage.State()
		local own = select(3, ns.ThemesTwoMage.State())
		heal = 12
		you.coming.SetValue = function(_, value) put = value end
		own.events:GetScript("OnEvent")(own.events, "UNIT_HEAL_PREDICTION", "player")
		Check(put == 12 and own.events._events.UNIT_HEAL_PREDICTION, "a heal on you: your preview")
		Check(his.coming == nil and dog.coming == nil, "a target's target and a party pet: none, as the game's")
		UnitGetIncomingHeals = nil
		f.coming.SetValue, f.coming.SetMinMaxValues, you.coming.SetValue = nil, nil, nil
		UnitGetIncomingHeals = function() end
	end
	world.online = false
	OnEvent(o.events, "UNIT_CONNECTION")
	local said
	f.health.SetStatusBarColor = function(_, red) said = red end
	OnEvent(o.events, "UNIT_CONNECTION")
	local gray = said
	world.online = true
	OnEvent(o.events, "UNIT_CONNECTION")
	Check(gray == 0.5 and said == 1, "offline: gray, and its own green after")
	Wear("druid")
	Check(Targets.State("pet").look.key == "druid" and Targets.State(member) == f, "another look: the pet changes, the party doesn't")
	issecretvalue, UnitClass = function(value) return value == "SHAMAN" end, function() return "x", "SHAMAN" end
	OnEvent(o.events, "UNIT_NAME_UPDATE")
	Check(Targets.State(member) == nil and not f:IsShown() and member.Portrait:GetAlpha() == 1, "a class kept secret: the game's")
	issecretvalue = Secret
	OnEvent(o.events, "UNIT_NAME_UPDATE")
	Check(Targets.State(member) == f, "told again: ours, the same frame")
	Wear("glade")
	Check(not f:IsShown() and not dog:IsShown() and not his:IsShown() and member.Portrait:GetAlpha() == 1 and tot.Portrait:GetAlpha() == 1 and next(o.events._events) == nil, "None: all the game's, nothing listens")
	raid, world.player, UnitClass, UnitGUID = true, false, Class, GUID
end

-- The game's two options, a class icon in place of a player's face (yours, everyone else's): on every frame of ours, at once, and back.
do
	local Targets, Class, GUID, Secret, Same, Face = ns.ThemesTwoTargets, UnitClass, UnitGUID, issecretvalue, UnitIsUnit, SetPortraitTexture
	local Human, Atlas = UnitIsHumanPlayer, GetClassAtlas
	local human, you = {}, {}
	frame.unit = "player" -- (the game's has it)
	UnitIsHumanPlayer = function(unit) return human[unit] or false end
	UnitIsUnit = function(a, b) return a == b or b == "player" and you[a] or false end
	GetClassAtlas = function(class) return "classicon-" .. class end
	UnitClass = function(unit) return "x", unit == "player" and "MAGE" or "SHAMAN" end
	UnitGUID = function() return "Player-1-1" end
	world.player, raid, world.level = true, false, 12
	local faces = {}
	SetPortraitTexture = function(face, unit) faces[face] = "face of " .. unit end
	local function Watch(f)
		f.face.SetAtlas = function(self, atlas) faces[self] = atlas end
		return f
	end
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		return ns.ApplyThemesTwo()
	end
	Wear("mage")
	local mine_, _, own_ = ns.ThemesTwoMage.State()
	Watch(mine_)
	local records = { { mine_, own_, "player" } }
	for _, one in ipairs({ { "target", "target" }, { "focus", "focus" }, { "tot", "targettarget" }, { "pet", "pet" }, { member, "party1" }, { member.PetFrame, "partypet1" } }) do
		local f, _, o = Targets.State(one[1])
		records[#records + 1] = { Watch(f), o, one[2] }
	end
	local function Set(name, value)
		cvars[name] = value
		for _, one in ipairs(records) do
			local events = one[2].events
			if events._events.CVAR_UPDATE then events:GetScript("OnEvent")(events, "CVAR_UPDATE", name) end
		end
	end
	local function Says()
		local out = {}
		for _, one in ipairs(records) do out[#out + 1] = (one[3] .. " " .. tostring(faces[one[1].face])) end
		return table.concat(out, ", ")
	end
	local plain = "player face of player, target face of target, focus face of focus, targettarget face of targettarget, pet face of pet, party1 face of party1, partypet1 face of partypet1"
	human = { player = true, target = true, targettarget = true, party1 = true } -- (the focus a creature)
	Set("ReplaceMyPlayerPortrait", "0")
	Set("ReplaceOtherPlayerPortraits", "0")
	Check(Says() == plain, "both options off: every face " .. Says())
	Set("ReplaceOtherPlayerPortraits", "1")
	Check(Says() == "player face of player, target classicon-SHAMAN, focus face of focus, targettarget classicon-SHAMAN, pet face of pet, party1 classicon-SHAMAN, partypet1 face of partypet1",
		"the other players' on: theirs at once; yours, creatures and pets keep their faces " .. Says())
	you.target = true
	Set("ReplaceOtherPlayerPortraits", "0")
	Set("ReplaceMyPlayerPortrait", "1")
	Check(faces[mine_.face] == "classicon-MAGE" and faces[records[2][1].face] == "classicon-SHAMAN" and faces[records[6][1].face] == "face of party1", "yours on: you, and you as the target; no one else " .. Says())
	for _, one in ipairs(records) do
		if one[2].events._events.UNIT_PORTRAIT_UPDATE then one[2].events:GetScript("OnEvent")(one[2].events, "UNIT_PORTRAIT_UPDATE", one[3]) end
	end
	Check(faces[mine_.face] == "classicon-MAGE" and faces[records[2][1].face] == "classicon-SHAMAN", "a new face drawn by the game: the icon stays")
	-- (Whether it's you kept secret: the icon only where both say so; never an error.)
	UnitIsUnit = function() return "hidden" end
	issecretvalue = function(value) return value == "hidden" end
	Set("ReplaceMyPlayerPortrait", "1")
	local one = faces[records[2][1].face]
	Set("ReplaceOtherPlayerPortraits", "1")
	Check(one == "face of target" and faces[records[2][1].face] == "classicon-SHAMAN", "who it is kept secret: the icon only with both on")
	issecretvalue = Secret
	UnitIsUnit = function(a, b) return a == b or b == "player" and you[a] or false end
	-- The Shoulder Cam's stand-in for your target frame (the real one, from ShoulderCam.lua).
	Wear("glade")
	human.player = true
	local GetTime_, Spot = GetTime, { "GetLeft", "GetTop" }
	for _, name in ipairs(Spot) do target[name] = function() return 100 end end
	local up = ns.ShoulderSelfTargetBeside(0)
	local stand = ns.ShoulderSelfTargetFrame()
	Check(up and stand and stand:IsShown() and Targets.State("self") == nil, "the Shoulder Cam's stand-in of you, no class look: left alone, nothing made")
	-- (Its parts' alpha, watched: the stand-in's own GetAlpha is always 1.)
	local parts, alphas = { stand.TargetFrameContainer, stand.healthbar, stand.manabar, stand.name, stand.TargetFrameContent.TargetFrameContentMain.ReputationColor,
		stand.TargetFrameContent.TargetFrameContentMain.LevelText, stand.TargetFrameContent.TargetFrameContentMain.LevelBackgroundCircle }, {}
	for _, part in pairs(parts) do
		alphas[part] = 1
		part.SetAlpha = function(self, alpha) alphas[self] = alpha end
	end
	local function All(want)
		for _, part in pairs(parts) do if alphas[part] ~= want then return false end end
		return true
	end
	Wear("druid")
	local f, _, o = Targets.State("self")
	Check(f and f:IsShown() and f.look.key == "mage", "a class look put on while it's up: your own class's target frame on it")
	Check(All(0), "its own look is see-through")
	Check(f.name:GetText() ~= nil and f.level:GetText() == tostring(UnitLevel("player")) and f.coming ~= nil and f.healthText:GetText() == "82 / 100", ("your name, level, numbers and a heal's preview (%s, %s, %s)"):format(tostring(f.name:GetText()), tostring(f.level:GetText()), tostring(f.healthText:GetText())))
	Watch(f)
	records = { { f, o, "player" } }
	Set("ReplaceMyPlayerPortrait", "0")
	Check(faces[f.face] == "face of player", "its face with the option off")
	Set("ReplaceMyPlayerPortrait", "1")
	Check(faces[f.face] == "classicon-MAGE", "its class icon with it on")
	local health
	f.health.SetValue = function(_, value) health = value end
	o.events:GetScript("OnEvent")(o.events, "UNIT_HEALTH", "player")
	Check(health == 82 and o.events._events.UNIT_HEALTH and o.events._events.UNIT_HEAL_PREDICTION, "you're hurt: its bar is")
	f.health.SetValue = nil
	stand.TargetFrameContent.TargetFrameContentMain.ReputationColor:SetVertexColor(0, 1, 0)
	Check(All(0), "its strip colored again: still see-through")
	ns.ShoulderSelfTargetBeside(nil)
	if o.host:GetScript("OnHide") then o.host:GetScript("OnHide")(o.host) end -- (the stand-in fires a child's by itself or not: harmless twice)
	Check(next(o.events._events) == nil, "put away: it listens to nothing")
	local count = made
	ns.ShoulderSelfTargetBeside(0)
	if o.host:GetScript("OnShow") then o.host:GetScript("OnShow")(o.host) end
	Check(Targets.State("self") == f and o.events._events.UNIT_HEALTH and made == count and All(0), "selected again: the same frame, listening again")
	Wear("glade")
	Check(not f:IsShown() and All(1) and next(o.events._events) == nil, "None: the stand-in as it was, nothing of ours listens")
	ns.ShoulderSelfTargetBeside(nil)
	ns.ShoulderSelfTargetBeside(0)
	if o.host:GetScript("OnShow") then o.host:GetScript("OnShow")(o.host) end
	Check(not f:IsShown() and All(1) and next(o.events._events) == nil, "and up again with None: still as it was")
	-- (The game test's step, start to end: places aren't here, so only an error or a missing shot counts.)
	do
		local Need, Snapshot, Theme, Write, Wait, Exists = run.NeedsOn, ns.StyleSnapshot, ns.ApplyStyleTheme, SetCVar, run.WaitFor, UnitExists
		ns.StyleSnapshot, ns.ApplyStyleTheme = function() return {} end, function() end
		run.Set, run.NeedsOn = function() end, function() end
		SetCVar = Set
		UnitExists = function(unit) return unit ~= "target" and Exists(unit) end
		run.WaitFor = function() ns.ShoulderSelfTargetBeside(0) end
		local step_
		for _, one_ in ipairs(tests.themestwo.steps) do if one_.key == "iconsself" then step_ = one_ end end
		bad, passed, shots = {}, 0, 0
		local fine, err = pcall(step_.run, run)
		Check(fine and shots == 10, ("the game test's iconsself step runs to its end: %d good, %d shots %s %s"):format(passed, shots, table.concat(bad, "; "), fine and "" or tostring(err)))
		run.Set, run.NeedsOn, run.WaitFor = nil, Need, Wait
		ns.StyleSnapshot, ns.ApplyStyleTheme, SetCVar, UnitExists = Snapshot, Theme, Write, Exists
		Wear("glade")
	end
	ns.ShoulderSelfTargetBeside(nil)
	for _, name in ipairs(Spot) do target[name] = nil end
	GetTime = GetTime_
	cvars.ReplaceMyPlayerPortrait, cvars.ReplaceOtherPlayerPortraits = nil, nil
	UnitClass, UnitGUID, issecretvalue, UnitIsUnit, SetPortraitTexture = Class, GUID, Secret, Same, Face
	UnitIsHumanPlayer, GetClassAtlas = Human, Atlas
	world.player, raid = false, true
end

-- The kits: the minimap's ring, the zone's panel, the cast bar's frame and bar 1's ends, over the game's own; left alone where another look has them.
do
	local function Global(name, value) _G[name] = value end -- (kept to the end of the file: the parts made on them stay)
	-- (A part with an alpha, a place and a size: the stand-in's own keep none of them.)
	local function Real(kind, point)
		local o = kind == "Frame" and CreateFrame("Frame", nil, UIParent) or {}
		local alpha, shown, w, h = 1, true, 0, 0
		o.at = point
		function o:GetAlpha() return alpha end
		function o:SetAlpha(a) alpha = a end
		function o:SetVertexColor() end
		function o:Show() shown = true end
		function o:Hide() shown = false end
		function o:SetShown(on) shown = on end
		function o:IsShown() return shown end
		function o:IsVisible() return shown end
		function o:SetSize(a, b) w, h = a, b end
		function o:GetWidth() return w end
		function o:GetHeight() return h end
		function o:GetNumPoints() return self.at and 1 or 0 end
		function o:GetPoint() if self.at then return unpack(self.at) end end
		function o:ClearAllPoints() self.at = nil end
		function o:SetPoint(...)
			local p = { ... }
			if type(p[2]) ~= "table" then p = { p[1], UIParent, p[1], p[2] or 0, p[3] or 0 } end
			self.at = p
		end
		function o:SetTexture(file) self.file = file end
		function o:GetTexture() return self.file end
		function o:SetTexCoord() end
		function o:SetColorTexture(...) self.color = { ... } end
		function o:SetAllPoints(on) self.over = on end
		function o:SetIgnoreParentAlpha() end
		function o:SetText() end
		for _, side in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do o[side] = function() return 0 end end
		function o:GetEffectiveScale() return self.scale or 1 end
		function o:SetScale(scale) self.scaled = scale end
		if kind == "Frame" then o.CreateTexture = function() made = made + 1 return Real("Texture") end end
		return o
	end
	local cluster, map, button = Real("Frame"), Real("Frame"), Real("Frame")
	button:SetPoint("TOP", 10, 0)
	button:SetSize(152, 23)
	cluster.ZoneTextButton, button.StateTexture, button.AddTexture = button, Real("Texture"), Real("Texture")
	cluster.Tracking = Real("Frame", { "RIGHT", button, "LEFT", 0, 0 })
	cluster.MinimapContainer = Real("Frame")
	cluster.MinimapContainer.PlayerCoords = Real("Frame", { "BOTTOM", map, "BOTTOM", 0, -18 })
	cluster.UpdateMinimapConfig = function() end
	cluster.IndicatorFrame = Real("Frame", { "TOPLEFT", button, "BOTTOMLEFT", 0, 0 })
	Global("AddonCompartmentFrame", Real("Frame", { "TOP", UIParent, "BOTTOM", 0, 1 }))
	cluster.SetHeaderUnderneath = function(_, under)
		button.at = under and { "BOTTOM", cluster, "BOTTOM", -1, 8 } or { "TOP", UIParent, "TOP", 10, 0 }
	end
	Global("MinimapCluster", cluster)
	Global("Minimap", map)
	Global("MinimapBackdrop", Real("Frame"))
	Global("MinimapCompassTexture", Real("Texture"))
	Global("MinimapCompassTextureUnderlay", Real("Texture"))
	Global("GameTimeFrame", Real("Frame", { "TOPLEFT", button, "TOPRIGHT", -4, 0 }))
	Global("MinimapZoneText", Real("Texture", { "LEFT", button, "LEFT", 8, -1 }))
	Global("TimeManagerClockButton", Real("Frame", { "RIGHT", button, "RIGHT", -3, -1 }))
	Global("GetMinimapShape", nil)
	local bar = Real("Frame")
	bar.Border, bar.TextBorder, bar.Text = Real("Texture"), Real("Texture"), Real("Texture", { "TOP", UIParent, "TOP", 0, -10 })
	bar.Background = Real("Texture")
	bar.look, bar.attachedToPlayerFrame, bar.classicStyleCastBar = "CLASSIC", false, false
	bar.SetLook = function(self, look) self.look = look end
	Global("PlayerCastingBarFrame", bar)
	local main, holder = Real("Frame"), Real("Frame")
	main.isHorizontal = true
	main.EndCaps = Real("Frame")
	main.EndCaps.LeftEndCap, main.EndCaps.RightEndCap = Real("Frame"), Real("Frame", { "LEFT", main, "RIGHT", -30, 5 })
	main.EndCaps.LeftEndCap.Texture, main.EndCaps.RightEndCap.Texture = Real("Texture"), Real("Texture")
	main.ActionBarPageNumber = Real("Frame", { "BOTTOMRIGHT", main, "BOTTOMLEFT", -4, 9 })
	main.EditModeSetScale, main.UpdateSystemSettingOrientation = function() end, function() end
	main.GetFrameLevel = function() return 1 end
	holder.GetParent = function() return main end
	Global("MainActionBar", main)
	Global("ActionButton1", { GetParent = function() return holder end })
	Global("BagsBar", false)
	local GetBool, LooksOther = GetCVarBool, ns.CastLookChanges
	local turns = false
	GetCVarBool = function(name) if name == "rotateMinimap" then return turns end return GetBool(name) end
	ns.CastLookChanges = function() return false end
	local Kit = ns.ThemesTwoKit
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		return ns.ApplyThemesTwo()
	end
	local function Later() -- (the game's own layout pass, then ours)
		local now = soon
		soon = {}
		for _, fn in ipairs(now) do fn() end
	end
	local movers = { button, cluster.Tracking, _G.GameTimeFrame, cluster.MinimapContainer.PlayerCoords, _G.MinimapZoneText, _G.TimeManagerClockButton, main.ActionBarPageNumber, bar.Text }
	local ghosts = { _G.MinimapCompassTexture, _G.MinimapCompassTextureUnderlay, button.StateTexture, bar.Border, bar.TextBorder, bar.Background, main.EndCaps.LeftEndCap.Texture, main.EndCaps.RightEndCap.Texture }
	local function Places()
		local out = {}
		for i, frame in ipairs(movers) do out[i] = ("%s %.2f %.2f"):format(frame.at[1], frame.at[4], frame.at[5]) end
		return table.concat(out, ", ")
	end
	local function Ghosts(alpha)
		for _, part in ipairs(ghosts) do if part:GetAlpha() ~= alpha then return false end end
		return true
	end
	local home, count = Places(), made
	Wear("glade")
	Check(made == count + 0 or select(2, Kit.State()).ring == nil, "a crest: no kit, nothing of it made")
	local InFight = InCombatLockdown
	InCombatLockdown = function() return true end
	Wear("mage")
	Check(select(2, Kit.State()).ring == nil and Places() == home, "picked in a fight: waits for its end")
	InCombatLockdown = InFight
	Wear("glade")
	-- A part the class can't wear as it goes on, or later: it follows as that changes, by the game's own calls alone
	-- (card 2026-12-31-class-kit-listens). Blocked first: nothing was worn, or heard, before.
	local own = false
	ns.CastLookChanges = function() return own end
	local BLOCK = {
		map = { "ring", function(on) turns = on end, function() cluster.UpdateMinimapConfig() end },
		cast = { "cast", function(on) bar.attachedToPlayerFrame = on end, function() bar:SetLook("CLASSIC") end },
		page = { "cast", function(on) own = on end, function() ns.RefreshPlateCastStyle() end },
		bar1 = { "ends", function(on) main.isHorizontal = not on end, function() main:UpdateSystemSettingOrientation() end },
	}
	States({
		name = "class-kit-listens",
		dims = { { "starts", { "blocked", "free" } }, { "by", { "map", "cast", "page", "bar1" } }, { "then", { "blocked", "free" } } },
		cell = function(c)
			local part, Set_, Tell = unpack(BLOCK[c.by])
			-- (The other parts too, so no other cell has one worn first; the cast bar by one way at a time.)
			for by, each in pairs(BLOCK) do each[2](c.starts == "blocked" and (by == c.by or each[1] ~= part)) end
			Wear("mage")
			Set_(c["then"] == "blocked")
			Tell()
			Later()
			local _, had = Kit.State()
			local out = had[part] and had[part].on and "ours" or "the game's"
			for _, each in pairs(BLOCK) do each[2](false) end
			Wear("glade")
			return out
		end,
		pins = { { "then=blocked", "the game's" }, { "then=free", "ours" } },
	})
	Check(Places() == home, "None after it: everything in its place")
	Wear("mage")
	local waits = #soon
	ns.RefreshPlateCastStyle()
	Check(#soon == waits, "a change on the cast bar page with the same answer: nothing dressed again")
	Wear("glade")
	ns.CastLookChanges = function() return false end
	local first, ended
	for key, look in pairs(Kit.LOOKS) do
		Wear(key)
		local want, parts, why = Kit.State()
		Check(want == look and parts.ring.on and parts.zone.on and parts.cast.on and parts.ends.on and next(why) == nil and Ghosts(0), key .. ": all four parts on, the game's see-through")
		first = first or made
		for _, file in ipairs({ parts.ring.file, parts.zone.file, parts.cast.file, parts.ends.left.file }) do
			local name = tostring(file):match("[^\\]+$")
			local tga = io.open("Textures/" .. name .. ".tga", "rb")
			local ignored = io.open(".pkgmeta"):read("*a"):find("Textures/" .. name .. ".tga", 1, true)
			Check(tga ~= nil and not ignored, key .. ": " .. name .. " is there, and in a release")
			if tga then tga:close() end
		end
		local ground = parts.cast.ground
		Check(ground and ground:IsShown() and ground.over == bar.Background and ground.color[4] == 0.5, key .. ": the cast bar's empty part dark and see-through, where the game's stone was")
		-- (The art round the game's own: the ring over the map's edge, the cast bar's hole on the bar, the coordinates inside it.)
		local ring, cast = look.ring, look.cast
		Check(ring[1] < -99 and ring[2] < -99 and ring[1] + ring[3] > 99 and ring[2] + ring[4] > 99, key .. ": the ring goes round the map")
		Check(cast[1] < -104 and cast[1] + cast[3] > 104 and cast[2] < -5.5 and cast[2] + cast[4] > cast[5] + 5, key .. ": the cast bar's frame goes round the bar and its name")
		Check(cluster.MinimapContainer.PlayerCoords.at[5] == 18, key .. ": the coordinates are inside the ring")
		if not ended then -- (the stand-in's textures keep no place: watched from here on)
			ended = {}
			for i, side in ipairs({ parts.ends.left, parts.ends.right }) do side.SetPoint = function(_, ...) ended[i] = { ... } end end
			Wear(key)
		end
		local left, right, over = ended[1], ended[2], look.bar[4] or 0
		Check(left[1] == "BOTTOMRIGHT" and right[1] == "BOTTOMLEFT" and left[4] == over and right[4] == -over and over < 9, key .. ": the bar's ends meet it, or lie over its border, alike on both sides")
		Check(main.ActionBarPageNumber.at[4] == -4, key .. ": the page arrows stay beside the bar")
		Check(-cluster.Tracking.at[4] >= look.zone[1] / 2 - 76 and _G.GameTimeFrame.at[4] + 4 >= 0, key .. ": the row's buttons are beside the panel")
	end
	for _, file in ipairs({ "Style/Class/ClassKit.lua", "Style/Class/ClassFrames.lua", "Style/Class/ClassUnits.lua", "Style/Class/ClassSet.lua",
		"Style/Class/StyleBuilder.lua", "Dev/ThemesTwoHonor.lua", "Dev/ThemesTwo.lua" }) do
		Check(not io.open(file):read("*a"):find("AddOns\\\\Cinematic\\\\"), file .. ": no folder name written out (the dev copy's is another)")
	end
	Check(made == first, "from one class to another: nothing made twice")
	local _, parts, why = Kit.State()
	-- A square map, our Minimap page's (its own functions, stood in for): the square frame in place of its plain border; a border color of yours is kept.
	do
		local Live, Square, Look, Ring_, Refresh_ = ns.MinimapStyleLive, ns.MinimapSquareState, ns.StyleLook, ns.ThemeRing, ns.RefreshMinimapStyle
		local edges, page = Real("Frame"), { mmSquare = true }
		map:SetSize(198, 198)
		ns.MinimapStyleLive, ns.StyleLook, ns.ThemeRing = function() return page.mmSquare end, function() return page end, function() end
		ns.MinimapSquareState = function() return page.mmSquare, true, true, edges end
		GetMinimapShape = function() return page.mmSquare and "SQUARE" or "ROUND" end
		for key, look in pairs(Kit.LOOKS) do
			Wear(key)
			local name = tostring(parts.ring.file):match("[^\\]+$")
			local tga, box = io.open("Textures/" .. name .. ".tga", "rb"), look.square
			Check(name:find("MapSquare$") and tga and not io.open(".pkgmeta"):read("*a"):find("Textures/" .. name .. ".tga", 1, true), key .. ": " .. name .. " is there, and in a release")
			if tga then tga:close() end
			Check(box[1] < -110 and box[2] < -110 and box[1] + box[3] > 110 and box[2] + box[4] > 110, key .. ": the square frame goes round the map")
		end
		local ring = parts.ring
		Check(made == first and ring.on and parts.zone.on and edges:GetAlpha() == 0 and _G.MinimapCompassTexture:GetAlpha() == 1, "a square map: the frame on, the page's border out of sight, the game's ring left to the page")
		local mail, count = cluster.IndicatorFrame, _G.AddonCompartmentFrame
		Check(mail.at[5] == -5 and mail.at[4] == 5 and count.at[4] < 0 and count.at[5] > -1, "the mail and the addons' count go out from under its corners")
		-- (The page's own hold on the game's ring, as its SetHidden does it: what's written while it's hidden is what it goes back to.)
		do
			local compass = _G.MinimapCompassTexture
			local kept, busy = nil, false
			hooksecurefunc(compass, "SetAlpha", function(_, alpha)
				if busy or not kept then return end
				kept, busy = alpha, true
				compass:SetAlpha(0)
				busy = false
			end)
			page.mmSquare = false
			Wear("druid")
			Check(compass:GetAlpha() == 0 and mail.at[5] == 0 and count.at[5] == 1, "round: the game's ring see-through, the mail and the count back")
			page.mmSquare, kept, busy = true, compass:GetAlpha(), true
			compass:SetAlpha(0)
			busy = false
			Wear("mage")
			Check(kept == 1 and compass:GetAlpha() == 0, "made square while ours is on: the page gives the game's ring back whole")
			Wear("glade")
			page.mmSquare = false
			local back = kept
			kept = nil
			compass:SetAlpha(back)
			Check(compass:GetAlpha() == 1, "and round with None: it's there")
			page.mmSquare = true
			Wear("mage")
		end
		map:SetSize(99, 99)
		Wear("mage")
		Check(math.abs(ring:GetWidth() - Kit.LOOKS.mage.square[3] / 2) < 0.01, "a square map half as big: the frame half as big")
		map:SetSize(198, 198)
		page.mmHideZoneBar = true
		Wear("druid")
		Check(ring.on and not parts.zone.on and why.zone, "the page hides the zone's bar: no panel of ours")
		page.mmHideZoneBar = nil
		Wear("mage")
		local before = button.at
		button:SetPoint("TOP", map, "TOP", 0, -4) -- (the page moves it into the map, and back where it was)
		Wear("druid")
		Check(ring.on and not parts.zone.on and button.at[5] == -4, "the zone inside the map: left there, no panel")
		button.at = before
		Wear("mage")
		Check(parts.zone.on and button.at[5] == before[5], "and out of it: down no further than before")
		page.mmBorderColor = "gold"
		Wear("druid")
		Check(not ring.on and why.ring and edges:GetAlpha() == 1, "a border color of yours: kept")
		page.mmBorderColor, page.mmSquare = "theme", false
		ns.MinimapStyleLive = function() return false end
		Wear("mage")
		Check(ring.on and ring.file:find("MapRing$") and _G.MinimapCompassTexture:GetAlpha() == 0, "round again: the ring")
		GetMinimapShape = function() return "CORNER-TOPLEFT" end
		Wear("druid")
		Check(not ring.on and why.ring, "any other shape: left alone")
		GetMinimapShape = nil
		ns.MinimapStyleLive, ns.MinimapSquareState, ns.StyleLook, ns.ThemeRing, ns.RefreshMinimapStyle = Live, Square, Look, Ring_, Refresh_
	end
	Wear("mage")
	local worn = Places()
	-- CineMode fades the game's parts: the ones that stand in for them go with them.
	local faint
	parts.ends.SetAlpha = function(_, alpha) faint = alpha end -- (made by the addon: its GetAlpha is always 1 here)
	button.StateTexture:SetAlpha(0.4)
	main.EndCaps:SetAlpha(0.3)
	Check(parts.zone:GetAlpha() == 0.4 and button.StateTexture:GetAlpha() == 0 and faint == 0.3, ("faded: the panel and the ends with it, the game's still see-through (%s, %s, %s)"):format(tostring(parts.zone:GetAlpha()), tostring(button.StateTexture:GetAlpha()), tostring(faint)))
	button.StateTexture:SetAlpha(1)
	main.EndCaps:SetAlpha(1)
	Wear("mage")
	Check(Places() == worn, "on again: nothing moves twice")
	cluster:SetHeaderUnderneath(true)
	Later()
	Check(button.at[1] == "BOTTOM" and button.at[5] == 8 and parts.zone.on, "the zone's bar under the map: where the game puts it")
	cluster:SetHeaderUnderneath(false)
	Later()
	Check(Places() == worn, "and over it again: as before")
	-- What stands aside, each by itself.
	bar:SetLook("UNITFRAME")
	bar.attachedToPlayerFrame = true
	bar.Text:SetPoint("TOPLEFT", 0, 3)
	Later()
	Check(not parts.cast.on and why.cast and bar.Border:GetAlpha() == 1 and bar.Text.at[1] == "TOPLEFT" and parts.ring.on, "the cast bar locked to your frame: the game's, the rest stays")
	Check(not parts.cast.ground:IsShown() and bar.Background:GetAlpha() == 1, "the cast bar locked to your frame: its own stone back")
	bar.attachedToPlayerFrame = false
	bar.Text:SetPoint("TOP", 0, -10)
	bar:SetLook("CLASSIC")
	Later()
	Check(parts.cast.on and Places() == worn, "and loose again: ours")
	turns = true
	cluster.UpdateMinimapConfig()
	Later()
	Check(not parts.ring.on and not parts.zone.on and why.ring and _G.MinimapCompassTexture:GetAlpha() == 1 and parts.ends.on, "a map that turns with you: the game's")
	turns = false
	main.isHorizontal = false
	Wear("druid")
	Check(parts.ring.on and not parts.ends.on and why.ends and main.EndCaps.LeftEndCap.Texture:GetAlpha() == 1, "bar 1 standing: no ends")
	main.isHorizontal = true
	-- Bars in one row with bar 1: the ends go round them all (our Cinematic layout: bar 3 beside it).
	do
		local was = { main.GetScaledRect, main.GetScale }
		local function Lies(bar, x, y, w, scale)
			bar.GetScaledRect = function() return x, y, w, 45 end
			bar.GetScale = function() return scale or 1 end
			bar.IsVisible = function() return true end
		end
		local beside, over_, far = Real("Frame"), Real("Frame"), Real("Frame")
		Lies(main, 100, 40, 500)
		Lies(beside, 602, 40, 250)
		Lies(over_, 100, 87, 500)
		Lies(far, 1000, 40, 250)
		Global("MultiBarBottomRight", beside)
		Global("MultiBarBottomLeft", over_)
		Global("MultiBar5", far)
		Wear("mage")
		Check(Kit.row.left == 0 and Kit.row.right == 252, "bar 3 beside bar 1: the right end past it, the bar over it and one far off left out (" .. Kit.row.right .. ")")
		Check(ended[2][4] == -(Kit.LOOKS.mage.bar[4] or 0) + 252 and ended[1][4] == (Kit.LOOKS.mage.bar[4] or 0), "the ends are hung there")
		Lies(beside, 0, 0, 2, 0.01)
		Wear("druid")
		Check(Kit.row.right == 252, "bar 3 hidden away by CineMode: the end stays")
		Lies(beside, -152, 40, 250)
		Wear("mage")
		Check(Kit.row.left == 252 and Kit.row.right == 0, "on the left of it: the left end past it")
		beside.IsVisible = function() return false end
		Wear("druid")
		Check(Kit.row.left == 0 and Kit.row.right == 0, "bar 3 off: round bar 1 alone")
		Global("MultiBarBottomRight", nil)
		Global("MultiBarBottomLeft", nil)
		Global("MultiBar5", nil)
		main.GetScaledRect, main.GetScale = was[1], was[2]
	end
	ns.CastLookChanges = function() return true end
	Wear("mage")
	Check(not parts.cast.on and parts.ends.on, "your own cast bar look: kept")
	ns.CastLookChanges = function() return false end
	Honor.BarTaken = function() return "a stand-in" end -- (this bar has no buttons)
	Wear("honor")
	Check(Places() == home and not parts.ring.on, "to Honor: ours off, everything back in its place")
	Wear("mage")
	Wear("glade")
	Check(Places() == home and Ghosts(1) and not (parts.ring:IsShown() or parts.zone:IsShown() or parts.cast:IsShown() or parts.ends:IsShown()), "None: all the game's, each in its place")
	Check(not parts.cast.ground:IsShown() and bar.Background:GetAlpha() == 1, "None: the cast bar's own stone back")
	-- (The game's own step, start to end.)
	local step_
	for _, s in ipairs(tests.themestwo.steps) do if s.key == "kits" then step_ = s end end
	local Snapshot, Theme, Cine, Click = ns.StyleSnapshot, ns.ApplyStyleTheme, ns.TestSteps.Cine, UnitIsUnit
	ns.StyleSnapshot, ns.ApplyStyleTheme = function() return {} end, function() end
	ns.TestSteps.Cine, UnitIsUnit = function() return true end, function() return true end
	bad, passed, shots = {}, 0, 0
	local Clock = debugprofilestop
	debugprofilestop = debugprofilestop or function() return 0 end
	local fine, err = pcall(step_.run, run)
	debugprofilestop = Clock
	ns.StyleSnapshot, ns.ApplyStyleTheme, ns.TestSteps.Cine, UnitIsUnit = Snapshot, Theme, Cine, Click
	Check(fine and shots == 20, ("the game test's kits step runs to its end: %d good, %d shots %s %s"):format(passed, shots, table.concat(bad, "; "), fine and "" or tostring(err)))
	Wear("glade")
	GetCVarBool, ns.CastLookChanges = GetBool, LooksOther
end

-- (The Warrior steps too, start to end: a slip in one costs a run in the game. Places on screen aren't here, so what
-- is measured may say no; only an error or a missing shot counts.)
do
	local Need, Snapshot, Theme = ns.TestSteps.Need, ns.StyleSnapshot, ns.ApplyStyleTheme
	ns.TestSteps.Need = function() return true end
	ns.StyleSnapshot, ns.ApplyStyleTheme = function() return {} end, function() end
	debugprofilestop = debugprofilestop or function() return 0 end
	world.player, world.driven = false, false
	UnitGUID = function() return "Creature-0-1" end
	for key, want in pairs({ creatures = 17, mobs = 10, littles = 4, warrior = 9, warriorfire = 9, orc = 9, deathknightfrost = 9, roguepoison = 12, hunterwind = 13, warlockmoves = 6, druidmoves = 4, paladinmoves = 4, magemoves = 6, shamanmoves = 7, priestmoves = 5, evokermoves = 6, monkmoves = 5, demonhuntermoves = 6, warriorfight = 2, warlock = 8, warlockpet = 3, druid = 8, druidpet = 3, paladin = 9, paladinpet = 3, mage = 9, magepet = 3, hunter = 9, hunterpet = 3, shaman = 9, rogue = 9, priest = 9, priestpet = 3,
		shamanpet = 3, roguepet = 3, evokerpet = 3, monkpet = 3, evoker = 9, monk = 9,
		warriorpet = 3, deathknightpet = 3, demonhunterpet = 3, deathknight = 9, demonhunter = 9 }) do
		local one
		for _, s in ipairs(tests.themestwo.steps) do if s.key == key then one = s end end
		bad, passed, shots = {}, 0, 0
		-- (A clock that runs while a step sleeps: a wait that ends at once must show here, not in the game, qeaf1.)
		local Sleep, Time, clock = run.Sleep, GetTime, 100
		if key:find("moves$") then
			run.Sleep = function(_, seconds) clock = clock + math.max(seconds or 0, 0.01) end
			GetTime = function() return clock end
		end
		local fine, err = pcall(one.run, run)
		run.Sleep, GetTime = Sleep, Time
		if key:find("moves$") then
			local early = table.concat(bad, "; "):match("held at [^;]+")
			Check(not early, ("the game test's %s step waits for its moments %s"):format(key, early or ""))
		end
		Check(fine and shots == want, ("the game test's %s step runs to its end: %d good, %d shots %s %s"):format(key, passed, shots, table.concat(bad, "; "), fine and "" or tostring(err)))
	end
	-- (Edit Mode: opened once and closed once, whichever of its steps a run takes, also when one of them fails early.
	-- The editmode step's real frames aren't here: it finds none of the four and goes on.)
	local manager, pet = _G.EditModeManagerFrame, _G.PetFrame
	local open, opens, closes = false, 0, 0
	_G.EditModeManagerFrame = { IsShown = function() return open end }
	_G.PetFrame = setmetatable({ IsVisible = function() return open end }, { __index = pet })
	local WaitFor = run.WaitFor
	function run.WaitFor(_, text)
		if text == "Close Edit Mode." then open, closes = false, closes + 1
		elseif text:find("Edit Mode") then open, opens = true, opens + 1 end
	end
	local at = {}
	for i, s in ipairs(tests.themestwo.steps) do at[s.key] = i end
	Check(at.warlockpet == at.editmode + 1 and at.druidpet == at.warlockpet + 1 and at.paladinpet == at.druidpet + 1, "the Edit Mode steps are back to back")
	Check(at.magepet == at.paladinpet + 1, "the Mage's Edit Mode step comes right after them")
	Check(at.hunterpet == at.magepet + 1, "and the Hunter's after the Mage's")
	Check(at.priestpet == at.hunterpet + 1, "and the Priest's after the Hunter's")
	Check(at.shamanpet == at.priestpet + 1 and at.monkpet == at.shamanpet + 3, "and the last four's after the Priest's")
	Check(at.warriorpet == at.monkpet + 1 and at.demonhunterpet == at.warriorpet + 2, "and the newest three's after the Monk's")
	local function Takes(what, keys, fail)
		open, opens, closes, bad = false, 0, 0, {}
		run.steps = {}
		for i, key in ipairs(keys) do run.steps[i] = { step = tests.themestwo.steps[at[key]] } end
		local Apply = ns.ApplyThemesTwo
		local slips = {}
		for i, key in ipairs(keys) do
			run.index = i
			if fail == key then ns.ApplyThemesTwo = function() return false, "made to fail" end end
			local fine, err = pcall(run.steps[i].step.run, run)
			ns.ApplyThemesTwo = Apply
			if not fine then slips[#slips + 1] = key .. ": " .. tostring(err) end
		end
		Check(#slips == 0 and opens == 1 and closes == 1 and not open, ("Edit Mode, %s: opened %d, closed %d %s"):format(what, opens, closes, table.concat(slips, "; ")))
	end
	Takes("both pet steps", { "warlockpet", "druidpet" })
	Takes("one alone", { "druidpet" })
	Takes("a step after them", { "warlockpet", "druidpet", "druid" })
	Takes("the last one failing early", { "warlockpet", "druidpet" }, "druidpet")
	local party, target, focus = _G.PartyFrame, _G.TargetFrame, _G.FocusFrame
	_G.PartyFrame = { PartyMemberFramePool = { EnumerateActive = function() return function() end end } }
	local State = ns.ThemesTwoHonor.State
	ns.ThemesTwoHonor.State = function(key, ...) if key then return nil end return State(...) end
	Takes("all four", { "editmode", "warlockpet", "druidpet", "paladinpet" })
	Takes("all five", { "editmode", "warlockpet", "druidpet", "paladinpet", "magepet" })
	Takes("this run's", { "paladinpet", "paladin", "paladintile" })
	Takes("the three redone", { "paladinpet", "magepet", "priestpet", "paladin", "paladintile", "mage", "magetile", "priest", "priesttile" })
	Takes("the Mage's", { "magepet", "mage", "magetile" })
	Takes("the Hunter's", { "hunterpet", "hunter", "huntertile" })
	Takes("the last four's", { "priestpet", "warrior", "warriortile", "shaman", "shamantile", "rogue", "roguetile", "priest", "priesttile" })
	Takes("the seven new pictures'", { "druidpet", "hunterpet", "priestpet", "shamanpet", "roguepet", "evokerpet", "monkpet", "druid", "druidtile", "hunter", "huntertile",
		"shaman", "shamantile", "rogue", "roguetile", "priest", "priesttile", "evoker", "evokertile", "monk", "monktile" })
	Takes("the ten new name panels'", { "warlockpet", "warriorpet", "deathknightpet", "demonhunterpet", "warrior", "warriortile", "warlock", "warlocktile", "druid", "druidtile", "paladin", "paladintile",
		"mage", "magetile", "hunter", "huntertile", "rogue", "roguetile", "monk", "monktile", "deathknight", "deathknighttile", "demonhunter", "demonhuntertile" })
	ns.ThemesTwoHonor.State = State
	_G.PartyFrame, _G.TargetFrame, _G.FocusFrame = party, target, focus
	run.WaitFor, run.steps, run.index = WaitFor, nil, nil
	_G.EditModeManagerFrame, _G.PetFrame = manager, pet
	ns.TestSteps.Need, ns.StyleSnapshot, ns.ApplyStyleTheme = Need, Snapshot, Theme
end
C_Timer.After, ns.Reachable = After, Reachable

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
-- The Style page's Class set (ClassSet.lua): each part off by itself and on again, its two rules, standing still, a style of your own, Auto.
do
	local Set, Targets, Kit = ns.ClassSet, ns.ThemesTwoTargets, ns.ThemesTwoKit
	local GUID, Class, Is = UnitGUID, UnitClass, UnitIsPlayer
	local db = ns.db
	CinematicDB.devThemesTwo = nil
	raid = false
	UnitGUID = function(unit) return unit == "player" and GUID(unit) or "Player-1-1" end
	UnitClass = function(unit) if unit == "player" then return "x", "MAGE" end return "x", "SHAMAN" end
	UnitIsPlayer = function() return true end
	db.styleGeneral, db.ufStyle, db.abStyle, db.styleTheme = true, false, false, "game"
	for key, value in pairs(Set.DEFAULTS) do db[key] = value end
	ns.ApplyClassSet(true)
	Check(target.TargetFrameContainer:GetAlpha() == 1 and Kit.State() == nil, "Class set off: nothing of it on")
	db.styleClassOn, db.styleClassTheme = true, "warrior"
	ns.ApplyClassSet()
	local function Worn() -- (each part as it is on the screen)
		local ours, on = ns.ThemesTwoWarrior.State()
		local _, _, why = Kit.State()
		return {
			player = ours ~= nil and on and holder:GetAlpha() == 0,
			target = target.TargetFrameContainer:GetAlpha() == 0 and focus.TargetFrameContainer:GetAlpha() == 0 and tot.Portrait:GetAlpha() == 0,
			pet = _G.PetPortrait:GetAlpha() == 0, party = member.Portrait:GetAlpha() == 0 and member.PetFrame.Portrait:GetAlpha() == 0,
			minimap = why.ring ~= "it's off", cast = why.cast ~= "it's off", bar = why.ends ~= "it's off",
		}
	end
	local function Only(off, words) -- (every part on but that one)
		local worn, wrong = Worn(), {}
		for _, part in ipairs(Set.PARTS) do
			local want = part.id ~= off
			if (worn[part.id] and true or false) ~= want then wrong[#wrong + 1] = part.id end
		end
		Check(#wrong == 0, words .. " (" .. table.concat(wrong, ", ") .. ")")
	end
	Only(nil, "Class set, all on: every part wears it")
	for _, part in ipairs(Set.PARTS) do
		db[part.key] = false
		ns.ApplyClassSet()
		Only(part.id, part.id .. " off: the game's again, the rest as they were")
		db[part.key] = true
		ns.ApplyClassSet()
		Only(nil, part.id .. " on again")
	end
	local function At() return Targets.State("target").look.key end
	Check(At() == "shaman" and Targets.State(member).look.key == "shaman", "Other Players, Their Class: theirs")
	db.styleClassOthers = "mine"
	ns.ApplyClassSet()
	Check(At() == "warrior" and Targets.State(member).look.key == "warrior" and Targets.State("pet").look.key == "warrior", "Other Players, Mine: yours, at once")
	UnitIsPlayer = function() return false end
	UnitGUID = function() return "Creature-0-1" end
	world.rank = "elite"
	db.styleClassOthers = "class"
	ns.ApplyClassSet()
	Check(At() == "elite", "Rares & Elites, Dragon: the dragon's")
	db.styleClassRares = "mine"
	ns.ApplyClassSet()
	Check(At() == "warrior", "Rares & Elites, Mine: yours, at once")
	db.styleClassRares = "dragon"
	-- Standing still.
	local ours = ns.ThemesTwoWarrior.State()
	local plays, coords = 0, {}
	for _, one in ipairs(ours.burning) do one[1].Play = function() plays = plays + 1 end end
	for i, flame in ipairs(ours.flames) do
		flame.SetTexCoord = function(_, ...) coords[i] = table.concat({ ... }, " ") end
	end
	db.styleClassMoves = false
	ns.ApplyClassSet()
	ours.Burn()
	local sheets, first = 0, 0
	for i, flame in ipairs(ours.flames) do
		if flame.sheet then
			sheets = sheets + 1
			if coords[i] == "0 0.125 0 0.25" then first = first + 1 end
		elseif coords[i] then first = -99 end
	end
	Check(plays == 0 and sheets > 0 and first == sheets, ("Animation off: nothing plays, %d of %d sheets on their first picture"):format(first, sheets))
	db.styleClassMoves = true
	ns.ApplyClassSet()
	local back = 0
	for i, flame in ipairs(ours.flames) do if flame.sheet and coords[i] == "0 1 0 1" then back = back + 1 end end
	Check(back == sheets, "Animation on: every sheet whole again")
	plays = 0
	ours.Burn()
	Check(plays == #ours.burning, "and all of it plays")
	-- Theme Look: every picture of the set, on every frame, there on disk; the other classes stay HD.
	local Standard, isRetail = ns.StandardModels, ns.isRetail
	local ART_ = ns.TEXTURES
	local function There(file)
		local tga = io.open("Textures/" .. file:gsub("^.*\\", "") .. ".tga", "rb")
		if tga then tga:close() end
		return tga ~= nil
	end
	local none -- (a class with no SD pictures yet, while there is one)
	for _, key in ipairs(ns.ClassSet.CLASSES) do if not Kit.LOOKS[key].sd then none = key end end
	local function Coarse(want, words, key, look)
		local own, wrong = (look or ns.ThemesTwoShaman).State(), {}
		local function Is(name, file)
			if type(file) ~= "string" or (file:find("SD$") ~= nil) ~= want or not There(file) then wrong[#wrong + 1] = name .. "=" .. tostring(file) end
		end
		Is("player", ART_ .. tostring(own.picture))
		Is("target", ART_ .. tostring(Targets.State("target").picture))
		for _, rank in ipairs({ "rare", "rareelite", "elite", "worldboss" }) do
			Targets.Pretend(rank, "foe")
			Is(rank, ART_ .. tostring(Targets.State("target").picture))
		end
		Targets.Pretend(nil)
		Is("pet", ART_ .. tostring(Targets.State("pet").picture))
		Is("party", ART_ .. tostring(Targets.State(member).picture))
		if want then for _, flame in ipairs(own.flames) do Is(flame.file, ART_ .. flame.file .. "SD") end end
		for _, part in ipairs({ "MapRing", "MapSquare", "ZonePanel", "CastBar", "BarEnd" }) do Is(part, Kit.Art(Kit.LOOKS[key or "shaman"], part)) end
		Check(#wrong == 0 and #own.flames > 0, words .. " (" .. table.concat(wrong, ", ") .. ")")
		if none then Check(not Kit.Art(Kit.LOOKS[none], "BarEnd"):find("SD$"), words .. ": a class with none stays HD") end
	end
	UnitIsPlayer = function() return true end
	UnitGUID = function() return "Player-1-1" end
	ns.StandardModels = function() end
	db.styleClassTheme = "shaman"
	ns.ApplyClassSet()
	Coarse(false, "Theme Look, Auto, the models setting not read yet: HD")
	db.styleClassLook = "SD"
	ns.ApplyClassSet()
	Coarse(true, "Theme Look, SD")
	-- (Every class that has them: a new one is checked by itself.)
	local made = 0
	for _, key in ipairs(ns.ClassSet.CLASSES) do
		local look
		for name, one in pairs(ns) do if type(name) == "string" and name:lower() == "themestwo" .. key then look = one end end
		if Kit.LOOKS[key].sd then
			made = made + 1
			db.styleClassTheme = key
			for _, want in ipairs({ "SD", "HD" }) do
				db.styleClassLook = want
				ns.ApplyClassSet()
				Coarse(want == "SD", "Theme Look, " .. want .. ", " .. key, key, look)
			end
		end
	end
	Check(made >= 2, "Theme Look: the classes with SD pictures looked at (" .. made .. ")")
	db.styleClassLook = "SD"
	if none then
		db.styleClassTheme = none
		ns.ApplyClassSet()
		Targets.Pretend("elite", "foe")
		Check(not ns.ClassSD() and not Targets.State("target").picture:find("SD$"), "Theme Look on SD, a class with none: the creatures stay HD beside it")
		Targets.Pretend(nil)
	end
	db.styleClassTheme = "shaman"
	ns.ApplyClassSet()
	db.styleClassLook = "HD"
	ns.StandardModels = function() return true end
	ns.ApplyClassSet()
	Coarse(false, "Theme Look, HD, on Standard Definition too")
	db.styleClassLook = "auto"
	ns.isRetail = false
	ns.ApplyClassSet()
	Coarse(true, "Theme Look, Auto on Standard Definition: SD")
	ns.isRetail = true
	ns.ApplyClassSet()
	Coarse(false, "Theme Look, Auto on Retail: HD")
	ns.StandardModels, ns.isRetail = Standard, isRetail
	db.styleClassTheme = "warrior"
	ns.ApplyClassSet()
	-- One of yours, never worn over.
	db.ufStyle = true
	ns.ApplyClassSet()
	local worn = Worn()
	Check(not (worn.player or worn.target or worn.pet or worn.party) and worn.bar, "Unit Frames your own: none of the class's frames, the bar still")
	db.ufStyle = false
	ns.ApplyClassSet()
	Only(nil, "and the class's again")
	-- In a fight it waits; nothing changed, nothing done.
	local puts, real = 0, ns.ApplyThemesTwo
	ns.ApplyThemesTwo = function(...) puts = puts + 1 return real(...) end
	ns.ApplyClassSet()
	Check(puts == 0, "nothing changed: nothing put on")
	local Fight = InCombatLockdown
	InCombatLockdown = function() return true end
	db.styleClassBars = false
	ns.ApplyClassSet()
	Check(puts == 0, "changed in a fight: not yet")
	InCombatLockdown = Fight
	db.styleClassBars = true
	-- Auto: your class; the Dev page's pick over it; off: the game's.
	db.styleClassTheme = "auto"
	ns.ApplyClassSet()
	Check(Set.Pick().key == Set.Yours() and db.styleClassTheme == "auto", "Auto: your own class, saved as Auto")
	CinematicDB.devThemesTwo = { theme = "druid", tune = {} }
	ns.ApplyClassSet(true)
	Check(Targets.State("pet").look.key == "druid", "the Dev page's pick goes over it")
	Set.ClearDev()
	ns.ApplyClassSet()
	Check(Targets.State("pet").look.key == Set.Yours(), "gone: the Class set's again")
	db.styleClassOn = false
	ns.ApplyClassSet()
	Check(holder:GetAlpha() == 1 and target.TargetFrameContainer:GetAlpha() == 1 and _G.PetPortrait:GetAlpha() == 1 and member.Portrait:GetAlpha() == 1
		and Kit.State() == nil, "Class set off: all of it the game's again")
	-- (Off and as it was: nothing worked out; on again and off again still go through.)
	local picks, Pick = 0, Set.Pick
	Set.Pick = function() picks = picks + 1 return Pick() end
	for _ = 1, 3 do ns.ApplyClassSet() end
	Check(picks == 0, "Class off, other settings changed: nothing worked out (" .. picks .. ")")
	db.styleClassOn = true
	ns.ApplyClassSet()
	Check(picks > 0 and Kit.State() ~= nil, "Class on again: put on")
	db.styleClassOn = false
	ns.ApplyClassSet()
	Check(Kit.State() == nil, "and off again: taken off")
	Set.Pick = Pick
	ns.ApplyThemesTwo = real
	UnitGUID, UnitClass, UnitIsPlayer = GUID, Class, Is
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

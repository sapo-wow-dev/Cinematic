-- Cinematic: how Quest Vision's marks look (Tools/quest-vision-menu-plan.md): the medal, the gold !, the beacon and the
-- icon, the burst as an objective is done, and the light on a quest object (Light, Ring, Flare). Who gets a mark, and
-- what they're for, is QuestMobs.lua's; the page's picture and tiles (QuestPage.lua) draw with this same code.
-- Cost: nothing made until a mark of one of these looks shows; then about six textures and a cooldown a mark, kept with
-- its plate. Set only as something changes: no loop but the burst's 1.2 s, and the light's while an object is lit.
-- (The ring: a paused cooldown, the only one that draws a part of it: rule forever.cooldown.paused-part-ring.)
local _, ns = ...
local CreateFrame = ns.TimedFile("Visions/QuestMarks.lua")
ns.Module("visions", function()
local L = ns.L
local T = ns.TEXTURES
local GOLD = { 1, 0.82, 0.275 }

-- The looks, in the page's order. (none: only for who had the mark off with something else on, Migrations.lua.)
ns.QUEST_LOOKS = {
	{ "medal", L["Medal"], L["A coin with what to do on it. Its rim fills as you progress."] },
	{ "bang", L["Gold !"], L["A big gold exclamation mark."] },
	{ "beacon", L["Beacon"], L["What to do, under a shaft of light."] },
	{ "icon", L["Icon"], L["Just what to do: a sword, a bag or a bubble."] },
	{ "diamond", L["Diamond"], L["The small mark Quest Vision always had."] },
	{ "own", L["Custom"], L["Any icon of the game's, one for friends and one for enemies."] },
	{ "none", L["No mark"], L["Only what's ticked under Also show."] },
}
local DRAWN = { medal = true, bang = true, beacon = true, icon = true } -- (this file's; the others are one icon)
function ns.QuestLookDrawn(look) return DRAWN[look] == true end
-- How big each is on a plate and on the target frame, at Size 100%.
local SIZES = { medal = { 28, 30 }, bang = { 24, 26 }, icon = { 22, 24 }, beacon = { 20, 24 } }
local PLAIN = { 20, 24 }
function ns.QuestMarkSize(onFrame, look)
	local size = SIZES[look or ns.Setting("questMarkLook")] or PLAIN
	return size[onFrame and 2 or 1] * (tonumber(ns.Setting("questMarkSize")) or 1)
end

-- What to do, as the game's own cursors draw it: { file, width / height, left, right, top, bottom, share of the size },
-- and what an older client has instead. (The bubble is ours: the game has no sharp one.)
local X2 = "Interface\\Cursor\\Crosshair\\"
local ICONS = {
	kill = { { X2 .. "UIAttackCrosshair2x", 125 / 124, 0, 125 / 512, 0, 124 / 256 }, { "Interface\\Cursor\\Attack", 1, 0, 1, 0, 1 }, coin = 0.51 },
	loot = { { X2 .. "UIPickupCrosshair2x", 85 / 115, 31 / 512, 116 / 512, 10 / 256, 125 / 256 }, { "Interface\\Cursor\\Pickup", 1, 0, 1, 0, 1 },
		coin = 0.6, twice = true },
	object = { { X2 .. "UIInteractCrosshair2x", 1, 22 / 512, 125 / 512, 22 / 256, 125 / 256 }, { "Interface\\Cursor\\Interact", 1, 0, 1, 0, 1 },
		coin = 0.51 },
	bang = { { X2 .. "UIQuestCrosshair2x", 45 / 116, 174 / 512, 219 / 512, 9 / 512, 125 / 512 }, { ns.QUEST_MOB_TEXTURE, 1, 0, 1, 0, 1 },
		coin = 0.51 },
	talk = { { T .. "QuestSpeech", 1, 0, 1, 0, 1 }, coin = 0.54 },
}
local function Has(file)
	if not GetFileIDFromPath then return true end -- (can't tell: tried)
	local ok, id = pcall(GetFileIDFromPath, file)
	return ok and id ~= nil and id ~= 0
end
local function IconFor(kind)
	local icon = ICONS[kind] or ICONS.bang
	if not icon.pick then icon.pick = (not icon[2] or Has(icon[1][1])) and icon[1] or icon[2] end
	return icon, icon.pick
end
local function SetIcon(texture, pick, height)
	texture:SetTexture(pick[1])
	texture:SetTexCoord(pick[3], pick[4], pick[5], pick[6])
	texture:SetSize(height * pick[2], height)
end
local function Tex(parent, file, layer, sub, add, color)
	local texture = parent:CreateTexture(nil, layer, nil, sub)
	texture:SetTexture(file)
	if add then texture:SetBlendMode("ADD") end
	if color then texture:SetVertexColor(color[1], color[2], color[3]) end
	texture:SetPoint("CENTER")
	return texture
end

-- A mark's parts, on a frame over its texture (the texture itself hidden meanwhile): made the first time it has one of
-- these looks, the coin and the shaft the first time it has theirs.
local arts = setmetatable({}, { __mode = "k" })
local function Fill(cooldown)
	local share = cooldown.share
	if not share then return end
	if cooldown.Resume then cooldown:Resume() end
	cooldown:SetCooldown(GetTime() - share * 100, 100)
	if cooldown.Pause then cooldown:Pause() end
end
-- A ring of the coin's: none of it shown till it's filled.
local function Ring(art, file, reverse)
	local cooldown = CreateFrame("Cooldown", nil, art)
	cooldown:SetPoint("CENTER")
	cooldown:SetSwipeTexture(T .. file)
	cooldown:SetSwipeColor(1, 1, 1, 1)
	cooldown:SetReverse(reverse)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	cooldown.noCooldownCount = true -- (no other addon's numbers on it)
	cooldown:SetFrameLevel(art:GetFrameLevel() + 1)
	ns.TimedSetScript("Visions/QuestMarks.lua", cooldown, "OnShow", Fill) -- (hidden and back with its plate: set again)
	return cooldown
end
-- Fills it to share of the circle, clockwise from the top (not reversed: what's left past that); nil: hidden.
local function SetRing(ring, share, size)
	ring:SetSize(size, size)
	ring.share = share
	ring:SetShown(share ~= nil)
	if share then Fill(ring) end
end
local function Coin(art)
	art.coin = Tex(art, T .. "QuestMedal", "ARTWORK", 1)
	art.full = Tex(art, T .. "QuestMedalRing", "ARTWORK", 2)
	art.ring = Ring(art, "QuestMedalRing", true)
end
-- The rim in two, for a mob with two objectives open: the first's half on the left, the second's on the right, each
-- filling from the bottom up. Made the first time a mark has two. SPLIT_GAP: where the gold starts by the bars, as a
-- part of the circle (Tools/quest-medal-textures.py).
local SPLIT_GAP = 0.022
local function Split(art, size, left, right)
	if not art.bars then
		if not left then return end
		art.bars = Tex(art, T .. "QuestMedalSplit", "ARTWORK", 2)
		art.left, art.right = Ring(art, "QuestMedalHalfL", true), Ring(art, "QuestMedalHalfR", false)
	end
	art.bars:SetShown(left ~= nil)
	art.bars:SetSize(size, size)
	local arc = 0.5 - 2 * SPLIT_GAP
	SetRing(art.left, left and left > 0 and 0.5 + SPLIT_GAP + math.min(1, left) * arc or nil, size)
	SetRing(art.right, left and right > 0 and 0.5 - SPLIT_GAP - math.min(1, right) * arc or nil, size)
end
local function Art(texture)
	local art = arts[texture]
	if art then return art end
	art = CreateFrame("Frame", nil, texture:GetParent())
	art:SetPoint("CENTER", texture, "CENTER")
	art:SetSize(1, 1)
	art.glow = Tex(art, T .. "CraftGlow", "BACKGROUND", 1, true, GOLD)
	local top = CreateFrame("Frame", nil, art)
	top:SetAllPoints()
	top:SetFrameLevel(art:GetFrameLevel() + 2)
	art.icon = Tex(top, nil, "ARTWORK", 1)
	art.icon2 = Tex(top, nil, "ARTWORK", 2, true)
	art.flash = Tex(top, T .. "CraftFlare", "OVERLAY", 1, true, { 1, 0.91, 0.59 })
	-- (Hidden but for its half second, and never without a size: till its first flash it was its file's own, 512 across, on
	-- every mark's plate, and the game keeps plates apart by all that's on them. Tools/tests/plate-stacking.md.)
	art.flash:SetSize(1, 1)
	art.flash:SetAlpha(0)
	art.flash:Hide()
	local group = art.flash:CreateAnimationGroup()
	local fade = group:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.9)
	fade:SetToAlpha(0)
	fade:SetDuration(0.5)
	group:SetScript("OnFinished", function() art.flash:Hide() end)
	art.lit = group
	arts[texture] = art
	return art
end

-- Draws texture's mark in look at size: kind what to do (kill, loot, talk, object; nil: the !), share how far along
-- (0 to 1; nil: not known), share2 its second objective's (nil: just one), gray one there's nothing to do with. look nil, or not one of these: gone, the texture itself
-- back. Set again only as one of them changed. Gives whether it drew it.
function ns.DrawQuestMark(texture, look, size, kind, share, gray, share2)
	local art = arts[texture]
	if not DRAWN[look] then
		if art and art:IsShown() then
			art:Hide()
			art.look = nil
			texture:SetAlpha(1)
		end
		return false
	end
	art = art or Art(texture)
	if look == "bang" or not ICONS[kind or ""] then kind = "bang" end
	if look ~= "medal" then share = nil end
	if share == nil then share2 = nil end
	gray = gray and true or false
	local was, was2 = art.share, art.share2
	if art.look == look and art.size == size and art.kind == kind and was == share and was2 == share2 and art.gray == gray then
		return true
	end
	local grew = art.look == look and art.kind == kind and type(was) == "number" and type(share) == "number"
		and (share > was or was2 ~= nil and share2 ~= nil and share2 > was2)
	art.look, art.size, art.kind, art.share, art.share2, art.gray = look, size, kind, share, share2, gray
	texture:SetAlpha(0)
	art:Show()
	local icon, pick = IconFor(kind)
	local medal = look == "medal"
	local height = size * (medal and icon.coin or 1)
	SetIcon(art.icon, pick, height)
	art.icon2:SetShown(icon.twice and not gray or false)
	if icon.twice then
		SetIcon(art.icon2, pick, height)
		art.icon2:SetAlpha(medal and 0.6 or 1) -- (on the coin the whole of it washed the bag out)
	end
	art.icon:SetDesaturated(gray)
	art.icon:SetAlpha(gray and 0.75 or 1)
	art.glow:SetShown(look ~= "icon" and not gray)
	art.glow:SetSize(size * 1.7, size * 1.7)
	art.glow:SetAlpha(medal and 0.22 or 0.35)
	if medal and not art.coin then Coin(art) end
	if art.coin then
		art.coin:SetShown(medal)
		art.coin:SetSize(size, size)
		art.coin:SetDesaturated(gray)
		-- (None and all are drawn without the cooldown; not known: a plain full rim, never a guessed part of it.)
		local fills = medal and not gray and ns.Setting("questMarkFills") ~= false
		local two = fills and share2 ~= nil
		local full = fills and not two and (share == nil or share >= 1)
		local part = fills and not two and not full and share > 0
		art.full:SetShown(full and true or false)
		art.full:SetSize(size, size)
		SetRing(art.ring, part and share or nil, size)
		Split(art, size, two and share or nil, share2)
	end
	local shaft = art.shaft
	if look == "beacon" and not shaft then
		shaft = art:CreateTexture(nil, "BACKGROUND", nil, 2)
		shaft:SetTexture(T .. "QuestShaft")
		shaft:SetBlendMode("ADD")
		shaft:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
		shaft:SetPoint("BOTTOM", art, "CENTER", 0, 0)
		art.shaft = shaft
	end
	if shaft then
		shaft:SetShown(look == "beacon" and not gray)
		shaft:SetSize(size * 1.9, size * 4.2)
	end
	if grew then
		art.flash:SetSize(size * 1.7, size * 1.7)
		art.lit:Stop()
		art.flash:Show()
		art.lit:Play()
	end
	return true
end
-- (The tests': what a texture's mark draws now.)
function ns.QuestMarkArt(texture) return arts[texture] end

-- Quest Sense's answer: as its wave passes, each mob's mark flashes and springs up under a shaft of light, and stays a
-- little bigger with a glow till it's over. (The parts made the first time, a frame a mark, kept with its plate. Nothing
-- here is read off a plate: it can't be.) Not on the target frame's, nor a gray one or none.
local BIG, SPRING, FLASH, SHINE = 1.25, 0.4, 0.45, 1.4
local answers = {} -- [texture] = { at, frame, unit, done }, while Quest Sense is lit and as it lets go
local shines = setmetatable({}, { __mode = "k" })
local lettingGo
local function Shine(texture)
	local shine = shines[texture]
	if shine then return shine end
	shine = CreateFrame("Frame", nil, texture:GetParent())
	shine:SetPoint("CENTER", texture, "CENTER")
	shine:SetSize(1, 1)
	shine.glow = Tex(shine, T .. "CraftGlow", "BACKGROUND", 1, true, GOLD)
	shine.shaft = Tex(shine, T .. "QuestShaft", "BACKGROUND", 2, true, GOLD)
	shine.shaft:ClearAllPoints()
	shine.shaft:SetPoint("BOTTOM", shine, "CENTER", 0, 0)
	shine.flash = Tex(shine, T .. "CraftFlare", "OVERLAY", 1, true, { 1, 0.91, 0.59 })
	shines[texture] = shine
	return shine
end
local function Scale(texture, scale)
	local art = arts[texture]
	if art and art.senseScale ~= scale then
		art.senseScale = scale
		art:SetScale(scale)
	end
end
-- A mark as it is s seconds after the wave reached it (under 0: not yet), size its size, back: 1, to 0 as it lets go.
function ns.DrawQuestAnswer(texture, s, size, back)
	local shine = Shine(texture)
	if s < 0 then
		shine:Hide()
		Scale(texture, 1)
		return
	end
	shine:Show()
	local p = math.min(1, s / SPRING) - 1
	local spring = 1 + 2.7 * p * p * p + 1.7 * p * p -- (0 to 1, a touch past it on the way)
	Scale(texture, 1 + ((p < 0 and 2.1 - (2.1 - BIG) * spring or BIG) - 1) * back)
	shine.glow:SetSize(size * 2.7, size * 2.7)
	shine.glow:SetAlpha(0.6 * back)
	local flash = math.max(0, 1 - s / FLASH)
	shine.flash:SetSize(size * 4, size * 4)
	shine.flash:SetAlpha(flash * back)
	local shaft = ns.Setting("questMarkLook") ~= "beacon" and math.min(1, s / 0.1) * math.max(0.28, math.min(1, 1 - (s - 0.5) / 0.9)) or 0
	local grown = 1 - (1 - math.min(1, s / 0.25)) ^ 3
	shine.shaft:SetSize(size * 2.6, math.max(1, size * 4.6 * grown))
	shine.shaft:SetAlpha(shaft * 0.95 * back)
end
-- (Its light is taller than the plate: out of the game's spacing of plates while it's up, Plates/PlateClicks.lua.)
local function Spaced(plate, on)
	if plate and ns.PlateStack then ns.PlateStack.Light(plate, on) end
end
local function Drop(texture)
	Spaced(type(answers[texture]) == "table" and answers[texture].plate, false)
	answers[texture] = nil
	if shines[texture] then shines[texture]:Hide() end
	Scale(texture, 1)
end
-- Which marks are up now, 4 times a second: a new one answers as the wave would reach it (near, far: when), at once
-- after that; one that's gone, or is someone else's now, starts afresh.
function ns.QuestSenseMarks(lit, near, far)
	if not lit then return end
	lettingGo = nil
	local now, none = GetTime(), ns.Setting("questMarkLook") == "none"
	if answers.round ~= near then -- (the key again: all of them again)
		for texture in pairs(answers) do if texture ~= "round" then Drop(texture) end end
		answers.round = near
	end
	for texture, what in pairs(ns.QuestMarkShows()) do
		local art, had = arts[texture], answers[texture]
		local unit = what.unit
		local up = not none and unit and unit ~= "target" and not (art and art:IsShown() and art.gray)
			and ns.Flag(texture:IsVisible()) == true
		if had and (not up or had.unit ~= unit) then
			Drop(texture)
			had = nil
		end
		if up and not had then
			-- (Within about 28 yards or not is all that's told, and not in a fight.)
			local close = false
			if now < far and CheckInteractDistance and not InCombatLockdown() then
				local ok, answer = pcall(CheckInteractDistance, unit, 4)
				close = ok and ns.Flag(answer) == true
			end
			local okPlate, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
			plate = okPlate and plate or nil
			answers[texture] = { at = math.max(now, close and near or far), unit = unit, size = what.size or 28, plate = plate }
			Spaced(plate, true)
		end
	end
end
-- A frame of them. True while there's something left to draw after its end.
function ns.QuestSenseMarksStep(lit)
	local now = GetTime()
	if not lit and not lettingGo then lettingGo = now end
	local back = lit and 1 or 1 - math.min(1, (now - lettingGo) / 0.4)
	local any = false
	for texture, answer in pairs(answers) do
		if texture ~= "round" then
			any = true
			local s = now - answer.at
			if back == 0 or not lit and s < 0 then
				Drop(texture)
			elseif not lit or not answer.done then
				ns.DrawQuestAnswer(texture, s, answer.size, back)
				answer.done = s > SHINE
			end
		end
	end
	return any
end
function ns.QuestSenseMarksStop()
	for texture in pairs(answers) do if texture ~= "round" then Drop(texture) end end
end
-- (The tests': which marks answered, and when.)
function ns.QuestSenseAnswers() return answers, shines end

-- The burst: the ring closes, flashes, throws light and is gone. ------------------------------------------------------
local BURST_TIME, MOTES = 1.2, 14
ns.QUEST_BURST_TIME = BURST_TIME
-- burst.At(t): as it is t seconds in (outside 0 to 1.2: nothing).
function ns.NewQuestBurst(parent)
	local burst = CreateFrame("Frame", nil, parent)
	burst:SetSize(1, 1)
	burst.ring = Tex(burst, T .. "CraftRing", "ARTWORK", 1, true, GOLD)
	burst.flare = Tex(burst, T .. "CraftFlare", "ARTWORK", 2, true, { 1, 0.91, 0.59 })
	burst.motes = {}
	for i = 1, MOTES do burst.motes[i] = Tex(burst, T .. "LowHealth\\Mote", "ARTWORK", 3, true, { 1, 0.89, 0.51 }) end
	burst:Hide()
	function burst.At(t)
		if not t or t < 0 or t >= BURST_TIME then
			if burst:IsShown() then burst:Hide() end
			return false
		end
		local left = 1 - t / BURST_TIME
		burst:Show()
		local wide = 40 + 110 * (1 - left * left)
		burst.ring:SetSize(wide, wide)
		burst.ring:SetAlpha(left)
		local flare = 150 * math.min(1, t * 8) + 30 * t
		burst.flare:SetSize(flare, flare)
		burst.flare:SetAlpha(left * left)
		burst.flare:SetRotation(-t * 0.3)
		for i, mote in ipairs(burst.motes) do
			local at = (i - 1) * 2.4 + 0.3
			local far = 18 + 58 * (1 - left * left) * (0.6 + 0.4 * math.sin((i - 1) * 5))
			local size = 9 + 4 * math.sin((i - 1) * 3)
			mote:SetSize(size, size)
			mote:SetAlpha(math.min(1, left * 1.2))
			mote:SetPoint("CENTER", burst, "CENTER", math.cos(at) * far, -math.sin(at) * far - 30 * t * t)
		end
		return true
	end
	return burst
end
-- In the game: one, on WorldFrame (a killed mob's plate goes at once, the UI may be hidden), at a mark or, with none,
-- over your own head.
local live
function ns.PlayQuestBurst(anchor, scale)
	if not live then
		live = ns.NewQuestBurst(WorldFrame)
		live:SetFrameStrata("MEDIUM")
		ns.SetOnUpdate(live, function(self) self.At(GetTime() - self.since) end)
	end
	live:SetScale(UIParent:GetEffectiveScale() / WorldFrame:GetEffectiveScale() * (scale or 1))
	live:ClearAllPoints()
	-- (Only on a mark that's up: a killed mob's plate is gone, the game gives it to the next mob, and where it was can't
	-- be read (rule all.plate.position-unreadable). Over you then.)
	if not (anchor and ns.Flag(anchor:IsVisible()) == true and pcall(live.SetPoint, live, "CENTER", anchor, "CENTER")) then
		live:ClearAllPoints()
		live:SetPoint("CENTER", WorldFrame, "CENTER", 0, 60)
	end
	live.since, live.anchor = GetTime(), anchor
	live.At(0)
	return live
end
function ns.QuestBurstPlaying() return live and live:IsShown() and live or nil end

-- A quest object's light, its foot at the frame's middle (just over the object). ----------------------------------------
ns.QUEST_OBJECT_LOOKS = {
	{ "light", L["Light"], L["A beam of light down to it."] },
	{ "ring", L["Ring"], L["A ring that spreads over it."] },
	{ "flare", L["Flare"], L["A short flash, then a mark over it."] },
}
local RISING = 8
-- light.Set(look), then light.Draw(t): as it is t seconds in. (Drawn by a loop, not the game's animations, so the page's
-- picture, its tiles and the game can't differ: one object at a time, about 25 set calls a frame for Light, 6 for Ring.)
function ns.NewQuestLight(parent)
	local light = CreateFrame("Frame", nil, parent)
	light:SetSize(1, 1)
	light.glow = Tex(light, T .. "CraftGlow", "BACKGROUND", 1, true, GOLD)
	light.glow:SetSize(54, 34)
	light.glow:SetAlpha(0.6)
	light.ring = Tex(light, T .. "CraftRing", "BACKGROUND", 2, true, GOLD)
	light.ring2 = Tex(light, T .. "CraftRing", "BACKGROUND", 3, true, GOLD)
	light.ring2:SetSize(66, 22)
	light.ring2:SetAlpha(0.9)
	light.star = light:CreateTexture(nil, "BACKGROUND")
	light.star:SetTexture("Interface\\Cooldown\\star4")
	light.star:SetBlendMode("ADD")
	light.star:SetVertexColor(1, 0.82, 0.2)
	light.star:SetSize(110, 110)
	light.star:SetPoint("CENTER", 0, 24)
	light.shaft = light:CreateTexture(nil, "BACKGROUND", nil, 4)
	light.shaft:SetTexture(T .. "QuestShaft")
	light.shaft:SetBlendMode("ADD")
	light.shaft:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
	light.shaft:SetSize(74, 116)
	light.shaft:SetPoint("BOTTOM", light, "CENTER", 0, -4)
	light.motes = {}
	for i = 1, RISING do
		local mote = Tex(light, T .. "LowHealth\\Mote", "ARTWORK", 1, true, { 1, 0.89, 0.51 })
		local size = 6 + 3 * math.sin((i - 1) * 4)
		mote:SetSize(size, size)
		light.motes[i] = mote
	end
	function light.Set(look)
		if light.look == look then return end
		light.look = look
		local ground, up = look ~= "flare", look == "light"
		light.glow:SetShown(ground)
		light.ring:SetShown(look == "ring")
		light.ring2:SetShown(look == "ring")
		light.star:SetShown(look == "flare")
		light.shaft:SetShown(up)
		for _, mote in ipairs(light.motes) do mote:SetShown(up) end
	end
	function light.Draw(t)
		local look = light.look
		if look == "flare" then
			light.star:SetAlpha(0.72 + 0.28 * math.sin(t * 3.5))
		elseif look == "ring" then
			local p = t * 0.45 % 1
			local wide = 62 + 58 * p
			light.ring:SetSize(wide, wide * 0.34)
			light.ring:SetAlpha(1 - p)
		else
			light.shaft:SetAlpha(0.7 + 0.1 * math.sin(t * 1.6))
			for i, mote in ipairs(light.motes) do
				local q = (t * 0.22 + (i - 1) * 0.127) % 1
				mote:SetPoint("CENTER", light, "CENTER", math.sin((i - 1) * 2.7 + q * 3) * 14, 92 - q * 88) -- (down it)
				mote:SetAlpha(math.sin(q * math.pi))
			end
		end
	end
	-- Quest Sense's wave reaches it: s seconds after (nil: no more of it). Light's beam comes down to it from above; a flash
	-- and a ring for each look.
	function light.Answer(s)
		if s and s >= 0.5 then s = nil end
		if not s and not light.hit then return s end
		if not light.hit then
			light.hit = Tex(light, T .. "CraftRing", "BACKGROUND", 5, true, GOLD)
			light.flash = Tex(light, T .. "CraftFlare", "BACKGROUND", 6, true, { 1, 0.91, 0.59 })
			light.flash:SetSize(110, 72)
		end
		light.hit:SetShown(s ~= nil)
		light.flash:SetShown(s ~= nil)
		local up = s and (1 - math.min(1, s / 0.3)) ^ 3 or 0
		light.shaft:SetPoint("BOTTOM", light, "CENTER", 0, -4 + 90 * up)
		if s then
			local wide = 40 + 154 * (1 - (1 - s / 0.5) ^ 3)
			light.hit:SetSize(wide, wide * 0.34)
			light.hit:SetAlpha(1 - s / 0.5)
			light.flash:SetAlpha(1 - s / 0.5)
		end
		return s
	end
	light.Set("light")
	return light
end
end) -- (ns.Module "visions")

-- /cine debug themestwo: Themes 2.0's art (Dev/ThemesTwo.lua) in the game. Nothing to do: out of a fight, it draws
-- and takes screenshots. A kit test (Dev/TestKit.lua). Steps:
--   1 files   every file the themes name: the client's id for it (a missing one can't be told by SetTexture's
--             answer, rule any.texture.settexture-missing-not-false: the shots decide)
--   2 board   every theme's art on a dark board of ours, no player frame: does each picture draw at all
--   3 frame   each theme on your real player frame, the game's own look put on it for the run
--   4 honor   Honor on your player frame: the game's frame in steel, faded, the game's look back
--   5 others  Honor's target, pet and party frames on a board of ours beside the game's own art: each band, an elite, a small mob, one offline, half faded
--   (6 to 19 use Edit Mode: opened once, left open between them, closed after the last one the run takes)
--   6 editmode the game's real target, pet and party frames, which Edit Mode shows with you in them: one click, then None
--   7 warlockpet the horned skull beside a pet frame that is up: your own pet, or the one Edit Mode shows, and your buffs
--   8 druidpet, 9 paladinpet, 10 magepet, 11 hunterpet the same for the Druid, the Paladin, the Mage and the Hunter (the pet frame stays the game's bronze)
--   12 priestpet the same for the Priest: its right tassel and scroll come near the pet frame's face
--   13 shamanpet, 14 roguepet, 15 evokerpet, 16 monkpet the same for what hangs under these four
--   17 warriorpet, 18 deathknightpet, 19 demonhunterpet the same for these three
--   20 target  your real target frame with you in it: one click, then None
--   21 bar     Honor's steel on your real action bar 1, a button held down, then None; what a block in a fight would come from
--   22 page    the Dev hub's Themes 2.0 page: every tile clicked, the sliders, Reset and None, nothing overlapping
--   23 small   Honor's target of target and party pet on a board, beside the game's
--   24 panels  the rest of the screen in steel: bars, minimap, cast bar, bags, a window, a tooltip; then None, every color back
--   25 warrior  the helmet and its sword on your player frame: beside the game's, faded, low, a long name, what it meets, what it costs, None
--   26 warriortile its tile on the page, clicked
--   27 warriorfight a few seconds of a real fight with it on: one easy mob, then None
--   28 warlock  the horned skull on your player frame: as the Warrior's, and which of its parts meets what
--   29 warlocktile its tile on the page, clicked
--   30 druid, 31 druidtile  the same two for the Druid, the moon between two antlers
--   32 paladin, 33 paladintile  the same two for the Paladin, a lion's head and two swords, and the room they have at the screen's top
--   34 mage, 35 magetile  the same two for the Mage, a spellbook under an eye, and what the screen's top cuts off it
--   36 hunter, 37 huntertile  the same two for the Hunter, a stag's skull, tall antlers
--   38 shaman, 39 shamantile, 40 rogue, 41 roguetile, 42 priest, 43 priesttile  the same two for the user's Shaman, Rogue and Priest
--   44 evoker, 45 evokertile, 46 monk, 47 monktile  the same two for the Evoker and the Monk
--   48 deathknight, 49 deathknighttile, 50 demonhunter, 51 demonhuntertile  the same two for the Death Knight (its ring isn't where the game's is) and the Demon Hunter
--   and: creatures (one creature targeted: every rank and side, a target of target), littles (the small frames on a board: hands off)
-- Your style is put back at the end (the kit's undo). Into CinematicDB.themesTwoTestLog. Dev copy only.
local ADDON_NAME, ns = ...
local Steps = ns.TestSteps

local function Rect(region)
	local l, b, w, h = Steps.Num(region:GetLeft()), Steps.Num(region:GetBottom()), Steps.Num(region:GetWidth()), Steps.Num(region:GetHeight())
	return ("left %s bottom %s, %s x %s"):format(Steps.Show(l), Steps.Show(b), Steps.Show(w), Steps.Show(h))
end

-- Stand-ins for the game's frames, with Honor on them: the board, Game(kind, x, y) the game's look, One(...) ours, and all of ours.
local function Board(wide, high)
	local Honor = ns.ThemesTwoHonor
	local board = CreateFrame("Frame", nil, UIParent)
	board:SetSize(wide, high)
	board:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	board:SetFrameStrata("HIGH")
	-- (The game's frames can't be put up without a target, a pet or a party, so stand-ins: its own art, places and
	-- sizes, from Forever's Camelot/TargetFrame.lua, PetFrame.lua and PartyMemberFrame.lua. x, y, wide, high; no size: the art's.)
	local TARGET, SMALL = "UI-HUD-UnitFrame-Target-PortraitOn", "UI-HUD-UnitFrame-TargetofTarget-PortraitOn"
	local PARTY = "UI-HUD-UnitFrame-Party-PortraitOn"
	local kinds = {
		target = { 232, 100, face = { nil, 148, 19, 58, 58 }, frame = { TARGET }, dragon = { TARGET .. "-Boss-Gold", right = { 0, 1 } },
			health = { TARGET .. "-Bar-Health", 21, 41, 126, 20 }, healthCut = { TARGET .. "-Bar-Health-Mask", 20, 35 },
			power = { TARGET .. "-Bar-Mana", 17, 60, 134, 10 }, powerCut = { TARGET .. "-Bar-Mana-Mask", -44, 57 },
			disc = { "UI-HUD-UnitFrame-SmallCircle", corner = { -13, 7 } } },
		pet = { 120, 49, face = { nil, 5, 5, 37, 37 }, frame = { SMALL }, health = { SMALL .. "-Bar-Health", 45, 17.5, 70, 11 },
			healthCut = { PARTY .. "-Bar-Health-Mask", 17, 14.5 }, power = { SMALL .. "-Bar-Mana", 42, 29.5, 77, 7 },
			powerCut = { PARTY .. "-Bar-Mana-Mask", 15, 25.5 } },
		party = { 120, 53, face = { nil, 7, 6, 37, 37 }, frame = { PARTY, 1, 2 }, health = { PARTY .. "-Bar-Health", 47, 20, 70, 10 },
			healthCut = { PARTY .. "-Bar-Health-Mask", 17, 17 }, power = { PARTY .. "-Bar-Mana", 44, 31, 74, 7 },
			powerCut = { PARTY .. "-Bar-Mana-Mask", 16, 26 } },
		-- (The party's frame at half its size, no mask on its bar.)
		partypet = { 64, 23, face = { nil, 3, 3, 18, 18 }, frame = { PARTY, 0, 1, scale = 0.5 }, health = { PARTY .. "-Bar-Health", 21.5, 9, 35.5, 5 } },
	}
	kinds.tot = kinds.pet -- (Camelot/TargetFrame.lua puts a target of target's bars where the pet's are)
	local function Game(key, x, y, shape)
		local kind, live = kinds[key], {}
		local host = CreateFrame("Frame", nil, board)
		host:SetSize(kind[1], kind[2])
		host:SetPoint("TOPLEFT", x, -y)
		for name, part in pairs(kind) do
			if type(part) == "table" then
				local mask = name:find("Cut")
				local tex = mask and host:CreateMaskTexture() or host:CreateTexture(nil, name == "face" and "BACKGROUND" or name == "frame" and "BORDER" or "ARTWORK")
				local atlas = name == "frame" and shape or part[1]
				if mask then tex:SetAtlas(atlas, true, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				elseif atlas then tex:SetAtlas(atlas, not part[4]) end
				if part.scale then tex:SetScale(part.scale) end
				if part[4] then tex:SetSize(part[4], part[5]) end
				if part.right then tex:SetPoint("TOPRIGHT", part.right[1], part.right[2])
				elseif part.corner then tex:SetPoint("BOTTOMRIGHT", part.corner[1], part.corner[2])
				elseif part[2] then tex:SetPoint("TOPLEFT", part[2], -part[3])
				else tex:SetPoint("CENTER") end
				live[name] = tex
			end
		end
		if live.healthCut then live.health:AddMaskTexture(live.healthCut) end
		if live.power then live.power:AddMaskTexture(live.powerCut) end
		if live.dragon then live.dragon:Hide() end
		live.level = live.disc
		return host, live
	end
	local ours = {}
	local function One(key, x, y, health, power, band, shape, elite)
		local host, live = Game(key, x, y, shape)
		if elite then live.dragon:Show() end
		if shape then live.power:Hide() end
		for name, part in pairs(live) do if not name:find("Cut") then part:SetAlpha(0) end end
		local o = Honor.Make(key, host, "player", live)
		Honor.Refresh(o)
		o.f.health:SetMinMaxValues(0, 1)
		o.f.health:SetValue(health)
		if o.f.power then
			o.f.power:SetMinMaxValues(0, 1)
			o.f.power:SetValue(power)
		end
		if band then Honor.Band(o.f, band) end
		ours[#ours + 1] = o.f
		return o.f, live
	end
	return board, Game, One, ours
end

-- A class's own frame's parts, for what they meet: x, y down from your frame's top left, wide, high (the art's units, in points).
local PARTS = {
	warlock = { ["left horn"] = { -3.8, 4.1, 27.7, 28.7 }, ["right horn"] = { 86.1, 4.1, 27.2, 28.7 }, skull = { 21.1, 0.6, 66.9, 33.5 }, ["left wing"] = { 5.4, 40.4, 49.2, 66 },
		["right wing"] = { 58.4, 40.4, 44, 66 }, chain = { 47.9, 87.2, 16.8, 18.2 }, plate = { 88, 15, 133.5, 60.4 }, hook = { 200.9, 54.7, 25.2, 23.3 } },
	druid = { antler = { -1.8, -16.4, 37.3, 41.5 }, ["right antler"] = { 71.8, -16.4, 37.3, 40.5 }, moon = { 34.5, -24.1, 38.2, 52 }, bark = { -4.7, 27, 25.8, 36.9 },
		leaves = { 24, 71.9, 65, 24.9 }, ["leaves' tip"] = { 37.4, 96.8, 36.3, 16.3 }, plate = { 84.2, 20.3, 133.9, 52 }, ["its end"] = { 208.5, 26.1, 15.3, 25.8 } },
	paladin = { swords = { 14, -15.4, 79.5, 14.6 }, lion = { 30.7, -13.5, 45.7, 41.3 }, mane = { -1.2, 3.1, 31.8, 68.7 }, ["right mane"] = { 76.6, -0.7, 30.7, 32.3 },
		cloth = { 7, 71.9, 72.9, 28 }, ["right cloth"] = { 79.9, 71.9, 21, 12 }, ["its hem"] = { 79.9, 83.9, 17.7, 16 }, tails = { 27.8, 99.9, 51.6, 19.6 },
		plate = { 107.2, 20.4, 119.8, 49.3 } },
	mage = { eye = { 35, -8.3, 37.3, 27.5 }, crystals = { 23.5, 0.9, 11.5, 14.9 }, ["right crystals"] = { 74, 1.1, 8.1, 12.4 }, book = { -0.9, 10.7, 44.9, 74.9 },
		["right pages"] = { 72.6, 10.2, 32.6, 9.9 }, ["right cover"] = { 82.2, 69, 25.2, 10.9 }, ring = { 44, 71.9, 38.2, 13.4 }, ribbon = { 31.6, 85.6, 10.6, 14.1 },
		plate = { 84.1, 19.1, 120.6, 51.3 }, ["right end"] = { 203.7, 27.8, 24.9, 43 } },
	hunter = { antlers = { -0.9, -27.9, 110, 32.9 }, gun = { 14.4, 5, 79.4, 18.2 }, blade = { -4.1, 9.8, 31, 32.5 }, fur = { 12.1, 40.4, 14.7, 23.9 },
		["left tooth"] = { 20.7, 84.4, 16.6, 22.9 }, arrow = { 48.8, 84.4, 9.6, 33.1 }, ["right tooth"] = { 70.8, 71, 16.8, 36.3 }, plate = { 88, 20.3, 132, 51.1 },
		arrowhead = { 210.4, 41.4, 17.6, 14.3 } },
	warrior = { sword = { 46.7, -32.1, 14.5, 25.6 }, helmet = { 34.5, -10.3, 39.2, 43 }, fires = { 21.1, -17, 65.4, 32.5 }, shoulder = { -4.9, 10.8, 41.7, 46.3 },
		["right shield"] = { 73.1, 19.4, 23.5, 25.8 }, chains = { 27.8, 76.7, 53, 26.2 }, ["sword's point"] = { 45, 85, 17.8, 19.9 }, plate = { 88, 17.8, 140.6, 55.7 } },
	shaman = { head = { 29.7, -26.5, 47.8, 29.6 }, ["left shoulder"] = { -1.8, -17.9, 30.6, 51.6 }, ["right shoulder"] = { 78.5, -17.9, 29.6, 51.6 }, gems = { 5.8, 35.6, 15.3, 24.9 },
		["left blade"] = { 2.9, 60.5, 44.9, 37.3 }, ["right blade"] = { 56.5, 60.5, 44.9, 37.3 }, feathers = { 35.4, 87.2, 35.4, 21 }, plate = { 88, 15.5, 132.9, 57.9 },
		hammer = { 199, 10.4, 26.8, 28.1 } },
	rogue = { hood = { 29.7, -16.4, 48.8, 38.6 }, ["left blade"] = { -2.8, -10.7, 29.6, 41.5 }, ["right blade"] = { 80.4, -10.7, 30, 41.5 }, dagger = { -2.8, 31.4, 23.9, 19.1 },
		["lower blade"] = { -1.5, 77.7, 28.3, 26.8 }, ["right lower blade"] = { 76.6, 71.9, 32.5, 32.5 }, key = { 64.1, 81.5, 10.1, 20.1 }, strap = { 36.8, 81.5, 7.3, 18.2 },
		plate = { 86.1, 20.3, 132, 52.6 } },
	priest = { halo = { 44.5, -21.9, 18.5, 5.4 }, head = { 35.3, -15.1, 37.3, 45.4 }, wing = { -4.5, -13.1, 39.8, 63.9 }, ["wing's tip"] = { -4.2, 50.8, 20.4, 32.8 },
		["right wing"] = { 72.6, -13.1, 33, 33.4 }, ["left tassel"] = { 20.4, 85.6, 10.3, 17.2 }, banners = { 30.6, 79.5, 45.8, 36 }, ["right scroll"] = { 76.5, 67.1, 14.3, 14.8 },
		["right tassel"] = { 76.5, 81.9, 10.4, 21.1 }, plate = { 83.3, 18.3, 127.1, 50.2 }, staff = { 202.3, 24.8, 17.6, 48.9 } },
	evoker = { mask = { 31.6, -20.8, 44.9, 41.1 }, wing = { -2.8, 2.7, 34.4, 69.6 }, ["right wing"] = { 76.6, 2.7, 31.6, 18.6 }, ["left cloth"] = { 30.7, 79.6, 8.6, 24.3 },
		["right cloth"] = { 68.5, 77.7, 9, 26.2 }, point = { 42.1, 83.4, 23.9, 11.9 }, plate = { 84.2, 20.3, 132, 47 }, claw = { 191.3, 15.5, 30.6, 27.7 } },
	monk = { crest = { 20.1, -14.5, 68.8, 36.7 }, feathers = { -2.8, -3.6, 43, 44 }, ["right feathers"] = { 68.9, -3.6, 44, 25.8 }, ["left staff"] = { -5.3, 4.1, 26.4, 26.8 },
		["right staff"] = { 88, 2.7, 30.2, 29.1 }, cord = { 6.8, 28, 12.4, 42.5 }, ["staff's foot"] = { 5.4, 73.9, 15.7, 17.2 }, ["right staff's foot"] = { 83.3, 71, 20.5, 20.1 },
		tassel = { 47.9, 73.9, 13, 34.8 }, plate = { 88, 19, 136.2, 57.4 } },
	deathknight = { crown = { 20.1, -8.8, 76.5, 36.7 }, ["left spikes"] = { -1.5, 19.4, 35, 41.1 }, level = { 15.4, 56.6, 29.1, 31.2 }, point = { 44.1, 66.2, 38.2, 25.2 },
		plate = { 86.1, 20.3, 110.9, 53.5 }, ["right spikes"] = { 183.7, 23.8, 41.5, 42.5 } },
	demonhunter = { horns = { 24, -27.1, 58.7, 45.5 }, ["upper blade"] = { -5.3, -9.3, 44.6, 39.2 }, ["second blade"] = { 69.9, -8.4, 40.7, 28.3 }, bands = { 2.9, 29.9, 24.9, 31.6 }, ["lower blade"] = { 1.6, 60.5, 36.3, 46.5 },
		belt = { 36.8, 77.7, 35.2, 27.2 }, ["belt's tip"] = { 47.9, 104.8, 11.5, 16.4 }, plate = { 86.1, 19.5, 133.3, 48 } },
}
-- What of the game's lies under or over it (its place on screen; a pet's or a target's even while hidden).
local function Meets(r, mine)
	local host, s = _G.PlayerFrame, Steps.Num(mine:GetEffectiveScale()) or 1
	local left, top = Steps.Num(host:GetLeft()), Steps.Num(host:GetTop())
	if not (left and top) then return r:Log("your frame has no plain place") end
	local parts, met = PARTS[mine.look.key] or { picture = mine.look.art }, {}
	local function One(name, other)
		if not (other and other.GetLeft) then return end
		local e, f, g, h = Steps.Num(other:GetLeft()), Steps.Num(other:GetRight()), Steps.Num(other:GetBottom()), Steps.Num(other:GetTop())
		if not (e and f and g and h) then return r:Log(name .. ": no plain place") end
		local t = Steps.Num(other:GetEffectiveScale()) or 1
		local said = {}
		for part, box in pairs(parts) do
			local x, y = left + box[1], top - box[2]
			local wide = math.min((x + box[3]) * s, f * t) - math.max(x * s, e * t)
			local high = math.min(y * s, h * t) - math.max((y - box[4]) * s, g * t)
			if wide > 0 and high > 0 then said[#said + 1] = ("meets the %s, %.1f x %.1f"):format(part, wide / s, high / s)
				-- (A game frame's box has a few empty points round its art: a touch of 2 isn't one.)
				-- (The pet's face is round: a part up in its box's top left corner, outside the ring, touches nothing. Its middle
				-- is 24.7, 23.2 in, 20.6 to its edge: measured on qa2ef's shot.)
				local across, down = (x + box[3]) - e * t / s, h * t / s - (y - box[4])
				local corner = name == "pet frame" and across < 24.7 and down < 23.2 and math.sqrt((24.7 - across) ^ 2 + (23.2 - down) ^ 2) > 20.6
				if corner then said[#said] = said[#said] .. " (its empty corner, outside the ring)"
				elseif wide / s > 2 and high / s > 2 then met[name] = true end
			end
		end
		r:Log(("%s: shown %s, at %.0f, %.0f from your frame's top left, %.0f x %.0f: %s"):format(name, tostring(other:IsVisible()), e * t / s - left,
			top - h * t / s, (f - e) * t / s, (h - g) * t / s, #said > 0 and table.concat(said, "; ") or "clear of it"))
		met[name] = met[name] or false
	end
	for name, frame in pairs({ ["pet frame"] = _G.PetFrame, ["target frame"] = _G.TargetFrame, buffs = _G.BuffFrame, debuffs = _G.DebuffFrame,
		["cast bar"] = _G.PlayerCastingBarFrame, ["what hangs under your frame"] = _G.PlayerBottomManagedFrameContainer, minimap = _G.MinimapCluster }) do One(name, frame) end
	-- (A class's own bar, shards or totems: whatever is up in there.)
	local under = _G.PlayerBottomManagedFrameContainer
	local inside = under and under.BottomManagedLayoutContainer
	for _, at in pairs({ under, inside }) do
		for _, child in ipairs({ at:GetChildren() }) do
			if child:IsVisible() and child ~= _G.PetFrame and child ~= inside then One(tostring(child:GetName()) .. " under your frame", child) end
		end
	end
	return met
end

-- A class's frame on your own: beside the game's, faded, low, a long name, what it costs, None.
local function OnYou(r, key, Theme)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Sleep(1)
	local frame = _G.PlayerFrame
	r:Shot("the game's frame", { behind = frame, pad = 60 })
	CinematicDB.devThemesTwo = { theme = key, tune = {} }
	local ok, why = ns.ApplyThemesTwo()
	local mine, on, own = Theme.State()
	if not (ok and on) then return r:Fail(key .. " didn't go on: " .. tostring(why)) end
	r:Sleep(0.5)
	-- (Its fade reads nil or secret once CineMode has faded it, rule forever.alpha.secret-sticks: the shot shows it then.)
	local alpha = Steps.Num(frame:GetEffectiveAlpha())
	r:Log("your frame's fade reads " .. Steps.Show(frame:GetEffectiveAlpha()))
	r:Verdict(mine:IsVisible() and (alpha == nil or alpha > 0.9), "its picture is on, and your frame isn't faded")
	r:Verdict((Steps.Gap(frame:GetHitRectInsets(), 6) or 9) < 0.01, "the click area is the game's own")
	r:Log(("picture %s; health %s; power %s; file %s at %s screen pixels a point; level %d, the game's icons %d"):format(Rect(mine.art),
		Rect(mine.health), Rect(mine.power), mine.picture, Steps.Show(ns.ThemesTwoHonor.Dots(mine)), mine:GetFrameLevel(),
		frame.PlayerFrameContent.PlayerFrameContentContextual:GetFrameLevel()))
	local nameWide, room = Steps.Num(mine.name:GetStringWidth()), Steps.Num(mine.name:GetWidth())
	r:Log(("name %s wide of %s at size %s; font %s"):format(Steps.Show(nameWide), Steps.Show(room), tostring(mine.nameSize), tostring((mine.name:GetFont()))))
	r:Verdict(nameWide and room and (nameWide <= room or mine.nameSize == 8.5), "your name fits its panel, or is at its smallest")
	local power, token = UnitPowerType("player")
	local second = _G.AlternatePowerBar
	r:Log(("power %s %s, a second bar %s (not on it yet)"):format(tostring(power), tostring(token), tostring(second and second:IsShown())))
	Meets(r, mine)
	-- (Art over your frame's top, the Druid's antlers: is there room for it on your screen?)
	local top, edge = Steps.Num(mine.art:GetTop()), Steps.Num(UIParent:GetTop())
	local s, t = Steps.Num(mine:GetEffectiveScale()), Steps.Num(UIParent:GetEffectiveScale())
	r:Log("its top is " .. Steps.Show(top and edge and s and t and (edge * t - top * s) / s) .. " points under the screen's edge")
	r:Shot(key, { behind = frame, pad = 60 })
	r:Shot(key .. " over the world")
	for _, alpha in ipairs({ 0.5, 0.2 }) do
		frame:SetAlpha(alpha)
		r:Shot(("%s faded to %d%%"):format(key, alpha * 100), { behind = frame, pad = 60 })
	end
	frame:SetAlpha(1)
	local function Set(health, amount, name)
		for bar, value in pairs({ [mine.health] = health, [mine.power] = amount }) do
			bar:SetMinMaxValues(0, 1)
			bar:SetValue(value)
		end
		if name then
			mine.name:SetText(name)
			Theme.FitName(mine)
		end
	end
	Set(0.55, 0.3, "Longestname Verylongsurname")
	ns.ThemesTwoHonor.Level(own, 60)
	local gray = mine.power:GetStatusBarTexture()
	mine.power:SetStatusBarColor(0.64, 0, 0) -- (rage, as on a warrior)
	r:Log("the power bar's fill " .. Steps.Show(gray:GetWidth()))
	r:Shot(key .. ", rage and a long name", { behind = frame, pad = 60 })
	Set(0.1, 0)
	r:Shot(key .. " at 10%, no rage", { behind = frame, pad = 60 })
	ns.ThemesTwoHonor.Refresh(own)
	-- What it costs (out of a fight; the calls are the same in one).
	local function Cost(what, times, fn)
		local began = debugprofilestop()
		for _ = 1, times do fn() end
		r:Log(("cost: %s %.4f ms each"):format(what, (debugprofilestop() - began) / times))
	end
	Cost("a health event", 500, function() ns.ThemesTwoHonor.Health(own) end)
	Cost("a power event", 500, function() ns.ThemesTwoHonor.Power(own) end)
	Cost("everything anew", 50, function() ns.ThemesTwoHonor.Refresh(own) end)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(not mine:IsShown() and not own.events:IsEventRegistered("UNIT_HEALTH"), "None: its picture is hidden, its events let go")
	r:Shot(key .. " off, the game's frame", { behind = frame, pad = 60 })
end

-- The nine classes whose pieces make_class_moves.py writes: all of them play and have their picture; everything held still at some moments of
-- its round (seconds after all began together, so a shot can be laid beside make_class_moves.py's own drawing of it); over the world, half
-- faded, hidden and back, None; what a frame costs.
local function PiecesMove(r, key, Theme, moments, coarse) -- (coarse: a moment to hold in SD too)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = { theme = key, tune = {} }
	local began = debugprofilestop()
	local ok, why = ns.ApplyThemesTwo()
	r:Log(("put on in %.2f ms"):format(debugprofilestop() - began))
	local mine, on = Theme.State()
	if not (ok and on) then return r:Fail(key .. " didn't go on: " .. tostring(why)) end
	local frame, all, none = _G.PlayerFrame, #mine.burning, {}
	local function Playing()
		local n = 0
		for _, one in ipairs(mine.burning) do if one[1]:IsPlaying() then n = n + 1 end end
		return n
	end
	r:Sleep(0.5)
	r:Verdict(all > 0 and Playing() == all, ("everything that moves is playing (%d of %d, on %d pictures)"):format(Playing(), all, #mine.flames))
	for _, piece in ipairs(mine.flames) do if not piece:GetTexture() then none[#none + 1] = piece.file end end
	r:Verdict(#none == 0, "every piece has its picture" .. (#none > 0 and ", not: " .. table.concat(none, ", ") or ""))
	for _, at in ipairs(moments) do
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		local from, frames, before = GetTime(), 0, GetTime()
		mine.Burn()
		while GetTime() - from < at and frames < 9000 do -- (a cap, not a check of the time: that one ended every wait at once, qeaf1)
			before = GetTime()
			r:Sleep(0)
			frames = frames + 1
		end
		local held = GetTime() - from
		for _, one in ipairs(mine.burning) do one[1]:Pause() end
		-- (The first frame past its moment: how late is that frame's own length, 0.05 s at 20 a second, q7509.)
		r:Verdict(held >= at and before - from <= at, ("held at %.3f s, asked %.2f"):format(held, at))
		r:Shot(("%s held at %.2f s"):format(key, at), { behind = frame, pad = 60 })
	end
	if coarse then
		local was, wrong = ns.ClassSD(), {}
		ns.SetClassSD(true)
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		mine.Burn()
		r:Sleep(coarse)
		for _, one in ipairs(mine.burning) do one[1]:Pause() end
		for _, piece in ipairs(mine.flames) do if not piece:GetTexture() then wrong[#wrong + 1] = piece.file end end
		r:Verdict(ns.ClassSD() and mine.picture:find("SD$") ~= nil and #wrong == 0, "SD: its picture and every piece's " .. table.concat(wrong, ", "))
		r:Shot(("%s in SD, held at about %.2f s"):format(key, coarse), { behind = frame, pad = 60 })
		ns.SetClassSD(was)
		-- (The empty part of both bars, over the world: see-through as the game's.)
		for bar, value in pairs({ [mine.health] = 0.4, [mine.power] = 0 }) do
			bar:SetMinMaxValues(0, 1)
			bar:SetValue(value)
		end
		r:Shot(key .. ", health at 40% and no power, over the world")
		ns.ThemesTwoHonor.Refresh((select(3, Theme.State())))
	end
	for _, one in ipairs(mine.burning) do one[1]:Stop() end
	mine.Burn()
	if r:Proven("qeaf1 (2026-12-28): " .. key .. " over the world, at 50%, stops and starts, nothing to measure in a frame's time, None") then
		CinematicDB.devThemesTwo = {}
		return ns.ApplyThemesTwo()
	end
	r:Shot(key .. " moving, over the world")
	frame:SetAlpha(0.5)
	r:Shot(key .. " moving, your frame faded to 50%", { behind = frame, pad = 60 })
	frame:SetAlpha(1)
	mine:Hide()
	r:Sleep(0.1)
	r:Verdict(Playing() == 0, "hidden: nothing plays")
	-- (A frame's time without what moves and with it, in turns.)
	local function Frames(seconds)
		local start, n = GetTime(), 0
		while GetTime() - start < seconds and n < 2000 do
			r:Sleep(0)
			n = n + 1
		end
		return 1000 * (GetTime() - start) / math.max(n, 1)
	end
	mine:Show()
	r:Sleep(0.2)
	r:Verdict(Playing() == all, "shown again: it plays again")
	local with, without = 0, 0
	for _ = 1, 3 do
		with = with + Frames(1) / 3
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		without = without + Frames(1) / 3
		mine.Burn()
	end
	r:Log(("a frame: %.3f ms with what moves, %.3f without"):format(with, without))
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(not mine:IsShown() and Playing() == 0, "None: hidden, nothing plays")
end

-- Your target and focus (you, both: one click): your class's frame flipped on each, the game's see-through, the texts yours; then every
-- class in turn on your target, over your buffs and your target's target; none of ours; half faded; None.
local function AimAtYou(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	local Targets, target, focus = ns.ThemesTwoTargets, _G.TargetFrame, _G.FocusFrame
	local function Both() return UnitIsUnit("target", "player") and UnitIsUnit("focus", "player") end
	if not Both() then r:WaitFor("Target and focus yourself", { check = Both, buttons = { { kind = "targetfocus" } } }) end
	r:Sleep(0.5)
	r:Shot("target, the game's", { behind = target, pad = 70 })
	local content, contextual = target.TargetFrameContent.TargetFrameContentMain, target.TargetFrameContent.TargetFrameContentContextual
	-- (An alpha the game keeps secret says nothing: the shot does. Rule forever.alpha.secret-sticks.)
	local function Game(want)
		local one, two = Steps.Num(target.TargetFrameContainer:GetAlpha()), Steps.Num(content:GetAlpha())
		r:Log(("the game's target frame: alpha %s, %s"):format(Steps.Show(one), Steps.Show(two)))
		return (one == nil or one == want) and (two == nil or two == want)
	end
	local _, class = UnitClass("player")
	CinematicDB.devThemesTwo = { theme = class:lower(), tune = {} }
	local began = debugprofilestop()
	local ok, why = ns.ApplyThemesTwo()
	r:Log(("yours, target and focus put on in %.2f ms"):format(debugprofilestop() - began))
	if not ok then return r:Fail("your class didn't go on: " .. tostring(why)) end
	r:Sleep(0.5)
	for key, host in pairs({ target = target, focus = focus }) do
		local f, on, o = Targets.State(key)
		r:Verdict(on and f and f:IsVisible() and o.look.key == class:lower(), key .. ": your class's frame is on it")
		if f then
			r:Log(("%s: art %s; file %s; level %d, its icons %d; scale %s"):format(key, Rect(f.art), tostring(f.picture), f:GetFrameLevel(),
				host.TargetFrameContent.TargetFrameContentContextual:GetFrameLevel(), Steps.Show(host:GetScale())))
			r:Verdict(f.name:GetText() ~= nil and f.level:GetText() == tostring(UnitLevel("player")), key .. ": your name and level")
		end
	end
	r:Verdict(Game(0), "the game's target frame is see-through")
	r:Verdict((Steps.Num(contextual:GetAlpha()) or 0) > 0, "its icons and buffs stay")
	r:Shot("target and focus, your class, over the world")
	r:Shot("focus, your class", { behind = focus, pad = 70 })
	-- (The game hides a target of target while you're the target: its own art drawn in its place, for the shots.)
	local tot = target.totFrame
	local stand = CreateFrame("Frame", nil, target)
	stand:SetFrameLevel(tot:GetFrameLevel())
	local function Copy(part, file, r1, g1, b1)
		local copy = stand:CreateTexture(nil, file and "ARTWORK" or "BACKGROUND")
		copy:SetAllPoints(part)
		if file then copy:SetAtlas(file) elseif r1 then copy:SetColorTexture(r1, g1, b1) else SetPortraitTexture(copy, "player") end
	end
	Copy(tot.HealthBar, nil, 0.2, 0.6, 0.15)
	Copy(tot.ManaBar, nil, 0.1, 0.25, 0.7)
	Copy(tot.Portrait)
	Copy(tot.FrameTexture, tot.FrameTexture:GetAtlas() or "UI-HUD-UnitFrame-TargetofTarget-PortraitOn")
	r:Log(("target of target: %s; level %s; its art %s"):format(Rect(tot), tostring(tot:GetFrameLevel()), tostring(tot.FrameTexture:GetAtlas())))
	local slow, wrong = 0, {}
	for _, key in ipairs({ "WARRIOR", "WARLOCK", "DRUID", "PALADIN", "MAGE", "HUNTER", "SHAMAN", "ROGUE", "PRIEST", "EVOKER", "MONK", "DEATHKNIGHT", "DEMONHUNTER" }) do
		-- (Yours too: every class's bars are new.)
		CinematicDB.devThemesTwo = { theme = key:lower(), tune = {} }
		ns.ApplyThemesTwo()
		began = debugprofilestop()
		Targets.Pretend(key)
		slow = math.max(slow, debugprofilestop() - began)
		local f = Targets.State("target")
		if not (f and f:IsVisible() and f.look.key == key:lower() and f.art:GetTexture()) then wrong[#wrong + 1] = key end
		r:Sleep(0.1)
		r:Shot(key:lower() .. ", yours and the target", { behind = { _G.PlayerFrame, target }, pad = 70 })
	end
	-- (Not full: where the fill ends, on both. The next event puts the real numbers back.)
	for _, f in ipairs({ (Targets.State("target")), (ns.ThemesTwoDemonHunter.State()) }) do
		for _, bar in ipairs({ f.health, f.power }) do
			bar:SetMinMaxValues(0, 100)
			bar:SetValue(60)
		end
	end
	r:Shot("demonhunter at 60%", { behind = { _G.PlayerFrame, target }, pad = 70 })
	r:Verdict(#wrong == 0, "every class goes on your target " .. table.concat(wrong, ", "))
	began = debugprofilestop()
	for _ = 1, 20 do
		Targets.Pretend("MAGE")
		Targets.Pretend("ROGUE")
	end
	r:Log(("a class's first time on both: %.2f ms at most; a change after that: %.3f ms"):format(slow, (debugprofilestop() - began) / 40))
	target:SetAlpha(0.5)
	r:Shot("target rogue, faded to 50%", { behind = target, pad = 70 })
	target:SetAlpha(1)
	Targets.Pretend(false)
	stand:Hide()
	r:Verdict(Targets.State("target") == nil and Game(1), "none of ours: the game's own frame, whole")
	r:Shot("target, none of ours", { behind = target, pad = 70 })
	Targets.Pretend(nil)
	r:Verdict(Targets.State("target") ~= nil, "and back on you: your class again")
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(Targets.State("target") == nil and Game(1), "None: the game's target frame is back")
	r:Shot("target, None", { behind = target, pad = 70 })
end

-- A creature as your target (one click, any): its own rank and side first, then every rank and side on it; faded; None.
local function AimAtCreature(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets, target = ns.ThemesTwoTargets, _G.TargetFrame
	local function One() return UnitExists("target") and not UnitPlayerControlled("target") end
	if not One() then r:WaitFor("Target any creature or villager near you", { check = One }) end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Sleep(0.5)
	r:Shot("creature, the game's", { behind = target, pad = 70 })
	local _, class = UnitClass("player")
	CinematicDB.devThemesTwo = { theme = class:lower(), tune = {} }
	ns.ApplyThemesTwo()
	r:Sleep(0.5)
	local rank, how, level = UnitClassification("target"), UnitReaction("target", "player"), UnitLevel("target")
	r:Log(("the creature: rank %s, reaction %s, level %s, tapped %s"):format(Steps.Show(rank), Steps.Show(how), Steps.Show(level), Steps.Show(UnitIsTapDenied("target"))))
	local f, _, o = Targets.State("target")
	if not f then return r:Fail("no creature frame on it") end
	r:Log(("art %s; file %s; side %s; skull %s"):format(Rect(f.art), tostring(f.picture), tostring(f.side), tostring(f.skull and f.skull:IsShown())))
	r:Verdict((o.look.creature or o.look.key == class:lower()) and f:IsVisible(), "its own rank's frame is on it, a normal one your look")
	local one, two = Steps.Num(target.TargetFrameContainer:GetAlpha()), Steps.Num(target.TargetFrameContent.TargetFrameContentMain:GetAlpha())
	r:Verdict((one == nil or one == 0) and (two == nil or two == 0), "the game's target frame is see-through")
	r:Shot("creature, its own rank", { behind = target, pad = 70 })
	r:Shot("creature, its own rank, over the world")
	local most = UnitPowerMax("target")
	r:Log(("its most power: secret %s, a number to add with %s; what ours says: %s"):format(tostring(issecretvalue and issecretvalue(most)), Steps.Show(Steps.Num(most)), Steps.Show(f.powerText:GetText())))
	local slow, wrong = 0, {}
	if not r:Proven("q10c8 (2026-12-29): five ranks, four sides, every shot looked at") then for _, want in ipairs({ { "normal", "foe" }, { "normal", "neutral" }, { "normal", "friend" }, { "normal", "taken" }, { "rare", "foe" }, { "rareelite", "foe" }, { "elite", "foe" }, { "worldboss", "foe" } }) do
		local began = debugprofilestop()
		Targets.Pretend(want[1], want[2])
		slow = math.max(slow, debugprofilestop() - began)
		f = Targets.State("target")
		local key = want[1] == "worldboss" and "elite" or want[1]
		if not (f and f:IsVisible() and f.look.key == key and f.side == want[2] and (f.skull:IsShown() or want[1] ~= "worldboss")) then
			wrong[#wrong + 1] = want[1] .. " " .. want[2]
		end
		r:Sleep(0.1)
		r:Shot(want[1] .. ", " .. want[2], { behind = target, pad = 70 })
	end
	r:Verdict(#wrong == 0, "every rank and side goes on " .. table.concat(wrong, ", ")) end
	Targets.Pretend("worldboss", "foe")
	f = Targets.State("target")
	-- (Hardest for the art: a long name, bars part full. The next event puts the real ones back.)
	f.name:SetText("Grimtotem Ravenwing Stalker")
	ns.ThemesTwoPaladin.FitName(f)
	for _, bar in ipairs({ f.health, f.power }) do
		bar:SetMinMaxValues(0, 100)
		bar:SetValue(60)
	end
	r:Shot("worldboss, a long name, 60%", { behind = target, pad = 70 })
	local began = debugprofilestop()
	for _ = 1, 20 do
		Targets.Pretend("elite", "foe")
		Targets.Pretend("normal", "neutral")
	end
	r:Log(("a rank's first time: %.2f ms at most; a change after that: %.3f ms"):format(slow, (debugprofilestop() - began) / 40))
	Targets.Pretend("elite", "foe")
	target:SetAlpha(0.5)
	r:Shot("elite, faded to 50%", { behind = target, pad = 70 })
	target:SetAlpha(1)
	-- (Its name moved up after q02c4, only checked offline since.)
	Targets.Pretend("SHAMAN")
	r:Shot("shaman, its name's new place", { behind = target, pad = 70 })
	-- (Whose target it is, in the game's own place: its own if one is up, else a stand-in with you in it, through the same code.)
	Targets.Pretend("elite", "foe")
	local real, stand = target.totFrame, nil
	if not real:IsVisible() then
		stand = CreateFrame("Frame", nil, target)
		stand:SetSize(120, 49)
		stand:SetPoint("TOPLEFT", real, "TOPLEFT")
		stand:SetFrameLevel(real:GetFrameLevel())
		stand.unit = "player"
	end
	local record = stand and Targets.PutOn("test tot", "tot", stand) or select(3, Targets.State("tot"))
	record.pretend = "PALADIN"
	record.Soon()
	r:Log(("target of target: %s; at %s; its art %s"):format(stand and "a stand-in" or "the real one", Rect(real), record.f and Rect(record.f.art) or "none"))
	r:Verdict(record.f ~= nil and record.f:IsVisible() and record.f.look.key == "paladin", "the target of target wears its class")
	r:Shot("elite and a target of target, a paladin", { behind = target, pad = 90 })
	record.pretend, record.side = "normal", "friend"
	record.Soon()
	r:Shot("elite and a target of target, a villager", { behind = target, pad = 90 })
	record.pretend, record.side = nil, nil
	if stand then stand:Hide() end
	Targets.Pretend(nil)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(Targets.State("target") == nil, "None: the game's target frame is back")
	r:Shot("creature, None", { behind = target, pad = 70 })
end

-- The small frames on a board of ours, through the real code: every class as a party member, each with your numbers; a creature of each side;
-- a target of target (no numbers); a party pet at half size. Bars part full, a long name, faded; what they cost; None.
local LITTLES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER",
	{ "normal", "foe" }, { "normal", "neutral" }, { "normal", "friend" }, { "normal", "taken" }, { "DRUID", kind = "tot" }, { "normal", kind = "partypet" } }
local function Littles(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets = ns.ThemesTwoTargets
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	local _, class = UnitClass("player")
	CinematicDB.devThemesTwo = { theme = class:lower(), tune = {} }
	local ok, why = ns.ApplyThemesTwo()
	if not (ok and select(2, Targets.State("target"))) then return r:Fail("your class's look didn't go on: " .. tostring(why)) end
	local board = CreateFrame("Frame", nil, UIParent)
	board:SetSize(580, 320)
	board:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	board:SetFrameStrata("HIGH")
	local records, slow, whole, wrong = {}, 0, 0, {}
	for i, one in ipairs(LITTLES) do
		local pretend, side, kind = one, nil, "party"
		if type(one) == "table" then pretend, side, kind = one[1], one[2], one.kind or "party" end
		local host = CreateFrame("Frame", nil, board)
		host:SetSize(kind == "partypet" and 64 or 120, kind == "partypet" and 23 or 49)
		host:SetPoint("TOPLEFT", 14 + (i - 1) % 4 * 142, -8 - math.floor((i - 1) / 4) * 62)
		host:Hide()
		host.unit = "player"
		local o = Targets.PutOn("test " .. i, kind, host)
		o.pretend, o.side = pretend, side or kind == "partypet" and "friend" or nil
		local began = debugprofilestop()
		host:Show()
		o.Soon()
		local took = debugprofilestop() - began
		slow, whole = math.max(slow, took), whole + took
		local f = o.f
		if not (f and f:IsVisible() and f.art:GetTexture() and f.look.key == pretend:lower() and (side == nil or f.side == side)) then wrong[#wrong + 1] = pretend .. (side or kind) end
		records[i] = o
	end
	r:Verdict(#wrong == 0, "every small frame is on " .. table.concat(wrong, ", "))
	local f = records[1].f
	r:Log(("one: art %s; file %s; name size %s; %d made in %.1f ms, %.2f the slowest"):format(Rect(f.art), tostring(f.picture), tostring(f.nameSize), #records, whole, slow))
	r:Verdict(records[18].f.healthText == nil and not records[19].f.name:IsShown() and records[19].f.picture == "CreatureLittleTiny", "a target of target has no numbers, a party pet no name and the small picture")
	r:Sleep(1)
	r:Shot("the small frames", { behind = board, pad = 10 })
	-- (Hardest: bars part full, a long name. The next event puts the real ones back.)
	for i, o in ipairs(records) do
		for _, bar in ipairs({ o.f.health, o.f.power }) do
			bar:SetMinMaxValues(0, 100)
			bar:SetValue(i % 4 * 25 + 5)
		end
		o.f.name:SetText(i % 2 == 0 and "Grimtotem Ravenwing Stalker" or "Marrowgrain Oakheart")
		ns.ThemesTwoPaladin.FitName(o.f)
	end
	r:Shot("the small frames, long names, bars from 5% to 80%", { behind = board, pad = 10 })
	board:SetAlpha(0.5)
	r:Shot("the small frames, faded to 50%", { behind = board, pad = 10 })
	board:SetAlpha(1)
	r:Shot("the small frames, over the world")
	local o = records[1]
	local OnEvent = o.events:GetScript("OnEvent")
	local began = debugprofilestop()
	for _ = 1, 100 do OnEvent(o.events, "UNIT_HEALTH", "player") end
	local health = debugprofilestop() - began
	began = debugprofilestop()
	for _ = 1, 100 do o.Soon() end
	r:Log(("a health event: %.4f ms; a frame brought up to date: %.4f ms"):format(health / 100, (debugprofilestop() - began) / 100))
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(o.f == nil and not f:IsShown() and next(o.events._events or {}) == nil, "None: they go, and listen to nothing")
	board:Hide()
end

-- The ends of bar 1 that are statues with no plank (the user, 2026-12-29: the plank's cut end was abrupt): over the bar's border, under the
-- buttons and the page arrows, the arrows on a plain part of the art, no window at either end.
local STATUES = { "shaman", "druid", "warrior", "mage", "deathknight", "monk", "rogue", "demonhunter" }
local function BarEnd(r, only)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local Kit, main, button, pages = ns.ThemesTwoKit, _G.MainActionBar, _G.ActionButton1, _G.MainActionBar.ActionBarPageNumber
	local proven, i = r:Proven("the Demon Hunter's: q0d77"), 1
	for _, key in ipairs(only and { only, only } or STATUES) do
		if key == "demonhunter" and proven then break end
		local sd = only and i == 2
		i = i + 1
		if only then
			r:Set("styleClassTheme", key)
			r:Set("styleClassLook", sd and "SD" or "HD")
		end
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		r:Sleep(0.3)
		local look, parts, apart = Kit.State()
		local ends = parts.ends
		if not (look and look.key == key and ends and ends.on and ends:IsVisible()) then return r:Fail(key .. ": no ends: " .. tostring(apart.ends)) end
		local over, reach = look.bar[4], Steps.Gap(ends.left:GetRight(), main:GetLeft())
		r:Log(("%s: bar %s, left %s, right %s, bags %s; levels: bar %s, ends %s, button %s, arrows %s"):format(key, Rect(main), Rect(ends.left), Rect(ends.right), _G.BagsBar and Rect(_G.BagsBar) or "none",
			main:GetFrameLevel(), ends:GetFrameLevel(), button:GetFrameLevel(), pages:GetFrameLevel()))
		r:Verdict(reach and math.abs(reach - (over or 0)) < 0.2, ("%s: reaches %s over the bar's edge, %s wanted"):format(key, Steps.Show(reach), tostring(over or 0)))
		r:Verdict(ends:GetFrameLevel() < button:GetFrameLevel() and ends:GetFrameLevel() < pages:GetFrameLevel() and (not over or ends:GetFrameLevel() > main:GetFrameLevel()),
			key .. ": under the buttons and the arrows" .. (over and ", over the bar's border" or ""))
		if over then -- (The place kept plain for them, in points from the bar's lower left corner: Media/make_class_kit.py's pictures.)
			local left, low = Steps.Num(main:GetLeft()), Steps.Num(main:GetBottom())
			local up, down = pages.UpButton, pages.DownButton
			local x = left and Steps.Num((up:GetCenter()))
			local top, bottom = Steps.Num(select(2, up:GetCenter())), Steps.Num(select(2, down:GetCenter()))
			local mid = x and x - left
			r:Verdict(mid and math.abs(mid + 14.4) < 2.5 and top and bottom and top - low < 42 and bottom - low > 11,
				("%s: the page arrows lie on its plain part: middle %s from the bar (-14.4 wanted), up %s, down %s over its foot (8.7 to 44.5)"):format(key, Steps.Show(mid), Steps.Show(top and top - low), Steps.Show(bottom and bottom - low)))
		end
		if only then
			local file = (key == "deathknight" and "DeathKnight" or key:gsub("^%l", string.upper)) .. "BarEnd" .. (sd and "SD" or "")
			r:Verdict(ends.left:GetTexture() == _G.GetFileIDFromPath(ns.TEXTURES .. file) and ends.right:GetTexture() == ends.left:GetTexture(), file .. ": its picture, at both ends")
			local wide, high = Steps.Num(ends.left:GetWidth()), Steps.Num(ends.left:GetHeight())
			r:Verdict(wide and high and math.abs(wide - look.bar[1]) < 0.2 and math.abs(high - look.bar[2]) < 0.2, ("%s: %s by %s"):format(file, Steps.Show(wide), Steps.Show(high)))
		end
		if key == "demonhunter" or only then r:Shot(key .. ", its left end" .. (sd and ", SD" or ""), { behind = { main, ends }, pad = 130 }) end
		r:Shot(key .. ", over the world" .. (sd and ", SD" or "")) -- (what it's about: the art against the ground, both ends)
	end
end

-- Bars in one row with bar 1 (our Cinematic layout has bar 3 beside it): the ends go round them all, before and after CineMode hid them.
-- Nothing to do. The row's end is read here off the buttons themselves, not off the kit's own measure.
local function BarRow(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = { theme = "shaman", tune = {} }
	ns.ApplyThemesTwo()
	r:Sleep(0.3)
	local Kit, main = ns.ThemesTwoKit, _G.MainActionBar
	local look, parts, apart = Kit.State()
	local ends = parts.ends
	if not (ends and ends.on) then return r:Fail("no ends: " .. tostring(apart.ends)) end
	local function Edges(region)
		local ok, x, y, w = pcall(region.GetScaledRect, region)
		x, y, w = ok and Steps.Num(x), ok and Steps.Num(y), ok and Steps.Num(w)
		return x, y, x and w and x + w
	end
	local function Row()
		local from, low, to = Edges(main)
		local beside
		for _, name in ipairs({ "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }) do
			for i = 1, 12 do
				local button = _G[name .. "Button" .. i]
				if button and button:IsVisible() then
					local x, y, right = Edges(button)
					if x and to and math.abs(y - low) < 12 and x > to - 4 and x < to + 30 then to, beside = right, name end
				end
			end
		end
		return from, to, beside
	end
	local layout = ns.ActiveLayoutName and ns.ActiveLayoutName()
	local function Look(when)
		local from, to, beside = Row()
		local _, _, left = Edges(ends.left)
		local right = Edges(ends.right)
		local scale, over = ends:GetEffectiveScale(), look.bar[4] or 0
		r:Log(("%s: layout %s; bar 1 %s; beside it %s; row %s to %s, the ends' edges %s and %s; measured %.1f, %.1f"):format(when, tostring(layout), Rect(main), tostring(beside),
			Steps.Show(from), Steps.Show(to), Steps.Show(left), Steps.Show(right), Kit.row.left, Kit.row.right))
		r:Verdict(beside ~= nil, when .. ": a bar of yours is beside bar 1 (else this proves nothing)")
		r:Verdict(left and from and math.abs((left - from) / scale - over) < 6, when .. ": the left end is at the row's start")
		r:Verdict(right and to and math.abs((to - right) / scale - over) < 6, when .. ": the right end is at the row's end")
		r:Shot("the bars, " .. when)
	end
	Look("before")
	if Steps.Cine(r, true) then
		r:Sleep(4)
		r:Log(("in CineMode: bar 1's scale %s, bar 3's %s"):format(Steps.Show(main:GetScale()), Steps.Show(_G.MultiBarBottomRight:GetScale())))
		Steps.Cine(r, false)
		r:Sleep(2)
		Look("after CineMode")
	end
	local began = debugprofilestop()
	for _ = 1, 50 do ns.ApplyThemesTwo() end
	r:Log(("the whole look put on again: %.3f ms"):format((debugprofilestop() - began) / 50))
end

-- The kits (Dev/ThemesTwoKit.lua): the ring, the zone's panel, the cast bar and the ends of bar 1, all 13 on the real ones with you as the target;
-- a real cast, half faded, in CineMode, the zone's bar under the map, None. Every part logged by its place.
local KITS = { "paladin", "priest", "demonhunter", "evoker", "shaman", "warlock", "hunter", "deathknight", "druid", "rogue", "monk", "mage", "warrior" }
-- The pictures made small to ship (Media/pack_textures.py): every class's frame, target and moving pieces load, at both sizes left. Target yourself, then nothing to do.
local function Packed(r, only)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local function You() return UnitIsUnit("target", "player") end
	if not You() then r:WaitFor("Target yourself", { check = You, buttons = { { kind = "targetself" } } }) end
	local Honor, Kit = ns.ThemesTwoHonor, ns.ThemesTwoKit
	local Dots = Honor.Dots
	local function Wear(key)
		CinematicDB.devThemesTwo = key and { theme = key, tune = {} } or {}
		ns.ApplyThemesTwo()
	end
	local function There(file) return (_G.GetFileIDFromPath(ns.TEXTURES .. file) or 0) ~= 0 end
	for _, key in ipairs(KITS) do
		if key == only or not only and key ~= "priest" then -- (the Priest was made after the others: a step of its own)
			local title = Kit.File(Kit.LOOKS[key]):match("(%a+)$")
			local own = ns["ThemesTwo" .. title]
			ns.ThemesTwoTargets.Pretend(key:upper())
			-- (As on a big screen first: the larger picture left. Then as yours is.)
			Honor.Dots = function() return 3 end
			local fine, err = pcall(Wear, key)
			Honor.Dots = Dots
			local you = own.State()
			local large, gone = you and you.picture, {}
			for _, flame in ipairs(you and you.flames or {}) do
				for _, size in ipairs({ "Small", "Tiny", "SD" }) do if not There(flame.file .. size) then gone[#gone + 1] = flame.file .. size end end
			end
			r:Verdict(fine and large == title .. "FrameSmall" and you.art:GetTexture() == _G.GetFileIDFromPath(ns.TEXTURES .. large), ("%s, on a big screen: %s %s"):format(key, tostring(large), tostring(err or "")))
			r:Verdict(#gone == 0, key .. ": its moving pieces' pictures are there " .. table.concat(gone, ", "))
			Wear(nil)
			Wear(key)
			r:Sleep(0.3)
			you = own.State()
			local target = ns.ThemesTwoTargets.State("target")
			r:Log(("%s: yours %s, your target's %s, %.2f dots a point"):format(key, tostring(you.picture), tostring(target and target.picture), Dots(you)))
			r:Verdict(There(you.picture) and target and There(target.picture) and you.art:IsVisible() and target.art:IsVisible(), key .. ": yours and your target's are on, their pictures there")
			r:Shot(key .. ", packed")
		end
	end
	ns.ThemesTwoTargets.Pretend(nil)
	Wear(nil)
end

-- The cast bar's empty part, all 13: dark and see-through where the game's grey stone was, and the stone back at None. Nothing to do.
local function CastGround(r)
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local Kit, bar = ns.ThemesTwoKit, _G.PlayerCastingBarFrame
	local function Up()
		bar:SetAlpha(1)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0.45)
		bar.Text:SetText("Lightning Bolt")
		bar:Show()
	end
	local shown = { shaman = true, druid = true, priest = true, warrior = true }
	for _, key in ipairs(KITS) do
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		Up()
		r:Sleep(0.2)
		local _, parts, apart = Kit.State()
		local ground = parts.cast and parts.cast.ground
		if not (parts.cast and parts.cast.on and ground) then return r:Fail(key .. ": no cast bar frame: " .. tostring(apart.cast)) end
		local left, right = Steps.Gap(ground:GetLeft(), bar:GetLeft()), Steps.Gap(ground:GetRight(), bar:GetRight())
		local _, _, _, dark = ground:GetVertexColor()
		r:Log(("%s: ground %s, bar %s, the game's stone at %s, vertex alpha %s"):format(key, Rect(ground), Rect(bar), Steps.Show(bar.Background:GetAlpha()), Steps.Show(dark)))
		r:Verdict(ground:IsVisible() and (Steps.Num(bar.Background:GetAlpha()) or 1) == 0 and left and math.abs(left - 1) < 0.6 and right and math.abs(right - 1) < 0.6
			and (Steps.Num(ground:GetWidth()) or 0) > (Steps.Num(bar:GetWidth()) or 0), -- (Gap has no sign: qfd21 failed all 13 on that)
			key .. ": the dark ground is on, over the bar's whole length, the game's stone gone")
		if shown[key] then r:Shot(key .. ", its cast bar over the world") end
	end
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	Up()
	r:Sleep(0.2)
	local _, parts = Kit.State()
	r:Verdict(not parts.cast.ground:IsShown() and (Steps.Num(bar.Background:GetAlpha()) or 0) == 1, "None: the game's stone back, ours gone")
	r:Shot("None, the game's own cast bar")
	bar:Hide()
end

local function Kits(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local Kit, cluster, bar, main = ns.ThemesTwoKit, _G.MinimapCluster, _G.PlayerCastingBarFrame, _G.MainActionBar
	local function Wear(key)
		CinematicDB.devThemesTwo = key and { theme = key, tune = {} } or {}
		return ns.ApplyThemesTwo()
	end
	Wear(nil)
	if not UnitIsUnit("target", "player") then
		r:WaitFor("Target yourself", { check = function() return UnitIsUnit("target", "player") end, buttons = { { kind = "targetself" } } })
	end
	-- (The game's own, to put back: every part that moves or goes see-through.)
	local coords = cluster.MinimapContainer.PlayerCoords or _G.Minimap.PlayerCoords
	local moved = { zone = cluster.ZoneTextButton, tracking = cluster.Tracking, calendar = _G.GameTimeFrame, coordinates = coords, ["page arrows"] = main.ActionBarPageNumber,
		["zone text"] = _G.MinimapZoneText, clock = _G.TimeManagerClockButton }
	local seen = { compass = _G.MinimapCompassTexture, ["zone bar"] = cluster.ZoneTextButton.StateTexture, ["cast border"] = bar.Border, ["cast text border"] = bar.TextBorder,
		["left griffin"] = main.EndCaps.LeftEndCap.Texture, ["right griffin"] = main.EndCaps.RightEndCap.Texture }
	local function Place(frame)
		local point, _, toPoint, x, y = frame:GetPoint(1)
		return ("%s %s %.2f %.2f"):format(tostring(point), tostring(toPoint), Steps.Num(x) or 0, Steps.Num(y) or 0)
	end
	local places, alphas = {}, {}
	for name, frame in pairs(moved) do places[name] = Place(frame) end
	for name, region in pairs(seen) do alphas[name] = Steps.Num(region:GetAlpha()) end
	-- (No cast in the shots of all 13: the bar put up as it looks part way through one.)
	local function CastUp()
		bar:SetAlpha(1)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0.6)
		bar.Text:SetText("Lightning Bolt")
		bar:Show()
	end
	CastUp()
	r:Shot("the game's own", { behind = { cluster, bar, main }, pad = 60 })
	-- (Is a picture there? A missing one still counts as shown: qd268 passed with none drawn. Told by one that is there and one that isn't.)
	local probe = UIParent:CreateTexture(nil, "BACKGROUND")
	probe:SetAlpha(0)
	local function Loads(file)
		local set = probe:SetTexture(file)
		return ("%s %s"):format(tostring(set), tostring(_G.GetFileIDFromPath and (_G.GetFileIDFromPath(file) or 0) ~= 0))
	end
	local folder = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
	local there, gone = Loads(folder .. "MageTargetSmall"), Loads(folder .. "NoSuchPicture")
	r:Log(("a picture that is there: %s; one that isn't: %s"):format(there, gone))
	local function InFolder(file) return tostring(file):lower():find(folder:lower(), 1, true) ~= nil end
	local covers = {}
	for i = 1, 2 do covers[i] = CreateFrame("Frame", nil, UIParent) end
	local slow = 0
	for _, key in ipairs(KITS) do
		local began = debugprofilestop()
		local ok, why = Wear(key)
		slow = math.max(slow, debugprofilestop() - began)
		ns.ThemesTwoTargets.Pretend(key:upper())
		CastUp()
		r:Sleep(0.2)
		local look, parts, apart = Kit.State()
		local on = ok and look and look.key == key
		for _, part in ipairs({ "ring", "zone", "cast", "ends" }) do
			if not (parts[part] and parts[part].on and parts[part]:IsVisible()) then
				on = false
				r:Log(("%s: no %s: %s"):format(key, part, tostring(apart[part] or why)))
			end
		end
		for _, name in ipairs({ "MapRing", "ZonePanel", "CastBar", "BarEnd" }) do
			local file = Kit.File(Kit.LOOKS[key]) .. name
			local loads = Loads(file)
			if not InFolder(file) or (there ~= gone and loads ~= there) then
				on = false
				r:Log(("%s: %s isn't there: %s"):format(key, file, loads))
			end
		end
		r:Verdict(on, key .. ": its ring, zone panel, cast bar and bar ends are on, their pictures there")
		if not on then break end
		local ring, zone, ends = parts.ring, parts.zone, parts.ends
		r:Log(("%s: ring %s; zone %s; cast %s; left end %s; right end %s"):format(key, Rect(ring), Rect(zone), Rect(parts.cast), Rect(ends.left), Rect(ends.right)))
		-- (Nothing of the game's under the art: the coordinates inside the ring, the row's two buttons beside the panel, the arrows beside the bar, over the left end, as over the game's griffin.)
		local over = Steps.Gap(coords:GetBottom(), _G.Minimap:GetBottom()) or 0
		local left = Steps.Gap(cluster.Tracking:GetRight(), zone:GetLeft())
		local right = Steps.Gap(_G.GameTimeFrame:GetLeft(), zone:GetRight())
		local arrows = Steps.Gap(main:GetLeft(), main.ActionBarPageNumber:GetRight())
		r:Log(("%s: coordinates over the map's lower edge %s; tracking to panel %s, calendar to panel %s; arrows to the bar %s"):format(key,
			Steps.Show(over), Steps.Show(left), Steps.Show(right), Steps.Show(arrows)))
		r:Verdict(over > 14 and over < 24 and left and left < 5 and right and right < 5 and arrows and arrows > 0 and arrows < 10, key .. ": the row, the coordinates and the arrows sit beside the art")
		for i, side in ipairs({ ends.left, ends.right }) do covers[i]:SetAllPoints(side) end
		r:Shot(key .. ", the whole kit", { behind = { cluster, bar, main, covers[1], covers[2], _G.PlayerFrame, _G.TargetFrame }, pad = 30 })
	end
	r:Log(("the slowest whole look, first time on: %.2f ms"):format(slow))
	bar:Hide()
	local _, class = UnitClass("player")
	ns.ThemesTwoTargets.Pretend(nil)
	Wear(class:lower())
	local _, parts = Kit.State()
	r:Shot("your class, over the world")
	-- A real cast.
	r:WaitFor("Start your Hearthstone and stand still. I tell you when to stop it.", { events = { "UNIT_SPELLCAST_START" }, filter = function(_, unit) return unit == "player" end })
	r:Sleep(0.4)
	r:Log(("a real cast: frame %s, name %s, alpha %s"):format(Rect(parts.cast), Rect(bar.Text), Steps.Show(bar:GetAlpha())))
	r:Verdict(parts.cast:IsVisible() and (Steps.Num(bar.Border:GetAlpha()) or 0) == 0, "a real cast: our frame on the bar, the game's see-through")
	r:Shot("a real cast", { behind = bar, pad = 60 })
	if bar:IsShown() then r:WaitFor("Take a step: it stops the Hearthstone", { check = function() return not bar:IsShown() end }) end
	-- Half faded, as CineMode sets it: on the game's own parts.
	local zoneArt = cluster.ZoneTextButton.StateTexture
	CastUp()
	for _, part in ipairs({ _G.Minimap, zoneArt, bar, main.EndCaps }) do part:SetAlpha(0.5) end
	local half = Steps.Num(parts.zone:GetAlpha())
	r:Verdict(half and math.abs(half - 0.5) < 0.01 and (Steps.Num(zoneArt:GetAlpha()) or 0) == 0, "half faded: the zone's panel goes with the game's bar")
	r:Shot("half faded", { behind = { cluster, bar, main }, pad = 60 })
	for _, part in ipairs({ _G.Minimap, zoneArt, bar, main.EndCaps }) do part:SetAlpha(1) end
	bar:Hide()
	-- In CineMode: whatever your rows fade, ours fades with it.
	if Steps.Cine(r, true) then
		r:Sleep(2)
		local function Seen(region) return Steps.Show(Steps.Num(region:GetEffectiveAlpha())) end
		r:Log(("in CineMode: map %s, ring %s; zone's words %s, its panel %s; griffins %s, our ends %s"):format(Seen(_G.Minimap), Steps.Show(Steps.Num(parts.ring:GetAlpha())),
			Seen(cluster.ZoneTextButton), Steps.Show(Steps.Num(parts.zone:GetAlpha())), Seen(main.EndCaps), Seen(parts.ends)))
		r:Shot("in CineMode")
	end
	Steps.Cine(r, false)
	-- Edit Mode's "header underneath", as it sets it, and back.
	local top = cluster.ZoneTextButton:GetPoint(1) == "TOP"
	cluster:SetHeaderUnderneath(top)
	r:Sleep(0.5)
	r:Log("the zone's bar on the other side: " .. Rect(parts.zone))
	r:Shot("the zone's bar on the other side", { behind = cluster, pad = 40 })
	cluster:SetHeaderUnderneath(not top)
	r:Sleep(0.5)
	Wear(nil)
	r:Sleep(0.2)
	local wrong = {}
	for name, frame in pairs(moved) do
		local now = Place(frame)
		if now ~= places[name] then wrong[#wrong + 1] = ("%s: %s, was %s"):format(name, now, places[name]) end
	end
	for name, region in pairs(seen) do
		local now = Steps.Num(region:GetAlpha())
		if now ~= alphas[name] then wrong[#wrong + 1] = ("%s: alpha %s, was %s"):format(name, Steps.Show(now), Steps.Show(alphas[name])) end
	end
	r:Verdict(#wrong == 0 and not (parts.ring:IsShown() or parts.zone:IsShown() or parts.cast:IsShown() or parts.ends:IsShown()), "None: all the game's, each in its place " .. table.concat(wrong, "; "))
	CastUp()
	r:Shot("None", { behind = { cluster, bar, main }, pad = 60 })
	bar:Hide()
end

-- A square map (our Minimap page's, set for the run): every class's square frame on it, a border color of yours kept, the zone inside the map and
-- out, round again, None on both. Nothing to do.
local function SquareMap(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	if ns.isRetail then return r:Skip("retail: no square map there") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local Kit, cluster, map, compass = ns.ThemesTwoKit, _G.MinimapCluster, _G.Minimap, _G.MinimapCompassTexture
	local function Wear(key)
		CinematicDB.devThemesTwo = key and { theme = key, tune = {} } or {}
		return ns.ApplyThemesTwo()
	end
	local function Page(key, value)
		r:Set(key, value)
		ns.RefreshMinimapStyle()
		r:Sleep(0.3)
	end
	local function Zone()
		local point, _, _, x, y = cluster.ZoneTextButton:GetPoint(1)
		return ("%s %.2f %.2f"):format(tostring(point), Steps.Num(x) or 0, Steps.Num(y) or 0)
	end
	Wear(nil)
	for key, value in pairs({ styleGeneral = true, minimapStyle = true, mmSquareBorderSize = 2, mmBorderColor = "theme", mmHeaderInside = false, mmScale = 1,
		mmHideZoom = false, mmHideZoneBar = false, mmHideDial = false }) do r:Set(key, value) end
	Page("mmSquare", false)
	local home, whole = Zone(), Steps.Num(compass:GetAlpha())
	Page("mmSquare", true)
	local on, _, border, edges = ns.MinimapSquareState()
	if not on then return r:Fail("the map isn't square: another addon's?") end
	r:Log(("square: map %s, its border %s, zone at %s, the game's ring %s"):format(Rect(map), tostring(border), Zone(), Steps.Show(compass:GetAlpha())))
	r:Shot("square, the page's own border", { behind = cluster, pad = 30 })
	local probe, slow = UIParent:CreateTexture(nil, "BACKGROUND"), 0
	probe:SetAlpha(0)
	local function There(file) return _G.GetFileIDFromPath and (_G.GetFileIDFromPath(file) or 0) ~= 0 end
	local ring, parts, apart
	-- (A thing under the frame's corner can't be read or clicked: q4bb4's shots showed the addons' count there.)
	local count, mail = _G.AddonCompartmentFrame, cluster.IndicatorFrame
	local countAt, mailAt = Rect(count), Rect(mail)
	local letter, icon = mail.MailFrame:IsShown(), mail.MailFrame.MailIcon:IsShown()
	mail.MailFrame:Show() -- (as with mail waiting; back at the end)
	mail.MailFrame.MailIcon:Show()
	for _, key in ipairs(r:Proven("q4bb4 (2026-12-29): all 13 square frames sit on the map's edge") and { "druid" } or KITS) do -- (the thinner ones: the Shaman's q59b5, then the Druid's)
		local began = debugprofilestop()
		Wear(key)
		slow = math.max(slow, debugprofilestop() - began)
		r:Sleep(0.1)
		local _
		_, parts, apart = Kit.State()
		ring = parts.ring
		local fine = ring and ring.on and ring:IsVisible() and ring.square and There(Kit.File(Kit.LOOKS[key]) .. "MapSquare")
		r:Verdict(fine, key .. ": its square frame is on, its picture there " .. tostring(apart.ring or ""))
		if not fine then break end
		r:Log(("%s: %s; the count %s; the mail %s, level %d of the map's %d"):format(key, Rect(ring), Rect(count), Rect(mail), mail:GetFrameLevel(), map:GetFrameLevel()))
		local over = Steps.Gap(count:GetBottom(), ring:GetTop())
		local clear = Steps.Gap(cluster.Tracking:GetLeft(), count:GetRight())
		r:Verdict(over and over > -2 and clear and clear > -1, key .. ": the addons' count is over the frame, beside the row")
		r:Shot(key .. ", square", { behind = cluster, pad = 30 })
	end
	r:Log(("the slowest look: %.2f ms; the page's border's alpha %s"):format(slow, Steps.Show(edges and edges:GetAlpha())))
	r:Shot("square, over the world")
	Page("mmHeaderInside", true)
	r:Verdict(ring.on and not parts.zone.on, "the zone inside the map: the frame stays, no panel " .. tostring(apart.zone))
	r:Shot("the zone's name inside the map", { behind = cluster, pad = 30 })
	Page("mmHeaderInside", false)
	Page("mmBorderColor", "gold")
	r:Verdict(not ring.on and (Steps.Num(edges:GetAlpha()) or 1) == 1, "a border color of yours: kept, no frame")
	Page("mmBorderColor", "theme")
	r:Verdict(ring.on and ring.square and parts.zone.on, "the theme's color again: the frame and the panel are back")
	Page("mmSquare", false)
	r:Sleep(0.3)
	r:Verdict(ring.on and not ring.square and (Steps.Num(compass:GetAlpha()) or 0) == 0, "round again: the ring, the game's see-through")
	r:Shot("round again", { behind = cluster, pad = 30 })
	Page("mmSquare", true)
	Wear(nil)
	r:Sleep(0.2)
	r:Verdict(not ring:IsShown() and (Steps.Num(edges:GetAlpha()) or 1) == 1 and (Steps.Num(compass:GetAlpha()) or 0) == 0, "None on a square map: the page's own border")
	Page("mmSquare", false)
	r:Verdict(Zone() == home and Steps.Num(compass:GetAlpha()) == whole, ("round, None: the game's ring and zone bar as they were (%s, was %s; ring %s)"):format(Zone(), home, Steps.Show(compass:GetAlpha())))
	r:Verdict(Rect(count) == countAt and Rect(mail):match("^[^,]+") == mailAt:match("^[^,]+"), ("round, None: the count and the mail where they were (%s, was %s; %s, was %s)"):format(Rect(count), countAt, Rect(mail), mailAt))
	mail.MailFrame:SetShown(letter)
	mail.MailFrame.MailIcon:SetShown(icon)
	r:Shot("round, None", { behind = cluster, pad = 30 })
end

-- The heal on its way, on your bar and your target's (the user, 2026-12-29: none showed): one real heal on you, caught as it starts.
-- (You may be at full health: both our bars are drawn at 45%, and held still for the shot. The heal's own piece is the real one.)
local function HealComing(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local _, class = UnitClass("player")
	local Theme
	for name, one in pairs(ns) do if type(name) == "string" and name:upper() == "THEMESTWO" .. class then Theme = one end end
	CinematicDB.devThemesTwo = { theme = class:lower(), tune = {} }
	ns.ApplyThemesTwo()
	if not UnitIsUnit("target", "player") then
		r:WaitFor("Target yourself", { check = function() return UnitIsUnit("target", "player") end, buttons = { { kind = "targetself" } } })
	end
	r:Sleep(0.3)
	local mine, _, own = Theme.State()
	local aimed, _, o = ns.ThemesTwoTargets.State("target")
	if not (mine and aimed) then return r:Fail("your frame or your target's isn't on") end
	local all = { { mine, own }, { aimed, o } }
	local function Low()
		for _, one in ipairs(all) do
			one[1].health:SetMinMaxValues(0, 100)
			one[1].health:SetValue(45)
		end
	end
	-- (WaitFor's own watch (all of it in the event itself), then the bars held before the next frame: a cast can be 1.5 s, a shot's settle as long.)
	r:WaitFor("Cast one healing spell on yourself (Regrowth, Healing Touch...)", { events = { "UNIT_HEAL_PREDICTION" }, filter = function(_, unit) return unit == "player" end })
	local coming, most = UnitGetIncomingHeals("player"), UnitHealthMax("player")
	r:Log(("the heal on its way %s, of %s"):format(Steps.Show(coming), Steps.Show(most)))
	local listens = {}
	for i, one in ipairs(all) do
		listens[i] = one[2].events:GetScript("OnEvent")
		ns.ThemesTwoHonor.Coming(one[2])
		one[2].events:SetScript("OnEvent", nil)
	end
	Low()
	for i, name in ipairs({ "you", "your target" }) do
		local bar = all[i][1].coming
		r:Log(("%s: the preview %s; its fill %s wide; the health's fill %s wide"):format(name, Rect(bar), Steps.Show(bar:GetStatusBarTexture():GetWidth()),
			Steps.Show(all[i][1].health:GetStatusBarTexture():GetWidth())))
		r:Verdict(bar:IsVisible(), name .. ": the preview's bar is up")
		local value = bar:GetValue()
		r:Verdict(Steps.Num(value) == nil or value > 0, name .. ": it holds the heal")
	end
	r:Shot("a heal on its way, health drawn at 45%", { behind = { _G.PlayerFrame, _G.TargetFrame }, pad = 60 })
	-- (Past full: the piece ends where the bar does.)
	for _, one in ipairs(all) do one[1].health:SetValue(97) end
	r:Shot("a heal on its way, health drawn at 97%", { behind = { _G.PlayerFrame, _G.TargetFrame }, pad = 60 })
	for i, one in ipairs(all) do one[2].events:SetScript("OnEvent", listens[i]) end
	r:WaitFor("Waiting for the heal to land", { handsOff = true, check = function() return not UnitCastingInfo("player") end })
	r:Sleep(1)
	ns.ThemesTwoHonor.Refresh(own)
	ns.ThemesTwoHonor.Refresh(o)
	local after = mine.coming:GetValue()
	r:Verdict(Steps.Num(after) == nil or after == 0, "landed: nothing on its way " .. Steps.Show(after))
	local began = debugprofilestop()
	for _ = 1, 200 do ns.ThemesTwoHonor.Coming(own) end
	r:Log(("cost: a heal event %.4f ms"):format((debugprofilestop() - began) / 200))
	r:Shot("after the heal", { behind = { _G.PlayerFrame, _G.TargetFrame }, pad = 60 })
end

-- A normal creature wears the look you picked (the user, 2026-12-29: "themes arent working for target except when its myself"): its four sides by its
-- name's color, another look picked while it's targeted, you as the target right after it.
local function Mobs(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets, target = ns.ThemesTwoTargets, _G.TargetFrame
	local function One()
		local rank = UnitExists("target") and not UnitPlayerControlled("target") and UnitClassification("target")
		return rank == "normal" or rank == "trivial" or rank == "minus"
	end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		r:Sleep(0.3)
	end
	Wear("druid")
	if not One() then r:WaitFor("Target any normal creature or villager near you (no elite)", { check = One }) end
	r:Sleep(0.3)
	local f, _, o = Targets.State("target")
	r:Log(("rank %s, reaction %s, level %s; look %s, side %s"):format(Steps.Show(UnitClassification("target")), Steps.Show(UnitReaction("target", "player")), Steps.Show(UnitLevel("target")),
		tostring(o and o.look and o.look.key), tostring(f and f.side)))
	r:Verdict(f ~= nil and f:IsVisible() and o.look.key == "druid" and f.side ~= nil, "a normal creature wears the look you picked")
	r:Shot("a creature in the druid look, over the world")
	for _, side in ipairs({ "neutral", "friend", "taken", "foe" }) do
		Targets.Pretend(nil, side)
		f = Targets.State("target")
		r:Verdict(f.panel ~= nil and f.panel:IsVisible(), side .. ": the name panel in its color")
		r:Shot("a creature, " .. side, { behind = target, pad = 70 })
	end
	for _, key in ipairs({ "monk", "warrior", "hunter" }) do -- (the other red and brown panels)
		Wear(key)
		r:Shot("a creature in the " .. key .. " look", { behind = target, pad = 70 })
	end
	Targets.Pretend(nil)
	Wear("paladin")
	f, _, o = Targets.State("target")
	r:Verdict(f ~= nil and f:IsVisible() and o.look.key == "paladin", "another look picked: the creature's changes too")
	r:Shot("a creature in the paladin look", { behind = target, pad = 70 })
	local _, class = UnitClass("player")
	Wear(class:lower())
	r:WaitFor("Target yourself", { check = function() return UnitIsUnit("target", "player") end, buttons = { { kind = "targetself" } } })
	r:Sleep(0.3)
	f = Targets.State("target")
	r:Verdict(f ~= nil and f:IsVisible() and f.side == nil and not (f.shade and f.shade:IsShown()), "you after it, in the same frame: no side left, nothing behind the name")
	r:Verdict(not (f.panel and f.panel:IsShown()), "and the name panel as painted")
	r:Shot("you after it", { behind = target, pad = 70 })
end

-- The Druid's vines, livelier (the user, 2026-12-31: they "dont seem to be animated"). Let run by itself, never held or started again: every run
-- before looked within 10 s of a start, and a round is 24 s. A shot now and then in rounds 1, 2 and 3, each with its second, to lay beside the
-- drawing (Tools/theme-motion.py draws a moment); SD in the third.
local function VinesRun(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = { theme = "druid", tune = {} }
	local ok, why = ns.ApplyThemesTwo()
	local mine, on = ns.ThemesTwoDruid.State()
	if not (ok and on) then return r:Fail("the Druid didn't go on: " .. tostring(why)) end
	local was, all = ns.ClassSD(), #mine.burning
	ns.SetClassSD(false)
	for _, one in ipairs(mine.burning) do one[1]:Stop() end
	local from = GetTime()
	mine.Burn()
	for _, at in ipairs({ 2, 6, 22, 26, 30, 34, 50, 54 }) do
		if at == 50 then ns.SetClassSD(true) end
		r:Prompt("The Druid's two curls under the leaves should swing the whole time", "Hands off", nil, nil, true)
		while GetTime() - from < at - 1.7 do r:Sleep(0.1) end -- (a shot settles for 1.5 s)
		r:Shot(("the vines about %d s after they began%s"):format(at, at >= 50 and ", SD" or ""), { behind = _G.PlayerFrame, pad = 60 })
		local playing = 0
		for _, one in ipairs(mine.burning) do if one[1]:IsPlaying() then playing = playing + 1 end end
		r:Verdict(playing == all and mine:IsVisible(), ("shot by %.2f s, round %d: %d of %d playing"):format(GetTime() - from, math.floor((GetTime() - from) / 24) + 1, playing, all))
	end
	ns.SetClassSD(was)
end

-- A creature in your target's target: your look with no class's emblem (the user, 2026-12-31: a Firemane Scout with a Druid's), its name strip in
-- its side's color, all 13 on a stand-in for that
-- frame with your real target in it, HD and SD on two; a party member of that class beside it keeps the emblem.
local function TotCreature(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local function Id(file) return _G.GetFileIDFromPath(ns.TEXTURES .. file) end
	for _, file in ipairs({ "DruidLittleBarePanel", "EvokerLittleBarePanelSD" }) do
		if (Id(file) or 0) == 0 then return r:Skip("setup not met: restart the game fully, it doesn't know the new pictures yet (" .. file .. ")") end
	end
	local Targets, was = ns.ThemesTwoTargets, ns.ClassSD()
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	local function Beast() return UnitExists("target") and not UnitPlayerControlled("target") and not UnitIsUnit("target", "player") end
	if not Beast() then r:WaitFor("Target any creature or villager near you", { check = Beast }) end -- (one targeted already: straight on, q7eb9)
	local board = CreateFrame("Frame", nil, UIParent)
	board:SetSize(290, 70)
	board:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	board:SetFrameStrata("HIGH")
	local hosts = {}
	for i = 1, 2 do
		local host = CreateFrame("Frame", nil, board)
		host:SetSize(120, 49)
		host:SetPoint("TOPLEFT", 14 + (i - 1) * 142, -10)
		host.unit = "target"
		host:Hide()
		hosts[i] = host
	end
	local function See(key, sd, side)
		ns.SetClassSD(sd)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		local tot, mate = Targets.PutOn("test bare", "tot", hosts[1]), Targets.PutOn("test emblem", "party", hosts[2])
		mate.pretend, tot.side = key:upper(), side
		for i, o in ipairs({ tot, mate }) do
			hosts[i]:Show()
			o.Soon()
		end
		r:Sleep(0.3)
		local f, with = tot.f, mate.f
		local file = f and f.picture
		r:Verdict(f ~= nil and f:IsVisible() and f.look.key == key and file:find("LittleBare") ~= nil and f.art:GetTexture() == Id(file) and f.side == side
			and f.panel ~= nil and f.panel:IsVisible() and f.panel:GetTexture() == Id(f.look.panelFile .. (sd and "SD" or "")) and with ~= nil and with.picture:find("Bare") == nil,
			("%s%s: a creature's %s, a member's %s, side %s"):format(key, sd and ", SD" or "", tostring(file), tostring(with and with.picture), tostring(f and f.side)))
		r:Shot("a creature in your target's target, and a party member: " .. key .. ", " .. side .. (sd and ", SD" or ""), { behind = board, pad = 10 })
	end
	for _, key in ipairs(KITS) do
		See(key, false, "foe")
		See(key, false, "neutral")
	end
	See("druid", false, "friend")
	See("druid", false, "taken")
	for _, key in ipairs({ "druid", "warlock" }) do See(key, true, "neutral") end
	ns.SetClassSD(was)
	board:Hide()
end

-- The name panel in a creature's side color (the user, 2026-12-31: "could we do anything to indicate hostile vs neutral"), all 13: hostile and neutral, then a
-- friend, someone else's kill and SD on three, its parts, and you after it.
local function SidePanels(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	-- (New files: the game sees them only after a full restart, and reads as if they were drawn before it: rule forever.texture.missing-file-tell.)
	local function There(file) return (_G.GetFileIDFromPath(ns.TEXTURES .. file) or 0) ~= 0 end
	for _, file in ipairs({ "DruidTargetPanel", "EvokerTargetPanelSD" }) do
		if not There(file) then return r:Skip("setup not met: restart the game fully, it doesn't know the new pictures yet (" .. file .. ")") end
	end
	-- (An addon with a target frame of its own puts the game's away, and ours with it: qb8d0 stopped there.)
	if ns.AddonUp("EllesmereUIUnitFrames") then return r:Skip("setup not met: EllesmereUI's unit frames are on, the game's target frame is gone. Turn that addon off and /reload") end
	local Targets, target = ns.ThemesTwoTargets, _G.TargetFrame
	local was = ns.ClassSD()
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	local function Wear(key)
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		r:Sleep(0.3)
	end
	Wear("druid")
	r:WaitFor("Target any normal creature or villager near you (no elite)", { check = function()
		return UnitExists("target") and not UnitPlayerControlled("target") and UnitClassification("target") == "normal"
	end })
	r:Sleep(0.3)
	local f = Targets.State("target")
	if not (f and target:IsVisible()) then return r:Skip("setup not met: no class frame on the game's target frame (shown " .. tostring(target:IsVisible()) .. "): another addon's in its place?") end
	local how = UnitReaction("target", "player")
	r:Log(("reaction %s, side %s, dots a point %s"):format(Steps.Show(how), tostring(f and f.side), Steps.Show(ns.ClassUnits.Dots(f))))
	r:Verdict(f.panel ~= nil and f.panel:IsVisible() and f.side ~= nil, "a real creature: the panel is colored")
	r:Shot("a real creature, over the world")
	local function See(key, side, words)
		Targets.Pretend(nil, side)
		r:Sleep(0.1)
		local one, _, o = Targets.State("target")
		local red, green, blue = one.panel:GetVertexColor()
		r:Verdict(o.look.key == key and one.side == side and one.panel:IsVisible() and one.panel:GetTexture() == _G.GetFileIDFromPath(ns.TEXTURES .. one.look.panelFile .. (words and "SD" or "")) and not (one.shade and one.shade:IsShown()),
			("%s, %s: colored (%s %s %s), nothing dark over it"):format(key, side, Steps.Show(red), Steps.Show(green), Steps.Show(blue)))
		r:Shot(("%s, %s%s"):format(key, side, words or ""), { behind = target, pad = 40 })
	end
	ns.SetClassSD(false)
	for _, key in ipairs(KITS) do
		Wear(key)
		See(key, "foe")
		See(key, "neutral")
	end
	for _, key in ipairs({ "druid", "paladin", "shaman" }) do
		ns.SetClassSD(false)
		Wear(key)
		See(key, "friend")
		See(key, "taken")
		ns.SetClassSD(true)
		See(key, "foe", ", SD")
		See(key, "neutral", ", SD")
	end
	ns.SetClassSD(was)
	Targets.Pretend(nil)
	f = Targets.State("target")
	local with = false
	for _, region in pairs(ns.ClassFrameParts(target, "Art") or {}) do with = with or region == f.panel end
	r:Verdict(with, "the panel goes with the frame's art when that's hidden")
	local _, class = UnitClass("player")
	Wear(class:lower())
	r:WaitFor("Target yourself", { check = function() return UnitIsUnit("target", "player") end, buttons = { { kind = "targetself" } } })
	r:Sleep(0.3)
	f = Targets.State("target")
	r:Verdict(f ~= nil and f:IsVisible() and f.side == nil and not (f.panel and f.panel:IsShown()), "you after it, in the same frame: the panel as painted")
	r:Shot("you after it", { behind = target, pad = 40 })
end

-- A long name on every class's target frame, as an enemy's: whole, clear of the art, dark behind all of it (the user, 2026-12-29: "kind of hard to read long
-- names on some", Gordunni Battlemaster on the Druid's).
local function LongNames(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets, target = ns.ThemesTwoTargets, _G.TargetFrame
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	r:WaitFor("Target any normal creature or villager near you (no elite)", { check = function()
		return UnitExists("target") and not UnitPlayerControlled("target") and UnitClassification("target") == "normal"
	end })
	for _, key in ipairs(r:Proven("qf684 (2026-12-29): whole and readable on the other 8") and { "druid", "rogue", "monk", "mage", "warrior" } or KITS) do
		CinematicDB.devThemesTwo = { theme = key, tune = {} }
		ns.ApplyThemesTwo()
		Targets.Pretend(nil, "foe")
		r:Sleep(0.3)
		local f, _, o = Targets.State("target")
		f.name:SetText("Gordunni Battlemaster")
		ns.ThemesTwoPaladin.FitName(f)
		local wide, room = Steps.Num(f.name:GetUnboundedStringWidth()), f.look.name[3]
		r:Verdict(o.look.key == key and wide ~= nil and wide <= room and f.panel:IsVisible(),
			("%s: Gordunni Battlemaster whole, %s of %s points at size %s, on its colored panel"):format(key, Steps.Show(wide), room, tostring(f.nameSize)))
		r:Shot("a long name, " .. key, { behind = target, pad = 40 })
	end
	Targets.Pretend(nil)
end

-- The Rogue's target frame: its knife lies against the frame's left end (the user, 2026-12-29: it stood off with a gap), a long name, bars part full.
local function RogueKnife(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets, target = ns.ThemesTwoTargets, _G.TargetFrame
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = { theme = "rogue", tune = {} }
	ns.ApplyThemesTwo()
	r:WaitFor("Target yourself", { check = function() return UnitIsUnit("target", "player") end, buttons = { { kind = "targetself" } } })
	Targets.Pretend("ROGUE")
	r:Sleep(0.5)
	local f, _, o = Targets.State("target")
	if not f then return r:Fail("no Rogue frame on your target") end
	f.name:SetText("Gordunni Battlemaster")
	ns.ThemesTwoPaladin.FitName(f)
	for _, bar in ipairs({ f.health, f.power }) do
		bar:SetMinMaxValues(0, 100)
		bar:SetValue(60)
	end
	local art, wide, high = f.look.art, Steps.Num(f.art:GetWidth()), Steps.Num(f.art:GetHeight())
	r:Log(("art %s; file %s"):format(Rect(f.art), tostring(f.picture)))
	r:Verdict(o.look.key == "rogue" and f:IsVisible() and f.art:GetTexture() ~= nil, "the Rogue's frame is on your target")
	r:Verdict(wide ~= nil and high ~= nil and math.abs(wide - art[3]) < 0.1 and math.abs(high - art[4]) < 0.1,
		("its art is %s by %s points, wants %s by %s"):format(Steps.Show(wide), Steps.Show(high), art[3], art[4]))
	r:Shot("rogue's knife, a long name", { behind = target, pad = 70 })
	r:Shot("rogue's knife, over the world")
	Targets.Pretend(nil)
end

-- What moves on a class's frame (the Warrior's fire, the Death Knight's frost, the Rogue's poison, the Hunter's wind): its pictures turn, its bits drift, it goes with a
-- fade, stops hidden, starts again, None; what a frame costs with it. loop: its seconds. seen: what earlier runs showed.
local function Moves(r, key, Theme, loop, seen)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = { theme = key, tune = {} }
	local ok, why = ns.ApplyThemesTwo()
	local mine, on, own = Theme.State()
	if not (ok and on) then return r:Fail(key .. " didn't go on: " .. tostring(why)) end
	local frame = _G.PlayerFrame
	local function Playing()
		local n = 0
		for _, one in ipairs(mine.burning) do if one[1]:IsPlaying() then n = n + 1 end end
		return n
	end
	r:Sleep(1)
	local all = #mine.look.moves.flames + #mine.look.moves.bits
	r:Verdict(#mine.burning == all and Playing() == all, ("everything that moves is playing (%d of %d)"):format(Playing(), all))
	for i, flame in ipairs(mine.flames) do
		r:Log(("flame %d: %s, texture %s, %s; the frame's picture %s"):format(i, flame.file, Steps.Show(flame:GetTexture()), Rect(flame), tostring(mine.picture)))
		r:Verdict(flame:GetTexture() ~= nil, "flame " .. i .. " has its pictures")
	end
	for i, bit in ipairs(mine.bits) do
		if not bit:GetTexture() then r:Fail("bit " .. i .. " has no picture") end
	end
	-- (Its place in the loop, read twice: does it move? The shots show the pictures.)
	local group = mine.burning[1][1]
	local first = Steps.Num(group:GetProgress())
	r:Sleep(0.4)
	local second = Steps.Num(group:GetProgress())
	r:Log(("the loop's place: %s, 0.4 s later %s"):format(Steps.Show(first), Steps.Show(second)))
	r:Verdict(first and second and math.abs(first - second) > 0.01, "it moves")
	-- (Shots come about 1.65 s apart, the fire's loop is 1.6 s: five showed the same picture, q6dc3. So a wait that makes it a fifth of a loop more.)
	for i = 1, 5 do
		r:Sleep((loop * 1.2 - 1.65) % loop)
		r:Shot(key .. " moving " .. i, { behind = frame, pad = 60 })
		r:Log(("%s %d: the loop's place just after it %s"):format(key, i, Steps.Show(group:GetProgress())))
	end
	-- (A drip's drop is in the air for 0.75 s of its round: all held still 0.1, 0.4 and 0.6 s after they let go.)
	if mine.look.moves.flames[1][5] then
		for _, after in ipairs({ 0.1, 0.4, 0.6 }) do
			for i, one in ipairs(mine.look.moves.flames) do
				local own = mine.burning[i][1]
				own:Stop()
				own:Play(false, one[5][8] - 0.75 + after)
			end
			r:Sleep(0)
			for i in ipairs(mine.look.moves.flames) do mine.burning[i][1]:Pause() end
			r:Log(("held %.1f s after they let go: the drop's place in its fall %s, smoothed %s"):format(after,
				Steps.Show(mine.bits[1].go:GetProgress()), Steps.Show(mine.bits[1].go:GetSmoothProgress())))
			r:Shot(("%s, drops %.1f s after they let go"):format(key, after), { behind = frame, pad = 60 })
		end
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		mine.Burn()
	end
	-- (A swing and a glow: everything held still where the arrow is furthest right, the eyes brightest, the arrow furthest left, and at the start.)
	if mine.look.moves.flames[#mine.look.moves.flames].glow then
		for _, at in ipairs({ 0, 1.4, 2, 2.8 }) do
			for i in ipairs(mine.look.moves.flames) do
				mine.burning[i][1]:Stop()
				mine.burning[i][1]:Play()
			end
			-- (Played up to there: Play's offset doesn't land where it says in a group of steps in order, q4aa7.)
			r:Sleep(at)
			for i, one in ipairs(mine.look.moves.flames) do
				mine.burning[i][1]:Pause()
				if one.swing or one.glow then
					r:Log(("held at %.1f s: %s at %s of its round, alpha %s"):format(at, one[1], Steps.Show(mine.burning[i][1]:GetProgress()), Steps.Show(mine.flames[i]:GetAlpha())))
				end
			end
			r:Shot(("%s, held at %.1f s"):format(key, at), { behind = frame, pad = 60 })
		end
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		mine.Burn()
	end
	if not (seen and r:Proven(seen)) then
		r:Shot(key .. " moving, over the world")
	end
	for _, alpha in ipairs(seen and r:Proven(seen) and {} or { 0.5, 0 }) do
		frame:SetAlpha(alpha)
		r:Shot(("%s moving, your frame faded to %d%%"):format(key, alpha * 100), { behind = frame, pad = 60 })
	end
	frame:SetAlpha(1)
	-- (Hidden and back.)
	mine:Hide()
	r:Sleep(0.2)
	r:Verdict(Playing() == 0, "hidden: nothing plays")
	mine:Show()
	r:Sleep(0.5)
	r:Verdict(Playing() == all, "shown again: it plays again")
	-- What the game's own playing costs: a frame's time with the fire and without, in turns (a frame cap or V-Sync hides it).
	local function Frames(seconds)
		local began, n = GetTime(), 0
		while GetTime() - began < seconds and n < 2000 do
			r:Sleep(0)
			n = n + 1
		end
		return 1000 * (GetTime() - began) / math.max(n, 1)
	end
	r:Log(("frame caps: V-Sync %s, foreground %s of %s"):format(tostring(GetCVar("vsync")), tostring(GetCVar("useMaxFPS")), tostring(GetCVar("maxFPS"))))
	local with, without = 0, 0
	for _ = 1, seen and r:Proven(seen) and 0 or 4 do
		with = with + Frames(1.5) / 4
		for _, one in ipairs(mine.burning) do one[1]:Stop() end
		without = without + Frames(1.5) / 4
		mine.Burn()
	end
	if without > 0 then r:Log(("a frame: %.3f ms with what moves, %.3f without"):format(with, without)) end
	local function Cost(what, fn)
		local began = debugprofilestop()
		for _ = 1, 500 do fn() end
		r:Log(("cost: %s %.4f ms each"):format(what, (debugprofilestop() - began) / 500))
	end
	Cost("a health event", function() ns.ThemesTwoHonor.Health(own) end)
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	r:Verdict(not mine:IsShown() and Playing() == 0, "None: hidden, nothing plays")
	r:Shot(key .. " moving, off: the game's frame", { behind = frame, pad = 60 })
end

-- Every class's name on its panel: a middling one with letters that hang, and a long one that has to get smaller.
local NAMED = { "Warrior", "Warlock", "Druid", "Paladin", "Mage", "Hunter", "Shaman", "Rogue", "Priest", "Evoker", "Monk", "DeathKnight", "DemonHunter" }
local function NameOn(r, class)
	local key, Theme = class:lower(), ns["ThemesTwo" .. class]
	CinematicDB.devThemesTwo = { theme = key, tune = {} }
	local ok, why = ns.ApplyThemesTwo()
	local mine, on = Theme.State()
	if not (ok and on) then
		r:Fail(key .. " didn't go on: " .. tostring(why))
	else
		r:Sleep(0.3)
		for what, name in pairs({ middling = "Gryphy Quillby", long = "Kaistiffana Olwynne" }) do
			mine.name:SetText(name)
			Theme.FitName(mine)
			local wide, room = Steps.Num(mine.name:GetUnboundedStringWidth()), mine.look.name[3]
			r:Log(("%s, %s: %s wide of %s at size %s"):format(key, what, Steps.Show(wide), room, tostring(mine.nameSize)))
			r:Verdict(wide and wide <= room, key .. ", " .. what .. ": the whole name fits")
			local off = Steps.Gap(mine.name:GetCenter(), (Steps.Num(mine:GetLeft()) or 0) + mine.look.name[1])
			r:Verdict(off and math.abs(off) < 1, key .. ", " .. what .. ": in its panel's middle")
			r:Shot("name " .. key .. " " .. what, { behind = _G.PlayerFrame, pad = 60 })
		end
		local began = debugprofilestop()
		for _ = 1, 100 do Theme.FitName(mine) end
		r:Log(("cost: a long name fitted %.4f ms"):format((debugprofilestop() - began) / 100))
	end
end
local function Names(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	for _, class in ipairs(NAMED) do
		NameOn(r, class)
	end
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
end

-- Its tile on the page, clicked.
local function OnPage(r, key, Theme)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	ns.ApplyStyleTheme("game", true)
	CinematicDB.devThemesTwo = nil
	ns.ApplyThemesTwo()
	ns.OpenOptions("Themes 2.0")
	r:Sleep(1)
	local page, tile = ns.themesTwoPage, nil
	for _, one in ipairs(page and page.tiles or {}) do if one.key == key then tile = one end end
	if not (tile and tile:IsVisible()) then return r:Fail("no " .. key .. " tile on the page") end
	local mine = Theme.State()
	tile:Click()
	mine = mine or Theme.State()
	r:Verdict(tile.picked and mine and mine:IsShown(), "a click puts it on")
	r:Verdict(not page.sliders[1]:IsShown() and not page.reset:IsShown(), "no sliders for it")
	-- (Its small picture stays inside the tile: it's bigger than the game's frame.)
	local small = tile.art
	local s, t = small and Steps.Num(small:GetEffectiveScale()), Steps.Num(tile:GetEffectiveScale())
	local l, w = small and Steps.Num(small:GetLeft()), small and Steps.Num(small:GetWidth())
	local tl, tw = Steps.Num(tile:GetLeft()), Steps.Num(tile:GetWidth())
	r:Verdict(s and t and l and w and tl and tw and l * s >= tl * t and (l + w) * s <= (tl + tw) * t, "the small picture is inside its tile, side to side")
	local low, top, name = small and Steps.Num(small:GetBottom()), small and Steps.Num(small:GetTop()), Steps.Num(tile.name:GetTop())
	local up = Steps.Num(tile:GetTop())
	r:Verdict(s and low and top and up and top * s <= up * t, "and under its top edge")
	r:Log(("its bottom is %s points over the name (its lowest row is shadow)"):format(Steps.Show(low and name and s and low * s / t - name)))
	r:Shot("Themes 2.0 page, " .. key .. " picked", { behind = _G.SettingsPanel })
	page.tiles[1]:Click()
	r:Verdict(mine and not mine:IsShown(), "None takes it off")
	if _G.SettingsPanel then _G.SettingsPanel:Hide() end
end

-- Its picture where the game's Classic layout puts your frame, 4 points from the screen's top left (Edit Mode's own preset):
-- what of art over the frame's top is cut off there. The page's small picture, at full size; your real frame isn't moved.
local function AtTheTop(r, Theme)
	local spot = CreateFrame("Frame", nil, UIParent)
	spot:SetSize(232, 100)
	spot:SetPoint("TOPLEFT", 4, -4)
	spot:SetFrameStrata("HIGH")
	local f = Theme.Preview(spot)
	local box = f:GetParent()
	box:SetScale(1)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT")
	r:Sleep(0.5)
	local top, left, edge = Steps.Num(f.art:GetTop()), Steps.Num(f.art:GetLeft()), Steps.Num(UIParent:GetTop())
	r:Log(("in the Classic layout's spot: %s points over the screen's top, %s past its left (shadow and all)"):format(
		Steps.Show(top and edge and top - edge), Steps.Show(left and -left)))
	r:Shot(f.look.key .. " in the Classic layout's spot, the top left", {})
	spot:Hide()
end

-- The steps that use Edit Mode, back to back in the list: it's opened once and left open for the next of them this run
-- takes, and only the last asks to close it, however its own part ended (the user, 2026-12-27: "Open it once").
local USES_EDIT_MODE = { editmode = true, warlockpet = true, druidpet = true, paladinpet = true, magepet = true, hunterpet = true, priestpet = true,
	shamanpet = true, roguepet = true, evokerpet = true, monkpet = true,
	warriorpet = true, deathknightpet = true, demonhunterpet = true }
local function EditModeUp()
	local manager = _G.EditModeManagerFrame
	return manager ~= nil and manager:IsShown()
end
local function InEditMode(body)
	return function(r)
		body(r)
		for i = (r.index or 0) + 1, #(r.steps or {}) do
			if USES_EDIT_MODE[r.steps[i].step.key] then return end
		end
		if EditModeUp() then r:WaitFor("Close Edit Mode.", { check = function() return not EditModeUp() end }) end
	end
end

-- It beside a pet frame that is up, wearing the same look, and your buffs.
local function BesidePet(r, key, Theme)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	-- (Left open by the step before: the game's look is on already, not put on again under Edit Mode.)
	if not (EditModeUp() and ns.db.styleTheme == "game") then ns.ApplyStyleTheme("game", true) end
	CinematicDB.devThemesTwo = { theme = key, tune = {} }
	local ok = ns.ApplyThemesTwo()
	local mine, on = Theme.State()
	if not (ok and on) then return r:Fail(key .. " didn't go on") end
	local pet = _G.PetFrame
	local function Up() return pet and pet:IsVisible() end
	if not Up() then
		r:WaitFor("Call your pet, or open Edit Mode with the button below: it shows the pet frame with you in it.", {
			buttons = { { kind = "editmode" } }, check = Up })
	end
	if not Up() then return r:Skip("no pet frame came up") end
	r:Sleep(1)
	local editing = EditModeUp()
	for _, frame in ipairs({ pet, _G.PlayerFrame, _G.BuffFrame }) do -- (Edit Mode's blue boxes would cover them)
		if editing and frame and frame.Selection then frame.Selection:SetAlpha(0) end
	end
	r:Log(("the pet frame is up: %s, your pet %s"):format(editing and "Edit Mode's" or "your own", tostring(UnitExists("pet"))))
	-- (The pet frame in the look too. No pet out: Edit Mode's, with you in it.)
	local Targets = ns.ThemesTwoTargets
	local _, _, o = Targets.State("pet")
	if not UnitExists(pet.unit or "pet") then o.fixed = "player" end
	o.Soon()
	r:Sleep(0.2)
	local small = o.f
	r:Verdict(small and small:IsVisible() and small.look.key == key and (Steps.Num(_G.PetPortrait:GetAlpha()) or 0) == 0, "the pet frame wears " .. key .. ", the game's is see-through")
	if small then r:Log(("the pet frame's: art %s; file %s; name %s"):format(Rect(small.art), tostring(small.picture), Rect(small.name))) end
	local met = Meets(r, mine) or {}
	-- (Where they meet, the pet frame on a higher level hides our art there, not the other way round.)
	local petLevel, ourLevel = Steps.Num(pet:GetFrameLevel()), Steps.Num(mine:GetFrameLevel())
	r:Log(("levels: the pet frame %s, ours %s"):format(Steps.Show(petLevel), Steps.Show(ourLevel)))
	r:Verdict(met["pet frame"] == false or (met["pet frame"] and petLevel and ourLevel and petLevel > ourLevel),
		"the pet frame is clear of it, or lies over it")
	r:Verdict(met.buffs == false, "your buffs are clear of it")
	r:Shot(key .. " and a pet frame", { behind = { _G.PlayerFrame, pet }, pad = 60 })
	r:Shot(key .. " and a pet frame, the whole screen")
	CinematicDB.devThemesTwo = {}
	ns.ApplyThemesTwo()
	o.fixed = nil
	r:Verdict(Targets.State("pet") == nil and (Steps.Num(_G.PetPortrait:GetAlpha()) or 1) > 0, "None: the pet frame is the game's")
	r:Shot("the game's frame and a pet frame", { behind = { _G.PlayerFrame, pet }, pad = 60 })
	for _, frame in ipairs({ pet, _G.PlayerFrame, _G.BuffFrame }) do
		if editing and frame and frame.Selection then frame.Selection:SetAlpha(1) end
	end
end

-- The game's two portrait options (a class icon in place of a player's face), and the Shoulder Cam's stand-in for your target frame, which shows
-- you with its "Keep the shoulder" on (the user, 2026-12-29: the themes followed neither). One click of yours, on your player frame.
local function IconsAndSelf(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local Targets, MINE, THEIRS = ns.ThemesTwoTargets, "ReplaceMyPlayerPortrait", "ReplaceOtherPlayerPortraits"
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	r:Keep("portraits", { [MINE] = GetCVar(MINE) or "0", [THEIRS] = GetCVar(THEIRS) or "0" })
	ns.ApplyStyleTheme("game", true)
	local _, class = UnitClass("player")
	local key, icon = class:lower(), _G.GetClassAtlas(class)
	local function Wear(theme)
		CinematicDB.devThemesTwo = { theme = theme, tune = {} }
		ns.ApplyThemesTwo()
		r:Sleep(0.3)
	end
	local function State(theme)
		for name, one in pairs(ns) do if type(name) == "string" and name:upper() == "THEMESTWO" .. theme:upper() then return one.State() end end
	end
	local function Icon(f)
		local atlas = f and f.face:GetAtlas()
		r:Log(("the face's picture: %s, texture %s"):format(Steps.Show(atlas), Steps.Show(f and f.face:GetTexture())))
		return type(atlas) == "string" and atlas:lower() == icon:lower()
	end
	SetCVar(MINE, "0")
	Wear(key)
	r:Verdict(not Icon(State(key)), "option off: your face")
	r:Shot("your frame, the option off", { behind = _G.PlayerFrame, pad = 60 })
	SetCVar(MINE, "1")
	r:Sleep(0.3)
	r:Verdict(Icon(State(key)), "option on: your class icon, with nothing else done")
	r:Shot("your frame, the option on", { behind = _G.PlayerFrame, pad = 60 })
	for _, other in ipairs({ "deathknight", "monk" }) do -- (the smallest holes for a face)
		Wear(other)
		r:Verdict(Icon(State(other)), other .. "'s frame: your class icon")
		r:Shot("the " .. other .. " frame, the option on", { behind = _G.PlayerFrame, pad = 60 })
	end
	Wear(key)
	r:Set("shoulderCam", true)
	r:Set("shoulderCamFakeSelf", true)
	r:Set("shoulderCamAlways", true) -- (on wherever you stand; its row's own rule, which goes first, lifted for the step)
	if type(ns.db.frameRules) == "table" and ns.db.frameRules["shoulder:cam"] then
		local rules = _G.CopyTable(ns.db.frameRules)
		rules["shoulder:cam"] = nil
		r:Set("frameRules", rules)
	end
	r:Set("shoulderCamNoticed", true)
	r:Set("outsideCineCameras", true)
	if ns.ApplyShoulderCam then ns.ApplyShoulderCam() end
	r:NeedsOn("Keep the shoulder when selecting yourself", function()
		local s = ns.ShoulderFakeSelfState()
		return s.want and s.rect ~= "", s.why
	end)
	local selects = ns.ShoulderSelfTargetSelects()
	r:WaitFor("Left-click your player frame", { check = function() return ns.ShoulderSelfTargetSelects() > selects end })
	r:Sleep(0.6)
	local stand = ns.ShoulderSelfTargetFrame()
	if not (stand and stand:IsShown()) then return r:Fail("the stand-in for your target frame didn't come up") end
	local f, _, o = Targets.State("self")
	if not f then return r:Fail("the stand-in has no class frame on it") end
	r:Verdict(not UnitExists("target") and f:IsVisible() and o.look.key == key and (Steps.Num(f:GetEffectiveAlpha()) or 1) > 0.9, "you selected yourself: the stand-in wears your class's target frame")
	r:Verdict(Icon(f), "its portrait: your class icon")
	r:Verdict(f.name:GetText() ~= nil and f.level:GetText() == tostring(UnitLevel("player")), "your name and level on it")
	local seen = {}
	local main = stand.TargetFrameContent.TargetFrameContentMain
	for name, part in pairs({ frame = stand.TargetFrameContainer, health = stand.healthbar, power = stand.manabar, name = stand.name, level = main.LevelText, strip = main.ReputationColor }) do
		local alpha = Steps.Num(part:GetAlpha())
		if alpha and alpha > 0 then seen[#seen + 1] = name end
	end
	r:Verdict(#seen == 0, "nothing of its plain look shows " .. table.concat(seen, ", "))
	-- (Where the game's own target frame is, hidden now: ours is hung on that box when you're the real target.)
	local game, off = _G.TargetFrame, {}
	local k, g = Steps.Num(o.host:GetEffectiveScale()), Steps.Num(game:GetEffectiveScale())
	for _, side in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
		local ours, theirs = Steps.Num(o.host[side](o.host)), Steps.Num(game[side](game))
		off[#off + 1] = ours and theirs and k and g and math.abs(ours * k - theirs * g) or -1
	end
	r:Log(("its box to the game's target frame, pixels apart: %.2f, %.2f, %.2f, %.2f; levels: stand-in %d, ours %d"):format(off[1], off[2], off[3], off[4], stand:GetFrameLevel(), f:GetFrameLevel()))
	r:Verdict(math.min(unpack(off)) >= 0 and math.max(unpack(off)) < 1.5, "it's in your target frame's place, as big")
	r:Shot("the stand-in in your look, the option on", { behind = { _G.PlayerFrame, stand }, pad = 60 })
	r:Shot("the stand-in in your look, over the world")
	SetCVar(MINE, "0")
	r:Sleep(0.3)
	r:Verdict(not Icon(f) and not Icon(State(key)), "option off: your face on both, with nothing else done")
	r:Shot("the stand-in in your look, the option off", { behind = { _G.PlayerFrame, stand }, pad = 60 })
	Wear(nil)
	r:Verdict(not f:IsShown() and stand:IsShown() and (Steps.Num(stand.healthbar:GetAlpha()) or 1) > 0, "None: the plain stand-in is back")
	local plain = { face = stand.portrait }
	r:Verdict(not Icon(plain), "None, option off: your face on it")
	r:Shot("the stand-in, None", { behind = { _G.PlayerFrame, stand }, pad = 60 })
	SetCVar(MINE, "1")
	r:Sleep(0.3)
	r:Verdict(Icon(plain), "None, option on: your class icon on it, with nothing else done")
	r:Shot("the stand-in, None, the option on", { behind = { _G.PlayerFrame, stand }, pad = 60 })
	ns.OpenOptions("Themes 2.0")
	r:Sleep(1)
	local tile = ns.themesTwoPage and ns.themesTwoPage.tiles[1]
	r:Verdict(tile and tile:IsVisible() and Icon(tile), "the page's small pictures: your class icon")
	r:Shot("Themes 2.0 page, the option on", { behind = _G.SettingsPanel })
	if _G.SettingsPanel then _G.SettingsPanel:Hide() end
end

-- The Style page's Class and Basic sets (StyleBuilder.lua, ClassSet.lua): the three cards, each part off and on by its own line with the
-- game's frames read after each, the rules, standing still, then Basic and The game's, all by the page's own buttons.
-- The choice as a player has it: saved in the settings, on again after a /reload by itself, and all of it off again.
-- (What's on your screen, and that the Dev page's own pick has no part in it.)
local function ClassOn()
	local Set, _, parts, why = ns.ClassSet, ns.ThemesTwoKit.State()
	local ours, on = ns.CLASS_FRAMES[Set.Yours()].State()
	local main = _G.PlayerFrame.PlayerFrameContainer
	-- (Its alpha can be secret under your frame, faded by its health: then our frame being up is what's checked, and the shot.)
	return ours and on and ours:IsShown() and (Steps.Num(main:GetAlpha()) or 0) == 0 or false, parts, why, main
end
local function Saved(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	CinematicDB.devThemesTwo = nil
	r:Verdict(ns.DEFAULTS.styleClassOn == false, "Class is off for a player who never picked it")
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	ns.ApplyClassSet(true)
	r:Verdict(not ClassOn(), "to start: the game's frame")
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	r:Sleep(0.5)
	r:Verdict(ClassOn(), "Class picked: your class's frame is on")
	r:WaitFor("Click Reload: it should come back by itself", { check = function() return false end, buttons = { { kind = "reload" } } })
end
local function SavedAfter(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Sleep(2)
	local on, parts, why, main = ClassOn()
	r:Verdict(not (CinematicDB.devThemesTwo or {}).theme and ns.db.styleClassOn == true, "after the reload: the choice is in your settings, none on the Dev page")
	r:Verdict(on, "after the reload: your class's frame is on by itself")
	for _, key in ipairs({ "ring", "zone", "cast", "ends" }) do
		local part = parts[key]
		if part and part.on then r:Pass(key .. " is on by itself") else r:Log(("%s: not worn here (%s)"):format(key, tostring(why[key]))) end
	end
	r:Shot("after the reload, the whole screen")
	r:Set("styleClassOn", false)
	ns.ApplyClassSet(true)
	r:Sleep(0.5)
	local left = {}
	for key, part in pairs(select(2, ns.ThemesTwoKit.State())) do if type(part) == "table" and part.on then left[#left + 1] = key end end
	r:Verdict(not ClassOn() and (Steps.Num(main:GetAlpha()) or 1) == 1 and #left == 0, "Class off: all of it the game's again" .. (#left > 0 and ", left: " .. table.concat(left, ", ") or ""))
	r:Shot("Class off, the whole screen")
end

-- What the game's frames show that ours must too (the review of 2026-12-30): a third bar and a shield (stand-ins: most have neither here), the parts
-- you hid, Range Vision's looks on your target. A party back from raid-style and a frame that can't be drawn: offline (themestwo.lua `release`).
local HIDES = { { "Name", "name" }, { "Level", "level" }, { "Numbers", "healthText" }, { "Portrait", "face" }, { "Health", "health" }, { "Power", "power" }, { "Art", "art" } }
local function Missing(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	local Theme = ns.CLASS_FRAMES[ns.ClassSet.Yours()]
	local mine, on, own = Theme.State()
	if not (mine and on) then return r:Fail("your class's frame isn't on") end
	local behind = { behind = _G.PlayerFrame, pad = 60 }
	-- The third bar.
	local real = _G.PlayerFrame.activeAlternatePowerBar
	r:Log(("the game's third bar here: %s, ours %s"):format(tostring(real and real.powerName), tostring(mine.third and mine.third:IsShown())))
	if real and real:IsVisible() then r:Verdict(mine.third ~= nil and mine.third:IsVisible(), "your own third bar is on the frame") end
	-- (Proven on Forever: Retail's frames are its own.)
	if ns.isRetail or not r:Proven("q10f6 (2026-12-29): a stand-in third bar and shield drawn and gone") then
		local fake = CreateFrame("StatusBar", nil, UIParent)
		fake.powerName = "MANA"
		fake:SetMinMaxValues(0, 100)
		fake:SetValue(65)
		own.from = fake
		Theme.Refresh()
		r:Verdict(mine.third ~= nil and mine.third:IsVisible() and (Steps.Num(mine.third:GetValue()) or 65) == 65, "a third bar: up, at the game's value")
		r:Shot("a third bar under the frame, 65% (a stand-in)", behind)
		fake:SetValue(20)
		r:Verdict((Steps.Num(mine.third:GetValue()) or 20) == 20, "and goes with it") -- (secret once a real mana was in it, q7563: the shot's then)
		own.from = nil
		fake:Hide()
		Theme.Refresh()
		r:Verdict(mine.third:IsShown() == (real and real:IsShown() or false), "gone with it")
		-- The shield.
		local shield = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs("player")
		r:Log(("your shield now %s, its bar's value %s"):format(Steps.Show(shield), Steps.Show(mine.shield and mine.shield:GetValue())))
		if mine.shield then
			mine.shield:SetMinMaxValues(0, 100)
			mine.shield:SetValue(30)
			r:Verdict(mine.shield:IsVisible(), "the shield's bar is up")
			r:Shot("a shield of 30% on your health (a stand-in)", behind)
			Theme.Refresh()
		else r:Fail("no shield bar on your frame") end
	end
	-- The parts you hid.
	r:Set("enabled", true)
	r:Set("handleFrames", true)
	r:Set("showInUnits", true)
	for _, each in ipairs(HIDES) do r:Set("unitPartPlayer" .. each[1], true) end
	ns.ApplyUnitFrameParts()
	r:Sleep(1)
	-- (GetAlpha is secret here, q10f6: the alpha each is told instead.)
	local told = {}
	for _, each in ipairs(HIDES) do
		hooksecurefunc(mine[each[2]], "SetAlpha", function(_, alpha) told[each[2]] = Steps.Num(alpha) end)
	end
	for _, each in ipairs(HIDES) do
		local key, part = "unitPartPlayer" .. each[1], each[2]
		r:Set(key, false)
		ns.ApplyUnitFrameParts()
		r:WaitStable(function() return told[part] == 0 end, 0.4, 5)
		local hid = told[part]
		if each[1] ~= "Name" then r:Shot(each[1] .. " hidden", behind) end
		r:Set(key, true)
		ns.ApplyUnitFrameParts()
		r:WaitStable(function() return told[part] == 1 end, 0.4, 5)
		local back = told[part]
		r:Verdict(hid == 0 and back == 1, ("%s: hidden %s, back %s"):format(each[1], Steps.Show(hid), Steps.Show(back)))
	end
	r:Shot("every part back", behind)
	-- Range Vision on your target.
	if not ns.isRetail and r:Proven("q10f6 (2026-12-29): the gray face and the ring on the class frame, the game's again with Class off") then return end
	local RH, RL = ns.RangeHint, ns.RangeLooks
	if not (RH and RL and RL.Frame) then return r:Skip("Range Vision isn't loaded: its part left out") end
	if not Steps.Need(r, "enemyTarget") then return r:Skip("no enemy: Range Vision's part left out") end
	r:Sleep(0.5)
	local theirs = ns.ThemesTwoTargets.State("target")
	if not theirs then return r:Skip("the game's own frame on this one") end
	for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do r:Set(c.key, "none") end
	for key, value in pairs({ handleRangeHint = true, outsideCineRange = true, rangePlaceWhenFrame = "out", rangePlaceAlwaysFrame = true, rangeLookClickRing = false,
		rangeLookSelfHighlight = false, rangeLookFrame = "fade" }) do r:Set(key, value) end
	local function Refresh()
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
	end
	local gray = function() return theirs.face.GetDesaturation and Steps.Num(theirs.face:GetDesaturation()) or -1 end
	RH.FakeSteps(3, 3)
	RH.Fake(false)
	Refresh()
	r:Sleep(1.2)
	r:Verdict(RL.Frame() ~= nil and RL.Frame().portrait == theirs.face, "Range Vision draws on your class frame's face")
	r:Verdict(gray() > 0.95, "out of range: that face is gray (" .. Steps.Show(gray()) .. ")")
	r:Shot("out of range, Faded portrait", { behind = _G.TargetFrame, pad = 60 })
	r:Set("rangeLookFrame", "portraitring")
	Refresh()
	r:Sleep(1.2)
	r:Verdict(gray() < 0.05, "the ring instead: its color back (" .. Steps.Show(gray()) .. ")")
	r:Shot("out of range, Portrait ring", { behind = _G.TargetFrame, pad = 60 })
	r:Set("styleClassOn", false)
	ns.ApplyClassSet(true)
	r:Sleep(0.6)
	r:Verdict(RL.Frame() ~= nil and RL.Frame().portrait == _G.TargetFrame.TargetFrameContainer.Portrait, "Class off: on the game's portrait again")
	r:Shot("Class off, the ring on the game's frame", { behind = _G.TargetFrame, pad = 60 })
	RH.Fake(nil)
	RH.FakeSteps(nil)
end

-- (Your name was gone from your frame and from the focus frame with you in it, in a party, Edit Mode opened once, q0e43: what the game
-- says it is, what our text holds and how it's drawn, at each point.)
local function NameRead(r, mine, when)
	local Targets = ns.ThemesTwoTargets
	local first, last = UnitName("player")
	r:Log(("name, %s: UnitName %s, %s; the game's text %s; in a group %s, edit mode %s"):format(when, Steps.Show(first), Steps.Show(last),
		Steps.Show(_G.PlayerName and _G.PlayerName:GetText()), tostring(IsInGroup()), tostring(_G.EditModeManagerFrame and _G.EditModeManagerFrame:IsShown())))
	for _, one in ipairs({ { "yours", mine }, { "focus", (Targets.State("focus")) }, { "target", (Targets.State("target")) } }) do
		local text = one[2] and one[2].name
		if text then
			local red, green, blue, alpha = text:GetTextColor()
			local font, size = text:GetFont()
			r:Log(("  %s: %s, wide %s, shown %s, alpha %s, color %s %s %s %s, font %s %s, at %s"):format(one[1], Steps.Show(text:GetText()), Steps.Show(text:GetStringWidth()),
				tostring(text:IsShown()), Steps.Show(text:GetAlpha()), Steps.Show(red), Steps.Show(green), Steps.Show(blue), Steps.Show(alpha), tostring(font), Steps.Show(size), Rect(text)))
		end
	end
end

-- Your name through Edit Mode, solo, your class's icon for a face as in q0e43: before it, while it's open, after it.
local function EditName(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("portraits", { ReplaceMyPlayerPortrait = GetCVar("ReplaceMyPlayerPortrait") }) -- (putBack sets it again)
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	local function Both() return UnitIsUnit("target", "player") and UnitIsUnit("focus", "player") end
	if not Both() then r:WaitFor("Target and focus yourself", { check = Both, buttons = { { kind = "targetfocus" } } }) end
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	local mine, on = ns.CLASS_FRAMES[ns.ClassSet.Yours()].State()
	if not (mine and on) then return r:Fail("your class's frame isn't on") end
	local edit, host = _G.EditModeManagerFrame, _G.PlayerFrame
	local function Look(when)
		NameRead(r, mine, when)
		r:Shot("your frame, " .. when, { behind = host, pad = 60 })
		r:Shot("the whole screen, " .. when)
	end
	r:Sleep(1)
	Look("as it was")
	SetCVar("ReplaceMyPlayerPortrait", "1")
	r:Sleep(1)
	Look("your class icon on")
	r:WaitFor("Open Edit Mode", { check = function() return edit:IsShown() end, buttons = { { kind = "editmode" } } })
	NameRead(r, mine, "Edit Mode just opened")
	r:Sleep(1)
	Look("Edit Mode open")
	r:WaitFor("Close Edit Mode", { check = function() return not edit:IsShown() end })
	NameRead(r, mine, "Edit Mode just closed")
	r:Sleep(1)
	Look("Edit Mode closed")
	ns.CLASS_FRAMES[ns.ClassSet.Yours()].Refresh()
	r:Sleep(0.5)
	Look("brought up to date again")
	r:Set("styleClassOn", false)
	ns.ApplyClassSet(true)
	r:Sleep(0.5)
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	r:Sleep(0.5)
	Look("Class off and on")
end

-- Your name the first time Class comes on after the game is started (blank then in q0e43), and beside it five texts in the
-- same font and size, written in the same moment, each then written again another way. (All drawn in q6598: not the cause.)
local function ColdName(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Log(("in the game for %.0f s, since the game started %s s"):format(GetTime(), _G.GetSessionTime and Steps.Show(_G.GetSessionTime()) or "?"))
	-- (Run in a game open for 37 minutes, qe22d: nothing to learn, the font was used already.)
	local open = _G.GetSessionTime and Steps.Num(_G.GetSessionTime())
	if open and open > 600 then
		return r:Skip(("setup not met: this game has been open for %d min. Close it fully, start it again, and run this first"):format(open / 60))
	end
	r:Keep("snapshot", ns.StyleSnapshot())
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	local function Both() return UnitIsUnit("target", "player") and UnitIsUnit("focus", "player") end
	if not Both() then r:WaitFor("Target and focus yourself", { check = Both, buttons = { { kind = "targetfocus" } } }) end
	local FILE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Fonts\\Marcellus-Regular.ttf"
	local board = CreateFrame("Frame", nil, UIParent)
	board:SetSize(260, 130)
	board:SetPoint("CENTER", 0, 120)
	board:SetFrameStrata("HIGH")
	local WAYS = {
		{ "Left Alone" },
		{ "Written Again", function(text, words) text:SetText(words) end },
		{ "Emptied First", function(text, words) text:SetText("") text:SetText(words) end },
		{ "Font Again", function(text) text:SetFont(FILE, 8.5, "") text:SetFont(FILE, 10, "") end },
		{ "Other Words", function(text) text:SetText("Something Else") end },
	}
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	for i, way in ipairs(WAYS) do
		local mark = board:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		mark:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 24)
		mark:SetText(i .. ".")
		way.text = board:CreateFontString(nil, "OVERLAY")
		way.took = way.text:SetFont(FILE, 10, "")
		way.text:SetPoint("TOPLEFT", 30, -6 - (i - 1) * 24)
		way.text:SetTextColor(1, 0.87, 0.45)
		way.text:SetText(way[1])
	end
	local function Wide(when)
		local said = {}
		for i, way in ipairs(WAYS) do said[i] = ("%s %s"):format(way[1], Steps.Show(way.text:GetStringWidth())) end
		r:Log(("controls, %s: %s"):format(when, table.concat(said, ", ")))
	end
	Wide("written")
	for _, way in ipairs(WAYS) do r:Log(("  %s: SetFont %s"):format(way[1], tostring(way.took))) end
	local mine, on = ns.CLASS_FRAMES[ns.ClassSet.Yours()].State()
	if not (mine and on) then
		board:Hide()
		return r:Fail("your class's frame isn't on")
	end
	NameRead(r, mine, "Class just on")
	r:Sleep(0.1)
	Wide("0.1 s")
	r:Shot("the controls as written", { behind = board })
	r:Shot("your frame, the first time", { behind = _G.PlayerFrame, pad = 60 })
	r:Sleep(2.5)
	for _, way in ipairs(WAYS) do
		if way[2] then way[2](way.text, way[1]) end
	end
	r:Sleep(0.5)
	Wide("each its own way")
	r:Shot("the controls, each its own way", { behind = board })
	NameRead(r, mine, "after the last write")
	r:Shot("your frame, after the last write", { behind = _G.PlayerFrame, pad = 60 })
	r:Shot("the whole screen")
	board:Hide()
end

-- The numbers on yours, your third bar, your target and focus (you) and your pet if it's out: the game's own words, in each of its styles.
local function NumbersStep(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("portraits", { statusText = GetCVar("statusText"), statusTextDisplay = GetCVar("statusTextDisplay") }) -- (putBack sets each again)
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	local function Both() return UnitIsUnit("target", "player") and UnitIsUnit("focus", "player") end
	if not Both() then r:WaitFor("Target and focus yourself", { check = Both, buttons = { { kind = "targetfocus" } } }) end
	-- (The game writes its numbers anew as statusText changes, not for the style alone.)
	local function Style(on, how)
		SetCVar("statusTextDisplay", how)
		SetCVar("statusText", on == "1" and "0" or "1")
		SetCVar("statusText", on)
		r:Sleep(0.5)
	end
	local host, Targets = _G.PlayerFrame, ns.ThemesTwoTargets
	Style("1", "BOTH")
	r:Shot("the game's frames, both", { behind = host, pad = 60 })
	r:Shot("the game's target frame, both", { behind = _G.TargetFrame, pad = 60 })
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	local mine, on = ns.CLASS_FRAMES[ns.ClassSet.Yours()].State()
	if not (mine and on) then return r:Fail("your class's frame isn't on") end
	local FIELDS = { "TextString", "LeftText", "RightText" }
	local function Same(what, bar, texts)
		if not (bar and texts) then return r:Log(what .. ": none here") end
		local parts, wrong = {}, false
		for i, field in ipairs(FIELDS) do
			local game, ours = bar[field] and bar[field]:GetText(), texts[i]:GetText()
			local hidden = issecretvalue and (issecretvalue(game) or issecretvalue(ours))
			if not hidden and (game or "") ~= (ours or "") then wrong = true end
			parts[i] = hidden and ("secret (ours %s wide)"):format(Steps.Show(texts[i]:GetStringWidth())) or ("%s / %s"):format(tostring(game), tostring(ours))
		end
		r:Log(("%s: middle %s; left %s; right %s"):format(what, parts[1], parts[2], parts[3]))
		r:Verdict(not wrong, what .. ": says what the game's does, where it can be read")
	end
	r:Verdict(mine.copied == true, "yours copies the game's words")
	r:Sleep(0.5)
	NameRead(r, mine, "class on, before a party")
	r:Shot("your frame, before a party", { behind = host, pad = 60 })
	-- (The small ones, the tightest: your pet and one party member, waited for, never skipped unseen.)
	local function Up(key)
		local f, _, o = Targets.State(key)
		return f and o and o.host:IsVisible() and f or nil
	end
	local function Member()
		local pool = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
		if not pool then return end
		for member in pool:EnumerateActive() do if Up(member) then return member end end
	end
	if not Up("pet") then r:WaitFor("Call your pet out", { check = function() return Up("pet") ~= nil end, buttons = { "No pet" } }) end
	if not Member() then
		r:WaitFor("Be in a party with another player, raid-style party frames off (Edit Mode, Party Frames)",
			{ check = function() return Member() ~= nil end, buttons = { "No party", { kind = "editmode" } } })
	end
	NameRead(r, mine, "with a party")
	local edit = _G.EditModeManagerFrame
	if edit and edit:IsShown() then
		r:WaitFor("Close Edit Mode", { check = function() return not edit:IsShown() end })
		r:Sleep(1)
		NameRead(r, mine, "Edit Mode closed")
	end
	r:Log(("pet frame %s, party member %s, raid-style %s, in a group %s"):format(tostring(Up("pet") ~= nil), tostring(Member() ~= nil),
		tostring(ns.RaidStyleParty and ns.RaidStyleParty()), tostring(IsInGroup())))
	for _, style in ipairs({ { "1", "BOTH" }, { "1", "NUMERIC" }, { "1", "PERCENT" }, { "0", "NUMERIC" } }) do
		Style(style[1], style[2])
		local name = style[1] == "0" and "none" or style[2]:lower()
		NameRead(r, mine, name)
		Same(name .. ", health", host.healthbar, mine.healthTexts)
		Same(name .. ", power", host.manabar, mine.powerTexts)
		Same(name .. ", third bar", mine.third and mine.third:IsShown() and host.activeAlternatePowerBar or nil, mine.thirdTexts)
		r:Shot("your frame, " .. name, { behind = host, pad = 60 })
		if name == "both" or name == "numeric" then
			for _, one in ipairs({ { "target", "target" }, { "focus", "focus" }, { "pet", "pet" }, { "party member", Member() } }) do
				local what, f, _, o = one[1], Targets.State(one[2])
				if f and o and o.host:IsVisible() then
					Same(name .. ", " .. what .. " health", o.host.healthbar, f.healthTexts)
					Same(name .. ", " .. what .. " power", o.host.manabar, f.powerTexts)
					r:Log(("%s at %s"):format(what, Rect(f)))
					if what ~= "focus" then r:Shot(("your %s, %s"):format(what, name), { behind = o.host, pad = 60 }) end
				else r:Log(what .. ": no class frame up") end
			end
		end
	end
end

-- The set in a real fight: a real shield, your own third bar and the party's frames where there are any.
local function LiveFight(r)
	if InCombatLockdown() then return r:Skip("in a fight already: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	for key, value in pairs(ns.ClassSet.DEFAULTS) do r:Set(key, value) end
	ns.ApplyStyleTheme("game", true)
	r:Set("styleClassOn", true)
	ns.ApplyClassSet(true)
	local mine, on = ns.CLASS_FRAMES[ns.ClassSet.Yours()].State()
	if not (mine and on) then return r:Fail("your class's frame isn't on") end
	local Targets, _, class = ns.ThemesTwoTargets, UnitClass("player")
	local function Now(when)
		local real, pet = _G.PlayerFrame.activeAlternatePowerBar, Targets.State("pet")
		r:Log(("%s: %s, spec %s; the game's third bar %s shown %s, ours %s at %s; your shield %s, its bar %s; pet %s"):format(when, tostring(class),
			tostring(GetSpecialization and GetSpecialization()), tostring(real and real.powerName), tostring(real and real:IsShown()), tostring(mine.third and mine.third:IsShown()),
			mine.third and Rect(mine.third) or "none", Steps.Show(UnitGetTotalAbsorbs("player")), Steps.Show(mine.shield:GetValue()), pet and Rect(pet) or "none"))
		r:Verdict((real and real:IsVisible() or false) == (mine.third and mine.third:IsVisible() or false), when .. ": a third bar when the game has one, none when not")
		local pool, worn, all = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool, 0, 0
		if pool then
			for host in pool:EnumerateActive() do
				if host:IsVisible() then
					all = all + 1
					if Targets.State(host) then worn = worn + 1 end
				end
			end
		end
		r:Log(("%s: in a group %s, %d party frames up, %d in a look"):format(when, tostring(IsInGroup()), all, worn))
		if all > 0 then r:Verdict(worn == all, when .. ": every party frame wears a look") end
	end
	Now("before the fight")
	r:Shot("before the fight, the whole screen")
	if not Steps.Need(r, "fight", { ask = "Hit one easy mob or a training dummy. Use a shield spell on yourself if you have one." }) then return r:Skip("no fight") end
	r:Sleep(4)
	Now("in the fight")
	r:Verdict(mine:IsVisible() and mine.health:IsVisible() and mine.power:IsVisible(), "the frame and both bars stay up in the fight")
	r:Shot("in the fight, the whole screen")
	r:Sleep(3)
	r:Shot("in the fight, a little later")
	Steps.Need(r, "outOfFight")
	Now("after the fight")
	r:Set("styleClassOn", false)
	ns.ApplyClassSet(true)
	r:Sleep(0.5)
	r:Verdict(not mine:IsShown(), "Class off after the fight: yours is the game's")
	r:Shot("Class off after the fight")
end

local function NoOrc(r) -- (why the Orc's steps can't run: said, and the step left)
	local why = not ns.RACE_FRAMES and "the game wasn't restarted, Dev/RaceCard.lua isn't loaded"
		or ns.AddonUp("EllesmereUIUnitFrames") and "EllesmereUI's unit frames are on, the game's are gone"
	if why then r:Skip("setup not met: " .. why) return true end
	-- (Waited for, never skipped: q5ed0 came up in a dungeon fight and checked nothing.)
	if not Steps.Need(r, "outOfFight") then r:Skip("still in a fight") return true end
end
-- The Style page's Race card, clicked: the Orc on your own frame and nothing else, off by a second click, off too as Class is picked.
local function RaceCard(r)
	if NoOrc(r) then return end
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local P, Set, Targets, Panel = ns.stylePage, ns.ClassSet, ns.ThemesTwoTargets, _G.SettingsPanel
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	for key, value in pairs(Set.DEFAULTS) do r:Set(key, value) end
	CinematicDB.devThemesTwo = {}
	ns.ApplyStyleTheme("game", true)
	ns.ApplyClassSet(true)
	pcall(ns.OpenOptions, "Style General")
	r:Sleep(1)
	if not (P.root and P.root:IsVisible()) then return r:Fail("the Style page didn't open") end
	P.Go("home")
	local cards, frame = P.sets.list, _G.PlayerFrame
	local function Worn()
		local mine, on = ns.CLASS_FRAMES.orc.State()
		return on and mine ~= nil and mine:IsVisible()
	end
	r:Shot("the four cards, the game's on", { behind = Panel })
	local began = debugprofilestop()
	cards.race:Click()
	r:Log(("Race clicked: put on in %.1f ms"):format(debugprofilestop() - began))
	r:Sleep(0.7)
	local _, aiming = Targets.State("target")
	r:Verdict(Worn() and not aiming and ns.ThemesTwoKit.State() == nil, "a click: the Orc on your frame, the target, map and bars the game's")
	r:Shot("Race picked, its card lit", { behind = Panel })
	cards.race:Click()
	r:Sleep(0.5)
	r:Verdict(not Worn(), "a second click: off")
	r:Shot("off again", { behind = { Panel, frame } })
	cards.race:Click()
	r:Sleep(0.3)
	cards.class:Click()
	r:Sleep(0.7)
	local _, class = ns.CLASS_FRAMES[Set.Yours()].State()
	r:Verdict(not Worn() and class and Set.On(), "Class picked over it: your class's frame, the Orc gone")
	r:Shot("Class picked over Race", { behind = Panel })
end

local function Sets(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local P, Set, Targets, Kit, Panel = ns.stylePage, ns.ClassSet, ns.ThemesTwoTargets, ns.ThemesTwoKit, _G.SettingsPanel
	if not (P and P.sets) then return r:Fail("the sets aren't on the Style page") end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	for key, value in pairs(Set.DEFAULTS) do r:Set(key, value) end
	for _, key in ipairs({ "ufStyle", "abStyle", "minimapStyle", "plateCastOn_PLAYER" }) do if ns.DEFAULTS[key] ~= nil then r:Set(key, false) end end
	CinematicDB.devThemesTwo = {}
	ns.ApplyStyleTheme("codex", true)
	ns.ApplyClassSet(true) -- (your own pick off: q23df's first shot still had it)
	local function Both() return UnitIsUnit("target", "player") and UnitIsUnit("focus", "player") end
	if not Both() then r:WaitFor("Target and focus yourself", { check = Both, buttons = { { kind = "targetfocus" } } }) end
	pcall(ns.OpenOptions, "Style General")
	r:Sleep(1)
	if not (P.root and P.root:IsVisible()) then return r:Fail("the Style page didn't open") end
	P.Go("home")
	r:Shot("the three cards", { behind = Panel })
	local S, cards = P.sets, P.sets.list
	local began = debugprofilestop()
	cards.class:Click()
	r:Log(("Class clicked: its builder made and the look put on in %.1f ms"):format(debugprofilestop() - began))
	r:Sleep(1)
	r:Verdict(P.view == "class" and Set.On(), "Class: on, its builder open")
	local page, class = P.pages.class, Set.Yours()
	for _, row in ipairs(page.rows) do r:Verdict(row.switch.value == true, row.id .. ": its switch is on as the page opens") end
	local whole
	for _, theme in ipairs(ns.THEMES_TWO) do if theme.key == class then whole = theme.whole end end
	r:Shot("the Class builder", { behind = Panel })
	local cut = select(1, ns.PageLayoutFindings(P.root))
	r:Verdict(#(cut or {}) == 0, "no words cut" .. (cut and #cut > 0 and ": " .. table.concat(cut, ", ") or ""))
	-- (Each part as it is on your screen: ours on, and what our kit says of its four.)
	local function Worn(id)
		local _, parts, why = Kit.State()
		if id == "player" then return select(2, whole.State()) and true or false end
		if id == "target" then return Targets.State("target") ~= nil and Targets.State("focus") ~= nil end
		if id == "pet" or id == "party" then return nil end -- (none out: the offline checks have them)
		local key = id == "minimap" and "ring" or id == "bar" and "ends" or id
		return parts[key] ~= nil and parts[key].on and true or false, why[key]
	end
	for i, part in ipairs(Set.PARTS) do
		local was, said = Worn(part.id)
		page.rows[i]:Click()
		r:Sleep(0.3)
		local off = Worn(part.id)
		page.rows[i].switch:Click()
		r:Sleep(0.3)
		local on = Worn(part.id)
		if was == nil then r:Log(part.id .. ": none out, only its line tried")
		elseif not was and (part.id == "player" or part.id == "target") then r:Fail(part.id .. ": the class's frame isn't on it")
		elseif not was then r:Log(("%s: not worn here (%s)"):format(part.id, tostring(said)))
		else r:Verdict(off == false and on == true, part.id .. ": its line takes it off your screen and puts it on again") end
		r:Verdict(Set.Get(part.key) == true, part.id .. ": its switch is on again")
	end
	page.rows[2]:Click()
	page.rows[5]:Click()
	r:Sleep(0.5)
	r:Shot("Target and Minimap off: the game's in the picture", { behind = Panel })
	page.rows[2]:Click()
	page.rows[5]:Click()
	page.rares:GetScript("OnEnter")(page.rares)
	r:Sleep(0.3)
	r:Shot("Rares & Elites pointed at: the dragon", { behind = Panel })
	page.rares:GetScript("OnLeave")(page.rares)
	S.tiles[4]:GetScript("OnEnter")(S.tiles[4])
	r:Sleep(0.3)
	r:Shot("the Hunter pointed at", { behind = Panel })
	S.tiles[4]:GetScript("OnLeave")(S.tiles[4])
	began = debugprofilestop()
	for _ = 1, 9 do S.on:Click() end
	r:Log(("the strip to its end, nine classes drawn: %.1f ms"):format(debugprofilestop() - began))
	r:Sleep(0.5)
	r:Shot("the strip's end", { behind = Panel })
	-- Standing still: nothing plays, each sheet on its first picture (the shot shows it whole or not).
	local mine = whole.State()
	local function Playing()
		local n = 0
		for _, one in ipairs(mine.burning or {}) do if one[1]:IsPlaying() then n = n + 1 end end
		return n
	end
	local all = #(mine.burning or {})
	r:Verdict(Playing() == all, ("Animation on: all of it plays (%d of %d)"):format(Playing(), all))
	page.moves:Click()
	r:Sleep(0.3)
	r:Verdict(Playing() == 0, "Animation off: nothing plays")
	ns.TestKit.CloseSettings()
	r:Sleep(0.5)
	r:Shot("your frame, standing still", { behind = _G.PlayerFrame, pad = 60 })
	r:Shot("the whole screen, Class on")
	pcall(ns.OpenOptions, "Style General")
	r:Sleep(0.5)
	r:Verdict(P.view == "home", "opened again: the first view")
	r:Shot("the cards, Class on", { behind = Panel })
	cards.basic:Click()
	r:Sleep(1)
	r:Verdict(P.view == "basic" and not Set.On() and ns.db.styleTheme == "codex" and not select(2, whole.State()), "Basic: its own theme again, the class's off")
	r:Shot("the Basic builder", { behind = Panel })
	r:Verdict(ns.SettingsPageBack() and P.view == "home", "mouse button 4's way back: the first view")
	cards.game:Click()
	r:Sleep(0.5)
	r:Verdict(Set.Now() == "game" and P.view == "home" and Targets.State("target") == nil and Kit.State() == nil, "The game's: nothing of ours left on")
	ns.TestKit.CloseSettings()
	r:Sleep(0.5)
	r:Shot("the whole screen, The game's")
end

-- Theme Look on the Class page, by its own buttons: a class's whole set in HD, in SD, in Auto, on your screen and in the page's picture.
-- (key, title: the class's, as its files are named; own: its frame's look; close: a shot of each part of its own too.)
local function ThemeLook(r, key, title, own, close)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	local P, Set, Targets, Kit, Panel = ns.stylePage, ns.ClassSet, ns.ThemesTwoTargets, ns.ThemesTwoKit, _G.SettingsPanel
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
	for key, value in pairs(Set.DEFAULTS) do r:Set(key, value) end
	for _, key in ipairs({ "ufStyle", "abStyle", "minimapStyle", "plateCastOn_PLAYER" }) do if ns.DEFAULTS[key] ~= nil then r:Set(key, false) end end
	r:Set("styleClassTheme", key)
	CinematicDB.devThemesTwo = {}
	ns.ApplyStyleTheme("game", true)
	local function You() return UnitIsUnit("target", "player") end
	if not You() then r:WaitFor("Target yourself", { check = You, buttons = { { kind = "targetself" } } }) end
	Targets.Pretend(key:upper())
	pcall(ns.OpenOptions, "Style General")
	r:Sleep(1)
	if not (P.root and P.root:IsVisible()) then return r:Fail("the Style page didn't open") end
	P.Go("home")
	P.sets.list.class:Click()
	r:Sleep(1)
	local row = P.pages.class.quality
	local over = r:Overlaps(row.pick, P.root, { row.name }) or {}
	r:Verdict(#over == 0 and Steps.Gap(row.pick:GetLeft(), row.name:GetRight()) and Steps.Gap(row.pick:GetLeft(), row.name:GetRight()) > 4,
		"Theme Look: its buttons clear of its name and all else " .. table.concat(over, ", "))
	for _, each in ipairs({ row, P.pages.class.moves, P.pages.class.others, P.pages.class.rares }) do
		r:Verdict(not each.name:IsTruncated(), "its name whole: " .. tostring(each.name:GetText()) .. (" (%.0f wide)"):format(each.name:GetWidth())) -- (qdc65: "Theme Lo..." passed)
	end
	r:Log(("Character Models on Standard: %s; Auto comes to %s"):format(tostring(ns.StandardModels()), Set.SD() and "SD" or "HD"))
	local auto = Set.SD()
	local bar, main = _G.PlayerCastingBarFrame, _G.MainActionBar
	local seen = {}
	for i, look in ipairs({ "HD", "SD", "auto" }) do
		local button = row.pick.buttons[({ HD = 2, SD = 3, auto = 1 })[look]]
		local began = debugprofilestop()
		button:Click()
		local clicked = debugprofilestop() - began
		r:Sleep(0.4)
		local want = look == "SD" or look == "auto" and auto
		local you, target = own.State(), Targets.State("target")
		local _, parts, apart = Kit.State()
		local said = {}
		for name, region in pairs({ map = parts.ring, zone = parts.zone, cast = parts.cast, ends = parts.ends and parts.ends.left }) do
			said[name] = region and region:GetTexture()
			if region == nil or not said[name] then r:Log(("%s: no %s: %s"):format(look, name, tostring(apart[name == "map" and "ring" or name]))) end
		end
		seen[look] = said
		r:Verdict(Set.Get("styleClassLook") == look and button.on, look .. ": picked by its button")
		r:Verdict(you and target and (you.picture == title .. "FrameSD") == want and (target.picture == title .. "TargetSD") == want
			and you.picture:find("^" .. title) and target.picture:find("^" .. title) and you.art:GetTexture() and target.art:GetTexture() and true or false,
			("%s: your frame %s, your target's %s"):format(look, tostring(you and you.picture), tostring(target and target.picture)))
		local gone = {}
		local function There(file) return (_G.GetFileIDFromPath(ns.TEXTURES .. file) or 0) ~= 0 end -- (a texture reads as set with no file there: rule forever.texture.missing-file-tell)
		for _, flame in ipairs(you and you.flames or {}) do if not There(flame.file .. (want and "SD" or "Small")) then gone[#gone + 1] = tostring(flame.file) end end
		for _, part in ipairs({ "Frame", "Target", "Little", "MapRing", "MapSquare", "ZonePanel", "CastBar", "BarEnd" }) do
			if want and not There(title .. part .. "SD") then gone[#gone + 1] = part end
		end
		r:Verdict(#gone == 0, look .. ": each moving piece has its picture " .. table.concat(gone, ", "))
		r:Log(("%s: the click %.1f ms"):format(look, clicked))
		if i < 3 then
			r:Shot("the Class page, " .. look, { behind = Panel })
			ns.TestKit.CloseSettings()
			bar:SetAlpha(1)
			bar:SetMinMaxValues(0, 1)
			bar:SetValue(0.6)
			bar.Text:SetText("Lightning Bolt")
			bar:Show()
			r:Sleep(0.4)
			r:Shot("the whole screen, " .. look)
			if close then
				r:Shot("your frame, " .. look, { behind = _G.PlayerFrame, pad = 60 })
				r:Shot("your target, " .. look, { behind = _G.TargetFrame, pad = 60 })
				r:Shot("the minimap, " .. look, { behind = _G.MinimapCluster, pad = 30 })
				if not ns.isRetail then -- (no square map there; our Minimap page's, for the shot)
					for name, value in pairs({ mmSquareBorderSize = 2, mmBorderColor = "theme", mmHeaderInside = false, mmScale = 1 }) do r:Set(name, value) end
					local function Square(on)
						r:Set("mmSquare", on)
						r:Set("minimapStyle", on)
						ns.RefreshMinimapStyle()
						r:Sleep(0.4)
					end
					Square(true)
					local ring = select(2, Kit.State()).ring
					r:Verdict(ring and ring.on and ring.square and ring:IsVisible() and There(title .. "MapSquare" .. (want and "SD" or "")), look .. ": its square frame is on a square map, its picture there")
					r:Shot("the square minimap, " .. look, { behind = _G.MinimapCluster, pad = 30 })
					Square(false)
				end
			end
			bar:Hide()
			local wrong = {}
			for _, rank in ipairs(close and {} or { "rare", "rareelite", "elite" }) do -- (the dragons are no class's: seen with the Shaman, q59b5)
				Targets.Pretend(rank, "foe")
				r:Sleep(0.1)
				local f = Targets.State("target")
				if not (f and f:IsVisible() and f.art:GetTexture() and f.look.key == rank and (f.picture:find("SD$") ~= nil) == want) then wrong[#wrong + 1] = rank .. "=" .. tostring(f and f.picture) end
				r:Shot(("%s, %s"):format(rank, look), { behind = _G.TargetFrame, pad = 60 })
			end
			Targets.Pretend(key:upper())
			if not close then r:Verdict(#wrong == 0, look .. ": the dragons on your target " .. table.concat(wrong, ", ")) end
			pcall(ns.OpenOptions, "Style General")
			r:Sleep(0.6)
			if P.view ~= "class" then P.Go("class") end
			r:Sleep(0.3)
		end
	end
	local same = {}
	for name, file in pairs(seen.HD) do if file == seen.SD[name] then same[#same + 1] = name end end
	r:Verdict(#same == 0 and seen.HD.map and seen.HD.ends and true or false, "map ring, zone, cast bar and bar ends: another picture in SD " .. table.concat(same, ", "))
	P.sets.tiles[1]:GetScript("OnLeave")(P.sets.tiles[1])
	r:Verdict(main:IsShown() and Set.HasSD(key), "it has SD pictures")
	ns.TestKit.CloseSettings()
	Targets.Pretend(nil)
end

ns.TestKit.Define({
	name = "themestwo",
	key = "themesTwoTest",
	title = "Themes 2.0 art",
	gamepad = false,
	about = "the crests drawn on a board and on your player frame, screenshots, nothing to do",
	files = { "Camera/ShoulderCam.lua", "Dev/ThemesTwo.lua", "Dev/ThemesTwoHonor.lua", "Style/Class/ClassUnits.lua", "Style/Class/ClassFrames.lua", "Dev/ThemesTwoPanels.lua", "Style/Class/ClassKit.lua", "Style/Class/ClassSet.lua", "Style/Class/StyleBuilder.lua", "Style/StylePage.lua", "Dev/ThemesTwoTest.lua" },
	context = function()
		return ("Themes 2.0: %d looks, style theme %s"):format(#ns.THEMES_TWO, tostring(ns.db.styleTheme))
	end,
	putBack = function(extra)
		ns.ThemesTwoTargets.pretend = nil
		local said = {}
		if extra.kept then
			CinematicDB.devThemesTwo = type(extra.kept.was) == "table" and extra.kept.was or nil
			ns.ApplyClassSet(true)
			said[#said + 1] = "your Themes 2.0 choice"
		end
		if type(extra.portraits) == "table" then
			for name, value in pairs(extra.portraits) do SetCVar(name, value) end
			said[#said + 1] = "the game's portrait options"
		end
		if type(extra.snapshot) == "table" and ns.RestoreStyleSnapshot then
			ns.RestoreStyleSnapshot(extra.snapshot)
			said[#said + 1] = "your style"
			if ns.RefreshMinimapStyle then ns.RefreshMinimapStyle() end
		end
		return #said > 0 and (table.concat(said, " and ") .. " put back") or "nothing of its own"
	end,
	steps = {
		{ key = "files", title = "the files", proven = "themestwo q427f, 2026-12-26, both clients: every file has an id", run = function(r)
			local seen, probe = {}, UIParent:CreateTexture(nil, "BACKGROUND")
			probe:SetAlpha(0)
			for _, theme in ipairs(ns.THEMES_TWO) do
				for _, piece in ipairs(theme.pieces) do
					if not seen[piece.file] then
						seen[piece.file] = true
						local id = GetFileIDFromPath and GetFileIDFromPath(piece.file)
						probe:SetTexture(piece.file)
						r:Log(("%s: id %s, texture's %s"):format(piece.file, tostring(id),
							tostring(probe.GetTextureFileID and probe:GetTextureFileID())))
					end
				end
			end
			probe:SetTexture(nil)
			probe:Hide()
			r:Pass("ids logged, the shots decide")
		end },
		{ key = "board", title = "all the art on a board", proven = "themestwo q427f, 2026-12-26, both clients: all 12 draw", run = function(r)
			local board = CreateFrame("Frame", nil, UIParent)
			board:SetSize(840, 480)
			board:SetPoint("CENTER", UIParent, "CENTER", 0, -40)
			board:SetFrameStrata("HIGH")
			for i, theme in ipairs(ns.THEMES_TWO) do
				local cell = CreateFrame("Frame", nil, board)
				cell:SetSize(210, 160)
				cell:SetPoint("TOPLEFT", ((i - 1) % 4) * 210, -math.floor((i - 1) / 4) * 160)
				ns.ThemesTwoLay(cell, {}, theme, 105, -85, 1, 0, 0)
				local name = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				name:SetPoint("BOTTOM", 0, 2)
				name:SetText(theme.name .. (theme.option and (": " .. theme.option) or ""))
			end
			r:Shot("board", { behind = board })
			board:Hide()
			r:Pass("board drawn")
		end },
		{ key = "frame", title = "each on your player frame", proven = "themestwo q427f, 2026-12-26, both clients: behind the portrait and ring", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			r:Sleep(1)
			local holder = _G.PlayerFrame.PlayerFrameContainer
			local art, portrait = holder.FrameTexture, holder.PlayerPortrait
			r:Log(("player frame shown %s, alpha %s, scale %s, art shown %s alpha %s atlas %s"):format(tostring(_G.PlayerFrame:IsVisible()),
				Steps.Show(_G.PlayerFrame:GetEffectiveAlpha()), Steps.Show(_G.PlayerFrame:GetEffectiveScale()), tostring(art:IsShown()),
				Steps.Show(art:GetAlpha()), tostring(art.GetAtlas and art:GetAtlas())))
			r:Log("container " .. Rect(holder) .. "; art " .. Rect(art) .. "; portrait " .. Rect(portrait))
			-- (Its alpha is secret to us, and a class with a second bar shows AlternatePowerFrameTexture: q427f.)
			local other = holder.AlternatePowerFrameTexture
			r:Verdict(_G.PlayerFrame:IsVisible() and (art:IsShown() or (other and other:IsShown())),
				"the game's own player frame is what shows")
			for _, theme in ipairs(ns.THEMES_TWO) do
				CinematicDB.devThemesTwo = { theme = theme.key, tune = {} }
				local ok, why = ns.ApplyThemesTwo()
				local pool = ns.ThemesTwoState()
				local shown = 0
				for _, texture in ipairs(pool) do if texture:IsShown() then shown = shown + 1 end end
				r:Verdict(ok and shown == #theme.pieces, ("%s: %d of %d pieces shown %s"):format(theme.key, shown, #theme.pieces, why or ""))
				r:Shot(theme.key, { behind = _G.PlayerFrame, pad = 50 })
			end
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			local pool, panel = ns.ThemesTwoState()
			local left = panel:IsShown() and 1 or 0
			for _, texture in ipairs(pool) do if texture:IsShown() then left = left + 1 end end
			r:Verdict(left == 0, "None: nothing of ours left on the frame (" .. left .. ")")
			r:Shot("none", { behind = _G.PlayerFrame, pad = 50 })
		end },
		{ key = "honor", title = "Honor on your player frame", proven = "themestwo q8349, 2026-12-26, forever: full color, even fades, third bar, None", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			r:Sleep(1)
			local frame = _G.PlayerFrame
			local container, main = frame.PlayerFrameContainer, frame.PlayerFrameContent.PlayerFrameContentMain
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			local mine, on = ns.ThemesTwoHonor.State()
			if not (ok and on) then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			r:Sleep(0.5)
			r:Log(("levels: frame %d, ours %d, bars %d, the game's icons %d, combo points' box %s"):format(frame:GetFrameLevel(), mine:GetFrameLevel(),
				mine.health:GetFrameLevel(), frame.PlayerFrameContent.PlayerFrameContentContextual:GetFrameLevel(),
				tostring(_G.PlayerBottomManagedFrameContainer and _G.PlayerBottomManagedFrameContainer:GetFrameLevel())))
			r:Log("health " .. Rect(mine.health) .. "; power " .. Rect(mine.power) .. "; steel " .. Rect(mine.frame) .. "; the game's art " .. Rect(container.FrameTexture))
			r:Log(("power %s, second bar %s, fill atlas %s"):format(tostring(select(2, UnitPowerType("player"))), tostring(mine.grown),
				tostring(mine.health:GetStatusBarTexture():GetAtlas())))
			-- (Their alpha may read secret, as in q5469: then the shot decides.)
			local function Alphas(want, what)
				local a, b = Steps.Num(container:GetAlpha()), Steps.Num(main:GetAlpha())
				if a and b then r:Verdict(a == want and b == want, ("%s (%s, %s)"):format(what, a, b))
				else r:Log(("%s: alpha %s, %s, the shot decides"):format(what, Steps.Show(container:GetAlpha()), Steps.Show(main:GetAlpha()))) end
			end
			Alphas(0, "the game's look is see-through")
			local art = container.FrameTexture
			r:Verdict((Steps.Gap(mine.frame:GetLeft(), art:GetLeft()) or 9) < 0.5 and (Steps.Gap(mine.frame:GetTop(), art:GetTop()) or 9) < 0.5
				and (Steps.Gap(mine.frame:GetWidth(), art:GetWidth()) or 9) < 0.5, "the steel frame is exactly where the game's is")
			r:Verdict((Steps.Gap(frame:GetHitRectInsets(), 6) or 9) < 0.01, "the click area is the game's own")
			r:Log(("status text %s %s; ours reads %s, %s"):format(tostring(GetCVar("statusText")), tostring(GetCVar("statusTextDisplay")),
				Steps.Show(mine.healthText:GetText()), Steps.Show(mine.powerText:GetText())))
			r:Shot("honor", { behind = frame, pad = 50 })
			-- Faded over the world, as CineMode does. (Never SetIsFrameBuffer: bars stayed solid, and off again in a run it
			-- turned the whole screen's colors, q601d.)
			r:Verdict(not mine:IsFrameBuffer(), "it isn't a frame buffer")
			for _, alpha in ipairs({ 0.5, 0.2, 0 }) do
				frame:SetAlpha(alpha)
				r:Shot(("honor faded to %d%%"):format(alpha * 100))
			end
			frame:SetAlpha(1)
			r:Shot("honor, solid over the world")
			mine.health:SetMinMaxValues(0, 1)
			mine.health:SetValue(0.1)
			mine.power:SetMinMaxValues(0, 1)
			mine.power:SetValue(0.1)
			r:Shot("honor at 10%", { behind = frame, pad = 50 })
			ns.ThemesTwoHonor.Grow(mine, true)
			mine.second:SetMinMaxValues(0, 1)
			mine.second:SetValue(0.6)
			r:Shot("honor with a third bar", { behind = frame, pad = 50 })
			ns.ThemesTwoHonor.Grow(mine, false)
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			Alphas(1, "None: the game's look is back")
			local left, right, top, bottom = frame:GetHitRectInsets()
			r:Verdict(not mine:IsShown(), "None: Honor is hidden")
			r:Verdict((Steps.Gap(left, 6) or 9) < 0.01, ("None: the click area is the game's (%s %s %s %s)"):format(Steps.Show(left), Steps.Show(right),
				Steps.Show(top), Steps.Show(bottom)))
			r:Shot("honor off", { behind = frame, pad = 50 })
		end },
		{ key = "others", title = "target, pet and party on a board, beside the game's", proven = "themestwo q8349, 2026-12-26, forever: bands, bars, dragon, small mob, half fade", run = function(r)
			local Honor = ns.ThemesTwoHonor
			local board, Game, One, ours = Board(520, 460)
			Game("target", 0, 0)
			local enemy, at = One("target", 260, 0, 1, 1, Honor.RED)
			local elite = One("target", 0, 110, 0.64, 0.8, Honor.GREEN, nil, true)
			local minus = One("target", 260, 110, 0.3, 1, Honor.GRAY, "UI-HUD-UnitFrame-Target-MinusMob-PortraitOn")
			Game("pet", 60, 230)
			One("pet", 320, 230, 0.88, 0.7)
			Game("party", 60, 300)
			One("party", 320, 300, 1, 1)
			local gone = One("party", 320, 370, 0.52, 0.7)
			gone.health:SetStatusBarColor(0.5, 0.5, 0.5)
			gone.face:SetDesaturated(true)
			r:Sleep(0.5)
			local off = 0
			for _, side in ipairs({ "GetLeft", "GetTop", "GetWidth", "GetHeight" }) do
				off = math.max(off, Steps.Gap(enemy.frame[side](enemy.frame), at.frame[side](at.frame)) or 99)
			end
			r:Verdict(off < 0.1, ("target: the steel is exactly where the game's frame is (off by %s)"):format(Steps.Show(off)))
			for _, f in ipairs(ours) do r:Log(("steel %s; name's cell %s; health %s"):format(Rect(f.frame), Rect(f.cell), Rect(f.health))) end
			-- (q1770: the target's band lay on its health bar and every check passed.)
			local low = {}
			for i, f in ipairs(ours) do
				local cell, bar, left = Steps.Num(f.cell:GetBottom()), Steps.Num(f.health:GetTop()), Steps.Gap(f.cell:GetLeft(), f.health:GetLeft())
				if not (cell and bar and left) or cell < bar - 4 or left > 6 then low[#low + 1] = tostring(i) end
			end
			r:Verdict(#low == 0, "every name's cell is over its health bar " .. table.concat(low, ", "))
			r:Verdict(elite.dragon:IsShown() and not enemy.dragon:IsShown(), "the dragon is on the elite only")
			r:Verdict(not minus.power:IsShown() and enemy.power:IsShown(), "a small mob: no power bar")
			r:Shot("target, pet and party beside the game's", { behind = board })
			for _, f in ipairs(ours) do f:SetAlpha(0.5) end
			r:Shot("target, pet and party, half faded")
			board:Hide()
		end },
		{ key = "editmode", title = "the real target, focus, pet and party", proven = "themestwo q55d1, 2026-12-26, forever: all four on the game's place, bands and bars in their boxes, None",
			run = InEditMode(function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			if not ok then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			if not EditModeUp() then
				r:WaitFor("Open Edit Mode with the button below. It shows the frames with you in them.", {
					buttons = { { kind = "editmode" } }, check = EditModeUp })
			end
			if not EditModeUp() then return r:Skip("Edit Mode wasn't opened") end
			r:Sleep(1)
			local Honor = ns.ThemesTwoHonor
			local member
			for host in _G.PartyFrame.PartyMemberFramePool:EnumerateActive() do if host.layoutIndex == 1 then member = host end end
			local kinds = { { "target", _G.TargetFrame, _G.TargetFrame }, { "focus", _G.FocusFrame, _G.FocusFrame }, { "pet", _G.PetFrame, _G.PetFrame }, { "party", member, _G.PartyFrame } }
			for _, kind in ipairs(kinds) do
				local key, host, system = kind[1], kind[2], kind[3]
				local f, _, o = Honor.State(key, host)
				local seen = host and host:IsVisible()
				r:Log(("%s: shown %s, raid-style party %s, unit %s exists %s"):format(key, tostring(seen), tostring(ns.RaidStyleParty()),
					tostring(host and host.unit), tostring(host and host.unit and UnitExists(host.unit))))
				if not (f and seen) then
					r:Log(key .. ": not on screen here, not checked")
				else
					-- (Edit Mode's blue box would cover it. No pet: you, for the picture.)
					if system.Selection then system.Selection:SetAlpha(0) end
					if not UnitExists(host.unit) then
						o.fixed = "player"
						Honor.Refresh(o)
					end
					r:Verdict(f:IsVisible(), key .. ": Honor is on it")
					r:Verdict(f.name:GetText() ~= nil, key .. ": it has a name")
					local cell, bar = Steps.Num(f.cell:GetBottom()), Steps.Num(f.health:GetTop())
					r:Verdict(cell and bar and cell >= bar - 4, key .. ": the name's cell is over its health bar")
					r:Log(("%s: frame %s; steel %s; level %d, ours %d"):format(key, Rect(host), Rect(f.frame), host:GetFrameLevel(), f:GetFrameLevel()))
					r:Shot("real " .. key, { behind = host, pad = 45 })
					o.fixed = nil
				end
			end
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			for _, kind in ipairs(kinds) do
				local key, host, system = kind[1], kind[2], kind[3]
				local f = Honor.State(key, host)
				if f and host:IsVisible() then
					r:Verdict(not f:IsShown(), key .. ", None: Honor is hidden")
					r:Shot("real " .. key .. ", none", { behind = host, pad = 45 })
				end
				if system and system.Selection then system.Selection:SetAlpha(1) end
			end
		end) },
		{ key = "warlockpet", title = "Warlock beside a pet frame", proven = "q10c8 (2026-12-29): the pet frame in the look, clear of the buffs, None gives the game\'s back",
			run = InEditMode(function(r) return BesidePet(r, "warlock", ns.ThemesTwoWarlock) end) },
		{ key = "druidpet", title = "Druid beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "druid", ns.ThemesTwoDruid) end) },
		{ key = "paladinpet", title = "Paladin beside a pet frame", proven = "q10c8 (2026-12-29): the pet frame in the look, clear of the buffs, None gives the game\'s back", run = InEditMode(function(r) return BesidePet(r, "paladin", ns.ThemesTwoPaladin) end) },
		{ key = "magepet", title = "Mage beside a pet frame", proven = "q07b1 (2026-12-28): pet frame and buffs clear, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "mage", ns.ThemesTwoMage) end) },
		{ key = "hunterpet", title = "Hunter beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "hunter", ns.ThemesTwoHunter) end) },
		{ key = "priestpet", title = "Priest beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "priest", ns.ThemesTwoPriest) end) },
		{ key = "shamanpet", title = "Shaman beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "shaman", ns.ThemesTwoShaman) end) },
		{ key = "roguepet", title = "Rogue beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "rogue", ns.ThemesTwoRogue) end) },
		{ key = "evokerpet", title = "Evoker beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "evoker", ns.ThemesTwoEvoker) end) },
		{ key = "monkpet", title = "Monk beside a pet frame", proven = "qcf6c (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "monk", ns.ThemesTwoMonk) end) },
		{ key = "warriorpet", title = "Warrior beside a pet frame", proven = "qb5f2 (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "warrior", ns.ThemesTwoWarrior) end) },
		{ key = "deathknightpet", title = "Death Knight beside a pet frame", proven = "qb5f2 (2026-12-28): pet frame and buffs clear or right beside it, the pet frame stays bronze", run = InEditMode(function(r) return BesidePet(r, "deathknight", ns.ThemesTwoDeathKnight) end) },
		{ key = "demonhunterpet", title = "Demon Hunter beside a pet frame", proven = "q473b (2026-12-28): pet frame and buffs clear of the belt and the second blade", run = InEditMode(function(r) return BesidePet(r, "demonhunter", ns.ThemesTwoDemonHunter) end) },
		{ key = "target", title = "your real target frame", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			if not ok then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			local host = _G.TargetFrame
			r:WaitFor("Click Target yourself below.", { buttons = { { kind = "targetself" } }, check = function()
				return UnitExists("target") and host:IsVisible()
			end })
			if not host:IsVisible() then return r:Skip("no target frame on screen") end
			r:Sleep(1)
			local f, _, o = ns.ThemesTwoHonor.State("target")
			r:Verdict(f and f:IsVisible(), "Honor is on your target frame")
			r:Verdict(f and f.worn == ns.ThemesTwoHonor.GREEN, "a friend: the green band")
			r:Log(("events heard: %s"):format(tostring(o and o.listens)))
			r:Shot("real target", { behind = host, pad = 45 })
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Verdict(not f:IsShown(), "None: Honor is hidden")
			r:Shot("real target, none", { behind = host, pad = 45 })
		end },
		{ key = "bar", title = "steel on your action bar 1", proven = "themestwo q0e6c, 2026-12-26, forever: on, a held button, and back, nothing touched", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Sleep(1)
			local host, Honor = _G.MainActionBar, ns.ThemesTwoHonor
			if not (host and host:IsVisible()) then return r:Skip("action bar 1 isn't on screen") end
			-- (A field of the game's written while our code runs is what gets a button blocked in a fight.)
			local function Tainted()
				local list = {}
				local function Look(name, frame)
					for key in pairs(frame) do
						if type(key) == "string" then
							local ok, by = issecurevariable(frame, key)
							if not ok then list[#list + 1] = name .. "." .. key .. " (" .. tostring(by) .. ")" end
						end
					end
				end
				Look("bar", host)
				for i = 1, 12 do Look("button" .. i, _G["ActionButton" .. i]) end
				table.sort(list)
				return list
			end
			local before = Tainted()
			r:Log(("bar %s; border %s, art hidden in Edit Mode %s, rows %s, padding %s, scale %s"):format(Rect(host), Rect(host.BorderArt),
				tostring(host.hideBarArt), tostring(host.numRows), tostring(host.buttonPadding), Steps.Show(host.BorderArt:GetScale())))
			r:Shot("bar, the game's", { behind = host, pad = 30 })
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			local bar = Honor.Bar()
			if not (ok and bar and bar.on) then return r:Fail("steel didn't go on: " .. tostring(why or Honor.BarTaken())) end
			r:Sleep(0.5)
			local panel, first = bar.panel, _G.ActionButton1
			r:Log(("panel %s, level %d; bar level %d, button level %d; button 1 %s"):format(Rect(panel), panel:GetFrameLevel(), host:GetFrameLevel(),
				first:GetFrameLevel(), Rect(first)))
			r:Verdict(panel:IsVisible(), "the steel is on")
			local gap = Steps.Gap(panel:GetLeft(), host:GetLeft())
			r:Verdict(gap and gap > 0 and gap < 12, ("it starts just outside the bar (%s)"):format(Steps.Show(gap)))
			r:Verdict(panel:GetFrameLevel() < first:GetFrameLevel(), "it is under the buttons")
			-- (The bar sits 2 points over the screen's edge on Forever: the game's border runs 3 off it too, q0e6c.)
			r:Verdict((Steps.Gap(panel:GetBottom(), host.BorderArt:GetBottom()) or 9) < 0.5, "its lower edge is where the game's border has it")
			r:Shot("bar, steel", { behind = host, pad = 30 })
			r:Shot("bar, steel, over the world")
			first:SetButtonState("PUSHED")
			r:Shot("button 1 held down", { behind = host, pad = 30 })
			first:SetButtonState("NORMAL")
			local more, had = {}, {}
			for _, line in ipairs(before) do had[line] = true end
			for _, line in ipairs(Tainted()) do if not had[line] then more[#more + 1] = line end end
			r:Log(("fields not the game's before: %d %s"):format(#before, table.concat(before, ", ", 1, math.min(#before, 8))))
			r:Verdict(#more == 0, "no field of the bar or its buttons touched by us " .. table.concat(more, ", ", 1, math.min(#more, 12)))
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Verdict(not panel:IsShown(), "None: the steel is off")
			r:Shot("bar, none", { behind = host, pad = 30 })
		end },
		{ key = "page", title = "the page, clicked", proven = "themestwo q601d, 2026-12-26, forever: Dev list line, every tile, sliders, Reset, None", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = nil
			ns.ApplyThemesTwo()
			-- (By its line in the Dev hub's list, its only way in but the search.)
			ns.OpenOptions("Addon Support Tools")
			r:Sleep(1)
			local list, line = ns.AddonsPage.toolsView, nil
			for _, row in ipairs(list and list.more or {}) do if row.tool.key == "Themes 2.0" then line = row end end
			r:Verdict(line ~= nil and line:IsVisible(), "the Dev list has a Themes 2.0 line")
			r:Shot("dev list", { behind = list })
			if line then line:Click() else ns.OpenOptions("Themes 2.0") end
			r:Sleep(1)
			local page = ns.themesTwoPage
			if not (page and page.tiles[1]:IsVisible()) then return r:Fail("the page didn't open") end
			r:Verdict(not page.sliders[1]:IsShown() and not page.reset:IsShown(), "None picked: no sliders, no Reset")
			r:Verdict((Steps.Num(page.tiles[1]:GetEffectiveAlpha()) or 0) > 0.9, "the page is seen, not under a card")
			r:Shot("page none", { behind = _G.PlayerFrame, pad = 50 })
			local content = page.tiles[1]:GetParent()
			local wrong = {}
			for _, tile in ipairs(page.tiles) do
				tile:Click()
				local pool = ns.ThemesTwoState()
				local shown = 0
				for _, texture in ipairs(pool) do if texture:IsShown() then shown = shown + 1 end end
				local theme = select(3, ns.ThemesTwoState())[tile.key or ""]
				if CinematicDB.devThemesTwo.theme ~= tile.key or shown ~= (theme and #theme.pieces or 0) or not tile.picked then
					wrong[#wrong + 1] = tostring(tile.key)
				end
				if (Steps.Num(tile.name:GetStringWidth()) or 0) > (Steps.Num(tile.name:GetWidth()) or 0) + 1 then
					wrong[#wrong + 1] = tostring(tile.key) .. " name cut"
				end
			end
			r:Verdict(#wrong == 0, "each tile puts its own theme on: " .. (#wrong == 0 and "all" or table.concat(wrong, ", ")))
			for _, tile in ipairs(page.tiles) do if tile.key == "glade" then tile:Click() end end
			for _, control in ipairs({ page.sliders[1], page.sliders[2], page.sliders[3], page.reset }) do
				local over = r:Overlaps(control, content, { control.title })
				r:Verdict(#over == 0, "nothing under a slider or Reset: " .. (#over == 0 and "clear" or table.concat(over, ", ")))
			end
			r:Shot("page glade", { behind = _G.PlayerFrame, pad = 50 })
			page.sliders[1]:SetValue(130)
			page.sliders[2]:SetValue(40 + 12) -- (a slider from -40 runs from 0)
			page.sliders[3]:SetValue(40 - 6)
			local tune = CinematicDB.devThemesTwo.tune.glade or {}
			r:Verdict(tune.size == 1.3 and tune.x == 12 and tune.y == -6, ("sliders: size %s, x %s, y %s"):format(tostring(tune.size),
				tostring(tune.x), tostring(tune.y)))
			r:Shot("page glade moved", { behind = _G.PlayerFrame, pad = 50 })
			page.reset:Click()
			r:Verdict(CinematicDB.devThemesTwo.tune.glade == nil and page.sliders[1]:GetValue() == 100, "Reset: back to 100%")
			page.tiles[1]:Click()
			local pool, panel = ns.ThemesTwoState()
			local left = panel:IsShown() and 1 or 0
			for _, texture in ipairs(pool) do if texture:IsShown() then left = left + 1 end end
			r:Verdict(left == 0 and not page.sliders[1]:IsShown(), "None: nothing of ours left")
			if _G.SettingsPanel then _G.SettingsPanel:Hide() end
		end },
		{ key = "small", title = "target of target and a party pet, beside the game's", proven = "themestwo q8ab2, 2026-12-26, forever: bars and band in their boxes, an even fade", run = function(r)
			local board, Game, One, ours = Board(400, 200)
			Game("tot", 20, 20)
			local tot = One("tot", 220, 20, 0.7, 0.6, ns.ThemesTwoHonor.RED)
			Game("partypet", 40, 110)
			local pet = One("partypet", 240, 110, 0.6)
			r:Sleep(0.5)
			for _, f in ipairs(ours) do r:Log(("steel %s; name's cell %s; health %s"):format(Rect(f.frame), Rect(f.cell), Rect(f.health))) end
			local cell, bar = Steps.Num(tot.cell:GetBottom()), Steps.Num(tot.health:GetTop())
			r:Verdict(cell and bar and cell >= bar - 4, "target of target: the name's cell is over its health bar")
			r:Verdict(tot.healthText == nil and tot.name:IsShown() and not pet.name:IsShown() and pet.power == nil, "no numbers; the pet has no name and one bar")
			r:Shot("target of target and party pet beside the game's", { behind = board })
			for _, f in ipairs(ours) do f:SetAlpha(0.5) end
			r:Shot("target of target and party pet, half faded")
			board:Hide()
		end },
		{ key = "panels", title = "the rest of the screen in steel", proven = "themestwo q8ab2, 2026-12-26, forever: every panel, bags, None", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Sleep(1)
			local Panels = ns.ThemesTwoPanels
			r:Shot("screen, the game's")
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			local on, dyed = Panels.State()
			if not (ok and on) then return r:Fail("the panels didn't go on: " .. tostring(why or Panels.Taken() or "no reason given")) end
			local count, own = 0, {}
			for texture, was in pairs(dyed) do count, own[texture] = count + 1, was end
			r:Log(("%d textures in steel; buttons taken: %s"):format(count, tostring(ns.ThemesTwoHonor.ButtonsTaken() or "no")))
			local gray, wrong = 0, {}
			for name, region in pairs({ ring = _G.MinimapCompassTexture, zone = _G.MinimapCluster and _G.MinimapCluster.ZoneTextButton and _G.MinimapCluster.ZoneTextButton.StateTexture,
				xp = _G.MainStatusTrackingBarContainer and _G.MainStatusTrackingBarContainer.BarFrameTexture, cast = _G.PlayerCastingBarFrame.Border,
				menu = _G.MicroMenu and _G.MicroMenu.BorderArt, bags = _G.BagsBar and _G.BagsBar.BorderArt, quests = _G.ObjectiveTrackerFrame.Header.Background,
				bar2 = _G.MultiBarBottomLeftButton1:GetNormalTexture(), tooltip = _G.GameTooltip.NineSlice.TopEdge }) do
				if region:IsDesaturated() then gray = gray + 1 else wrong[#wrong + 1] = name end
			end
			r:Verdict(gray == 9 and #wrong == 0, ("all nine kinds are in steel (%d) %s"):format(gray, table.concat(wrong, ", ")))
			r:Sleep(0.5)
			r:Shot("screen, Honor")
			local cast = _G.PlayerCastingBarFrame
			cast:SetAlpha(1)
			cast:Show()
			r:Shot("cast bar", { behind = cast, pad = 40 })
			cast:Hide()
			_G.OpenAllBags()
			r:Sleep(1)
			local bag = _G.ContainerFrameCombinedBags:IsShown() and _G.ContainerFrameCombinedBags or _G.ContainerFrame1
			r:Verdict(bag:IsShown() and bag.NineSlice.TopEdge:IsDesaturated(), "an open bag is in steel")
			local slots, red = 0, 0
			for _, item in bag:EnumerateItems() do
				slots = slots + 1
				if item:GetNormalTexture() and item:GetNormalTexture():IsDesaturated() then red = red + 1 end
			end
			r:Verdict(slots > 0 and red == slots, ("every slot's frame is red (%d of %d)"):format(red, slots))
			local tip = _G.GameTooltip
			tip:SetOwner(UIParent, "ANCHOR_NONE")
			tip:SetPoint("CENTER")
			tip:SetUnit("player")
			r:Shot("bags and a tooltip")
			tip:Hide()
			_G.CloseAllBags()
			-- (Never opened from here: its bars then compare secret values and error, q8ab2. Its picture was right there.)
			r:Verdict(_G.CharacterFrame.NineSlice.TopEdge:IsDesaturated(), "a window is in steel")
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			local left = 0
			for texture, was in pairs(own) do if (texture:IsDesaturated() == true) ~= was[4] then left = left + 1 end end
			r:Verdict(not Panels.State() and left == 0, ("None: every color is the game's again (%d not)"):format(left))
			r:Sleep(0.5)
			r:Shot("screen, none")
		end },
		{ key = "warlockmoves", proven = "q48b2 (2026-12-29, 1920x1200): the light at 2.6 s and the flare at 4.2 as drawn, HD and SD", gameOnly = "the stand-in plays no animations", title = "the Warlock's taller green fire, the light up its cracks and the eyes' flare", run = function(r) PiecesMove(r, "warlock", ns.ThemesTwoWarlock, { 2.6, 4.2 }, 4.2) end },
		{ key = "druidmoves", proven = "q024a (2026-12-29): the stronger vines, moon and gem: eight playing, seen at 5 and 9.8 s", gameOnly = "the stand-in plays no animations", title = "the Druid's moon, leaf and vines", run = function(r) PiecesMove(r, "druid", ns.ThemesTwoDruid, { 5, 9.8 }) end },
		{ key = "druidvines", proven = "q1ed0 (2026-12-31, 1920x1200): swinging as drawn at 2 to 54 s, rounds 1 to 3, HD and SD", gameOnly = "the stand-in plays no animations", title = "the Druid's livelier vines, past their first round", run = VinesRun },
		{ key = "paladinmoves", gameOnly = "the stand-in plays no animations", title = "the Paladin's holy light and glints", proven = "qeaf1, q7509 (2026-12-28): as drawn at each held moment, soft light, stops and starts, None, no cost to measure", run = function(r) PiecesMove(r, "paladin", ns.ThemesTwoPaladin, { 2.9, 7.5 }) end },
		{ key = "magemoves", gameOnly = "the stand-in plays no animations", title = "the Mage's sparks, runes and crystals, the runes purple till the light comes", proven = "q9a83 (2026-12-29, 1920x1200): all playing, the runes lit at 1.1 s and purple at 4.9, SD too", run = function(r) PiecesMove(r, "mage", ns.ThemesTwoMage, { 1.1, 4.9 }, 1.1) end },
		{ key = "shamanmoves", gameOnly = "the stand-in plays no animations", title = "the Shaman's shoulders, rocks, gems and lightning", proven = "qe627 (2026-12-29): each held moment as drawn in HD and SD, the empty bars see-through", run = function(r) PiecesMove(r, "shaman", ns.ThemesTwoShaman, { 0.1, 1.9, 4.4 }, 3.4) end },
		{ key = "priestmoves", gameOnly = "the stand-in plays no animations", title = "the Priest's halo, motes and tassels", proven = "q0596 (2026-12-29): held as drawn in HD and SD, the empty bars see-through", run = function(r) PiecesMove(r, "priest", ns.ThemesTwoPriest, { 4.3 }, 4.3) end }, -- (HD as at q58b9; its SD pictures are new)
		{ key = "evokermoves", gameOnly = "the stand-in plays no animations", title = "the Evoker's embers and gems", proven = "qf958 (2026-12-29, 1920x1200): bigger and brighter, HD and SD, every shot looked at", run = function(r) PiecesMove(r, "evoker", ns.ThemesTwoEvoker, { 3.1, 5.2 }, 5.2) end },
		{ key = "monkmoves", gameOnly = "the stand-in plays no animations", title = "the Monk's mist, feathers and tassels", proven = "qdb01 (2026-12-29): held as drawn in HD and SD, the empty bars see-through", run = function(r) PiecesMove(r, "monk", ns.ThemesTwoMonk, { 4.4 }, 4.4) end }, -- (HD as at q7509; its SD pictures are new)
		{ key = "demonhuntermoves", gameOnly = "the stand-in plays no animations", title = "the Demon Hunter's fire and glints, none at the bars' end", proven = "q46ba (2026-12-29): as drawn at each held moment, HD and SD, no glint at the bars' end", run = function(r) PiecesMove(r, "demonhunter", ns.ThemesTwoDemonHunter, { 2.9, 3.7 }, 1.05) end },
		{ key = "saved", proven = "q10f6 (2026-12-29): Class on, then the reload", gameOnly = "a real reload", title = "Class saved in the settings, to the reload", run = Saved },
		{ key = "savedafter", proven = "q10f6 (2026-12-29): back by itself after the reload, off whole (shots)", gameOnly = "a real reload", title = "Class back by itself after the reload, then off", run = SavedAfter },
		{ key = "missing", proven = "q10f6, q7c8e (2026-12-29): every part hidden and back, Range Vision, the stand-ins", gameOnly = "needs the game's own frames and an enemy targeted", title = "a third bar, a shield, hidden parts and Range Vision on the class frames",
			needs = "out of a fight (full: an enemy you can target)", run = Missing },
		{ key = "livefight", proven = "q7563 (2026-12-30, Retail): a Shaman's fight, solo", gameOnly = "a real fight", title = "the class frames in a real fight: shield, third bar, party", needs = "an easy mob or a training dummy", run = LiveFight },
		{ key = "coldname", proven = "themestwo q6598, Forever: the font's first use after a game start leaves nothing blank", gameOnly = "needs the game just started", title = "your name the first time Class comes on after a game start", run = ColdName },
		{ key = "editname", proven = "themestwo qcd65, Forever: your name stays through Edit Mode and with your class icon on", gameOnly = "needs Edit Mode", title = "your name on the class frame through Edit Mode", run = EditName },
		{ key = "numbers", needs = "a pet out, and a party with another player, raid-style party frames off", proven = "q501f (2026-12-30, Retail): yours, target, focus and third bar in four styles", gameOnly = "needs the game's own numbers", title = "the class frames' numbers, in each of the game's styles", run = NumbersStep },
		{ key = "sets", proven = "q10f6 (2026-12-29): 34 checks after the move to Style/Class, its shots", gameOnly = "needs the game's own frames and its settings window", title = "the Style page's Class and Basic sets", run = Sets },
		{ key = "themelook", proven = "qe627, q59b5 (2026-12-29): the whole set and the dragons in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Shaman in HD, SD and Auto", run = function(r) return ThemeLook(r, "shaman", "Shaman", ns.ThemesTwoShaman) end },
		{ key = "druidlook", proven = "qbd5a (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Druid in HD, SD and Auto", run = function(r) return ThemeLook(r, "druid", "Druid", ns.ThemesTwoDruid, true) end },
		{ key = "warlocklook", proven = "q48b2 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons, round and square map", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Warlock in HD, SD and Auto", run = function(r) return ThemeLook(r, "warlock", "Warlock", ns.ThemesTwoWarlock, true) end },
		{ key = "monklook", proven = "qdb01 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons, round and square map", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Monk in HD, SD and Auto", run = function(r) return ThemeLook(r, "monk", "Monk", ns.ThemesTwoMonk, true) end },
		{ key = "paladinlook", proven = "q6627 (2026-12-29, 1920x1200): the whole set in HD and SD, round and square map, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Paladin in HD, SD and Auto", run = function(r) return ThemeLook(r, "paladin", "Paladin", ns.ThemesTwoPaladin, true) end },
		{ key = "hunterlook", proven = "qcb81 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Hunter in HD, SD and Auto", run = function(r) return ThemeLook(r, "hunter", "Hunter", ns.ThemesTwoHunter, true) end },
		{ key = "evokerlook", proven = "qf958 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Evoker in HD, SD and Auto", run = function(r) return ThemeLook(r, "evoker", "Evoker", ns.ThemesTwoEvoker, true) end },
		{ key = "magelook", proven = "q9a83 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Mage in HD, SD and Auto", run = function(r) return ThemeLook(r, "mage", "Mage", ns.ThemesTwoMage, true) end },
		{ key = "demonhunterlook", proven = "q46ba (2026-12-29, 1920x1200): the whole set in HD and SD, round and square map, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Demon Hunter in HD, SD and Auto", run = function(r) return ThemeLook(r, "demonhunter", "DemonHunter", ns.ThemesTwoDemonHunter, true) end },
		{ key = "deathknightlook", proven = "q79b4 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons, round and square map", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Death Knight in HD, SD and Auto", run = function(r) return ThemeLook(r, "deathknight", "DeathKnight", ns.ThemesTwoDeathKnight, true) end },
		{ key = "warriorlook", proven = "q03f1 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Warrior in HD, SD and Auto", run = function(r) return ThemeLook(r, "warrior", "Warrior", ns.ThemesTwoWarrior, true) end },
		{ key = "roguelook", proven = "qb8b4 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons, round and square map", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Rogue in HD, SD and Auto", run = function(r) return ThemeLook(r, "rogue", "Rogue", ns.ThemesTwoRogue, true) end },
		{ key = "priestlook", proven = "q0596 (2026-12-29, 1920x1200): the whole set in HD and SD, by its buttons, round and square map", gameOnly = "needs the game's own frames and its settings window", title = "Theme Look: the Priest in HD, SD and Auto", run = function(r) return ThemeLook(r, "priest", "Priest", ns.ThemesTwoPriest, true) end },
		{ key = "orc", title = "Orc on your player frame", run = function(r)
			if NoOrc(r) then return end
			OnYou(r, "orc", ns.RACE_FRAMES.orc)
			AtTheTop(r, ns.RACE_FRAMES.orc)
		end },
		{ key = "orccard", gameOnly = "needs the game's own frames and its settings window", title = "the Race card: on, off, Class over it", run = RaceCard },
		{ key = "warrior", title = "Warrior on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "warrior", ns.ThemesTwoWarrior)
			AtTheTop(r, ns.ThemesTwoWarrior)
		end },
		{ key = "targets", gameOnly = "needs the game's own target and focus frames", title = "class frames on your target and focus", proven = "themestwo q02c4, 2026-12-29, forever: the plain frames, every shot looked at", run = AimAtYou },
		{ key = "creatures", proven = "q10c8, qee46 (2026-12-29): ranks, sides, no 0 / 0, target of target clear of the dragon, None", gameOnly = "needs the game's own target frame", title = "creature frames on your target, by rank and side", run = AimAtCreature },
		{ key = "littles", proven = "q10c8, qee46 (2026-12-29): every class and side, names off the rail, long names, fades, None", title = "the small frames on a board: every class, a creature of each side, a party pet", run = Littles },
		{ key = "mobs", proven = "qc92c, qae1e (2026-12-29): your look on a normal creature, four name colors, the dark behind them", gameOnly = "needs the game's own target frame and a real creature", title = "a normal creature on your target wears your look", run = Mobs },
		{ key = "totcreature", proven = "q7eb9, q4e44 (2026-12-31, 1920x1200): no emblem, a whole ring, the strip in its color inside the rails on all 13, SD on two, a party member's as before", gameOnly = "whether the game loads the new pictures", title = "a creature in your target's target: no class emblem, its name strip in its side's color, all 13", run = TotCreature },
		{ key = "sidepanels", proven = "qa392 (2026-12-31, 3440x1440): all 13 inside their rails, four colors, HD and SD, you after it as painted", gameOnly = "needs the game's own target frame", title = "a creature's side on the name panel, all 13", run = SidePanels },
		{ key = "longnames", proven = "qf684, q024a (2026-12-29): whole and readable on all 13", gameOnly = "needs the game's own target frame and its font", title = "a long name on your target, all 13", run = LongNames },
		{ key = "rogueknife", proven = "q3d77 (2026-12-29): against the frame, a long name, bars and buffs clear", gameOnly = "needs the game's own target frame", title = "the Rogue's knife against its target frame", run = RogueKnife },
		{ key = "squaremap", proven = "q4bb4, qa206, q59b5 (2026-12-29): all 13 and the Shaman's thinner one, the count and mail clear of it, your border color kept, None", gameOnly = "needs the game's own minimap", title = "the square map's frame, all 13", run = SquareMap },
		{ key = "healcoming", proven = "qa206 (2026-12-29): on you and your target, cut at the bar's end, gone when it lands", gameOnly = "needs a real heal", title = "the heal on its way, on your health bar", run = HealComing },
		{ key = "iconsself", proven = "q8cff (2026-12-29): the class icon at once and back, on yours, the stand-in in your look and the plain one, and the page", gameOnly = "the tryout has no portrait options, no class icons and no click (played whole in Tools/offline/themestwo.lua)", title = "the game's portrait options, and selecting yourself with Keep the shoulder", run = IconsAndSelf },
		{ key = "barrow", proven = "qc8e7 (2026-12-29): round bar 3 beside bar 1, CineMode on and off", gameOnly = "needs the game's own bars", title = "the ends of bar 1 round a row of bars", run = BarRow },
		{ key = "packed", proven = "q415a (2026-12-29, 1920x1200): all 12 load at both sizes and look as before", gameOnly = "whether the game loads the packed pictures", title = "the packed pictures, 12 classes", run = Packed },
		{ key = "packedpriest", proven = "q81cc (2026-12-29, 1920x1200): loads at both sizes and looks as before", gameOnly = "whether the game loads the packed pictures", title = "the packed pictures, the Priest", run = function(r) Packed(r, "priest") end },
		{ key = "castground", gameOnly = "needs the game's own cast bar", title = "the cast bar's empty part, all 13", run = CastGround },
		{ key = "hunterend", proven = "q0815 (2026-12-29, 1920x1200): both ends whole and clean in HD and SD, the arrows on the leather", gameOnly = "needs the game's own bar 1", title = "the Hunter's bar ends at full size, HD and SD", run = function(r) return BarEnd(r, "hunter") end },
		{ key = "deathknightend", proven = "q1138 (2026-12-29, 1920x1200): both ends whole and clean in HD and SD, the arrows on the dark stone", gameOnly = "needs the game's own bar 1", title = "the Death Knight's taller bar ends, HD and SD", run = function(r) return BarEnd(r, "deathknight") end },
		{ key = "paladinend", proven = "q804f (2026-12-29, 1920x1200): both ends whole and clean in HD and SD", gameOnly = "needs the game's own bar 1", title = "the Paladin's bar ends a little bigger, HD and SD", run = function(r) return BarEnd(r, "paladin") end },
		{ key = "barend", gameOnly = "needs the game's own bar 1", title = "the new ends of bar 1", run = BarEnd },
		{ key = "kits", proven = "qe7f0 (2026-12-29): all 13 drawn, a real cast, fades, None", gameOnly = "needs the game's own minimap, cast bar and bar 1", title = "the kits: minimap, zone, cast bar and bar ends, all 13, with their target frames", run = Kits },
		{ key = "warriorfire", gameOnly = "the stand-in plays no animations", title = "the Warrior's moving fire", proven = "qa4bc (2026-12-28): flames turn, round sparks, no seam, stops and starts, None", run = function(r)
			Moves(r, "warrior", ns.ThemesTwoWarrior, 1.6, "q6dc3 (2026-12-28): over the world, faded to 50% and 0%, 12.73 ms a frame with it, 12.75 without")
		end },
		{ key = "warriortile", title = "the Warrior tile", proven = "q6dc3 (2026-12-28): inside its tile, its fire in place, a click on, None off", run = function(r) return OnPage(r, "warrior", ns.ThemesTwoWarrior) end },
		{ key = "warriorfight", title = "Warrior in a fight", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight already: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = { theme = "warrior", tune = {} }
			local ok = ns.ApplyThemesTwo()
			local mine, on = ns.ThemesTwoWarrior.State()
			if not (ok and on) then return r:Fail("Warrior didn't go on") end
			if not Steps.Need(r, "fight", { ask = "Hit one easy mob or a training dummy. That is all." }) then
				return r:Skip("no fight")
			end
			r:Sleep(2)
			r:Log(("still in the fight: %s"):format(tostring(InCombatLockdown())))
			r:Log(("in the fight: health's text %s, value secret %s"):format(Steps.Show(mine.healthText:GetText()),
				tostring(issecretvalue and issecretvalue(UnitHealth("player")))))
			r:Verdict(mine:IsVisible() and mine.health:IsVisible() and mine.power:IsVisible(), "the frame and both bars stay up in the fight")
			r:Shot("warrior in a fight")
			r:Sleep(2)
			r:Shot("warrior in a fight, a little later")
			-- (Your style goes back at the end: out of the fight.)
			Steps.Need(r, "outOfFight")
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Verdict(not mine:IsShown(), "None: off after the fight")
		end },
		{ key = "warlock", title = "Warlock on your player frame", proven = "q473b (2026-12-28): as the picture, texts readable, even fades, low bars, None",
			run = function(r) return OnYou(r, "warlock", ns.ThemesTwoWarlock) end },
		{ key = "warlocktile", title = "the Warlock tile", proven = "q473b (2026-12-28): inside its tile, a click on, None off",
			run = function(r) return OnPage(r, "warlock", ns.ThemesTwoWarlock) end },
		{ key = "druid", title = "Druid on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r) return OnYou(r, "druid", ns.ThemesTwoDruid) end },
		{ key = "druidtile", title = "the Druid tile", proven = "qb5f2 (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "druid", ns.ThemesTwoDruid) end },
		{ key = "paladin", title = "Paladin on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "paladin", ns.ThemesTwoPaladin)
			AtTheTop(r, ns.ThemesTwoPaladin)
		end },
		{ key = "paladintile", title = "the Paladin tile", proven = "qb5f2 (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "paladin", ns.ThemesTwoPaladin) end },
		{ key = "mage", title = "Mage on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "mage", ns.ThemesTwoMage)
			AtTheTop(r, ns.ThemesTwoMage)
		end },
		{ key = "magetile", title = "the Mage tile", proven = "qb5f2 (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "mage", ns.ThemesTwoMage) end },
		{ key = "hunter", title = "Hunter on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "hunter", ns.ThemesTwoHunter)
			AtTheTop(r, ns.ThemesTwoHunter)
		end },
		{ key = "hunterwind", gameOnly = "the stand-in plays no animations", title = "the Hunter's swinging arrow and glowing eyes, its fur still", proven = "qcb81 (2026-12-29): the arrow swings, the eyes glow, no seam where the fur moved, fades, stops and starts, None", run = function(r)
			Moves(r, "hunter", ns.ThemesTwoHunter, 8)
		end },
		{ key = "huntertile", title = "the Hunter tile", proven = "qb762 (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "hunter", ns.ThemesTwoHunter) end },
		{ key = "shaman", title = "Shaman on your player frame", proven = "qcf6c (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "shaman", ns.ThemesTwoShaman)
			AtTheTop(r, ns.ThemesTwoShaman)
		end },
		{ key = "shamantile", title = "the Shaman tile", proven = "qcf6c (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "shaman", ns.ThemesTwoShaman) end },
		{ key = "rogue", title = "Rogue on your player frame", proven = "q473b (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "rogue", ns.ThemesTwoRogue)
			AtTheTop(r, ns.ThemesTwoRogue)
		end },
		{ key = "roguepoison", gameOnly = "the stand-in plays no animations", title = "the Rogue's dripping poison", proven = "q2646 (2026-12-28): as the preview, no seam, drops fall faster and fade, fades, stops and starts, None, no cost to measure", run = function(r)
			Moves(r, "rogue", ns.ThemesTwoRogue, 4)
		end },
		{ key = "roguetile", title = "the Rogue tile", proven = "q2646 (2026-12-28): inside its tile, its drips in place, a click on, None off", run = function(r) return OnPage(r, "rogue", ns.ThemesTwoRogue) end },
		{ key = "priest", title = "Priest on your player frame", proven = "qcf6c (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "priest", ns.ThemesTwoPriest)
			AtTheTop(r, ns.ThemesTwoPriest)
		end },
		{ key = "priesttile", title = "the Priest tile", proven = "qcf6c (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "priest", ns.ThemesTwoPriest) end },
		{ key = "evoker", title = "Evoker on your player frame", proven = "qcf6c (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "evoker", ns.ThemesTwoEvoker)
			AtTheTop(r, ns.ThemesTwoEvoker)
		end },
		{ key = "evokertile", title = "the Evoker tile", proven = "qcf6c (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "evoker", ns.ThemesTwoEvoker) end },
		{ key = "monk", title = "Monk on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "monk", ns.ThemesTwoMonk)
			AtTheTop(r, ns.ThemesTwoMonk)
		end },
		{ key = "monktile", title = "the Monk tile", proven = "qeaf1 (2026-12-28): inside its tile, every class moving on the page, a click on, None off", run = function(r) return OnPage(r, "monk", ns.ThemesTwoMonk) end },
		{ key = "deathknight", title = "Death Knight on your player frame", proven = "qb5f2 (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "deathknight", ns.ThemesTwoDeathKnight)
			AtTheTop(r, ns.ThemesTwoDeathKnight)
		end },
		{ key = "deathknightfrost", gameOnly = "the stand-in plays no animations", title = "the Death Knight's moving frost", proven = "q2646 (2026-12-28): as the preview, no seam, stops and starts, None", run = function(r)
			Moves(r, "deathknight", ns.ThemesTwoDeathKnight, 2.4, "qa4bc (2026-12-28): over the world, faded to 50% and 0%, no cost to measure")
		end },
		{ key = "deathknighttile", title = "the Death Knight tile", proven = "qa4bc (2026-12-28): inside its tile, its frost in place, a click on, None off", run = function(r) return OnPage(r, "deathknight", ns.ThemesTwoDeathKnight) end },
		{ key = "demonhunter", title = "Demon Hunter on your player frame", proven = "q473b (2026-12-28): as the picture, texts readable, even fades, low bars, None", run = function(r)
			OnYou(r, "demonhunter", ns.ThemesTwoDemonHunter)
			AtTheTop(r, ns.ThemesTwoDemonHunter)
		end },
		{ key = "demonhuntertile", title = "the Demon Hunter tile", proven = "q473b (2026-12-28): inside its tile, a click on, None off", run = function(r) return OnPage(r, "demonhunter", ns.ThemesTwoDemonHunter) end },
		{ key = "names", gameOnly = "where a text really lands: the stand-in has no layout", title = "every class's name on its panel", proven = "q473b (2026-12-28): every class's name whole and in the middle, a long one smaller (ten of them: q3351)", run = Names },
	},
})

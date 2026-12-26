-- /cine debug themeart: one run on a style theme's own frame art (the plate,
-- bridge, shadow and portrait ring it draws in place of the game's) going with
-- the unit frames' Frame art rows and their Style Overrides (a player's
-- question, 2026-11-20: the Pet Frame's Frame art row unticked, the theme's
-- box stayed drawn round the pet frame). Out of a fight, no target; a pet out
-- adds the pet frame (the player frame is checked either way).
--
-- A kit test (Dev/TestKit.lua). CineMode off (the kit's), Crimson Vanguard
-- on (its pages switched on, every switch above them too), the HUD's Unit
-- frames section and the Overrides tabs on. Steps, a screenshot and a verdict
-- each, for every frame checked:
--   1 setup          the theme and switches on, the rows' columns off
--   2 row ticked     override Interface page: the theme's box drawn
--   3 row unticked   (every column off), override Interface page: box hidden
--                    with the game's art (the bug: it stayed)
--   4 override hide  row ticked, override Hide: box hidden
--   5 override show  row unticked, override Show: box drawn
--   6 back           as step 2: box drawn again
--   7 party          the party's own frames, shown by Edit Mode (one click): their bars after the game redraws them
--   8 hearth         Hearthside in the game's own timber (Style/ThemeGameArt.lua): its pieces on this client, the
--                    frames, the portrait at 70, 100 and 130 %, a tooltip (Edit Mode still open from 7)
-- Verdicts against what the Why window says of the Art part
-- (ns.UnitPartsWhy): hidden there = every theme piece at alpha 0 or not
-- shown. Each piece's shown and alpha logged. Your theme, rows, overrides and
-- switches put back at the end (the kit's undo; at the next login if a
-- /reload cuts it short). Into CinematicDB.themeArtLog. Dev copy only.
local _, ns = ...

local STEP, SETTLE = 7, 3 -- seconds
local LISTS = { "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow" }
local FRAMES = { { "PlayerFrame", "Player" }, { "PetFrame", "Pet" } }

local SPECS = {
	{ key = "row ticked", row = true, over = "row", drawn = true },
	{ key = "row unticked", row = false, over = "row", drawn = false },
	{ key = "override hide", row = true, over = "hide", drawn = false },
	{ key = "override show", row = false, over = "show", drawn = true },
	{ key = "back", row = true, over = "row", drawn = true },
}

local function Frames()
	local list = {}
	for _, each in ipairs(FRAMES) do
		if each[1] == "PlayerFrame" or UnitExists("pet") then list[#list + 1] = each end
	end
	return list
end

-- The Art part as the Why window has it: hidden, override, held.
local function ArtWhy(name)
	for _, part in ipairs(ns.UnitPartsWhy and ns.UnitPartsWhy(name) or {}) do
		if part.part == "Art" then return part end
	end
end
-- Each theme piece: shown and alpha; drawn = any shown above 0.01.
local function Pieces(frame)
	local list, drawn, count = {}, false, 0
	for i, region in ipairs(ns.UnitThemeArt(frame)) do
		count = count + 1
		local shown, alpha = region:IsShown(), region:GetAlpha()
		if issecretvalue and issecretvalue(alpha) then alpha = -1 end
		if shown and alpha > 0.01 then drawn = true end
		list[#list + 1] = ("%d %s a%.2f"):format(i, shown and "shown" or "hidden", alpha)
	end
	return drawn, count, table.concat(list, ", ")
end

-- A list's entry changed for the run, what it was kept for the put back.
local function KeepList(r, list, key, value)
	local db = ns.db
	if type(db[list]) ~= "table" then return end
	r:Keep("lists", {})
	local kept = CinematicDB.themeArtUndo.extra.lists
	kept[#kept + 1] = { list, key, db[list][key] == nil and "nil" or db[list][key] }
	db[list][key] = value
end

local function Setup(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("snapshot", ns.StyleSnapshot())
	local frames = Frames()
	r:Log(("version %s, theme %s, pet %s, target %s"):format(tostring(C_AddOns.GetAddOnMetadata("CinematicDev", "Version")),
		tostring(ns.db.styleTheme), tostring(UnitExists("pet")), tostring(UnitExists("target"))))
	for _, each in ipairs(frames) do
		local key = "unitPart" .. each[2] .. "Art"
		r:Log(("%s: row %s, override %s, rule %s"):format(key, tostring(ns.db[key]),
			tostring(ns.db["styleOver_" .. key]), tostring(ns.RuleTest and ns.RuleTest(key))))
	end
	-- (The theme, then every switch its unit frames, the HUD's unit rows and the
	-- Overrides tabs are under: Style switch chain.)
	ns.ApplyStyleTheme("vanguard", true)
	for _, start in ipairs({ "ufStyle", "showInUnits", "styleOverrides", "tabOn:Style Overrides:1",
		"tabOn:Style Overrides:3" }) do
		local switch = start
		while switch do
			r:Set(switch, true)
			switch = ns.PageSwitchOf(switch)
		end
	end
	-- (Unticked = every column off too, so only Always decides: nothing brings it up.)
	for _, each in ipairs(frames) do
		for _, list in ipairs(LISTS) do KeepList(r, list, "unitPart" .. each[2] .. "Art", false) end
	end
	r:Log(("theme now %s, shape %s, layout %s, CineMode %s"):format(tostring(ns.db.styleTheme),
		tostring(ns.db.ufShape), tostring(ns.ThemeLayout and ns.ThemeLayout()), tostring(ns.IsCineModeOn())))
	r:Pass("Crimson Vanguard on, " .. #frames .. " frame(s) checked")
end

local function SpecStep(index, spec)
	return function(r)
		if InCombatLockdown() then return r:Skip("a fight started") end
		local frames = Frames()
		for _, each in ipairs(frames) do
			local key = "unitPart" .. each[2] .. "Art"
			r:Set(key, spec.row)
			r:Set("styleOver_" .. key, spec.over)
		end
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		if ns.RefreshAllStyles then ns.RefreshAllStyles() end
		r:Log(("row %s, override %s, target %s"):format(tostring(spec.row), spec.over, tostring(UnitExists("target"))))
		r:Prompt(("%d/%d, hands off: Frame art %s, override %s. The theme's box should be %s."):format(index, #SPECS,
			spec.row and "ticked" or "unticked", spec.over, spec.drawn and "DRAWN" or "GONE"),
			"Hands off: watch your frames at the bottom left.", STEP, nil, true)
		r:Sleep(SETTLE)
		local behind = {}
		for _, each in ipairs(frames) do
			local frame = _G[each[1]]
			if frame then behind[#behind + 1] = frame end
			local why = ArtWhy(each[1]) or {}
			local drawn, count, line = Pieces(frame)
			-- (The game's art hidden or not, as the row and override say; the box with it.)
			local ok = count > 0 and drawn == spec.drawn and (not why.hidden) == spec.drawn
			r:Verdict(ok, ("%s: box %s (want %s), Why: hidden %s over %s held %s; %d pieces: %s"):format(
				each[1], drawn and "drawn" or "hidden", spec.drawn and "drawn" or "hidden",
				tostring(why.hidden), tostring(why.over), tostring(why.held), count, line))
			if count == 0 then r:Log("no theme pieces on this frame: the theme's shape isn't drawn") end
		end
		r:Shot(("step %d %s"):format(index, spec.key), { behind = behind })
		r:Sleep(math.max(0, STEP - SETTLE - 3))
	end
end

local steps = { { key = "setup", title = "Crimson Vanguard and its switches on", handsOff = true, run = Setup } }
for index, spec in ipairs(SPECS) do
	steps[#steps + 1] = { key = spec.key:gsub(" ", ""), title = ("%s, override %s: box %s"):format(
		spec.row and "row ticked" or "row unticked", spec.over, spec.drawn and "drawn" or "gone"),
		seconds = STEP, handsOff = true, run = SpecStep(index, spec) }
end

-- The party's own frames in the style themes (a player, 2026-12-25, Hearthside on Forever: a member's mana, rage or
-- energy bar is the health's color and never goes down; Adventurer is fine). Edit Mode shows them with you in each, no
-- group needed. Run 1 (q66f9): with every bar full, all 17 themes drew both bars right once dressed, and its PASS judged
-- nothing (a fill's place is secret). So now: the game's own redraw (PartyMemberFrame.lua's UpdateArt: a roster change,
-- a reconnect, a vehicle), what it does to the bars' look, after our dress, then ours again.
local PARTY_THEMES = { "hearth", "open", "forge", "slate", "codex" } -- (one of each way the bars are dressed)
local Steps = ns.TestSteps
local function PlaceWords(region)
	local l, b, w, h = region:GetRect()
	return ("%s,%s %sx%s"):format(Steps.Show(l), Steps.Show(b), Steps.Show(w), Steps.Show(h))
end
local function FillWords(bar)
	local fill = bar:GetStatusBarTexture()
	local atlas = fill:GetAtlas()
	local info = atlas and C_Texture.GetAtlasInfo(atlas)
	local layer, sub = fill:GetDrawLayer()
	local r, g, b = fill:GetVertexColor()
	return ("bar %s level %s, fill size %s x %s, art %s (its own size %s), layer %s %s, color %s %s %s, masks %s"):format(PlaceWords(bar),
		tostring(bar:GetFrameLevel()), Steps.Show(fill:GetWidth()), Steps.Show(fill:GetHeight()),
		tostring(atlas or fill:GetTexture()), info and (info.width .. "x" .. info.height) or "-", tostring(layer), tostring(sub),
		Steps.Show(r), Steps.Show(g), Steps.Show(b), Steps.Show(fill:GetNumMaskTextures()))
end
local function PartyUp()
	local list = {}
	for i = 1, 4 do
		local frame = _G.PartyFrame and _G.PartyFrame["MemberFrame" .. i]
		if frame and frame:IsVisible() then list[#list + 1] = frame end
	end
	return list
end
-- What the game's redraw does to the look of the bars, and only that: its health art back at its own size, the power
-- bar back at its own spot. (Never the game's own UpdateArt, nor SetValue on these bars: from our code they taint its
-- health checks, 22 errors in run 2, qaa03.)
local function RedrawAsGame(frame)
	local health, power = ns.UnitFrameBars(frame)
	local place = frame.ArtLayoutInfo.Player.Mana
	health.HealthBarTexture:SetAtlas("UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health", true)
	power:SetWidth(place.Width)
	power:SetPoint("TOPLEFT", frame, "TOPLEFT", place.OffsetX, place.OffsetY)
end
-- What's wrong with the first member's bars, as words (nil: nothing), and whether both places could be read.
local function ReadParty(r, label)
	local frame = PartyUp()[1]
	if not frame then return nil, false end
	local health, power = ns.UnitFrameBars(frame)
	r:Log(label .. " health: " .. FillWords(health))
	r:Log(label .. " power: " .. FillWords(power))
	local hb, pt = Steps.Num(health:GetBottom()), Steps.Num(power:GetTop())
	if not (hb and pt) then return nil, false end
	local wrong = {}
	if pt > hb + 0.5 then wrong[#wrong + 1] = ("power bar %.1f into the health bar"):format(pt - hb) end
	if health:GetStatusBarTexture():GetAtlas() then wrong[#wrong + 1] = "the game's art on the health bar" end
	return #wrong > 0 and table.concat(wrong, ", ") or nil, true
end
steps[#steps + 1] = { key = "party", title = "the party's bars after the game redraws them",
	proven = "themeart run 4 (q6ce0, Forever): 8 redraws of the game's heard, bars right after each in five themes", run = function(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	if ns.RaidStyleParty() then
		r:WaitFor("Open Edit Mode below, click the party frames, untick Use Raid-Style Party Frames, then close Edit Mode.", {
			buttons = { { kind = "editmode", big = true } },
			check = function() return not ns.RaidStyleParty() and #PartyUp() == 0 end })
	end
	r:Keep("snapshot", ns.StyleSnapshot())
	r:Set("styleThemeReachUnit", true) -- (your own look on the Unit Frames kept the theme off them, qb4ef)
	ns.ApplyStyleTheme("hearth", true)
	r:Sleep(1)
	-- (Opening Edit Mode, the game redraws the party itself: counted, and our bars right after it.)
	local redraws = 0
	for i = 1, 4 do
		local frame = _G.PartyFrame and _G.PartyFrame["MemberFrame" .. i]
		if frame then hooksecurefunc(frame, "UpdateArt", function() redraws = redraws + 1 end) end
	end
	r:WaitFor("Click Open Edit Mode below, and leave it open.", { buttons = { { kind = "editmode", big = true } },
		check = function() return #PartyUp() > 0 end })
	r:Sleep(1)
	local wrong, read = ReadParty(r, "hearth, after the game's own redraw")
	r:Log(("the game's own redraws as Edit Mode opened: %d"):format(redraws))
	r:Verdict(read and not wrong, "after Edit Mode opened: " .. (wrong or (read and "places right, ours on it" or "not readable")))
	local member = PartyUp()[1]
	local bar, under = ns.UnitFrameBars(member)
	r:Log(("protected (in a fight our fix moves only what isn't): health %s, power %s, name %s, the frame %s"):format(
		tostring(bar:IsProtected()), tostring(under:IsProtected()), tostring(member.Name and member.Name:IsProtected()),
		tostring(member:IsProtected())))
	local selection = _G.PartyFrame.Selection -- (Edit Mode's blue over the frames: clear for the shots)
	if selection then selection:SetAlpha(0) end
	for _, key in ipairs(PARTY_THEMES) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		local function Look(label, judged)
			local wrong, read = ReadParty(r, key .. ", " .. label)
			r:Shot(key .. ", " .. label, { behind = _G.PartyFrame })
			if not judged then r:Log(key .. ", " .. label .. ": " .. (wrong or (read and "places right" or "places not readable"))) return end
			if not read then return r:Fail(key .. ", " .. label .. ": places not readable, not judged") end
			r:Verdict(not wrong, key .. ", " .. label .. ": " .. (wrong or "places right, ours on it"))
		end
		ns.ApplyStyleTheme(key, true)
		r:Sleep(0.8) -- (past the settling pass, 0.4 s)
		Look("dressed", true)
		for _, frame in ipairs(PartyUp()) do
			RedrawAsGame(frame)
			ns.PartyRedrawnForTest(frame)
		end
		ReadParty(r, key .. ", in the redraw's own frame")
		r:Sleep(1)
		Look("after the game's redraw", true)
		ns.RefreshUnitStyle()
		r:Sleep(0.8)
		Look("dressed again", true)
	end
	if selection then selection:SetAlpha(1) end
end }

-- Hearthside in the game's housing art (2026-12-26). Each piece where it was measured, the ring round the portrait, the
-- rows clear of the picture, at three portrait sizes; the shots say how it looks.
local HEARTH_FRAMES = { { "PlayerFrame", "PLAYER" }, { "TargetFrame", "TARGET" }, { "FocusFrame", "FOCUS" }, { "PetFrame", "PET" } }
steps[#steps + 1] = { key = "hearth", title = "Hearthside in the game's timber, three portrait sizes", run = function(r)
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	for _, line in ipairs(ns.GameArtReport()) do r:Verdict(line:find("NOT used", 1, true) == nil or line:find("^planks") ~= nil, line) end
	r:Verdict(ns.GameArt("planks") ~= nil or ns.GameArt("planks2") ~= nil, "one of the two plank pieces is there")
	r:Keep("snapshot", ns.StyleSnapshot())
	for _, part in ipairs({ "Unit", "Tooltips" }) do r:Set("styleThemeReach" .. part, true) end
	ns.ApplyStyleTheme("hearth", true)
	if ns.db.ufShape ~= "circle" then return r:Fail("setup not met: the theme didn't reach the Unit Frames, shape " .. tostring(ns.db.ufShape)) end
	for _, start in ipairs({ "ufStyle", "showInUnits", "tooltipStyle", "mouseover" }) do
		local switch = start
		while switch do
			r:Set(switch, true)
			switch = ns.PageSwitchOf(switch)
		end
	end
	r:Sleep(1)
	if not _G.TargetFrame:IsVisible() then -- (open from step 7: asked again, it cost two clicks, qb4ef)
		r:WaitFor("Click Open Edit Mode below, and leave it open.", { buttons = { { kind = "editmode", big = true } },
			check = function() return _G.TargetFrame:IsVisible() end })
	end
	-- (Edit Mode's blue over every frame, clear for the shots: another's lay over the target and focus, q6ce0.)
	local cleared = {}
	for _, frame in ipairs(_G.EditModeManagerFrame.registeredSystemFrames or {}) do
		if frame.Selection then
			frame.Selection:SetAlpha(0)
			cleared[#cleared + 1] = frame.Selection
		end
	end
	local list = {}
	for _, each in ipairs(HEARTH_FRAMES) do
		local frame = _G[each[1]]
		if frame and frame:IsVisible() then
			list[#list + 1] = { frame, each[2] }
		end
	end
	local first = {}
	for _, size in ipairs({ 1, 0.7, 1.3 }) do
		if InCombatLockdown() then return r:Skip("a fight started") end
		r:Set("ufPortraitSize", size)
		ns.RefreshUnitStyle()
		r:Sleep(1)
		for _, each in ipairs(list) do
			local frame, id = each[1], each[2]
			local shape, holder = ns.UnitPortraitShape(frame)
			local art = type(holder) == "table" and holder.gameArtRing
			local wide = type(holder) == "table" and Steps.Num(holder:GetWidth())
			local label = ("%s at %d%%"):format(id, size * 100)
			if not (art and wide) then
				r:Fail(("%s: no game ring (shape %s, width %s)"):format(label, tostring(shape), Steps.Show(wide)))
			else
				first[id] = first[id] or wide
				local health = ns.UnitFrameBars(frame)
				local hl, hr = Steps.Num(health:GetLeft()), Steps.Num(health:GetRight())
				local pl, pr = Steps.Num(holder:GetLeft()), Steps.Num(holder:GetRight())
				local clear = hl and hr and pl and pr and math.max(hl - pr, pl - hr)
				r:Verdict(art:IsShown() and math.abs(wide / first[id] - size) < 0.02 and clear ~= nil and clear > -6 and hr - hl > 40,
					("%s: ring %s, portrait %.1f wide (%.2f of 100%%'s), bars %s from it and %s wide, ring art %s"):format(label,
						art:IsShown() and "shown" or "hidden", wide, wide / first[id], Steps.Show(clear),
						Steps.Show(hl and hr and hr - hl), PlaceWords(art)))
			end
			r:Shot(label, { behind = frame, pad = 24 })
		end
		if size == 1 then
			local party = PartyUp()
			if #party > 0 then
				r:Log("party health: " .. FillWords((ns.UnitFrameBars(party[1]))))
				r:Shot("party at 100%", { behind = _G.PartyFrame })
			end
		end
	end
	for _, selection in ipairs(cleared) do selection:SetAlpha(1) end
	r:Set("ufPortraitSize", 1)
	ns.RefreshUnitStyle()
	if r:Proven("timber tooltip: seen in qb4ef's last shot") then return end
	local tip = _G.GameTooltip
	tip:SetOwner(UIParent, "ANCHOR_NONE")
	tip:ClearAllPoints()
	tip:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	tip:SetHyperlink("item:6948")
	tip:Show()
	r:Sleep(0.5)
	r:Log("tooltip " .. PlaceWords(tip))
	r:Shot("tooltip", { behind = tip, pad = 30 })
	tip:Hide()
end }

ns.TestKit.Define({
	name = "themeart",
	key = "themeArt",
	title = "Theme art",
	about = "a style theme's box going with the Frame art rows and their overrides",
	needs = "Out of a fight, no target (a pet out adds the pet frame)",
	settings = { "styleTheme", "unitPartPlayerArt", "styleOver_unitPartPlayerArt", "unitPartPetArt",
		"styleOver_unitPartPetArt", "ufPortraitSize" },
	files = { "Style/UnitStyle.lua", "Style/ThemeGameArt.lua", "Style/StyleThemes.lua", "Frames.lua" },
	putBack = function(extra)
		local said = {}
		local db = ns.db
		if type(extra.lists) == "table" then
			for _, each in ipairs(extra.lists) do
				if type(db[each[1]]) == "table" then
					if each[3] == "nil" then db[each[1]][each[2]] = nil else db[each[1]][each[2]] = each[3] end
				end
			end
			said[#said + 1] = #extra.lists .. " row column(s)"
		end
		if type(extra.snapshot) == "table" and ns.RestoreStyleSnapshot then
			ns.RestoreStyleSnapshot(extra.snapshot)
			said[#said + 1] = "your style"
		end
		if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end
		return #said > 0 and (table.concat(said, " and ") .. " put back") or "nothing of its own"
	end,
	steps = steps,
})

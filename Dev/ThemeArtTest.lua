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

ns.TestKit.Define({
	name = "themeart",
	key = "themeArt",
	title = "Theme art",
	about = "a style theme's box going with the Frame art rows and their overrides",
	needs = "Out of a fight, no target (a pet out adds the pet frame)",
	settings = { "styleTheme", "unitPartPlayerArt", "styleOver_unitPartPlayerArt", "unitPartPetArt",
		"styleOver_unitPartPetArt" },
	files = { "Style/UnitStyle.lua", "Style/StyleThemes.lua", "Frames.lua" },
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

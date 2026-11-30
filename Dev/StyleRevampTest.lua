-- /cine debug stylerevamp [steps]: one run checking the style revamp's
-- releases 1-4 in the game (Tools/style-revamp). A kit test
-- (Dev/TestKit.lua), timed steps, hands off but for step 5; each sets what
-- it shows, takes a screenshot just before the change and 2 seconds into it
-- (named in the log), and puts its settings back before the next (all of
-- them at the end, and at the next login after a /reload mid-run: the kit's
-- undo):
--   1 sort:     CineMode on, names on plates: which Name Style row each
--               name goes by (your target, group, players, NPCs...);
--   2 dress:    every name a red outline (the colored outline: its cost,
--               names up and frame rate, before and after), your target's
--               bigger with a gold glow and a dark band;
--   3 theme:    the Subtitle name theme: white names on dark bands;
--   4 main:     Gilded Codex picked on General (then Undo): names in its
--               name theme, plates in its bar; Names unticked on the Pages
--               tab keeps the names it had;
--   5 full:     CineMode off: full plates' names take All names' thick
--               outline and shadow (it waits 8 seconds: you target an NPC first);
--   6 plate:    the Clean plate theme: flat bars with a thin black line;
--   7 panel:    Nameplate Style with a row's Look panel open;
--   8 names:    Name Style;
--   9 pages:    General's Pages tab (the Theme column).
-- Steps as arguments (stylerevamp 2 3) redo just those. Into its own saved
-- list, CinematicDB.styleRevampLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETUP, STEP, WAIT = 12, 14, 4 -- seconds: the first step, each one's, before the change
local NIL = "<nil>" -- (the kit's undo: a setting that had no value)

local run -- the kit's run going now; run.fps, run.redrawMs, run.kept: carried between steps

local function Say(text) if run then run:Log(text) end end

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Known(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end

local function Redraw()
	if ns.NameRowsChanged then ns.NameRowsChanged() end
	if ns.RefreshPlateNameStyle then ns.RefreshPlateNameStyle() end
	if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
	if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
	if ns.RefreshPlateGuilds then ns.RefreshPlateGuilds() end
end
-- Every setting the run changed, back as it was at the start (each step on
-- its own: the last one's put back first). The kit's undo holds them.
local function Reset()
	local undo = CinematicDB and CinematicDB.styleRevampUndo
	for key, value in pairs(undo and undo.settings or {}) do
		if value == NIL then ns.db[key] = nil else ns.db[key] = value end
	end
	Redraw()
end

-- CineMode on or off for a step (names on faded plates need it on); put
-- back as it was at the end.
local function CineOn() return ns.lastCinematic and true or false end
local function CineMode(on)
	run:Keep("cineWas", CineOn())
	if CineOn() == on then return end
	if Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	Say("CineMode toggled " .. (on and "on" or "off"))
end
local function Set(key, value) run:Set(key, value) end

-- Every plate on the screen: its unit, kind, Name Style row, and our name
-- text (shown, its width readable, its glow and band, its outline copies).
local function Plates(tag)
	local counts, shown, secretWidths, total = {}, 0, 0, 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates() or {}) do
		local unitFrame = plate.UnitFrame
		local forbidden = plate.IsForbidden and plate:IsForbidden()
		if unitFrame and not forbidden then
			total = total + 1
			local unit = plate.namePlateUnitToken or unitFrame.unit
			local okName, name = pcall(UnitName, unit or "")
			local kind = unit and ns.PlateKind and ns.PlateKind(unit)
			local row = ns.NameRowOf and ns.NameRowOf(unitFrame, unit) or "?"
			counts[row] = (counts[row] or 0) + 1
			local text = ns.PlateNameText and ns.PlateNameText(plate)
			local width = text and select(2, pcall(text.GetStringWidth, text))
			if text then shown = shown + 1 end
			if text and not Known(width) then secretWidths = secretWidths + 1 end
			local dress = text and text.cineDress
			Say(("%s %s: %s kind %s row %s, our text %s width %s, glow %s band %s, outline copies %s"):format(tag,
				tostring(unit), okName and Plain(name) or "error", tostring(kind), tostring(row), text and "shown" or "no",
				Plain(width), tostring(dress and dress.glow:IsShown()), tostring(dress and dress.back:IsShown()),
				tostring(text and text.cineRim and text.cineRim.on)))
		end
	end
	local rows = {}
	for row, count in pairs(counts) do rows[#rows + 1] = row .. " " .. count end
	table.sort(rows)
	return total, shown, secretWidths, table.concat(rows, ", ")
end

-- The frame rate over the last second (the cost of the colored outline).
local function FPS() return GetFramerate and GetFramerate() or 0 end

-- Your target's full plate name: its font flags and shadow (step 5).
local function TargetName()
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	local name = plate and plate.UnitFrame and plate.UnitFrame.name
	if not name or (plate.IsForbidden and plate:IsForbidden()) then return "no target plate name" end
	local ok, file, size, flags = pcall(name.GetFont, name)
	local okS, sx, sy = pcall(name.GetShadowOffset, name)
	return ("target name font %s size %s flags %s, shadow %s,%s"):format(ok and Plain(file) or "error",
		ok and Plain(size) or "", ok and Plain(flags) or "", okS and Plain(sx) or "?", okS and Plain(sy) or "?")
end

-- A Look panel or page, open, for the panel steps.
local function OpenPage(page)
	if InCombatLockdown() then return "in a fight: not opened" end
	local ok, err = pcall(ns.OpenOptions, page)
	return ok and ("opened " .. page) or ("couldn't open " .. page .. ": " .. tostring(err))
end

-- The steps: what the box says, what changes (apply), what's logged after.
local STEPS = {
	{ key = "sort", say = "CineMode is on. Look at the NAMES over heads. Nothing should change: " ..
		"the test reads which kind each name is. Hands off.",
		apply = function()
			CineMode(true)
			-- (A row with a setting of its own, the same value: names get sorted.)
			Set("nameLookHostileNPCsAlpha", 1)
			Redraw()
		end,
		after = function()
			local total, shown, secret, rows = Plates("sort")
			run.fps = FPS()
			return ("plates %d, our names shown %d (secret widths %d), rows: %s"):format(total, shown, secret, rows)
		end },
	{ key = "dress", say = "EVERY NAME gets a RED OUTLINE, and NPC names get BIGGER with a GOLD " ..
		"GLOW and a DARK BAND behind them. Hands off.",
		apply = function()
			CineMode(true)
			Set("nameLookHostileNPCsAlpha", 1)
			Set("plateNameOutline", 1)
			Set("plateNameOutlineColor", "custom")
			Set("plateNameOutlineR", 1)
			Set("plateNameOutlineG", 0)
			Set("plateNameOutlineB", 0)
			for _, row in ipairs({ "Target", "FriendlyNPCs", "NeutralNPCs", "HostileNPCs", "ServiceNPCs" }) do
				Set("nameLook" .. row .. "Size", 1.3)
				Set("nameLook" .. row .. "Glow", "soft")
				Set("nameLook" .. row .. "Back", "band")
			end
			local before = debugprofilestop()
			Redraw()
			run.redrawMs = debugprofilestop() - before
		end,
		after = function()
			local total, shown, secret, rows = Plates("dress")
			return ("names shown %d of %d plates (secret widths %d: their glow and band use one width), " ..
				"rows %s; frame rate %.0f before, %.0f with red outlines; redraw %.1f ms"):format(shown, total, secret,
				rows, run.fps or 0, FPS(), run.redrawMs or 0)
		end },
	{ key = "theme", say = "The NAMES turn WHITE on DARK BANDS, like film subtitles. Hands off.",
		apply = function()
			CineMode(true)
			Set("nameTheme", "subtitle")
			Redraw()
		end,
		after = function()
			local _, shown = Plates("theme")
			local theme = ns.NameThemeNow and ns.NameThemeNow()
			return ("name theme %s, names shown %d"):format(theme and theme.key or "none", shown)
		end },
	{ key = "main", say = "The whole look turns to GILDED CODEX (bars, frames). Names and plates " ..
		"should follow it. Then it's undone. Hands off.",
		apply = function()
			CineMode(true)
			if InCombatLockdown() then return "in a fight" end
			run.kept = { ns.db.styleThemeKept }
			Set("nameTheme", "main")
			Set("plateTheme", "main")
			ns.ApplyStyleTheme("codex")
			Redraw()
		end,
		after = function()
			local db = ns.db
			local theme = ns.NameThemeNow and ns.NameThemeNow()
			local texture = ns.PlateThemeBar and ns.PlateThemeBar()
			local _, shown = Plates("main")
			-- (Names unticked on the Pages tab: a pick keeps the names it had.)
			local reachBefore = db.styleThemeReachNames
			db.styleThemeReachNames = false
			ns.ApplyStyleTheme("forge", true)
			local pinned = db.nameTheme
			db.styleThemeReachNames = reachBefore
			ns.UndoStyleTheme()
			db.styleThemeKept = run.kept and run.kept[1]
			return ("names follow %s (want codex), plate bar %s (want gilt), names shown %d; Names unticked " ..
				"then Emberforge picked: name theme %s (want codex); undone, theme now %s"):format(theme and theme.key
				or "none", tostring(texture), shown, tostring(pinned), tostring(db.styleTheme))
		end },
	{ key = "full", wait = 8, say = "CLICK an NPC to TARGET it now. CineMode turns OFF. Then the names " ..
		"on the FULL NAMEPLATES get a THICK black OUTLINE and a shadow.",
		apply = function()
			CineMode(false)
			Say("before: " .. TargetName())
			Set("handlePlateStyle", true)
			Set("plateNameOutline", 2)
			Set("plateNameShadow", true)
			Redraw()
			-- (Ours set? Then whether the game puts its own back: read again later.)
			local plate = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
			local look = plate and ns.PlateLookNow and ns.PlateLookNow(plate)
			Say(("just after: looks on %s, target's look outline %s shadow %s, %s"):format(
				tostring(ns.PlateLooksOn and ns.PlateLooksOn()), tostring(look and look.outline),
				tostring(look and look.shadow), TargetName()))
		end,
		after = function()
			return TargetName() .. " (want THICKOUTLINE in its flags; see 'just after' above: set then put back " ..
				"by the game, or never set)"
		end },
	{ key = "plate", say = "The HEALTH BARS on the plates turn FLAT with a THIN BLACK LINE round them. Hands off.",
		apply = function()
			CineMode(false)
			Set("plateTheme", "clean")
			Redraw()
		end,
		after = function()
			local texture, kind, size = ns.PlateThemeBar()
			return ("plate theme bar: %s, border %s %s (want flat, line 1)"):format(tostring(texture),
				tostring(kind), tostring(size))
		end },
	{ key = "panel", say = "The settings open on NAMEPLATE STYLE with a row's LOOK panel beside them. Hands off.",
		apply = function()
			local opened = OpenPage("Nameplate Style")
			for _, each in ipairs(ns.LOOK_PANELS or {}) do
				if tostring(each.title):find(" - ", 1, true) and not each.pop:IsShown() then
					each.pop:Show()
					break
				end
			end
			Say(opened)
		end,
		after = function() return "see the AFTER screenshot (tags, Hold to compare, Copy look, Paste, Start from a theme)" end },
	{ key = "names", say = "The settings show NAME STYLE. Hands off.",
		apply = function() Say(OpenPage("Name Style")) end,
		after = function()
			-- (A kind's row with nothing of its own: All names' and the game's, never false.)
			local values = {}
			for _, setting in ipairs({ "Colour", "Friends", "Glow", "Back", "Outline" }) do
				local value, from = ns.NameLookValue("GroupMembers", setting)
				values[#values + 1] = ("%s=%s (%s)"):format(setting, tostring(value), tostring(from))
			end
			return "Group members row: " .. table.concat(values, ", ") ..
				" (want true, blue, none, none, 0); see the AFTER screenshot (theme strip, scene, rows)"
		end },
	{ key = "pages", say = "The settings show the Style hub's PAGES tab. Hands off.",
		apply = function() Say(OpenPage("Style General")) end,
		after = function() return "see the AFTER screenshot (the Theme column at the right)" end },
}

-- The settings the steps change (the context line shows them).
local SETTINGS = { "nameLookHostileNPCsAlpha", "plateNameOutline", "plateNameOutlineColor", "plateNameOutlineR",
	"plateNameOutlineG", "plateNameOutlineB", "nameTheme", "plateTheme", "handlePlateStyle", "plateNameShadow" }
for _, row in ipairs({ "Target", "FriendlyNPCs", "NeutralNPCs", "HostileNPCs", "ServiceNPCs" }) do
	for _, part in ipairs({ "Size", "Glow", "Back" }) do SETTINGS[#SETTINGS + 1] = "nameLook" .. row .. part end
end

-- One timed step: the last one's settings put back, a shot BEFORE, the
-- change, a shot AFTER, what it found (verdict-free: the shots tell).
local function Step(number)
	local step = STEPS[number]
	return function(r)
		run = r
		Reset()
		local wait = step.wait or WAIT -- (a step with something to do first waits longer)
		r:Log(("in combat %s, CineMode %s"):format(tostring(InCombatLockdown()), tostring(ns.lastCinematic)))
		r:Sleep(math.max(0, wait - 0.6 - 1.5)) -- (the shot waits 1.5 s before it's taken)
		r:Shot(("step %d %s BEFORE"):format(number, step.key))
		local ok, why = pcall(step.apply)
		local skipped = not ok and ("error: " .. tostring(why)) or why
		if skipped then return r:Skip("couldn't: " .. tostring(skipped)) end
		r:Sleep(1)
		r:Shot(("step %d %s AFTER"):format(number, step.key))
		local fine, found = pcall(step.after)
		r:Log("found: " .. (fine and tostring(found) or ("error: " .. tostring(found))))
		r:Sleep(math.max(0, STEP - wait - 1 - 2.7 - 1.2))
	end
end

ns.TestKit.Define({
	name = "stylerevamp",
	key = "styleRevamp",
	title = "Style revamp",
	about = "the style revamp's releases 1-4: name rows, dress, name and plate themes, the Look panel and pages",
	needs = "At least 4 NPCs or players near you, their names over their heads (a busy street), out of a fight",
	cineMode = true, -- (it switches CineMode itself)
	settings = SETTINGS,
	files = { "Plates/NameRowLook.lua", "Plates/NameThemes.lua", "Plates/PlateThemes.lua", "Plates/PlateParts.lua",
		"Style/StyleThemes.lua" },
	context = function()
		local db = ns.db
		local raw = {}
		for _, setting in ipairs({ "Colour", "Friends", "Outline", "Size", "Alpha", "Shadow", "ShadowAlpha", "Font" }) do
			raw[#raw + 1] = setting .. "=" .. tostring(db["plateName" .. setting])
		end
		local reach = {}
		for _, part in ipairs(ns.THEME_PARTS or {}) do reach[#reach + 1] = part .. "=" .. tostring(db["styleThemeReach" .. part]) end
		return ("style on %s, theme %s, plate theme %s, name theme %s, Name Style page %s, Nameplate Style page %s,"
			.. " moved to inherit %s, game's names kept %s; All names saved: %s; Theme reaches: %s"):format(
			tostring(db.styleGeneral), tostring(db.styleTheme), tostring(db.plateTheme), tostring(db.nameTheme),
			tostring(db.plateNameStyle), tostring(db.handlePlateStyle), tostring(db.nameInheritV1),
			tostring(db.nameThemeGameV1), table.concat(raw, " "), table.concat(reach, " "))
	end,
	setup = function(r)
		run = r
		local plates = C_NamePlate and #C_NamePlate.GetNamePlates() or 0
		r:Log(("nameplates on screen at the start: %d (want 4 or more)"):format(plates))
		r:Prompt("Hands off: the test turns CineMode on and off by itself. Don't target anyone (where at least 4 NPCs"
			.. " or players stand near you, their names over their heads, out of a fight).",
			("%d nameplates on screen (want 4 or more)"):format(plates), SETUP, nil, true)
		r:Sleep(SETUP)
	end,
	-- (The kit puts the settings back first; then they're drawn, and CineMode as it was.)
	putBack = function(extra)
		Redraw()
		run = nil
		local was = extra.cineWas
		if was ~= nil and was ~= NIL then
			local function Back()
				if CineOn() ~= was and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			end
			-- (At the login after a cut-off run: once CineMode has settled.)
			if ns.TestKit.Running() then Back() else C_Timer.After(3, Back) end
			return "names redrawn, CineMode " .. (was and "on" or "off") .. " as it was"
		end
		return "names redrawn"
	end,
	-- (Each step's say is STEPS' words, on the box as it starts, with its length.)
	steps = {
		{ key = "sort", title = "which Name Style row each name goes by", say = STEPS[1].say, seconds = STEP,
			handsOff = true, run = Step(1) },
		{ key = "dress", title = "red outlines, bigger NPC names with a glow and band", say = STEPS[2].say,
			seconds = STEP, handsOff = true, run = Step(2) },
		{ key = "theme", title = "the Subtitle name theme", say = STEPS[3].say, seconds = STEP, handsOff = true,
			run = Step(3) },
		{ key = "main", title = "Gilded Codex picked, then undone", say = STEPS[4].say, seconds = STEP, handsOff = true,
			run = Step(4) },
		{ key = "full", title = "full plates' names: thick outline and shadow (you target an NPC)", say = STEPS[5].say,
			seconds = STEP, run = Step(5) },
		{ key = "plate", title = "the Clean plate theme", say = STEPS[6].say, seconds = STEP, handsOff = true,
			run = Step(6) },
		{ key = "panel", title = "Nameplate Style with a Look panel", say = STEPS[7].say, seconds = STEP,
			handsOff = true, run = Step(7) },
		{ key = "names", title = "Name Style", say = STEPS[8].say, seconds = STEP, handsOff = true, run = Step(8) },
		{ key = "pages", title = "General's Pages tab", say = STEPS[9].say, seconds = STEP, handsOff = true,
			run = Step(9) },
	},
})

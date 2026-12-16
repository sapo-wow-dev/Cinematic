-- Nameplate Style's Quick tab (Plates/PlateQuickPage.lua) on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/platequick.lua [forever|retail] < /dev/null
-- 1. The tab: second in Nameplate Style's tabs, its page built with the editor, its four
--    sub-tabs (Name, Cast bar, Parts, Size), the thirteen switches; Layout's (and the level
--    box's) hidden on retail.
-- 2. No two switches write the same setting.
-- 3. Each switch through the Studio, as a click makes it: starts On or Off as it should; On
--    writes its settings (Layout's switch with a layout one) and reads On; Undo puts back
--    every setting exactly; Off writes its Off; a setting changed by hand reads Custom (and
--    the row's tag says so); Reset puts back how it starts.
-- (The measured switches (the name's move, the icon's size, the cast bar's width) need the
-- game's plate: only their unmeasured lines are checked here; the game test measures.)
-- Exit 1 on any FAIL.
local client = ...
client = client or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local Studio = ns.Studio
local fails, passes = 0, 0
local function Check(ok, text)
	if ok then passes = passes + 1 else fails = fails + 1 print("FAIL " .. text) end
end

-- (The page made: on first open since 2026-12-03, Options.lua's lazyPages.)
if ns.MakeLazyPages then
	ns.MakeLazyPages("platequick test", { { canvas = ns.SettingsPageCanvas("Nameplate Quick") } })
end
local f = Studio and Studio.frames.platequick
Check(f ~= nil, "the platequick frame is registered")
if not f then print(client .. ": no frame") os.exit(1) end

-- 1. The tab and its page.
local tabs = ns.ShowInTabs("plates")
local names = {}
for _, each in ipairs(tabs) do names[#names + 1] = each[2] end
local styleTabs = {}
for _, name in ipairs(names) do
	if ns.STYLE_PAGES[name] then styleTabs[#styleTabs + 1] = name end
end
-- (First since 2026-12-02, the user: "i think I want quick first in the tab now"; second before.
-- The Nameplates icon's row of looks under its Style tab since 2026-12-11.)
Check(styleTabs[1] == "Nameplate Quick" and styleTabs[2] == "Nameplate Style",
	"Quick first in Nameplates' row of looks: " .. table.concat(styleTabs, ", "))
Check(f.pageCanvas ~= nil, "the Quick page built with the editor")
Check(ns.plateQuickPage ~= nil and ns.plateQuickPage.holder ~= nil, "the Quick page's preview made")
local PARTS = {}
for _, part in ipairs(f.parts) do PARTS[#PARTS + 1] = part.label end
-- (Themes first since 2026-12-03, the user: "First, before Name".)
Check(table.concat(PARTS, ",") == "Themes,Name,Cast bar,Parts,Size", "its sub-tabs: " .. table.concat(PARTS, ","))
local SW = ns.PLATE_QUICK_SWITCHES
-- (15 since 2026-12-01: Wide cast bar out, No cast bar and No spell name in; Gray if locked now
-- Can't interrupt; No name and Icon in bar in; Marker on left, Crowd on top and Compact plates now
-- the Marker, Crowd control and Size lists; then the Name alignment and Cast bar height lists;
-- Spell in bar, Icon in bar, No spell icon and No spell name now the Spell icon and Spell name lists.)
-- (16: the Debuffs list, 2026-12-01. 18: No name now the Name opacity list, and the Name width list and
-- Debuff numbers switch new, 2026-12-02. 19: Size now the Width and Height lists, 2026-12-02. Still 19: Debuffs
-- only now the Buffs list, 2026-12-02. 20: the Name size list, 2026-12-02. 22: Class icon and Class icon
-- side, 2026-12-04.)
Check(SW and #SW == 22, "twenty-two switches and lists: " .. tostring(SW and #SW))

-- Each switch's row (its prop and part) by its label.
local function RowOf(sw)
	for _, part in ipairs(f.parts) do
		for _, group in ipairs(part.groups) do
			for _, prop in ipairs(group.props) do
				if prop.label == sw.label then return prop, part end
			end
		end
	end
end
local db = ns.GetDB()
for _, sw in ipairs(SW) do
	local prop = RowOf(sw)
	Check(prop ~= nil and prop.kind == (sw.choices and "drop" or "switch"), sw.id .. ": a " .. (sw.choices and "list" or "switch") .. " row")
	if prop then
		local shown = Studio.Shown(prop, db, false)
		local want = not (ns.isRetail and (sw.layout or sw.forever)) and not sw.parked -- (parked: Class icon's, 2026-12-04)
		Check(shown == want, ("%s: shown %s on %s"):format(sw.id, tostring(shown), client))
		Check(type(prop.tip) == "string" and prop.tip ~= "", sw.id .. ": a tooltip")
	end
end

-- The switches' look: the one on/off pill (ns.MakeSwitchLook), not the old gold box (the user
-- 2026-12-01, "these checkboxes are ugly"). Every Style editor's switch is this one.
do
	local clicked
	local sw = Studio.C.Switch(UIParent, function(value) clicked = value end)
	Check(sw.track ~= nil and sw.knob ~= nil and sw.fill == nil, "the editor's switch is the pill (a track and a knob)")
	Check(sw.on == false, "it starts off")
	sw:SetValue(true)
	Check(sw.on == true and sw.value == true, "SetValue(true) paints it on")
	sw:GetScript("OnClick")(sw)
	Check(clicked == false, "a click asks for the other value")
end

-- 2. No two switches write the same setting.
local seen = {}
for _, sw in ipairs(SW) do
	local lines = {}
	for _, each in ipairs(sw.on or {}) do lines[#lines + 1] = each end
	for _, each in ipairs(sw.retailOn or {}) do lines[#lines + 1] = each end
	for _, choice in ipairs(sw.choices or {}) do for _, each in ipairs(choice[3]) do lines[#lines + 1] = each end end
	local mine = {} -- (a list's choices share their targets: only other switches count)
	for _, line in ipairs(lines) do
		local key = type(line[1]) == "table" and ("layout " .. line[1].part .. "." .. line[1].field) or line[1]
		if not mine[key] then
			Check(seen[key] == nil, ("%s and %s both write %s"):format(tostring(seen[key]), sw.id, key))
			seen[key] = sw.id
			mine[key] = true
		end
	end
end

-- 3. Each switch as a click makes it.
-- (Level box too, the user 2026-12-01: on by default, like the game's.)
local STARTS_ON = { castTarget = true, castShield = true, levelBox = true, auraNumbers = true }
local function Snapshot()
	local copy = {}
	for k, v in pairs(db) do
		if type(v) == "table" then
			local t = {}
			for a, b in pairs(v) do t[a] = b end
			copy[k] = t
		else
			copy[k] = v
		end
	end
	copy.layoutText = ns.Serialize and ns.Serialize(db.plateLayoutData) or nil
	return copy
end
local function LayoutText()
	local out = {}
	local all = db.plateLayoutData and db.plateLayoutData.all
	for key, part in pairs(all and all.parts or {}) do
		local fields = {}
		for field, value in pairs(part) do fields[#fields + 1] = field .. "=" .. tostring(value) end
		table.sort(fields)
		if #fields > 0 then out[#out + 1] = key .. "{" .. table.concat(fields, ",") .. "}" end
	end
	table.sort(out)
	return table.concat(out, " ")
end
local function Same(a, b)
	if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
	return a == b
end
-- A list: starts on the game's value; each unmeasured value picked reads back, writes its
-- lines, Undo puts every setting back; a value written by hand reads Custom; Reset: the game's.
local function CheckList(sw, prop, part)
	local first = sw.default or sw.choices[1][1]
	Check(ns.PlateQuickState(sw.id) == first, ("%s starts on %s (reads %s)"):format(sw.id, first, tostring(ns.PlateQuickState(sw.id))))
	Check(prop.key.get() == first, sw.id .. ": its list shows " .. first)
	for _, choice in ipairs(sw.choices) do
		local measured = false
		for _, line in ipairs(choice[3]) do if line.measured then measured = true end end
		if choice[1] ~= first and not measured then
			local beforeLayout = LayoutText()
			local before = {}
			for k, v in pairs(db) do if type(v) ~= "table" then before[k] = v end end
			local steps = #Studio.hist
			Studio.Set(f, prop, false, choice[1], part)
			Check(#Studio.hist == steps + 1, sw.id .. " " .. choice[1] .. ": one Undo step")
			Check(ns.PlateQuickState(sw.id) == choice[1], ("%s %s picked, reads %s"):format(sw.id, choice[1], tostring(ns.PlateQuickState(sw.id))))
			for _, line in ipairs(choice[3]) do
				if not line.when or line.when() then
					local now = type(line[1]) == "table" and line[1].get() or db[line[1]]
					Check(Same(now, line[2]), ("%s %s: %s is %s (wants %s)"):format(sw.id, choice[1],
						type(line[1]) == "table" and (line[1].part .. "." .. line[1].field) or line[1], tostring(now), tostring(line[2])))
				end
			end
			if sw.layout then Check(db.plateLayout == true, sw.id .. " " .. choice[1] .. ": Layout's switch on") end
			Studio.Undo()
			local undone = true
			for k, v in pairs(before) do if not Same(db[k], v) then undone = false print(("  %s after Undo: %s (was %s)"):format(k, tostring(db[k]), tostring(v))) end end
			Check(undone and LayoutText() == beforeLayout and ns.PlateQuickState(sw.id) == first, sw.id .. " " .. choice[1] .. ": Undo puts every setting back")
			-- Custom: the value's first line written by hand off by a little, then Reset.
			Studio.Set(f, prop, false, choice[1], part)
			local line = choice[3][1]
			local odd = type(line[2]) == "number" and line[2] + 0.05 or (type(line[2]) == "string" and "inleft" or nil)
			if odd ~= nil then
				ns.StyleKeyPut(line[1], odd)
				Check(ns.PlateQuickState(sw.id) == "custom", sw.id .. " " .. choice[1] .. ": a hand change reads Custom")
				Check(prop.tag(db, false) == ns.L["Custom"], sw.id .. ": the row's tag says Custom")
			end
			Studio.Reset("prop", f, false, part.id, prop)
			Check(ns.PlateQuickState(sw.id) == first, sw.id .. " " .. choice[1] .. ": Reset puts back the game's: " .. tostring(ns.PlateQuickState(sw.id)))
		end
	end
end
for _, sw in ipairs(SW) do
	local prop, part = RowOf(sw)
	if prop and sw.choices then
		if Studio.Shown(prop, db, false) then CheckList(sw, prop, part) end
	elseif prop and Studio.Shown(prop, db, false) then
		local field = prop.key
		local measured = false
		for _, line in ipairs(sw.on) do if line.measured then measured = true end end
		Check(ns.PlateQuickState(sw.id) == (STARTS_ON[sw.id] and "on" or "off"),
			("%s starts %s (reads %s)"):format(sw.id, STARTS_ON[sw.id] and "on" or "off", tostring(ns.PlateQuickState(sw.id))))
		local beforeKeys, beforeLayout = Snapshot(), LayoutText()
		-- On, as the switch's click: Studio.Set. (One already on, or measured with nothing to
		-- measure, makes no step: Undo then would undo the switch before's.)
		local steps = #Studio.hist
		Studio.Set(f, prop, false, true, part)
		local made = #Studio.hist > steps
		for _, line in ipairs(sw.on) do
			if not line.measured then
				local target, value = line[1], line[2]
				local now = type(target) == "table" and target.get() or db[target]
				if type(value) ~= "function" then
					Check(Same(now, value), ("%s on: %s is %s (wants %s)"):format(sw.id,
						type(target) == "table" and (target.part .. "." .. target.field) or target, tostring(now), tostring(value)))
				end
			end
		end
		if sw.layout then Check(db.plateLayout == true, sw.id .. " on: Layout's switch on") end
		if not measured then
			Check(ns.PlateQuickState(sw.id) == "on", sw.id .. " reads On after On: " .. tostring(ns.PlateQuickState(sw.id)))
			Check(field.get() == true, sw.id .. ": its switch shows On")
		end
		-- Undo: every setting exactly as before.
		Check(made or STARTS_ON[sw.id] or measured, sw.id .. ": On made one Undo step")
		if made then Studio.Undo() end
		local undone = true
		for k, v in pairs(beforeKeys) do
			if k ~= "layoutText" and type(v) ~= "table" and not Same(db[k], v) then
				undone = false
				print(("  %s after Undo: %s (was %s)"):format(k, tostring(db[k]), tostring(v)))
			end
		end
		Check(undone and LayoutText() == beforeLayout, sw.id .. ": Undo puts every setting back (" .. LayoutText() .. ")")
		Check(ns.PlateQuickState(sw.id) == (STARTS_ON[sw.id] and "on" or "off"), sw.id .. ": back as it started after Undo")
		if not measured then
			-- Off, from On.
			Studio.Set(f, prop, false, true, part)
			Studio.Set(f, prop, false, false, part)
			Check(ns.PlateQuickState(sw.id) == "off", sw.id .. " reads Off after Off: " .. tostring(ns.PlateQuickState(sw.id)))
			Check(field.get() == false, sw.id .. ": its switch shows Off")
			-- Custom: its first setting changed by hand to something neither On nor Off.
			local line = sw.on[1]
			local target = line[1]
			local odd = type(line[2]) == "boolean" and nil or (type(line[2]) == "number" and 0.85 or "inleft")
			if type(line[2]) == "string" and type(target) == "string" then odd = "show" end
			if odd ~= nil then
				ns.StyleKeyPut(target, odd)
				Check(ns.PlateQuickState(sw.id) == "custom", sw.id .. " reads Custom with " .. tostring(odd) .. ": "
					.. tostring(ns.PlateQuickState(sw.id)))
				Check(prop.tag(db, false) == ns.L["Custom"], sw.id .. ": the row's tag says Custom")
				Check(Studio.SourceOf(f, prop, false) == "yours", sw.id .. ": Custom marked as yours")
			end
			-- Reset: back how it starts.
			Studio.Reset("prop", f, false, part.id, prop)
			Check(ns.PlateQuickState(sw.id) == (STARTS_ON[sw.id] and "on" or "off"), sw.id .. ": Reset puts back how it starts: "
				.. tostring(ns.PlateQuickState(sw.id)))
			Check(prop.tag(db, false) == nil, sw.id .. ": no tag after Reset")
		end
		db.plateLayout = beforeKeys.plateLayout
	end
end

-- 4. Spell icon In bar (the user 2026-12-01: Icon in bar hid Spell in bar, and left a gap): its In
-- bar moves the health bar down with the cast bar and takes the spell name's own move back; the
-- Spell name list then reads In bar, doesn't offer Default, and its In bar writes no move.
-- (Measured: set here as the moves would be, as nothing is measured offline.)
do
	local SWBY = {}
	for _, sw in ipairs(SW) do SWBY[sw.id] = sw end
	local nameProp = RowOf(SWBY.spellName)
	local all = ns.PlateLayoutGet("all", true)
	local function HasWrite(writes, part, field, value)
		for _, w in ipairs(writes or {}) do
			if type(w[1]) == "table" and w[1].part == part and w[1].field == field and w[2] == value then return true end
		end
		return false
	end
	all.parts.castText = { y = 10 }
	Check(ns.PlateQuickState("spellName") == "inbar", "Spell name reads In bar with its move: " .. tostring(ns.PlateQuickState("spellName")))
	Check(HasWrite(ns.PlateQuickWrites("spellIcon", "inbar"), "castText", "y", nil), "Spell icon In bar takes the spell name's move back")
	local cast
	for _, choice in ipairs(SWBY.spellIcon.choices) do if choice[1] == "inbar" then cast = choice[3] end end
	local fields = {}
	for _, line in ipairs(cast or {}) do if type(line[1]) == "table" then fields[#fields + 1] = line[1].part .. "." .. line[1].field end end
	table.sort(fields)
	Check(table.concat(fields, ",") == "cast.y,castIcon.scale,health.y", "Spell icon In bar moves the icon, the cast bar and the health bar: "
		.. table.concat(fields, ","))
	all.parts.castText = nil
	all.parts.castIcon, all.parts.cast, all.parts.health = { scale = 0.55 }, { y = -7 }, { y = -7 }
	Check(ns.PlateQuickState("spellIcon") == "inbar", "Spell icon reads In bar with its moves: " .. tostring(ns.PlateQuickState("spellIcon")))
	Check(ns.PlateQuickState("spellName") == "inbar", "Spell name reads In bar with the icon in the bar: "
		.. tostring(ns.PlateQuickState("spellName")))
	local opts = nameProp and nameProp.options
	opts = type(opts) == "function" and opts() or opts or {}
	local ids = {}
	for _, o in ipairs(opts) do ids[#ids + 1] = o[1] end
	local want = ns.isRetail and "hidden" or "inbar,hidden"
	Check(table.concat(ids, ",") == want, "Spell name offers " .. want .. " with the icon in the bar: " .. table.concat(ids, ","))
	-- (In bar then measures again from where the name is (the bar's bottom already, 2026-12-02): nothing to
	-- measure here, so nothing written; the old move not put back.)
	local again = ns.PlateQuickWrites("spellName", "inbar")
	local touches = false
	for _, w in ipairs(again or {}) do if type(w[1]) == "table" and w[1].part == "castText" and w[1].field == "y" then touches = true end end
	Check(not touches, "Spell name In bar with the icon in the bar: no move with nothing measured")
	-- Spell icon away from In bar takes the name's drop back (the game's spot again).
	all.parts.castText = { y = -2 }
	Check(ns.PlateQuickState("spellName") == "inbar", "Spell name reads In bar with the icon in the bar and its drop: "
		.. tostring(ns.PlateQuickState("spellName")))
	Check(HasWrite(ns.PlateQuickWrites("spellIcon", "default"), "castText", "y", nil), "Spell icon Default takes the name's drop back")
	all.parts.castText = nil
	all.parts.castIcon, all.parts.cast, all.parts.health = nil, nil, nil
	Check(ns.PlateQuickState("spellName") == "default", "Spell name back to Default with the icon back: " .. tostring(ns.PlateQuickState("spellName")))
end

-- 4a. The spell name in the cast bar sits on its bottom (the user 2026-12-02, two shots: on its middle it
-- reached up over the health bar): letters shorter than the bar, their bottom on the bar's bottom; taller,
-- their top on the bar's top, hanging out below. ns.PlateQuickSpellDrop(bar, letters): down from the middle.
do
	local Drop = ns.PlateQuickSpellDrop
	Check(Drop ~= nil, "ns.PlateQuickSpellDrop is there")
	if Drop then
		Check(Drop(12, 8) == -2, "letters 8 in a bar of 12: down 2, their bottom on the bar's: " .. tostring(Drop(12, 8)))
		Check(Drop(10, 14) == -2, "letters 14 in a bar of 10: down 2, their top on the bar's: " .. tostring(Drop(10, 14)))
		Check(Drop(9, 9) == 0, "letters as tall as the bar: no move: " .. tostring(Drop(9, 9)))
		Check(Drop(7.4, 5) == -1.2, "to the tenth: " .. tostring(Drop(7.4, 5)))
	end
end

-- 4b. On retail the Spell icon and Spell name lists show, without In bar (Layout's, Forever only).
do
	for _, sw in ipairs(SW) do
		if sw.id == "spellIcon" or sw.id == "spellName" then
			local prop = RowOf(sw)
			local opts = prop and prop.options
			opts = type(opts) == "function" and opts() or opts or {}
			local ids = {}
			for _, o in ipairs(opts) do ids[#ids + 1] = o[1] end
			local want = ns.isRetail and "default,hidden" or "default,inbar,hidden"
			Check(table.concat(ids, ",") == want, sw.id .. " offers " .. want .. ": " .. table.concat(ids, ","))
		end
	end
end

-- 5. Width's and Height's choices name the health bar's pixels where the client lets them change
-- (ns.plateSizes), the game's bar on the preview's copy times each; else the plain names.
for _, id in ipairs({ "width", "height" }) do
	local prop
	for _, sw in ipairs(SW) do if sw.id == id then prop = RowOf(sw) end end
	local opts = prop and prop.options
	opts = type(opts) == "function" and opts() or opts or {}
	local texts = {}
	for _, o in ipairs(opts) do texts[#texts + 1] = tostring(o[2]) end
	local joined = table.concat(texts, ", ")
	if (ns.plateSizes or {})[id] and ns.plateQuickPage and ns.plateQuickPage.holder
		and ns.plateQuickPage.holder.gamePlate and ns.plateQuickPage.holder.gamePlate.gameCopy then
		Check(joined:find("^%d+%% %(%d+ px%)") and (joined:find("140%% %(%d+ px%)$") or joined:find("150%% %(%d+ px%)$")),
			id .. "'s choices with their pixels: " .. joined)
	else
		Check(not joined:find("px"), id .. "'s choices plain where there's no size to give: " .. joined)
	end
end

-- 6. Themes (the user 2026-12-03): the Themes tab first, its Theme list (The game's, Cinematic); a pick
-- writes each switch's choice as one Undo step and reads not edited; a setting changed after reads
-- "<name> (edited)", Reset theme shows and puts it back; the game's again puts every switch back.
-- (Measured choices need the game's plate: a theme of plain choices is added here to pick; Cinematic's
-- plain ones are checked, its measured ones in the game test.)
do
	local L = ns.L
	local THEMES = ns.PLATE_QUICK_THEMES
	local SWBY = {}
	for _, sw in ipairs(SW) do SWBY[sw.id] = sw end
	local themesPart, themeProp, resetProp
	for _, part in ipairs(f.parts) do
		if part.id == "themes" then
			themesPart = part
			for _, group in ipairs(part.groups) do
				for _, prop in ipairs(group.props) do
					if prop.kind == "drop" then themeProp = prop elseif prop.kind == "button" then resetProp = prop end
				end
			end
		end
	end
	Check(themeProp ~= nil and themeProp.noReset == true, "the Themes tab has its Theme list, left by Reset")
	Check(resetProp ~= nil, "the Themes tab has Reset theme")
	local names = {}
	for _, theme in ipairs(THEMES or {}) do names[#names + 1] = theme.key end
	Check(table.concat(names, ",") == "game,cinematic", "the themes: The game's, then Cinematic: " .. table.concat(names, ","))
	-- Every theme's values name a switch and one of its choices; every switch in the apply order once.
	for _, theme in ipairs(THEMES or {}) do
		for id, value in pairs(theme.values) do
			local sw = SWBY[id]
			Check(sw ~= nil, theme.key .. ": " .. id .. " is a switch")
			if sw and sw.choices then
				local found = false
				for _, choice in ipairs(sw.choices) do if choice[1] == value then found = true end end
				Check(found, ("%s: %s's %s is one of its choices"):format(theme.key, id, tostring(value)))
			elseif sw then
				Check(type(value) == "boolean", ("%s: %s is on or off"):format(theme.key, id))
			end
		end
	end
	if themeProp and resetProp and themesPart then
		local function Reads() return ns.PlateQuickThemeNow() end
		local key, edited = Reads()
		Check(key == "game" and not edited, ("starts on The game's, not edited: %s %s"):format(tostring(key), tostring(edited)))
		Check(themeProp.tag(db, false) == nil and not resetProp.shown(db, false), "no edited tag, no Reset theme to start")
		-- A plain theme to pick (removed after).
		local test = { key = "test", name = "Test", raw = { { "plateCastHeight", 1.2 } }, keep = { castHeight = true },
			values = { nameWidth = "p70", nameSize = "s90", castTimer = true, castShield = false, auraNumbers = false,
				buffs = "hidden", width = "p120" } }
		THEMES[#THEMES + 1] = test
		local beforeKeys, beforeLayout = Snapshot(), LayoutText()
		local steps = #Studio.hist
		Studio.Set(f, themeProp, false, "test", themesPart)
		Check(#Studio.hist == steps + 1, "a theme pick is one Undo step")
		Check(db.plateQuickTheme == "test", "the pick is saved: " .. tostring(db.plateQuickTheme))
		Check(Same(db.plateCastHeight, 1.2), "its raw setting written: " .. tostring(db.plateCastHeight))
		for id, value in pairs(test.values) do
			local sw = SWBY[id]
			local shown = not (sw.client and not sw.client()) and not ((sw.layout or sw.forever) and ns.isRetail)
			if shown then
				local want = sw.choices and value or (value and "on" or "off")
				Check(ns.PlateQuickState(id) == want, ("picked: %s reads %s (wants %s)"):format(id, tostring(ns.PlateQuickState(id)), want))
			end
		end
		key, edited = Reads()
		Check(key == "test" and not edited, ("reads Test, not edited: %s %s"):format(tostring(key), tostring(edited)))
		Check(themeProp.key.get() == "test", "its list shows Test")
		-- Edited: one setting changed by hand.
		ns.StyleKeyPut("plateCastTimer", false)
		key, edited = Reads()
		Check(key == "test" and edited, "a change after reads edited")
		Check(themeProp.tag(db, false) == L["%s (edited)"]:format("Test"), "its tag: " .. tostring(themeProp.tag(db, false)))
		Check(resetProp.shown(db, false) == true, "Reset theme shows while edited")
		resetProp.run()
		key, edited = Reads()
		Check(key == "test" and not edited and ns.PlateQuickState("castTimer") == "on", "Reset theme puts it back")
		-- Undo twice: before the pick, every setting as it was.
		Studio.Undo()
		Studio.Undo()
		local undone = true
		for k, v in pairs(beforeKeys) do
			if k ~= "layoutText" and type(v) ~= "table" and not Same(db[k], v) then
				undone = false
				print(("  %s after Undo: %s (was %s)"):format(k, tostring(db[k]), tostring(v)))
			end
		end
		for k, v in pairs(db) do
			if type(v) ~= "table" and beforeKeys[k] == nil and v ~= nil then
				undone = false
				print(("  %s after Undo: %s (was nil)"):format(k, tostring(v)))
			end
		end
		Check(undone and LayoutText() == beforeLayout, "Undo puts every setting back (" .. LayoutText() .. ")")
		key, edited = Reads()
		Check(key == "game" and not edited, ("back on The game's: %s %s"):format(tostring(key), tostring(edited)))
		-- The game's from a theme: every switch its default again.
		Studio.Set(f, themeProp, false, "test", themesPart)
		Studio.Set(f, themeProp, false, "game", themesPart)
		key, edited = Reads()
		Check(key == "game" and not edited and db.plateQuickTheme == "game", "The game's picked after Test: not edited")
		for id in pairs(test.values) do
			local sw = SWBY[id]
			local want = sw.choices and (sw.default or sw.choices[1][1]) or (STARTS_ON[id] and "on" or "off")
			Check(ns.PlateQuickState(id) == want, ("The game's: %s reads %s (wants %s)"):format(id, tostring(ns.PlateQuickState(id)), want))
		end
		-- Edited, then every switch back by hand to the game's: reads The game's, not edited.
		Studio.Set(f, themeProp, false, "test", themesPart)
		for _, w in ipairs(ns.PlateQuickThemeWrites("game")) do
			if w[1] ~= "plateQuickTheme" then ns.StyleKeyPut(w[1], w[2]) end
		end
		key, edited = Reads()
		Check(key == "game" and not edited, ("the game's settings with Test picked read The game's: %s %s"):format(tostring(key), tostring(edited)))
		table.remove(THEMES)
		db.plateQuickTheme = "game"
		-- Cinematic: its plain choices and its raw cast bar height (measured ones need the game's plate).
		Studio.Set(f, themeProp, false, "cinematic", themesPart)
		for id, want in pairs({ nameWidth = "p80", nameSize = "s80", castTarget = "on", castTimer = "off", castShield = "on",
			auraNumbers = "off", debuffSide = "center", crowd = "center", levelBox = "off" }) do
			local sw = SWBY[id]
			if not ((sw.layout or sw.forever) and ns.isRetail) then
				Check(ns.PlateQuickState(id) == want, ("Cinematic: %s reads %s (wants %s)"):format(id, tostring(ns.PlateQuickState(id)), want))
			end
		end
		Check(db.plateQuickTheme == "cinematic", "Cinematic saved as picked")
		Studio.Undo()
		Check(db.plateQuickTheme == "game", "Cinematic undone")
	end
end

-- 7. Class icon (the user 2026-12-04: "i want class icon in quick settings ... i also need to be able to see it
-- in previewer"): its choices are the Icons page's rows (ns.PlateIconWanted, Always); a pick turns the Quick
-- preview to a player with that icon (an NPC has none): Friends a friendly player, Enemies and Both an enemy
-- one, Hidden leaves it; Class icon side turns an NPC preview to a player too. Not in the themes.
do
	local SWBY = {}
	for _, sw in ipairs(SW) do SWBY[sw.id] = sw end
	local prop, part = RowOf(SWBY.classIcon)
	local sideProp, sidePart = RowOf(SWBY.classIconSide)
	local holder = ns.plateQuickPage and ns.plateQuickPage.holder
	local plate = holder and holder.gamePlate
	Check(prop ~= nil and part and part.id == "parts", "Class icon is on Parts")
	Check(sideProp ~= nil and sidePart and sidePart.id == "parts", "Class icon side is on Parts")
	db.handlePlates = true -- (the Nameplates page's switch, over the Icons page's: on by default, off in the stand-in)
	if prop then
		local function Wants() return ns.PlateIconWanted("ClassEnemy", false), ns.PlateIconWanted("ClassFriendly", false) end
		for _, case in ipairs({ { "both", true, true }, { "friends", false, true }, { "hidden", false, false }, { "enemies", true, false } }) do
			Studio.Set(f, prop, false, case[1], part)
			local e, fr = Wants()
			Check(e == case[2] and fr == case[3], ("Class icon %s: enemy icons %s, friendly %s"):format(case[1], tostring(e), tostring(fr)))
		end
		-- (A profile whose base has enemy icons off, as the user's, run q5441: Both read Friends, Hidden Enemies.)
		local was = ns.DEFAULTS.plateIconAlwaysClassEnemy
		ns.DEFAULTS.plateIconAlwaysClassEnemy = false
		for _, value in ipairs({ "both", "hidden", "friends", "enemies" }) do
			Studio.Set(f, prop, false, value, part)
			Check(ns.PlateQuickState("classIcon") == value, ("enemy icons off by default: %s picked, reads %s"):format(value,
				tostring(ns.PlateQuickState("classIcon"))))
		end
		ns.DEFAULTS.plateIconAlwaysClassEnemy = was
		db.handlePlateIcons = false
		Check(ns.PlateQuickState("classIcon") == "custom", "the Icons page off: Class icon reads Custom")
		Studio.Set(f, prop, false, "both", part)
		Check(db.handlePlateIcons == true, "a pick turns the Icons page on again")
		Studio.Set(f, prop, false, "enemies", part)
	end
	if prop and sideProp and plate and holder.PickSample then
		local function From(sample, set, value, settings)
			holder.PickSample(sample)
			Studio.Set(f, set, false, value, settings)
			return holder.sample
		end
		Check(From(1, prop, "friends", part) == 5, "Friends picked on Hostile: the preview a friendly player: " .. tostring(holder.sample))
		Check(From(1, prop, "hidden", part) == 1, "Hidden picked: the preview's unit left: " .. tostring(holder.sample))
		Check(From(1, prop, "enemies", part) == 4, "Enemies picked on Hostile: the preview an enemy player: " .. tostring(holder.sample))
		if Studio.Shown(sideProp, db, false) then
			Check(From(2, sideProp, "right", sidePart) == 4, "Class icon side Right on Neutral: the preview an enemy player: " .. tostring(holder.sample))
			Studio.Set(f, sideProp, false, "left", sidePart)
		end
		holder.PickSample(1)
	else
		print("(no preview plate on " .. client .. ": its turn to a player not checked here)")
	end
	for _, theme in ipairs(ns.PLATE_QUICK_THEMES) do
		Check(theme.values.classIcon == nil and theme.values.classIconSide == nil, theme.key .. ": leaves the class icon")
	end
end

-- 8. The game's own numbers in place of the preview (the user 2026-12-09: the welcome window's Cinematic
-- layout picks the Cinematic theme with no Quick tab built): Name in bar's debuffs and the spell name's
-- letters worked out from NamePlateSetupOptions and NamePlateConstants (Blizzard_NamePlateUnitFrame.lua),
-- each case by hand; without the numbers, the preview's measuring again.
do
	local db = ns.GetDB()
	local wasSO, wasC = rawget(_G, "NamePlateSetupOptions"), rawget(_G, "NamePlateConstants")
	local wasName, wasTall, wasText = db.othersMarkLookTextSize, db.plateStyleHeight, db.plateCastTextSize
	local function Set(so, consts)
		rawset(_G, "NamePlateSetupOptions", so)
		rawset(_G, "NamePlateConstants", consts)
	end
	local FOREVER = { SELECTED_BORDER_OFFSETS = { topLeftY = 2 } }
	local function Hang() return ns.PlateQuickGameDebuffsHang() end
	db.othersMarkLookTextSize, db.plateStyleHeight, db.plateCastTextSize = nil, nil, nil
	-- Forever at Large (Modern-type): bar 16.25, name 17.5. The border's top 3 + 2 over the bar's top
	-- (8.125 over its middle): 13.125; the name's half 8.75 under it: on the bar, 5 over.
	Set({ healthBarHeight = 16.25, healthBarFontHeight = 17.5, castBarFontHeight = 12.5 }, FOREVER)
	local to, over = Hang()
	Check(to == "healthBar" and over == 5, ("Forever Large: on the bar, 5 over (%s %s)"):format(tostring(to), tostring(over)))
	-- A name taller than the border's top (40, half 20 > 13.125): on the name, nothing over.
	Set({ healthBarHeight = 16.25, healthBarFontHeight = 40, castBarFontHeight = 12.5 }, FOREVER)
	to, over = Hang()
	Check(to == "name" and over == 0, ("a tall name: on the name (%s %s)"):format(tostring(to), tostring(over)))
	-- Name size 50% and Height 150%: the name 8.75 (half 4.4), the bar 24.4 (top 12.2, border 17.2): 5 over.
	Set({ healthBarHeight = 16.25, healthBarFontHeight = 17.5, castBarFontHeight = 12.5 }, FOREVER)
	db.othersMarkLookTextSize = 0.5
	if (ns.plateSizes or {}).height then db.plateStyleHeight = 1.5 end
	to, over = Hang()
	Check(to == "healthBar" and over == 5, ("Name size 50%%, Height 150%%: on the bar, 5 over (%s %s)"):format(tostring(to), tostring(over)))
	db.othersMarkLookTextSize, db.plateStyleHeight = nil, nil
	-- Classic: the border centered on the container, 40 tall (top 20 over its middle, the bar's middle 0.5
	-- up: 19.5 over it), the bar 10 (top 5): the name 10 (half 5) under it: on the bar, 17 over (the
	-- outline's 2 counted, shown or not, as the measuring does: 21.5 - 5 = 16.5, ceil 17).
	Set({ healthBarHeight = 10, healthBarFontHeight = 10, castBarFontHeight = 10, useClassicHealthBar = true,
		healthBarBorderHeight = 40, verticalScale = 1 }, FOREVER)
	to, over = Hang()
	Check(to == "healthBar" and over == 17, ("Classic: on the bar, 17 over (%s %s)"):format(tostring(to), tostring(over)))
	-- The spell name's letters: castBarFontHeight times Cast Bars' Size.
	Set({ healthBarHeight = 16.25, healthBarFontHeight = 17.5, castBarFontHeight = 12.5 }, FOREVER)
	db.plateCastTextSize = 0.8
	Check(math.abs((ns.PlateQuickGameLettersHeight() or 0) - 10) < 0.001,
		"the letters: 12.5 x 80% = 10 (" .. tostring(ns.PlateQuickGameLettersHeight()) .. ")")
	-- No numbers (a client without them): nil, the preview measures.
	Set(nil, nil)
	Check(ns.PlateQuickGameDebuffsHang() == nil and ns.PlateQuickGameLettersHeight() == nil,
		"no game numbers: nothing worked out, the preview's measuring used")
	Set(wasSO, wasC)
	db.othersMarkLookTextSize, db.plateStyleHeight, db.plateCastTextSize = wasName, wasTall, wasText
end

-- 3b. No Backdrop button on the Quick or Auras preview (the user 2026-12-16).
Check(ns.plateQuickPage and ns.plateQuickPage.preview and ns.plateQuickPage.preview.backButton == nil,
	"Quick: no Backdrop button on its preview")
Check(not (ns.plateQuickPage and ns.plateQuickPage.preview and ns.plateQuickPage.preview.popButton == nil),
	"Quick: its Pop out button kept")
if ns.plateAurasPage and ns.plateAurasPage.preview then
	Check(ns.plateAurasPage.preview.backButton == nil, "Auras: no Backdrop button on its preview")
end

-- 4. Quick has no switch of its own (2026-12-16, the user: "turning off quick turns off everything"):
-- it shared Default's. Flipping it does nothing; Default's still flips, Quick still reads on.
if ns.HasPageSwitch and ns.FlipPageSwitch and ns.PageSwitchOff then
	Check(not ns.HasPageSwitch("Nameplate Quick"), "Quick: no page switch of its own")
	Check(ns.HasPageSwitch("Nameplate Style"), "Default: still has its switch")
	local wasGeneral = db.styleGeneral
	db.styleGeneral, db.handlePlateStyle = true, true -- (Enable Style on, as nearly everyone's)
	local was = db.handlePlateStyle
	ns.FlipPageSwitch("Nameplate Quick")
	Check(db.handlePlateStyle == was, "Quick's right-click leaves Default's look as it was")
	Check(not ns.PageSwitchOff("Nameplate Quick"), "Quick never reads off")
	ns.FlipPageSwitch("Nameplate Style")
	Check(db.handlePlateStyle ~= was, "Default's own switch flips (" .. tostring(was) .. " to " .. tostring(db.handlePlateStyle) .. ")")
	Check(not ns.PageSwitchOff("Nameplate Quick"), "Default off: Quick not turned off by it")
	ns.FlipPageSwitch("Nameplate Style")
	Check(db.handlePlateStyle == was, "Default back as it was")
	db.styleGeneral = wasGeneral
end

print(("platequick %s: %d pass, %d fail"):format(client, passes, fails))
if fails > 0 then print(fails .. " FAILED") os.exit(1) end
print("ALL PASS")

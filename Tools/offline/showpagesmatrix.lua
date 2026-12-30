-- The Interface pages as built (UI/ShowKit.lua, ShowPages.lua, ShowPagesMore.lua, ShowHeads.lua, ShowMouse.lua), both clients:
--   python -I Tools/offline/run.py Tools/offline/showpagesmatrix.lua [forever|retail]
-- 1. Making a page, opening each of its lines and making all of it for a search write nothing.
-- 2. Each chip and switch clicked, and clicked back: no error, it reads as clicked, and once back every other control on its page
--    reads as before.
-- 3. An old page's name opens its line on the page it's on now.
-- 4. What only some clients or addons have: Nearby Dots, the party frames another addon draws.
-- 5. What a page answers for: Reset page and the profiles.
-- 6. A chip's look: on, off, a button, one that can't be picked, pointed at.
-- 7. Buff running out's Always and Never: a suggestion clicked, a name typed, one list at a time, taken off, Add closed.
-- 8. A nameplate kind's Parts: All (or the Parts line's count) and Custom, its parts only with Custom; picks kept, nothing else moved.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local db, fails, checks = ns.db, 0, 0
local function Check(ok, text)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 60 then print("FAIL " .. text) end
end
local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end
-- The settings that differ, by their paths.
local function Diff(a, b, path, out)
	out, path = out or {}, path or ""
	for k, v in pairs(a) do
		if type(v) == "table" and type(b[k]) == "table" then Diff(v, b[k], path .. tostring(k) .. "|", out)
		elseif v ~= b[k] then out[#out + 1] = path .. tostring(k) end
	end
	for k in pairs(b) do if a[k] == nil then out[#out + 1] = path .. tostring(k) end end
	return out
end
-- (The log, the page last open and the sections last open aren't settings.)
local NOT = { log = true, hubLastTab = true, lastOptionsPage = true, sectionState = true, sectionsOpen = true }
local function Settings()
	local out = {}
	for k, v in pairs(db) do if not NOT[k] then out[k] = Copy(v) end end
	return out
end
local function PutBack(was)
	for k in pairs(db) do if not NOT[k] and was[k] == nil then db[k] = nil end end
	for k, v in pairs(was) do db[k] = Copy(v) end
	ns.BumpSettings()
end
for _, switch in ipairs({ "handleFrames", "handleChat", "handleMinimap", "handleQuests", "handleBuffs", "handleTimers", "handleErrors",
	"handleInfoBars", "handleSwing", "personalResources", "handleGroupReveal", "mouseover", "handleTooltips", "cursorHide", "handlePlates",
	"handleNames", "handlePlateIcons", "handleGamepad", "minimapKeepOpen" }) do db[switch] = true end
ns.BumpSettings()

local MINE = { Gamepad = true, Nameplates = true, ["Mouseover groups"] = true, Tooltips = true, ["Cursor Hide"] = true }
local first = Settings()
for _, entry in ipairs(ns.lazySettingsPages) do
	if MINE[entry.name] or entry.name:find("^HUD:") then entry.Make("showpagesmatrix") end
end
local names = {}
for name, P in pairs(ns.showPages or {}) do
	names[#names + 1] = name
	for id in pairs(P.lineOf) do
		local ok, err = pcall(P.OpenLine, id)
		Check(ok, ("%s: %s opens: %s"):format(name, id, tostring(err)))
	end
	local ok, err = pcall(P.MakeAll)
	Check(ok, name .. " made whole: " .. tostring(err))
	P.Paint()
end
table.sort(names)
Check(#names >= 14, "the pages made: " .. #names)
local wrote = Diff(first, Settings())
Check(#wrote == 0, "opening wrote " .. table.concat(wrote, ", ", 1, math.min(8, #wrote)))

-- 7. Buff running out's two lists, by clicks alone (before 2: its clicks move the page's settings).
do
	local was, P, L, now = Settings(), ns.showPages["HUD:buffs"], ns.L, GetTime() + 100
	local GetTimeWas, ByIndex, InFight = GetTime, C_UnitAuras.GetAuraDataByIndex, UnitAffectingCombat
	UnitAffectingCombat = function() return false end
	local buffs = { { "Thorns", 600 }, { "Battle Shout", 120 }, { "Flash", 5 }, { "Aura", 0 } }
	GetTime = function() return now end
	local TextureWas, knows = C_Spell.GetSpellTexture, {} -- (by name: only a spell you know, as the game)
	C_Spell.GetSpellTexture = function(spell) return type(spell) == "string" and knows[spell:lower()] or nil end
	C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
		local b = filter == "HELPFUL" and buffs[i]
		return b and { auraInstanceID = i, name = b[1], spellId = 900 + i, icon = i, duration = b[2], expirationTime = b[2] > 0 and now + b[2] or 0 } or nil
	end
	db.buffEnding, db.buffEndingLongMinutes, db.buffEndingAlways, db.buffEndingNever = true, 10, "", ""
	ns.BumpSettings()
	if P.lineOf.buffending.list.open == P.lineOf.buffending then P.OpenLine("buffending") end -- (closed: it opens or closes)
	P.OpenLine("buffending")
	local lines = {}
	local function Find(frame, depth)
		if frame.settingKey and frame.chips and frame.suggested then lines[frame.settingKey] = frame end
		if frame.slider and frame.label == L["When under"] and not frame.slider.settingKey then lines.under = frame end
		if frame.switch and frame.label == L["When missing"] then lines.missing = frame end
		if frame.switch and frame.label == L["Only if castable"] then lines.mine = frame end
		if frame.switch and frame.switch.settingKey == "buffEndingInFights" then lines.fights = frame end
		if frame.chips and frame.label == L["Or"] then lines.any = frame end
		if frame.chips and frame.label == L["Icon"] then lines.icon = frame end
		if depth < 30 then for _, child in ipairs({ frame:GetChildren() }) do Find(child, depth + 1) end end
	end
	Find(P.content, 0)
	local always, never = lines.buffEndingAlways, lines.buffEndingNever
	Check(always and never, "Buff running out has its two lists")
	local function Words(line)
		local out = {}
		for _, chip in ipairs(line:IsShown() and line.chips or {}) do
			if chip:IsShown() then out[#out + 1] = type(chip.how.text) == "function" and chip.how.text() or chip.how.text end
		end
		return table.concat(out, "|")
	end
	local function Click(line, words)
		for _, chip in ipairs(line.chips) do
			if chip:IsShown() and (type(chip.how.text) == "function" and chip.how.text() or chip.how.text) == words then
				chip:GetScript("OnClick")(chip)
				P.Paint()
				return
			end
		end
		Check(false, "Buff running out: no chip " .. words .. " in " .. Words(line))
	end
	local function Is(got, want, what) Check(got == want, ("Buff running out, %s: got '%s', want '%s'"):format(what, tostring(got), want)) end
	-- In fights: WoW Forever only; its click takes the picture to a fight, which shows it there only when on.
	Check((lines.fights ~= nil) == (ns.isForever or false), "Buff running out: In fights on WoW Forever only")
	if lines.fights then
		local row, before = P.rowOf.buffs, db.buffEndingInFights
		local rules = db.frameRules.buffs
		db.frameRules.buffs = "never"
		ns.BumpSettings()
		local stand
		for _, f in ipairs(P.pic.stage.frames) do if f.id == "buffs" then stand = f end end
		Check(before == false, "Buff running out: In fights off to start")
		local sw = lines.fights.switch
		sw:GetScript("OnClick")(sw)
		P.Paint() P.pic.Paint()
		Check(db.buffEndingInFights == true and P.moment == "combat" and P.facts.combat, "Buff running out: In fights on, the picture in a fight")
		Check(row and stand and stand.up == true, "Buff running out: the picture shows it in a fight")
		sw:GetScript("OnClick")(sw)
		P.Paint() P.pic.Paint()
		Check(db.buffEndingInFights == false and stand.up == false, "Buff running out: In fights off, the picture's empty")
		P.SetMoment("event")
		P.Paint() P.pic.Paint()
		Check(stand.up == true, "Buff running out: its own button still shows it")
		db.frameRules.buffs = rules
		ns.BumpSettings()
	end
	if always and never then
		P.Paint()
		Is(table.concat(ns.BuffEndingSuggest(true), "|"), "Thorns|Battle Shout", "your buffs are read")
		local more, less = "+ " .. L["Add"], "- " .. L["Add"]
		Is(Words(always), more, "Always starts closed")
		Click(always, more)
		Is(Words(always.suggested), "+ Thorns|+ Battle Shout", "Always suggests the short one and the long one")
		Is(Words(never), more, "Never starts closed")
		Is(Words(never.suggested), "", "closed: nothing suggested")
		Click(always.suggested, "+ Battle Shout")
		Is(db.buffEndingAlways, "Battle Shout", "a suggestion clicked")
		Is(Words(always), "Battle Shout|" .. more, "its chip, and closed to adding")
		-- The buff's own two lines: open once it's added, a click on its name closes and opens them.
		local slide, miss = lines.under, lines.missing
		Check(slide and miss, "Buff running out: a buff's own two lines are there")
		local function Lines(shown, what) Check(slide:IsShown() == shown and miss:IsShown() == shown, "Buff running out, own lines: " .. what) end
		local function Kept() local own = db.buffEndingOwn["battle shout"] return own and tostring(own.under) .. " " .. tostring(own.missing) or "none" end
		Lines(true, "open for the one just added")
		Is(Kept(), "none", "nothing kept to start")
		slide.slider:GetScript("OnValueChanged")(slide.slider, 4)
		P.Paint()
		Is(Kept(), "15 nil", "its own time")
		Check(Words(always):find("Battle Shout  |cffd9c36a", 1, true) == 1, "Buff running out: the time on its chip")
		miss.switch:GetScript("OnClick")(miss.switch)
		P.Paint()
		Is(Kept(), "15 true", "When missing on")
		Check(ns.DEFAULTS.buffEndingOwn["battle shout"] == nil, "Buff running out: the defaults left alone")
		local chip = always.chips[1]
		chip:GetScript("OnClick")(chip)
		P.Paint()
		Lines(false, "a click on its name closes them")
		Is(db.buffEndingAlways, "Battle Shout", "and leaves it on the list")
		chip:GetScript("OnClick")(chip)
		P.Paint()
		Lines(true, "and opens them again")
		slide.slider:GetScript("OnValueChanged")(slide.slider, 1)
		miss.switch:GetScript("OnClick")(miss.switch)
		P.Paint()
		Is(Kept(), "none", "back at Default and off: nothing kept")
		miss.switch:GetScript("OnClick")(miss.switch)
		P.Paint()
		Click(never, more)
		Is(Words(never.suggested), "+ Thorns", "Never opened: suggests the long one")
		Lines(false, "closed by a + Add")
		never.box:SetText(" battle shout ")
		never.add:GetScript("OnClick")(never.add)
		P.Paint()
		Is(db.buffEndingNever, "battle shout", "typed on Never")
		Is(db.buffEndingAlways, "", "so off Always")
		Is(Kept(), "none", "and its own settings gone")
		Click(never, "battle shout")
		Is(db.buffEndingNever, "", "taken off again")
		Click(never, less)
		Is(Words(never), more, "Never closed again")
		Click(always, more)
		Click(always.suggested, "+ Thorns")
		miss.switch:GetScript("OnClick")(miss.switch)
		P.Paint()
		always.chips[1].cut:GetScript("OnClick")(always.chips[1].cut)
		P.Paint()
		Is(db.buffEndingAlways, "", "its x takes it off")
		Check(next(db.buffEndingOwn) == nil, "Buff running out: and its own settings with it")
		Lines(false, "none open")
		-- A group, by clicks: Battle Shout with Thorns and one typed; its icon; each buff in one place.
		local any, icon = lines.any, lines.icon
		local function Own() return db.buffEndingOwn["battle shout"] or {} end
		Click(always, more)
		Click(always.suggested, "+ Battle Shout")
		Is(Words(any), more, "Or starts empty and closed")
		Check(not icon:IsShown(), "Buff running out: no Icon line for one alone")
		Click(never, more)
		Click(never.suggested, "+ Thorns")
		Is(db.buffEndingNever, "Thorns", "Thorns on Never")
		always.chips[1]:GetScript("OnClick")(always.chips[1])
		P.Paint()
		Click(any, more)
		Is(Words(never), "Thorns|" .. more, "one box open at a time")
		any.box:SetText("thorns")
		any.add:GetScript("OnClick")(any.add)
		P.Paint()
		Is(table.concat(Own().any or {}, ","), "thorns", "typed into the group")
		Is(db.buffEndingNever, "", "so off Never")
		Check(Words(always):find("Battle Shout  |cff9a9a9e+1|r", 1, true) == 1, "Buff running out: +1 on its chip")
		Check(icon:IsShown() and icon.chips[1].how.picked(), "Buff running out: two pictures: an Icon line, at Last used")
		icon.chips[3]:GetScript("OnClick")(icon.chips[3])
		P.Paint()
		Check(Own().show == "thorns" and Own().missing == true, "Buff running out: Thorns' picture picked, When missing on with it")
		icon.chips[1]:GetScript("OnClick")(icon.chips[1])
		P.Paint()
		Check(Own().show == nil, "Buff running out: back at Last used")
		Click(always, more)
		always.box:SetText("Thorns")
		always.add:GetScript("OnClick")(always.add)
		P.Paint()
		Is(db.buffEndingAlways, "Battle Shout, Thorns", "typed on Always: a chip of its own")
		Check(Own().any == nil, "Buff running out: and out of the group")
		Click(any, more)
		Is(Words(any.suggested), "", "one with a chip of its own isn't suggested for a group")
		-- Only if you can cast it: off for one added by a character who can't, on by one who can.
		local mine = lines.mine
		Check(mine ~= nil, "Buff running out: its switch is there")
		local function Thorns() return db.buffEndingOwn.thorns or {} end
		local function Flip(line)
			line.switch:GetScript("OnClick")(line.switch)
			P.Paint() P.pic.Paint()
		end
		db.buffEndingAlways, db.buffEndingOwn = "", {}
		ns.BumpSettings()
		P.Paint()
		Click(always, more)
		Click(always.suggested, "+ Thorns")
		Check(mine:IsShown() and Thorns().mine == nil, "Buff running out: added by one who can't cast it: off")
		Flip(miss)
		Is(table.concat((select(4, ns.BuffEndingOpen())), ","), "thorns", "missing, in the picture")
		Flip(mine)
		Check(Thorns().mine == true, "Buff running out: a click turns it on")
		Is(Words(always), "|cff85858aThorns|r|" .. more, "its name gray where you can't")
		Check(#select(4, ns.BuffEndingOpen()) == 0 and select(5, ns.BuffEndingOpen()) == true, "Buff running out: and out of the picture")
		knows.thorns = 5
		ns.BumpSettings() -- (another character: the page made anew)
		P.Paint()
		Is(Words(always), "Thorns|" .. more, "its name plain where you can")
		Check(select(5, ns.BuffEndingOpen()) == false, "Buff running out: and in the picture")
		Flip(miss)
		Check(Thorns().mine == true, "Buff running out: kept with nothing else set")
		always.chips[1].cut:GetScript("OnClick")(always.chips[1].cut)
		P.Paint()
		Click(always, more)
		Click(always.suggested, "+ Thorns")
		Check(Thorns().mine == true and not Thorns().missing, "Buff running out: added by one who can cast it: on")
		Flip(mine)
		Check(db.buffEndingOwn.thorns == nil, "Buff running out: off again, nothing kept")
	end
	C_Spell.GetSpellTexture = TextureWas
	GetTime,C_UnitAuras.GetAuraDataByIndex, UnitAffectingCombat = GetTimeWas, ByIndex, InFight
	PutBack(was)
	P.Paint()
end

-- 2. What a click can go to: every chip and switch of a page, with what it reads.
local function Controls(P)
	local list, seen = {}, {}
	local function Walk(frame, depth)
		if seen[frame] or depth > 30 then return end
		seen[frame] = true
		local how = rawget(frame, "how")
		if type(how) == "table" and how.click and how.on and not how.x then
			list[#list + 1] = { name = how.key or how.rowId or tostring(type(how.text) == "function" and how.text() or how.text), how = how, frame = frame }
		end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
	end
	Walk(P.content, 0)
	return list
end
local function Reads(list)
	local out = {}
	for i, each in ipairs(list) do out[i] = each.how.on() and true or false end
	return out
end
local clicked = 0
for _, name in ipairs(names) do
	local P = ns.showPages[name]
	local was = Settings()
	local list = Controls(P)
	for i, each in ipairs(list) do
		local dim = each.how.dim and each.how.dim()
		local here = not each.how.need or each.how.need()
		if here and not dim then
			clicked = clicked + 1
			local before = Reads(list)
			local ok, err = pcall(each.how.click, not before[i], each.frame)
			Check(ok, ("%s: %s clicked: %s"):format(name, each.name, tostring(err)))
			-- (A chip's own row: a click on one that's When picks it; one with nothing to go on stays as it is.)
			if ok and each.how.key and not each.how.rowId then
				local now = each.how.on() and true or false
				Check(now ~= before[i], ("%s: %s clicked reads %s"):format(name, each.name, tostring(now)))
				ok, err = pcall(each.how.click, before[i], each.frame)
				Check(ok, ("%s: %s clicked back: %s"):format(name, each.name, tostring(err)))
				local after = Reads(list)
				for j in ipairs(list) do
					Check(after[j] == before[j], ("%s: %s clicked and back moved %s"):format(name, each.name, list[j].name))
				end
			end
			PutBack(was)
		end
	end
end
Check(clicked > 150, "chips clicked: " .. clicked)

-- 8. All / Custom. (After 2, which clicks every chip. A kind's bar: its setting's control.)
do
	local P, L, was = ns.showPages.Nameplates, ns.L, Settings()
	local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
	for _, kind in ipairs(ns.PLATE_OWN_PART_KINDS) do
		local key = "plateOwnParts" .. kind
		local bar = P.controls[key]
		local all, custom = bar and bar.buttons and bar.buttons[1], bar and bar.buttons and bar.buttons[2]
		Check(all and custom and #bar.buttons == 2, kind .. ": two picks")
		if all and custom then
			local shared, own = "plateAlwaysPartBuffs", "plateAlwaysPart" .. kind .. "Buffs"
			local chip = P.controls["row:plate:Part" .. kind .. "Buffs"]
			local line = P.lineOf["plate:" .. kind] or nil
			for _, each in pairs(P.lineOf) do
				if each.rows and each.rows.plates and each.rows.plates.key == "plate:" .. kind then line = each end
			end
			Check(line ~= nil and chip ~= nil, kind .. ": its line and its Buffs chip")
			if P.OpenNow() ~= line then P.OpenSide(line, "plates") end
			local function Look() bar:Refresh() P.kit.Refresh() P.Layout() end
			local function Shows() return chip:GetParent():IsShown() and true or false end
			Look()
			Check(not db[key] and not Shows() and all.words:GetText() == L["All"], kind .. ": All to start with, no parts under it: " .. tostring(all.words:GetText()))
			Check(chip.searchEdges and chip.searchEdges.top == bar, kind .. ": a part looked for glows the picks")
			db[shared] = false
			ns.BumpSettings()
			Look()
			local count = #ns.PLATE_PARTS - (ns.isRetail and 1 or 0)
			Check(all.words:GetText() == ("%d / %d"):format(count - 1, count), kind .. ": one off in Parts is said: " .. tostring(all.words:GetText()))
			Click(custom)
			Look()
			Check(db[key] == true and Shows() and db[own] == false, kind .. ": Custom has the parts, as they were")
			Check(chip.searchEdges.top == chip, kind .. ": a part looked for glows itself")
			Click(chip)
			Check(db[own] == true and db[shared] == false, kind .. ": a part clicked is this kind's alone")
			Click(P.controls["row:plate:Part" .. kind .. "Name"])
			local before = Settings()
			Click(custom)
			local moved = Diff(before, Settings())
			Check(#moved == 0, kind .. ": Custom clicked again wrote " .. table.concat(moved, ", "))
			Click(all)
			Look()
			Check(db[key] == false and not Shows() and db["plateAlwaysPart" .. kind .. "Name"] == false, kind .. ": All puts them away, your picks kept")
			Click(custom)
			Check(db[key] == true and db["plateAlwaysPart" .. kind .. "Name"] == false and db[own] == true, kind .. ": and has them back")
		end
		PutBack(was)
	end
end

-- 3. The old pages' names.
for _, name in ipairs({ "Personal Resources", "PRD Keep Up", "Group Reveal", "HUD:raid", "Minimap", "Quest tracker", "Quest QoL", "Chat",
	"Timers", "Buffs/debuffs", "Info bars", "Error Messages", "Swing timer", "Plate Icons" }) do
	local page = ns.ShowPageOfOld(name)
	Check(page ~= nil, name .. " leads somewhere")
	if ns.showPages[page] then
		local ok, err = pcall(ns.ShowOldPage, name)
		Check(ok and ns.showPages[page].OpenNow() ~= nil, ("%s opens a line of %s: %s"):format(name, page, tostring(err)))
	end
end

-- 4. Only where they are.
local byCursor = not ns.CanSweepMinimap() and ns.CanRevealQuestsOnly() and ns.CanCursorSweepMinimap and ns.CanCursorSweepMinimap() and true or false
Check((ns.showPages["HUD:minimap"].lineOf.dots ~= nil) == byCursor, "Nearby Dots where, and only where, the cursor sweep finds dots")
if client == "retail" then Check(not byCursor and not ns.showPages["Gamepad"], "retail: no Nearby Dots, no Gamepad Frames") end
-- (Service NPCs' kinds: a tick is its own setting, no other.)
for _, prefix in ipairs({ "nameService", "plateService" }) do
	for _, kind in ipairs({ "Vendor", "Repair", "Bank", "Trainer", "ClassOnly", "Profession", "Flight", "Inn", "Stable", "Other" }) do
		local key = prefix .. kind
		local chip = ns.showPages.Nameplates.controls[key]
		Check(chip ~= nil, key .. " has a chip")
		if chip then
			local was = Settings()
			chip.how.click(not db[key])
			local moved = Diff(was, Settings())
			for _, path in ipairs(moved) do Check(path == key or path:find("^rowWas") ~= nil, key .. " clicked wrote " .. path) end
			PutBack(was)
		end
	end
end
-- (Nameplates' Render distance: the game's own setting, yours back by the page's own Reset page, another page's leaving it.)
do
	local W, get, set = ns.PlateWithin, GetCVar, SetCVar
	local own = { [W.RENDER.NPCs] = "60", [W.RENDER.Players] = "55" }
	GetCVar = function(name) if own[name] then return own[name] end return get(name) end -- luacheck: ignore 121
	SetCVar = function(name, value, ...) if own[name] then own[name] = tostring(value) else return set(name, value, ...) end end -- luacheck: ignore 121
	local was, Reset = Settings(), StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept
	W.SetRender(W.RENDER.NPCs, 40)
	W.SetRender(W.RENDER.Players, 90)
	Reset(nil, ns.showPages["HUD:minimap"].content)
	Check(own[W.RENDER.NPCs] == "40" and own[W.RENDER.Players] == "90", "another page's Reset page leaves the render distances")
	Reset(nil, ns.showPages.Nameplates.content)
	Check(own[W.RENDER.NPCs] == "60" and own[W.RENDER.Players] == "55", "Nameplates' Reset page puts your render distances back")
	PutBack(was)
	GetCVar, SetCVar = get, set -- luacheck: ignore 121
end
-- 5. What a page answers for (Reset page, the profiles' modules): a line's old switch, the minimap's parts even where the game
--    hasn't them up yet, the tooltips' old list. (Missing till the commit's own check found it, 2026-12-26.)
local owned = ns.PageSettings()
local map, tips = owned["HUD:minimap"], owned["Tooltips"]
Check(map and map.keys.handleMinimap ~= nil, "Minimap answers for handleMinimap")
for _, part in ipairs({ "minimapzone", "minimapheader", "minimaptracking", "minimapcalendar", "minimapclock", "minimapdial", "minimapaddons",
	"minimapcompartment", "minimapcoords", "minimapmail" }) do
	for _, list in ipairs({ "cineShow", "combatShow", "instanceShow", "frameRules" }) do
		Check(map and map.rows[list] and map.rows[list][part] ~= nil, ("Minimap answers for %s.%s"):format(list, part))
	end
end
Check(tips and tips.rows.calmShow and tips.rows.calmShow["tooltip:All"] ~= nil, "Tooltips answers for calmShow.tooltip:All")
-- 6. A chip's look (ns.PaintSoftChip, 2026-12-26): on, off, a button, one that can't be picked, pointed at; never gold.
do
	local chip = CreateFrame("Button", nil, UIParent)
	chip.words = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	local fill, edge, words, drawn, box = nil, nil, nil, 0, ns.CardBox
	ns.CardBox = function(_, f, e) fill, edge, drawn = f[4] or 1, e[4] or 1, drawn + 1 end
	chip.words.SetTextColor = function(_, r, g, b)
		words = r
		Check(math.abs(r - g) < 0.01 and math.abs(r - b) < 0.05, ("a chip's words are gray: %.2f %.2f %.2f"):format(r, g, b))
	end
	ns.SoftChipHover(chip)
	ns.PaintSoftChip(chip, true, 11)
	local on = words
	Check(fill == 1 and edge == 0, "on: a shape, no edge")
	ns.PaintSoftChip(chip, true, 11)
	Check(drawn == 1, "the same look isn't drawn twice")
	ns.PaintSoftChip(chip, false, 11)
	Check(fill == 0 and edge == 0 and words < on, "off: its words alone, dimmer")
	local off = words
	chip:GetScript("OnEnter")(chip)
	Check(edge == 1 and words > off, "pointed at: an edge")
	chip:GetScript("OnLeave")(chip)
	Check(edge == 0 and words == off, "and gone again")
	ns.PaintSoftChip(chip, false, 11, nil, true)
	chip:GetScript("OnEnter")(chip)
	Check(edge == 0 and words == off, "one that can't be picked doesn't light up")
	chip:GetScript("OnLeave")(chip)
	ns.PaintSoftChip(chip, false, 11, true)
	Check(fill == 1 and edge == 1, "a button keeps its shape")
	ns.PaintSoftChip(chip, true, 11, nil, nil, true)
	Check(edge == 1, "the one opened under the chips: an edge")
	ns.CardBox = box
	-- (On a page: each chip as faint as what it is. The stand-in's GetAlpha is always 1: what's set is kept here.
	-- Twice: as they are, then with none that can be picked.)
	local seen, dims = 0, 0
	for _, name in ipairs(names) do
		local P, faint, was = ns.showPages[name], {}, {}
		for _, each in pairs(P.controls) do
			if type(each) == "table" and each.how and each.words then
				each.SetAlpha = function(self, a) faint[self] = a end
			end
		end
		local function Look()
			for id in pairs(P.lineOf) do P.OpenLine(id) end
			for each, a in pairs(faint) do
				local want = each.dimmed and ns.CHIP_DIM or each.pale and 0.55 or 1
				Check(math.abs(a - want) < 0.001, name .. ": how faint " .. tostring(each.words:GetText()) .. " is: " .. a)
				seen = seen + 1
				if each.dimmed then dims = dims + 1 end
			end
		end
		Look()
		for each in pairs(faint) do
			was[each.how] = each.how.dim or false
			each.how.dim = function() return "not now" end
		end
		Look()
		for how, dim in pairs(was) do how.dim = dim or nil end
	end
	Check(seen > 100 and dims > 50, ("chips drawn on the pages: %d, not to be picked: %d"):format(seen, dims))
end

print(("%s: %d pages, %d chips, %d checks, %d fail"):format(client, #names, clicked, checks, fails))
print(fails == 0 and "ALL PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)

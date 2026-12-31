-- The Interface pages as built (UI/ShowKit.lua, ShowPages.lua, ShowPagesMore.lua, ShowHeads.lua, ShowMouse.lua), both clients:
--   python -I Tools/offline/run.py Tools/offline/showpagesmatrix.lua [forever|retail]
-- 1. Making a page, opening each of its lines and making all of it for a search write nothing.
-- 2. Each chip and switch clicked, and clicked back: no error, it reads as clicked, and once back every other control on its page
--    reads as before.
-- 3. An old page's name opens its line on the page it's on now.
-- 4. What only some clients or addons have: Nearby Dots, the party frames another addon draws.
-- 5. What a page answers for: Reset page and the profiles.
-- 6. A chip's look: on, off, a button, one that can't be picked, pointed at.
-- 7. Buff running out's one list: a suggestion clicked, a name typed, a row opened, switched off (Never) and on, removed, a group.
-- 8. A nameplate kind's Parts: All (or the Parts line's count) and Custom, its parts only with Custom; picks kept, nothing else moved.
-- 9. Hover Groups: a frame's chip has its own x, which takes it out.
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

-- 7. Buff running out's list, by clicks alone (before 2: its clicks move the page's settings).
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
		if frame.rows and frame.held then lines.list = frame end
		if frame.slider and frame.label == L["When under"] and not frame.slider.settingKey then lines.under = frame end
		if frame.switch and frame.label == L["When missing"] then lines.missing = frame end
		if frame.switch and frame.label == L["Only if castable"] then lines[frame.switch.settingKey == "buffEndingCastable" and "long" or "mine"] = frame end
		if frame.switch and frame.switch.settingKey == "buffEndingInFights" then lines.fights = frame end
		if frame.chips and frame.label == L["Any one of"] then lines.any = frame end
		if frame.chips and frame.label == L["Gray icon"] then lines.icon = frame end
		if frame.link and lines.list and frame:GetParent() == lines.list.held.frame then lines.remove = frame end
		if depth < 30 then for _, child in ipairs({ frame:GetChildren() }) do Find(child, depth + 1) end end
	end
	Find(P.content, 0)
	local yours = lines.list
	Check(yours and lines.long and lines.remove, "Buff running out has its one list, the long ones' switch and Remove")
	local function Words(line)
		local out = {}
		for _, chip in ipairs(line:IsShown() and line.chips or {}) do
			if chip:IsShown() then
				out[#out + 1] = (type(chip.how.text) == "function" and chip.how.text() or chip.how.text) .. (chip.how.x and " x" or "")
			end
		end
		return table.concat(out, "|")
	end
	-- (On screen: it and all it's in, up to the page.)
	local function Seen(frame)
		while frame and frame ~= P.content do
			if not frame:IsShown() then return false end
			frame = frame:GetParent()
		end
		return true
	end
	local function Press(button)
		button:GetScript("OnClick")(button)
		P.Paint() P.pic.Paint()
	end
	local function Click(line, words)
		for _, chip in ipairs(line.chips) do
			if chip:IsShown() and (type(chip.how.text) == "function" and chip.how.text() or chip.how.text) == words then return Press(chip) end
		end
		Check(false, "Buff running out: no chip " .. words .. " in " .. Words(line))
	end
	-- Each row as it's drawn: "Thorns +1 [15 sec] on open", from its own texts and switch.
	local function Rows()
		local out = {}
		for _, row in ipairs(yours.rows) do
			if row:IsShown() then
				local more, says = row.more:GetText() or "", row.says:GetText() or ""
				out[#out + 1] = row.name:GetText() .. (more ~= "" and " " .. more or "") .. (says ~= "" and " [" .. says .. "]" or "")
					.. (row.switch.On() and "" or " off") .. (row.item.open and " open" or "")
			end
		end
		return table.concat(out, "|")
	end
	local function Row(name)
		for _, row in ipairs(yours.rows) do if row:IsShown() and row.name:GetText() == name then return row end end
		Check(false, "Buff running out: no row " .. name .. " in " .. Rows())
		return yours.rows[1]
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
	if yours then
		P.Paint()
		local slide, miss, mine, any, icon, long = lines.under, lines.missing, lines.mine, lines.any, lines.icon, lines.long
		local function Own(name) return db.buffEndingOwn[name] or {} end
		local function Kept(name) local own = db.buffEndingOwn[name] return own and tostring(own.under) .. " " .. tostring(own.missing) or "none" end
		local function Slide(to)
			slide.slider:GetScript("OnValueChanged")(slide.slider, to)
			P.Paint()
		end
		local function Adder() return yours.adder.how.text() end
		local function Type(line, words)
			line.box:SetText(words)
			Press(line.add)
		end
		local more, less = "+ " .. L["Add"], "- " .. L["Add"]
		local dot, missing = ns.DOT, L["When missing"]
		-- The long ones: only if castable, there while any counts by its length.
		Check(db.buffEndingCastable == false and long:IsShown(), "Buff running out: Only if castable, off to start")
		Press(long.switch)
		Check(db.buffEndingCastable == true, "Buff running out: a click turns it on")
		Press(long.switch)
		db.buffEndingLongMinutes = ns.BUFF_ENDING_ONLY_LIST
		P.kit.Refresh() P.Layout()
		Check(db.buffEndingCastable == false and not long:IsShown(), "Buff running out: no long ones, no switch for them")
		db.buffEndingLongMinutes = 10
		P.kit.Refresh() P.Layout()
		-- Added, opened, its own settings.
		Is(table.concat(ns.BuffEndingSuggest(), "|"), "Thorns|Battle Shout", "your buffs are read")
		Is(Rows(), "", "no buffs to start")
		Is(Adder(), more, "closed to adding")
		Check(not yours.suggested:IsShown() and not Seen(yours.box), "Buff running out: closed, nothing suggested")
		Press(yours.adder)
		Is(Words(yours.suggested), "+ Thorns|+ Battle Shout", "suggests the short one and the long one")
		Is(Adder(), less, "open to adding")
		Click(yours.suggested, "+ Battle Shout")
		Is(db.buffEndingAlways, "Battle Shout", "a suggestion clicked")
		Is(Rows(), "Battle Shout open", "its row, opened")
		Is(Adder(), more, "and closed to adding")
		Check(Seen(slide) and Seen(miss) and slide:GetParent() == yours.held.frame, "Buff running out: its settings in its row")
		Is(Kept("battle shout"), "none", "nothing kept to start")
		Slide(4)
		Is(Kept("battle shout"), "15 nil", "its own time")
		Is(Rows(), "Battle Shout [15 sec] open", "said on its row")
		Press(miss.switch)
		Is(Rows(), "Battle Shout [15 sec" .. dot .. missing .. "] open", "When missing too")
		Check(ns.DEFAULTS.buffEndingOwn["battle shout"] == nil, "Buff running out: the defaults left alone")
		Press(Row("Battle Shout").top)
		Is(Rows(), "Battle Shout [15 sec" .. dot .. missing .. "]", "a click closes it")
		Check(not Seen(slide), "Buff running out: closed, its settings away")
		-- Its switch: Never, and back with all it had.
		Press(Row("Battle Shout").top)
		Press(Row("Battle Shout").switch)
		Is(db.buffEndingAlways .. "/" .. db.buffEndingNever, "/Battle Shout", "switched off: Never")
		Is(Rows(), "Battle Shout [" .. L["Never"] .. "] off", "and closed")
		Is(Kept("battle shout"), "15 true", "what it had kept")
		Press(Row("Battle Shout").top)
		Is(Rows(), "Battle Shout [" .. L["Never"] .. "] off", "nothing to open while off")
		Press(yours.adder)
		Is(Words(yours.suggested), "+ Thorns", "one switched off isn't suggested")
		Type(yours, " thorns ")
		Is(Rows(), "Battle Shout [" .. L["Never"] .. "] off|thorns open", "one typed, by name")
		Press(Row("Battle Shout").switch)
		Is(db.buffEndingNever, "", "switched on again")
		Is(Rows(), "Battle Shout [15 sec" .. dot .. missing .. "]|thorns open", "in the same place, with all it had")
		Press(lines.remove.link)
		Is(db.buffEndingAlways, "Battle Shout", "Remove takes the open one off")
		-- Typed while it's off: on, one row.
		Press(Row("Battle Shout").switch)
		Press(yours.adder)
		Type(yours, "battle shout")
		Is(db.buffEndingAlways .. "/" .. db.buffEndingNever, "battle shout/", "typed while off: on, once")
		Is(Kept("battle shout"), "15 true", "what it had still there")
		-- As saved before this page: both lists, by name and ID, a buff on both. Nothing written by looking.
		local AsText = function() return db.buffEndingAlways .. "/" .. db.buffEndingNever end
		db.buffEndingAlways, db.buffEndingNever = "Thorns, @main, Renew", "Well Fed, Renew"
		db.buffEndingOwn = { thorns = { under = 30 } }
		P.kit.Refresh() P.Layout()
		Is(Rows(), L["Main hand"] .. "|Renew [Never] off|Thorns [30 sec]|Well Fed [Never] off", "both old lists, as they were")
		Is(AsText(), "Thorns, @main, Renew/Well Fed, Renew", "and nothing written")
		Press(Row("Renew").switch)
		Is(AsText(), "Thorns, @main, Renew/Well Fed", "one on both, switched on: just Always")
		Press(Row(L["Main hand"]).switch)
		Is(AsText(), "Thorns, Renew/Well Fed, @main", "a weapon switched off")
		Press(Row(L["Main hand"]).switch)
		Press(Row(L["Main hand"]).top)
		Check(Seen(miss) and not Seen(any) and not Seen(mine), "Buff running out: a weapon has no group and no castable")
		-- A group.
		db.buffEndingAlways, db.buffEndingNever, db.buffEndingOwn = "Battle Shout", "Thorns", {}
		P.kit.Refresh() P.Layout()
		Press(Row("Battle Shout").top)
		Is(Words(any), "Battle Shout|" .. more, "Any one of: itself, with no x")
		Check(not Seen(icon), "Buff running out: no Gray icon for one alone")
		Press(yours.adder)
		Is(Rows(), "Battle Shout|Thorns [Never] off", "open to adding: none open")
		Press(Row("Battle Shout").top)
		Is(Adder(), more, "one opened: closed to adding")
		Click(any, more)
		Type(any, "thorns")
		Is(Words(any), "Battle Shout|thorns x|" .. more, "typed into the group")
		Is(db.buffEndingNever, "", "so off Never")
		Is(Rows(), "Battle Shout +1 open", "+1 on its row")
		Check(yours.rows[1].icons[2] and yours.rows[1].icons[2]:IsShown(), "Buff running out: a picture for each on its row")
		Check(not Seen(icon), "Buff running out: no Gray icon with When missing off")
		Press(miss.switch)
		Check(Seen(icon) and icon.chips[1].how.picked(), "Buff running out: When missing on, two pictures: Gray icon, at Last used")
		Press(icon.chips[3])
		Check(Own("battle shout").show == "thorns" and Own("battle shout").missing == true, "Buff running out: Thorns' picture picked")
		Press(icon.chips[1])
		Check(Own("battle shout").show == nil, "Buff running out: back at Last used")
		-- (Switched off, all of the group is Never.)
		Press(Row("Battle Shout").switch)
		Press(yours.adder)
		Is(Words(yours.suggested), "", "a group switched off: none of it suggested")
		Press(yours.adder)
		Press(Row("Battle Shout").switch)
		Press(yours.adder)
		Type(yours, "Thorns")
		Is(db.buffEndingAlways, "Battle Shout, Thorns", "typed on its own: a row of its own")
		Check(Own("battle shout").any == nil, "Buff running out: and out of the group")
		Press(Row("Battle Shout").top)
		Click(any, more)
		Is(Words(any.suggested), "", "one with a row of its own isn't suggested for a group")
		-- One's own Only if castable: off for one added by a character who can't, on by one who can.
		db.buffEndingAlways, db.buffEndingOwn = "", {}
		ns.BumpSettings()
		P.kit.Refresh() P.Layout()
		Press(yours.adder)
		Click(yours.suggested, "+ Thorns")
		Check(Seen(mine) and Own("thorns").mine == nil, "Buff running out: added by one who can't cast it: off")
		Press(miss.switch)
		Is(table.concat((select(4, ns.BuffEndingOpen())), ","), "thorns", "missing, in the picture")
		Press(mine.switch)
		Check(Own("thorns").mine == true, "Buff running out: a click turns it on")
		Is(Rows(), "Thorns [" .. L["Not castable"] .. "] open", "said where you can't")
		Check(yours.rows[1].item.faint == true, "Buff running out: and pale")
		Check(#select(4, ns.BuffEndingOpen()) == 0 and select(5, ns.BuffEndingOpen()) == true, "Buff running out: and out of the picture")
		knows.thorns = 5
		ns.BumpSettings() -- (another character: the page made anew)
		P.kit.Refresh() P.Layout()
		Is(Rows(), "Thorns [" .. missing .. "] open", "as any where you can")
		Check(select(5, ns.BuffEndingOpen()) == false, "Buff running out: and in the picture")
		Press(miss.switch)
		Check(Own("thorns").mine == true, "Buff running out: kept with nothing else set")
		Press(lines.remove.link)
		Check(next(db.buffEndingOwn) == nil and Rows() == "", "Buff running out: removed, its own settings with it")
		Press(yours.adder)
		Click(yours.suggested, "+ Thorns")
		Check(Own("thorns").mine == true and not Own("thorns").missing, "Buff running out: added by one who can cast it: on")
		Press(mine.switch)
		Check(db.buffEndingOwn.thorns == nil, "Buff running out: off again, nothing kept")
	end
	C_Spell.GetSpellTexture = TextureWas
	GetTime,C_UnitAuras.GetAuraDataByIndex, UnitAffectingCombat = GetTimeWas, ByIndex, InFight
	PutBack(was)
	P.Paint()
end

-- 9. Hover Groups: each frame's chip has an x of its own, and it takes that frame out (dropped by mistake, 2026-12-31).
do
	local P, was, found = ns.showPages["Mouseover groups"], Settings(), nil
	for id in pairs(P.lineOf) do
		if P.lineOf[id].list.open ~= P.lineOf[id] then P.OpenLine(id) end
		local function Walk(frame, depth)
			local how = rawget(frame, "how")
			if not found and type(how) == "table" and how.remove and frame:IsShown() then found = frame end
			for _, child in ipairs(depth < 30 and { frame:GetChildren() } or {}) do Walk(child, depth + 1) end
		end
		if not found then Walk(P.content, 0) end
	end
	Check(found and found.cut and found.cut:IsShown(), "Hover Groups: a frame's chip has its x")
	if found and found.cut then
		local function Members()
			local n = 0
			for _, group in ipairs(ns.GetHoverGroups()) do n = n + #(group.members or {}) end
			return n
		end
		local before = Members()
		found.cut:GetScript("OnClick")(found.cut)
		Check(before > 0 and Members() == before - 1, ("Hover Groups: the x takes one out: %d -> %d"):format(before, Members()))
	end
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

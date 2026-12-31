-- The Interface pages, each as a table: its frames, what a line opens, its events and what's under + More (drawn by
-- UI/ShowKit.lua, read and written by UI/ShowRow.lua, pictures in UI/ShowScenes.lua; Tools/show-one-page-plan.md).
-- Every setting is one the game code already reads: nothing here is a new one, and opening a page writes nothing.
-- The larger pages: UI/ShowPagesMore.lua (Party & Raid, Gamepad Frames, Chat, Minimap, Objective Tracker).
-- Cost: a page's table is made at its first opening, with the page. Nothing runs by itself.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
if not (S and ns.ShowPage) then return end

local Make = {} -- [page name] = fn(kit) giving its table
ns.ShowPageTables = Make
local Kit = {}
ns.ShowPageKit = Kit

local function DB() return ns.GetDB() end

-- What a table is made of --------------------------------------------------------------------------

-- A frame's line from ns.COMBAT_SHOW, by its key; nil where this client hasn't it. more: the row's other fields.
function Kit.Item(key)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then return item end
	end
end
function Kit.Row(key, more)
	local item = Kit.Item(key)
	if not (item and ns.OptionAvailable(item)) then return nil end
	if item.auraFrames and not _G.CompactUnitFrame_UtilSetBuff then return nil end
	local row = { key = key, label = item.label, tip = item.tip, item = item, section = ns.SHOW_IN_SWITCH[item.page] }
	for field, value in pairs(more or {}) do row[field] = value end
	return row
end
-- Only what's there, in order: Kit.List(a, nil, b).
function Kit.List(...)
	local out = {}
	for i = 1, select("#", ...) do
		local each = select(i, ...)
		if each then out[#out + 1] = each end
	end
	return out
end
function Kit.Join(...)
	local out = {}
	for i = 1, select("#", ...) do
		for _, each in ipairs(select(i, ...) or {}) do out[#out + 1] = each end
	end
	return out
end

function Kit.Seconds(value) return L["%d sec"]:format(value) end
function Kit.Tenths(value) return value % 1 == 0 and L["%d sec"]:format(value) or L["%.1f sec"]:format(value) end
function Kit.Minutes(value) return L["%d min"]:format(value) end
-- "30 sec", "2 min", "1 min 30 sec".
function Kit.MinSec(value)
	if value < 60 then return Kit.Seconds(value) end
	local minutes, rest = Kit.Minutes(math.floor(value / 60)), value % 60
	return rest == 0 and minutes or minutes .. " " .. Kit.Seconds(rest)
end
function Kit.Percent(value) return L["%d%%"]:format(value) end
-- A slider's words with 0 saying something else.
function Kit.Zero(words, fmt)
	return function(value)
		if value <= 0 then return words end
		return fmt(value)
	end
end

-- A setting that reads off while a folded switch holds it, and folds it away when turned on (S.Need). id: its own in the
-- switch's list (nil: only read and written, the switch left alone).
function Kit.Get(key, switch) return function() return not S.Held(switch) and DB()[key] and true or false end end
function Kit.Put(key, switch, id, apply)
	return function(value)
		if value and switch then S.Need(switch, id) end
		DB()[key] = value
		if apply then apply() end
		if ns.BumpSettings then ns.BumpSettings() end
	end
end
-- A setting under a switch with no control any more (or a list of them): off with it, and folding it away when turned on.
function Kit.Under(key, switch)
	for _, each in ipairs(type(switch) == "table" and switch or { switch }) do S.Gate(each, key, function() DB()[key] = false end) end
	return { get = Kit.Get(key, switch), set = Kit.Put(key, switch, key) }
end
function Kit.Switch(key, label, tip, more)
	local field = { kind = "switch", key = key, label = label, tip = tip }
	for name, value in pairs(more or {}) do field[name] = value end
	if field.apply and not field.set then field.set = Kit.Put(key, nil, nil, field.apply) end
	return field
end
function Kit.Slider(key, label, min, max, step, fmt, more)
	local field = { kind = "slider", key = key, label = label, min = min, max = max, step = step, fmt = fmt }
	for name, value in pairs(more or {}) do field[name] = value end
	return field
end
-- A slider's switch for one that's off at 0: on, back at the last it had. start: with none.
function Kit.OffAtZero(key, start)
	local id = "slider:" .. key
	return { get = function() return (tonumber(DB()[key]) or 0) > 0 end, set = function(on)
		local db = DB()
		db.rowWas = db.rowWas or {}
		if on then
			local was = type(db.rowWas[id]) == "table" and tonumber(db.rowWas[id].value) or start
			db[key] = was
			db.rowWas[id] = nil
		else
			db.rowWas[id] = { value = tonumber(db[key]) }
			db[key] = 0
		end
		if ns.BumpSettings then ns.BumpSettings() end
	end }, { "rowWas|" .. id }
end

-- Chips that are plain settings: { { key, text, tip, need, dim }... }. event: they're what it shows for.
function Kit.Flags(list, o)
	o = o or {}
	local items = {}
	for _, each in ipairs(list) do
		local key = each[1]
		items[#items + 1] = { key = key, text = each[2], tip = each[3], need = each.need, dim = each.dim,
			on = o.event and function() return S.EventShows(o.event, key) or false end or Kit.Get(key, o.switch),
			click = o.event and function(on) S.SetEventShows(o.event, key, on) end or Kit.Put(key, o.switch, key, o.apply) }
	end
	return items
end
-- Settings that are kinds in one comma-separated text (minimapDotPing...).
function Kit.InText(key, word) return ("," .. (DB()[key] or ""):gsub("%s", "") .. ","):find("," .. word .. ",", 1, true) ~= nil end
function Kit.SetInText(key, words, word, on)
	local keep = {}
	for _, each in ipairs(words) do
		if each == word and on or each ~= word and Kit.InText(key, each) then keep[#keep + 1] = each end
	end
	DB()[key] = table.concat(keep, ",")
	if ns.BumpSettings then ns.BumpSettings() end
end

-- What else brings a frame up (its Also chips): row.also's entries and the chips. list: { { key, text, tip }... }.
function Kit.Also(list, switch, label)
	local also, items = {}, Kit.Flags(list, { switch = switch })
	for _, each in ipairs(list) do
		local key, text = each[1], each[2]
		also[#also + 1] = { id = key, switch = switch, paths = { key },
			says = function() return DB()[key] and text or nil end, off = function() DB()[key] = false end }
	end
	return also, { kind = "chips", label = label or L["Also"], items = items, whenOnly = true }
end

-- An event's words: how many of its kinds, and how long. events: its paths; time: a setting in seconds.
function Kit.EventSays(event, time, zero)
	return function()
		local out, all, on = {}, 0, 0
		for _, path in ipairs(event.shows or {}) do
			all = all + 1
			if S.EventShows(event, path) then on = on + 1 end
		end
		if all > 0 then out[1] = on == all and L["All"] or ("%d / %d"):format(on, all) end
		local length = time and tonumber(DB()[time]) or 0
		if length > 0 then out[#out + 1] = Kit.Tenths(length) elseif zero then out[#out + 1] = zero end
		return #out > 0 and table.concat(out, S.DOT) or L["On"]
	end
end

-- + More's plain switches: { key, label, tip, apply, get, set, when }.
function Kit.Extra(list)
	return function(_, card)
		for _, each in ipairs(list) do
			local key, apply = each[1], each.apply
			card:Line(each[2], { when = each.when, switch = { key = key, tip = each[3], get = each.get,
				set = each.set or apply and Kit.Put(key, nil, nil, apply) or nil } })
		end
	end
end

-- The bars' three, on both the pages with a health and a power limit.
local function KeepUp()
	return { { "fightWaitPull", L["Wait at pull"], L["At a fight's start, each bar waits until your health or power changes."] },
		{ "manaAfterCast", L["Mana text"], L["While casting, your mana numbers show what you'll have left, paler."],
			apply = function() if ns.UpdateManaCost then ns.UpdateManaCost() end end } }
end
local function Limit(key, kind, switch, name, tip, fade)
	return { key = key, saved = key, kind = kind, switch = switch, name = name or function() return L["Health"] end,
		under = kind == "health" and L["Health under"] or L["%s under"]:format(name()), tip = tip, fade = fade }
end
-- A limit for each resource you can have: "Mana under" for one that rests full, "Rage over" for one that rests empty.
-- first: a limit before them. bar: a power bar's (your mana only while it's what the bar shows).
local function Powers(first, key, switch, tip, bar)
	local out, main, saved = { first }, ns.MainPower(), nil
	for _, kind in ipairs(ns.POWER_KINDS) do
		local token = kind[1]
		local over, name = ns.EMPTY_AT_REST[token] or false, ns.PowerName(token)
		local limit = { key = ns.OwnPowerId(key, token), base = key, res = token, over = over, kind = "power", switch = switch,
			name = function() return ns.PowerName(token) end, under = (over and L["%s over"] or L["%s under"]):format(name), tip = tip,
			need = function() return ns.HasPower(token, bar) end }
		out[#out + 1] = limit
		if token == main then limit.saved, saved = key, true end
	end
	if not saved then out[first and 2 or 1].saved = key end
	return out
end

-- Unit Frames -------------------------------------------------------------------------------------
-- A frame's parts, a chip each with a When of its own. same: its Same as target setting.
local UNITS = {
	player = { "Player", function() return ns.UNIT_PARTS_PLAYER end },
	petframe = { "Pet", function() return ns.UNIT_PARTS_PET end },
	target = { "Target", function() return ns.UNIT_PARTS_TARGET end },
	tot = { "ToT", function() return ns.UNIT_PARTS_TOT end, "unitPartsToTSame", frame = "TargetFrameToT" },
	focus = { "Focus", function() return ns.UNIT_PARTS_TARGET end, "unitPartsFocusSame", frame = "FocusFrame" },
	focustot = { "FocusToT", function() return ns.UNIT_PARTS_TOT end, "unitPartsFocusToTSame", frame = "FocusFrameToT" },
}
local function PartRow(unit, part)
	local key = "unitPart" .. unit .. part
	return { key = key, alone = true, anyFight = true, setting = key,
		always = { get = function() return DB()[key] ~= false end, set = function(on) DB()[key] = on end },
		apply = ns.ApplyUnitFrameParts, override = function() return ns.StyleOverrideText(key) end }
end
local function UnitParts(key, label)
	local unit = UNITS[key]
	if not unit or unit.frame and not _G[unit.frame] then return nil end
	local name, parts, same = unit[1], unit[2](), unit[3]
	if not parts then return nil end
	local items, keys = {}, {}
	for _, part in ipairs(ns.UnitPartLabels()) do
		if ns.UnitHasPart(name, parts, part[1]) then
			keys[#keys + 1] = part[1]
			local own = PartRow(name, part[1])
			items[#items + 1] = { text = part[2], tip = own.override() or part[3], name = label .. ": " .. part[2], own = own,
				key = own.key, part = part[1], likeRow = same and PartRow("Target", part[1]) or nil }
		end
	end
	local field = { kind = "chips", label = L["Parts"], items = items }
	if same then
		field.like = { text = L["Same as target"], tip = L["Shows the same parts as the Target rows."], key = same,
			get = function() return DB()[same] ~= false end,
			-- (shown: a part was clicked: what was on the page is where its own start. The first chip: any it had come back.)
			set = function(on, shown)
				DB()[same] = on and true or false
				if shown then
					for _, item in ipairs(items) do S.CopyRow(item.likeRow, item.own) end
				elseif not on then
					ns.CopyTargetParts(name, keys)
				end
				ns.ApplyUnitFrameParts()
			end }
	end
	return field
end
local function UnitRow(key, more)
	local row = Kit.Row(key, more)
	if row then row.fields = Kit.List(UnitParts(key, row.label)) end
	return row
end
local function PetLimit(switch)
	local limit = Limit("prPetHealth", "health", switch, nil, L["Your pet frame, by your pet's health."])
	limit.unit = "pet"
	return limit
end
Make["HUD:units"] = function()
	local SW = "personalResources"
	return {
		low = true, res = true,
		rows = Kit.List(
			UnitRow("player", { limits = Powers(Limit("prHealthPlayer", "health", SW, nil, L["Your player frame, by your health."], true),
				"prPowerPlayer", SW, L["Your player frame, kept up by your power."]) }),
			UnitRow("petframe", { limits = { PetLimit(SW) } }),
			UnitRow("target"), UnitRow("tot"), UnitRow("focus"), UnitRow("focustot"), Kit.Row("castbar")),
		more = Kit.List(Kit.Row("totemtimers"), Kit.Row("targetcircle"), Kit.Row("selfhighlight", { note = function()
			local words = ns.SelfHighlightChoice and ns.SelfHighlightChoice()
			return words, words == L["Off"]
		end })),
		extra = Kit.Extra(KeepUp()),
		folded = { personalResources = "player" },
	}
end

-- Personal Resources ------------------------------------------------------------------------------
local function ManaLimit(switch)
	local limit = Limit("prPowerMana", "power", switch, function() return L["Mana"] end,
		L["Our mana bar under the resource display, kept up by your mana."])
	limit.token = "MANA"
	return limit
end
Make["HUD:prd"] = function(kit)
	local SW = "prdKeepUp"
	local extra = KeepUp()
	local hasMana = ns.PERSONAL_MANA and Kit.Row("prdmana") ~= nil
	local function Mana() return DB().prdMana ~= false end
	if hasMana then
		extra[#extra + 1] = { "prdMana", L["Show Cine Mana Bar"], L["Adds a mana bar under your main power bar."], apply = function()
			if ns.UpdatePersonalMana then ns.UpdatePersonalMana() end
			if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
		end }
	end
	local bars = {}
	for _, bar in ipairs(ns.ADDON_POWER_ROWS or {}) do
		-- (Another addon's power bar: its own row, with the limit it had here.)
		local row = Kit.Row("addon:" .. bar.addon, { limits = Powers(nil, "prPower" .. bar.addon, SW, bar.tip, true) })
		if row then row.section, bars[#bars + 1] = nil, row end
	end
	return {
		low = true, res = true,
		rows = Kit.Join(Kit.List(
			Kit.Row("prd", { limits = { Limit("prHealthPrd", "health", SW, nil, L["The game's personal resource display (PRD): its health bar."], true) } }),
			Kit.Row("prdpower", { limits = Powers(nil, "prPowerPrd", SW,
				L["The game's personal resource display (PRD): its power bar (mana, rage, energy...)."], true) }),
			hasMana and Kit.Row("prdmana", { when = Mana,
				limits = { ManaLimit(SW) },
				fields = { Kit.Slider("prdManaRecent", L["After using mana"], 0, 60, 1, Kit.Zero(L["Always"], Kit.Seconds), { whenOnly = true,
					tip = L["Shows the mana bar for this many seconds after you spend mana; 0 means always."],
					changed = function() if ns.UpdatePersonalMana then ns.UpdatePersonalMana() end end }) } }) or nil), bars),
		extra = Kit.Extra(extra),
		game = function(_, card)
			local frame = ns.GameOptionFrame(card.host, "HUD:prd", 400)
			if frame then card:Part(Kit.Framed(kit, card, frame)) end
		end,
		folded = { prdKeepUp = "prd" },
	}
end
-- The game's own option in its gold frame, on a line of the card.
function Kit.Framed(_, card, frame)
	local spot = CreateFrame("Frame", nil, card.host)
	spot:SetSize(ns.CARD_WIDTH - 8, frame:GetHeight() + 14)
	frame:SetParent(spot)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", 10, -6)
	return spot
end

-- Action Bars ---------------------------------------------------------------------------------------
Make["HUD:bars"] = function()
	local extra = { { "barsWithSpellbook", L["Show while the spellbook is open"],
		L["Keeps your action bars up while the spellbook or macros window is open."] } }
	local who, yieldRow
	if ns.FeatureYieldedTo then who, yieldRow = ns.FeatureYieldedTo("hideKeybinds") end
	if not who or yieldRow then
		extra[2] = { "hideKeybinds", L["Hide keybinds"], L["Hides the key names on the action bar buttons (1, a-Q, s-2...), CineMode or not."],
			apply = ns.ApplyHideKeybinds }
		extra[3] = { "hideMacroText", L["Hide macro names"], L["Hides the macro names on the action bar buttons, CineMode or not."],
			apply = ns.ApplyHideKeybinds }
	end
	return {
		rows = Kit.List(Kit.Row("mainbar"), Kit.Row("bottomleft"), Kit.Row("bottomright"), Kit.Row("right1"), Kit.Row("right2"),
			Kit.Row("pet"), Kit.Row("stance")),
		more = Kit.List(Kit.Row("bar6"), Kit.Row("bar7"), Kit.Row("bar8"), Kit.Row("art"), Kit.Row("totems"), Kit.Row("extra")),
		extra = Kit.Extra(extra),
	}
end

-- Timers ----------------------------------------------------------------------------------------------
Make["HUD:combat"] = function()
	local also, chips = Kit.Also({
		{ "stopwatchReveal", L["When it opens"], L["Brings the stopwatch up for a few seconds when you open it with /stopwatch."] },
		{ "stopwatchKeepRunning", L["While it runs"], L["Holds the stopwatch up while it counts."] } }, "handleTimers")
	return {
		rows = Kit.List(Kit.Row("stopwatch", { also = also, fields = { chips } }), Kit.Row("countdown"), Kit.Row("mirror"),
			Kit.Row("encounter"), Kit.Row("meters")),
		folded = { handleTimers = "stopwatch" },
	}
end

-- Menus & Info ----------------------------------------------------------------------------------------
-- The XP and reputation bars' "every so many percent".
local function EveryStep(kind, everyTip, forTip)
	local peek, step, time = kind .. "Peek", kind .. "PeekStep", kind .. "PeekTime"
	local SW = "handleInfoBars"
	local On = Kit.Get(peek, SW)
	return { { id = peek, switch = SW, paths = { peek }, off = function() DB()[peek] = false end,
			says = function() return DB()[peek] and L["Every %s"]:format(Kit.Percent(DB()[step] or 5)) or nil end } },
		{ Kit.Slider(step, L["Every"], 1, 25, 1, Kit.Percent, { whenOnly = true, tip = everyTip,
			off = { key = peek, get = On, set = Kit.Put(peek, SW, peek) }, records = { peek } }),
		Kit.Slider(time, L["For"], 1, 30, 1, Kit.Seconds, { whenOnly = true, tip = forTip, need = On }) }
end
-- The game's error messages: the common ones as chips, the rest found by their words.
local function ErrorFields()
	local Errors, SW = ns.ErrorText, "handleErrors"
	if not Errors then return nil end
	local Outside = {}
	for _, each in ipairs({ { "errorsOutsideInCombat", L["In combat"], L["Hides the error text while you're fighting."] },
		{ "errorsOutsideOutOfCombat", L["Out of combat"], L["Hides the error text while you're out of combat."] } }) do
		local key = each[1]
		Outside[#Outside + 1] = { key = key, text = each[2], tip = each[3],
			on = function() local db = DB() return not S.Held(SW) and db.errorsHideOutside and db[key] and true or false end,
			click = function(on)
				local db = DB()
				if on and (S.Held(SW) or not db.errorsHideOutside) then
					-- (Only this one: the other may be ticked from while both were held off.)
					S.Need(SW, "outside")
					db.errorsHideOutside, db.errorsOutsideInCombat, db.errorsOutsideOutOfCombat = true, false, false
				end
				db[key] = on
				if not (db.errorsOutsideInCombat or db.errorsOutsideOutOfCombat) then db.errorsHideOutside = false end
				if ns.BumpSettings then ns.BumpSettings() end
			end }
	end
	S.Gate(SW, "outside", function() DB().errorsHideOutside = false end)
	local fields = { { kind = "chips", label = L["Hide outside CineMode"], items = Outside, found = "errorsHideOutside", records = { "errorsHideOutside" }, keep = true } }
	if not Errors.CanSwitch() then return fields end
	S.Gate(SW, "never", function() DB().hideErrorTypes = "" end) -- (their names in one word: ErrorText.lua's HiddenSet)
	local function Off(entry)
		local daylight, state = Errors.DrawnByDaylight(), Errors.State(entry)
		return daylight and state ~= "on" and L["DaylightUI shows this message, not the game."]
			or state == "game" and L["Already hidden by the game or another addon."] or nil
	end
	local function Hidden(entry) return not S.Held(SW) and Errors.State(entry) == "on" end
	local function Hide(entry, on)
		if on then S.Need(SW, "never") end
		Errors.SetHidden(entry, on)
	end
	local TIP = L["Never shows this message or plays its sound."]
	-- (The game's list is long: only the common ones, and those you've hidden, are chips.)
	local chips = {}
	local function Never()
		local list, there = {}, {}
		local function Take(entry)
			if there[entry.text] then return end
			there[entry.text] = true
			local chip = chips[entry.text]
			if not chip then
				chip = { text = entry.text, tip = TIP }
				chip.dim = function() return Off(chip.entry) end
				chip.on = function() return Hidden(chip.entry) end
				chip.click = function(on) Hide(chip.entry, on) end
				chips[entry.text] = chip
			end
			chip.entry = entry
			list[#list + 1] = chip
		end
		for _, entry in ipairs(Errors.Common()) do Take(entry) end
		local _, hidden = Errors.Others()
		for _, entry in ipairs(hidden) do Take(entry) end
		return list
	end
	table.insert(fields, 1, { kind = "chips", label = L["Never show"], items = Never, keep = true })
	-- Its search: what matches, and what you've just seen, under the box.
	table.insert(fields, 2, { kind = "custom", label = L["Find an error"], keep = true, records = { "hideErrorTypes" },
		make = function(body, line, P) return Kit.FindErrors(body, line, P, Off, Hidden, Hide, TIP) end })
	return fields
end
function Kit.FindErrors(_, line, P, Off, Hidden, Hide, TIP)
	local kit, Errors = P.kit, ns.ErrorText
	local X = ns.ShowFields.CTRL_X
	local box = Kit.Box(P, line, 260, L["Words of the error"])
	box:SetPoint("TOPLEFT", X, -4)
	box.noSettingId, box.settingKey, box.searchLabel = true, "hideErrorTypes", L["Find an error"]
	kit.Tooltip(box, L["Type words from an error message to hide it."])
	P.controls.hideErrorTypes = box
	local more = P.Text(line, "GameFontDisableSmall", "", "TOPLEFT", X)
	local rows = {}
	local function Row(i)
		if rows[i] then return rows[i] end
		local row = CreateFrame("Button", nil, line)
		row:SetSize(ns.ShowFields.INNER - X - 14, 24)
		row:SetFrameLevel(line:GetFrameLevel() + 2)
		row.words = P.Text(row, "GameFontHighlightSmall", "", "LEFT", 4)
		row.words:SetWidth(row:GetWidth() - 60)
		row.words:SetJustifyH("LEFT")
		row.sw = CreateFrame("Frame", nil, row)
		ns.MakeSwitchLook(row.sw, 36, 18)
		row.sw:SetPoint("RIGHT")
		if row.sw.EnableMouse then row.sw:EnableMouse(false) end
		row:SetScript("OnClick", function(self)
			if not P.On() or self.off then return end
			Hide(self.entry, not Hidden(self.entry))
			P.Touched()
		end)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.entry.text, 1, 1, 1, 1, true)
			GameTooltip:AddLine(self.off or TIP, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row.searchSkip = true
		rows[i] = row
		return row
	end
	box:HookScript("OnTextChanged", function(_, typed) if typed then P.Layout() end end)
	-- (One comes while the page is up: on it at once.)
	Errors.onSeen = function() if P.canvas:IsVisible() then P.Layout() end end
	return function()
		local y, words = 34, box:GetText() or ""
		local list, count = Errors.Find(words)
		if words == "" then
			list = Errors.Others()
			count = #list
		end
		local n = math.min(#list, 8)
		for i = 1, n do
			local row, entry = Row(i), list[i]
			row.entry, row.off = entry, Off(entry)
			row.words:SetText(entry.text)
			row:SetAlpha(row.off and 0.45 or 1)
			ns.PaintSwitchLook(row.sw, Hidden(entry))
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", X, -y)
			row:Show()
			y = y + 26
		end
		for i = n + 1, #rows do rows[i]:Hide() end
		more:SetShown(words ~= "" and count > n)
		if more:IsShown() then
			more:SetText(L["%d more: type another word."]:format(count - n))
			more:ClearAllPoints()
			more:SetPoint("TOPLEFT", X, -y - 4)
			y = y + 20
		end
		return y
	end
end
-- A box to type in, in the pages' own look.
function Kit.Box(P, parent, width, hint)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetFontObject("GameFontHighlightSmall")
	box:SetAutoFocus(false)
	box:SetSize(width, 24)
	box:SetTextInsets(10, 10, 0, 0)
	box:SetFrameLevel(parent:GetFrameLevel() + 2)
	ns.CardBox(box, { 0.06, 0.06, 0.07 }, { 0.27, 0.27, 0.29, 1 }, 7)
	if hint then
		box.hint = P.Text(box, "GameFontDisableSmall", hint, "LEFT", 10)
		box:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
	end
	box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	return box
end
Make["HUD:interface"] = function()
	local xpAlso, xpFields = EveryStep("xp", L["How far the XP bar fills between showings."], L["How long the XP bar stays up each time."])
	local repAlso, repFields = EveryStep("rep", L["How far the reputation bar fills between showings."],
		L["How long the reputation bar stays up each time."])
	return {
		rows = Kit.List(Kit.Row("xp", { also = xpAlso, fields = xpFields }), Kit.Row("rep", { also = repAlso, fields = repFields }),
			Kit.Row("micro"), Kit.Row("bags"), Kit.Row("topcenter"), Kit.Row("durability"),
			Kit.Row("errors", { fields = ErrorFields() }), Kit.Row("raidwarning"), Kit.Row("voice")),
		more = Kit.List(Kit.Row("flags")),
		folded = { handleInfoBars = "xp", handleErrors = "errors" },
	}
end

-- Buffs & Debuffs -------------------------------------------------------------------------------------
-- A list of buffs kept as text, by name or spell number: its chips.
local function Listed(key)
	local list, by = {}, {}
	for entry in (DB()[key] or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		if entry ~= "" then
			local id, name = tonumber(entry), nil
			if id then
				if C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(id) elseif GetSpellInfo then name = GetSpellInfo(id) end
			end
			-- (Several numbers can be one spell's ranks: one chip for them all. A number this client has no spell for
			-- can't come up here: kept in the list, no chip.)
			local words = not id and entry or name ~= "" and name or nil
			for _, hand in ipairs(ns.BUFF_HANDS or {}) do if entry == hand[1] then words = hand[2] end end -- (a weapon's)
			if words and not by[words] then
				by[words] = { text = words, entries = {}, key = ns.IsBuffHand(entry) and entry or words:lower() }
				list[#list + 1] = by[words]
			end
			if words then by[words].entries[entry] = true end
		end
	end
	return list
end
local function SaveListed(key, add, remove)
	local keep = {}
	for entry in (DB()[key] or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		if entry ~= "" and entry ~= add and not (remove and remove[entry]) then keep[#keep + 1] = entry end
	end
	keep[#keep + 1] = add
	DB()[key] = table.concat(keep, ", ")
	if ns.BumpSettings then ns.BumpSettings() end
end
local function ListItems(key)
	return function()
		local list = Listed(key)
		for _, item in ipairs(list) do item.remove = function() SaveListed(key, nil, item.entries) end end
		return list
	end
end
-- The buffs and debuffs that never bring them up: one list for New buff and New debuff.
local function Except()
	return { kind = "list", key = "buffPeekIgnore", label = L["Except"], items = ListItems("buffPeekIgnore"),
		typed = { tip = L["A buff or debuff's name, or its spell ID."],
			add = function(text) SaveListed("buffPeekIgnore", (text:gsub(",", " "))) end } }
end
-- Buff running out's own list (Always and Never in one, each with a switch) and a group's. (Whether each is open to add to:
-- till you log out.)
local addOpen = { list = false, any = false }
local function OpenToAdd(key)
	for each in pairs(addOpen) do addOpen[each] = each == key end
end
-- The one whose own lines are open, by its key (its name in small letters, "@main" for a weapon), and what the
-- picture shows of it: gray (missing) or with its time. Till you log out too. One switched off isn't open.
local openBuff, openGray
local function OpenBuff()
	if openBuff then
		for _, item in ipairs(Listed("buffEndingAlways")) do
			if item.key == openBuff then return openBuff, item.text end
		end
		openBuff = nil
	end
end
local function OwnOf(name)
	local all = DB().buffEndingOwn
	return type(all) == "table" and name and all[name] or nil
end
-- One buff's own settings changed: change(own), on a copy (the saved table can be the defaults' own); without it all of
-- them go, as they do once none is left.
local function SaveOwn(name, change)
	local all, own = {}, {}
	for each, was in pairs(type(DB().buffEndingOwn) == "table" and DB().buffEndingOwn or {}) do all[each] = was end
	if change then
		for each, was in pairs(all[name] or {}) do own[each] = was end
		change(own)
	end
	all[name] = (own.under or own.missing or own.mine or own.any or own.show) and own or nil
	DB().buffEndingOwn = all
	if ns.BumpSettings then ns.BumpSettings() end
end
-- The other buffs of a group, one added (with its picture, if known) or taken off.
local function SaveAny(lead, add, remove, icon)
	SaveOwn(lead, function(own)
		local any, icons = {}, {}
		for each, was in pairs(own.icons or {}) do icons[each] = was end
		for _, each in ipairs(own.any or {}) do
			if each:lower() ~= (remove or add):lower() then any[#any + 1] = each end
		end
		if add then
			any[#any + 1] = add
			icons[add:lower()] = icon
		else
			local gone = remove:lower()
			icons[gone] = nil
			if own.show == gone then own.show = nil end
			if own.last == gone then own.last = nil end
		end
		own.any, own.icons = #any > 0 and any or nil, next(icons) and icons or nil
	end)
end
-- One taken from wherever it is, before it goes somewhere else. keep: its own settings stay.
local function TakeOut(key, keep)
	for _, list in ipairs({ "buffEndingAlways", "buffEndingNever" }) do
		for _, item in ipairs(Listed(list)) do
			if item.key == key then SaveListed(list, nil, item.entries) end
		end
	end
	if not keep and OwnOf(key) then SaveOwn(key) end
	local groups = {} -- (found first: each SaveAny makes the table anew)
	for lead, own in pairs(type(DB().buffEndingOwn) == "table" and DB().buffEndingOwn or {}) do
		for _, each in ipairs(own.any or {}) do if each:lower() == key then groups[lead] = each end end
	end
	for lead, each in pairs(groups) do SaveAny(lead, nil, each) end
end
-- What was typed or clicked: its key, its name, and its spell ID if it was one.
local function Named(text)
	text = text:gsub(",", " "):match("^%s*(.-)%s*$")
	for _, hand in ipairs(ns.BUFF_HANDS) do if text:lower() == hand[2]:lower() then return hand[1], hand[1] end end
	local id = tonumber(text)
	local name = id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or text
	return name:lower(), name, id
end
-- Whether one never shows on this character: Only if you can cast it, and you can't.
local function NotHere(key)
	local own = OwnOf(key)
	return own and own.mine and not ns.BuffEndingCastable(key, own.any) or false
end
-- For the picture (UI/ShowScenes.lua): the open one's key, its own settings, whether to show it gray; the ones with
-- When missing, by key; and whether the open one never shows here.
function ns.BuffEndingOpen()
	local key = OpenBuff()
	local missing = {}
	for _, item in ipairs(Listed("buffEndingAlways")) do
		local own = OwnOf(item.key)
		if own and own.missing and not NotHere(item.key) then missing[#missing + 1] = item.key end
	end
	return key, OwnOf(key), openGray and true or false, missing, NotHere(key)
end
local UNDERS = { 0, 5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300 } -- (seconds; 0: as the slider over the lists)
local function UnderStop()
	local own = OwnOf(OpenBuff())
	local under, stop = own and own.under or 0, 1
	for i, each in ipairs(UNDERS) do if under >= each then stop = i end end
	return stop
end
-- The page's one list: what's on Always and on Never, weapons first, then by name, so a switch leaves its row in place.
local pictures = {} -- a buff's name in small letters -> its picture, once known
local function PictureFor(key, words, id)
	if ns.IsBuffHand(key) then return ns.BuffEndingIcon(key, true) or 134400 end
	local picture = pictures[key] or ns.BuffEndingPicture(words) or id and C_Spell.GetSpellTexture(id)
	pictures[key] = picture
	return picture or 134400 -- (the question mark)
end
local function BuffRow(from, item)
	local key, name, on, own = item.key, item.text, from == "buffEndingAlways", OwnOf(item.key)
	local away, id = NotHere(key), nil
	for entry in pairs(item.entries) do id = id or tonumber(entry) end
	local icons = { PictureFor(key, name, id) }
	for _, each in ipairs(own and own.any or {}) do icons[#icons + 1] = PictureFor(each:lower(), each) end
	local says = own and own.under and Kit.MinSec(own.under) or ""
	if own and own.missing then says = says .. (says ~= "" and ns.DOT or "") .. L["When missing"] end
	return { key = key, text = name, icons = icons, more = own and own.any and "+" .. #own.any or nil,
		says = not on and L["Never"] or away and L["Not castable"] or says, faint = not on or away, open = on and openBuff == key,
		on = function() return on end,
		-- (All its entries go over, what it has of its own kept.)
		set = function(now)
			TakeOut(key, true)
			for entry in pairs(item.entries) do SaveListed(now and "buffEndingAlways" or "buffEndingNever", entry) end
			if openBuff == key then openBuff = nil end
		end,
		click = on and function()
			local open = openBuff ~= key
			openBuff, openGray = open and key or nil, own and own.missing
			OpenToAdd(nil)
		end or nil }
end
local function BuffRows()
	local list, seen = {}, {}
	for _, from in ipairs({ "buffEndingNever", "buffEndingAlways" }) do
		for _, item in ipairs(Listed(from)) do
			-- (There twice, by hand or from a shared code: one row, whose switch takes them all. On both, Never counts.)
			local first = seen[item.key]
			if first then
				for entry in pairs(item.entries) do first.entries[entry] = true end
			else
				seen[item.key], item.from = item, from
				list[#list + 1] = item
			end
		end
	end
	for i, item in ipairs(list) do list[i] = BuffRow(item.from, item) end
	table.sort(list, function(a, b)
		local handA, handB = ns.IsBuffHand(a.key), ns.IsBuffHand(b.key)
		if handA ~= handB then return handA end
		return a.key < b.key
	end)
	return list
end
local function AddBuff(text)
	local name, words = Named(text)
	if name == "" then return end
	TakeOut(name, true)
	SaveListed("buffEndingAlways", ns.IsBuffHand(words) and words or (text:gsub(",", " ")))
	if not OwnOf(name) then
		-- (A weapon is there to be missed; an armor or a shield comes with the others you could have instead.)
		-- (Not one with a row, or in another row's group.)
		local others, taken = {}, {}
		for _, list in ipairs({ "buffEndingAlways", "buffEndingNever" }) do
			for _, item in ipairs(Listed(list)) do
				taken[item.key] = true
				local own = OwnOf(item.key)
				for _, each in ipairs(own and own.any or {}) do taken[each:lower()] = true end
			end
		end
		for _, other in ipairs(ns.BuffEndingChoices(name) or {}) do
			if not taken[other:lower()] then others[#others + 1] = other end
		end
		-- (One you can cast is only for characters who can, to start.)
		if words == name and ns.IsBuffHand(name) then SaveOwn(name, function(own) own.missing = true end)
		else SaveOwn(name, function(own)
			own.any = #others > 0 and others or nil
			own.mine = ns.BuffEndingCastable(words, own.any) or nil
		end) end
	end
	openBuff, openGray = name, OwnOf(name) and OwnOf(name).missing
	OpenToAdd(nil)
end
-- The open one's own lines, in its row: When under, When missing, Gray icon, Only if castable, Any one of, Remove.
local function EndingOwn()
	local function Open() return OpenBuff() ~= nil end
	local function OpenGroup()
		local key = OpenBuff()
		return key ~= nil and not ns.IsBuffHand(key)
	end
	local under = Kit.Slider(nil, L["When under"], 1, #UNDERS, 1, function(stop)
		return stop <= 1 and L["Default"] or Kit.MinSec(UNDERS[math.min(stop, #UNDERS)])
	end, { need = Open, get = UnderStop, set = function(stop)
		local name = OpenBuff()
		if not name then return end
		SaveOwn(name, function(own) own.under = stop > 1 and UNDERS[stop] or nil end)
		openGray = false
	end, tip = L["This buff's own time."] })
	local missing = Kit.Switch("buffEndingOwn", L["When missing"], L["Its icon shows gray while you don't have it."], { need = Open, inline = true,
		get = function()
			local own = OwnOf(OpenBuff())
			return own and own.missing or false
		end, set = function(on)
			local name, words = OpenBuff()
			if not name then return end
			SaveOwn(name, function(own)
				own.missing = on or nil
				local icon = on and not ns.IsBuffHand(name) and ns.BuffEndingPicture(words)
				if icon then
					local icons = { [name] = icon }
					for each, was in pairs(own.icons or {}) do icons[each] = icons[each] or was end
					own.icons = icons
				end
			end)
			openGray = on
		end })
	local mine = Kit.Switch("buffEndingOwn", L["Only if castable"], L["Never shows on a character who can't cast it."], { need = OpenGroup, inline = true,
		get = function()
			local own = OwnOf(OpenBuff())
			return own and own.mine or false
		end, set = function(on)
			local name = OpenBuff()
			if name then SaveOwn(name, function(own) own.mine = on or nil end) end
		end })
	local any = { kind = "list", label = L["Any one of"], tip = L["Any one of these is enough."], need = OpenGroup, items = function()
		local lead, words = OpenBuff()
		local own, list = OwnOf(lead), { { text = function() return words end } }
		for _, each in ipairs(own and own.any or {}) do
			list[#list + 1] = { text = each, remove = function() SaveAny(lead, nil, each) end }
		end
		return list
	end, typed = { tip = L["A buff's name, or its spell ID."], add = function(text)
		local lead = OpenBuff()
		local name, words, id = Named(text)
		if not lead or name == "" or name == lead or ns.IsBuffHand(name) then return end
		local icon = id and C_Spell.GetSpellTexture(id) or ns.BuffEndingPicture(words)
		TakeOut(name)
		SaveAny(lead, words, nil, icon)
		OpenToAdd(nil)
	end, open = { get = function() return addOpen.any end, set = function(on) OpenToAdd(on and "any" or nil) end },
		suggest = function()
			local lead, out = OpenBuff(), {}
			for _, each in ipairs(ns.BuffEndingSuggest(true)) do if each:lower() ~= lead then out[#out + 1] = each end end
			return out
		end } }
	-- Its gray icon: each { what's kept, its picture, its name }. (A weapon's have no name.)
	local function Icons()
		local key, words = OpenBuff()
		local own, list = OwnOf(key), {}
		if key and ns.IsBuffHand(key) then
			for _, icon in ipairs(own and own.seen or {}) do list[#list + 1] = { icon, icon } end
		elseif key then
			list[1] = { key, ns.BuffEndingPicture(words), words }
			for _, each in ipairs(own and own.any or {}) do
				local icon = ns.BuffEndingPicture(each)
				list[#list + 1] = icon and { each:lower(), icon, each } or nil
			end
			if not list[1][2] then table.remove(list, 1) end
		end
		return list, key, own
	end
	local icon = { kind = "pills", label = L["Gray icon"], need = function()
		local own = OwnOf(OpenBuff())
		return own and own.missing and #Icons() > 1 or false
	end, items = function()
		local list, key, own = Icons()
		local function Pick(what)
			return function()
				SaveOwn(key, function(new) new.show = what end)
				openGray = true
			end
		end
		local chips = { { text = L["Last used"], picked = function() return not (own and own.show) end, click = Pick(nil) } }
		for _, each in ipairs(list) do
			chips[#chips + 1] = { text = "", icon = each[2], title = each[3], picked = function() return own and own.show == each[1] end,
				click = Pick(each[1]) }
		end
		return chips
	end }
	local remove = { kind = "link", does = true, text = L["Remove"], need = Open, click = function()
		local key = OpenBuff()
		openBuff = nil
		if key then TakeOut(key) end
	end }
	return { under, missing, icon, mine, any, remove }
end
Make["HUD:buffs"] = function()
	local SW = "handleBuffs"
	local short = { key = "buffPeekShortFull", get = function() return DB().buffPeekShortFull end, set = Kit.Put("buffPeekShortFull") }
	local long = { key = "buffPeekIgnoreLong", get = function() return DB().buffPeekIgnoreLong end, set = Kit.Put("buffPeekIgnoreLong") }
	local buff = { id = "newbuff", switch = SW, flag = "buffPeek", settingId = "buffPeek", of = { "buffs" }, label = L["New buff"],
		tip = L["Gaining or refreshing a buff briefly shows your buffs."], fields = Kit.List(
			Kit.Slider("buffPeekTime", L["For"], 0, 30, 0.5, Kit.Zero(L["Default"], Kit.Tenths), { tip = L["How long a new buff keeps the buffs up."] }),
			Kit.Switch("buffPeekOnlyNew", L["Just the new one"], L["Only the buff you gained or refreshed shows."]),
			Kit.Switch("buffPeekCollapse", L["Close the gaps"],
				L["The new buff shows at the start of the row, not in its own place among empty spaces."],
				{ need = function() return DB().buffPeekOnlyNew end }),
			Kit.Switch("buffPeekAfterCombat", L["Only after combat"],
				L["Only within the Calm Timer after a fight, so buffing up in town doesn't count."]),
			Kit.Switch("buffPeekIgnoreSelf", L["Not ones you cast on yourself"], L["Buffs you or your pet cast on yourself don't bring them up."]),
			ns.isRetail and C_PlayerInfo and C_PlayerInfo.GetGlidingInfo and Kit.Switch("buffPeekNotSkyriding", L["Not while skyriding"],
				L["No buff brings them up while you're on a skyriding mount."]) or nil,
			Kit.Slider("buffPeekShortSeconds", L["Until it ends, if under"], 5, 60, 1, Kit.Seconds, { off = short,
				tip = L["A short buff stays up for as long as it lasts."] }),
			Except()) }
	buff.says = Kit.EventSays(buff, "buffPeekTime")
	local debuff = { id = "newdebuff", switch = SW, flag = "debuffPeek", settingId = "debuffPeek", of = { "buffs" }, label = L["New debuff"],
		tip = L["Gaining or refreshing a debuff briefly shows your debuffs."], fields = {
			Kit.Slider("debuffPeekTime", L["For"], 0, 30, 0.5, Kit.Zero(L["Default"], Kit.Tenths), { tip = L["How long a new debuff keeps the buffs up."] }),
			Kit.Switch("debuffPeekUntilGone", L["Until the debuff is gone"], L["Keeps them up while you have any debuff."]),
			Kit.Switch("debuffPeekAfterCombat", L["Only after combat"], L["Only within the Calm Timer after a fight."]),
			Kit.Slider("buffPeekLongMinutes", L["Not if longer than"], 1, 60, 1, Kit.Minutes, { off = long,
				tip = L["Debuffs that last longer than this don't bring them up."] }),
			Except() } }
	debuff.says = Kit.EventSays(debuff, "debuffPeekTime")
	local ending = { id = "buffending", switch = SW, flag = "buffEnding", settingId = "buffEnding", of = { "buffs" }, label = L["Buff running out"],
		tip = L["A long buff shows again when it's about to end, until you recast it."] .. " " .. (ns.isRetail
			and L["Not in fights, PvP matches or Mythic+."] or L["In battlegrounds, only what's on your weapons."]), fields = Kit.List(
			Kit.Slider("buffEndingSeconds", L["When under"], 10, 300, 10, Kit.MinSec, {
				tip = L["A buff has to last at least twice this long to count."] }),
			ns.isForever and Kit.Switch("buffEndingInFights", L["In fights"],
				L["Shows them in fights too."], { inline = true, moment = "combat" }) or nil,
			{ kind = "heading", label = L["Long buffs"] },
			Kit.Slider("buffEndingLongMinutes", L["Lasting"], 1, ns.BUFF_ENDING_ONLY_LIST, 1, function(value)
				return value >= ns.BUFF_ENDING_ONLY_LIST and L["Off"] or L["%s or longer"]:format(Kit.Minutes(value))
			end, { tip = L["A buff's full time, not what's left of it."] }),
			Kit.Switch("buffEndingCastable", L["Only if castable"], L["Leaves out food, flasks and buffs only others can cast."], { inline = true,
				need = function() return (tonumber(DB().buffEndingLongMinutes) or 10) < ns.BUFF_ENDING_ONLY_LIST end }),
			{ kind = "rows", key = "buffEndingAlways", records = { "buffEndingNever", "buffEndingOwn" }, label = L["Your buffs"],
				tip = L["These count however short they are. Off: never."], rows = BuffRows, fields = EndingOwn(), typed = {
					tip = L["A buff's name, or its spell ID."], add = AddBuff,
					open = { get = function() return addOpen.list end, set = function(on)
						OpenToAdd(on and "list" or nil)
						if on then openBuff = nil end
					end },
					suggest = function() return ns.BuffEndingSuggest() end } }) }
	-- (The picture in a fight: just the one, where your buffs' own line leaves them out.)
	ending.fights = function(P, id)
		local db = DB()
		return id == "buffs" and P.facts.combat and db.buffEnding and db.buffEndingInFights and ns.isForever
			and not S.Up(P.rowOf[id], P.facts) or false
	end
	ending.says = function() return L["Under %s"]:format(Kit.MinSec(tonumber(DB().buffEndingSeconds) or 120)) end
	return {
		rows = Kit.List(Kit.Row("buffs"), Kit.Row("buffcollapse")), events = { buff, ending, debuff }, folded = { handleBuffs = "newbuff", buffEndingNever = "buffending" },
	}
end

-- Swing Timer -----------------------------------------------------------------------------------------
Make["HUD:swingtimer"] = function()
	local SW = "handleSwing"
	local className, class = UnitClass("player")
	local offAfter, records = Kit.OffAtZero("swingHideAfter", 5)
	-- (Its switch held the bars' own settings too.)
	local function Held(key, label, tip) return Kit.Switch(key, label, tip, Kit.Under(key, SW)) end
	return {
		open = "swing",
		rows = Kit.List(Kit.Row("swing", { fields = {
			Held("swingSmartShow", L["Only the weapons you're using"], L["Shows only the bars for the weapons you're attacking with."]),
			Kit.Slider("swingHideAfter", L["Fade out after"], 0, 30, 1, Kit.Zero(L["Off"], Kit.Seconds), { off = offAfter, records = records,
				need = Kit.Get("swingSmartShow", SW), tip = L["How long a bar stays after you stop attacking."] }),
			Held("swingHideOffHand", L["Hide the off-hand bar"], L["Never show the off-hand swing timer, dual wielding or not."]),
			Held("swingRangedOnTop" .. class, L["Ranged bar on top for %s"]:format(className), L["Puts the ranged bar on top for this class."]),
		} })),
		folded = { handleSwing = "swing" },
	}
end

-- The pages themselves --------------------------------------------------------------------------------
-- (Each a canvas of its own, its body made at the first opening. The left list's names and icons: Options.lua's HUBS.)
local ORDER = { "HUD:units", "HUD:prd", "HUD:party", "HUD:bars", "Gamepad", "HUD:buffs", "HUD:swingtimer", "HUD:chat",
	"HUD:minimap", "HUD:quests", "HUD:combat", "HUD:interface", "Nameplates", "Mouseover groups", "Tooltips", "Cursor Hide" }
-- Their titles and switches, known before their tables are made.
local PAGES = {
	["HUD:units"] = { L["Unit Frames"], { "showInUnits", "showInPlayerCast", "showInHighlight" }, "Unit Style" },
	["HUD:prd"] = { L["Personal Resources"], { "showInPrd" }, "Personal Style" },
	["HUD:party"] = { L["Party & Raid"], { "showInParty", "showInRaid" }, "Raid Style" },
	["HUD:bars"] = { L["Action Bars"], { "showInBars" }, "Action Style" },
	["Gamepad"] = { L["Gamepad Frames"], { "handleGamepad" } },
	["HUD:buffs"] = { L["Buffs & Debuffs"], { "showInBuffs" } },
	["HUD:swingtimer"] = { L["Swing Timer"], { "showInSwing" } },
	["HUD:chat"] = { L["Chat"], { "showInChat" }, "Chat Style" },
	["HUD:minimap"] = { L["Minimap"], { "showInMinimap" }, "Minimap Style" },
	["HUD:quests"] = { L["Objective Tracker"], { "showInQuests" } },
	["HUD:combat"] = { L["Timers"], { "showInTimers" } },
	["HUD:interface"] = { L["Menus & Info"], { "showInInterface" } },
	-- (Two switches, each over its column: UI/ShowHeads.lua.)
	-- (Two looks, one Style button with a list: both links side by side lost one in French and German, 2026-12-30.)
	["Nameplates"] = { L["Nameplates & Names"], nil, picks = { { "Nameplate Style", L["Nameplates"] }, { "Name Style", L["Names"] } } },
	-- (UI/ShowMouse.lua.)
	["Mouseover groups"] = { L["Mouseover"], { "mouseover" }, tip = L["Pointing at a faded frame shows it, along with the other frames in its groups."] },
	["Tooltips"] = { L["Tooltips"], { "handleTooltips" }, "Tooltip Style", tip = L["Turns tooltip hiding in CineMode on or off."] },
	["Cursor Hide"] = { L["Cursor"], { "cursorHide" }, tip = L["Hides your cursor once the mouse is still, in the cameras you pick."],
		showsOff = true, -- (off, the page itself, paler: no card over it. Its switch's first yes: UI/CursorHide.lua)
		apply = function(on) ns.SayCursorHide(on) end },
}
ns.SHOW_PAGES = PAGES
ns.OnLanguage(function()
	for _, how in pairs(PAGES) do
		how[1], how.tip = L[how[1]], how.tip and L[how.tip]
		for _, pick in ipairs(how.picks or {}) do pick[2] = L[pick[2]] end
	end
end)
-- The quiet way to a page's look, at the right of its top line (the left list has it too). picks: its looks, each
-- { page, words }; more than one: a small arrow, and a click lists them. Cost: made with the page, the list on a click.
function Kit.GoldLink(kit, content, picks)
	local link = CreateFrame("Button", nil, content)
	local many = #picks > 1
	link.words = kit.Label(link, "GameFontHighlight", L["Style"] .. (many and "" or " >"))
	link.words:SetPoint("LEFT", 3, 0)
	local wide = math.ceil(link.words:GetStringWidth()) + 6
	if many then
		link.arrow = link:CreateTexture(nil, "ARTWORK")
		link.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
		link.arrow:SetRotation(-math.pi / 2)
		link.arrow:SetSize(11, 11)
		link.arrow:SetPoint("RIGHT", -2, 0)
		wide = wide + 14
	end
	link:SetSize(wide, 20)
	link:Hide() -- (put in the top line, left of the dots: Options.lua's PlaceStar)
	local function Paint(r, g, b)
		link.words:SetTextColor(r, g, b)
		if link.arrow then link.arrow:SetVertexColor(r, g, b) end
	end
	Paint(0.79, 0.73, 0.42)
	link:SetScript("OnEnter", function() Paint(1, 0.82, 0) end)
	link:SetScript("OnLeave", function() Paint(0.79, 0.73, 0.42) end)
	-- The looks this client and the loaded parts have.
	function link.Picks()
		local here = {}
		for _, pick in ipairs(picks) do
			if not ns.PageMade or ns.PageMade(pick[1]) then here[#here + 1] = pick end
		end
		return here
	end
	link:SetScript("OnClick", function(self)
		local here = link.Picks()
		if #here < 2 or not (MenuUtil and MenuUtil.CreateContextMenu) then
			if here[1] then ns.OpenOptions(here[1][1]) end
			return
		end
		link.menu = ns.ContextMenu(self, function(_, root) -- (kept: the tests')
			for _, pick in ipairs(here) do
				local entry = root:CreateButton(pick[2], function() ns.OpenOptions(pick[1]) end)
				if entry and entry.SetResponse and MenuResponse then entry:SetResponse(MenuResponse.Close) end
			end
		end)
	end)
	link.searchSkip, link.picks = true, picks
	link.words.searchSkip = true
	content.lookLink = link
end
-- A page's canvas, its title, switch and its way to its look. make(content): its body, on the first opening.
function Kit.Page(kit, name, how, make)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", how[1])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle, content.showsOff = spot, title, how.showsOff
	local sections = how[2]
	local flips = sections and sections[1] -- (the section its switch stands on now)
	local switch = sections and kit.PageSwitch(content, sections[1], L["Enable Page"], how.tip or L["CineMode hides this page's frames, and shows them as each line says."],
		title, function(value)
			if #sections > 1 then S.SetPage({ name = name, sections = sections }, value, flips) end
			if how.apply then how.apply(value) end
		end)
	if how.picks or how[3] then Kit.GoldLink(kit, content, how.picks or { { how[3], L["Style"] } }) end
	ns.LazyPageBody(canvas, name, function() make(canvas, content) end)
	-- (More than one section behind its switch: it reads on while any is, by the first that's on.)
	if sections and #sections > 1 then
		local function KeyNow()
			local db = DB()
			flips = sections[1]
			for _, each in ipairs(sections) do
				if db[each] ~= false then flips = each break end
			end
			return flips
		end
		ns.sectionKeys[switch] = KeyNow
		canvas:HookScript("OnShow", function()
			if ns.SetPageSwitchKey then ns.SetPageSwitchKey(content, KeyNow(), switch) end
		end)
	end
	canvas:Hide()
	kit.RegisterSubpage(canvas, name, how[1])
	return canvas, content
end
-- Whether this client has a frame for the page (Gamepad: its frames are WoW Forever's gamepad mode's).
local function Has(name, sections)
	if not sections then return true end
	if name == "Cursor Hide" then return ns.cursorKit ~= nil end -- (UI/CursorHide.lua)
	if name:find("^HUD:") == nil and name ~= "Gamepad" then return true end
	if name == "Gamepad" then return C_GamePad ~= nil and not ns.isRetail end
	for _, item in ipairs(ns.COMBAT_SHOW) do
		local switch = ns.SHOW_IN_SWITCH[item.page or false]
		if switch and ns.OptionAvailable(item) and not item.key:find("^addon:") then
			for _, section in ipairs(sections) do if section == switch then return true end end
		end
	end
	return false
end
-- A page's old tab asked for by its name (ns.MOVED_PAGES has the page it's on now): the line that has what it showed, open
-- as the page shows. (kept: for a page not made yet, ns.ShowPage's end.)
local OLD = { ["Personal Resources"] = { "HUD:units", "player" }, ["PRD Keep Up"] = { "HUD:prd", "prd" },
	["Group Reveal"] = { "HUD:party", "groupchange" }, ["HUD:raid"] = { "HUD:party", "raidplayers" },
	["Minimap"] = { "HUD:minimap", "reveal" }, ["Quest tracker"] = { "HUD:quests", "questupdate" },
	["Quest QoL"] = { "HUD:quests", "questSearchBox" }, ["Chat"] = { "HUD:chat", "chatpeek" },
	["Timers"] = { "HUD:combat", "stopwatch" }, ["Buffs/debuffs"] = { "HUD:buffs", "newbuff" },
	["Info bars"] = { "HUD:interface", "xp" }, ["Error Messages"] = { "HUD:interface", "errors" },
	["Swing timer"] = { "HUD:swingtimer", "swing" }, ["Plate Icons"] = { "Nameplates", "plateicons" } }
function ns.ShowPageOfOld(name) return OLD[name] and OLD[name][1] end
function ns.ShowOldPage(name)
	local old = OLD[name]
	if not old then return end
	local P = ns.showPages and ns.showPages[old[1]]
	local line = P and P.lineOf[old[2]]
	if line then P.Open(line, true) elseif not P then Kit.openAt = old end
end
function ns.CreateShowPages(kit)
	for _, name in ipairs(ORDER) do
		local how = PAGES[name]
		if Make[name] and how and Has(name, how[2]) then
			Kit.Page(kit, name, how, function(canvas, content)
				local page = Make[name](kit)
				page.name, page.sections = name, how[2]
				page.picture = ns.ShowScenes and ns.ShowScenes[name]
				ns.ShowPage(kit, canvas, content, page)
			end)
		end
	end
end

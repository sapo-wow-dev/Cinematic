-- Cinematic: Interface > Cooldown Manager, one page (the mock the user OK'd 2026-12-25,
-- Tools/cooldowns-three-ways-mock.src.html, look C): the scenes on top, your bars under them as they'd show there; an icon,
-- a bar or a line clicked opens its few settings in the same place, with Back. In place of the icon's Show, CDM, Settings and
-- Style tabs. Style left out: those stay (Options.lua's CreateCooldownPanel).
-- What it sets: UI/CooldownGrid.lua's functions (modes, When ready, looks), CooldownRules.lua (scenes), CooldownMissing.lua
-- (buffs that count as one), the looks' keys (CooldownRing.lua, CooldownBoth.lua) and GridRows.lua's lists (Show in).
-- Cost: made the first time it's opened. While it shows: ten times a second, the sample icons' numbers and drains (their
-- swipes are the game's); each frame only while a flash is shown. Hidden: nothing.
local ADDON_NAME, ns = ...
ns.Module("style", function()
local K = ns.RowKit
if not K then return end
local L, Studio, C = ns.L, ns.Studio, ns.Studio.C
local LOOK, Text, Same = ns.LOOK_C, K.Text, K.Same
local WIDTH, HIGH, STRIP, STAGE = K.WIDTH, 33, 33, 202
local PAGE = "Cooldown Manager"
local AMBER = { 0.88, 0.65, 0.29 }
local CLEAR = { 0, 0, 0, 0 }
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
local P = { PAGE = PAGE, stack = { { t = "home" } }, sel = {}, scene = 0, pages = {}, items = {}, bars = {} }
ns.cooldownPage = P

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local BARS = { "essential", "utility", "buffs", "bars" }
local NAMES = { essential = "Essentials", utility = "Utility", buffs = "Buffs", bars = "Bars", other = "Other", otherbuffs = "Other" }
local BUFF = { buffs = true, bars = true, otherbuffs = true }
local ROW_KEY = { essential = "cooldowns", utility = "cooldownsutility", buffs = "cooldownsbuffs", bars = "cooldownsbars" }
local SIZE = { essential = 50, utility = 30, buffs = 40, bars = 30, other = 40, otherbuffs = 40 }
local MODES = { "always", "ready", "recharge", "proc", "missing", "never" }
local BUFF_MODES = { "always", "combat", "quiet", "missing", "missingeach", "hidden" }
local GONE = { never = true, hidden = true }
local OPTS = { KeyGet = ns.StyleKeyGet, KeyPut = ns.StyleKeyPut }

-- What's yours -----------------------------------------------------------------------------------------------
-- An item: { tab, id (nil: the bar itself), uid }. Its settings' key: a buff that counts as one with others, their first's.
local function IsBar(item) return item.id == nil end
local function IsBuff(item) return BUFF[item.tab] == true end
local function IsOther(item) return item.tab == "other" or item.tab == "otherbuffs" end
local function Kind(item) return IsBar(item) and "group" or IsBuff(item) and "buff" or "spell" end
local function Key(item)
	if IsBar(item) then return item.tab end
	return IsBuff(item) and ns.CooldownBuffKey(item.id) or item.id
end
local function GetName(id) return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or (GetSpellInfo(id)) end
local function GetTexture(id) return (C_Spell and C_Spell.GetSpellTexture or GetSpellTexture)(id) end
local function NameOf(item)
	if IsBar(item) then return L[NAMES[item.tab]] end
	local ok, name = pcall(GetName, item.id)
	return ok and type(name) == "string" and name or tostring(item.id)
end
local function Off(tab) return ns.CdmTabOff and ns.CdmTabOff(tab) and true or false end
-- The spell icons' own switch (the old page's Enable Page): off, only Show in and the icons' shape are left.
local function IconsOn() return ns.PageOn("handleCooldowns") end
local function Aura(item) return not IsBar(item) and not IsBuff(item) and ns.CooldownSpellAura and ns.CooldownSpellAura(item.id) ~= nil end
local function Rings(item) return item.tab == "buffs" and (IsBar(item) or ns.CooldownRingFits and ns.CooldownRingFits(item.id)) and true or false end
-- (Its own cooldown, seconds; 0: none, or not readable now.)
local function CdOf(item)
	if not GetSpellBaseCooldown then return 0 end
	local ok, ms = pcall(GetSpellBaseCooldown, item.id)
	if not ok or type(ms) ~= "number" or issecretvalue and issecretvalue(ms) then return 0 end
	return ms / 1000
end
local function Members(item) return not IsBar(item) and IsBuff(item) and ns.CooldownBuffMembers(Key(item)) or nil end

-- (The Cooldown Manager's own, then those with a setting that aren't in it now: Options.lua's page before, ListSpells.)
local SPELL_TABLES = { "cooldownReadyOnly", "cooldownRechargeOnly", "cooldownProcOnly", "cooldownMissingOnly", "cooldownNeverShow",
	"cooldownAlwaysShow", "cooldownSpellCells", "cooldownNeedsPower", "cooldownEarlyOn", "cooldownReadyEarly", "cooldownReadyAnyTime",
	"cooldownFlashReady", "cooldownRowSettings" }
local BUFF_TABLES = { "cooldownBuffMode", "cooldownBuffCells" }
function P.List()
	if ns.CooldownKeysToBase then ns.CooldownKeysToBase() end
	local db = DB()
	wipe(P.items)
	for _, tab in ipairs(BARS) do
		P.bars[tab] = {}
		P.items[tab] = { tab = tab, uid = tab }
	end
	P.bars.other = {}
	local listed = { spell = {}, buff = {} }
	local function Add(tab, id, list)
		local item = { tab = tab, id = id, uid = tab .. ":" .. id }
		P.items[item.uid] = item
		list[#list + 1] = item
	end
	for _, spell in ipairs(ns.CooldownManagerSpells()) do
		if P.bars[spell.group] then
			listed[BUFF[spell.group] and "buff" or "spell"][spell.id] = true
			Add(spell.group, spell.id, P.bars[spell.group])
		end
	end
	local Yours = ns.CooldownSpellIsYours or function() return true end
	for _, set in ipairs({ { "other", "spell", SPELL_TABLES }, { "otherbuffs", "buff", BUFF_TABLES } }) do
		local seen, missing = listed[set[2]], {}
		for _, name in ipairs(set[3]) do
			for id in pairs(type(db[name]) == "table" and db[name] or {}) do
				-- (The rows' looks are one table for spells and buffs: listed either way, it isn't missing.)
				if type(id) == "number" and not seen[id] and not (name == "cooldownRowSettings" and listed.buff[id]) and Yours(id) then
					seen[id] = true
					missing[#missing + 1] = id
				end
			end
		end
		table.sort(missing)
		for _, id in ipairs(missing) do Add(set[1], id, P.bars.other) end
	end
	local ok, keys = pcall(ns.ReadSpellKeys or function() end)
	P.keyOf = ok and type(keys) == "table" and keys or {}
	for i = #P.sel, 1, -1 do
		if not P.items[P.sel[i].uid] then table.remove(P.sel, i) else P.sel[i] = P.items[P.sel[i].uid] end
	end
end

-- The looks ----------------------------------------------------------------------------------------------------
-- Which of the old Style page's three tabs a look was on: its switch still counts (CooldownRing.lua).
local TAB_KEYS = {
	{ "cdmRingStyle", "cdmRingScale", "cdmRingTrack", "cdmRingColor", "cdmRingR", "cdmRingG", "cdmRingB", "cdmGradFullR", "cdmGradFullG",
		"cdmGradFullB", "cdmGradEmptyR", "cdmGradEmptyG", "cdmGradEmptyB", "cdmAmountX", "cdmAmountY", "cdmAmountSize" },
	{ "cdmIconShape" },
	{ "cdmBothLook", "cdmBothPips", "cdmBothColor", "cdmBothR", "cdmBothG", "cdmBothB", "cdmBothTrack" },
}
local TAB_OF = {}
for n, keys in ipairs(TAB_KEYS) do for _, key in ipairs(keys) do TAB_OF[key] = n end end
local FLASH_KEYS = { "cooldownFlash", "cooldownFlashGlow", "cooldownFlashGrow", "cooldownFlashBorder", "cooldownFlashR", "cooldownFlashG",
	"cooldownFlashB", "cooldownFlashTime" }
local function TabKey(n) return ("tabOn:%s:%d"):format(ns.CDM_STYLE_TABS, n) end
local function Styled() return ns.StyleOn(nil, DB()) end -- (Style itself on: off, no look counts)
-- What counts now: a look that's off reads its default.
local function V(key)
	local n = TAB_OF[key]
	if n then return ns.StyleLook("cdmStyle", not ns.CdmStyleTabOn(n))[key] end
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
-- (With what's pointed at, P.try, in place of its own: the stage alone.)
local drawn = setmetatable({}, { __index = function(_, key)
	local try = P.try
	if try and try[key] ~= nil then return try[key] end
	return V(key)
end })
-- A look changed: with its old tab off, that's turned on too, and what else would come back with it set to what shows now,
-- so only what's picked changes.
local function Opened(list)
	local n
	for _, write in ipairs(list) do n = n or TAB_OF[write[1]] end
	if not n then return list end
	local page, tab = ns.StyleOn("cdmStyle", DB()), ns.CdmStyleTabOn(n)
	if page and tab then return list end
	local mine, out = {}, {}
	for _, write in ipairs(list) do mine[write[1]] = true end
	for i, keys in ipairs(TAB_KEYS) do
		if i == n or not page and ns.CdmStyleTabOn(i) then
			for _, key in ipairs(keys) do if not mine[key] then out[#out + 1] = { key, V(key) } end end
		end
	end
	out[#out + 1] = { "cdmStyle", true }
	if not tab then out[#out + 1] = { TabKey(n), true } end
	for _, write in ipairs(list) do out[#out + 1] = write end
	return out
end

-- One change: one Undo step ---------------------------------------------------------------------------------------
local TABLES = { "cooldownReadyOnly", "cooldownReadyEarly", "cooldownEarlyOn", "cooldownRechargeOnly", "cooldownNeedsPower",
	"cooldownReadyAnyTime", "cooldownGroupDefaults", "cooldownProcOnly", "cooldownMissingOnly", "cooldownAlwaysShow", "cooldownNeverShow",
	"cooldownBuffMode", "cooldownBuffGroups", "cooldownFlashReady", "cooldownPlaceGroups", "cooldownSpellCells", "cooldownBuffCells",
	"cooldownGroupCells", "cooldownRowSettings", "cooldownGroupNextId", "cooldownSmartDefaults", "cooldownWhileRecharging",
	"cooldownAfterCombat", "cooldownUtilityWhileRecharging", "cooldownUtilityAfterCombat", "cooldownStacks" }
local SHOW_TABLES = { "cineShow", "calmShow", "quietShow", "camShow", "rowFollow", "frameRules", "rowHiddenAlpha" }
for _, column in ipairs(ns.FRAME_COLUMNS or {}) do if column[3] ~= "cineShow" then SHOW_TABLES[#SHOW_TABLES + 1] = column[3] end end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, each in pairs(value) do copy[key] = Copy(each) end
	return copy
end
local function Equal(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, each in pairs(a) do if not Equal(each, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function Apply()
	if ns.readyPace then ns.readyPace.due = true end
	for _, name in ipairs({ "CooldownRuleFactsStale", "ApplyCooldownNumbers", "ApplyCooldownKeybinds", "ApplyCooldownRing", "ApplyCooldownBoth",
		"ApplyCooldownTicks", "ApplyCooldownStacks", "WakeCooldownFlash", "BumpSettings" }) do
		if ns[name] then ns[name]() end
	end
end
local quiet = false -- (our own change: drawn once, not again by the page's refresh)
local function Step(words, list)
	quiet = true
	Studio.Apply(Studio.frames.cdm, L[PAGE] .. ns.DOT .. words, list)
	quiet = false
	Apply()
	P.Draw()
end
local function Write(words, list) Step(words, Opened(list)) end
-- The tables as they are, then what fn did to them as one step. A table is put back whole, a new one each time (the
-- readers know a swapped table: a profile's).
local function Begin(show)
	local before = {}
	for _, name in ipairs(show and SHOW_TABLES or TABLES) do before[name] = { Copy(DB()[name]) } end
	return before
end
local function Commit(words, before)
	local list = {}
	for name, box in pairs(before) do
		local was, now = { box[1] }, { Copy(DB()[name]) }
		if not Equal(was[1], now[1]) then
			local at = was
			list[#list + 1] = { { get = function() return at end, set = function(to)
				at = to
				DB()[name] = Copy(to[1])
			end }, now }
		end
	end
	if #list == 0 then return P.Draw() end
	Step(words, list)
end
local function Do(words, fn, show)
	local before = Begin(show)
	fn()
	Commit(words, before)
end
P.Write, P.Do = Write, Do
local function Undoable()
	local last = Studio.CanUndo()
	return last ~= nil and last:find(L[PAGE] .. ns.DOT, 1, true) == 1
end
function P.Undo()
	if not Undoable() then return end
	quiet = true
	Studio.Undo()
	quiet = false
	Apply()
	if P.scene ~= 0 and not ns.CooldownPlaceGroup(P.scene) then
		P.scene = 0
		if P.View().t == "scene" then return P.Home() end
	end
	P.List()
	if P.View().t == "sel" and #P.sel == 0 then return P.Home() end
	P.Draw()
end

-- What's picked: when it shows ---------------------------------------------------------------------------------------
local function ModeOf(item, scene)
	if Off(item.tab) then return "always", false end
	scene = scene or P.scene
	if scene ~= 0 then return ns.CooldownGridCell(Kind(item), Key(item), item.tab, scene) end
	local mode, own = ns.CooldownOtherwise(Kind(item), Key(item), item.tab)
	return mode, own and true or false
end
local function SetMode(item, mode, scene)
	scene = scene or P.scene
	if scene ~= 0 then ns.SetCooldownCell(Kind(item), Key(item), scene, mode)
	else ns.CooldownSetOtherwise(Kind(item), Key(item), item.tab, mode) end
end
local function ModeWords(mode) return ns.COOLDOWN_SHORT_MODE[mode] or L["Always"] end
-- (What all the picked have: the value, or nil while they differ.)
local function All(fn)
	local first
	for i, item in ipairs(P.sel) do
		local value = fn(item)
		if i == 1 then first = value elseif value ~= first then return nil end
	end
	return first
end
local function Any(fn)
	for _, item in ipairs(P.sel) do if fn(item) then return true end end
	return false
end
local function Every(fn)
	for _, item in ipairs(P.sel) do if not fn(item) then return false end end
	return true
end
-- When ready's parts: own when they're not as the bar's.
local PART = { power = 1, early = 3, anyTime = 4 }
local function PartOf(item, part)
	local power, on, early, anyTime = ns.CooldownReadyParts(Kind(item), Key(item), item.tab)
	if part == "early" then return on == false and 0 or early or nil end
	if part == "power" then return power and true or false end
	return anyTime and true or false
end
local function BarPart(item, part) return PartOf(P.items[item.tab] or { tab = item.tab, uid = item.tab }, part) end
local function PartOwn(item, part)
	if IsBar(item) then
		local set = DB().cooldownGroupDefaults[item.tab]
		return set ~= nil and set[part] ~= nil
	end
	return PartOf(item, part) ~= BarPart(item, part)
end
local function SetPart(item, part, value) ns.CooldownSetReadyPart(Kind(item), Key(item), item.tab, part, value) end
P.PART = PART

-- Buffs that count as one: their settings are under the first's.
local function Settle(id) -- (alone again: nothing left to tell apart)
	local db = DB()
	if ns.CooldownBuffLead(id) then return end
	if db.cooldownBuffMode[id] == "missingeach" then db.cooldownBuffMode[id] = "missing" end
	for scene, mode in pairs(ns.CooldownCellsOf("buff", id) or {}) do
		if mode == "missingeach" then ns.SetCooldownCell("buff", id, scene, "missing") end
	end
end
local function Group(ids, from)
	local lead = ns.SetCooldownBuffGroup(ids)
	if not lead or lead == from then return end
	local db = DB()
	db.cooldownBuffMode[lead] = db.cooldownBuffMode[from]
	ns.SetCooldownCells("buff", lead, Copy(ns.CooldownCellsOf("buff", from) or {}))
	for _, what in ipairs({ "numbers", "ring", "ringAmount", "ticks" }) do ns.SetCooldownRow(lead, what, ns.CooldownRowOwn(from, what)) end
end
local function Leave(id)
	local lead = ns.CooldownBuffLead(id)
	if not lead then return end
	local rest = {}
	for _, member in ipairs(ns.CooldownBuffMembers(lead)) do if member ~= id then rest[#rest + 1] = member end end
	ns.UngroupCooldownBuff(lead)
	if #rest > 1 then Group(rest, lead) else Settle(rest[1]) end
	Settle(id)
end
local function Has(list, id)
	for _, each in ipairs(list or {}) do if each == id then return true end end
	return false
end
local function Pair(item, id) -- (id counted with item, or no more)
	local lead, members = Key(item), Copy(Members(item) or { item.id })
	if Has(members, id) then return Leave(id) end
	Leave(id)
	members[#members + 1] = id
	ns.UngroupCooldownBuff(lead)
	Group(members, lead)
end

-- What's picked: its looks -------------------------------------------------------------------------------------------
local function LookOf(item, what)
	local own, base = ns.CooldownLookGet(what, Kind(item), Key(item), item.tab, OPTS)
	if own ~= nil then return own end
	return base
end
local function LookOwn(item, what)
	if what == "stayUp" or what == "stacks" then return LookOf(item, what) ~= (what == "stacks" and ns.DEFAULTS.cooldownStacks or what == "stayUp" and "off") end
	if not IsBar(item) then return ns.CooldownLookGet(what, Kind(item), Key(item), item.tab, OPTS) ~= nil end
	local set = DB().cooldownGroupDefaults[item.tab]
	if what == "flash" or what == "center" then return set ~= nil and set[what] ~= nil end
	return ns.CooldownRowOwn(item.tab, what) ~= nil
end
local function SetLook(item, what, value)
	if value == nil then
		if what == "stayUp" then value = "off" elseif what == "stacks" then value = ns.DEFAULTS.cooldownStacks end
		if IsBar(item) and (what == "flash" or what == "center") then
			local set = DB().cooldownGroupDefaults[item.tab]
			if set then set[what] = nil end
			return
		end
	end
	ns.CooldownLookSet(what, Kind(item), Key(item), value, OPTS)
end
local function RingOn(item)
	local value = LookOf(item, "ring")
	return value ~= nil and value ~= "off" and value ~= false
end

-- Copy and paste.
local COPIED = { "numbers", "keybinds", "notBuff", "ring", "ringAmount", "ticks" }
local function CopyItem(item)
	local db, key = DB(), Key(item)
	local mode, own = ns.CooldownOtherwise(Kind(item), key, item.tab)
	local clip = { uid = item.uid, name = NameOf(item), kind = Kind(item), cells = Copy(ns.CooldownCellsOf(Kind(item), key) or {}), look = {},
		mode = own and mode or nil }
	for _, what in ipairs(COPIED) do clip.look[what] = ns.CooldownRowOwn(key, what) end
	if clip.kind == "spell" then
		clip.flash = db.cooldownFlashReady[key]
		local at = ns.CooldownOwnReadyKey(key)
		clip.parts = at and { db.cooldownNeedsPower[at], db.cooldownEarlyOn[at], db.cooldownReadyEarly[at], db.cooldownReadyAnyTime[at] }
	end
	P.clip = clip
end
local function PasteOn(item)
	local clip, db, key = P.clip, DB(), Key(item)
	local function Fits(mode)
		if mode == "missingeach" and not Members(item) then return "missing" end
		if mode == "missing" and clip.kind == "spell" and not Aura(item) then return nil end
		return mode
	end
	local cells = {}
	for id, mode in pairs(clip.cells) do if ns.CooldownPlaceGroup(id) then cells[id] = Fits(mode) end end
	ns.SetCooldownCells(clip.kind, key, cells)
	if clip.kind == "spell" then
		local at = ns.CooldownOwnReadyKey(key) or key
		local parts = clip.parts or {}
		for i, name in ipairs({ "cooldownNeedsPower", "cooldownEarlyOn", "cooldownReadyEarly", "cooldownReadyAnyTime" }) do
			db[name][at] = nil
			db[name][key] = parts[i]
		end
		db.cooldownFlashReady[key] = clip.flash
	end
	ns.CooldownSetOtherwise(clip.kind, key, item.tab, Fits(clip.mode))
	for _, what in ipairs(COPIED) do
		local value = clip.look[what]
		if (what == "ring" or what == "ringAmount") and not Rings(item) then value = nil end
		if clip.kind == "spell" and not Aura(item) and (what == "ticks" or value == "both") then value = nil end
		ns.SetCooldownRow(key, what, value)
	end
end

-- Going round ----------------------------------------------------------------------------------------------------------
function P.View() return P.stack[#P.stack] end
local LOOK_OF = { icons = "icons", drain = "drain", gradient = "drain", amount = "drain", both = "both", flash = "flash" }
local KeysOn, KeysOff = function() end, function() end
local function Fresh()
	C.CloseList()
	P.try, P.hot, P.sure = nil, nil, nil
end
local function Moved()
	if #P.stack > 1 then KeysOn() else KeysOff() end
	P.Draw()
end
function P.Go(t, id)
	Fresh()
	P.stack[#P.stack + 1] = { t = t, id = id }
	Moved()
end
function P.Home()
	Fresh()
	P.stack = { { t = "home" } }
	wipe(P.sel)
	Moved()
end
function P.Back()
	if #P.stack < 2 then return end
	Fresh()
	P.stack[#P.stack] = nil
	local t = P.View().t
	if t == "home" or t == "other" then wipe(P.sel) end
	Moved()
end
-- A click picks one; another of the same kind goes with it, or off again.
function P.Pick(uid)
	local item, first = P.items[uid], P.sel[1]
	if not item then return end
	if P.View().t == "sel" and first then
		if not IsBar(item) and not IsBar(first) and IsBuff(item) == IsBuff(first) and not IsOther(first) then
			local at
			for i, each in ipairs(P.sel) do if each == item then at = i end end
			if at then table.remove(P.sel, at) else P.sel[#P.sel + 1] = item end
			if #P.sel == 0 then return P.Home() end
			Fresh()
			return P.Draw()
		elseif #P.sel == 1 and first == item then
			return P.Home()
		end
	end
	local under = P.View().t == "other"
	wipe(P.sel)
	P.sel[1] = item
	P.stack = under and { { t = "home" }, { t = "other" } } or { { t = "home" } }
	P.Go("sel")
end
function P.PickScene(id)
	P.scene = id
	if P.View().t == "scene" then return P.Home() end
	P.Draw()
end

-- Small parts ------------------------------------------------------------------------------------------------------------
local function Edge(frame, inset, color, thick)
	local edge = CreateFrame("Frame", nil, frame)
	edge:EnableMouse(false)
	for i = 0, (thick or 1) - 1 do
		local box = i == 0 and edge or CreateFrame("Frame", nil, edge)
		box:SetPoint("TOPLEFT", frame, "TOPLEFT", -inset - i, inset + i)
		box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", inset + i, -inset - i)
		box:EnableMouse(false)
		ns.RoundBox(box, CLEAR, color, 7)
	end
	edge:Hide()
	return edge
end
-- A mode's small picture (Media/make_cdm_icons.py's strip).
local ICON_AT = { always = 0, ready = 1, recharge = 2, proc = 3, never = 4, hidden = 4, combat = 5, quiet = 6, missing = 8, missingeach = 8 }
local function Mark(parent, size)
	local t = parent:CreateTexture(nil, "OVERLAY")
	t:SetTexture(ART .. "CdmIcons")
	t:SetSize(size, size)
	function t:Mode(mode, own, faint)
		local at, color = ICON_AT[mode] or 0, ns.COOLDOWN_MODE_COLOR[mode] or ns.COOLDOWN_MODE_COLOR.always
		self:SetTexCoord(at / 16, (at + 1) / 16, 0, 1)
		self:SetVertexColor(color[1], color[2], color[3], own and 1 or faint or 0.45)
	end
	return t
end
-- A round-ended button: chips and the head's.
local GREEN, GREEN_EDGE = { 0.23, 0.57, 0.31 }, { 0.38, 0.73, 0.45 }
local function Chip(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(25)
	b.words = Text(b, K.WORD_FONT, "", "CENTER", 0, LOOK.SOFT)
	function b:Paint(hover)
		local on = self.on
		local fill = self.plain and CLEAR or on and (self.green and GREEN or { 0.23, 0.23, 0.25 }) or self.dark and { 0.06, 0.06, 0.07 } or LOOK.RAISED
		local edge = self.plain and CLEAR or on and (self.green and GREEN_EDGE or { 0.66, 0.66, 0.68 }) or { 0.3, 0.3, 0.32 }
		ns.RoundBox(self, fill, edge, 12)
		local color = self.color or (self.plain or hover) and LOOK.GOLD or on and { 1, 1, 1 } or LOOK.SOFT
		if hover and self.plain then color = { 1, 1, 1 } end
		self.words:SetTextColor(color[1], color[2], color[3])
	end
	function b:Set(words, on, pad, most)
		self.on = on and true or false
		self.words:SetWidth(0)
		self.words:SetText(words)
		local wide = self.words:GetStringWidth() + 2 * (pad or 13)
		if most and wide > most then
			self.words:SetWidth(math.max(1, most - 2 * (pad or 13)))
			wide = most
		end
		self:SetWidth(wide)
		self:Paint()
		self:Show()
		return wide
	end
	b:SetScript("OnEnter", function(self)
		self:Paint(true)
		if self.tip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function(self) self:Paint() GameTooltip:Hide() end)
	b:SetScript("OnClick", onClick)
	return b
end
-- A box to type in: saved on Enter or as it's left.
local function Input(parent, width, most, onSave)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(width, 23)
	e:SetAutoFocus(false)
	e:SetMaxLetters(most)
	e:SetFontObject(K.WORD_FONT)
	e:SetTextInsets(8, 8, 0, 0)
	ns.RoundBox(e, { 0.06, 0.06, 0.07 }, { 0.28, 0.28, 0.3 }, 6)
	e.ghost = Text(e, "GameFontDisable", "", "CENTER", 0)
	function e:Show1(text)
		if self:HasFocus() then return end
		self.was = text or ""
		self:SetText(self.was)
		self.ghost:SetShown(self.was == "")
	end
	e:SetScript("OnEscapePressed", function(self) self:SetText(self.was or "") self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEditFocusGained", function(self) self.ghost:Hide() end)
	e:SetScript("OnEditFocusLost", function(self)
		local text = self:GetText() or ""
		self.ghost:SetShown(text == "")
		if text ~= (self.was or "") then onSave(text) end
	end)
	return e
end
-- Chips in rows, the last at the right edge. Gives how high they are.
local function LayChips(frame, chips, count, right, room)
	local lines, x = { {} }, 0
	for i = 1, count do
		local w = chips[i]:GetWidth()
		if x > 0 and x + w > room then lines[#lines + 1], x = {}, 0 end
		table.insert(lines[#lines], chips[i])
		x = x + w + 5
	end
	for n, line in ipairs(lines) do
		local at = right
		for i = #line, 1, -1 do
			line[i]:ClearAllPoints()
			line[i]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -at, -8 - (n - 1) * 29)
			at = at + line[i]:GetWidth() + 5
		end
	end
	return 16 + #lines * 29 - 4
end

-- An icon as the Cooldown Manager's ----------------------------------------------------------------------------------------
local GAME_MASK, GAME_SHADE, GAME_SWIPE = "UI-HUD-CoolDownManager-Mask", "UI-HUD-CoolDownManager-IconOverlay",
	"Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"
local SHADE_OUT = { [50] = { 9, 8 }, [40] = { 8, 7 }, [30] = { 6, 5 } }
local function Atlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false end
local born
local function Now() return GetTime() - (born or 0) end
local function Shape(face, pick)
	local mask, ring, swipe = ns.CooldownShapeArt(pick)
	face.ringArt = ring
	if face.shaped == (mask or "game") then return end
	face.shaped = mask or "game"
	if mask then
		face.mask:SetTexture(mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	elseif Atlas(GAME_MASK) then
		face.mask:SetAtlas(GAME_MASK)
	else
		face.mask:SetTexture("Interface\\Buttons\\WHITE8X8")
	end
	local trim = mask and 0.07 or 0
	face.Icon:SetTexCoord(trim, 1 - trim, trim, 1 - trim)
	if face.shade then face.shade:SetShown(not mask and Atlas(GAME_SHADE)) end
	if face.cd then face.cd:SetSwipeTexture(mask and (swipe or mask) or Atlas(GAME_MASK) and GAME_SWIPE or "Interface\\Buttons\\WHITE8X8") end
end
local function Face(parent, S)
	local face = CreateFrame("Frame", nil, parent)
	face:SetSize(S, S)
	face:EnableMouse(false)
	face.S = S
	face.Icon = face:CreateTexture(nil, "ARTWORK")
	face.Icon:SetAllPoints()
	face.mask = face:CreateMaskTexture()
	face.mask:SetAllPoints(face.Icon)
	face.Icon:AddMaskTexture(face.mask)
	local out = SHADE_OUT[S] or SHADE_OUT[40]
	face.shade = face:CreateTexture(nil, "OVERLAY")
	face.shade:SetPoint("TOPLEFT", -out[1], out[2])
	face.shade:SetPoint("BOTTOMRIGHT", out[1], -out[2])
	if Atlas(GAME_SHADE) then face.shade:SetAtlas(GAME_SHADE) end
	face.cd = CreateFrame("Cooldown", nil, face, "CooldownFrameTemplate")
	face.cd:SetAllPoints()
	face.cd:EnableMouse(false)
	face.cd.noCooldownCount = true -- (OmniCC: ours has its own number)
	face.cd:SetHideCountdownNumbers(true)
	if face.cd.SetDrawEdge then face.cd:SetDrawEdge(false) end
	if face.cd.SetDrawBling then face.cd:SetDrawBling(false) end
	local top = CreateFrame("Frame", nil, face)
	top:SetAllPoints()
	top:SetFrameLevel(face:GetFrameLevel() + 14)
	top:EnableMouse(false)
	face.top = top
	face.num = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	face.num:SetPoint("CENTER")
	pcall(face.num.SetFont, face.num, (face.num:GetFont()), math.floor(S * 0.4), "OUTLINE")
	face.key = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
	face.key:SetPoint("TOPRIGHT", -2, -3)
	face.num.searchSkip, face.key.searchSkip = true, true
	return face
end
local function Number(face, value)
	if face.said == value then return end
	face.said = value
	face.num:SetText(value or "")
end
-- The game's timer on it, over and over: secs long, then rest seconds without. Gives how far it is, 0 to 1.
local function Sweep(face, secs, rest, buff)
	local now = Now()
	local turn = math.floor(now / (secs + rest))
	local at = now - turn * (secs + rest)
	if face.turn ~= turn or face.secs ~= secs then
		face.turn, face.secs = turn, secs
		face.cd:SetReverse(buff == true)
		if buff == "dot" then face.cd:SetSwipeColor(1, 0.95, 0.57, 0.7) else face.cd:SetSwipeColor(0, 0, 0, 0.7) end
		if at < secs then face.cd:SetCooldown(GetTime() - at, secs) else face.cd:Clear() end
	end
	return math.min(1, at / secs)
end
local function Hide1(part) if part and part.holder then part.holder:Hide() end end
-- What it shows now (face.show, set as the stage is drawn), ten times a second.
local SHIELD, BUFF_LONG, DOT_LONG = 44, 15, 12
local function Move(face)
	local show = face.show
	if show.kind == "ring" then
		local size, amount = show.charges, show.charges and show.charges - 1
		if not size then
			size = SHIELD
			amount = math.floor(SHIELD * (1 - math.min(1, (Now() % 9) / 7)) + 0.5)
			if show.still then amount = 28 end
		end
		if face.amount == amount and face.ringLook == P.drawn then return end
		face.amount, face.ringLook = amount, P.drawn
		face.ring = ns.CooldownRingDraw(face, face.look or drawn, size, amount)
		if face.ring and face.ring.text and not show.amount then face.ring.text:Hide() end
	elseif show.kind == "both" then
		local p = show.still or Sweep(face, DOT_LONG, 1, "dot")
		local left = math.max(0, 1 - p * 2)
		face.both = ns.CooldownBothDraw(face, face.look or drawn, nil, left, left * DOT_LONG / 2)
		Number(face, show.num and p < 1 and math.ceil(DOT_LONG * (1 - p)) or nil)
	elseif show.secs then
		local p = Sweep(face, show.secs, show.buff and 0.5 or 2, show.buff)
		Number(face, show.num and p < 1 and math.ceil(show.secs * (1 - p)) or nil)
	end
end
local function Dress(face, show)
	face.show = show
	face.turn, face.amount = nil, nil
	if show.kind ~= "ring" then Hide1(face.ring) end
	if show.kind ~= "both" then Hide1(face.both) end
	Hide1(face.ticks)
	if show.kind == "ring" or not show.secs and show.kind ~= "both" then face.cd:Clear() end
	Number(face, nil)
	face.key:SetText(show.key or "")
	if show.ticks and ns.CooldownTicksDraw then
		local ok, ticks = pcall(ns.CooldownTicksDraw, face, nil, 4, 2, nil)
		face.ticks = ok and ticks or nil
	end
	Move(face)
end
-- What an icon of yours shows, by its settings (force: a look shown on it whatever they are).
local function Numbered(item)
	local value = LookOf(item, "numbers")
	if value == "hide" then return false end
	if value == "show" then return true end
	local ok, on = pcall(GetCVarBool, "countdownForCooldowns")
	return not ok or on == nil or on and true or false
end
local function ShowOf(item, force)
	local show = { num = Numbered(item) }
	if IsBuff(item) then
		if Rings(item) and (force == "drain" or RingOn(item)) then
			show.kind = "ring"
			show.charges = ns.CooldownRingMostCharges and ns.CooldownRingMostCharges(nil, item.id) or nil
			show.amount = LookOf(item, "ringAmount") ~= false
		else
			show.secs, show.buff = BUFF_LONG, true
		end
		return show
	end
	if LookOf(item, "keybinds") then show.key = P.keyOf[item.id] end
	local aura = Aura(item)
	local shows = aura and LookOf(item, "notBuff")
	if aura and (force == "both" or shows == "both") then
		show.kind = "both"
	elseif aura and not shows then
		show.secs, show.buff = DOT_LONG, "dot"
	else
		local cd = CdOf(item)
		show.secs = cd >= 1.6 and cd or nil
	end
	show.ticks = aura and not ns.isRetail and LookOf(item, "ticks") and true or nil
	return show
end

-- The stage: your bars -------------------------------------------------------------------------------------------------------
local FITS = { icons = function() return true end, drain = Rings, both = Aura, flash = function(item) return item.tab == "essential" or item.tab == "utility" end }
local DENSE = { essential = 5, buffs = 5, utility = 7, bars = 2 }
local AREA = { essential = { 16, 8 }, buffs = { 320, 8 }, utility = { 16, 102 }, bars = { 320, 102 } }
local AREA_W, AREA_H = { [16] = 298, [320] = 285 }, 73
local BAR_W, BAR_H = 200, 30
local groups = {}
local function Tipped(self)
	local mode = ModeOf(self.item)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
	GameTooltip:SetText(NameOf(self.item), 1, 1, 1)
	local color = ns.COOLDOWN_MODE_COLOR[mode] or LOOK.SOFT
	GameTooltip:AddLine(ModeWords(mode), color[1], color[2], color[3])
	GameTooltip:Show()
end
local function BarFace(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(BAR_W, BAR_H)
	bar:EnableMouse(false)
	local pic = CreateFrame("Frame", nil, bar)
	pic:SetSize(BAR_H, BAR_H)
	pic:SetPoint("LEFT")
	pic.Icon = pic:CreateTexture(nil, "ARTWORK")
	pic.Icon:SetAllPoints()
	pic.mask = pic:CreateMaskTexture()
	pic.mask:SetAllPoints(pic.Icon)
	pic.Icon:AddMaskTexture(pic.mask)
	bar.pic, bar.Icon = pic, pic.Icon
	local fill = CreateFrame("StatusBar", nil, bar)
	fill:SetPoint("TOPLEFT", BAR_H + 2, -5.5)
	fill:SetPoint("BOTTOMRIGHT", -4, 5.5)
	fill:EnableMouse(false)
	fill:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	if Atlas("UI-HUD-CoolDownManager-Bar") then fill:GetStatusBarTexture():SetAtlas("UI-HUD-CoolDownManager-Bar") end
	fill:SetStatusBarColor(1, 0.5, 0.25)
	fill:SetMinMaxValues(0, 1)
	local back = fill:CreateTexture(nil, "BACKGROUND")
	back:SetPoint("TOPLEFT", -2, 2)
	back:SetPoint("BOTTOMRIGHT", 4, -7)
	if Atlas("UI-HUD-CoolDownManager-Bar-BG") then back:SetAtlas("UI-HUD-CoolDownManager-Bar-BG") else back:SetColorTexture(0, 0, 0, 0.6) end
	local pip = fill:CreateTexture(nil, "OVERLAY")
	pip:SetSize(7, 26)
	pip:SetPoint("CENTER", fill:GetStatusBarTexture(), "RIGHT", 0, 0)
	if Atlas("UI-HUD-CoolDownManager-Bar-Pip") then pip:SetAtlas("UI-HUD-CoolDownManager-Bar-Pip") end
	bar.time = Text(fill, "NumberFontNormal", "", "RIGHT", -8)
	bar.name = Text(fill, "NumberFontNormal", "", "LEFT", 5)
	bar.name:SetPoint("RIGHT", -34, 0)
	bar.name:SetJustifyH("LEFT")
	bar.time.searchSkip, bar.name.searchSkip = true, true
	bar.fill, bar.pip = fill, pip
	return bar
end
local LUST = 30
local function MoveBar(face)
	local p = math.min(1, (Now() % (LUST + 1)) / LUST)
	face.fill:SetValue(1 - p)
	face.pip:SetShown(p > 0.02 and p < 0.98)
	local secs = face.show.num and p < 1 and math.ceil(LUST * (1 - p)) or ""
	if face.said ~= secs then
		face.said = secs
		face.time:SetText(secs)
	end
end
local function Icon(group, i)
	local b = group.icons[i]
	if b then return b end
	local tab = group.tab
	b = CreateFrame("Button", nil, group)
	b.face = tab == "bars" and BarFace(b) or Face(b, SIZE[tab])
	b.mark = Mark(b, 16)
	b.over = CreateFrame("Frame", nil, b)
	b.over:SetAllPoints()
	b.over:SetFrameLevel(b:GetFrameLevel() + 24)
	b.over:EnableMouse(false)
	b.mark:SetParent(b.over)
	b.ring = Edge(b.over, 1, { 1, 1, 1 }, 2)
	b.lit = Edge(b.over, 1, { 1, 1, 1, 0.5 })
	b:SetScript("OnEnter", function(self) self.lit:Show() Tipped(self) end)
	b:SetScript("OnLeave", function(self) self.lit:Hide() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self) P.Pick(self.item.uid) end)
	group.icons[i] = b
	return b
end
local function MakeGroup(tab)
	local group = CreateFrame("Frame", nil, P.stage)
	local at = AREA[tab]
	group:SetPoint("TOPLEFT", at[1], -at[2])
	group:SetSize(AREA_W[at[1]], 94)
	group.tab, group.icons = tab, {}
	local name = CreateFrame("Button", nil, group)
	name:SetPoint("TOPLEFT", -6, 0)
	name:SetHeight(20)
	name.words = Text(name, K.WORD_FONT, L[NAMES[tab]], "LEFT", 6, K.BRIGHT)
	name.mark = Mark(name, 16)
	name.mark:SetPoint("LEFT", name.words, "RIGHT", 6, 0)
	name.ring = Edge(name, 0, { 1, 1, 1 })
	name:SetWidth(name.words:GetStringWidth() + 34)
	name:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	name:SetScript("OnLeave", function(self) self.words:SetTextColor(K.BRIGHT[1], K.BRIGHT[2], K.BRIGHT[3]) end)
	name:SetScript("OnClick", function() P.Pick(tab) end)
	group.name = name
	groups[tab] = group
	return group
end
-- Where a bar's icons go: { size of each (w, h), gaps, how many a line }, as big as they fit.
local function Fitting(tab, n, wide)
	local dense = n > DENSE[tab]
	if tab == "bars" then
		if not dense then return 0.9, BAR_W, 0, 3, 1, false end
		for _, z in ipairs({ 0.75, 0.6, 0.45, 0.35, 0.28 }) do
			local w = 150
			local per = math.max(1, math.floor((wide + 7) / (w * z + 27)))
			if math.ceil(n / per) * (BAR_H * z + 2) - 2 <= AREA_H then return z, w, 7, 2, per, true end
		end
		return 0.25, 150, 7, 2, 5, true
	end
	local S = SIZE[tab]
	if not dense then return 1, S, tab == "utility" and 12 or 9, 0, n, false end
	for size = 29, 14, -3 do
		local per = math.floor((wide + 7) / (size + 7))
		if math.ceil(n / per) * (size + 11) - 11 <= AREA_H then return size / S, S, 7, 11, per, true end
	end
	return 12 / S, S, 5, 6, math.floor((wide + 5) / 17), true
end
local function DrawGroup(tab, force)
	local group = groups[tab] or MakeGroup(tab)
	local list = P.bars[tab] or {}
	local sel, off = P.View().t == "sel", Off(tab)
	local name = group.name
	name.ring:SetShown(sel and P.sel[1] == P.items[tab])
	name.mark:SetShown(not force)
	if not force then name.mark:Mode(ModeOf(P.items[tab])) end
	name.words:SetAlpha(off and 0.5 or 1)
	local bars = tab == "bars"
	local z, w, gapX, gapY, per, dense = Fitting(tab, #list, group:GetWidth())
	local h = (bars and BAR_H or w) * z
	local wide = w * z + (bars and (dense and 20 or 23) or 0)
	local lines = math.max(1, math.ceil(#list / math.max(1, per)))
	local under = not bars and not dense and 19 or 0
	local top = 21 + math.max(0, (AREA_H - (lines * (h + gapY) - gapY + under)) / 2)
	local shape = drawn.cdmIconShape
	for i, item in ipairs(list) do
		local b = Icon(group, i)
		local column, line = (i - 1) % per, math.floor((i - 1) / per)
		b.item = item
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", column * (wide + gapX), -top - line * (h + gapY))
		b:SetSize(w * z, h)
		b:SetHitRectInsets(0, bars and -23 or 0, 0, -under)
		local face = b.face
		face:SetScale(z)
		face.z = z
		face:ClearAllPoints()
		face:SetPoint("CENTER")
		if item.shown ~= item.id or face.pictured ~= item.id then
			face.pictured = item.id
			local ok, texture = pcall(GetTexture, item.id)
			face.Icon:SetTexture(ok and texture or "Interface\\Icons\\INV_Misc_QuestionMark")
			if bars then face.name:SetText(NameOf(item)) end
		end
		local fits = force and FITS[force](item)
		Shape(bars and face.pic or face, shape)
		if bars then
			face:SetWidth(w)
			face.show = { num = Numbered(item) }
			face.said = nil
			MoveBar(face)
		else
			face.key:SetScale(dense and 1.3 or 1)
			Dress(face, ShowOf(item, fits and force or nil))
			face.flashes = fits and force == "flash" or nil
		end
		local mode, own = ModeOf(item)
		local mark = b.mark
		mark:SetShown(not force)
		if not force then
			mark:ClearAllPoints()
			mark:SetSize(dense and not bars and 14 or 16, dense and not bars and 14 or 16)
			if bars then mark:SetPoint("LEFT", b, "RIGHT", dense and 4 or 7, 0)
			elseif dense then mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 5, -5)
			else mark:SetPoint("TOP", b, "BOTTOM", 0, -3) end
			mark:Mode(mode, own, dense and not bars and 0.7)
		end
		local dim = force and not fits or not force and GONE[mode]
		b:SetAlpha(dim and 0.3 or 1)
		b.ring:SetShown(not force and sel and Has(P.sel, item))
		b:Show()
	end
	for i = #list + 1, #group.icons do group.icons[i]:Hide() end
end
-- The flash, as the real one's (Frames.lua): each frame while its look is shown.
local BEAT, GROW = 0.6, 0.2
local function Flash(face, on)
	local f = face.flash
	if not on then
		if f and f:IsShown() then
			f:Hide()
			face:SetScale(face.z)
		end
		return
	end
	if not f then
		f = CreateFrame("Frame", nil, face)
		f:SetAllPoints()
		f:SetFrameLevel(face:GetFrameLevel() + 12)
		f:EnableMouse(false)
		f.glow = f:CreateTexture(nil, "OVERLAY")
		f.glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
		f.glow:SetBlendMode("ADD")
		f.glow:SetAllPoints()
		f.glow:AddMaskTexture(face.mask)
		f.ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
		f.ring:SetAllPoints()
		f.box = Edge(f, 0, { 1, 1, 1 }, 2)
		face.flash = f
	end
	local beat = 0.5 - 0.5 * math.cos(Now() / BEAT * 2 * math.pi)
	face:SetScale(face.z * (drawn.cooldownFlashGrow and 1 + GROW * beat or 1))
	f.glow:SetShown(drawn.cooldownFlashGlow and true or false)
	f.glow:SetAlpha(0.15 + 0.85 * beat)
	local border, round = drawn.cooldownFlashBorder, face.ringArt
	f.ring:SetShown(border and round ~= nil or false)
	f.box:SetShown(border and round == nil or false)
	local r, g, b = drawn.cooldownFlashR, drawn.cooldownFlashG, drawn.cooldownFlashB
	if border and round then
		f.ring:SetTexture(round)
		f.ring:SetVertexColor(r, g, b)
	elseif border and f.edged ~= P.drawn then
		f.edged = P.drawn
		ns.RoundBox(f.box, CLEAR, { r, g, b }, 7)
	end
	f:Show()
end
local function EachFace(fn)
	for _, tab in ipairs(BARS) do
		for _, b in ipairs(groups[tab] and groups[tab].icons or {}) do
			if b:IsShown() then fn(b.face, tab) end
		end
	end
end
local since = 0
local function OnUpdate(_, elapsed)
	if P.flashing then
		EachFace(function(face) if face.flashes then Flash(face, true) end end)
	end
	since = since + elapsed
	if since < 0.1 then return end
	since = 0
	EachFace(function(face, tab) if tab == "bars" then MoveBar(face) else Move(face) end end)
end
function P.DrawStage()
	if not (P.stage and P.stage:IsVisible()) then return end
	born = born or GetTime()
	P.drawn = (P.drawn or 0) + 1
	local force = LOOK_OF[P.View().t] or P.hot
	P.flashing = force == "flash" and drawn.cooldownFlash ~= false
	local any = false
	for _, tab in ipairs(BARS) do
		DrawGroup(tab, force)
		any = any or #P.bars[tab] > 0
	end
	EachFace(function(face, tab) if tab ~= "bars" and not (P.flashing and face.flashes) then Flash(face, false) end end)
	P.none:SetShown(not any)
	P.undo:SetShown(Undoable())
end
function P.Try(try)
	P.try = try
	P.DrawStage()
end

-- The scenes, over the stage ----------------------------------------------------------------------------------------------------
local strip = {}
local function StripChip(i)
	local chip = strip[i]
	if not chip then
		chip = Chip(P.strip, function(self) self.go(self) end)
		strip[i] = chip
	end
	chip.plain, chip.color, chip.tip, chip.green = nil, nil, nil, nil
	return chip
end
local function TroubleWords(trouble)
	if not trouble then return nil end
	if trouble.kind == "todo" then return L["pick locations"] end
	local by = table.concat(trouble.by or {}, ", ")
	return L["never applies"] .. (by ~= "" and " (" .. by .. ")" or "")
end
function P.DrawStrip()
	local list = ns.CooldownPlaceGroups()
	local trouble, taken = ns.CooldownGroupTrouble()
	local shown, rest, at = {}, {}, nil
	for i, group in ipairs(list) do
		local each = { group = group, trouble = trouble[i] }
		if #list > 5 and i > 4 then rest[#rest + 1] = each else shown[#shown + 1] = each end
		if group.id == P.scene then at = i end
	end
	if #rest > 0 and at and at > 4 then shown[4], rest[at - 4] = rest[at - 4], shown[4] end
	local many = #list > 3
	local pad, gap = many and 7 or 13, many and 3 or 5
	local n, plans = 0, {}
	local function Put(words, on, go, set)
		n = n + 1
		local chip = StripChip(n)
		chip.go = go
		for key, value in pairs(set or {}) do chip[key] = value end
		plans[n] = { chip, words, on, chip.plain and 8 or pad }
		return chip
	end
	for _, each in ipairs(shown) do
		local id, name = each.group.id, ns.CooldownGroupName(each.group)
		local bad = TroubleWords(each.trouble)
		Put(name, P.scene == id, function() P.PickScene(id) end, { tip = bad and name .. ": " .. bad or nil, color = bad and AMBER or nil })
	end
	if #rest > 0 then
		Put("+" .. #rest, false, function(self)
			local options = {}
			for i, each in ipairs(rest) do
				options[i] = { value = each.group.id, text = ns.CooldownGroupName(each.group) .. (each.trouble and " (!)" or "") }
			end
			C.OpenList(self, options, P.scene, P.PickScene)
		end)
	end
	if #list > 0 then
		Put(L["Everywhere else"], P.scene == 0, function() P.PickScene(0) end, taken and { color = AMBER,
			tip = L["Everywhere else"] .. ": " .. L["never applies"] } or nil)
	end
	if #list < ns.COOLDOWN_GROUP_MAX then
		Put(#list == 0 and L["+ Add scene"] or "+", false, P.AddScene, { plain = true, tip = #list > 0 and L["Add scene"] or nil })
	end
	local edit = P.scene ~= 0 and Put(L["Edit"], false, function()
		if P.View().t == "scene" then P.Back() else P.Go("scene", P.scene) end
	end, { plain = true })
	-- (Too long together: the longest cut first.)
	local most, total = 400
	repeat
		total = -gap
		for _, plan in ipairs(plans) do total = total + plan[1]:Set(plan[2], plan[3], plan[4], most) + gap end
		most = most - 10
	until total <= WIDTH or most < 40
	local x = 0
	for i = 1, n do
		local chip = strip[i]
		chip:ClearAllPoints()
		if chip == edit then
			chip:SetPoint("TOPRIGHT", 0, 0)
		else
			chip:SetPoint("TOPLEFT", x, 0)
			x = x + chip:GetWidth() + gap
		end
	end
	for i = n + 1, #strip do strip[i]:Hide() end
end
function P.AddScene()
	local group
	Do(L["Add scene"], function() group = ns.AddCooldownGroup() end)
	if not group then return end
	P.scene = group.id
	wipe(P.sel)
	P.stack = { { t = "home" } }
	P.Go("scene", group.id)
end

-- Rows for a column: its name, its gold dot, what's at its right.
local function Row(parent, name, wide)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(wide, HIGH)
	row.line = K.Hair(row)
	row.name = Text(row, K.NAME_FONT, L[name], "LEFT", 14)
	row.own = K.Own(row, L["Yours. Click for the default."], function() if row.onOwn then row.onOwn() end end)
	function row:Put(y, own, room)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", 0, -y)
		self.own:SetShown(own and true or false)
		K.Fit(self.name, wide - 14 - 8 - (room or 60))
		self:Show()
		return y + (self.high or HIGH)
	end
	return row
end
local function ArrowTo(row, go)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(26, HIGH)
	b:SetPoint("RIGHT", -2, 0)
	b.words = Text(b, K.VALUE_FONT, ">", "RIGHT", -10, LOOK.SOFT)
	b:SetScript("OnEnter", function() b.words:SetTextColor(1, 0.82, 0) end)
	b:SetScript("OnLeave", function() b.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
	b:SetScript("OnClick", go)
	return b
end
-- Grey, and not to be clicked.
local function Shield(frame, off)
	frame:SetAlpha(off and 0.4 or 1)
	if off and not frame.shield then
		frame.shield = CreateFrame("Button", nil, frame)
		frame.shield:SetAllPoints()
		frame.shield:SetFrameLevel(frame:GetFrameLevel() + 40)
	end
	if frame.shield then frame.shield:SetShown(off and true or false) end
end
local function Changed(keys)
	for _, key in ipairs(keys) do if not Same(V(key), Studio.ProfileDefault(key)) then return true end end
	return false
end
local function ToDefault(words, keys)
	local list = {}
	for i, key in ipairs(keys) do list[i] = { key, Studio.ProfileDefault(key) } end
	Write(words .. " > " .. L["Default"], list)
end

-- The looks' pages ------------------------------------------------------------------------------------------------------------------
local TILES = {
	icons = { k = "cdmIconShape", { "bars", "Same as action bars" }, { "square", "Square" }, { "round", "Round" } },
	drain = { k = "cdmRingStyle", { "pips", "Pips" }, { "smooth", "Smooth" }, { "liquid", "Liquid" }, { "bar", "Bar under" } },
	both = { k = "cdmBothLook", { "ring", "Pips" }, { "edge", "Edge pips" }, { "row", "Row pips" }, { "bar", "Bar under" }, { "corner", "Corner number" } },
}
local TITLE = { icons = "Icons", drain = "Drain ring", both = "Cooldown + DoT", flash = "Flash", gradient = "Gradient", amount = "Amount" }
local SAMPLE = { icons = "Interface\\Icons\\Spell_Nature_LightningShield", drain = "Interface\\Icons\\Ability_Shaman_WaterShield",
	both = "Interface\\Icons\\Spell_Fire_FlameShock" }
local function TileName(view)
	for _, tile in ipairs(TILES[view]) do if tile[1] == V(TILES[view].k) then return L[tile[2]] end end
	return ""
end
local function ClassColor()
	local _, class = UnitClass("player")
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return color and { color.r, color.g, color.b } or { 1, 1, 1 }
end
local function RGB(stem) return { V(stem .. "R"), V(stem .. "G"), V(stem .. "B") } end
local function Three(stem, color) return { { stem .. "R", color[1] }, { stem .. "G", color[2] }, { stem .. "B", color[3] } } end
local function Usual(stem) return { ns.DEFAULTS[stem .. "R"], ns.DEFAULTS[stem .. "G"], ns.DEFAULTS[stem .. "B"] } end
local function IsUsual(stem)
	local now, usual = RGB(stem), Usual(stem)
	return Same(now[1], usual[1]) and Same(now[2], usual[2]) and Same(now[3], usual[3])
end
local function With(row, more)
	for key, value in pairs(more) do row[key] = value end
	return row
end
local function NotRing(...)
	local out = { ... }
	return function()
		for _, style in ipairs(out) do if V("cdmRingStyle") == style then return false end end
		return true
	end
end
local function NotBoth(...)
	local out = { ... }
	return function()
		for _, look in ipairs(out) do if V("cdmBothLook") == look then return false end end
		return true
	end
end
-- (A color by its three numbers, with the one it starts as first.)
local function Color(label, stem, more)
	return With({ t = "col", l = label, lead = { "usual" }, leadColor = function() return Usual(stem) end, leadTip = function() return L["Default"] end,
		keys = { stem .. "R", stem .. "G", stem .. "B" }, now = function() return IsUsual(stem) and "usual" or RGB(stem) end,
		writes = function(value) return Three(stem, value == "usual" and Usual(stem) or value) end }, more or {})
end
local FULL, EMPTY = { "cdmGradFullR", "cdmGradFullG", "cdmGradFullB" }, { "cdmGradEmptyR", "cdmGradEmptyG", "cdmGradEmptyB" }
local GRAD, AMOUNT = {}, { "cdmAmountSize", "cdmAmountX", "cdmAmountY" }
for _, keys in ipairs({ FULL, EMPTY }) do for _, key in ipairs(keys) do GRAD[#GRAD + 1] = key end end
local DISC = (ns.HELP_DISC:gsub("HelpDisc$", "Themes\\Shapes\\SwitchKnob"))
local function DotOf(color)
	return ("|T%s:12:12:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(DISC, color[1] * 255, color[2] * 255, color[3] * 255)
end
local function Percent(key, label, low, high, has)
	return { t = "slide", k = key, l = label, min = low, max = high, step = 0.05, scale = 100, unit = "%", has = has }
end
local function Tiles(view) return { t = "tiles", k = TILES[view].k, l = "Look", view = view, high = 98 } end
local ROWS = {
	icons = { high = HIGH, Tiles("icons") },
	drain = { high = HIGH, Tiles("drain"),
		{ t = "col", k = "cdmRingColor", l = "Color", lead = { "class", "grad" }, has = NotRing("liquid"),
			keys = { "cdmRingColor", "cdmRingR", "cdmRingG", "cdmRingB" },
			leadColor = function(lead) return lead == "class" and ClassColor() or RGB("cdmGradFull") end,
			leadTip = function(lead) return lead == "class" and L["Class"] or L["Gradient"] end,
			now = function()
				local mode = V("cdmRingColor")
				return mode == "white" and { 1, 1, 1 } or mode == "custom" and RGB("cdmRing") or mode
			end,
			writes = function(value)
				if type(value) ~= "table" then return { { "cdmRingColor", value } } end
				local list = Three("cdmRing", value)
				list[4] = { "cdmRingColor", "custom" }
				return list
			end },
		{ t = "nav", to = "gradient", l = "Gradient", keys = GRAD, has = function() return V("cdmRingStyle") ~= "liquid" and V("cdmRingColor") == "grad" end,
			sum = function() return DotOf(RGB("cdmGradFull")) .. " " .. DotOf(RGB("cdmGradEmpty")) end },
		Percent("cdmRingScale", "Size", 1.1, 1.8, NotRing("liquid", "bar")),
		Percent("cdmRingTrack", "Empty part", 0, 0.9, NotRing("liquid")),
		{ t = "nav", to = "amount", l = "Amount", keys = AMOUNT, sum = function() return ("%g px"):format(V("cdmAmountSize")) end } },
	gradient = { high = HIGH, Color("Full end", "cdmGradFull"), Color("Empty end", "cdmGradEmpty") },
	amount = { high = HIGH, { t = "slide", k = "cdmAmountSize", l = "Size", min = 8, max = 20, step = 1, unit = "px" },
		{ t = "slide", k = "cdmAmountX", l = "Left / right", min = -30, max = 30, step = 1, unit = "px" },
		{ t = "slide", k = "cdmAmountY", l = "Down / up", min = -30, max = 30, step = 1, unit = "px" } },
	both = { high = HIGH, Tiles("both"),
		{ t = "seg", k = "cdmBothPips", l = "Pips", has = NotBoth("bar", "corner"), options = function() return { { 4, "4" }, { 8, "8" }, { 12, "12" } } end },
		{ t = "col", k = "cdmBothColor", l = "Color", lead = { "usual", "class" }, keys = { "cdmBothColor", "cdmBothR", "cdmBothG", "cdmBothB" },
			leadColor = function(lead) return lead == "class" and ClassColor() or Usual("cdmBoth") end,
			leadTip = function(lead) return lead == "class" and L["Class"] or L["Default"] end,
			now = function()
				local mode = V("cdmBothColor")
				return mode == "class" and mode or mode == "white" and { 1, 1, 1 } or IsUsual("cdmBoth") and "usual" or RGB("cdmBoth")
			end,
			writes = function(value)
				if value == "class" then return { { "cdmBothColor", value } } end
				local list = Three("cdmBoth", value == "usual" and Usual("cdmBoth") or value)
				list[4] = { "cdmBothColor", "custom" }
				return list
			end },
		Percent("cdmBothTrack", "Empty part", 0, 0.9, NotBoth("corner")) },
	flash = { high = HIGH, { t = "sw", k = "cooldownFlashGlow", l = "Glow", yes = true, no = false },
		{ t = "sw", k = "cooldownFlashGrow", l = "Grow", yes = true, no = false },
		{ t = "sw", k = "cooldownFlashBorder", l = "Border", yes = true, no = false },
		Color("Color", "cooldownFlash", { has = function() return V("cooldownFlashBorder") and true or false end }),
		{ t = "slide", k = "cooldownFlashTime", l = "Flash for", min = 1, max = 6, step = 0.5, unit = "s" } },
}
P.ROWS = ROWS
local function KeysOf(row) return row.keys or { row.k } end
local function WritesOf(row, value) return row.writes and row.writes(value) or { { row.k, value } } end
local function TryRow(row, value)
	local try = {}
	for _, write in ipairs(WritesOf(row, value)) do try[write[1]] = write[2] end
	P.Try(try)
end
local api = { ownTip = L["Yours. Click for the default."], controls = {} }
function api.Now(row)
	if row.t == "nav" then return nil end
	if row.now then return row.now() end
	return V(row.k)
end
function api.Default(row) return Studio.ProfileDefault(row.k) end
function api.Pick(row, value, words)
	P.try = nil
	Write(L[row.l] .. " > " .. (words or type(value) ~= "table" and tostring(value) or L["Another color"]), WritesOf(row, value))
end
function api.Slid(row, value) if value == nil then P.Try(nil) else TryRow(row, value) end end
function api.Has(row) return not row.has or row.has() end
function api.Off() return false end
function api.Own(row) return row.t ~= "tiles" and Changed(KeysOf(row)) end
function api.Follow(row) ToDefault(L[row.l], KeysOf(row)) end
-- The look's pictures: each drawn by the real code, in that look.
function api.controls.tiles(frame, row)
	frame.name:Hide()
	frame.name.searchSkip = true
	local list = TILES[row.view]
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetSize(WIDTH - 24, row.high - 8)
	local wide = (WIDTH - 24) / #list
	bar.buttons = {}
	for i, tile in ipairs(list) do
		local b = CreateFrame("Button", nil, bar)
		b:SetPoint("LEFT", (i - 1) * wide, 0)
		b:SetSize(wide - 4, row.high - 8)
		b.value = tile[1]
		b.ring = Edge(b, 0, { 1, 0.82, 0 })
		b.words = Text(b, K.WORD_FONT, L[tile[2]], "BOTTOM", 0, LOOK.SOFT)
		b.words:SetPoint("BOTTOM", 0, 7)
		if b.words:GetStringWidth() > wide - 10 then b.words:SetWidth(wide - 10) end
		local face = Face(b, 40)
		face:SetPoint("CENTER", b, "TOP", 0, -34)
		face.Icon:SetTexture(SAMPLE[row.view])
		-- (Its own look, but at the size every one starts at.)
		face.look = setmetatable({}, { __index = function(_, key)
			if key == row.k then return tile[1] end
			if key == "cdmRingScale" then return 1.36 end
			return V(key)
		end })
		b.face = face
		b:SetScript("OnEnter", function(self)
			self.words:SetTextColor(1, 0.82, 0)
			TryRow(row, self.value)
		end)
		b:SetScript("OnLeave", function(self)
			if not self.on then self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end
			P.Try(nil)
		end)
		b:SetScript("OnClick", function(self) api.Pick(row, self.value, L[tile[2]]) end)
		bar.buttons[i] = b
	end
	return bar, function(value)
		for _, b in ipairs(bar.buttons) do
			b.on = b.value == value
			b.ring:SetShown(b.on)
			local color = b.on and LOOK.GOLD or LOOK.SOFT
			b.words:SetTextColor(color[1], color[2], color[3])
			Shape(b.face, row.view == "icons" and b.value or V("cdmIconShape"))
			P.drawn = (P.drawn or 0) + 1
			Dress(b.face, row.view == "icons" and {} or row.view == "drain" and { kind = "ring", still = true } or { kind = "both", still = 0.18 })
		end
	end
end
local RowBox = K.Rows(api)

-- The pages under the stage ----------------------------------------------------------------------------------------------------------
local MAKE = {}
local UNDER = K.HEAD
local function LookPage(view)
	return function(page)
		page.head = K.Head(page, P.Back)
		page.box = RowBox(page, UNDER, ROWS[view], function(row) P.Go(row.to) end)
		if view == "flash" then
			function page.head.onSwitch(on) Write(L["Flash"] .. " > " .. (on and L["On"] or L["Off"]), { { "cooldownFlash", on } }) end
		end
		function page:Refresh()
			local on
			if view == "flash" then on = V("cooldownFlash") ~= false end
			self.head:Set(L[TITLE[view]], on)
			self.box:Refresh(on == false or view ~= "flash" and not Styled())
			-- (Pointed at, a choice shows on the bars. A row's choices are made as they're first needed.)
			for _, frame in ipairs(self.box.rows) do
				local row = frame.row
				for _, b in ipairs(row.t == "seg" and frame.control.buttons or row.t == "col" and frame.control.dots or {}) do
					if not b.tries then
						b.tries = true
						b:HookScript("OnEnter", function(self1) if self1.value ~= nil and not self1.more then TryRow(row, self1.value) end end)
						b:HookScript("OnLeave", function() P.Try(nil) end)
					end
				end
			end
		end
	end
end
for view in pairs(ROWS) do MAKE[view] = LookPage(view) end

local LINES = { { "icons", { "cdmIconShape" } }, { "drain", TAB_KEYS[1] }, { "both", TAB_KEYS[3] }, { "flash", FLASH_KEYS } }
local function RingColors()
	local mode = V("cdmRingColor")
	if V("cdmRingStyle") == "liquid" then return nil end
	return mode == "grad" and { RGB("cdmGradEmpty"), RGB("cdmGradFull") } or { mode == "class" and ClassColor() or mode == "white" and { 1, 1, 1 } or RGB("cdmRing") }
end
local SUMS = {
	icons = function() return TileName("icons") end,
	drain = function() return TileName("drain"), RingColors() end,
	both = function()
		local mode = V("cdmBothColor")
		return TileName("both"), { mode == "class" and ClassColor() or mode == "white" and { 1, 1, 1 } or RGB("cdmBoth") }
	end,
	flash = function()
		if V("cooldownFlash") == false then return L["Off"] end
		local words = {}
		for _, each in ipairs({ "Glow", "Grow", "Border" }) do if V("cooldownFlash" .. each) then words[#words + 1] = L[each] end end
		return #words > 0 and table.concat(words, ", ") or "-"
	end,
}
function MAKE.home(page)
	local box = K.Box(page, 0, K.TITLE_H + 4 * HIGH + 5)
	K.Title(box, 0, L["Look"])
	K.Title(box, K.COL_X, L["When it shows"])
	local left, right = K.Column(box, K.TITLE_H, 4 * HIGH, 0, K.COL_W), K.Column(box, K.TITLE_H, 4 * HIGH, K.COL_X, K.COL_W)
	page.lines = {}
	for i, each in ipairs(LINES) do
		local view = each[1]
		local line = K.Line(left, i, HIGH, L[TITLE[view]], function() P.Go(view) end)
		line.own = K.Own(line, L["Yours. Click for the default."], function() ToDefault(L[TITLE[view]], each[2]) end)
		function line.onHover(on)
			P.hot = on and view or nil
			P.DrawStage()
		end
		line.view, line.keys = view, each[2]
		page.lines[i] = line
	end
	-- (All the bars' at once. Not the icons': it counts with them off too.)
	page.showin = K.Line(right, 1, HIGH, L["Show in"], function() P.Go("showin", "all") end)
	local smart = Row(right, "Smart set", K.COL_W)
	smart.switch = K.Switch(smart, function(on) Do(L["Smart set"], function() ns.StyleKeyPut("cooldownSmartDefaults", on) end) end)
	smart.switch:SetPoint("RIGHT", -12, 0)
	smart.switch.settingKey = "cooldownSmartDefaults"
	smart.switch.searchLabel = L["Smart set"]
	C.Tip(smart.switch, L["Sets spells you haven't set yourself based on what they cost."])
	function smart.onOwn() Do(L["Smart set"], function() ns.StyleKeyPut("cooldownSmartDefaults", Studio.ProfileDefault("cooldownSmartDefaults")) end) end
	page.other = K.Line(right, 3, HIGH, L["Other"], function() P.Go("other") end)
	-- Only while they're off (an older setup's): the switch that's gone from the page's top.
	local icons = Row(right, "Spell icons", K.COL_W)
	icons.switch = K.Switch(icons, function(on) Do(L["Spell icons"], function() ns.StyleKeyPut("handleCooldowns", on) end) end)
	icons.switch:SetPoint("RIGHT", -12, 0)
	icons.switch.settingKey, icons.switch.searchLabel = "handleCooldowns", L["Spell icons"]
	page.icons = icons
	-- The game's own option, to turn it off again where the off card turned it on (ns.GameOptionFrame's, here a row).
	local game
	if GetCVar("cooldownViewerEnabled") ~= nil then
		game = Row(right, "Game's CDM", K.COL_W)
		game.searchSkip = true
		game.check = K.Switch(game, function() ns.AskGameOptionOff(PAGE) end)
		game.check:SetPoint("RIGHT", -12, 0)
		game.check.noSettingId = true
		function game.check:GetChecked() return true end
		C.Tip(game.check, L["Your own setting, as in the game's options window."])
		ns.gameOptionFrames = ns.gameOptionFrames or {} -- (the tests' handle: Tools/offline/offcardfight.lua)
		ns.gameOptionFrames["HUD:cdm"] = game
	end
	function page:Refresh()
		for _, line in ipairs(self.lines) do
			line:SetSummary(SUMS[line.view]())
			local off = line.view ~= "flash" and not Styled() or line.view ~= "icons" and not IconsOn()
			line.own:SetShown(not off and Changed(line.keys))
			Shield(line, off)
		end
		local on = V("cooldownSmartDefaults")
		smart.switch:SetValue(on)
		self.showin:SetSummary(P.AllShowWords())
		local y = smart:Put(HIGH, not Same(on, Studio.ProfileDefault("cooldownSmartDefaults")))
		Shield(smart, not IconsOn())
		self.other:SetSummary(tostring(#P.bars.other))
		self.other:SetShown(#P.bars.other > 0)
		if #P.bars.other > 0 then y = y + HIGH end
		icons:SetShown(not IconsOn())
		if not IconsOn() then
			icons.switch:SetValue(false)
			y = icons:Put(y)
		end
		if game then
			y = game:Put(y)
			game.check:SetValue(true) -- (off: the page is behind its card)
		end
		-- (Five lines at the right with everything there: an older setup's.)
		local high = math.max(4 * HIGH, y)
		right:SetHeight(high)
		box:SetHeight(K.TITLE_H + high + 5)
		self.deep = K.TITLE_H + high + 5
	end
end

function MAKE.other(page)
	page.head = K.Head(page, P.Back)
	local box = K.Box(page, UNDER, HIGH)
	page.lines = {}
	function page:Refresh()
		self.head:Set(L["Other"])
		local list = P.bars.other
		-- (More than fit: in smaller lines, the page a little longer.)
		for i, item in ipairs(list) do
			local line = self.lines[i]
			if not line then
				line = K.Line(box, i, HIGH, "", function(row) P.Pick(row.item.uid) end)
				line.searchSkip = true
				line.icon = line:CreateTexture(nil, "ARTWORK")
				line.icon:SetSize(23, 23)
				line.icon:SetPoint("LEFT", 12, 0)
				line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				line.inset = 43
				line.name:SetPoint("LEFT", 43, 0)
				line.mark = Mark(line, 16)
				line.mark:SetPoint("RIGHT", -30, 0)
				self.lines[i] = line
			end
			line.item = item
			line.name:SetText(NameOf(item))
			K.Fit(line.name, WIDTH - 110)
			local ok, texture = pcall(GetTexture, item.id)
			line.icon:SetTexture(ok and texture or nil)
			line.mark:Mode(ModeOf(item))
			line:Show()
		end
		for i = #list + 1, #self.lines do self.lines[i]:Hide() end
		box:SetHeight(math.max(1, #list) * HIGH)
		self.deep = UNDER + box:GetHeight()
	end
end

-- What's picked: when it shows at the left, its look at the right.
local LOOKS = { -- (what, name, where: bars it's for; to: its look's page)
	{ "numbers", "Numbers" }, { "keybinds", "Keybinds" }, { "notBuff", "Shows", to = "both" }, { "flash", "Flash", to = "flash" },
	{ "ring", "Ring", to = "drain" }, { "ringAmount", "Amount" }, { "ticks", "Ticks" }, { "center", "Close the gaps" },
	{ "stayUp", "Stay up while recharging" }, { "stacks", "Stacks and time left" },
}
local LISTS = { numbers = true, notBuff = true, stayUp = true }
local function LookFits(what, tab, bar)
	if IsOther(P.sel[1]) then return Any(function(item) return LookOwn(item, what) end) and not (what == "center" or what == "stayUp" or what == "stacks") end
	local buff = BUFF[tab]
	if what == "numbers" then return true
	elseif what == "keybinds" or what == "flash" then return not buff
	elseif what == "notBuff" then return not buff and (bar or Any(function(item) return CdOf(item) > 0 or LookOwn(item, "notBuff") end))
	elseif what == "ring" then return Every(Rings)
	elseif what == "ringAmount" then return Every(Rings) and (bar or Every(RingOn))
	elseif what == "ticks" then return not ns.isRetail and (bar or Every(function(item) return ns.CooldownTicksFits == nil or ns.CooldownTicksFits(item.id) and true or false end))
	elseif what == "center" then return bar and tab ~= "bars"
	elseif what == "stayUp" then return bar and not buff
	elseif what == "stacks" then return bar and tab == "buffs" end
end
local function ChosenIn(items) -- (a Show in dropdown's ticked words)
	local on = {}
	for _, menu in ipairs(items) do for _, entry in ipairs(menu) do if entry[2]() then on[#on + 1] = entry[1] end end end
	return on
end
function MAKE.sel(page)
	page.head = K.Head(page, P.Back)
	page.paste = Chip(page.head, function()
		Do(L["Paste"], function() for _, item in ipairs(P.sel) do if item.uid ~= P.clip.uid then PasteOn(item) end end end)
	end)
	page.copy = Chip(page.head, function()
		CopyItem(P.sel[1])
		P.Draw()
	end)
	page.paste.dark, page.copy.dark = true, true
	function page.head.onSwitch(on)
		local tab = P.sel[1].tab
		Step(L[NAMES[tab]] .. " > " .. (on and L["On"] or L["Off"]), { { ns.CDM_TABS[tab], on } })
	end
	local box = K.Box(page, UNDER, 100)
	page.box = box
	local when, look = K.Column(box, 0, 100, 0, K.COL_W), K.Column(box, 0, 100, K.COL_X, K.COL_W)
	page.when, page.look = when, look
	when.title, look.title = K.Title(when, 0, L["When it shows"]), K.Title(look, 0, L["Look"])
	when.own = K.Own(when, L["Yours. Click for the default."], function()
		Do(L["When it shows"], function() for _, item in ipairs(P.sel) do SetMode(item, nil) end end)
	end)
	when.own:ClearAllPoints()
	when.own:SetPoint("LEFT", when, "TOPLEFT", 0, -(K.TITLE_H / 2 + 2))
	-- The choices, two across.
	when.choices = {}
	local function Choice(i)
		local b = when.choices[i]
		if b then return b end
		b = CreateFrame("Button", nil, when)
		b:SetSize(139, 29)
		b:SetPoint("TOPLEFT", 9 + (i - 1) % 2 * 142, -K.TITLE_H - 1 - math.floor((i - 1) / 2) * 32)
		b.mark = Mark(b, 16)
		b.mark:SetPoint("LEFT", 7, 0)
		b.words = Text(b, K.WORD_FONT, "", "LEFT", 30, K.BRIGHT)
		b.follow, b.mine = Edge(b, 0, { 0.43, 0.43, 0.45 }), Edge(b, 0, { 1, 0.82, 0 })
		b.wash = Edge(b, 0, CLEAR)
		ns.RoundBox(b.wash, { 1, 1, 1, 0.05 }, CLEAR, 7)
		b:SetScript("OnEnter", function(self) self.wash:Show() end)
		b:SetScript("OnLeave", function(self) self.wash:Hide() end)
		b:SetScript("OnClick", function(self)
			Do(L["When it shows"], function() for _, item in ipairs(P.sel) do SetMode(item, self.mode) end end)
		end)
		when.choices[i] = b
		return b
	end
	-- Ready's own.
	local function PartSwitch(label, part)
		local row = Row(when, label, K.COL_W)
		row.switch = K.Switch(row, function(on) Do(L[label], function() for _, item in ipairs(P.sel) do SetPart(item, part, on) end end) end)
		row.switch:SetPoint("RIGHT", -12, 0)
		row.part = part
		return row
	end
	local power, any = PartSwitch("Wait for resources", "power"), PartSwitch("Out of fights too", "anyTime")
	local early = Row(when, "Show early (seconds)", K.COL_W)
	early.part = "early"
	early.box = Input(early, 58, 4, function(text)
		Do(L["Show early (seconds)"], function() for _, item in ipairs(P.sel) do SetPart(item, "early", tonumber(text)) end end)
	end)
	early.box:SetPoint("RIGHT", -12, 0)
	early.box:SetJustifyH("CENTER")
	early.box.ghost:SetText("30 %")
	for _, row in ipairs({ power, any, early }) do
		function row.onOwn()
			Do(row.name:GetText() or "", function()
				for _, item in ipairs(P.sel) do
					if IsBar(item) then
						local set = DB().cooldownGroupDefaults[item.tab]
						if set then set[row.part] = nil end
					else
						SetPart(item, row.part, BarPart(item, row.part) or nil)
					end
				end
			end)
		end
	end
	-- Buffs that count as one.
	local count = Row(when, "Count as one buff", K.COL_W)
	count.switch = K.Switch(count, function(on)
		Do(L["Count as one buff"], function()
			local from, ids = Key(P.sel[1]), {}
			for i, item in ipairs(P.sel) do ids[i] = item.id end
			for _, id in ipairs(ids) do Leave(id) end
			if on then Group(ids, from) end
		end)
	end)
	count.switch:SetPoint("RIGHT", -12, 0)
	function count.onOwn() Do(L["Count as one buff"], function() for _, id in ipairs(Copy(Members(P.sel[1]) or {})) do Leave(id) end end) end
	count.minis = {}
	local function Mini(i)
		local b = count.minis[i]
		if b then return b end
		b = CreateFrame("Button", nil, count)
		b:SetSize(23, 23)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.ring = Edge(b, 0, { 1, 0.82, 0 })
		b:SetScript("OnEnter", function(self)
			self:SetAlpha(1)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(NameOf(self.item), 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function(self) self:SetAlpha(self.on and 1 or 0.4) GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self) Do(L["Count as one buff"], function() Pair(P.sel[1], self.item.id) end) end)
		count.minis[i] = b
		return b
	end
	local showin = K.Line(when, 1, HIGH, L["Show in"], function() P.Go("showin", P.sel[1].tab) end)
	showin.line:Show()
	page.showin = showin
	-- The looks.
	look.rows = {}
	for i, each in ipairs(LOOKS) do
		local what, label = each[1], each[2]
		local row = Row(look, label, K.COL_W)
		row.what = what
		local function Set(value) Do(L[label], function() for _, item in ipairs(P.sel) do SetLook(item, what, value) end end) end
		if LISTS[what] then
			row.control = K.Picker(row, function(self)
				local options, now, current = {}, All(function(item) return LookOf(item, what) end), nil
				local values = ns.CooldownLookValues(what, Kind(P.sel[1]))
				for n, value in ipairs(values) do
					options[n] = { value = n, text = ns.COOLDOWN_LOOK[what].Text(value) }
					if value == now then current = n end
				end
				C.OpenList(self, options, current, function(n) Set(values[n]) end, nil, true)
			end)
		elseif what == "ring" then
			row.control = K.Switch(row, function(on) Set(on and "on" or "off") end)
		else
			row.control = K.Switch(row, Set)
		end
		row.control:SetPoint("RIGHT", -30, 0)
		C.Tip(row.control, ns.COOLDOWN_LOOK[what].tip)
		if each.to then row.go = ArrowTo(row, function() P.Go(each.to) end) end
		function row.onOwn() Set(nil) end
		look.rows[i] = row
	end

	function page:Refresh()
		local first, several = P.sel[1], #P.sel > 1
		local bar, tab, buff, other = IsBar(first), first.tab, IsBuff(first), IsOther(first)
		local on
		if bar then on = not Off(tab) end
		self.head:Set(NameOf(first) .. (several and " +" .. (#P.sel - 1) or ""), on)
		local clip, right = P.clip, 0
		self.copy:SetShown(not bar and not several)
		if not bar and not several then
			right = self.copy:Set(clip and clip.uid == first.uid and L["Copied"] or L["Copy"]) + 6
			self.copy:SetPoint("RIGHT", 0, 0)
		end
		local can = clip and not bar and clip.kind == Kind(first) and (several or clip.uid ~= first.uid)
		self.paste:Hide()
		if can then
			self.paste:Set(L["Paste %s"]:format(clip.name), false, nil, 230)
			self.paste:SetPoint("RIGHT", -right, 0)
		end
		-- When it shows.
		local mode, mine = All(ModeOf), Every(function(item) return (select(2, ModeOf(item))) end)
		when.own:SetShown(Any(function(item) return (select(2, ModeOf(item))) end))
		local n = 0
		for _, each in ipairs(buff and BUFF_MODES or MODES) do
			local offered = each == mode or not (each == "missing" and not buff and (bar or not Every(Aura))
				or each == "missingeach" and (bar or not Every(function(item) return Members(item) ~= nil end)))
			if offered then
				n = n + 1
				local b = Choice(n)
				b.mode = each
				b.mark:Mode(each, true)
				b.words:SetWidth(0)
				b.words:SetText(ModeWords(each))
				if b.words:GetStringWidth() > 104 then b.words:SetWidth(104) end
				b.mine:SetShown(each == mode and mine)
				b.follow:SetShown(each == mode and not mine)
				b:Show()
			end
		end
		for i = n + 1, #when.choices do when.choices[i]:Hide() end
		local y = K.TITLE_H + 1 + math.ceil(n / 2) * 32 + 3
		for _, row in ipairs({ power, any, early }) do
			row:SetShown(mode == "ready")
			if mode == "ready" then
				local value = All(function(item) return PartOf(item, row.part) end)
				y = row:Put(y, Any(function(item) return PartOwn(item, row.part) end))
				if row.switch then row.switch:SetValue(value) else row.box:Show1(value and ("%g"):format(value) or "") end
			end
		end
		local members = Members(first)
		local pairs1 = {}
		if buff and not bar and not several and (mode == "missing" or mode == "missingeach") then
			for _, item in ipairs(other and P.bars.other or P.bars[tab]) do
				if item ~= first and item.tab == tab then pairs1[#pairs1 + 1] = item end
			end
		end
		local counts = buff and not bar and (several or #pairs1 > 0)
		count:SetShown(counts and true or false)
		count.switch:SetShown(several)
		if counts then
			local per, lines = 5, math.max(1, math.ceil(#pairs1 / 5))
			count.high = math.max(HIGH, lines * 27 + 6)
			count:SetHeight(count.high)
			y = count:Put(y, not several and members ~= nil, several and 50 or math.min(per, #pairs1) * 27)
			if several then
				local lead = ns.CooldownBuffLead(first.id)
				count.switch:SetValue(lead ~= nil and Every(function(item) return ns.CooldownBuffLead(item.id) == lead end))
			end
			for i, item in ipairs(pairs1) do
				local b = Mini(i)
				local line = math.floor((i - 1) / per)
				local inLine = math.min(per, #pairs1 - line * per)
				b.item, b.on = item, Has(members, item.id)
				b:SetPoint("TOPRIGHT", -12 - (inLine - 1 - (i - 1) % per) * 27, -5 - line * 27)
				local ok, texture = pcall(GetTexture, item.id)
				b.icon:SetTexture(ok and texture or nil)
				b.ring:SetShown(b.on)
				b:SetAlpha(b.on and 1 or 0.4)
				b:Show()
			end
			for i = #pairs1 + 1, #count.minis do count.minis[i]:Hide() end
		end
		showin:SetShown(bar)
		if bar then
			showin:ClearAllPoints()
			showin:SetPoint("TOPLEFT", 0, -y)
			showin:SetSummary(P.ShowWords(ROW_KEY[tab]))
			y = y + HIGH
		end
		-- Its look.
		local down, seen = K.TITLE_H, 0
		for i, row in ipairs(look.rows) do
			local what = LOOKS[i][1]
			local fits = LookFits(what, tab, bar)
			row:SetShown(fits and true or false)
			if fits then
				seen = seen + 1
				local value = All(function(item) return LookOf(item, what) end)
				if LISTS[what] then
					row.control:SetWords(value == nil and "-" or ns.COOLDOWN_LOOK[what].Text(value))
				elseif what == "ring" then
					row.control:SetValue(Every(RingOn))
				else
					row.control:SetValue(value)
				end
				down = row:Put(down, Any(function(item) return LookOwn(item, what) end), (row.control:GetWidth() or 40) + 30)
				row.line:SetShown(seen > 1)
			end
		end
		look.title:SetShown(seen > 0)
		local high = math.max(y, seen > 0 and down or 0) + 3
		when:SetHeight(high)
		look:SetHeight(high)
		box:SetHeight(high)
		self.deep = UNDER + high
		Shield(when, bar and not on or Off(tab))
		-- (Show in isn't the icons': it stays, over the cover.)
		local over = when.shield and when.shield:IsShown() or false
		if showin.SetIgnoreParentAlpha then showin:SetIgnoreParentAlpha(over) end
		showin:SetFrameLevel(when:GetFrameLevel() + (over and 50 or 1))
		if self.head.switch then Shield(self.head.switch, bar and not IconsOn()) end
		Shield(look, bar and not on or Off(tab))
	end
end

-- A scene: its name, when and where it fits.
local TOWNS = { city = true, inn = true }
local SCENE_PLACES = { { "world", { "world", "city", "inn" } }, { "dungeon", { "dungeon" } }, { "raid", { "raid" } }, { "bg", { "bg" } }, { "city", { "city" } }, { "inn", { "inn" } } }
local function InPlace(group, places)
	for _, place in ipairs(places) do if not (group.places and (group.places.any or group.places[place])) then return false end end
	return true
end
local function FlipPlace(group, places)
	local on, now = InPlace(group, places), {}
	for _, other in ipairs(ns.COOLDOWN_RULE_PLACES) do if InPlace(group, { other[1] }) then now[other[1]] = true end end
	for _, place in ipairs(places) do now[place] = not on or nil end
	local all = true
	for _, other in ipairs(ns.COOLDOWN_RULE_PLACES) do all = all and now[other[1]] end
	group.places = all and { any = true } or now
end
-- A row of chips: its name, the chips at the right, on as many lines as they need.
local function ChipRow(parent, label, onPick)
	local row = Row(parent, label, WIDTH)
	row.chips = {}
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row, "TOPLEFT", 14, -20)
	function row:Chips(list) -- ({ words, on, value, tip } each)
		for i, each in ipairs(list) do
			local chip = self.chips[i]
			if not chip then
				chip = Chip(self, function(c) onPick(c.value) end)
				chip.green = true
				self.chips[i] = chip
			end
			chip.value, chip.tip = each[3], each[4]
			chip:Set(each[1], each[2])
		end
		for i = #list + 1, #self.chips do self.chips[i]:Hide() end
		self.high = LayChips(self, self.chips, #list, 12, WIDTH - 40 - self.name:GetStringWidth())
		self:SetHeight(self.high)
	end
	return row
end
local function RuleOf(id, words)
	ns.CloseRuleEditor()
	local group = ns.CooldownPlaceGroup(id)
	if not group then return end
	local was, before = ns.CooldownGroupText(group), Begin()
	ns.OpenRuleEditor({ key = "cdm", label = ns.CooldownGroupName(group), Text = function() return was end, SetText = function() end,
		Close = function(text)
			local now = ns.CooldownPlaceGroup(id)
			if not now then return end
			if not ns.SetCooldownGroupText(now, text) then ns.SetCooldownGroupText(now, was) end
			Commit(words, before)
		end })
end
function MAKE.scene(page)
	page.head = K.Head(page, P.Back)
	local function Group1() return ns.CooldownPlaceGroup(P.View().id) end
	page.del = Chip(page.head, function()
		if not P.sure then
			P.sure = true
			return P.Draw()
		end
		local id = P.View().id
		P.sure, P.scene = nil, 0
		P.stack = { { t = "home" } }
		KeysOff()
		Do(L["Delete"], function() ns.RemoveCooldownGroup(id) end)
	end)
	page.del.dark = true
	page.del:SetPoint("RIGHT", 0, 0)
	page.note = Text(page.head, K.WORD_FONT, "", "RIGHT", 0, AMBER)
	page.note:SetPoint("RIGHT", page.del, "LEFT", -10, 0)
	local box = K.Box(page, UNDER, 100)
	local name = Row(box, "Name", WIDTH)
	name.box = Input(name, 190, 24, function(text)
		local group = Group1()
		if group and text:find("%S") then Do(L["Name"], function() group.name = text:match("^%s*(.-)%s*$") end) else P.Draw() end
	end)
	name.box:SetPoint("RIGHT", -12, 0)
	name.line:Hide()
	local combat = ChipRow(box, "Combat", function(value) Do(L["Combat"], function() Group1().combat = value end) end)
	local place = ChipRow(box, "Location", function(value) Do(L["Location"], function() FlipPlace(Group1(), value) end) end)
	local order = Row(box, "Order", WIDTH)
	order.later = Chip(order, function() Do(L["Order"], function() ns.MoveCooldownGroup(P.View().id, 1) end) end)
	order.at = Text(order, K.VALUE_FONT, "", "RIGHT", 0)
	order.earlier = Chip(order, function() Do(L["Order"], function() ns.MoveCooldownGroup(P.View().id, -1) end) end)
	order.later:SetPoint("RIGHT", -12, 0)
	order.at:SetPoint("RIGHT", order.later, "LEFT", -10, 0)
	order.earlier:SetPoint("RIGHT", order.at, "LEFT", -10, 0)
	order.later.dark, order.earlier.dark = true, true
	local rule = K.Line(box, 1, HIGH, L["Rule"], function() RuleOf(P.View().id, L["Rule"]) end)
	rule.line:Show()
	page.name, page.combat, page.place, page.order, page.rule = name, combat, place, order, rule
	function page:Refresh()
		local group, i = Group1()
		if not group then return end
		local trouble = ns.CooldownGroupTrouble()
		self.head:Set(ns.CooldownGroupName(group))
		self.del:Set(P.sure and L["Sure?"] or L["Delete"])
		self.note:SetWidth(0)
		self.note:SetText(TroubleWords(trouble[i]) or "")
		local room = WIDTH - self.del:GetWidth() - 40 - self.head.title:GetStringWidth()
		if self.note:GetStringWidth() > room then self.note:SetWidth(math.max(1, room)) end
		name.box:Show1(group.name or "")
		local y = name:Put(0, false, 200)
		combat:SetShown(not group.cql)
		place:SetShown(not group.cql)
		if not group.cql then
			local list = {}
			for n, each in ipairs(ns.COOLDOWN_RULE_COMBATS) do list[n] = { each[2], group.combat == each[1], each[1] } end
			combat:Chips(list)
			y = combat:Put(y)
			list = {}
			for _, each in ipairs(SCENE_PLACES) do
				-- (A town of its own: only a scene from before, without the open world.)
				if not TOWNS[each[1]] or group.places and group.places[each[1]] and not InPlace(group, SCENE_PLACES[1][2]) then
					list[#list + 1] = { ns.COOLDOWN_PLACE_NAME[each[1]], InPlace(group, each[2]), each[2] }
				end
			end
			place:Chips(list)
			y = place:Put(y)
		end
		local count = #ns.CooldownPlaceGroups()
		order:SetShown(count > 1)
		if count > 1 then
			order.earlier:Set("<")
			order.later:Set(">")
			order.at:SetText(i .. " / " .. count)
			order.earlier:SetAlpha(i > 1 and 1 or 0.4)
			order.later:SetAlpha(i < count and 1 or 0.4)
			y = order:Put(y, false, 160)
		end
		rule:ClearAllPoints()
		rule:SetPoint("TOPLEFT", 0, -y)
		rule:SetSummary(group.cql and ns.ColoredRule(group.cql) or "")
		box:SetHeight(y + HIGH)
		self.deep = UNDER + y + HIGH
	end
end

-- When a bar shows in CineMode: its row of the shared lists (UI/GridRows.lua).
local shows = {}
local function ShowRow(key)
	local show = shows[key]
	if show then return show end
	local function Key1() return key end
	local parts
	local function SetAlways(value)
		local setting = ns.CINE_SHOW_SETTING[key]
		if setting then DB()[setting] = value return end
		parts.keepFollowers("cineShow", ns.IsCineShowOn)
		DB().cineShow[key] = value
	end
	parts = ns.ListRowParts(Key1, ns.FRAME_COLUMNS, nil, SetAlways)
	local label
	local choices = {}
	for _, row in ipairs(ns.COMBAT_SHOW) do
		if row.key == key then label = row.label end
		for _, tab in ipairs(BARS) do if ROW_KEY[tab] == row.key then choices[#choices + 1] = { row.key, row.label } end end
	end
	show = { key = key, label = label or key, parts = parts, SetAlways = SetAlways }
	-- (A row of the kind the other pages show, never seen: the rule editor's way in and out of its ticks is its own.
	-- Made the first time its rule is opened: the page's first view asks for all four bars' words.)
	function show.RuleTarget()
		local row = show.row
		if not row then
			local kit = setmetatable({ controls = {}, Refresh = function() end }, { __index = ns.GRID_KIT })
			row = ns.GridRow(kit, P.hold, 0, { edit = true }, {
				always = { isOn = function() return ns.IsCineShowOn(key) end, set = SetAlways }, menus = parts.menus,
				follow = { key = Key1, choices = function() return choices end }, hiddenAlpha = { key = Key1 },
				rule = { key = Key1, label = function() return show.label end, grid = parts.grid, words = parts.words, apply = parts.apply } })
			row.searchSkip = true
			row.RowId = nil
			show.row = row
		end
		return row.RuleTarget()
	end
	shows[key] = show
	return show
end
local function RuleText(key)
	local text = DB().frameRules and DB().frameRules[key]
	return type(text) == "string" and text:find("%S") and text or nil
end
local function Leader(show)
	local leader = ns.RowLeader(show.key)
	if not leader then return nil end
	for _, row in ipairs(ns.COMBAT_SHOW) do if row.key == leader then return row.label end end
	return leader
end
function P.ShowWords(key)
	local show = ShowRow(key)
	local leader, text = Leader(show), RuleText(key)
	if leader then return L["Follows %s"]:format(leader) end
	if text then return L["Rule"] end
	if ns.IsCineShowOn(key) then return L["Always"] end
	local on = ChosenIn(show.parts.menus)
	return #on == 0 and L["Never"] or on[1] .. (#on > 1 and " +" .. (#on - 1) or "")
end
local ALL_SHOW = {}
for i, name in ipairs(SHOW_TABLES) do ALL_SHOW[i] = name end
P.showLists = ALL_SHOW -- (the in-game test keeps them)

-- All the bars at once (the first view's Show in, its id "all"): the lead's row is what's shown and changed, and the bars
-- that show when it does get the same change. A bar with its own keeps it. Nothing saved for it: the bars' rows, as ever.
do -- (P's, not locals of the file: it has near all the 200 Lua allows)
	-- (Essentials, or the bar it follows.)
	local function Lead()
		local key = ns.FollowKey(ROW_KEY.essential)
		for _, tab in ipairs(BARS) do if ROW_KEY[tab] == key then return key end end
		return ROW_KEY.essential
	end
	local function Alike(a, b)
		if ns.FollowKey(a) == ns.FollowKey(b) then return true end
		if ns.RowLeader(a) or ns.RowLeader(b) then return false end
		local alpha, text = DB().rowHiddenAlpha or {}, RuleText(a)
		if text ~= RuleText(b) or alpha[a] ~= alpha[b] then return false end
		if text then return true end
		local on = ns.IsCineShowOn(a) and true or false
		if on ~= (ns.IsCineShowOn(b) and true or false) then return false end
		if on then return true end
		local one, two = ShowRow(a).parts.menus, ShowRow(b).parts.menus
		for m, menu in ipairs(one) do
			for i, entry in ipairs(menu) do if entry[2]() ~= two[m][i][2]() then return false end end
		end
		return true
	end
	-- The bars that go along with the lead (itself first), and the ones with their own.
	local function Together()
		local lead = Lead()
		local with, own = { lead }, {}
		for _, tab in ipairs(BARS) do
			local key = ROW_KEY[tab]
			if key ~= lead then
				if Alike(key, lead) then with[#with + 1] = key else own[#own + 1] = tab end
			end
		end
		return with, own
	end
	-- What changed on the lead since before (Begin's), on those that go along too. One that follows it does already.
	local function Spread(with, before)
		local lead = with[1]
		for _, name in ipairs(ALL_SHOW) do
			local was, now = before[name][1], DB()[name]
			if type(now) == "table" and not Equal((type(was) == "table" and was or {})[lead], now[lead]) then
				for i = 2, #with do
					if ns.FollowKey(with[i]) ~= ns.FollowKey(lead) then now[with[i]] = Copy(now[lead]) end
				end
			end
		end
	end
	-- A bar with its own shows when the rest do.
	local function Join(key)
		local db, lead = DB(), Lead()
		for _, name in ipairs({ "rowFollow", "frameRules", "rowHiddenAlpha" }) do
			if type(db[name]) == "table" then db[name][key] = db[name][lead] end
		end
		for _, column in ipairs(ns.FRAME_COLUMNS) do
			if type(db[column[3]]) == "table" then db[column[3]][key] = column[2](lead) and true or false end
		end
	end
	function P.AllShowWords()
		local _, own = Together()
		return #own > 0 and L["Mixed"] or P.ShowWords(Lead())
	end
	P.Lead, P.Together, P.Spread, P.Join = Lead, Together, Spread, Join
end

function MAKE.showin(page)
	page.head = K.Head(page, P.Back)
	local function ForAll() return P.View().id == "all" end
	local function Show() return ShowRow(ForAll() and P.Lead() or ROW_KEY[P.View().id]) end
	local function Change(words, fn)
		if not ForAll() then return Do(words, fn, true) end
		local before, with = Begin(true), P.Together()
		fn()
		P.Spread(with, before)
		Commit(words, before)
	end
	local box = K.Box(page, UNDER, 100)
	local always = Row(box, "Always", WIDTH)
	always.line:Hide()
	always.switch = K.Switch(always, function(on) Change(L["Show in"], function() Show().SetAlways(on) end) end)
	always.switch:SetPoint("RIGHT", -12, 0)
	function always.onOwn()
		Do(L["Show in"] .. " > " .. L["Default"], function()
			for _, key in ipairs(ForAll() and P.Together() or { Show().key }) do
				for _, name in ipairs(ALL_SHOW) do
					local usual = Studio.ProfileDefault(name)
					if type(DB()[name]) == "table" then DB()[name][key] = Copy(type(usual) == "table" and usual[key] or nil) end
				end
			end
		end, true)
	end
	local function Flip(entry) Change(L["Show in"], entry[3]) end
	local combat, place = ChipRow(box, "Combat", Flip), ChipRow(box, "Location", Flip)
	-- The bars with their own, on the page for them all: clicked, one shows with the rest.
	local owns = ChipRow(box, "Own", function(tab) Do(L["Show in"] .. " > " .. L[NAMES[tab]], function() P.Join(ROW_KEY[tab]) end, true) end)
	page.owns = owns
	local rule = K.Line(box, 1, HIGH, L["Rule"], function()
		ns.CloseRuleEditor()
		local before, target = Begin(true), Show().RuleTarget()
		local with = ForAll() and P.Together()
		if with then
			target.label = L[PAGE]
			-- (The lead following one of the bars it leads would go round.)
			if target.follow and not ns.RowLeader(with[1]) then target.follow = nil end
		end
		local function Wrap(fn)
			return fn and function(...)
				local got = fn(...)
				if with then P.Spread(with, before) end
				Commit(L["Rule"], before)
				before = Begin(true)
				return got
			end
		end
		target.Close, target.ResetToGrid = Wrap(target.Close), Wrap(target.ResetToGrid)
		if target.follow then target.follow.set = Wrap(target.follow.set) end
		if target.opacity then target.opacity.set = Wrap(target.opacity.set) end
		ns.OpenRuleEditor(target)
	end)
	rule.line:Show()
	page.always, page.combat, page.place, page.rule, page.Show1 = always, combat, place, rule, Show
	local function Chips(row, ...)
		local list = {}
		for _, menu in ipairs({ ... }) do
			for _, entry in ipairs(menu) do list[#list + 1] = { entry[1], entry[2](), entry, entry[5] } end
		end
		-- (The world first, battlegrounds last, as a scene's: the lists have them first.)
		if row == place then table.insert(list, table.remove(list, 1)) end
		row:Chips(list)
	end
	function page:Refresh()
		local show = Show()
		local key, on = show.key, ns.IsCineShowOn(show.key)
		local leader, text = Leader(show), RuleText(key)
		self.head:Set((ForAll() and L[PAGE] or L[NAMES[P.View().id]]) .. ": " .. L["Show in"])
		always.switch:SetValue(on)
		local own, with, apart = false, { key }, {}
		if ForAll() then with, apart = P.Together() end
		for _, name in ipairs(ALL_SHOW) do
			local usual, now = Studio.ProfileDefault(name), DB()[name]
			for _, each in ipairs(with) do
				local a, b = type(now) == "table" and now[each] or nil, type(usual) == "table" and usual[each] or nil
				own = own or a ~= b
			end
		end
		local y = always:Put(0, own)
		Chips(combat, show.parts.menus[1], show.parts.menus[2])
		Chips(place, show.parts.menus[3])
		y = combat:Put(y)
		y = place:Put(y)
		-- (Followed or by a rule: those decide, not these.)
		Shield(always, leader or text)
		Shield(combat, on or leader or text)
		Shield(place, on or leader or text)
		rule:ClearAllPoints()
		rule:SetPoint("TOPLEFT", 0, -y)
		rule:SetSummary(leader and L["Follows %s"]:format(leader) or text and ns.ColoredRule(text) or "")
		y = y + HIGH
		owns:SetShown(#apart > 0)
		if #apart > 0 then
			for i, tab in ipairs(apart) do apart[i] = { L[NAMES[tab]], false, tab, L["Show it with the rest"] } end
			owns:Chips(apart)
			y = owns:Put(y)
		end
		box:SetHeight(y)
		self.deep = UNDER + y
	end
end

-- Everything again: the scenes, the stage, and the page that's up.
function P.Draw()
	if not (P.under and P.under:IsVisible()) then return end
	if P.scene ~= 0 and not ns.CooldownPlaceGroup(P.scene) then P.scene = 0 end
	local view = P.View()
	if view.t == "sel" and #P.sel == 0 or view.t == "scene" and not ns.CooldownPlaceGroup(view.id)
		or view.t == "other" and #P.bars.other == 0 then
		P.stack = { { t = "home" } }
		wipe(P.sel)
		KeysOff()
		view = P.View()
	end
	local page = P.pages[view.t]
	if not page then
		page = CreateFrame("Frame", nil, P.under)
		page:SetAllPoints()
		page.searchSkip = view.t ~= "home" -- (the stands say them: MakeStands)
		P.pages[view.t] = page
		MAKE[view.t](page)
	end
	for _, each in pairs(P.pages) do if each ~= page then each:Hide() end end
	page:Show()
	P.DrawStrip()
	P.DrawStage()
	page:Refresh()
	-- (More than there's room for: the page scrolls.)
	local high = STRIP + STAGE + 8 + math.max(page.deep or 0, 260)
	if P.high ~= high then
		P.high = high
		P.root:SetHeight(high)
		if P.FitHeight then P.FitHeight(P.content) end
	end
end

-- The names the page's old tabs had: where what they showed is now. Gives this page's name, or nil for another's.
function ns.CooldownOldPage(name)
	if name ~= "Cooldown Manager Style" then return (name == "HUD:cdm" or name == "Cooldown Settings") and PAGE or nil end
	if P.under and P.under:IsVisible() then
		P.Home()
		P.Go("icons")
	else
		P.next = "icons"
	end
	return PAGE
end

-- For the search: each setting by its name, each opening where it is and glowing there. One small frame each, made
-- once with the page.
local function MakeStands()
	local stands = CreateFrame("Frame", nil, P.root)
	stands:SetAllPoints(P.stage)
	stands:EnableMouse(false)
	P.stands = stands
	local function Stand(label, key, open, find)
		local f = CreateFrame("Frame", nil, stands)
		f:SetAllPoints(P.stage)
		f.searchAlways, f.searchLabel, f.settingKey = true, label, key
		function f.openSection()
			P.List()
			P.stack = { { t = "home" } }
			wipe(P.sel)
			open()
			if P.under:IsVisible() then P.asked = nil P.Draw() else P.asked = P.stack end -- (the page about to show opens there)
			local at = find and find()
			if at and at:IsShown() then f:SetAllPoints(at) end
		end
		return f
	end
	for view, rows in pairs(ROWS) do
		for _, row in ipairs(rows) do
			Stand(L[TITLE[view]] .. " > " .. L[row.l], row.k or row.keys and row.keys[1], function() P.Go(view) end, function()
				for _, frame in ipairs(P.pages[view] and P.pages[view].box.rows or {}) do if frame.row == row then return frame end end
			end)
		end
	end
	Stand(L["Flash"], "cooldownFlash", function() P.Go("flash") end, function() return P.pages.flash and P.pages.flash.head.switch end)
	for _, tab in ipairs(BARS) do
		local function Open()
			P.sel[1] = P.items[tab]
			P.Go("sel")
		end
		Stand(L[NAMES[tab]] .. " > " .. L["When it shows"], ns.CDM_TABS[tab], Open)
		for i, each in ipairs(LOOKS) do
			local what = each[1]
			P.sel[1] = P.items[tab] or { tab = tab, uid = tab }
			if LookFits(what, tab, true) then
				Stand(L[NAMES[tab]] .. " > " .. L[each[2]], what == "stacks" and "cooldownStacks" or nil, Open, function()
					return P.pages.sel and P.pages.sel.look.rows[i]
				end)
			end
		end
		wipe(P.sel)
		local label = ROW_KEY[tab]
		for _, row in ipairs(ns.COMBAT_SHOW) do if row.key == label then label = row.label end end
		local show = Stand(label, nil, function()
			Open()
			P.Go("showin", tab)
		end, function() return P.pages.showin and P.pages.showin.always end)
		show.RowId = function() return ROW_KEY[tab] end
	end
	Stand(L[PAGE] .. " > " .. L["Show in"], nil, function() P.Go("showin", "all") end, function() return P.pages.showin and P.pages.showin.always end)
	Stand(L["Add scene"], "cooldownPlaceGroups", function() end, function() return P.strip end)
end

-- The game's own Cooldown Manager window --------------------------------------------------------------------------------------------
-- Opened beside the options window, almost a panel of it: clicked again, or the page left, it closes. Its own place kept
-- and put back as it closes, unless it's dragged. (Kept from the page before, 2026-11-19.)
local function MakeOpener(canvas)
	local b = CreateFrame("Button", nil, canvas)
	b:SetHeight(22)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(18, 18)
	b.icon:SetPoint("LEFT")
	b.icon:SetTexture("Interface\\Icons\\Spell_Nature_TimeStop")
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.words = Text(b, "GameFontNormalSmall", "", "LEFT", 24)
	b.searchSkip = true
	b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 1, 1) end)
	b:SetScript("OnLeave", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	local mine, saved, hooked = false, nil, false
	local function Window()
		if not _G.CooldownViewerSettings and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_CooldownViewer") end
		local frame = _G.CooldownViewerSettings
		return type(frame) == "table" and type(frame.Show) == "function" and frame or nil
	end
	local function Label()
		local frame = _G.CooldownViewerSettings
		b.open = type(frame) == "table" and frame:IsShown() and true or false
		b.words:SetText(b.open and L["Close CDM"] or L["Open CDM"])
		b:SetWidth(26 + b.words:GetStringWidth())
	end
	local function Hook(frame)
		if hooked then return end
		hooked = true
		frame:HookScript("OnShow", Label)
		frame:HookScript("OnHide", function(self)
			mine = false
			Label()
			local back = saved
			saved = nil
			if not back then return end
			pcall(self.ClearAllPoints, self)
			for _, point in ipairs(back) do pcall(self.SetPoint, self, unpack(point)) end
			if #back == 0 then pcall(self.SetPoint, self, "CENTER", UIParent, "CENTER", 0, 0) end
		end)
		if type(frame.StartMoving) == "function" then hooksecurefunc(frame, "StartMoving", function() saved = nil end) end
	end
	b:SetScript("OnClick", function()
		local frame = Window()
		if not frame then return end
		Hook(frame)
		if frame:IsShown() then
			pcall(frame.Hide, frame)
			return Label()
		end
		pcall(frame.Show, frame)
		local window = ns.OptionsWindowOf(canvas)
		if window and window ~= frame then
			local points = {}
			for i = 1, ns.NumPoints(frame) do
				local ok, point, to, toPoint, x, y = pcall(frame.GetPoint, frame, i)
				if ok and point then points[#points + 1] = { point, to, toPoint, x, y } end
			end
			saved = points
			pcall(frame.ClearAllPoints, frame)
			pcall(frame.SetPoint, frame, "TOPLEFT", window, "TOPRIGHT", 6, -30)
		end
		mine = true
		Label()
	end)
	canvas:HookScript("OnHide", function()
		local frame = mine and _G.CooldownViewerSettings
		mine = false
		if frame and frame:IsShown() then pcall(frame.Hide, frame) end
	end)
	-- (On the path's line, left of the page menu's dots; away while the search box is open in its place.)
	function b.Place()
		local dots, box = ns.HubMenuButton(PAGE)
		local frame = Window()
		if not dots or not frame then return b:Hide() end
		Hook(frame)
		Label()
		b:ClearAllPoints()
		b:SetPoint("RIGHT", dots, "LEFT", -10, 0)
		b:SetFrameLevel(dots:GetFrameLevel() + 1)
		b:SetShown(not box:IsShown())
		if not b.watching then
			b.watching = true
			box:HookScript("OnShow", function() b:Hide() end)
			box:HookScript("OnHide", function() b:Show() end)
		end
	end
	return b
end

-- The page itself ----------------------------------------------------------------------------------------------------------------------
function ns.CreateCooldownPage(kit)
	local canvas, content = kit.CreateScrollPage()
	canvas:Hide()
	P.canvas, P.content, P.FitHeight = canvas, content, kit.FitContentHeight
	content.fitTail = 0
	content.tabbedPage = true -- (one page, no tab line: its name and switch are on the path's line)
	local title = kit.Label(content, "GameFontNormalLarge", L[PAGE])
	title:SetPoint("TOPLEFT", content, "TOPLEFT", 8, 0)
	local intro = kit.PageIntro(content, title, L["CineMode hides the Cooldown Manager: pick when it shows."])
	-- (Its switch is the icon's, showInCooldowns, on the path's line; handleCooldowns off: More's Spell icons.)
	-- (Name and line of words: said on the path's line.)
	title:SetAlpha(0)
	intro:SetAlpha(0)
	P.title = title
	ns.LinkPointer(content, { "cooldowns" })
	local function MakeBody()
		P.List()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -8)
		root:SetSize(WIDTH, STRIP + STAGE + 8 + 260)
		P.root = root
		P.hold = CreateFrame("Frame", nil, root)
		P.hold:SetSize(1, 1)
		P.hold.searchSkip = true
		P.hold:Hide()
		P.strip = CreateFrame("Frame", nil, root)
		P.strip:SetPoint("TOPLEFT")
		P.strip:SetSize(WIDTH, 26)
		P.strip.searchSkip = true
		local stage = CreateFrame("Button", nil, root)
		stage:SetPoint("TOPLEFT", 0, -STRIP)
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip, stage.searchSkip = true, true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		stage:SetScript("OnClick", function() if #P.stack > 1 then P.Home() end end)
		P.stage = stage
		ns.SetOnUpdate(stage, OnUpdate)
		P.none = Text(stage, "GameFontDisable", L["Nothing in the Cooldown Manager right now."], "CENTER", 0)
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = Text(P.undo, "GameFontHighlightSmall", L["Undo"], "RIGHT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("TOPRIGHT", -12, -4)
		P.undo:SetFrameLevel(stage:GetFrameLevel() + 60)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", P.Undo)
		P.under = CreateFrame("Frame", nil, root)
		P.under:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -8)
		P.under:SetPoint("BOTTOMRIGHT")
		P.opener = MakeOpener(canvas)
		-- Esc, heard only while a page is open under the stage, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		KeysOn, KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or #P.stack < 2 or C.ListShown() then return false end
			P.Back()
			return true
		end)
		local function Again()
			P.List()
			P.Draw()
		end
		keys:SetScript("OnEvent", function(_, event, name)
			if event == "PLAYER_REGEN_DISABLED" then KeysOff()
			elseif event == "PLAYER_REGEN_ENABLED" then if #P.stack > 1 then KeysOn() end
			-- (The game's Cooldown Manager turned on while the page is open: its spells again, and once more as its bars fill.)
			elseif type(name) == "string" and name:lower() == "cooldownviewerenabled" then
				Again()
				C_Timer.After(0.5, function() if root:IsVisible() then Again() end end)
			end
		end)
		root:SetScript("OnShow", function()
			keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			keys:RegisterEvent("PLAYER_REGEN_ENABLED")
			keys:RegisterEvent("CVAR_UPDATE")
		end)
		root:SetScript("OnHide", function()
			keys:UnregisterAllEvents()
			KeysOff()
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		-- What Reset page puts back.
		for _, list in ipairs({ TABLES, TAB_KEYS[1], TAB_KEYS[2], TAB_KEYS[3], FLASH_KEYS, { "handleCooldowns", "cdmStyle", TabKey(1), TabKey(2), TabKey(3), "cooldownKeybinds",
			"cooldownFollowNumbers", "cooldownShowNumbers", "cooldownSpellNotBuff", ns.CDM_TABS.essential, ns.CDM_TABS.utility, ns.CDM_TABS.buffs,
			ns.CDM_TABS.bars } }) do
			for _, key in ipairs(list) do if key ~= "cooldownGroupNextId" then kit.RecordKey(content, key) end end
		end
		for _, list in ipairs(ALL_SHOW) do
			kit.RecordKey(content, list)
			for _, tab in ipairs(BARS) do ns.GRID_KIT.RecordRow(content, list, ROW_KEY[tab]) end
		end
		kit.OnReset(content, function()
			local cdm = Studio.frames.cdm
			if cdm and cdm.refresh then cdm.refresh() end
			Apply()
			P.List()
			P.Draw()
		end)
		MakeStands()
		-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
		kit.AddControl({ owner = stage, debugName = PAGE .. " page", Refresh = function()
			if quiet or not stage:IsVisible() then return end
			P.List()
			P.Draw()
		end })
		canvas:SetScript("OnShow", kit.PageShown(function()
			-- (Shown twice in one frame, as the hub does when it changes pages: the second still knows where to open.)
			local view = P.next
			P.List()
			P.stack = P.asked or { { t = "home" } }
			if not P.asked then wipe(P.sel) end
			if view then P.stack = { { t = "home" }, { t = view } } end
			kit.Refresh()
			C_Timer.After(0, function()
				P.next, P.asked = nil, nil
				P.opener.Place()
				Moved()
			end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	kit.RegisterSubpage(canvas, PAGE, L[PAGE])
	-- (For the tests that open the page at a bar.)
	ns.CdmShowSpells = function(group)
		P.List()
		P.Home()
		if group and P.items[group] then P.Pick(group) end
	end
end
end) -- (ns.Module "style")

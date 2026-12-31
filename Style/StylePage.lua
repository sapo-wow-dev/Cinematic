-- Cinematic: Style, one page (Tools/style-one-page-plan.md; the choices in the picture since 2026-12-26, the user on the
-- one before: "mostly just previewer": Tools/style-picture-mock.src.html). First a stage with one of everything a theme
-- dresses, each with its name and its choice under it: the theme's, your own, or off. The themes in a strip under it, and
-- one line, More: the parts with no sample, then fonts, bars and shapes. Style has no switch: it sits on Interface, over the game's own
-- frames only (Core.lua's OWN_LOOKS); Names and Visions have a box of their own.
-- What a choice sets: a part's page switch (Off), styleThemeReach<part> (a theme picked leaves My own and Off alone,
-- StyleThemes.lua), and, back on Theme, that part's settings as the theme has them; yours are kept beside
-- (styleOwnKept<part>) for My own. Every change is one step of Undo.
-- Cost: made the first time the page is opened and kept; drawn on a change or a hover, nothing a frame.
local _, ns = ...
ns.Module("style", function()
local K, Studio = ns.RowKit, ns.Studio
if not (K and Studio and Studio.frames and Studio.frames.general and ns.StyleThemeWrites) then return end
local L, C = ns.L, Studio.C
local LOOK, Same = ns.LOOK_C, K.Same
local WIDTH, GAP = K.WIDTH, 8
local STAGE, STAGE_LOW, STAGE_SET = 322, 146, 268 -- (the first view's, the pages' under it, the theme builder's)
local STRIP, LINE, ROW = 98, 36, 28
local HALF = math.floor(WIDTH / 2) -- (two columns)
local HIGH = 536 -- (all of it: to the window's bottom, no scroll bar)
local PAGE, REACH, KEPT = "Style General", "styleThemeReach", "styleOwnKept"
local P = { view = "home", pages = {}, rows = {} }
ns.stylePage = P

-- The parts -----------------------------------------------------------------------------------------------
-- kind: 3 Theme, My own, Off; 2 On, Off; 1 Theme, My own; "names". page: the one its name opens. switch: its look's
-- (a Vision's off counts as My own: it's off on its own page). reach: its part of a theme, more: one that goes with it.
-- into: has no row, goes with that one (Cast Bars by Unit Frames' own switch over them). all: every part into it at once.
-- piece: its own on the stage. frame: whose refresh its switch needs, past the themes' own.
local PARTS = {
	{ id = "Names", group = "Names", kind = "names", page = "Name Style", piece = "name", icon = "INV_Misc_Note_01" },
	{ id = "Unit Frames", group = "Interface", kind = 3, page = "Unit Style", switch = "ufStyle", reach = "Unit", piece = "unit" },
	{ id = "Unit Frame Cast Bars", group = "Interface", kind = 2, page = "Unit Cast Style", switch = "unitCastStyle", into = "Unit Frames" },
	{ id = "Personal Resources", group = "Interface", kind = 3, page = "Personal Style", switch = "prdStyle", reach = "Personal", piece = "prd" },
	{ id = "Raid Frames", group = "Interface", kind = 3, page = "Raid Style", switch = "rfStyle", reach = "Raid", piece = "raid" },
	{ id = "Action Bars", group = "Interface", kind = 3, page = "Action Style", switch = "abStyle", reach = "Bars", piece = "action" },
	{ id = "Cooldown Manager", group = "Interface", kind = 2, page = "Cooldown Manager", switch = "cdmStyle", frame = "cdm" },
	{ id = "Nameplates", group = "Interface", kind = 3, page = "Nameplate Style", switch = "handlePlateStyle", reach = "Plates", more = "Casts", piece = "plate" },
	{ id = "Tooltips", group = "Interface", kind = 3, page = "Tooltip Style", switch = "tooltipStyle", reach = "Tooltips" },
	{ id = "Minimap", group = "Interface", kind = 2, page = "Minimap Style", switch = "minimapStyle", reach = "Minimap" },
	{ id = "Chat", group = "Interface", kind = 2, page = "Chat Style", switch = "chatStyle", frame = "chat" },
	{ id = "Combat Text", group = "Interface", kind = 2, page = "Combat Text Style", switch = "combatTextStyle", reach = "CombatText", frame = "ct" },
	{ id = "Text on You", group = "Interface", kind = 2, page = "Self Text Style", switch = "selfTextStyle", frame = "self", into = "Combat Text" },
	{ id = "Visions", group = "Visions", kind = 1, page = "Visions Style", all = true },
	{ id = "All Visions", group = "Visions", kind = 1, page = "Visions Style", switch = "visionsStyle", reach = "AllVisions", into = "Visions" },
	{ id = "Damage Vision", group = "Visions", kind = 1, page = "Damage Vision", switch = "damageVisionLook", reach = "Damage", into = "Visions" },
	{ id = "Range Vision", group = "Visions", kind = 1, page = "Range Vision", switch = "rangeHintStyle", reach = "Range", into = "Visions" },
	{ id = "Quest Vision", group = "Visions", kind = 1, page = "Quest Vision", switch = "questTalkStyled", switch2 = "questItemStyle", reach = "Quest", into = "Visions" },
	{ id = "Roll Vision", group = "Visions", kind = 1, page = "Roll Vision", switch = "rollStyle", reach = "Roll", into = "Visions" },
	{ id = "Emote Vision", group = "Visions", kind = 1, page = "Emote Vision", switch = "emoteStyle", reach = "Emote", into = "Visions" },
	{ id = "Card Vision", group = "Visions", kind = 1, page = "Card Vision", reach = "Cards", into = "Visions" },
}
P.PARTS = PARTS
for _, part in ipairs(PARTS) do
	if part.reach and (part.kind == 3 or part.kind == 1) then ns.DEFAULTS[KEPT .. part.reach] = "" end
end

-- (One this client has.)
local function Here(part)
	return ns.PageMade(part.page) and not (ns.PageGone and ns.PageGone(part.page)) and (not part.switch or ns.DEFAULTS[part.switch] ~= nil)
end
-- The parts going with a row, called one by one.
local function Into(part, run, ...)
	for _, each in ipairs(PARTS) do if each.into == part.id and Here(each) then run(each, ...) end end
end

local function DB() return ns.GetDB and ns.GetDB() or ns.db or {} end
local function Set(key)
	local value = DB()[key]
	if value == nil then value = ns.DEFAULTS[key] end
	return value
end
local function Interface() return Set("styleGeneral") ~= false end

-- Settings beside each other in one word (a profile and a share code carry it as any other): key=type:value;...
local function Safe(text) return (tostring(text):gsub("[%%;=:]", function(c) return ("%%%02X"):format(c:byte()) end)) end
local function Plain(text) return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end
local function Pack(writes)
	local db, list = DB(), {}
	for _, each in ipairs(writes) do
		local value = db[each[1]]
		local kind = type(value)
		if kind == "string" or kind == "number" or kind == "boolean" then
			list[#list + 1] = Safe(each[1]) .. "=" .. kind:sub(1, 1) .. ":" .. Safe(value)
		end
	end
	return table.concat(list, ";")
end
local function Unpack(text, part, writes)
	for key, kind, value in tostring(text or ""):gmatch("([^;=]+)=(%a):([^;]*)") do
		key, value = Plain(key), Plain(value)
		if kind == "n" then value = tonumber(value) elseif kind == "b" then value = value == "true" end
		-- (Only that part's own: a shared code's word is a stranger's.)
		local at = ns.ThemePartOf(key)
		-- (Which plate theme is on counts as Nameplates' own too, no part's by its name.)
		if key == "plateTheme" then at = "Plates" end
		if value ~= nil and at and (at == part.reach or at == part.more) and ns.KnownProfileSetting(key, value) then
			writes[#writes + 1] = { key, value }
		end
	end
	return writes
end

-- What a part shows now: "theme", "own", "off", "on"; Names: the card picked, nil for none.
local edited = {}
local function Edited()
	for key in pairs(edited) do edited[key] = nil end
	return ns.StylePartsEdited(edited)
end
local function Differs(part) -- (from the theme's: settings of its own, or a plate theme of its own)
	return edited[part.reach] or part.more and edited[part.more]
		or part.reach == "Plates" and (Set("plateTheme") or "main") ~= "main"
end
local function Own(part) return Set(REACH .. part.reach) == false or Differs(part) end
-- (P.sets: the Class and Basic sets, Style/Class/StyleBuilder.lua; without it the themes are the strip, as ever.)
local function Takes(part) return P.sets ~= nil and P.sets.Takes(part) end -- (Class is on: it says what this part shows)
local State
local function AllOf(part, found) if State(part) ~= "theme" then found.own = true end end
local found = {}
function State(part)
	if part.all then -- (one on its own: My own)
		found.own = nil
		Into(part, AllOf, found)
		return found.own and "own" or "theme"
	end
	if Takes(part) then return P.sets.State(part) end
	if part.kind == "names" then return Set("plateNameStyle") ~= false and ns.NameThemePicked() or nil end
	local on = (not part.switch or Set(part.switch) ~= false) and (not part.switch2 or Set(part.switch2) ~= false)
	if part.kind == 2 then return on and "on" or "off" end
	if not on and part.kind == 3 then return "off" end
	return (not on or Own(part)) and "own" or "theme"
end
P.State = function(part) Edited() return State(part) end
-- Under a switch that's off (Interface's, or Unit Frames' over their cast bars): grey.
local function Grey(part) return part.group == "Interface" and ns.MasterOff(part.switch) and true or false end

-- What a choice writes, onto writes.
local Choose
local function ChooseOf(part, value, writes) if State(part) ~= value then Choose(part, value, writes) end end
function Choose(part, value, writes, plain)
	if not plain and Takes(part) then return P.sets.Choose(part, value, writes) end
	if part.all then
		Into(part, ChooseOf, value, writes)
		return writes
	end
	local function Put(key, to) writes[#writes + 1] = { key, to } end
	if part.kind == "names" then
		for _, each in ipairs(ns.NameThemeWrites(value) or {}) do writes[#writes + 1] = each end
		Put("plateNameStyle", true)
		return writes
	end
	if part.kind == 2 then
		Put(part.switch, value == "on")
		if part.reach then Put(REACH .. part.reach, value == "on") end -- (Off: a theme picked leaves it off)
		Into(part, ChooseOf, value, writes)
		return writes
	end
	local was = State(part)
	local reach = value == "theme"
	Put(REACH .. part.reach, reach)
	if part.more then Put(REACH .. part.more, reach) end
	if part.switch then Put(part.switch, value ~= "off") end
	if part.switch2 then Put(part.switch2, value ~= "off") end
	if value == "theme" then
		local themes = ns.StylePartWrites(part.reach, {})
		if part.more then ns.StylePartWrites(part.more, themes) end
		if part.reach == "Plates" then themes[#themes + 1] = { "plateTheme", "main" } end
		if Differs(part) then Put(KEPT .. part.reach, Pack(themes)) end
		for _, each in ipairs(themes) do writes[#writes + 1] = each end
	-- (From Off too, while what's there is the theme's still: Theme, Off, My own.)
	elseif value == "own" and (was == "theme" or was == "off" and not Differs(part)) and Set(KEPT .. part.reach) ~= "" then
		Unpack(Set(KEPT .. part.reach), part, writes)
		Put(KEPT .. part.reach, "")
	end
	return writes
end

-- Changes ---------------------------------------------------------------------------------------------------
local function Frame() return Studio.frames.general end
-- Everything a change here can touch, drawn again (Undo's too).
Frame().refresh = function()
	ns.ShowStyleTheme()
	for _, id in ipairs({ "cdm", "ct", "self" }) do
		local f = Studio.frames[id]
		if f and f.refresh then ns.Guard(f.refresh) end
	end
	P.Draw()
end
-- (A change refreshes the frame, the page's controls and us, each asking for the page again: drawn once, after.)
function P.Once(run, ...)
	P.held = true
	local ok, err = pcall(run, ...)
	P.held = nil
	P.Draw()
	if not ok then error(err, 0) end
end
local function Write(words, writes)
	if #writes == 0 then return end
	-- (Every change here, as a theme picked: the frames it dresses can't all be touched in a fight.)
	if not ns.StyleThemeOutOfFights() then return P.Draw() end
	P.Once(Studio.Apply, Frame(), L["Style"] .. ns.DOT .. words, writes)
end
local WORDS = { theme = "Theme", own = "My own", off = "Off", on = "On", game = "Game", cinematic = "Cinematic", yours = "Yours" }
local function Pick(part, value)
	Edited()
	if value == State(part) then return end
	Write(L[part.id] .. " > " .. L[WORDS[value]], Choose(part, value, {}))
end
-- Every part that can follow the theme, on it: a group's, or all (Interface's not while its switch is off).
local function Follows(part, group)
	return part.reach and (part.kind == 3 or part.kind == 1) and (not group or part.group == group) and Here(part)
		and (part.group ~= "Interface" or Interface()) and not (Takes(part) and not P.sets.Covers(part))
end
local function AllToTheme(group)
	Edited()
	local writes = {}
	for _, part in ipairs(PARTS) do if Follows(part, group) then ChooseOf(part, "theme", writes) end end
	Write(L["All to Theme"], writes)
end
-- The parts with settings of their own: a theme picked leaves them.
local function Held()
	local hold = {}
	for part in pairs(Edited()) do hold[part] = true end
	if (Set("plateTheme") or "main") ~= "main" then hold.Plates = true end
	-- (Off though the theme had been let in, as every look starts: a theme picked turns those on, as it always has.)
	for _, part in ipairs(PARTS) do
		if part.kind == 3 and Set(part.switch) == false and Set(REACH .. part.reach) ~= false then
			hold[part.reach] = nil
			if part.more then hold[part.more] = nil end
		end
	end
	return hold
end
local function PickTheme(key)
	if not ns.StyleThemeOutOfFights() then return end
	local writes = ns.StyleThemeWrites(key, Held())
	if writes and P.sets then P.sets.Basic(key, writes) end
	if writes then Write(L["Theme"], writes) end
end
P.Pick, P.PickTheme, P.AllToTheme = Pick, PickTheme, AllToTheme

-- The stage -------------------------------------------------------------------------------------------------
-- (Each piece drawn by its own page's code, at its middle and in the room it has: on the first view, and under a page.)
local BIG = { unit = { 105, 65, 180, 84 }, prd = { 304, 65, 178, 30 }, raid = { 503, 65, 172, 94 },
	action = { 105, 208, 180, 48 }, plate = { 304, 207, 190, 84 }, name = { 503, 208, 188, 40 } }
local LOW = { unit = { 105, 40, 150, 60 }, prd = { 304, 40, 150, 25 }, raid = { 503, 40, 150, 60 },
	action = { 105, 108, 150, 40 }, plate = { 304, 103, 180, 84 }, name = { 503, 108, 186, 34 } }
-- (The first view's cells, a sample and its choice in each: from the left, from the top, how high.)
local CELL_W, CAP = 197, 34
local CELLS = { unit = { 7, 10, 146 }, prd = { 206, 10, 146 }, raid = { 405, 10, 146 },
	action = { 7, 164, 124 }, plate = { 206, 164, 124 }, name = { 405, 164, 124 } }
-- (The theme builder's: Basic's samples a little larger, no name; Class draws its own.)
local WIDE = { unit = { 105, 74, 184, 110 }, prd = { 304, 74, 184, 40 }, raid = { 503, 74, 184, 110 }, action = { 205, 200, 184, 60 }, plate = { 407, 200, 190, 84 } }
local SPOTS = { home = BIG, more = LOW, basic = WIDE, class = {} }
local function Spot(id) return SPOTS[P.view][id] end
local MAKE = {}
function MAKE.unit(box)
	local sample = ns.MakeUnitFrameSample(box, "PLAYER")
	return sample, function()
		sample:SetScale(1)
		sample:Refresh()
		return sample:GetWidth(), sample:GetHeight()
	end
end
function MAKE.prd(box)
	local sample = ns.MakePersonalSample(box)
	local show = { token = "MANA" }
	return sample, function()
		sample:SetScale(1)
		return sample:Dress(show)
	end
end
function MAKE.raid(box)
	local sample = ns.MakeRaidFrameSample(box, "RAID", 2, true)
	return sample, function()
		sample:Refresh()
		return sample:GetWidth(), sample:GetHeight()
	end
end
local ICONS = { "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Fire_Fireball02", "Spell_Frost_FrostNova" }
function MAKE.action(box)
	local Parts = ns.ActionBarParts
	local bar, buttons = CreateFrame("Frame", nil, box), {}
	bar:SetSize(#ICONS * 47 - 2, 45)
	for i, icon in ipairs(ICONS) do
		local b = Parts.MakeButton(bar, 45, "")
		b.icon:SetTexture("Interface\\Icons\\" .. icon)
		b:SetPoint("LEFT", (i - 1) * 47, 0)
		b:EnableMouse(false)
		buttons[i] = b
	end
	return bar, function()
		local plan = Parts.Plan()
		for _, b in ipairs(buttons) do
			Parts.Dress(b, plan)
			b:SetAlpha(plan.alpha)
		end
		return bar:GetWidth(), bar:GetHeight()
	end
end
function MAKE.plate(box)
	local holder = ns.MakePlateRowLookPreview(box, BIG.plate[3], "others", { oneList = true })
	holder:ClearAllPoints()
	holder:SetAllPoints(box)
	holder.zoomSkip, holder.noAutoFit, holder.plainStage, holder.iconRows = true, true, true, true
	holder.lookD, holder.ownReserve, holder.ownGuides, holder.hideUnits = true, true, true, true
	holder.maxScale, holder.fitToHeight = 1.4, true
	for _, piece in ipairs({ holder.sceneButton, holder.unitDropdown, holder.stateDropdown }) do
		if piece then
			piece:Hide()
			piece:SetScript("OnShow", piece.Hide)
		end
	end
	holder:EnableMouse(false)
	return holder, function()
		holder.states, holder.sample, holder.kind = {}, 1, "others"
		local spot = Spot("plate")
		holder.stageH = spot[4]
		ns.PlatePreviewFit(holder, spot[3], spot[4], 0)
	end
end
function MAKE.name(box)
	local unit = CreateFrame("Frame", nil, box)
	unit:SetAllPoints()
	local sample = ns.MakeNameSample(unit)
	return unit, function()
		local room = Spot("name")[3]
		local w, h, shift, lined = ns.DrawNameSample(sample, "ServiceNPCs", { px = 17, shown = true })
		if w > room then -- (a long one, Russian: smaller)
			w, h, shift, lined = ns.DrawNameSample(sample, "ServiceNPCs", { px = math.max(10, math.floor(17 * room / w)), shown = true })
		end
		sample.text:ClearAllPoints()
		if shift > 0 and not lined then
			sample.text:SetPoint("CENTER", unit, "CENTER", shift, 0)
		else
			sample.text:SetPoint("TOP", unit, "CENTER", shift, h / 2)
		end
		P.nameWide = w
	end
end
local PART_OF = {}
for _, part in ipairs(PARTS) do if part.piece then PART_OF[part.piece] = part end end

local function MakePiece(id)
	local at = CELLS[id]
	local cell = CreateFrame("Frame", nil, P.caps)
	cell:SetPoint("TOPLEFT", at[1], -at[2])
	cell:SetSize(CELL_W, at[3])
	cell.back = CreateFrame("Frame", nil, cell)
	cell.back:SetAllPoints()
	cell.back:EnableMouse(false)
	cell.back:Hide()
	local box = CreateFrame("Frame", nil, P.stage)
	box:SetSize(BIG[id][3], BIG[id][4])
	local sample, Dress = MAKE[id](box)
	local over = CreateFrame("Button", nil, P.stage)
	over:SetFrameLevel(P.stage:GetFrameLevel() + 80)
	over.lit = CreateFrame("Frame", nil, over)
	over.lit:SetPoint("TOPLEFT", -3, 3)
	over.lit:SetPoint("BOTTOMRIGHT", 3, -3)
	over.lit:EnableMouse(false)
	ns.RoundBox(over.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 6)
	over.lit:Hide()
	-- (Pointed at: its cell on the first view, a line round it on More.)
	function cell.Glow(on, gold)
		if on then ns.RoundBox(cell.back, gold and { 1, 0.82, 0, 0.14 } or { 1, 1, 1, 0.05 }, { 0, 0, 0, 0 }, 10) end
		cell.back:SetShown(on)
	end
	over:SetScript("OnEnter", function(self)
		if P.view == "home" then cell.Glow(true) else self.lit:Show() end
		if P.view == "basic" then P.sets.Point(PART_OF[id].id) end
	end)
	over:SetScript("OnLeave", function(self)
		self.lit:Hide()
		cell.Glow(false)
		if P.view == "basic" then P.sets.Point() end
	end)
	over:SetScript("OnClick", function()
		if P.view == "basic" then return P.sets.Flip(PART_OF[id]) end
		ns.OpenOptions(PART_OF[id].page)
	end)
	C.Tip(over, L[PART_OF[id].id])
	local piece = { id = id, box = box, sample = sample, over = over, cell = cell }
	function piece.Draw()
		local spot = Spot(id)
		box:SetShown(spot ~= nil)
		over:SetShown(spot ~= nil)
		if not spot then return end
		box:ClearAllPoints()
		box:SetPoint("CENTER", P.stage, "TOPLEFT", spot[1], -spot[2])
		box:SetSize(spot[3], spot[4])
		over:ClearAllPoints()
		if P.view == "home" then
			over:SetPoint("TOPLEFT", cell)
			over:SetPoint("BOTTOMRIGHT", cell, 0, CAP)
		else
			over:SetAllPoints(box)
		end
		if P.sets then
			local class = P.sets.Piece(id, box) -- (the class's in its place)
			sample:SetShown(not class)
			if class then return end
		end
		local w, h = Dress()
		if not w then return end
		local fit = math.min(spot[3] / math.max(1, w), spot[4] / math.max(1, h), 2)
		sample:SetScale(fit)
		sample:ClearAllPoints()
		sample:SetPoint("TOPLEFT", box, "CENTER", -w / 2, h / 2)
	end
	return piece
end
local function DrawPieces()
	for _, piece in ipairs(P.pieces) do ns.Guard(piece.Draw) end
end
function P.DrawStage()
	if not (P.stage and P.stage:IsVisible()) then return end
	if P.try then ns.WithStyleTheme(P.try, Held(), DrawPieces) else DrawPieces() end
end

-- The themes ------------------------------------------------------------------------------------------------
-- (Five at a time, a small player frame each in its theme: the cards turned to other themes as the strip goes along.
-- Unit frames of your own, or off, take nothing of the theme's: let in while a card's drawn.)
local CARD_W, SHOWN = 112, 5
local function DrawCard(card)
	local db, theme = DB(), card.theme
	local reach, look = db[REACH .. "Unit"], db.ufStyle
	db[REACH .. "Unit"], db.ufStyle = true, true
	local ok, err = pcall(ns.WithStyleTheme, theme.key, nil, function()
		DB().ufStyle = true
		card.sample:SetScale(1)
		card.sample:Refresh()
	end)
	db[REACH .. "Unit"], db.ufStyle = reach, look
	ns.settingsStamp = ns.settingsStamp + 1 -- (kept answers asked again; nobody told: nothing changed)
	if not ok then error(err, 0) end
	local w, h = card.sample:GetWidth(), card.sample:GetHeight()
	local fit = math.min(98 / math.max(1, w), 42 / math.max(1, h))
	card.sample:SetScale(fit)
	card.sample:ClearAllPoints()
	card.sample:SetPoint("TOPLEFT", card, "TOP", -w / 2, -(36 / fit - h / 2))
end
local function MakeThemeCard(strip, i)
	local card = CreateFrame("Button", nil, strip)
	card:SetPoint("LEFT", 24 + (i - 1) * CARD_W, 0)
	card:SetSize(CARD_W, 94)
	card.sample = ns.MakeUnitFrameSample(card, "PLAYER")
	card.sample:SetScript("OnShow", nil) -- (its own refresh would draw it in the theme in use)
	card.over = CreateFrame("Frame", nil, card)
	card.over:SetAllPoints()
	card.over:SetFrameLevel(card:GetFrameLevel() + 40)
	card.over:EnableMouse(false)
	card.name = K.Text(card.over, K.WORD_FONT, "", "BOTTOM", 0)
	card.name:SetPoint("BOTTOM", 0, 10)
	function card:Paint()
		local on = self.theme and self.theme.key == (Set("styleTheme") or "game")
		ns.RoundBox(self.over, { 0, 0, 0, 0 }, on and { 1, 0.82, 0 } or { 0, 0, 0, 0 }, 10)
		local gold = on or P.try == (self.theme and self.theme.key)
		if gold then self.name:SetTextColor(1, 0.82, 0) else self.name:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end
	end
	card:SetScript("OnEnter", function(self)
		P.try = self.theme.key
		self:Paint()
		P.DrawStage()
	end)
	card:SetScript("OnLeave", function(self)
		P.try = nil
		self:Paint()
		P.DrawStage()
	end)
	card:SetScript("OnClick", function(self)
		P.try = nil
		PickTheme(self.theme.key)
	end)
	C.Tip(card, function(self) return self.theme.name .. (self.theme.tip and "\n" .. self.theme.tip or "") end)
	return card
end
local function List() return P.sets and P.sets.List() or ns.StyleThemeList(true) end
function P.DrawStrip(again)
	local list = List()
	P.from = math.max(1, math.min(P.from or 1, math.max(1, #list - SHOWN + 1)))
	for i, card in ipairs(P.cards) do
		local theme = list[P.from + i - 1]
		card:SetShown(theme ~= nil)
		if theme then
			local new = again or not card.theme or card.theme.key ~= theme.key
			card.theme = theme
			if new then
				-- (A long one, French or Russian: smaller, down to 0.7, then cut; its tooltip has all of it.)
				card.name:SetWidth(0)
				-- (By text scale: a SetFont here would stay on the card for the next theme's name. In steps: text draws only at
				-- whole-pixel heights, so the size worked out from the width can still come out too wide.)
				local fit = 1
				card.name:SetTextScale(fit)
				card.name:SetText(theme.name)
				while fit > 0.7 and card.name:GetStringWidth() > CARD_W - 6 do
					fit = math.max(0.7, fit - 0.05)
					card.name:SetTextScale(fit)
				end
				if card.name:GetStringWidth() > CARD_W - 6 then card.name:SetWidth(CARD_W - 6) end
				ns.Guard(DrawCard, card)
			end
			card:Paint()
		end
	end
	P.back:SetAlpha(P.from > 1 and 1 or 0.2)
	P.back:SetEnabled(P.from > 1)
	P.on:SetAlpha(P.from + SHOWN <= #list and 1 or 0.2)
	P.on:SetEnabled(P.from + SHOWN <= #list)
end
local function Along(by)
	P.from = (P.from or 1) + by
	P.DrawStrip()
end
-- The strip at the theme in use.
local function ToPicked()
	for i, theme in ipairs(List()) do
		if theme.key == (Set("styleTheme") or "game") then P.from = math.max(1, i - SHOWN + 1) end
	end
end

-- The rows --------------------------------------------------------------------------------------------------
-- (Their words in your language: it's in place only after the files have loaded.)
local THEME, OWN, OFF, NAME
ns.OnLanguage(function()
	THEME = { { "theme", L["Theme"] }, { "own", L["My own"] } }
	OWN = { THEME[1], THEME[2], { "off", L["Off"] } }
	OFF = { { "on", L["On"] }, { "off", L["Off"] } }
	NAME = { { "game", L["Game"] }, { "cinematic", L["Cinematic"] } }
end)
local function Options(part)
	if Takes(part) and not P.sets.Covers(part) then return { OWN[2], OWN[3] } end
	if part.kind == 3 then return OWN elseif part.kind == 2 then return OFF elseif part.kind == 1 then return THEME end
	NAME[3] = ns.NameThemeYours() and { "yours", L["Yours"] } or nil
	return NAME
end
-- A name in half the page: too long, as some languages' are, a little smaller, and cut only after that.
local function FitName(text, room)
	text:SetTextScale(1)
	text:SetWidth(0)
	local scale = 1
	while scale > 0.75 and text:GetStringWidth() > room do
		scale = scale - 0.05
		text:SetTextScale(scale)
	end
	if text:GetStringWidth() > room then text:SetWidth(math.max(1, room)) end
end
-- A choice, in a small rounded button that opens the others: grey as the theme has it, white once it's yours.
local TONES = { quiet = { LOOK.SOFT, { 0.34, 0.34, 0.36 } }, own = { { 1, 1, 1 }, { 0.68, 0.68, 0.7 } }, lit = { { 1, 0.82, 0 }, { 1, 0.82, 0 } } }
local PILL = { 0.06, 0.06, 0.07, 0.7 }
local PILL_ROOM = 32 -- (beside its words)
local function Word(parent, onOpen)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(24)
	b.words = K.Text(b, K.WORD_FONT, "", "LEFT", 10)
	b.arrow = C.DownArrow(b)
	b.arrow:SetDesaturated(true)
	b.arrow:SetPoint("RIGHT", -8, -4) -- (its picture is in its upper half: level with the word)
	b.arrow:SetVertexColor(0.6, 0.6, 0.62)
	function b:Tone()
		local open = P.menu and P.menu:IsShown() and P.menu.anchor == self
		local tone = TONES[(open or self:IsMouseOver()) and "lit" or self.own and "own" or "quiet"]
		self.words:SetTextColor(tone[1][1], tone[1][2], tone[1][3])
		ns.RoundBox(self, PILL, tone[2], 12)
	end
	b:SetScript("OnEnter", b.Tone)
	b:SetScript("OnLeave", b.Tone)
	b:SetScript("OnClick", onOpen)
	-- (room: beside a name; longer, as a font's or in some languages, cut.)
	function b:Say(words, own, room)
		self.own = own
		self.words:SetWidth(0)
		self.words:SetText(words)
		local wide = math.ceil(self.words:GetStringWidth())
		if wide + PILL_ROOM > room then
			wide = room - PILL_ROOM
			self.words:SetWidth(wide)
		end
		self:SetWidth(wide + PILL_ROOM)
		self:Tone()
	end
	return b
end
-- Its choices, a small rounded list under it (over it where there's no room). Closed by a click elsewhere, Esc or its
-- page going; the mouse is heard only while it's open.
local function MakeMenu()
	local m = CreateFrame("Frame", nil, P.root)
	m:SetFrameStrata("FULLSCREEN_DIALOG")
	m:EnableMouse(true)
	m.searchSkip = true
	ns.RoundBox(m, { 0.06, 0.06, 0.07 }, { 0.34, 0.34, 0.36 }, 8)
	m.lit = m:CreateTexture(nil, "ARTWORK")
	m.lit:SetColorTexture(1, 1, 1, 0.08)
	m.buttons = {}
	m:Hide()
	m:SetScript("OnShow", function() m:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	m:SetScript("OnHide", function()
		m:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		m:Hide()
		local anchor = m.anchor
		m.anchor = nil
		if anchor and anchor.Tone then anchor:Tone() end
	end)
	m:SetScript("OnEvent", function()
		if not (m:IsMouseOver() or m.anchor and m.anchor:IsMouseOver()) then m:Hide() end
	end)
	return m
end
-- Under what opened it, or over it with no room there.
local function OpenAt(m, anchor, wide, high)
	m.anchor = anchor
	m:SetSize(wide, high)
	m:ClearAllPoints()
	local low, floor = anchor:GetBottom(), P.root:GetBottom()
	if low and floor and low - floor < high + 2 then
		m:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 1)
	else
		m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -1)
	end
	m:Show()
end
local function OpenMenu(anchor, options, value, onPick)
	local m = P.menu or MakeMenu()
	P.menu = m
	local again = m:IsShown() and m.anchor == anchor
	m:Hide()
	if again then return end
	local wide = 100
	for i, option in ipairs(options) do
		local b = m.buttons[i]
		if not b then
			b = CreateFrame("Button", nil, m)
			b:SetPoint("TOPLEFT", 5, -5 - (i - 1) * 26)
			b:SetPoint("RIGHT", -5, 0)
			b:SetHeight(26)
			b.words = K.Text(b, K.WORD_FONT, "", "LEFT", 9)
			b:SetScript("OnEnter", function(self)
				m.lit:SetAllPoints(self)
				m.lit:Show()
			end)
			b:SetScript("OnLeave", function() m.lit:Hide() end)
			b:SetScript("OnClick", function(self)
				local pick, to = m.onPick, self.value
				m:Hide()
				pick(to)
			end)
			m.buttons[i] = b
		end
		b.value = option[1]
		b.words:SetText(option[2])
		if option[1] == value then b.words:SetTextColor(1, 0.82, 0) else b.words:SetTextColor(0.88, 0.88, 0.88) end
		b:Show()
		wide = math.max(wide, math.ceil(b.words:GetStringWidth()) + 28)
	end
	for i = #options + 1, #m.buttons do m.buttons[i]:Hide() end
	m.lit:Hide()
	m.onPick = onPick
	OpenAt(m, anchor, wide, #options * 26 + 10)
end
local function CloseMenu()
	local shut
	for _, m in ipairs({ P.menu or false, P.colors or false }) do
		if m and m:IsShown() then
			m:Hide()
			shut = true
		end
	end
	return shut
end
P.CloseMenu = CloseMenu
local function Paint(row)
	local part, state = row.part, State(row.part)
	local words = L["Off"] -- (names neither, their switch off on their own page)
	for _, option in ipairs(Options(part)) do if option[1] == state then words = option[2] end end
	local own = state ~= Options(part)[1][1] and not (part.kind == "names" and state == "cinematic")
	if Takes(part) then own = state == "own" end
	row.pick:Say(words, own, 112)
	FitName(row.name, row.middle and P.stack and CELL_W - 8 or row.room - row.pick:GetWidth())
	row.open:SetWidth(math.max(1, row.name:GetStringWidth()))
	if row.middle and not P.stack then -- (under a sample: the two of them in its middle)
		row.open:SetPoint("LEFT", (CELL_W - row.open:GetWidth() - 7 - row.pick:GetWidth()) / 2, 0)
	end
	local grey = Grey(part)
	row:SetAlpha(grey and 0.35 or 1)
	row.shield:SetShown(grey)
end
-- A part's name, which opens its page, and its choice.
local function MakeRow(row, part, font, x, Glow)
	row.part, row.Glow = part, Glow
	row.open = CreateFrame("Button", nil, row)
	row.open:SetPoint("LEFT", x, 0)
	row.open:SetHeight(24)
	row.name = K.Text(row.open, font, L[part.id], "LEFT", 0)
	row.shield = CreateFrame("Button", nil, row)
	row.shield:SetAllPoints()
	row.shield:SetFrameLevel(row:GetFrameLevel() + 30)
	row.pick = Word(row, function(self)
		OpenMenu(self, Options(part), State(part), function(value) Pick(part, value) end)
		self:Tone()
	end)
	local function Leave() Glow(row:IsMouseOver() and not row.shield:IsShown()) end
	row.pick:HookScript("OnEnter", function() Glow(true) end)
	row.pick:HookScript("OnLeave", Leave)
	row:SetScript("OnEnter", function() Glow(true) end)
	row:SetScript("OnLeave", Leave)
	if row.SetMouseClickEnabled then row:SetMouseClickEnabled(false) end
	row.open:SetScript("OnEnter", function()
		row.name:SetTextColor(1, 0.82, 0)
		Glow(true)
	end)
	row.open:SetScript("OnLeave", function()
		row.name:SetTextColor(1, 1, 1)
		Leave()
	end)
	row.open:SetScript("OnClick", function() ns.OpenOptions(part.page) end)
	P.rows[#P.rows + 1] = row
	return row
end
-- Under a sample on the stage.
local function MakeCaption(piece)
	local part = PART_OF[piece.id]
	if not Here(part) then return end
	local row = CreateFrame("Frame", nil, piece.cell)
	row:SetFrameLevel(P.stage:GetFrameLevel() + 85)
	row:SetPoint("BOTTOMLEFT")
	row:SetSize(CELL_W, CAP)
	row.middle, row.room = true, CELL_W - 4 - 7
	MakeRow(row, part, K.WORD_FONT, 0, piece.cell.Glow)
	row.pick:SetPoint("LEFT", row.open, "RIGHT", 7, 0)
	piece.row = row
end
-- Where the words are too long for that (English too, in the game's own font), the choice under its name: all six alike, whatever each is set to
-- (its longest choice measured, once).
local function Stack()
	if P.stack ~= nil then return end
	P.stack = false
	for _, piece in ipairs(P.pieces) do
		local row = piece.row
		if row then
			local most = 0
			for _, option in ipairs(Options(row.part)) do
				row.pick:Say(option[2], false, 112)
				most = math.max(most, row.pick:GetWidth())
			end
			row.name:SetWidth(0)
			row.name:SetTextScale(1)
			if row.name:GetStringWidth() > (row.room - most) / 0.85 then P.stack = true end
		end
	end
	if not P.stack then return end
	for _, piece in ipairs(P.pieces) do
		local row = piece.row
		if row then
			row.open:ClearAllPoints()
			row.open:SetPoint("CENTER", 0, 13)
			row.open:SetHeight(14)
			row.pick:ClearAllPoints()
			row.pick:SetPoint("CENTER", 0, -7)
		end
	end
end
-- A search match: its row (the one it goes into), lit a moment.
function P.Show(part)
	local shown = part
	for _, each in ipairs(PARTS) do if each.id == part.into then shown = each end end
	P.Go(shown.piece and "home" or "more")
	for _, row in ipairs(P.rows) do
		if row.part == shown then
			row.Glow(true, true)
			C_Timer.After(1, function() row.Glow(row:IsMouseOver()) end)
			return row
		end
	end
end

-- Fonts, bars and shapes: the shared look every part starts from, as the style editor has them
-- (Style/Studio/Frames/GeneralBand.lua), in the mock's order.
local FINE = { "Text font", "Title font", "Small names font", "Bar texture", "Panel shape", "Bar shape", "Button shape",
	"Nameplate style", "Outline", "Shadow", "Border", "Size", "Color" }
local function FineRows()
	local at, rows = {}, {}
	for i, name in ipairs(FINE) do at[name], at[L[name]] = i, i end -- (a label made before your language was in: English)
	for _, part in ipairs(Frame().parts) do
		for _, group in ipairs(part.groups) do
			for _, prop in ipairs(group.props) do
				local i = at[prop.label]
				if i and not (prop.shown and not prop.shown(DB())) then
					local row = { l = FINE[i], order = i, prop = prop, t = prop.kind == "slider" and "slide" or prop.kind == "swatch" and "col" or "sel" }
					if row.t == "sel" then
						local options = prop.options
						row.options = type(options) == "function" and options or function() return options end
					elseif row.t == "slide" then
						row.min, row.max, row.step, row.unit = prop.min, prop.max, prop.step, prop.unit
					end
					rows[#rows + 1] = row
				end
			end
		end
	end
	table.sort(rows, function(a, b) return a.order < b.order end)
	return rows
end
local function Now(row)
	local prop = row.prop
	if prop.rgb then return { Set(prop.rgb[1]), Set(prop.rgb[2]), Set(prop.rgb[3]) } end
	local value = Studio.Get(prop.key)
	if value == nil and type(prop.key) == "string" then value = ns.DEFAULTS[prop.key] end
	return value
end
-- What the theme gives it.
local function Usual(row)
	local prop = row.prop
	local function Of(key)
		local value = ns.ThemeSetting(key)
		if value == nil then value = ns.DEFAULTS[key] end
		return value
	end
	if prop.rgb then return { Of(prop.rgb[1]), Of(prop.rgb[2]), Of(prop.rgb[3]) } end
	if type(prop.key) == "table" then return prop.key.reset() end
	return Of(prop.key)
end
local function Changed(row)
	local now, usual = Now(row), Usual(row)
	if type(now) ~= "table" then return now ~= nil and not Same(now, usual) end
	return not (Same(now[1], usual[1]) and Same(now[2], usual[2]) and Same(now[3], usual[3]))
end
local function Custom() return Set("styleBorder") == "custom" end
local function Has(row) return not (row.l == "Size" or row.l == "Color") or Custom() end
local function Fine(row, value, words)
	local prop, writes = row.prop
	if prop.rgb then
		if type(value) ~= "table" then return end
		writes = { { prop.rgb[1], value[1] }, { prop.rgb[2], value[2] }, { prop.rgb[3], value[3] } }
	else
		writes = { { prop.key, value } }
	end
	Write(L[row.l] .. (words and words ~= "" and " > " .. words or ""), writes)
end

-- The pages under the stage ---------------------------------------------------------------------------------
local PAGES = {}
function PAGES.home()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.more = K.Line(K.Box(page, 0, LINE), 1, LINE, L["More"], function() P.Go("more") end)
	-- (What's in there, after its name.)
	page.what = K.Text(page.more, K.WORD_FONT, L["Tooltips, minimap, fonts"], "LEFT", 0, LOOK.SOFT)
	page.what:ClearAllPoints()
	page.what:SetPoint("LEFT", page.more.name, "RIGHT", 14, 0)
	page.what:SetPoint("RIGHT", -30, 0)
	page.what:SetJustifyH("LEFT")
	function page:Refresh()
		Edited()
		Stack()
		for _, piece in ipairs(P.pieces) do if piece.row then Paint(piece.row) end end
		P.turn.switch:SetValue(Interface())
		P.turn:SetShown(not Interface())
		if P.sets then P.sets.DrawCards() end
	end
	return page
end
-- A quiet word at the right of a page's head.
local function HeadWord(parent, words, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.words = K.Text(b, "GameFontHighlightSmall", words, "RIGHT", 0, LOOK.SOFT)
	b:SetSize(b.words:GetStringWidth() + 4, 24)
	b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	b:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
	b:SetScript("OnClick", onClick)
	return b
end
local function SetInterface(on) Write(L["Interface"] .. " > " .. (on and L["On"] or L["Off"]), { { "styleGeneral", on } }) end
-- What a row of it is set to, in words, and its list: the theme's first.
local function FineWords(row)
	local now = Now(row)
	if row.t == "slide" then return ("%d %s"):format(now or 0, row.unit) end
	for _, option in ipairs(row.options()) do
		local value = option.value
		if value == nil then value = option[1] end
		if Same(value, now) then return option.text or option[2] end
	end
	return tostring(now or L["Default"])
end
local THEMES = "=theme"
local function OpenFine(anchor, row)
	local list = { { value = THEMES, text = L["Theme"] } }
	local options = row.options and row.options()
	if not options then -- (a size: each of them)
		options = {}
		for size = row.min, row.max, row.step do options[#options + 1] = { size, ("%d %s"):format(size, row.unit) } end
	end
	for _, option in ipairs(options) do
		local value = option.value
		if value == nil then value = option[1] end
		list[#list + 1] = { value = value, text = option.text or option[2], texture = option.texture, atlas = option.atlas,
			font = option.font, color = option.color, tint = option.tint }
	end
	local value, words, plain = Changed(row) and Now(row) or THEMES, {}, #list <= 12
	local function Picked(value)
		if value == THEMES then return Fine(row, Usual(row), L["Theme"]) end
		for _, option in ipairs(list) do if option.value == value then return Fine(row, value, option.text) end end
	end
	for i, option in ipairs(list) do
		plain = plain and not (option.texture or option.atlas or option.font or option.color)
		words[i] = { option.value, option.text }
	end
	if plain then return OpenMenu(anchor, words, value, Picked) end
	-- (Fonts and textures, with their samples: the style editor's list, its right edge under the word's, in the window.)
	local shown = C.OpenList(anchor, list, value, Picked) and _G.CinematicStudioList
	if shown then
		shown:ClearAllPoints()
		shown:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
		shown:SetClampedToScreen(true)
	end
end
-- A color's: the theme's, the dots, and any other.
local function OpenColors(anchor, row)
	local m = P.colors or MakeMenu()
	P.colors = m
	local again = m:IsShown() and m.anchor == anchor
	m:Hide()
	if again then return end
	if not m.dots then
		m.dots = K.Swatches(m, function(value)
			m:Hide()
			if value == "theme" then Fine(m.row, Usual(m.row), L["Theme"]) else Fine(m.row, value) end
		end)
		m.dots:SetPoint("LEFT", 8, 0)
	end
	m.row = row
	m.dots:SetValue({ lead = { "theme" }, leadColor = function() return Usual(row) end, leadTip = function() return L["Theme"] end },
		Changed(row) and Now(row) or "theme")
	OpenAt(m, anchor, m.dots:GetWidth() + 16, 36)
end
local function Placed(frame, i, high)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", i >= high and HALF or 0, -4 - i % high * ROW)
end
function PAGES.more()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.head = K.Head(page, function() P.Go("home") end)
	page.head.onSwitch = SetInterface
	page.head.note:SetTextColor(1, 0.82, 0)
	page.switch = page.head.switch
	C.Tip(page.switch, L["The look of the game's own frames. Names and your Visions keep theirs when it's off."])
	page.all = HeadWord(page.head, L["All to Theme"], function() AllToTheme() end)
	page.all:SetPoint("RIGHT", page.head.note, "LEFT", -18, 0)
	-- (The parts with no sample, in two columns, down the first, then the second.)
	local rest = {}
	for _, part in ipairs(PARTS) do if not (part.into or part.piece) and Here(part) then rest[#rest + 1] = part end end
	local high = math.ceil(#rest / 2)
	local box = K.Box(page, K.HEAD, high * ROW + 8)
	page.parts = {}
	for i, part in ipairs(rest) do
		local row = CreateFrame("Frame", nil, box)
		row:SetSize(HALF, ROW)
		Placed(row, i - 1, high)
		row.room = HALF - 14 - 8 - 12
		local back = row:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("TOPLEFT", 3, 0)
		back:SetPoint("BOTTOMRIGHT", -3, 0)
		back:Hide()
		MakeRow(row, part, K.VALUE_FONT, 14, function(on, gold)
			back:SetColorTexture(1, gold and 0.82 or 1, gold and 0 or 1, gold and 0.14 or 0.03)
			back:SetShown(on)
		end)
		row.pick:SetPoint("RIGHT", -12, 0)
		page.parts[i] = row
	end
	-- (Fonts, bars, shapes; a border of your own's size and color with it; and the pages that go with them.)
	page.box = K.Box(page, K.HEAD + box:GetHeight() + GAP, ROW + 8)
	page.rows, page.links, page.lines = {}, {}, {}
	local function Place(kind, name)
		local frame = CreateFrame(kind, nil, page.box)
		frame:SetSize(HALF, ROW)
		frame.name = K.Text(frame, K.VALUE_FONT, L[name], "LEFT", 14)
		page.lines[#page.lines + 1] = frame
		return frame
	end
	for _, row in ipairs(P.fine) do
		local frame = Place("Frame", row.l)
		frame.row = row
		if row.t == "col" then
			frame.pick = CreateFrame("Button", nil, frame)
			frame.pick:SetSize(24, 24)
			frame.pick.rim = K.Dot(frame.pick, 18, "BORDER")
			frame.pick.rim:SetPoint("CENTER")
			frame.pick.color = K.Dot(frame.pick, 15)
			frame.pick.color:SetPoint("CENTER")
			frame.pick.rim:SetVertexColor(0.68, 0.68, 0.7)
			frame.pick:SetScript("OnEnter", function(self) self.rim:SetVertexColor(1, 0.82, 0) end)
			frame.pick:SetScript("OnLeave", function(self) self.rim:SetVertexColor(0.68, 0.68, 0.7) end)
			frame.pick:SetScript("OnClick", function(self) OpenColors(self, row) end)
		else
			frame.pick = Word(frame, function(self)
				OpenFine(self, row)
				self:Tone()
			end)
		end
		frame.pick:SetPoint("RIGHT", -12, 0)
		page.rows[#page.rows + 1] = frame
		P.fineRows[row] = frame
	end
	for _, link in ipairs({ { "Your themes", "Style Themes" }, { "Interface Recolor", "Interface Recolor", "irStyle" },
		{ "Overrides", "Style Overrides", "styleOverrides" } }) do
		local frame = Place("Button", link[1])
		frame.arrow = K.Text(frame, K.VALUE_FONT, ">", "RIGHT", -20, LOOK.SOFT)
		frame.sum = K.Text(frame, K.WORD_FONT, "", "RIGHT", -36, LOOK.SOFT)
		frame.key = link[3]
		frame:SetScript("OnEnter", function() frame.name:SetTextColor(1, 0.82, 0) end)
		frame:SetScript("OnLeave", function() frame.name:SetTextColor(1, 1, 1) end)
		frame:SetScript("OnClick", function() ns.OpenOptions(link[2]) end)
		page.links[#page.links + 1] = frame
	end
	function page:Refresh()
		Edited()
		self.head:Set(L["More"], Interface(), L["Interface"])
		local loose, shown = nil, {}
		for _, part in ipairs(PARTS) do loose = loose or Follows(part) and State(part) ~= "theme" end
		self.all:SetShown(loose and true or false)
		for _, row in ipairs(self.parts) do Paint(row) end
		for _, frame in ipairs(self.lines) do
			local row = frame.row
			local show = not row or Has(row)
			frame:SetShown(show)
			if show then shown[#shown + 1] = frame end
			if row and show then
				local own = Changed(row)
				if row.t == "col" then
					local color = Now(row)
					frame.pick.color:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1)
				else
					frame.pick:Say(own and FineWords(row) or L["Theme"], own, 150)
				end
				FitName(frame.name, HALF - 14 - 8 - frame.pick:GetWidth() - 12)
			end
		end
		local n = math.ceil(#shown / 2)
		for i, frame in ipairs(shown) do Placed(frame, i - 1, n) end
		self.box:SetHeight(n * ROW + 8)
		for _, frame in ipairs(self.links) do
			frame.sum:SetText(frame.key and (Set(frame.key) ~= false and L["On"] or L["Off"]) or "")
			FitName(frame.name, HALF - 14 - 8 - 36 - frame.sum:GetStringWidth())
		end
	end
	return page
end
-- The stage and what's under it as the view has them.
local function Layout()
	local home, set = P.view == "home", P.view == "class" or P.view == "basic"
	P.stage:SetHeight(home and STAGE or set and STAGE_SET or STAGE_LOW)
	P.strip:SetShown(P.view == "basic" or home and not P.sets)
	P.caps:SetShown(home)
	if P.sets then P.sets.Layout() end
	P.under:SetHeight(HIGH - P.stage:GetHeight() - GAP - ((home or set) and STRIP + GAP or 0))
	P.under:SetPoint("TOPLEFT", (home or set) and P.strip or P.stage, "BOTTOMLEFT", 0, -GAP)
	if P.path ~= P.view then -- (the path on top: Style > Class)
		P.path = P.view
		if P.sets then ns.PaintPagePath() end
	end
end
function P.Go(name)
	CloseMenu()
	P.view = name
	if P.KeysOn then if name == "home" then P.KeysOff() else P.KeysOn() end end
	P.Draw()
end
-- Everything again, as it is now. under: only the page under the stage changed.
function P.Draw(under)
	if P.held or not (P.under and P.under:IsVisible()) then return end
	if P.sets then P.sets.Check() end
	Layout()
	local page = P.pages[P.view] or PAGES[P.view]()
	P.pages[P.view] = page
	for _, each in pairs(P.pages) do each:SetShown(each == page) end
	page:Refresh()
	if under == true then return end
	if P.strip:IsShown() then P.DrawStrip() end
	P.DrawStage()
end
-- What the sets' file draws and writes with (Style/Class/StyleBuilder.lua).
P.kit = { PAGES = PAGES, Word = Word, OpenMenu = OpenMenu, FitName = FitName, Write = Write, Held = Held, DrawCard = DrawCard, Get = Set, Differs = Differs,
	Edited = Edited, Choose = Choose, State = State, Here = Here, ToPicked = ToPicked, REACH = REACH, STRIP = STRIP, CARD_W = CARD_W, SHOWN = SHOWN, WIDTH = WIDTH, GAP = GAP, ICONS = ICONS }
-- Mouse button 4 on a view of ours: the first one before the page you came from (UI/PageBack.lua).
function ns.PageInnerBack()
	if not (P.root and P.root:IsVisible()) or P.view == "home" then return false end
	P.Go("home")
	return true
end

-- The search and /cine find: each part and shared setting by its words, wherever the page is. ------------------
local function Stand(words, key, open)
	local f = CreateFrame("Frame", nil, P.stands)
	f:SetAllPoints(P.stage)
	f.searchAlways, f.searchLabel, f.settingKey = true, words, key
	function f.openSection()
		P.asked = open
		if P.under:IsVisible() then
			P.asked = nil
			local row = open()
			if row then f:SetAllPoints(row) end
		end
	end
	return f
end
local function MakeStands()
	P.stands = CreateFrame("Frame", nil, P.root)
	P.stands:SetAllPoints(P.stage)
	P.stands:EnableMouse(false)
	Stand(L["Theme"], "styleTheme", function() P.Go("home") end)
	Stand(L["Interface"] .. " > " .. L["Enable Style"], "styleGeneral", function()
		P.Go("more")
		return P.pages.more.switch
	end)
	for _, part in ipairs(PARTS) do
		if Here(part) then
			Stand(L[part.id] .. " > " .. L["Theme"], part.reach and REACH .. part.reach or nil, function() return P.Show(part) end)
		end
	end
	for _, row in ipairs(P.fine) do
		Stand(L["More"] .. " > " .. L[row.l], type(row.prop.key) == "string" and row.prop.key or nil, function()
			P.Go("more")
			return P.fineRows[row]
		end)
	end
	if P.sets then P.sets.Stands(Stand) end
end

-- The page itself -----------------------------------------------------------------------------------------
-- Opened at More (the old Quick Settings' name: Options.lua's ns.OpenOptions).
function ns.StylePageAt(name)
	P.asked = function() P.Go(name) end
	if P.under and P.under:IsVisible() then
		P.asked = nil
		P.Go(name)
	end
end
function ns.CreateGeneralStylePanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", "")
	title:SetPoint("TOPLEFT", 16, -4)
	title:SetHeight(1)
	content.fitTail = 0
	content.introText = L["One look for everything: pick a theme, then choose what follows it."]
	ns.LoadPartButton(content, "style")
	local function MakeBody()
		P.fine, P.fineRows = FineRows(), {}
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", 8, -10)
		root:SetSize(WIDTH, HIGH)
		P.root, P.canvas = root, canvas
		local stage = CreateFrame("Frame", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip, stage.searchSkip = true, true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		P.stage = stage
		-- (The first view's names and choices, over the samples.)
		P.caps = CreateFrame("Frame", nil, stage)
		P.caps:SetAllPoints()
		P.pieces = {}
		for _, id in ipairs({ "unit", "prd", "raid", "action", "plate", "name" }) do
			local piece = MakePiece(id)
			P.pieces[#P.pieces + 1] = piece
			MakeCaption(piece)
		end
		-- (Interface's switch, here only while it's off; on More always.)
		P.turn = CreateFrame("Frame", nil, P.caps)
		P.turn:SetFrameLevel(stage:GetFrameLevel() + 85)
		P.turn:SetPoint("BOTTOMRIGHT", -14, 2)
		P.turn:SetSize(190, 22)
		P.turn.switch = K.Switch(P.turn, SetInterface)
		P.turn.switch:SetPoint("RIGHT")
		P.turn.words = K.Text(P.turn, K.WORD_FONT, L["Interface"], "RIGHT", -40, { 1, 0.82, 0 })
		content.undoWith = function(run) -- (the arrow at the top)
			if not ns.StyleThemeOutOfFights() then return end
			local desc, step
			P.Once(function() desc, step = run() end)
			return desc, step
		end
		-- (The themes.)
		local strip = CreateFrame("Frame", nil, root)
		strip:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -GAP)
		strip:SetSize(WIDTH, STRIP)
		strip.searchSkip = true
		strip:EnableMouseWheel(true)
		strip:SetScript("OnMouseWheel", function(_, delta) Along(-delta) end)
		P.strip, P.cards = strip, {}
		for i = 1, SHOWN do P.cards[i] = MakeThemeCard(strip, i) end
		local function Arrow(words, point, by)
			local b = CreateFrame("Button", nil, strip)
			b:SetSize(24, 80)
			b:SetPoint(point)
			b.words = K.Text(b, "GameFontNormalLarge", words, "CENTER", 0)
			b:SetScript("OnClick", function() Along(by) end)
			b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 1, 1) end)
			b:SetScript("OnLeave", function(self) self.words:SetTextColor(1, 0.82, 0) end)
			return b
		end
		P.back, P.on = Arrow("<", "LEFT", -SHOWN), Arrow(">", "RIGHT", SHOWN)
		if P.sets then P.sets.Make() end
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -GAP)
		under:SetSize(WIDTH, LINE)
		P.under = under
		-- Esc, heard only while a page is open under the stage, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		P.KeysOn, P.KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or P.view == "home" or C.ListShown() then return false end
			if CloseMenu() then return true end
			P.Go("home")
			return true
		end)
		keys:SetScript("OnEvent", function(_, event)
			if event == "PLAYER_REGEN_DISABLED" then P.KeysOff() elseif P.view ~= "home" then P.KeysOn() end
		end)
		root:SetScript("OnShow", function()
			keys:RegisterEvent("PLAYER_REGEN_DISABLED")
			keys:RegisterEvent("PLAYER_REGEN_ENABLED")
		end)
		root:SetScript("OnHide", function()
			keys:UnregisterAllEvents()
			P.KeysOff()
			CloseMenu()
			P.try = nil
		end)
		if root:IsVisible() then root:GetScript("OnShow")(root) end
		MakeStands()
		kit.RecordKey(content, "styleGeneral") -- (Interface's switch, for the profile modules: their "Style General/top")
		-- (Reset page: the theme your profile starts with, every part following it. A part with settings of its own
		-- keeps them, on its own page to reset, and shows as My own.)
		kit.OnReset(content, function()
			local db, base = DB(), ns.ResetBase()
			local hold = Held()
			for _, each in ipairs(ns.StyleThemeWrites(base.styleTheme or "game", hold) or {}) do db[each[1]] = each[2] end
			for _, part in ipairs(ns.THEME_PARTS) do db[REACH .. part] = base[REACH .. part] end
			for _, part in ipairs(PARTS) do
				for _, key in ipairs({ part.switch or false, part.switch2 or false }) do
					if key then db[key] = base[key] end
				end
			end
			db.styleGeneral, db.plateNameStyle, db.nameTheme = base.styleGeneral, base.plateNameStyle, base.nameTheme
			if P.sets then P.sets.Reset(db, base) end
			ns.StyleTurnedOn()
			Frame().refresh()
		end)
		-- (With the page's controls too: a profile switched while it's open. A plain table: Refresh only.)
		kit.AddControl({ owner = stage, debugName = "Style page", Refresh = function()
			if stage:IsVisible() then P.Draw() end
		end })
		canvas:SetScript("OnShow", kit.PageShown(function()
			ToPicked()
			local asked = P.asked
			P.asked = nil
			P.view = "home"
			kit.Refresh()
			C_Timer.After(0, function()
				P.DrawStrip(true) -- (a theme of yours may have changed on its own page)
				P.Draw()
				if asked then asked() end
			end)
		end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	function canvas.innerStep()
		local words = P.root and P.root:IsVisible() and P.sets and P.sets.Title()
		if words then return words, function() P.Go("home") end end
	end
	canvas.hubTabs = { { name = PAGE, icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "Style", noSwitch = true } }
	canvas:Hide()
	kit.RegisterSubpage(canvas, PAGE, L["Style"])
end
end) -- (ns.Module "style")

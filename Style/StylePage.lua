-- Cinematic: Style, one page (the mock the user OK'd 2026-12-25, Tools/style-one-page-mock.src.html; the plan
-- Tools/style-one-page-plan.md). On top a stage with one of everything a theme dresses, the themes in a strip under it,
-- then every part of the look: the theme's, your own, or off. Names have a box of their own, and Style has no switch: it
-- sits on the Interface heading, over the game's own frames only (Core.lua's OWN_LOOKS).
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
local WIDTH, STAGE, GAP = K.WIDTH, 138, 8
local STRIP, LINE, NAMES, ROW, HEADING = 72, 34, 38, 36, 28
local HIGH = 536 -- (all of it: to the window's bottom, no scroll bar)
local PAGE, REACH, KEPT = "Style General", "styleThemeReach", "styleOwnKept"
local P = { view = "home", pages = {}, rows = {} }
ns.stylePage = P

-- The parts -----------------------------------------------------------------------------------------------
-- kind: 3 Theme, My own, Off; 2 On, Off; 1 Theme, My own; "names". page: the one its name opens. switch: its look's
-- (a Vision's off counts as My own: it's off on its own page). reach: its part of a theme, more: one that goes with it.
-- piece: its own on the stage. frame: whose refresh its switch needs, past the themes' own.
local PARTS = {
	{ id = "Names", group = "Names", kind = "names", page = "Name Style", piece = "name", icon = "INV_Misc_Note_01" },
	{ id = "Unit Frames", group = "Interface", kind = 3, page = "Unit Style", switch = "ufStyle", reach = "Unit", piece = "unit" },
	{ id = "Unit Frame Cast Bars", group = "Interface", kind = 2, page = "Unit Cast Style", switch = "unitCastStyle" },
	{ id = "Personal Resources", group = "Interface", kind = 3, page = "Personal Style", switch = "prdStyle", reach = "Personal", piece = "prd" },
	{ id = "Raid Frames", group = "Interface", kind = 3, page = "Raid Style", switch = "rfStyle", reach = "Raid", piece = "raid" },
	{ id = "Action Bars", group = "Interface", kind = 3, page = "Action Style", switch = "abStyle", reach = "Bars", piece = "action" },
	{ id = "Cooldown Manager", group = "Interface", kind = 2, page = "Cooldown Manager", switch = "cdmStyle", frame = "cdm" },
	{ id = "Combat Text", group = "Interface", kind = 2, page = "Combat Text Style", switch = "combatTextStyle", reach = "CombatText", frame = "ct" },
	{ id = "Text on You", group = "Interface", kind = 2, page = "Self Text Style", switch = "selfTextStyle", frame = "self" },
	{ id = "Nameplates", group = "Interface", kind = 3, page = "Nameplate Style", switch = "handlePlateStyle", reach = "Plates", more = "Casts", piece = "plate" },
	{ id = "Chat Bubbles", group = "Interface", kind = 3, page = "Bubble Style", switch = "bubblesStyle", reach = "Bubbles" },
	{ id = "Tooltips", group = "Interface", kind = 3, page = "Tooltip Style", switch = "tooltipStyle", reach = "Tooltips" },
	{ id = "Minimap", group = "Interface", kind = 2, page = "Minimap Style", switch = "minimapStyle", reach = "Minimap" },
	{ id = "All Visions", group = "Visions", kind = 1, page = "Visions Style", switch = "visionsStyle", reach = "AllVisions" },
	{ id = "Damage Vision", group = "Visions", kind = 1, page = "Damage Vision", switch = "damageVisionLook", reach = "Damage" },
	{ id = "Range Vision", group = "Visions", kind = 1, page = "Range Vision", switch = "rangeHintStyle", reach = "Range" },
	{ id = "Quest Vision", group = "Visions", kind = 1, page = "Quest Vision", switch = "questTalkStyled", switch2 = "questItemStyle", reach = "Quest" },
	{ id = "Roll Vision", group = "Visions", kind = 1, page = "Roll Vision", switch = "rollStyle", reach = "Roll" },
	{ id = "Emote Vision", group = "Visions", kind = 1, page = "Emote Vision", switch = "emoteStyle", reach = "Emote" },
	{ id = "Card Vision", group = "Visions", kind = 1, page = "Card Vision", reach = "Cards" },
}
P.PARTS = PARTS
for _, part in ipairs(PARTS) do
	if part.kind == 3 or part.kind == 1 then ns.DEFAULTS[KEPT .. part.reach] = "" end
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
local function Own(part)
	return Set(REACH .. part.reach) == false or edited[part.reach] or part.more and edited[part.more]
		or part.reach == "Plates" and (Set("plateTheme") or "main") ~= "main"
end
local function State(part)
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
local function Choose(part, value, writes)
	local function Put(key, to) writes[#writes + 1] = { key, to } end
	if part.kind == "names" then
		for _, each in ipairs(ns.NameThemeWrites(value) or {}) do writes[#writes + 1] = each end
		Put("plateNameStyle", true)
		return writes
	end
	if part.kind == 2 then
		Put(part.switch, value == "on")
		if part.reach then Put(REACH .. part.reach, value == "on") end -- (Off: a theme picked leaves it off)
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
		if edited[part.reach] or part.more and edited[part.more] then Put(KEPT .. part.reach, Pack(themes)) end
		for _, each in ipairs(themes) do writes[#writes + 1] = each end
	elseif value == "own" and was == "theme" and Set(KEPT .. part.reach) ~= "" then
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
	P.Once(Studio.Apply, Frame(), L["Style"] .. " · " .. words, writes)
end
local WORDS = { theme = "Theme", own = "My own", off = "Off", on = "On", game = "Game", cinematic = "Cinematic", yours = "Yours" }
local function Pick(part, value)
	Edited()
	if value == State(part) then return end
	Write(L[part.id] .. " > " .. L[WORDS[value]], Choose(part, value, {}))
end
local function AllToTheme(group)
	Edited()
	local writes = {}
	for _, row in ipairs(P.rows) do
		local part = row.part
		if part.group == group and (part.kind == 3 or part.kind == 1) and State(part) ~= "theme" then Choose(part, "theme", writes) end
	end
	Write(L[group] .. " > " .. L["All to Theme"], writes)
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
	if writes then Write(L["Theme"], writes) end
end
P.Pick, P.PickTheme, P.AllToTheme = Pick, PickTheme, AllToTheme

-- The stage -------------------------------------------------------------------------------------------------
-- (Each piece drawn by its own page's code, at its middle and in the room the mock gives it.)
local SPOTS = { unit = { 108, 45, 168, 58 }, prd = { 108, 101, 165, 24 }, plate = { 312, 47, 190, 84 }, action = { 312, 108, 160, 34 },
	raid = { 506, 48, 150, 74 }, name = { 506, 111, 190, 34 } }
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
	local holder = ns.MakePlateRowLookPreview(box, SPOTS.plate[3], "others", { oneList = true })
	holder:ClearAllPoints()
	holder:SetAllPoints(box)
	holder.zoomSkip, holder.noAutoFit, holder.plainStage, holder.iconRows = true, true, true, true
	holder.lookD, holder.ownReserve, holder.ownGuides, holder.hideUnits = true, true, true, true
	holder.maxScale, holder.fitToHeight, holder.stageH = 1.4, true, SPOTS.plate[4]
	for _, piece in ipairs({ holder.sceneButton, holder.unitDropdown, holder.stateDropdown }) do
		if piece then
			piece:Hide()
			piece:SetScript("OnShow", piece.Hide)
		end
	end
	holder:EnableMouse(false)
	return holder, function()
		holder.states, holder.sample, holder.kind = {}, 1, "others"
		ns.PlatePreviewFit(holder, SPOTS.plate[3], SPOTS.plate[4], 0)
	end
end
function MAKE.name(box)
	local unit = CreateFrame("Frame", nil, box)
	unit:SetAllPoints()
	local sample = ns.MakeNameSample(unit)
	return unit, function()
		local w, h, shift, lined = ns.DrawNameSample(sample, "ServiceNPCs", { px = 17 })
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
	local spot = SPOTS[id]
	local box = CreateFrame("Frame", nil, P.stage)
	box:SetPoint("CENTER", P.stage, "TOPLEFT", spot[1], -spot[2])
	box:SetSize(spot[3], spot[4])
	local sample, Dress = MAKE[id](box)
	local over = CreateFrame("Button", nil, P.stage)
	over:SetFrameLevel(P.stage:GetFrameLevel() + 80)
	over:SetAllPoints(box)
	over.lit = CreateFrame("Frame", nil, over)
	over.lit:SetPoint("TOPLEFT", -3, 3)
	over.lit:SetPoint("BOTTOMRIGHT", 3, -3)
	over.lit:EnableMouse(false)
	ns.RoundBox(over.lit, { 0, 0, 0, 0 }, { 0.75, 0.75, 0.75 }, 6)
	over.lit:Hide()
	over:SetScript("OnEnter", function(self) self.lit:Show() end)
	over:SetScript("OnLeave", function(self) self.lit:Hide() end)
	over:SetScript("OnClick", function() P.Show(PART_OF[id]) end)
	local piece = { id = id, box = box, sample = sample, over = over }
	function piece.Draw()
		local w, h = Dress()
		if not w then return end
		local fit = math.min(spot[3] / math.max(1, w), spot[4] / math.max(1, h), 1.3)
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
	local last = Studio.CanUndo()
	P.undo:SetShown(last ~= nil and last:find(L["Style"] .. " · ", 1, true) == 1)
end
-- A row pointed at: the stage's other pieces dimmed.
local function Point(part)
	for _, piece in ipairs(P.pieces) do piece.box:SetAlpha(part and part.piece and part.piece ~= piece.id and 0.25 or 1) end
end

-- The themes ------------------------------------------------------------------------------------------------
-- (Six at a time, a small player frame each in its theme: the cards turned to other themes as the strip goes along.
-- Unit frames of your own, or off, take nothing of the theme's: let in while a card's drawn.)
local CARD_W, SHOWN = 94, 6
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
	if ns.BumpSettings then ns.BumpSettings() end
	if not ok then error(err, 0) end
	local w, h = card.sample:GetWidth(), card.sample:GetHeight()
	local fit = math.min(80 / math.max(1, w), 32 / math.max(1, h))
	card.sample:SetScale(fit)
	card.sample:ClearAllPoints()
	card.sample:SetPoint("TOPLEFT", card, "TOP", -w / 2, -(24 / fit - h / 2))
end
local function MakeThemeCard(strip, i)
	local card = CreateFrame("Button", nil, strip)
	card:SetPoint("LEFT", 24 + (i - 1) * CARD_W, 0)
	card:SetSize(CARD_W, 68)
	card.sample = ns.MakeUnitFrameSample(card, "PLAYER")
	card.sample:SetScript("OnShow", nil) -- (its own refresh would draw it in the theme in use)
	card.over = CreateFrame("Frame", nil, card)
	card.over:SetAllPoints()
	card.over:SetFrameLevel(card:GetFrameLevel() + 40)
	card.over:EnableMouse(false)
	card.name = K.Text(card.over, "GameFontHighlightSmall", "", "BOTTOM", 0)
	card.name:SetPoint("BOTTOM", 0, 7)
	function card:Paint()
		local on = self.theme and self.theme.key == (Set("styleTheme") or "game")
		ns.RoundBox(self.over, { 0, 0, 0, 0 }, on and { 1, 0.82, 0 } or { 0, 0, 0, 0 }, 8)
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
function P.DrawStrip(again)
	local list = ns.StyleThemeList(true)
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
	for i, theme in ipairs(ns.StyleThemeList(true)) do
		if theme.key == (Set("styleTheme") or "game") then P.from = math.max(1, i - SHOWN + 1) end
	end
end

-- The rows --------------------------------------------------------------------------------------------------
local THEME = { { "theme", L["Theme"] }, { "own", L["My own"] } }
local OWN = { THEME[1], THEME[2], { "off", L["Off"] } }
local OFF = { { "on", L["On"] }, { "off", L["Off"] } }
local function Options(part)
	if part.kind == 3 then return OWN elseif part.kind == 2 then return OFF elseif part.kind == 1 then return THEME end
	local list = { { "game", L["Game"] }, { "cinematic", L["Cinematic"] } }
	if ns.NameThemeYours() then list[3] = { "yours", L["Yours"] } end
	return list
end
-- (Every row's segments in the same columns: as wide as their words need, in any language.)
local wide = {}
local function Wide(text, least)
	if not wide[text] then
		P.measure:SetText(text)
		wide[text] = math.max(least, math.ceil(P.measure:GetStringWidth()) + 18)
	end
	return wide[text]
end
local function Paint(row)
	local part, seg = row.part, row.seg
	seg:SetOptions(Options(part), State(part))
	local own = math.max(Wide(L["Theme"], 62), Wide(L["My own"], 62))
	local off = Wide(L["Off"], 46)
	local x = 2
	for i, b in ipairs(seg.buttons) do
		if b:IsShown() then
			local w = part.kind == "names" and math.max(Wide(L["Game"], 85), Wide(L["Cinematic"], 85), Wide(L["Yours"], 46))
				or part.kind == 2 and i == 1 and own * 2 + 2 or b.value == "off" and off or own
			b:SetWidth(w)
			b:ClearAllPoints()
			b:SetPoint("LEFT", x, 0)
			x = x + w + 2
		end
	end
	seg:SetWidth(x)
	local right = part.kind == 1 and 13 + off + 2 or 13
	seg:ClearAllPoints()
	seg:SetPoint("RIGHT", -right, 0)
	K.Fit(row.name, WIDTH - right - x - 46 - 8)
	row.open:SetWidth(math.max(1, row.name:GetStringWidth()))
	local grey = Grey(part)
	row:SetAlpha(grey and 0.35 or 1)
	row.shield:SetShown(grey)
end
local function MakeRow(parent, part, y, high)
	local row = CreateFrame("Frame", nil, parent)
	row.part = part
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetSize(WIDTH, high)
	row.back = row:CreateTexture(nil, "BACKGROUND")
	row.back:SetAllPoints()
	row.back:SetColorTexture(1, 1, 1, 0.03)
	row.back:Hide()
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(24, 24)
	row.icon:SetPoint("LEFT", 12, 0)
	row.icon:SetTexture(part.icon and "Interface\\Icons\\" .. part.icon or ns.PagePath(part.page).icon)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.open = CreateFrame("Button", nil, row)
	row.open:SetPoint("LEFT", 46, 0)
	row.open:SetHeight(high - 4)
	row.name = K.Text(row.open, K.VALUE_FONT, L[part.id], "LEFT", 0)
	row.seg = K.Segments(row, function(value) Pick(part, value) end)
	row.shield = CreateFrame("Button", nil, row)
	row.shield:SetAllPoints()
	row.shield:SetFrameLevel(row:GetFrameLevel() + 30)
	local function Over(on)
		row.back:SetShown(on)
		Point(on and part or nil)
	end
	row:SetScript("OnEnter", function() Over(true) end)
	row:SetScript("OnLeave", function() Over(row:IsMouseOver() and not row.shield:IsShown()) end)
	if row.SetMouseClickEnabled then row:SetMouseClickEnabled(false) end
	row.open:SetScript("OnEnter", function()
		row.name:SetTextColor(1, 0.82, 0)
		Over(true)
	end)
	row.open:SetScript("OnLeave", function()
		row.name:SetTextColor(1, 1, 1)
		Over(row:IsMouseOver())
	end)
	row.open:SetScript("OnClick", function() ns.OpenOptions(part.page) end)
	P.rows[#P.rows + 1] = row
	return row
end
-- A piece on the stage clicked, or a search match: its row brought into view, lit a moment.
function P.Show(part)
	if P.view ~= "home" then P.Go("home") end
	for _, row in ipairs(P.rows) do
		if row.part == part then
			if row.at then P.scroll.To(row.at - 70) end
			row.back:SetColorTexture(1, 0.82, 0, 0.14)
			row.back:Show()
			C_Timer.After(1, function()
				row.back:SetColorTexture(1, 1, 1, 0.03)
				row.back:SetShown(row:IsMouseOver())
			end)
			return row
		end
	end
end

-- A heading over a group, staying at the box's top while its rows pass under it.
local function MakeHeading(view, group)
	local head = CreateFrame("Frame", nil, view)
	head:SetSize(WIDTH - 4, HEADING)
	head:SetFrameLevel(view:GetFrameLevel() + 60)
	head.ground = head:CreateTexture(nil, "BACKGROUND")
	head.ground:SetAllPoints()
	head.ground:SetColorTexture(LOOK.RAISED[1], LOOK.RAISED[2], LOOK.RAISED[3], 1)
	head.title = K.Text(head, K.WORD_FONT, L[group], "LEFT", 11, { 1, 0.82, 0 })
	if group == "Interface" then
		head.switch = K.Switch(head, function(on)
			Write(L["Interface"] .. " > " .. (on and L["On"] or L["Off"]), { { "styleGeneral", on } })
		end)
		head.switch:SetPoint("LEFT", head.title, "RIGHT", 10, 0)
		C.Tip(head.switch, L["The look of the game's own frames. Names and your Visions keep theirs when it's off."])
	end
	head.all = CreateFrame("Button", nil, head)
	head.all.words = K.Text(head.all, "GameFontHighlightSmall", L["All to Theme"], "RIGHT", 0, LOOK.SOFT)
	head.all:SetSize(head.all.words:GetStringWidth() + 4, HEADING - 4)
	head.all:SetPoint("RIGHT", -11, 0)
	head.all:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
	head.all:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
	head.all:SetScript("OnClick", function() AllToTheme(group) end)
	head.group = group
	return head
end

-- What "Fonts, bars, shapes" holds: the shared look every part starts from, as the style editor has them
-- (Style/Studio/Frames/GeneralBand.lua), in the mock's order.
local FINE = { "Text font", "Title font", "Small names font", "Bar texture", "Panel shape", "Bar shape", "Button shape",
	"Nameplate style", "Outline", "Shadow", "Border", "Size", "Color" }
local function FineRows()
	local at, rows = {}, { high = 34 }
	for i, name in ipairs(FINE) do at[L[name]] = i end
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
local function CountFine()
	local n = 0
	for _, row in ipairs(P.fine) do if Has(row) and Changed(row) then n = n + 1 end end
	return n
end

-- The pages under the stage ---------------------------------------------------------------------------------
local PAGES = {}
function PAGES.home()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	local line = K.Box(page, 0, LINE)
	page.more = K.Line(line, 1, LINE, L["Fonts, bars, shapes"], function() P.Go("more") end)
	local y = LINE + GAP
	if ns.PageMade("Name Style") then
		page.names = K.Box(page, y, NAMES)
		MakeRow(page.names, PARTS[1], 1, NAMES - 2)
		y = y + NAMES + GAP
	end
	local high = P.under:GetHeight() - y
	local box = K.Box(page, y, high)
	local view = CreateFrame("ScrollFrame", nil, box)
	view:SetPoint("TOPLEFT", 0, -2)
	view:SetPoint("BOTTOMRIGHT", 0, 2)
	local child = CreateFrame("Frame", nil, view)
	child:SetWidth(WIDTH)
	view:SetScrollChild(child)
	local heads, down = {}, 0
	for _, group in ipairs({ "Interface", "Visions" }) do
		local head
		for _, part in ipairs(PARTS) do
			if part.group == group and ns.PageMade(part.page) and not (ns.PageGone and ns.PageGone(part.page))
				and (not part.switch or ns.DEFAULTS[part.switch] ~= nil) then
				if not head then
					head = MakeHeading(view, group)
					head.at = down
					heads[#heads + 1] = head
					down = down + HEADING
				end
				local row = MakeRow(child, part, down, ROW)
				row.line = K.Hair(row)
				row.line:SetShown(down > head.at + HEADING)
				row.at = down
				down = down + ROW
			end
		end
	end
	child:SetHeight(down + 4)
	page.heads = heads
	local Signs = C.ScrollSigns(view, child)
	local room = view:GetHeight()
	if not room or room < 10 then room = high - 4 end
	local function To(at)
		at = math.max(0, math.min(at, math.max(0, child:GetHeight() - room)))
		view:SetVerticalScroll(at)
		for i, head in ipairs(heads) do
			local top = math.max(0, head.at - at)
			-- (The next one pushes it out.)
			if heads[i + 1] then top = math.min(top, heads[i + 1].at - at - HEADING) end
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", view, "TOPLEFT", 2, -top)
			head:SetShown(top > -HEADING and top < room)
		end
		if Signs then Signs() end
	end
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta) To(view:GetVerticalScroll() - delta * ROW) end)
	P.scroll = { view = view, child = child, To = To }
	To(0)
	function page:Refresh()
		Edited()
		local n = CountFine()
		self.more:SetSummary(n > 0 and L["%d changed"]:format(n) or L["From the theme"])
		local loose = {}
		for _, row in ipairs(P.rows) do
			Paint(row)
			local part = row.part
			if (part.kind == 3 or part.kind == 1) and State(part) ~= "theme" then loose[part.group] = true end
		end
		for _, head in ipairs(heads) do
			head.all:SetShown(loose[head.group] and (head.group ~= "Interface" or Interface()) or false)
			if head.switch then head.switch:SetValue(Interface()) end
		end
	end
	return page
end
function PAGES.more()
	local page = CreateFrame("Frame", nil, P.under)
	page:SetAllPoints()
	page.head = K.Head(page, function() P.Go("home") end)
	page.head:Set(L["Fonts, bars, shapes"])
	local top = K.HEAD
	local room = P.under:GetHeight() - top
	local view = CreateFrame("ScrollFrame", nil, page)
	view:SetPoint("TOPLEFT", 0, -top)
	view:SetSize(WIDTH, room)
	local child = CreateFrame("Frame", nil, view)
	child:SetWidth(WIDTH)
	view:SetScrollChild(child)
	page.box = K.Rows({ Now = Now, Default = Usual, Has = Has, Own = Changed, Off = function() return false end,
		Pick = Fine, Slid = function() end, Follow = function(row) Fine(row, Usual(row), L["From the theme"]) end,
		ownTip = L["Back to the theme's"] })(child, 0, P.fine)
	local links = K.Box(child, 0, LINE * 3)
	page.links = {}
	for i, each in ipairs({ { "Your themes", "Style Themes" }, { "Interface Recolor", "Interface Recolor" }, { "Overrides", "Style Overrides" } }) do
		page.links[i] = K.Line(links, i, LINE, L[each[1]], function() ns.OpenOptions(each[2]) end)
	end
	local Signs = C.ScrollSigns(view, child)
	local function To(at)
		view:SetVerticalScroll(math.max(0, math.min(at, math.max(0, child:GetHeight() - room))))
		if Signs then Signs() end
	end
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta) To(view:GetVerticalScroll() - delta * 34) end)
	page.To = To
	function page:Refresh()
		self.box:Refresh()
		local y = self.box:GetHeight() + GAP
		links:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
		child:SetHeight(y + LINE * 3 + 4)
		for i, key in ipairs({ false, "irStyle", "styleOverrides" }) do
			self.links[i]:SetSummary(key and (Set(key) ~= false and L["On"] or L["Off"]) or "")
		end
		To(view:GetVerticalScroll() or 0)
	end
	return page
end
function P.Go(name)
	P.view = name
	if P.KeysOn then if name == "home" then P.KeysOff() else P.KeysOn() end end
	P.Draw(true)
end
-- Everything again, as it is now. under: only the page under the stage changed.
function P.Draw(under)
	if P.held or not (P.under and P.under:IsVisible()) then return end
	local page = P.pages[P.view] or PAGES[P.view]()
	P.pages[P.view] = page
	for _, each in pairs(P.pages) do each:SetShown(each == page) end
	page:Refresh()
	if under == true then return end
	P.DrawStrip()
	P.DrawStage()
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
		P.Go("home")
		P.scroll.To(0)
	end)
	for _, part in ipairs(PARTS) do
		if ns.PageMade(part.page) then
			Stand(L[part.id] .. " > " .. L["Theme"], part.reach and REACH .. part.reach or nil, function() return P.Show(part) end)
		end
	end
	for i, row in ipairs(P.fine) do
		Stand(L["Fonts, bars, shapes"] .. " > " .. L[row.l], type(row.prop.key) == "string" and row.prop.key or nil, function()
			P.Go("more")
			return P.pages.more.box.rows[i]
		end)
	end
end

-- The page itself -----------------------------------------------------------------------------------------
-- Opened at "Fonts, bars, shapes" (the old Quick Settings' name: Options.lua's ns.OpenOptions).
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
	-- (Load or Unload Style: the top line's button, as every part's own page has it, Options.lua.)
	ns.LoadPartButton(content, "style")
	local function MakeBody()
		P.fine = FineRows()
		local root = CreateFrame("Frame", nil, content)
		root:SetPoint("TOPLEFT", 8, -10)
		root:SetSize(WIDTH, HIGH)
		P.root, P.canvas = root, canvas
		P.measure = root:CreateFontString(nil, "OVERLAY", K.WORD_FONT)
		P.measure:Hide()
		P.measure.searchSkip = true
		local stage = CreateFrame("Frame", nil, root)
		stage:SetPoint("TOPLEFT")
		stage:SetSize(WIDTH, STAGE)
		stage.zoomSkip, stage.searchSkip = true, true
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		ns.LookDStage(stage)
		P.stage = stage
		P.pieces = {}
		for _, id in ipairs({ "unit", "prd", "plate", "action", "raid", "name" }) do P.pieces[#P.pieces + 1] = MakePiece(id) end
		P.undo = CreateFrame("Button", nil, stage)
		P.undo.words = K.Text(P.undo, "GameFontHighlightSmall", L["Undo"], "LEFT", 0, LOOK.SOFT)
		P.undo:SetSize(P.undo.words:GetStringWidth() + 8, 22)
		P.undo:SetPoint("BOTTOMLEFT", 14, 0)
		P.undo:SetFrameLevel(stage:GetFrameLevel() + 90)
		P.undo:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 0.82, 0) end)
		P.undo:SetScript("OnLeave", function(self) self.words:SetTextColor(LOOK.SOFT[1], LOOK.SOFT[2], LOOK.SOFT[3]) end)
		P.undo:SetScript("OnClick", function()
			if ns.StyleThemeOutOfFights() then P.Once(Studio.Undo) end
		end)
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
			b:SetSize(24, 60)
			b:SetPoint(point)
			b.words = K.Text(b, "GameFontNormalLarge", words, "CENTER", 0)
			b:SetScript("OnClick", function() Along(by) end)
			b:SetScript("OnEnter", function(self) self.words:SetTextColor(1, 1, 1) end)
			b:SetScript("OnLeave", function(self) self.words:SetTextColor(1, 0.82, 0) end)
			return b
		end
		P.back, P.on = Arrow("<", "LEFT", -SHOWN), Arrow(">", "RIGHT", SHOWN)
		local under = CreateFrame("Frame", nil, root)
		under:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -GAP)
		under:SetSize(WIDTH, HIGH - STAGE - STRIP - 2 * GAP)
		P.under = under
		-- Esc, heard only while a page is open under the stage, never in a fight.
		local keys = CreateFrame("Frame", nil, root)
		P.KeysOn, P.KeysOff = K.Keys(keys, function(key)
			if key ~= "ESCAPE" or P.view == "home" or C.ListShown() then return false end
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
			ns.StyleTurnedOn()
			Studio.ClearHistory()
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
	canvas.hubTabs = { { name = PAGE, icon = "Interface\\Icons\\INV_Misc_Gear_08", label = "Style", noSwitch = true } }
	canvas:Hide()
	kit.RegisterSubpage(canvas, PAGE, L["Style"])
end
end) -- (ns.Module "style")

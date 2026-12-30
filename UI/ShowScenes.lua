-- The Interface pages' pictures: each page's frames where they are on the screen, on UI/ShowPicture.lua's stage (its places
-- are Tools/show-one-page-mock.src.html's, 611 wide). ns.ShowScenes[page](stage, Draw). A frame's Paint: its parts by the
-- moment, asked of S.Up as the lines are. Names and faces are the game's own characters'.
-- Cost: made with its page; Paint on a click, a moment or a changed setting only.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
if not (S and ns.ShowPicture) then return end

local Scenes = {}
ns.ShowScenes = Scenes

-- The parts of a row's chips that show with facts: { [part] = true }, and the one whose own When is open.
local function PartsUp(P, key, facts)
	local row = P.rowOf[key]
	if not row then return nil end
	local up, picked = {}, nil
	local open = P.OpenNow()
	local pick = open and open.row == row and P.pick
	for _, field in ipairs(row.fields or {}) do
		if field.kind == "chips" and type(field.items) == "table" then
			local like = field.like and field.like.get()
			for _, item in ipairs(field.items) do
				if item.part then
					up[item.part] = S.Up(like and item.likeRow or item.own, facts)
					if pick and item.own and item.own.key == pick then picked = item.part end
				end
			end
		end
	end
	return up, picked
end
Scenes.PartsUp = PartsUp
-- The event whose line is open, by its id.
local function OpenEvent(P)
	local open = P.OpenNow()
	return open and open.event and open.event.id
end

-- Your resource in the picture, and how much of it: at rest, in a fight, or in its own moment.
local function Resource(facts)
	local token = facts.res or ns.MainPower() or "MANA"
	local over = ns.EMPTY_AT_REST[token]
	if facts.res then return token, ns.ShowRow.RES_AT end
	if facts.combat then return token, over and 0.6 or token == "MANA" and 0.7 or 0.45 end
	return token, over and 0 or 1
end
local function Unit(stage, D, key, x, y, scale, kind, face, name, health, strip)
	local shape = ns.SHOW_UNIT_SHAPES[kind]
	local unit
	local f = stage:Frame(key, x, y, shape.w * scale, shape.h * scale, function(on)
		unit = D.Unit(on, { scale = scale, kind = kind, face = face, name = name, health = health, strip = strip })
	end)
	if not f then return end
	f.unit = unit
	f.Paint = function(facts, _, moment)
		local up, picked = PartsUp(stage.P, key, facts)
		unit.Parts(up, facts.combat, picked)
		if kind == "player" then
			unit.Low(moment == "low")
			unit.Power(Resource(facts))
		end
	end
	return f
end
-- A row (or block) of buttons.
local function Buttons(stage, D, key, x, y, n, from, size, cols)
	return stage:Frame(key, x, y, cols * (size + 2) - 2, math.ceil(n / cols) * (size + 2) - 2, function(on)
		for i = 0, n - 1 do D.Icon(on, i + from + 1, i % cols * (size + 2), math.floor(i / cols) * (size + 2), size) end
	end)
end
local function Bar(stage, D, key, x, y, w, h, share, r, g, b, words)
	return stage:Frame(key, x, y, w, h, function(on) on.fill = D.Bar(on, 0, 0, w, h, share, r, g, b, words) end)
end
local function Ring(stage, D, key, x, y, w, h, r, g, b)
	return stage:Frame(key, x, y, w, h, function(on)
		local tex = D.Tex(on, 0, 0, w, h)
		tex:SetTexture(ns.HELP_DISC)
		tex:SetVertexColor(r, g, b, 0.45)
	end)
end

Scenes["HUD:units"] = function(stage, D)
	Ring(stage, D, "targetcircle", 323, 48, 42, 12, 1, 0.25, 0.19)
	Ring(stage, D, "selfhighlight", 272, 104, 52, 15, 0.31, 0.88, 0.38)
	Unit(stage, D, "player", 116, 34, 0.72, "player", "PLAYER", "Thrall", 0.86)
	Unit(stage, D, "target", 372, 34, 0.72, "target", "TARGET", "Gnoll Brute", 0.62, { 0.82, 0.09, 0.06 })
	Buttons(stage, D, "totemtimers", 120, 88, 4, 4, 14, 4)
	Unit(stage, D, "petframe", 192, 92, 0.62, "small", "PET", "Wolf", 1)
	Unit(stage, D, "tot", 446, 97, 0.66, "small", "PLAYER", "Thrall", 0.86)
	Unit(stage, D, "focus", 8, 10, 0.5, "target", "FOCUS", "Jaina", 0.95, { 0.13, 0.31, 0.78 })
	Unit(stage, D, "focustot", 14, 60, 0.5, "small", "PARTY", "Varian", 0.7)
	stage:Frame("castbar", 236, 128, 140, 9, function(on)
		D.Art(on, "castBack", 0, 0, 140, 9, "BACKGROUND")
		D.Art(on, "castFill", 0, 0, 90, 9, "BORDER")
		D.Art(on, "castFrame", -1, -1, 142, 11, "ARTWORK")
	end)
end

Scenes["HUD:prd"] = function(stage, D)
	local you = CreateFrame("Frame", nil, stage)
	you:SetSize(54, 54)
	you:SetPoint("TOPLEFT", 279, -18)
	D.Face(you, "PLAYER", 0, 0, 54)
	local health = Bar(stage, D, "prd", 221, 82, 170, 13, 0.86, 0.18, 0.66, 0.21)
	if health then
		health.Paint = function(_, _, moment)
			local low = moment == "low"
			health.art.fill:SetWidth(168 * (low and 0.3 or 0.86))
			health.art.fill:SetColorTexture(low and 0.76 or 0.18, low and 0.14 or 0.66, low and 0.09 or 0.21)
		end
	end
	local power = Bar(stage, D, "prdpower", 221, 98, 170, 9, 0.35, 0.77, 0.16, 0.11)
	if power then
		power.Paint = function(facts)
			local token, share = Resource(facts)
			local color = ns.POWER_MARK_COLORS[token] or ns.POWER_MARK_COLORS.MANA
			power.art.fill:SetWidth(math.max(0.01, 168 * share))
			power.art.fill:SetColorTexture(color[1] * 0.85, color[2] * 0.85, color[3] * 0.85)
		end
	end
	Bar(stage, D, "prdmana", 221, 110, 170, 7, 0.7, 0.18, 0.38, 0.85)
	-- (Another addon's power bar: in the game's own place, its row's.)
	for i, bar in ipairs(ns.ADDON_POWER_ROWS or {}) do
		Bar(stage, D, "addon:" .. bar.addon, 221, 110 + i * 10, 170, 7, 0.35, 0.77, 0.16, 0.11)
	end
end

Scenes["HUD:bars"] = function(stage, D)
	stage:Frame("art", 176, 110, 262, 24, function(on) D.Box(on, 0, 0, 262, 24, 0.8) end)
	Buttons(stage, D, "mainbar", 182, 113, 12, 0, 18.9, 12)
	Buttons(stage, D, "bottomleft", 182, 90, 12, 3, 18.9, 12)
	Buttons(stage, D, "bottomright", 182, 67, 12, 6, 18.9, 12)
	Buttons(stage, D, "right1", 588, 6, 12, 2, 9.4, 1)
	Buttons(stage, D, "right2", 574, 6, 12, 5, 9.4, 1)
	Buttons(stage, D, "pet", 182, 50, 10, 7, 13, 10)
	Buttons(stage, D, "stance", 350, 50, 4, 3, 13, 4)
	Buttons(stage, D, "bar6", 16, 60, 12, 1, 16, 6)
	Buttons(stage, D, "bar7", 16, 98, 12, 4, 16, 6)
	Buttons(stage, D, "bar8", 448, 114, 6, 8, 16, 6)
	Buttons(stage, D, "totems", 448, 92, 4, 4, 18, 4)
	Buttons(stage, D, "extra", 448, 56, 1, 8, 26, 1)
end

-- One member of a raid-style frame. o: name, class color, role, which parts it has.
local ROLE = { { 0.29, 0.56, 1 }, { 0.25, 0.75, 0.38 }, { 0.85, 0.29, 0.23 }, { 0.85, 0.29, 0.23 } }
local function Cell(on, D, x, y, i, name)
	local parts, r, g, b = {}, D.ClassColor(i * 3 % 10 + 1)
	D.Fill(on, x, y, 52, 23, 0, 0, 0, 1, "BACKGROUND", 0)
	D.Fill(on, x + 1, y + 1, 50, 21, 0.1, 0.1, 0.11, 1, "BACKGROUND", 1)
	D.Fill(on, x + 1, y + 1, 50 * (100 - i * 7 % 45) / 100, 21, r, g, b, 1, "BORDER", 0)
	D.Fill(on, x + 1, y + 1, 50 * (100 - i * 7 % 45) / 100, 8, 1, 1, 1, 0.14, "BORDER", 1)
	parts.names = { D.Words(on, name, x + 4, y + 3, 9, 1, 1, 1, 38, "LEFT") }
	local role = D.Tex(on, x + 43, y + 3, 6, 6, "OVERLAY", 1)
	role:SetTexture(ns.HELP_DISC)
	role:SetVertexColor(ROLE[i % 4 + 1][1], ROLE[i % 4 + 1][2], ROLE[i % 4 + 1][3])
	parts.roles = { role }
	if i % 3 == 0 then parts.buffs = { D.Icon(on, i + 1, x + 42, y + 13, 8, "OVERLAY", 2) } end
	if i % 4 == 1 then
		parts.debuffs = { D.Fill(on, x + 2, y + 12, 10, 10, 0.82, 0.13, 0.13, 1, "OVERLAY", 1), D.Icon(on, 6, x + 3, y + 13, 8, "OVERLAY", 2) }
	end
	local function Edge(er, eg, eb)
		return { D.Fill(on, x, y, 52, 1, er, eg, eb, 1, "OVERLAY", 3), D.Fill(on, x, y + 22, 52, 1, er, eg, eb, 1, "OVERLAY", 3),
			D.Fill(on, x, y, 1, 23, er, eg, eb, 1, "OVERLAY", 3), D.Fill(on, x + 51, y, 1, 23, er, eg, eb, 1, "OVERLAY", 3) }
	end
	if i == 7 then parts.target = Edge(1, 1, 1) elseif i == 2 then parts.threat = Edge(1, 0.19, 0.13) end
	parts.ready = { D.File(on, "RaidFrame\\ReadyCheck-Ready", x + 18, y + 3, 16, 16, "OVERLAY", 4) }
	return parts
end
-- Shows each cell's parts by the row's chips.
local function PaintCells(P, key, cells, facts, extra)
	local up, picked = PartsUp(P, key, facts)
	up = up or {}
	for _, parts in ipairs(cells) do
		for part, list in pairs(parts) do
			local on = up[part]
			if part == "ready" then on = on and picked == "ready" end
			for i = 1, #list do list[i]:SetShown(on and true or false) end
		end
	end
	if extra then extra:SetShown(up.titles and true or false) end
end
local PETS = { "Wolf", "Cat", "Imp", "Boar" }
local function PetCells(stage, D, key, x, y, w, h, n)
	local cells = {}
	local f = stage:Frame(key, x, y, w, h, function(on)
		for i = 0, n - 1 do
			local cx, cy = i % 2 * 54, math.floor(i / 2) * 25
			D.Fill(on, cx, cy, 52, 23, 0, 0, 0, 1, "BACKGROUND", 0)
			D.Fill(on, cx + 1, cy + 1, 50, 21, 0.25, 0.61, 0.27, 1, "BORDER", 0)
			cells[#cells + 1] = { petnames = { D.Words(on, PETS[i + 1], cx + 4, cy + 3, 9, 1, 1, 1, 44, "LEFT") } }
		end
	end)
	if f then f.Paint = function(facts) PaintCells(stage.P, key, cells, facts) end end
	return f
end
local PEOPLE = { "Thrall", "Jaina", "Varian", "Anduin", "Sylvanas", "Rexxar", "Tyrande", "Malfurion", "Cairne", "Uther" }
Scenes["HUD:party"] = function(stage, D)
	-- The party, by the style it's in: the game's own frames, or raid-style ones.
	local units = {}
	local classic = stage:Frame("party", 14, 8, 96, 122, function(on)
		for i = 0, 2 do
			local spot = CreateFrame("Frame", nil, on)
			spot:SetSize(1, 1)
			spot:SetPoint("TOPLEFT", 0, -i * 42)
			units[i + 1] = D.Unit(spot, { scale = 0.78, kind = "small", face = ({ "PARTY", "FOCUS", "PET" })[i + 1],
				name = ({ "Varian", "Jaina", "Rexxar" })[i + 1], health = ({ 0.7, 0.95, 0.5 })[i + 1] })
		end
	end)
	if classic then
		local HAS = { Portrait = true, Health = true, Power = true, Art = true }
		classic.Paint = function(facts)
			local up = PartsUp(stage.P, "party", facts) or {}
			HAS.Name = up.names
			for _, unit in ipairs(units) do unit.Parts(HAS, false) end
			classic:SetShown(not ns.GroupFrames.RaidStyleNow())
		end
	end
	local cells = {}
	local raidStyle = stage:Frame("rspartyplayers", 14, 16, 52, 123, function(on)
		for i, name in ipairs({ "Thrall", "Varian", "Jaina", "Rexxar", "Anduin" }) do cells[i] = Cell(on, D, 0, (i - 1) * 25, i - 1, name) end
	end)
	if raidStyle then
		raidStyle.Paint = function(facts)
			local row = stage.P.rowOf.rspartyplayers
			PaintCells(stage.P, row and row.heldBy and row.heldBy() or "rspartyplayers", cells, facts)
			raidStyle:SetShown(ns.GroupFrames.RaidStyleNow() and true or false)
		end
	end
	local pets = PetCells(stage, D, "rspartypets", 70, 16, 52, 23, 1)
	if pets then
		local Paint = pets.Paint
		pets.Paint = function(facts)
			Paint(facts)
			pets:SetShown(ns.GroupFrames.RaidStyleNow() and true or false)
		end
	end
	stage:Frame("raidmanager", 128, 20, 12, 96, function(on)
		D.Fill(on, 0, 0, 12, 96, 0.47, 0.47, 0.49, 1, "BACKGROUND", 0)
		D.Fill(on, 0, 1, 11, 94, 0.15, 0.15, 0.17, 1, "BACKGROUND", 1)
	end)
	local raid, title = {}, nil
	local f = stage:Frame("raidplayers", 176, 16, 268, 100, function(on)
		for i = 0, 19 do raid[i + 1] = Cell(on, D, i % 5 * 54, math.floor(i / 5) * 25, i, PEOPLE[i % 10 + 1]) end
		title = D.Words(on, L["Group %d"]:format(1), 0, -12, 9, 1, 0.82, 0)
	end)
	if f then f.Paint = function(facts) PaintCells(stage.P, "raidplayers", raid, facts, title) end end
	PetCells(stage, D, "raidpets", 456, 16, 106, 48, 4)
end

local function Pad(on, D, words, x, y, w, h)
	D.Fill(on, x, y, w, h, 0.42, 0.42, 0.46, 1, "BACKGROUND", 0)
	D.Fill(on, x + 1, y + 1, w - 2, h - 2, 0.12, 0.12, 0.13, 1, "BACKGROUND", 1)
	D.Words(on, words, x, y + (h - 10) / 2, 10, 1, 1, 1, w)
end
Scenes.Gamepad = function(stage, D)
	stage:Frame("gamepadbars", 216, 74, 180, 52, function(on)
		for set = 0, 2 do
			for i, at in ipairs({ { 17, 0 }, { 0, 17 }, { 34, 17 }, { 17, 34 } }) do D.Icon(on, set * 4 + i, set * 64 + at[1], at[2], 16) end
		end
	end)
	stage:Frame("gamepadlegend", 12, 10, 96, 38, function(on)
		Pad(on, D, "A", 0, 0, 18, 18)
		D.Words(on, L["Interact"], 24, 4, 10)
		Pad(on, D, "B", 0, 20, 18, 18)
		D.Words(on, L["Back"], 24, 24, 10)
	end)
	stage:Frame("gamepadreticle", 300, 52, 8, 8, function(on) D.Tex(on, 1, 1, 6, 6):SetTexture(ns.HELP_DISC) end)
	stage:Frame("grouptargeting", 14, 96, 34, 18, function(on) Pad(on, D, "LB", 0, 0, 34, 18) end)
	Bar(stage, D, "gamepadxp", 150, 130, 312, 5, 0.6, 0.54, 0.25, 0.75)
	Bar(stage, D, "gamepadrep", 470, 130, 126, 5, 0.4, 0.18, 0.61, 0.27)
end

Scenes["HUD:buffs"] = function(stage, D)
	stage:Frame("buffcollapse", 356, 14, 12, 18, function(on) D.Words(on, "<", 0, 2, 13, 1, 0.82, 0, 12) end)
	local good, bad, gray, own = {}, {}, {}, nil
	local function Put(tex, i) tex:SetPoint("TOPRIGHT", -i * 25, 0) end
	local f = stage:Frame("buffs", 372, 12, 226, 74, function(on)
		for i = 0, 8 do
			local spot = CreateFrame("Frame", nil, on)
			spot:SetSize(22, 22)
			Put(spot, i)
			D.Icon(spot, i + 4, 0, 0, 22)
			good[i] = spot
		end
		-- (Buff running out's: the one open on the page, with its time, and gray ones for When missing.)
		for i = 0, 3 do
			local spot = CreateFrame("Frame", nil, on)
			spot:SetSize(22, 22)
			spot.icon = D.Icon(spot, 1, 0, 0, 22)
			if i == 0 then
				own = spot
				own.time = D.Words(spot, "", -6, 24, 9, 1, 0.82, 0, 34)
			else
				gray[i] = spot
				spot.icon:SetDesaturated(true)
				spot:SetAlpha(0.65)
			end
			spot:Hide()
		end
		for i = 0, 1 do
			local spot = CreateFrame("Frame", nil, on)
			spot:SetSize(22, 22)
			spot:SetPoint("TOPRIGHT", -i * 25, -42)
			D.Fill(spot, -1, -1, 24, 24, 0.82, 0.13, 0.13, 1, "BACKGROUND")
			D.Icon(spot, i * 4 + 6, 0, 0, 22)
			bad[i] = spot
		end
	end)
	if not f then return end
	f.Paint = function(_, _, moment)
		local event, db, open = moment == "event" and OpenEvent(stage.P), ns.GetDB(), stage.P.OpenNow()
		local fights = moment ~= "event" and open and open.event and open.event.fights and open.event.fights(stage.P, "buffs")
		if fights then event = open.event.id end
		local ending = event == "buffending"
		local one = ending or event == "newbuff" and db.buffPeekOnlyNew
		local gone = event == "newdebuff"
		for i = 0, 8 do
			local own = not one or i == 5
			good[i]:SetShown(own and not gone)
			good[i]:ClearAllPoints()
			Put(good[i], one and db.buffPeekCollapse and 0 or i)
		end
		local name, its, isGray, missing, never -- (never: not on this character)
		if ending then name, its, isGray, missing, never = ns.BuffEndingOpen() end
		if fights then isGray, missing = false, nil end -- (nothing gray in a fight)
		local at = db.buffPeekCollapse and 0 or 5
		local inColor = ending and name and not isGray and not never
		if ending and name then good[5]:Hide() end
		own:SetShown(inColor and true or false)
		if inColor then
			own.icon:SetTexture(ns.BuffEndingIcon(name) or 134400) -- (the question mark)
			local words, left
			if SecondsToTimeAbbrev then words, left = SecondsToTimeAbbrev(its and its.under or tonumber(db.buffEndingSeconds) or 120) end
			own.time:SetText(type(words) == "string" and words:format(left) or "") -- (as under the game's own icons)
			own:ClearAllPoints()
			Put(own, at)
		end
		if ending and (inColor or not name) then at = at + 1 end
		-- (The open one first; not gray as well as in color.)
		local list = {}
		if name and isGray and not never then list[1] = name end
		for _, each in ipairs(missing or {}) do if each ~= name then list[#list + 1] = each end end
		for i = 1, 3 do
			gray[i]:SetShown(list[i] ~= nil)
			if list[i] then
				gray[i].icon:SetTexture(ns.BuffEndingIcon(list[i], true) or 134400)
				gray[i]:ClearAllPoints()
				Put(gray[i], at + i - 1)
			end
		end
		for i = 0, 1 do bad[i]:SetShown(event ~= "newbuff" and not ending and (not gone or i == 0)) end
	end
end

Scenes["HUD:swingtimer"] = function(stage, D)
	local bars = {}
	local f = stage:Frame("swing", 226, 88, 160, 42, function(on)
		for i, c in ipairs({ { 0.85, 0.82, 0.77, 0.62 }, { 0.66, 0.63, 0.55, 0.3 }, { 0.79, 0.7, 0.42, 0.8 } }) do
			bars[i] = CreateFrame("Frame", nil, on)
			bars[i]:SetSize(160, 11)
			D.Bar(bars[i], 0, 0, 160, 11, c[4], c[1], c[2], c[3])
		end
	end)
	if not f then return end
	f.Paint = function()
		local db, _, class = ns.GetDB(), UnitClass("player")
		local held = S.Held("handleSwing")
		local smart, off = not held and db.swingSmartShow, not held and db.swingHideOffHand
		local order = not held and db["swingRangedOnTop" .. class] and { 3, 1, 2 } or { 1, 2, 3 }
		local y = 0
		for _, i in ipairs(order) do
			local on = i == 1 or not smart and (i == 3 or not off)
			bars[i]:SetShown(on)
			if on then
				bars[i]:ClearAllPoints()
				bars[i]:SetPoint("TOPLEFT", 0, -y)
				y = y + 15
			end
		end
	end
end

-- The chat window's lines, by the event that's open.
local LINES = { { "[2. Trade] Rexxar: LF1M tank", 1, 0.75, 0.75 }, { "[Guild] Tyrande: evening all", 0.25, 1, 0.25 },
	{ "Uther says: The road is safe.", 1, 1, 1 }, { "Jaina whispers: ready?", 1, 0.5, 1 } }
local GAME = { { "Cairne has come online.", 1, 1, 0.25 }, { "Varian joins the party.", 1, 1, 0.25 } }
local CHANNELS = { { "[1. General] Anduin: anyone for Hogger?", 1, 0.75, 0.75 }, { "[3. LocalDefense] Westfall is under attack!", 1, 0.75, 0.75 } }
Scenes["HUD:chat"] = function(stage, D)
	local back, tabs, menu, texts
	local f = stage:Frame("chat", 14, 16, 262, 112, function(on)
		back = D.Fill(on, 0, 14, 262, 98, 0, 0, 0, 0.66, "BACKGROUND")
		tabs = CreateFrame("Frame", nil, on)
		tabs:SetAllPoints()
		for i, name in ipairs({ _G.GENERAL or "General", _G.COMBAT_LOG or "Combat Log", _G.WHISPERS or "Whispers" }) do
			D.Fill(tabs, (i - 1) * 62, 0, 60, 13, 0.1, 0.1, 0.11, 0.9, "BORDER")
			D.Words(tabs, name, (i - 1) * 62, 2, 8, 1, 0.82, i == 1 and 0 or 0.4, 60):SetAlpha(i == 1 and 1 or 0.6)
		end
		menu = CreateFrame("Frame", nil, on)
		menu:SetAllPoints()
		for i = 0, 2 do D.Box(menu, -12, 70 + i * 14, 11, 12) end
		texts = {}
		for i = 1, 4 do texts[i] = D.Words(on, "", 5, 112 - (5 - i) * 15, 11, 1, 1, 1, 250, "LEFT") end
	end)
	if not f then return end
	f.Paint = function(facts, _, moment)
		local P, db = stage.P, ns.GetDB()
		local event = moment == "event" and OpenEvent(P)
		local up = PartsUp(P, "chat", facts) or {}
		local only = event and db.chatPeekLinesOnly
		back:SetShown(event and db.chatPeekBackground and not only or not event and up.chatbackground or false)
		tabs:SetShown(event and db.chatPeekTabs and not only or not event and up.chattabs or false)
		menu:SetShown(event and db.chatPeekButtons and not only or not event and up.chatmenu or false)
		local lines = event == "chatgame" and GAME or event == "chatchannels" and CHANNELS or LINES
		local first = only and #lines > 2 and #lines - 1 or 1
		for i = 1, 4 do
			local line = lines[i - (4 - #lines)]
			local at = i - (4 - #lines)
			texts[i]:SetText(line and at >= first and line[1] or "")
			if line then texts[i]:SetTextColor(line[2], line[3], line[4]) end
		end
	end
end

Scenes["HUD:minimap"] = function(stage, D)
	local Z = 0.52
	local parts, dots, name = {}, {}, nil
	local f = stage:Frame("minimap", 532 - 108.75 * Z, 0, 217.5 * Z, 140, function(on)
		D.Ground(on, 9.75 * Z, 82 - 99 * Z, 198 * Z)
		local function Atlas(atlas, x, y, w, h, layer) return D.Atlas(on, atlas, 108.75 * Z + x * Z, 82 + y * Z, w * Z, h * Z, layer or "ARTWORK", 1) end
		Atlas("ui-hud-minimap-frame", -108.75, -116.25, 217.5, 225)
		parts.minimapdial = { Atlas("UI-HUD-Minimap-DayCycle", 37, -104.6, 37.5, 37.5) }
		parts.minimaptracking = { D.File(on, "Minimap\\Tracking\\None", 108.75 * Z - 96.5 * Z, 82 - 153.5 * Z, 11, 11, "ARTWORK", 2) }
		parts.minimapcalendar = { D.File(on, "Calendar\\UI-Calendar-Button", 108.75 * Z + 79 * Z, 82 - 153.5 * Z, 11, 11, "ARTWORK", 2, 0, 0.39, 0, 0.78) }
		local head = D.Fill(on, 108.75 * Z - 75 * Z, 82 - 153.5 * Z, 152 * Z, 11, 0.06, 0.055, 0.05, 0.9, "BORDER")
		parts.minimapheader = { head }
		parts.minimapzone = { D.Words(on, "Elwynn", 20, 3, 9, 1, 0.82, 0) }
		parts.minimapclock = { D.Words(on, "12:40", 70, 3, 9) }
		parts.minimapcoords = { D.Words(on, "42, 65", 40, 128, 9) }
		parts.minimapmail = { D.File(on, "Minimap\\Tracking\\Mailbox", 96, 28, 12, 12, "OVERLAY", 2) }
		parts.minimapaddons = { D.File(on, "Icons\\INV_Misc_Gear_01", 4, 104, 12, 12, "OVERLAY", 2) }
		for i, each in ipairs({ { -30, 20, 1, 0.82, 0 }, { 34, -30, 0.31, 0.88, 0.38 }, { 10, 46, 1, 0.82, 0 } }) do
			dots[i] = D.Tex(on, 108.75 * Z + each[1] * Z * 1.3, 82 + each[2] * Z * 1.3, 7, 7, "OVERLAY", 3)
			dots[i]:SetTexture(ns.HELP_DISC)
			dots[i]:SetVertexColor(each[3], each[4], each[5])
		end
		name = D.Words(on, "Copper Vein", -20, 88, 9, 1, 0.82, 0)
	end)
	if f then
		f.Paint = function(facts, _, moment)
			local P, db = stage.P, ns.GetDB()
			local event = moment == "event" and OpenEvent(P)
			local up = PartsUp(P, "minimap", facts) or {}
			local with = ns.ShowPageKit.RevealParts and ns.ShowPageKit.RevealParts() or {}
			for part, list in pairs(parts) do
				for i = 1, #list do list[i]:SetShown((event and with[part] or not event and up[part]) and true or false) end
			end
			for i, dot in ipairs(dots) do dot:SetShown(event == "dots" or event == "reveal" and i == 1) end
			name:SetShown(event == "dots" and db.minimapDotNames and true or false)
		end
	end
	stage:Frame("waypoint", 268, 42, 44, 34, function(on)
		D.Atlas(on, "Waypoint-MapPin-Tracked", 13, 0, 18, 18)
		D.Words(on, "142 yd", 0, 20, 10, 1, 0.82, 0, 44)
	end)
	stage:Frame("belowminimap", 372, 112, 94, 20, function(on)
		D.Box(on, 0, 0, 94, 20, 0.8)
		D.Words(on, "Lumber Mill 2/5", 0, 5, 10, 1, 1, 1, 94)
	end)
end

local QUESTS = { { "The Defias Brotherhood", "- Defias Bandits: 7/10" }, { "Red Linen Goods", "- Red Linen Bandana: 2/6" },
	{ "Kobold Candles", "- Kobold Candle: 8/8" } }
Scenes["HUD:quests"] = function(stage, D)
	local head, list = nil, {}
	local f = stage:Frame("quests", 410, 6, 190, 126, function(on)
		head = CreateFrame("Frame", nil, on)
		head:SetSize(196, 17)
		head:SetPoint("TOPLEFT", -6, 0)
		D.Atlas(head, "ui-questtracker-primary-objective-header", 0, 0, 196, 17, "BACKGROUND")
		D.Words(head, _G.QUESTS_LABEL or L["Quests"], 10, 2, 11, 1, 0.82, 0)
		for i, quest in ipairs(QUESTS) do
			local spot = CreateFrame("Frame", nil, on)
			spot:SetSize(190, 30)
			D.Words(spot, quest[1], 4, 0, 11, 1, 0.82, 0)
			spot.line = D.Words(spot, quest[2], 12, 13, 10, 0.8, 0.8, 0.8)
			list[i] = spot
		end
	end)
	if not f then return end
	f.Paint = function(_, _, moment)
		local db = ns.GetDB()
		local event = moment == "event" and OpenEvent(stage.P) ~= nil
		local only = event and db.questRevealOnlyThat
		head:SetShown(not only)
		for i, spot in ipairs(list) do
			spot:SetShown(not only or i == 2)
			spot:ClearAllPoints()
			spot:SetPoint("TOPLEFT", 0, -(only and db.questRevealCollapse and 20 or 20 + (i - 1) * 34))
			local new = event and i == 2
			spot.line:SetText(new and (QUESTS[i][2]:gsub("2/6", "3/6")) or QUESTS[i][2])
			spot.line:SetTextColor(new and 1 or 0.8, new and 1 or 0.8, new and 1 or 0.8)
		end
	end
end

Scenes["HUD:combat"] = function(stage, D)
	stage:Frame("stopwatch", 488, 14, 110, 28, function(on)
		D.Box(on, 0, 0, 110, 28, 0.92)
		D.Words(on, "00:02:41", 0, 7, 14, 1, 1, 1, 110)
	end)
	stage:Frame("countdown", 286, 28, 40, 50, function(on)
		D.File(on, "Timer\\BigTimerNumbers", -10, 0, 60, 40, "ARTWORK", 0, 0.75, 1, 0, 0.332)
	end)
	Bar(stage, D, "mirror", 226, 10, 160, 12, 0.55, 0.18, 0.48, 0.85, _G.BREATH_LABEL or L["Breath"])
	Bar(stage, D, "encounter", 226, 112, 160, 12, 0.4, 0.79, 0.54, 0.11, "Hogger")
	stage:Frame("meters", 16, 40, 150, 76, function(on)
		D.Fill(on, 0, 0, 150, 76, 0, 0, 0, 0.6, "BACKGROUND")
		for i, each in ipairs({ { "Thrall", 1, 7 }, { "Jaina", 0.8, 3 }, { "Varian", 0.62, 1 }, { "Rexxar", 0.4, 6 } }) do
			local r, g, b = D.ClassColor(each[3])
			D.Fill(on, 3, 4 + (i - 1) * 18, 144 * each[2], 15, r, g, b, 1, "BORDER", 0)
			D.Fill(on, 3, 4 + (i - 1) * 18, 144 * each[2], 6, 1, 1, 1, 0.14, "BORDER", 1)
			D.Words(on, each[1], 8, 7 + (i - 1) * 18, 9)
		end
	end)
end

local MICRO = { "SpellbookAbilities", "SpecTalents", "Questlog", "Achievements", "Groupfinder", "GameMenu" }
Scenes["HUD:interface"] = function(stage, D)
	Bar(stage, D, "xp", 120, 130, 372, 6, 0.62, 0.54, 0.25, 0.75)
	Bar(stage, D, "rep", 120, 121, 372, 6, 0.4, 0.18, 0.61, 0.27)
	stage:Frame("micro", 500, 102, 104, 19, function(on)
		for i, name in ipairs(MICRO) do
			if not D.Atlas(on, "UI-HUD-MicroMenu-" .. name .. "-Up", (i - 1) * 17, 0, 15, 19) then D.Box(on, (i - 1) * 17, 0, 15, 19) end
		end
	end)
	stage:Frame("bags", 548, 125, 50, 10, function(on) for i = 0, 3 do D.Box(on, i * 13, 0, 11, 10) end end)
	stage:Frame("topcenter", 236, 6, 140, 20, function(on)
		D.Box(on, 0, 0, 140, 20, 0.8)
		D.Words(on, "Stormwind 3 - 1", 0, 5, 10, 1, 1, 1, 140)
	end)
	stage:Frame("durability", 540, 30, 44, 62, function(on)
		D.File(on, "Durability\\UI-Durability-Icons", 12, 0, 20, 20, "ARTWORK", 0, 0.0156, 0.1406, 0, 0.1406)
		D.File(on, "Durability\\UI-Durability-Icons", 6, 18, 32, 24, "ARTWORK", 0, 0.4844, 0.6875, 0, 0.1406):SetVertexColor(1, 0.3, 0.2)
		D.File(on, "Durability\\UI-Durability-Icons", 8, 42, 28, 20, "ARTWORK", 0, 0.7188, 0.9688, 0.1563, 0.375)
	end)
	stage:Frame("errors", 236, 32, 140, 14, function(on) D.Words(on, _G.ERR_OUT_OF_RAGE or "Not enough rage", 0, 0, 11, 1, 0.13, 0.13, 140) end)
	stage:Frame("raidwarning", 206, 52, 200, 18, function(on) D.Words(on, "Pull in 10", 0, 0, 15, 1, 0.28, 0, 200) end)
	stage:Frame("flags", 12, 20, 92, 34, function(on)
		for i, each in ipairs({ { "Thrall", 0.76, 0.14, 0.09 }, { "Anduin", 0.18, 0.38, 0.85 } }) do
			local y = (i - 1) * 18
			D.Fill(on, 0, y, 92, 16, 0.05, 0.05, 0.06, 0.8, "BACKGROUND")
			D.Fill(on, 4, y + 3, 8, 10, each[2], each[3], each[4])
			D.Words(on, each[1], 17, y + 3, 10)
		end
	end)
	stage:Frame("voice", 12, 86, 82, 20, function(on)
		D.Fill(on, 0, 0, 82, 20, 0.05, 0.05, 0.06, 0.8, "BACKGROUND", -1)
		D.Face(on, "FOCUS", 3, 2, 16, "ARTWORK")
		D.Words(on, "Jaina", 25, 5, 10)
	end)
end

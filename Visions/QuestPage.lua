-- Quest Vision's page (Tools/quest-vision-menu-plan.md, the mock Tools/quest-vision-menu-mock.src.html): a picture of a
-- short story (a mob you still need, a crate, a farmer to talk to), a card of rows, + More. The rows are
-- UI/CardKit.lua's. The marks, the burst, the lights, the item button and the talk are drawn by the game's own code
-- (QuestMarks.lua, QuestItemButton.lua, QuestTalk.lua), so what's shown is what you get.
-- Cost: nothing outside the open page. Still, the picture and the tiles are drawn once a change; a loop runs only
-- while the picture's eye plays, or with an object's or Quest Sense's row open (one light, or the ring).
local _, ns = ...
ns.Module("visions", function()
if not ns.CardPage then return end
local L = ns.L
local W, HEIGHT = ns.CARD_WIDTH, 240
local AT = 200 -- (where a line's control starts, as the kit's)
local LOOKS, OBJECTS = ns.QUEST_LOOKS, ns.QUEST_OBJECT_LOOKS
local STORY = 13.2 -- (seconds)
local SHORT = 9.4 -- (...with Dialogue off: it ends as the farmer's mark goes)
local BIG = 1.5 -- (the picture's marks over the game's: its mobs stand closer than in the world)
-- Where the three stand in the picture, from its top left.
local FOE, FRIEND, CRATE = { 428, 42 }, { 122, 72 }, { 280, 206 }

local function DB() return ns.GetDB() end
local function Clamp(v) return math.max(0, math.min(1, v)) end
local function NameOf(list, value)
	for _, each in ipairs(list) do if each[1] == value then return each[2] end end
	return ""
end

-- All of Quest Vision told, as a setting changes here.
local function Changed()
	ns.RepaintQuestMarks(true)
	ns.RefreshTargetQuestIcon()
	ns.UpdateQuestGlow()
	ns.RefreshQuestItemStyle()
	ns.RefreshQuestItemButton()
	ns.RefreshQuestTalk()
	ns.RefreshQuestTalkStyle()
	if ns.plates and ns.plates.RefreshSoon then ns.plates.RefreshSoon() end
end

local function Fonts(key)
	return function()
		local general, list, first = ns.GeneralStyleValue(key), {}, nil
		if general ~= nil then
			first = { value = "general", text = ns.SharedStyleSource(key) .. " (" .. ns.StyleFontName(general) .. ")" }
			list[1] = first
		end
		for _, choice in ipairs(ns.StyleFontChoices()) do
			if first and choice.value == general then first.font = choice.font end
			list[#list + 1] = choice
		end
		return list
	end
end
local function Outlines(key)
	return { { -1, L["General"], ns.SharedStyleSource(key) }, { 0, L["None"] }, { 1, L["Thin"] }, { 2, L["Thick"] } }
end
local function Shadows(key)
	return { { "general", L["General"], ns.SharedStyleSource(key) }, { "game", L["The game's"] }, { "on", L["Shadow"] },
		{ "none", L["None"] } }
end
local FRAME_NAMES = { game = "The game's", none = "None", thin = "Thin", thick = "Thick", custom = "Custom" }
local function Frames()
	local key, list = "questItemFrame", {}
	local general = ns.GeneralStyleValue(key)
	if general ~= nil then
		list[1] = { value = "general", text = ns.SharedStyleSource(key) .. " (" .. L[FRAME_NAMES[general] or "None"] .. ")" }
	end
	for _, value in ipairs({ "game", "none", "thin", "thick", "custom" }) do
		list[#list + 1] = { value = value, text = L[FRAME_NAMES[value]] }
	end
	return list
end
local function KeyWords()
	local key = GetBindingKey("CINEMATIC_QUESTSENSE")
	return key and (GetBindingText and GetBindingText(key) or key) or L["Not set"]
end

-- The picture's parts ----------------------------------------------------------------------------
-- (read: a function giving the settings it's drawn with; none: yours. The list's demo, Visions/VisionDemos.lua.)
local function MakeStory(picture, read)
	local DB = read or DB -- luacheck: ignore 431
	local fx, S = picture.fx, {}
	local function Shade(x, y, w)
		local shade = fx:CreateTexture(nil, "BACKGROUND", nil, 1)
		shade:SetTexture(ns.TEXTURES .. "SoftGlow")
		shade:SetVertexColor(0, 0, 0, 0.7)
		shade:SetSize(w, w * 0.28)
		shade:SetPoint("CENTER", fx, "TOPLEFT", x, -y)
		return shade
	end
	S.shades = { foe = Shade(FOE[1], 222, 130), friend = Shade(FRIEND[1], 222, 110), crate = Shade(CRATE[1], 214, 80) }
	-- (A gnoll, and yourself for the one to talk to: models by a display known to work, Style/CombatTextMenu.lua's.)
	local function Figure(x, y, w, h, set)
		local model = CreateFrame("PlayerModel", nil, fx)
		model:SetSize(w, h)
		model:SetPoint("TOP", fx, "TOPLEFT", x, -y)
		model.ok = pcall(set, model)
		return model
	end
	S.foe = Figure(FOE[1], 72, 150, 152, function(model)
		model:SetDisplayInfo(384)
		model:SetFacing(-0.35)
	end)
	S.friend = Figure(FRIEND[1], 104, 130, 120, function(model)
		model:SetUnit("player")
		model:SetFacing(0.35)
	end)
	local crate = CreateFrame("Frame", nil, fx)
	crate:SetSize(46, 46)
	crate:SetPoint("BOTTOM", fx, "TOPLEFT", CRATE[1], -214)
	local art = crate:CreateTexture(nil, "ARTWORK")
	art:SetAllPoints()
	art:SetTexture("Interface\\Icons\\INV_Crate_03")
	art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local round = crate.CreateMaskTexture and crate:CreateMaskTexture()
	if round then
		round:SetAllPoints()
		round:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		art:AddMaskTexture(round)
	end
	S.crate = crate
	-- The dark of Quest Sense: over the three, under their marks.
	local level = fx:GetFrameLevel()
	local dark = CreateFrame("Frame", nil, fx)
	dark:SetAllPoints()
	dark:SetFrameLevel(level + 8)
	S.dark = dark:CreateTexture(nil, "BACKGROUND")
	S.dark:SetAllPoints()
	S.dark:SetColorTexture(0.03, 0.04, 0.08, 1)
	S.dark:SetAlpha(0)
	S.wave = ns.NewQuestSenseWave(dark, fx, "BOTTOM")

	S.over = CreateFrame("Frame", nil, fx)
	S.over:SetAllPoints()
	S.over:SetFrameLevel(level + 12)
	S.light = ns.NewQuestLight(S.over)
	local function Mark(x, y)
		local holder = CreateFrame("Frame", nil, S.over)
		holder:SetSize(24, 24)
		holder:SetPoint("CENTER", fx, "TOPLEFT", x, -y)
		holder.texture = holder:CreateTexture(nil, "OVERLAY")
		holder.texture:SetAllPoints()
		return holder
	end
	S.foeMark, S.friendMark, S.crateMark = Mark(FOE[1], FOE[2]), Mark(FRIEND[1], FRIEND[2]), Mark(CRATE[1], CRATE[2] - 76)
	S.burst = ns.NewQuestBurst(S.over)
	S.plate = S.over:CreateTexture(nil, "ARTWORK")
	S.plate:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	S.plate:SetVertexColor(0.85, 0.12, 0.1)
	S.plate:SetSize(96, 9)
	S.plate:SetPoint("CENTER", fx, "TOPLEFT", FOE[1], -(FOE[2] + 30))
	S.name = S.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	S.name:SetText(L["Gnoll Brute"])
	S.name:SetTextColor(1, 0.29, 0.23)
	S.name.searchSkip = true
	-- The item button and the talk, as the game's own code makes them.
	S.item = CreateFrame("Frame", nil, S.over)
	S.item.parts = ns.MakeQuestItemParts(S.item)
	S.item.parts.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_07")
	S.item:SetFrameLevel(level + 16)
	S.talk = ns.MakeQuestTalkPreview(S.over, 330, true)
	S.talk:SetFrameLevel(level + 20)

	local function Put(holder, kind, icon, share, alpha)
		local look = DB().questMarkLook
		local size = ns.QuestMarkSize(false, look) * BIG
		holder:SetSize(size, size)
		holder:SetAlpha(alpha)
		holder:SetShown(alpha > 0 and look ~= "none")
		if holder:IsShown() then ns.PaintQuestLook(holder.texture, look, kind, size, icon, share) end
	end
	-- (Quest Sense's answer, s seconds into it; nil: none.)
	local function Answer(holder, s)
		if s and not holder:IsShown() then s = nil end
		if not s and not holder.answered then return end
		holder.answered = s ~= nil
		ns.DrawQuestAnswer(holder.texture, s or -1, holder:GetHeight(), 1)
	end
	function S.Words(on)
		-- (Set as a setting changes, not as it plays.)
		ns.StyleQuestItem(S.item.parts, ns.QuestItemLook(), DB().questItemSize)
		S.item:SetSize(DB().questItemSize, DB().questItemSize)
		local key = GetBindingKey("CLICK CinematicQuestItemButton:LeftButton")
		S.item.parts.hotkey:SetText(key and GetBindingText and GetBindingText(key, true) or key or "E")
		S.item:ClearAllPoints()
		S.item:SetPoint("BOTTOM", fx, "BOTTOM", 0, 18)
		S.talk:Refresh()
		local scale = math.min(0.9, 0.62 * (DB().questTalkScale or 1), (HEIGHT - 16) / S.talk:GetHeight())
		S.talk:SetScale(scale)
		S.talk:ClearAllPoints()
		S.talk:SetPoint("LEFT", fx, "LEFT", 178 / scale, 0)
		S.light.Set(DB().questObjectLook)
		S.light:ClearAllPoints()
		S.light:SetPoint("CENTER", fx, "TOPLEFT", CRATE[1], DB().questObjectLook == "flare" and -210 or -162) -- (over it, as in the game)
		S.over:SetAlpha(on and 1 or 0)
	end
	-- (Models draw through a faded page: gone while it's one.)
	function S.Figures(foe, friend)
		local frame, faded = picture, false
		while frame and not faded do
			local alpha = frame:GetAlpha()
			faded = type(alpha) == "number" and alpha <= 0.01
			frame = frame:GetParent()
		end
		S.foe:SetShown(S.foe.ok and foe and not faded)
		S.friend:SetShown(S.friend.ok and friend and not faded)
	end

	-- As it is t seconds into the story, or still (t nil): only then what row covers (nil: the marks and the light).
	function S.Draw(t, row, on, clock)
		local db = DB()
		local still = t == nil
		local function See(id) return not still or (not row or row == "more" or row == "sense" or row == id) end
		local function Come(n) return still and 1 or Clamp((t - 0.4 - n * 0.35) / 0.45) end
		local dead, taken = not still and t > 4.6, not still and t > 7.6
		local sensing = still and row == "sense" and db.questSense
		S.dark:SetAlpha(sensing and on and math.min(0.6, db.questSenseDim or 0) or 0)
		-- (As the key plays it, over and over: the wave, then the marks' and the light's answers.)
		local since = sensing and on and clock and clock % 4.4 or nil
		if since then S.wave.Draw(since, W * 0.625, 0, 4) else S.wave.Hide() end
		S.Figures(still or t < 5.4, true)
		S.shades.foe:SetShown(still or t < 5.4)
		-- (Not behind the words of the Dialogue row's own view.)
		local objects = db.questObjectGlow or sensing
		local crate = objects and not taken and not (still and row == "dialogue" and db.questTalk)
		S.crate:SetShown(crate)
		S.shades.crate:SetShown(crate)

		local lit = objects and See("objects") and not taken
		local come = Come(1)
		if db.questObjectLook == "flare" and not still and t > 4 then come = come * (1 - Clamp(t - 4)) end
		S.light:SetShown(lit and come > 0)
		if S.light:IsShown() then
			S.light:SetAlpha(come)
			S.light.Draw(clock or t or 1.4)
		end
		Put(S.crateMark, "normal", "object", 0, lit and db.questObjectLook == "flare" and Come(1) or 0)

		local marks = sensing or db.questMobsMark and not (db.questSenseOnly and db.questSense and not ns.questSenseParked) and See("marks")
		local share = still and 0.62 or t < 3 and 0.62 or t < 4.6 and 0.81 or 1
		Put(S.foeMark, "enemy", "loot", share, marks and not dead and Come(0) or 0)
		Put(S.friendMark, "normal", "talk", 0, marks and not (still and row == "dialogue")
			and (still and 1 or Come(2) * (1 - Clamp((t - 9) * 4))) or 0)
		Answer(S.foeMark, since and since - 0.4)
		Answer(S.friendMark, since and since - 0.58)
		S.light.Answer(since and S.light:IsShown() and since >= 0.5 and since - 0.5 or nil)
		S.plate:SetShown(marks and db.questMobsPlate and not dead or false)
		S.name:SetShown(marks and db.questMobsName and not dead or false)
		S.name:SetPoint("CENTER", fx, "TOPLEFT", FOE[1], -(FOE[2] + (db.questMobsPlate and 44 or 30)))
		local bursts = db.questMarkBurst and db.questMobsMark and not still
		local first = bursts and t < 6
		S.burst:ClearAllPoints()
		if first then S.burst:SetPoint("CENTER", S.foeMark) else S.burst:SetPoint("CENTER", S.light) end
		S.burst.At(bursts and (first and t - 4.6 or objects and t - 7.6) or nil)

		local item = still and (row == "item" and 1 or 0) or math.min(Clamp((t - 5.4) * 4), Clamp((7.4 - t) * 4))
		S.item:SetAlpha(item)
		S.item:SetShown(db.questItemButton and item > 0)
		local talk = still and (row == "dialogue" and 1 or 0) or math.min(Clamp((t - 9.2) * 3), Clamp((STORY - t) * 3))
		S.talk:SetAlpha(talk)
		S.talk:SetShown(db.questTalk and talk > 0)
	end
	return S
end
ns.QuestStory = { Make = MakeStory, height = HEIGHT, scene = "arathi",
	Seconds = function(db) return db.questTalk and STORY or SHORT end }

function ns.CreateQuestVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Quest Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	kit.PageSwitch(content, "questVision", L["Enable Page"], L["Turns Quest Vision on or off."], title, Changed)

	ns.LazyPageBody(canvas, "Quest Vision", function()
	local spec = { key = "questVision", changed = Changed }
	local P = ns.CardPage(kit, canvas, content, spec)
	local rows, tiles, S = {}, {}, nil
	local card -- (the rows)
	local function OpenRow()
		return card and card.open and card.open.id or nil
	end

	function P.StorySeconds() return DB().questTalk and STORY or SHORT end
	local picture = P.Picture({ height = HEIGHT, scene = "arathi", key = "quest_picture", name = L["Quest Vision"],
		tip = L["Plays a short quest."], seconds = P.StorySeconds,
		draw = function(_, t)
			if S then S.Draw(P.On() and t or nil, OpenRow(), P.On(), t) end
		end,
		made = function(made) S = MakeStory(made) end })
	-- A click on one of the three opens its row.
	local hit = CreateFrame("Button", nil, picture)
	hit:SetAllPoints()
	hit:SetFrameLevel(picture.fx:GetFrameLevel() + 25)
	hit:SetScript("OnClick", function(self)
		if not P.On() then return end
		local x = GetCursorPosition() / self:GetEffectiveScale() - (self:GetLeft() or 0)
		P.Open(rows[x < 200 and DB().questTalk and "dialogue" or x >= 200 and x < 340 and DB().questObjectGlow and "objects" or "marks"], true)
	end)
	-- (Still, but for what only shows moving: the open row's light, and Quest Sense's ring.)
	local alive, since = CreateFrame("Frame", nil, picture), 0
	ns.SetOnUpdate(alive, function(_, elapsed)
		since = since + elapsed
		if not picture.Playing() then S.Draw(nil, OpenRow(), true, since) end
	end)

	-- A line's dropdown. list: a function giving { value, text } each.
	local function Drop(key, list, tip)
		return function(row)
			local drop = kit.Dropdown(content, key, list, 230, P.Touched)
			if not drop then
				drop = CreateFrame("Frame", nil, row)
				drop.Wanted = function() return false end
				return drop
			end
			drop:SetParent(row)
			drop:ClearAllPoints()
			drop:SetPoint("LEFT", row, "LEFT", AT, 0)
			drop:SetFrameLevel(row:GetFrameLevel() + 2)
			drop.searchLabel = row.label
			if tip then kit.Tooltip(drop, tip) end
			drop.Wanted = function() return true end
			P.controls[key] = drop
			return drop
		end
	end
	-- Looks as tiles, each drawn small by the game's code. draw(tile, area): once made and after each change.
	local TILE_H = 92
	local function Tiles(list, key, choices, make, wanted)
		local grid = CreateFrame("Frame", nil, list.host)
		grid.tiles = {}
		local function Now() return DB()[key] end
		for i, choice in ipairs(choices) do
			local tile = CreateFrame("Button", nil, grid)
			tile:SetHeight(TILE_H)
			tile.value = choice[1]
			if tile.SetClipsChildren then tile:SetClipsChildren(true) end
			local over = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
			over:SetPoint("TOPLEFT", 4, -4)
			over:SetPoint("BOTTOMRIGHT", -4, 4)
			over:SetColorTexture(1, 1, 1, 0.04)
			over:Hide()
			local name = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			name:SetPoint("BOTTOMLEFT", 2, 7)
			name:SetPoint("BOTTOMRIGHT", -2, 7)
			name:SetWordWrap(false)
			name:SetText(choice[2])
			-- (A long word, as Italian's "Personalizzata": smaller letters, then cut with "...". Only as the tile's width changes.)
			function tile:FitName(room)
				if self.nameRoom == room then return end
				self.nameRoom = room
				name:SetTextScale(1)
				local wide = name:GetUnboundedStringWidth()
				if wide > room then name:SetTextScale(math.max(0.75, room / wide)) end
			end
			tile.Draw = make(tile, choice[1])
			function tile:Refresh()
				local picked = Now() == choice[1]
				if self.shownPicked == picked then return end
				self.shownPicked = picked
				ns.CardBox(self, picked and { 0.17, 0.14, 0.05 } or { 0.08, 0.08, 0.09 },
					picked and { 1, 0.82, 0, 0.9 } or { 0.24, 0.24, 0.26, 1 }, 9)
				name:SetTextColor(picked and 1 or 0.78, picked and 0.82 or 0.78, picked and 0 or 0.78)
			end
			tile:SetScript("OnEnter", function() over:Show() end)
			tile:SetScript("OnLeave", function() over:Hide() end)
			kit.Tooltip(tile, choice[3])
			tile:SetScript("OnClick", function()
				if not P.On() or Now() == choice[1] then return end
				DB()[key] = choice[1]
				P.Touched()
				kit.Refresh()
			end)
			kit.AddControl(tile)
			grid.tiles[i] = tile
			tiles[#tiles + 1] = tile
		end
		-- (Six fit at 80; a seventh, only while picked, makes them narrower.)
		function grid.fit()
			local shown = 0
			for _, tile in ipairs(grid.tiles) do
				tile.here = not wanted or wanted(tile.value)
				if tile.here then shown = shown + 1 end
			end
			local wide, x = shown > 6 and 69 or 80, 14
			for _, tile in ipairs(grid.tiles) do
				tile:SetShown(tile.here)
				if tile.here then
					tile:SetWidth(wide)
					tile:FitName(wide - 5) -- (its 2 at each side, and 1 for rounding)
					tile:ClearAllPoints()
					tile:SetPoint("TOPLEFT", grid, "TOPLEFT", x, -8)
					x = x + wide + 7
				end
			end
			return TILE_H + 18
		end
		grid.settingKey = key
		kit.RecordKey(content, key)
		return list:Part(grid)
	end
	-- Several small switches side by side: { key, text, tip }.
	local function Ticks(list)
		return function(row)
			local holder, x = CreateFrame("Frame", nil, row), 0
			holder:SetSize(10, 24)
			holder:SetPoint("LEFT", row, "LEFT", AT, 0)
			holder:SetFrameLevel(row:GetFrameLevel() + 2)
			holder.Wanted = function() return true end
			for _, each in ipairs(list) do
				local key = each[1]
				local button = CreateFrame("Button", nil, holder)
				button.words = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				button.words:SetPoint("CENTER")
				button.words:SetText(each[2])
				button.words.searchSkip = true
				button:SetSize(math.ceil(button.words:GetStringWidth()) + 20, 24)
				button:SetPoint("LEFT", x, 0)
				x = x + button:GetWidth() + 6
				function button:Refresh()
					local on = DB()[key] and true or false
					ns.CardBox(self, on and { 0.24, 0.2, 0.06 } or { 0.06, 0.06, 0.07 },
						on and { 1, 0.82, 0, 0.55 } or { 0.29, 0.29, 0.31, 1 }, 7)
					self.words:SetTextColor(on and 1 or 0.74, on and 0.82 or 0.74, on and 0 or 0.76)
				end
				button:SetScript("OnClick", function()
					DB()[key] = not DB()[key]
					P.Touched()
					kit.Refresh()
				end)
				button.settingKey, button.searchLabel, button.searchEdges = key, each[2], row.edges
				kit.RecordKey(content, key)
				kit.AddControl(button)
				kit.Tooltip(button, each[3])
				P.controls[key] = button
			end
			return holder
		end
	end
	local function Own(key, value) return function() return DB()[key] == value end end
	local function Px(value) return ("%d px"):format(value) end
	local function Sec(value) return L["%d sec"]:format(value) end

	card = P.Card()
	local function Row(id, label, o)
		o.opens, o.at = true, true
		rows[id] = card:Line(label, o)
		-- (Its words where the controls start, clear of its switch.)
		local words = rows[id].value
		words:ClearAllPoints()
		words:SetPoint("LEFT", rows[id], "LEFT", AT, 0)
		words:SetWidth(rows[id]:GetWidth() - AT - 90)
		words:SetJustifyH("LEFT")
		words:SetWordWrap(false)
		rows[id].id = id
		return rows[id].sub
	end

	-- A row only for who has it on (ns.QuestRowShown): not there, a search doesn't find it or its lines either.
	local function Kept(id, key)
		return function()
			local shown = ns.QuestRowShown(key)
			local row = rows[id]
			if row then row.searchAlways, row.sub.host.searchAlways = shown or nil, shown or nil end
			return shown
		end
	end

	-- Marks ---------------------------------------------------------------------------------------
	local PlatesOff = function() return not DB().handlePlates end
	local marks = Row("marks", L["Marks"], { value = function()
		return PlatesOff() and L["Nameplates page off"] or NameOf(LOOKS, DB().questMarkLook)
	end, switch = { key = "questMobsMark", tip = L["Marks the mobs and NPCs you still need for a quest."] } })
	local SMALL = { medal = 46, bang = 40, beacon = 19, icon = 32, diamond = 24, own = 26, none = 24 }
	Tiles(marks, "questMarkLook", LOOKS, function(tile, look)
		local holder = CreateFrame("Frame", nil, tile)
		holder:SetSize(SMALL[look], SMALL[look])
		holder:SetPoint("CENTER", tile, "CENTER", 0, look == "beacon" and -8 or 10)
		local texture = holder:CreateTexture(nil, "OVERLAY")
		texture:SetAllPoints()
		tile.mark = texture
		return function()
			if look == "none" then return end
			ns.DrawQuestMark(texture) -- (drawn afresh: whether it fills may have changed)
			ns.PaintQuestLook(texture, look, look == "own" and "normal" or "enemy", SMALL[look], look == "medal" and "loot" or "kill", 0.62)
		end
	end, function(look) return look ~= "none" or DB().questMarkLook == "none" end)
	-- (Its page off, as on a new install: no mark has a plate to sit on.)
	marks:Line(L["Nameplates page"], { when = PlatesOff, switch = { key = "handlePlates",
		tip = L["Marks over a mob or NPC need Cinematic's Nameplates page on."] } })
	-- (Your own: the two icons, each opening the icon browser.)
	local source, browser = ns.QuestMarkIconSource, nil
	local function Shown(key)
		local icon = DB()[key]
		return source.usable(icon) and icon or "questnormal"
	end
	local function IconButton(key, tip)
		return function(row)
			local button = CreateFrame("Button", nil, row)
			button:SetSize(28, 28)
			button:SetPoint("LEFT", row, "LEFT", AT, 0)
			button:SetFrameLevel(row:GetFrameLevel() + 2)
			ns.CardBox(button, { 0.06, 0.06, 0.07 }, { 0.42, 0.35, 0.13, 1 }, 6)
			local icon = button:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 4, -4)
			icon:SetPoint("BOTTOMRIGHT", -4, 4)
			button:SetScript("OnClick", function(self)
				browser = browser or ns.IconBrowser(canvas, function(picked, chosen)
					DB()[picked] = chosen
					P.Touched()
					kit.Refresh()
				end, source)
				browser:Open(self, key, Shown(key))
			end)
			function button:Refresh()
				local now = Shown(key)
				if source.usable(now) and source.atlas(now) then
					icon:SetAtlas(now)
				else
					icon:SetTexture(source.usable(now) and now or ns.QUEST_MOB_TEXTURE)
					icon:SetTexCoord(0, 1, 0, 1)
				end
			end
			button.settingKey, button.searchLabel, button.searchEdges = key, row.label, row.edges
			button.Wanted = function() return true end
			kit.RecordKey(content, key)
			kit.AddControl(button)
			kit.Tooltip(button, tip)
			P.controls[key] = button
			return button
		end
	end
	marks:Line(L["Friendly"], { at = true, when = Own("questMarkLook", "own"),
		button = IconButton("questMarkStyle", L["The quest mark on friendly NPCs; click to pick another."]) })
	marks:Line(L["Enemy"], { at = true, when = Own("questMarkLook", "own"),
		button = IconButton("questMarkStyleEnemy", L["The quest mark on enemies; click to pick another."]) })
	marks:Line(L["Fills as you progress"], { when = Own("questMarkLook", "medal"), switch = { key = "questMarkFills",
		tip = L["The medal's rim fills as you kill or collect what you need."] } })
	marks:Line(L["Burst when it's done"], { switch = { key = "questMarkBurst",
		tip = L["A burst of light as you finish an objective."] } })
	marks:Line(L["Size"], { when = function() return DB().questMarkLook ~= "none" end,
		slider = { key = "questMarkSize", min = 60, max = 200, step = 5, scale = 100, tip = L["How big the marks are."] } })
	marks:Line(L["Also show"], { at = true, button = Ticks({
		{ "questMobsPlate", L["Nameplate"], L["Keeps their nameplates up."] },
		{ "questMobsName", L["Name"], L["Keeps their names up."] },
		{ "targetQuestIcon", L["Target frame"], L["Marks your target's frame too."] } }) })

	-- Quest objects -------------------------------------------------------------------------------
	local objects = Row("objects", L["Quest objects"], { when = Kept("objects", "questObjectGlow"), value = function() return NameOf(OBJECTS, DB().questObjectLook) end,
		switch = { key = "questObjectGlow", tip = L["Lights the quest object in front of you."] } })
	Tiles(objects, "questObjectLook", OBJECTS, function(tile, look)
		local light = ns.NewQuestLight(tile)
		light:SetPoint("CENTER", tile, "CENTER", 0, look == "ring" and 6 or -12)
		light:SetScale(0.58)
		light.Set(look)
		tile.light = light
		return function() light.Draw(1.4) end
	end)

	-- Quest Sense ---------------------------------------------------------------------------------
	if not ns.questSenseParked then -- (hidden for now, Core.lua)
		local sense = Row("sense", L["Quest Sense"], { value = function() return KeyWords(), not GetBindingKey("CINEMATIC_QUESTSENSE") end,
			switch = { key = "questSense", tip = L["A key that lights up nearby quest mobs for a few seconds, and a quest object close in front of you."] } })
		sense:Line(L["Key"], { at = true, button = function(row)
			local button = kit.CreateKeybindButton(row, "CINEMATIC_QUESTSENSE", 1)
			button:SetPoint("LEFT", row, "LEFT", AT, 0)
			button:SetFrameLevel(row:GetFrameLevel() + 2)
			button.Wanted = function() return true end
			P.senseKey = button
			kit.RefreshKeybinds() -- (its words: blank till then)
			return button
		end })
		sense:Line(L["Lasts"], { slider = { key = "questSenseTime", min = 3, max = 15, step = 1, fmt = Sec, scale = 1,
			tip = L["How long it stays lit. Press the key again to end it."] } })
		sense:Line(L["Dims the world"], { slider = { key = "questSenseDim", min = 0, max = 60, step = 5, scale = 100,
			fmt = function(value) return value > 0 and ("%d%%"):format(value) or L["Off"] end,
			tip = L["How dark the world gets while it's lit."] } })
		sense:Line(L["Marks show only then"], { switch = { key = "questSenseOnly",
			tip = L["Hides the marks until you press the key."] } })
		-- (A key picked here or in the game's own list: its words.)
		local keys = CreateFrame("Frame", nil, content)
		keys:SetScript("OnShow", function(self) self:RegisterEvent("UPDATE_BINDINGS") end)
		keys:SetScript("OnHide", function(self)
			self:UnregisterEvent("UPDATE_BINDINGS")
			kit.StopListening()
		end)
		keys:SetScript("OnEvent", function()
			kit.RefreshKeybinds()
			P.Layout()
		end)
	end

	-- Quest item button ---------------------------------------------------------------------------
	local item = Row("item", L["Quest item button"], { when = Kept("item", "questItemButton"), value = function() return Px(DB().questItemSize) end,
		switch = { key = "questItemButton", tip = L["A big button for the nearest tracked quest's usable item."] } })
	local function Glowing() return DB().questItemGlow ~= "none" end
	item:Line(L["Size"], { slider = { key = "questItemSize", min = 32, max = 80, step = 2, fmt = Px, scale = 1,
		tip = L["The button's width and height."] } })
	item:Line(L["Shape"], { picks = { key = "questItemShape", choices = { { "square", L["Square"] }, { "round", L["Round"] } } } })
	item:Line(L["Glow when ready"], { picks = { key = "questItemGlow", choices = { { "none", L["None"] },
		{ "soft", L["Soft"], L["A soft halo round it."] }, { "edge", L["Edge"], L["A ring of color round it."] } } } })
	local itemMore = item:Line(L["More"], { opens = true }).sub
	itemMore:Line(L["Glow color"], { when = Glowing, picks = { key = "questItemGlowColor",
		choices = { { "gold", L["Gold"] }, { "custom", L["Your own"] } } } })
	itemMore:Line(L["Your color"], { when = function() return Glowing() and DB().questItemGlowColor == "custom" end, colors = {
		{ keys = { "questItemGlowR", "questItemGlowG", "questItemGlowB" }, tip = L["Pick the glow's color."] } } })
	itemMore:Line(L["Cooldown"], { picks = { key = "questItemCooldown", choices = {
		{ "sweep", L["Sweep"], L["The game's own sweep."] },
		{ "fill", L["Fill"], L["A dark fill over the icon, going down as the cooldown runs out."] } } } })
	itemMore:Line(L["Seconds left"], { switch = { key = "questItemNumbers",
		tip = L["The seconds left in the middle of the button while it cools down."] } })
	itemMore:Line(L["Its key in the corner"], { switch = { key = "questItemKey",
		tip = L["Shows the key you've bound to it in its top corner."] } })
	itemMore:Line(L["Zoom the icon in"], { switch = { key = "questItemZoom",
		tip = L["Icons have their own dark border. Zooming in a little cuts it off."] } })
	itemMore:Line(L["Hide if another addon shows one"], { switch = { key = "questItemFade",
		tip = L["Hides this button when another addon shows one for the same item."] } })
	local Custom = Own("questItemFrame", "custom")
	itemMore:Line(L["Frame"], { at = true, button = Drop("questItemFrame", Frames, L["The frame around the button: the game's or one of ours."]) })
	itemMore:Line(L["Thickness"], { when = Custom, slider = { key = "questItemFrameSize", min = 1, max = 10, step = 1, fmt = Px,
		scale = 1, tip = L["How thick the border is, in pixels."] } })
	itemMore:Line(L["Frame color"], { when = Custom, colors = {
		{ keys = { "questItemFrameR", "questItemFrameG", "questItemFrameB" }, tip = L["The border's color."] } } })
	itemMore:Line(L["Font"], { at = true, button = Drop("questItemFont", Fonts("questItemFont"), L["The font for its numbers."]) })
	itemMore:Line(L["Outline"], { picks = { key = "questItemOutline", tip = L["A black border around its numbers."],
		choices = Outlines("questItemOutline") } })
	itemMore:Line(L["Outline color"], { when = function()
		local value = DB().questItemOutline
		if value == -1 then value = ns.GeneralStyleValue("questItemOutline") end
		return (tonumber(value) or 0) > 0
	end, colors = { { keys = { "questItemOutlineR", "questItemOutlineG", "questItemOutlineB" }, tip = L["Pick the outline's color."] } } })
	itemMore:Line(L["Shadow"], { picks = { key = "questItemShadow", choices = Shadows("questItemShadow") } })
	itemMore:Line(L["Text color"], { picks = { key = "questItemTextColor", tip = L["Its numbers in a color of your own."],
		choices = { { "game", L["The game's"] }, { "custom", L["Your own"] } } } })
	itemMore:Line(L["Your text color"], { when = Own("questItemTextColor", "custom"), colors = {
		{ keys = { "questItemTextR", "questItemTextG", "questItemTextB" }, tip = L["Its numbers in a color of your own."] } } })

	-- Dialogue ------------------------------------------------------------------------------------
	local TALKS = { { "parchment", L["Parchment"], L["Like the quest window's page."] },
		{ "bubble", L["Chat bubble"], L["The game's own chat bubble."] }, { "dark", L["Dark"] },
		{ "none", L["None"], L["Just the words, with no bubble. An outline makes them easier to read."] } }
	local talk = Row("dialogue", L["Dialogue"], { when = Kept("dialogue", "questTalk"), value = function() return NameOf(TALKS, DB().questTalkStyle) end,
		switch = { key = "questTalk", tip = L["NPC dialogue shows in a speech bubble and reply list instead of the game's windows."] } })
	local Head, Opposite = Own("questTalkPlace", "head"), Own("questTalkPlace", "opposite")
	talk:Line(L["Look"], { picks = { key = "questTalkStyle", choices = TALKS } })
	talk:Line(L["Place"], { picks = { key = "questTalkPlace", choices = { { "fixed", L["Default"] },
		{ "head", L["Over the head"] }, { "opposite", L["Opposite"], L["On the side of the screen across from the NPC you clicked."] } } } })
	talk:Line(L["Portrait"], { switch = { key = "questTalkPortrait",
		tip = L["Shows the NPC's round portrait on the bubble's top left corner."] } })
	talk:Line(L["Size"], { slider = { key = "questTalkScale", min = 70, max = 150, step = 5, scale = 100,
		tip = L["The size of the bubble and the reply list. Their text grows with them."] } })
	local talkMore = talk:Line(L["More"], { opens = true }).sub
	talkMore:Line(L["Space above the bubble"], { when = Head, slider = { key = "questTalkTopGap", min = 0, max = 30, step = 1, scale = 100,
		tip = L["How far the bubble stays from the top of the screen."] } })
	talkMore:Line(L["Hold the camera still"], { when = Head, switch = { key = "questTalkStill",
		tip = L["Stops the camera drifting while you talk."] } })
	talkMore:Line(L["As the camera moves"], { when = Head, picks = { key = "questTalkCamMove",
		tip = L["What the bubble and card do while the camera moves."], choices = { { "follow", L["Follow"] },
			{ "fade", L["Fade out"] }, { "dim", L["Dim"] }, { "wait", L["Wait to the side"] } } } })
	local SHOP = { key = "questTalkShopFollow", tip = L["The shop window opens where the talk was."] }
	talkMore:Line(L["Shop window goes there too"], { when = Opposite, switch = SHOP })
	talkMore:Line(L["Opacity"], { when = function() return DB().questTalkStyle ~= "none" end,
		slider = { key = "questTalkAlpha", min = 20, max = 100, step = 5, scale = 100, tip = L["How see-through the panels are."] } })
	talkMore:Line(L["Height"], { slider = { key = "questTalkLines", min = 3, max = 15, step = 1, scale = 1,
		fmt = function(value) return L["%d lines"]:format(value) end, tip = L["How many lines of words the bubble holds."] } })
	talkMore:Line(L["Quest card"], { picks = { key = "questTalkCardSide", tip = L["Where the quest card goes next to the bubble."],
		choices = { { "below", L["Below"] }, { "side", L["Side"] }, { "left", L["Left"] }, { "right", L["Right"] },
			{ "separate", L["Separate"] } } } })
	talkMore:Line(L["List height"], { when = Own("questTalkCardSide", "separate"), slider = { key = "questTalkListY", min = 20,
		max = 80, step = 1, scale = 100, tip = L["How far up the screen the list of replies starts."],
		changed = function() DB().questTalkSpot = nil end } }) -- (the slider decides again, not where it was dragged to)
	talkMore:Line(L["Card on the bubble's background"], { switch = { key = "questTalkCardSame",
		tip = L["Gives the quest card and reply list the bubble's look."] } })
	talkMore:Line(L["Number keys and Space"], { switch = { key = "questTalkKeys",
		tip = L["Number keys pick a reply and Space moves on, outside fights."] } })
	talkMore:Line(L["\"Show the game's window\" link"], { switch = { key = "questTalkGameButton",
		tip = L["Adds a link on the quest card that brings back the game's quest window."] } })
	talkMore:Line(L["Game's window with a controller"], { switch = { key = "questTalkPadGame",
		tip = L["Uses the game's own dialogue windows in gamepad mode."] } })
	talkMore:Line(L["Hide if another addon does this"], { switch = { key = "questTalkFade",
		tip = L["Hides Cinematic's dialogue when another dialogue addon is running."] } })
	talkMore:Line(L["Font"], { at = true, button = Drop("questTalkFont", Fonts("questTalkFont"), L["The font for the words."]) })
	talkMore:Line(L["Text size"], { slider = { key = "questTalkTextSize", min = 70, max = 150, step = 5, scale = 100,
		tip = L["How big the words are, next to their usual size."] } })
	talkMore:Line(L["Numbers opacity"], { slider = { key = "questTalkNumberAlpha", min = 10, max = 100, step = 5, scale = 100,
		tip = L["How faded the page count (2 / 3) and the numbers by the replies and buttons are."] } })
	talkMore:Line(L["Outline"], { picks = { key = "questTalkOutline",
		tip = L["A black border around the letters, for light text with no panel behind it."], choices = Outlines("questTalkOutline") } })
	talkMore:Line(L["Shadow"], { picks = { key = "questTalkShadow", choices = Shadows("questTalkShadow") } })
	talkMore:Line(L["Text color"], { picks = { key = "questTalkTextColor",
		tip = L["The bubble's text in a color of your own. The quest card keeps its own color."],
		choices = { { "game", L["The game's"] }, { "custom", L["Your own"] } } } })
	talkMore:Line(L["Your text color"], { when = Own("questTalkTextColor", "custom"), colors = {
		{ keys = { "questTalkTextR", "questTalkTextG", "questTalkTextB" },
			tip = L["The bubble's text in a color of your own. The quest card keeps its own color."] } } })

	-- More ----------------------------------------------------------------------------------------
	local more = P.More()
	-- (With Dialogue off, the game's own windows can still go across from who you clicked.)
	local function NoTalk() return not DB().questTalk end
	more:Line(L["Quest window"], { when = NoTalk, picks = {
		get = function() return DB().questTalkPlace == "opposite" and "opposite" or "fixed" end,
		set = function(value) DB().questTalkPlace = value end,
		choices = { { "fixed", L["Default"] }, { "opposite", L["Opposite"],
			L["On the side of the screen across from the NPC you clicked."] } } } })
	more:Line(L["Shop window goes there too"], { when = function() return NoTalk() and Opposite() end, switch = {
		get = function() return DB().questTalkShopFollow end, set = function(on) DB().questTalkShopFollow = on end, tip = SHOP.tip } })
	if ns.AddOnWillLoad("Questie") and ns.AddonSupportOn("Questie") then
		more:Line(L["Questie's icons"], { picks = { key = "questieIcons",
			tip = L["Which quest icon shows when both Cinematic and Questie mark the same unit."],
			choices = { { "ours", L["Cinematic's"] }, { "questie", L["Questie's"] }, { "both", L["Both"] } } } })
	end
	-- (Only where the game has object icons.)
	if GetCVar("SoftTargetIconGameObject") ~= nil then
		more:Line(L["Hide the game's icon on objects"], { switch = { key = "hideObjectIcons",
			tip = L["Hides the game's icon on the object your interact key would use."] } })
	end
	if C_TalkingHead then
		more:Line(L["Hide repeated talking heads"], { switch = { key = "talkingHeadRepeats",
			tip = L["Closes talking heads you've already seen."] } })
	end
	-- (Its own icon by a plate, for who wants no marks: with them on it's the same one.)
	more:Line(L["Quest icon by their nameplates or names"], { when = function()
		return DB().questMobsMark and DB().questMarkLook == "none"
	end, switch = { key = "plateAlwaysPartQuestIcon", tip = L["Shows a gold ! beside the nameplates of quest mobs and NPCs."] } })

	-- (After each change, here or anywhere: the picture and the tiles as the settings say now.)
	function spec.paint(on)
		S.Words(on)
		for _, tile in ipairs(tiles) do
			if tile:IsVisible() then tile.Draw() end
			tile:Refresh()
		end
		local id = OpenRow()
		alive:SetShown(on and (id == "objects" and DB().questObjectGlow or id == "sense" and DB().questSense) and true or false)
	end
	P.rows, P.tiles, P.story, P.alive, P.hit = rows, tiles, S, alive, hit -- (the tests')
	P.Done("Quest Vision")
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Quest Vision")
end
end) -- (ns.Module "visions")

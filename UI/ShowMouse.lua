-- The mouse's three pages (Tools/show-one-page-plan.md): Mouseover (the Hover Groups), Tooltips and Cursor. As UI/ShowPages.lua's.
-- Mouseover: a line a group, the picture the whole screen: pointing at a frame there, or at a group's line, brings up what
-- comes with it (its groups' own rows, ns.HoverGroupRowKey, read as the game code reads them).
-- Cost: made as each page opens; what a line opens at its first opening. Pointing at another frame of the picture: one walk
-- over the groups' members (about 60) and an alpha a frame that changed, no garbage. Nothing runs while the pages are shut.
local _, ns = ...
local L, S = ns.L, ns.ShowRow
local Make, Kit, Scenes, Fields = ns.ShowPageTables, ns.ShowPageKit, ns.ShowScenes, ns.ShowFields
if not (Make and Scenes) then return end

local CTRL_X, INNER = Fields.CTRL_X, Fields.INNER
local function DB() return ns.GetDB() end
local function Bump() if ns.BumpSettings then ns.BumpSettings() end end

-- Keys: a line's two buttons for a binding, the same as the Keybinds page's. ------------------------------------------
-- how: { action, or get = fn(create) giving it, after = fn }.
local function KeyButtons(P, parent, how)
	local buttons = {}
	for slot = 1, 2 do
		local button = P.kit.CreateKeybindButton(P.content, how.action or "", slot)
		button:SetSize(112, 22)
		button:SetParent(parent)
		button:SetFrameLevel(parent:GetFrameLevel() + 2)
		button.getAction, button.afterBind = how.get, how.after
		button.searchSkip = true
		buttons[slot] = button
	end
	return buttons
end
-- The page listens for a key only while it's open.
local function WatchKeys(P)
	local canvas, kit = P.canvas, P.kit
	canvas:HookScript("OnShow", kit.RefreshKeybinds)
	canvas:HookScript("OnHide", kit.StopListening)
	-- (The game says so more than once for one key set: one layout a frame.)
	local later
	canvas:RegisterEvent("UPDATE_BINDINGS")
	canvas:SetScript("OnEvent", function()
		if later or not canvas:IsVisible() then return end
		later = true
		C_Timer.After(0, function()
			later = nil
			if not canvas:IsVisible() then return end
			kit.RefreshKeybinds()
			P.Layout()
		end)
	end)
end
-- { kind = "keys", label, tip, action or get, after }
function Fields.keys(body, field, wanted)
	local line = body:Line(field.label, field.tip)
	line.keys = KeyButtons(body.P, line, field)
	line.keys[1]:SetPoint("TOPLEFT", CTRL_X, -5)
	line.keys[2]:SetPoint("LEFT", line.keys[1], "RIGHT", 8, 0)
	line.text.searchSkip = nil
	body:Add(line, wanted)
	return line
end

-- Tooltips ------------------------------------------------------------------------------------------------------
local PARTS = {
	Border = { L["Background and border"], L["The box around the tooltip."] },
	Health = { L["Health bar"], L["The health bar under the tooltips of players, NPCs and mobs."] },
	Guild = { L["Guild and title (<...>)"], L["A player's <Guild> line, or an NPC's <Innkeeper>-style title."] },
	LevelPlayer = { L["Level (friendly players)"], L["The level line of players you can't attack."] },
	Level = { L["Level (friendly NPCs)"], L["The level line of NPCs you can't attack."] },
	LevelEnemy = { L["Level (enemies)"], L["The level line of players and NPCs you can attack."] },
	Spec = { L["Spec and class"], L["A player's spec and class line (\"Fury Warrior\")."] },
	Location = { L["Location"], L["The zone under a party member's class when they're out of sight (\"Stormwind City\")."] },
	Type = { L["Creature type"], L["The kind of creature: Elemental, Beast, Humanoid and so on."] },
	Corpse = { L["Corpse"], L["The Corpse line on a dead player, NPC or mob."] },
	Faction = { L["Faction and PvP (yours)"], L["The Horde or Alliance and PvP lines of your own faction."] },
	FactionEnemy = { L["Faction and PvP (enemies)"], L["The Horde or Alliance and PvP lines of the other faction."] },
	Rep = { L["Reputation faction"], L["The faction an NPC belongs to, whose reputation you earn (\"Hara'ti\")."] },
	Threat = { L["Threat"], L["How much of the mob's threat you have (\"100% Threat\")."] },
	Quest = { L["Quest lines"], L["The names of your quests the unit is for, and their objectives (\"5/7 Thistle Boar slain\")."] },
	ObjQuest = { L["Quest lines on objects"], L["The same on things in the world you use or pick up for a quest (\"0/1 Palehill Runestone\")."] },
	Hint = { L["Right-click hints"], L["The right-click hint lines on frames and items."] },
}
ns.OnLanguage(function() for _, words in pairs(PARTS) do words[1], words[2] = L[words[1]], L[words[2]] end end)
local function PartKey(part, when) return "tooltipShow" .. part .. when end
local function After() return tonumber(DB().tooltipFullAfter) or 0 end
local function AfterWords() return L["After %d sec"]:format(math.max(1, After())) end
-- The After chips: as chips, their name the seconds'.
function Fields.after(body, field, wanted)
	local line = body:Chips(AfterWords(), field.items, { wanted = wanted })
	body:Add(CreateFrame("Frame", nil, body.frame), wanted, function() return 0.1 end, function() line.text:SetText(AfterWords()) end)
end
local function StillKey() return DB().tooltipStillMode == "show" and "tooltipShowStill" or "tooltipHideStill" end
local function StillOn() return DB().tooltipStillMode ~= "off" and (tonumber(DB()[StillKey()]) or 0) > 0 end
local function Never()
	local entries = {}
	for entry in (DB().tooltipNeverShow or ""):gmatch("[^,]+") do
		entry = entry:match("^%s*(.-)%s*$")
		if entry ~= "" then entries[#entries + 1] = entry end
	end
	return entries
end
local function SaveNever(entries)
	DB().tooltipNeverShow = table.concat(entries, ", ")
	Bump()
end

Make["Tooltips"] = function()
	local function Chips(when)
		local list = {}
		for _, part in ipairs(ns.TOOLTIP_PARTS) do
			list[#list + 1] = { PartKey(part, when), PARTS[part][1], PARTS[part][2] }
		end
		return Kit.Flags(list)
	end
	local parts = { id = "parts", quiet = true, label = L["Parts"], shows = { "tooltipFullAfter" },
		tip = L["Pick which parts of the tooltip show and when."],
		reads = function() return After() > 0 end,
		writes = function(_, on)
			local start = tonumber(ns.DEFAULTS.tooltipFullAfter) or 0
			DB().tooltipFullAfter = on and (start > 0 and start or 2) or 0
		end,
		says = function()
			local n = 0
			for _, part in ipairs(ns.TOOLTIP_PARTS) do if DB()[PartKey(part, "First")] then n = n + 1 end end
			return ("%d / %d"):format(n, #ns.TOOLTIP_PARTS) .. S.DOT .. Kit.Seconds(After())
		end,
		fields = {
			{ kind = "chips", label = L["On first hover"], items = Chips("First") },
			Kit.Slider("tooltipFullAfter", L["After hovering for"], 1, 10, 1, Kit.Seconds,
				{ tip = L["How long you hover before the After column's parts show."] }),
			{ kind = "after", items = Chips("Later") },
			Kit.Switch("tooltipNoWaitQuest", L["No wait for quest objective mobs"],
				L["These tooltips show the After column's parts right away."]),
		} }
	local still = { id = "still", quiet = true, label = L["Mouse still"], shows = { "tooltipStillMode" },
		tip = L["Hides tooltips once the mouse is still, or shows them only once it's still."],
		reads = StillOn,
		writes = function(_, on)
			local db = DB()
			if not on then db.tooltipStillMode = "off" return end
			if db.tooltipStillMode == "off" then db.tooltipStillMode = "hide" end
			local key = StillKey()
			if (tonumber(db[key]) or 0) <= 0 then db[key] = ns.DEFAULTS[key] end
		end,
		says = function()
			return (DB().tooltipStillMode == "show" and L["Show"] or L["Hide"]) .. S.DOT .. Kit.Seconds(DB()[StillKey()] or 0)
		end,
		fields = {
			{ kind = "picks", key = "tooltipStillMode", label = L["Mouse still"], choices = { { "hide", L["Hide"], L["Hide when the mouse is still"] },
				{ "show", L["Show"], L["Hide until the mouse is still"] } } },
			{ kind = "slider", key = "tooltipHideStill", label = L["After"], min = 1, max = 30, step = 1, fmt = Kit.Seconds,
				records = { "tooltipShowStill" },
				get = function() return math.max(1, tonumber(DB()[StillKey()]) or 0) end,
				set = function(value) DB()[StillKey()] = value end },
		} }
	local filtered = { id = "filtered", quiet = true, plain = true, label = L["Filtered tooltips"],
		says = function()
			local n = #Never()
			return n > 0 and tostring(n) or L["None"]
		end,
		fields = { { kind = "list", key = "tooltipNeverShow", label = L["Never show"],
			items = function()
				local list = {}
				for i, entry in ipairs(Never()) do
					list[i] = { text = entry, remove = function()
						local entries = Never()
						table.remove(entries, i)
						SaveNever(entries)
					end }
				end
				return list
			end,
			typed = { tip = L["Type a tooltip's top line as the game shows it."], add = function(text)
				text = text:gsub(",", ""):match("^%s*(.-)%s*$")
				if text == "" then return end
				local entries = Never()
				for _, each in ipairs(entries) do if each:lower() == text:lower() then return end end
				entries[#entries + 1] = text
				SaveNever(entries)
			end } } } }
	local page
	page = {
		start = "world",
		rows = { { key = "tooltip:All", label = L["Tooltips"], tip = L["Every tooltip, in the world and on the UI."], alone = true,
			anyFight = true, words = { nocombat = true }, combat = { "combat", "nocombat", "enemy", "friendly" },
			setting = "tooltipAlways", settingId = "tooltipAlways",
			always = { get = function() return DB().tooltipAlways end, set = function(value) DB().tooltipAlways = value end },
			fields = { { kind = "menu", key = "tooltipCursorMode", label = L["Position"], choices = {
				{ value = "corner", text = L["Default position"] }, { value = "cursor", text = L["At the mouse cursor"] },
				{ value = "combat", text = L["At the mouse cursor in combat"] } },
				tip = L["Where tooltips show: their usual corner or by your mouse."] } } } },
		events = { parts, still, filtered },
		extra = function(P, card)
			card:Line(L["Fade in/out"], { slider = { key = "tooltipFadeTime", min = 0, max = 3, step = 0.1, fmt = Kit.Zero(L["Off"], Kit.Tenths),
				tip = L["How long tooltips take to fade in and out."] } })
			card:Line(L["Show or hide tooltips"], { at = true, button = function(row)
				local host = CreateFrame("Frame", nil, row)
				host:SetSize(232, 22)
				host:SetPoint("LEFT", 200, 0)
				host:SetFrameLevel(row:GetFrameLevel() + 1)
				host.Wanted = function() return true end
				local keys = KeyButtons(P, host, { action = "CINEMATIC_TOGGLETOOLTIPS" })
				keys[1]:SetPoint("LEFT")
				keys[2]:SetPoint("LEFT", keys[1], "RIGHT", 8, 0)
				return host
			end })
		end,
		phase = "First",
		-- (Its Parts open: the picture has their two sides in place of the moments.)
		Editing = function()
			local open = page.P.OpenNow and page.P.OpenNow()
			return open ~= nil and open.event == parts and After() > 0
		end,
		Phases = function() return page.Editing() and { { "First", L["On first hover"] }, { "Later", AfterWords() } } or nil end,
		click = function(id) if not page.Editing() then page.P.OpenLine(id) end end,
		IsLit = function(f, hot, id) return not page.Editing() and (hot == f.id or id == f.id) end,
		Up = function(id, f)
			if page.Editing() then return true end
			local facts = page.P.facts
			facts[f.kind] = true
			local up = S.Up(page.P.rowOf[id], facts)
			facts[f.kind] = nil
			return up
		end,
		done = WatchKeys,
	}
	return page
end

-- A tooltip of each kind: a line's part, its words, its color ("bar": the health bar).
local BLUE, GREEN, RED, YELLOW, WHITE = { 0.56, 0.66, 1 }, { 0.31, 0.88, 0.31 }, { 1, 0.23, 0.16 }, { 1, 0.82, 0 }, { 1, 1, 1 }
local TIPS = {
	{ kind = "tipfriendly", w = 150, { nil, "Jaina", BLUE }, { "Guild", "<Kirin Tor>", WHITE }, { "LevelPlayer", "Level 60 Human", WHITE },
		{ "Spec", "Frost Mage", { 0.25, 0.78, 0.92 } }, { "Location", "Stormwind City", WHITE }, { "Faction", "Alliance", WHITE },
		{ "Hint", _G.UNIT_POPUP_RIGHT_CLICK or "<Right click for Frame Settings>", { 0.38, 0.88, 0.38 } }, { "Health", "bar" } },
	{ kind = "tipfriendly", w = 112, { nil, "Farley", GREEN }, { "Guild", "<Innkeeper>", WHITE }, { "Level", "Level 30", WHITE },
		{ "Type", "Humanoid", WHITE }, { "Rep", "Stormwind", WHITE }, { "Health", "bar" } },
	{ kind = "tipenemy", w = 150, { nil, "Gnoll Brute", RED }, { "LevelEnemy", "Level 12 Elite", WHITE }, { "Type", "Humanoid", WHITE },
		{ "Threat", "62% Threat", { 1, 0.54, 0.19 } }, { "Quest", "Riverpaw Gnoll Bounty", YELLOW }, { "Quest", " - Gnoll Armband: 5/8", WHITE },
		{ "Health", "bar" } },
	{ kind = "tipquest", w = 148, { nil, "Palehill Runestone", WHITE }, { "ObjQuest", "Runes of the Hills", YELLOW },
		{ "ObjQuest", " - Palehill Runestone: 0/1", WHITE } },
}
Scenes["Tooltips"] = function(stage, D)
	local P = stage.P
	local page = P.page
	local x = 8
	for _, tip in ipairs(TIPS) do
		local f = stage:Frame("tooltip:All", x, 8, tip.w, 40)
		x = x + tip.w + 10
		f.kind = tip.kind
		local box = CreateFrame("Frame", nil, f.art)
		box:SetAllPoints()
		ns.CardBox(box, { 0.02, 0.02, 0.05, 0.9 }, { 0.8, 0.8, 0.84, 0.9 }, 5)
		local spots = {}
		for i, each in ipairs(tip) do
			-- (Each line a button of its own while Parts is open: on or off where its words are.)
			local spot = CreateFrame("Button", nil, f.art)
			spot:SetSize(tip.w - 10, each[2] == "bar" and 7 or 12.5)
			spot:SetFrameLevel(f:GetFrameLevel() + 4)
			if each[2] == "bar" then
				D.Fill(spot, 1, 1, tip.w - 12, 5, 0.14, 0.62, 0.18)
				D.Fill(spot, 1, 1, tip.w - 12, 2, 1, 1, 1, 0.2, "OVERLAY")
			else
				D.Words(spot, each[2], 1, 1, i == 1 and 10 or 9.5, each[3][1], each[3][2], each[3][3], tip.w - 11, "LEFT")
			end
			spot.part = each[1]
			spot:SetScript("OnClick", function(self)
				if not (self.part and P.On()) then return end
				local key = PartKey(self.part, page.phase)
				DB()[key] = not DB()[key]
				Bump()
				P.Touched()
				P.kit.Refresh()
			end)
			spot:SetScript("OnEnter", function(self)
				if not self.part then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(PARTS[self.part][1], 1, 1, 1)
				GameTooltip:AddLine(PARTS[self.part][2], nil, nil, nil, true)
				GameTooltip:Show()
			end)
			spot:SetScript("OnLeave", GameTooltip_Hide)
			spot.searchSkip = true
			spots[i] = spot
		end
		local pointer = D.File(f.art, "Cursor\\Point", tip.w - 12, 4, 20, 20, "OVERLAY", 3)
		f.Paint = function(facts)
			local db, editing = DB(), page.Editing()
			local which = editing and page.phase or page.demoPhase or "Later" -- (demoPhase: UI/InterfaceDemos.lua's)
			local all = After() <= 0
			local y = 5
			for _, spot in ipairs(spots) do
				local on = all or spot.part == nil or db[PartKey(spot.part, which)]
				spot:SetShown(editing or on and true or false)
				spot:SetAlpha(on and 1 or 0.3)
				spot:EnableMouse(editing)
				if spot:IsShown() then
					spot:ClearAllPoints()
					spot:SetPoint("TOPLEFT", 5, -y)
					y = y + spot:GetHeight()
				end
			end
			f:SetHeight(y + 5)
			box:SetShown(all or db[PartKey("Border", which)] and true or false)
			local mode = db.tooltipCursorMode
			pointer:SetShown(mode == "cursor" or mode == "combat" and facts.combat and true or false)
			pointer:ClearAllPoints()
			pointer:SetPoint("TOPLEFT", f.art, "BOTTOMRIGHT", -12, 4)
		end
	end
end

-- Cursor --------------------------------------------------------------------------------------------------------
-- The ones picked from at once; the rest of the game's in the icon browser behind "...".
local PICKS = { "unableitem", "attack", "buy", "cast", "crosshairs", "gatherherbs", "inspect", "interact", "lootall", "mail", "mine",
	"pickup", "speak" }
local PICK = 26
function Fields.cursors(body, _, wanted)
	local P, cursor = body.P, ns.cursorKit
	local line = body:Line(L["Cursor"], L["The cursor shown in place of yours; click to pick another."])
	line.settingKey, line.searchLabel = "cursorHideIcon", L["Cursor"]
	P.controls.cursorHideIcon = line
	local buttons, browser = {}, nil
	local function Button(i)
		local button = CreateFrame("Button", nil, line)
		button:SetSize(PICK, PICK)
		button:SetFrameLevel(line:GetFrameLevel() + 2)
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetPoint("TOPLEFT", 3, -3)
		button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
		button:SetScript("OnClick", function(self)
			if not P.On() then return end
			if self.path then
				DB().cursorHideIcon = self.path
				P.Touched()
				P.kit.Refresh()
			else
				browser = browser or ns.IconBrowser(P.canvas, function(key, icon)
					DB()[key] = icon
					P.Touched()
					P.kit.Refresh()
				end, cursor.Source())
				browser:Open(self, "cursorHideIcon", cursor.Icon())
			end
		end)
		button.searchSkip = true
		buttons[i] = button
		return button
	end
	local paths = {}
	body:Add(line, wanted, function()
		-- (The one picked, first if it isn't one of these; then these; then the way to the rest.)
		local now = cursor.Icon()
		local n, there = 0, false
		for _, name in ipairs(PICKS) do
			local path = cursor.FOLDER .. name
			if cursor.Usable(path) then
				n = n + 1
				paths[n] = path
				there = there or path:lower() == now:lower()
			end
		end
		if not there then
			table.insert(paths, 1, now)
			n = n + 1
		end
		for i = #paths, n + 1, -1 do paths[i] = nil end
		local x, y = CTRL_X, 4
		for i = 1, n + 1 do
			local button = buttons[i] or Button(i)
			button.path = paths[i]
			local on = paths[i] ~= nil and paths[i]:lower() == now:lower()
			ns.CardBox(button, on and { 0.29, 0.24, 0.07 } or { 0.06, 0.06, 0.07 }, on and { 1, 0.82, 0, 1 } or { 0.27, 0.27, 0.29, 1 }, 6)
			if paths[i] then button.icon:SetTexture(paths[i]) end
			button.icon:SetShown(paths[i] ~= nil)
			if not button.words then button.words = P.Text(button, "GameFontNormalSmall", "...", "CENTER") end
			button.words:SetShown(paths[i] == nil)
			if x + PICK > INNER - 12 then x, y = CTRL_X, y + PICK + 4 end
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", x, -y)
			button:Show()
			x = x + PICK + 4
		end
		for i = n + 2, #buttons do buttons[i]:Hide() end
		return y + PICK + 6
	end)
	return line
end

-- The warning, over everything under the top line till it's accepted (the account's).
local function Gate(P)
	local kit = P.kit
	local gate = CreateFrame("Frame", nil, P.canvas)
	gate:SetPoint("TOPLEFT", P.pictureFrame, "TOPLEFT", -6, 6)
	gate:SetPoint("BOTTOMRIGHT", P.canvas, "BOTTOMRIGHT", 0, 0)
	gate:SetFrameLevel(P.pictureFrame:GetFrameLevel() + 60)
	gate:EnableMouse(true) -- (nothing under it can be clicked meanwhile)
	gate:EnableMouseWheel(true)
	gate:SetScript("OnMouseWheel", function() end)
	gate.layoutCover = true -- (/cine debug sweep: what's under it isn't seen, not an overlap)
	local shade = gate:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(0.06, 0.05, 0.05, 0.98)
	local skull = gate:CreateTexture(nil, "ARTWORK") -- (the raid marker's: on every client)
	skull:SetSize(40, 40)
	skull:SetPoint("TOPLEFT", 16, -14)
	skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
	local title = kit.Label(gate, "GameFontNormalHuge", L["Experimental"])
	title:SetPoint("LEFT", skull, "RIGHT", 10, 0)
	title:SetTextColor(1, 0.25, 0.2)
	local function Words(text, under, gap)
		local words = kit.Label(gate, "GameFontHighlight", text)
		words:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -gap)
		words:SetWidth(520)
		words:SetJustifyH("LEFT")
		return words
	end
	local warning = Words(L["Cursor Hide changes how the game draws your cursor: " ..
		"it swaps in one of the game's own cursor pictures, and to hide it completely it turns the game's " ..
		"hardware cursor off for a while. It's experimental: the cursor may vanish where you need it, look " ..
		"wrong in places, or feel a little behind. While the cursor's hidden and the game isn't the window " ..
		"you're using, a black square can show over the game where the cursor is."], skull, 12)
	local reset = Words(L["If your cursor ever gets stuck, type " ..
		"|cffffd100/cine reset cursor|r to put just your cursor back to normal, or |cffffd100/cine reset|r to put " ..
		"your profile back too. Either turns Cursor Hide off until you accept this again."], warning, 10)
	-- Accept: only after the mouse has stayed on it HOLD seconds, counting down on it (off it, the count starts over).
	local HOLD = 5
	local accept = ns.PanelButton(gate)
	accept:SetSize(260, 26)
	accept:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -16)
	local since, ready
	local function Say()
		if ready then return accept:SetText(L["I understand, let me use it"]) end
		local left = since and math.max(0, HOLD - (GetTime() - since)) or HOLD
		accept:SetText(L["Keep the mouse here: %d"]:format(math.ceil(left)))
	end
	accept:HookScript("OnEnter", function() since = since or GetTime() end) -- (hooked: the skin's hover look stays)
	accept:HookScript("OnLeave", function()
		if not ready then since = nil Say() end
	end)
	ns.SetOnUpdate(accept, function()
		if ready or not since then return end
		if GetTime() - since >= HOLD then ready = true end
		Say()
	end)
	accept:SetScript("OnClick", function()
		if not ready then return end
		CinematicDB.cursorHideAccepted = true
		gate:Hide()
		ns.ApplyCursorHide()
		P.kit.Refresh()
	end)
	local function Shown()
		local shown = not ns.CursorHideAccepted()
		if shown and not gate:IsShown() then ready, since = false, nil end -- (a fresh hold each time it's back)
		gate:SetShown(shown)
		Say()
	end
	Shown()
	P.canvas:HookScript("OnShow", Shown)
	P.gate = gate
end

do
	Make["Cursor Hide"] = function()
		local cursor = ns.cursorKit
		return {
			start = "camera", moments = { "camera" },
			rows = { { key = "cursor:hide", label = L["Cursor Hide"], alone = true, anyFight = true, words = { nocombat = true },
				tip = L["In CineMode, the cursor shrinks or hides until you move the mouse."],
				combat = { "combat", "nocombat", "enemy", "friendly" }, setting = "cursorHideAlways", settingId = "cursorHideAlways",
				always = { get = function() return DB().cursorHideAlways end, set = function(value) DB().cursorHideAlways = value end },
				apply = cursor.RowChanged,
				fields = {
					Kit.Slider("cursorHideDelay", L["Gone after the mouse is still for"], cursor.MIN, cursor.MAX, 0.5, Kit.Tenths),
					{ kind = "keys", keep = true, action = "CINEMATIC_HIDECURSOR", label = L["Hide Cursor till moves"],
						tip = L["Hides the cursor right away until you move the mouse."] },
				} } },
			events = { { id = "swap", quiet = true, flag = "cursorReplaceIcon", settingId = "cursorReplaceIcon", label = L["Replace cursor icon"],
				tip = L["Your cursor is always the one picked here, until it hides."],
				apply = ns.ApplyCursorHide, -- (the driver on or off at once: it works out of CineMode too)
				fields = { { kind = "cursors", records = { "cursorHideIcon" } },
					Kit.Switch("cursorReplaceGameCursors", L["Game's cursor over things"],
						L["Mailboxes, NPCs and enemies keep the game's own cursor; it can flash as you move."]) } } },
			done = function(P)
				WatchKeys(P)
				Gate(P)
			end,
		}
	end
	Scenes["Cursor Hide"] = function(stage, D)
		local art
		local f = stage:Frame("cursor:hide", 290, 62, 32, 32, function(on) art = D.File(on, "Cursor\\Point", 0, 0, 32, 32) end)
		if not f then return end
		f.Paint = function(_, up)
			art:SetTexture(DB().cursorReplaceIcon and ns.cursorKit.Icon() or "Interface\\Cursor\\Point")
			f.gone = up
			art:SetAlpha(up and 0.12 or 1)
		end
		stage.P.page.faint = 1 -- (where the line doesn't work the cursor is there: the other way round)
	end
end

-- Mouseover -----------------------------------------------------------------------------------------------------
-- The frames a group can have: the rows (the supported addons' too), what you added, and at a search any other named
-- frame on the screen (picking one of those fades it too).
local byKey, catalog
local function Add(key, label, tag)
	if byKey[key] then return end
	local item = { key = key, label = label, tag = tag, find = label:lower() }
	catalog[#catalog + 1], byKey[key] = item, item
end
local function Catalog()
	if not catalog then
		byKey, catalog = {}, {}
		for _, item in ipairs(ns.HOVER_ROWS) do
			if ns.OptionAvailable(item) then Add(item.key, item.hoverLabel or item.label, item.key:find("^addon:") and L["addon"] or nil) end
		end
	end
	for name in pairs(DB().extraFrames or {}) do Add("extra:" .. name, name, L["custom"]) end
	return catalog
end
local function Scan()
	Catalog()
	local faded = {}
	for _, entry in ipairs(ns.managed) do
		if entry.name then faded[entry.name] = true end
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		local name = ns.Reachable(frame) and frame:GetName()
		if name and not (issecretvalue and issecretvalue(name)) and frame:IsShown() and not faded[name] and not name:find("^Cinematic") then Add("frame:" .. name, name, L["not faded yet"]) end
	end
end
-- A member's name; nil for a frame this client hasn't (it stays in the group, unlisted).
local function Name(key)
	return byKey[key] and byKey[key].label or key:match("^extra:(.+)$")
end
local function Groups() return ns.GetHoverGroups() end
-- (The first change makes the defaults the player's own copy.)
local function Writable()
	local db = DB()
	if not db.hoverGroups then db.hoverGroups = ns.CopyHoverGroups() end
	return db.hoverGroups
end
local function In(group, key)
	for _, member in ipairs(group.members or {}) do
		if member == key then return true end
	end
	return false
end
local function Others(key, index)
	local names = {}
	for i, group in ipairs(Groups()) do
		if i ~= index and In(group, key) then names[#names + 1] = group.name end
	end
	return table.concat(names, ", ")
end
-- Whether an action bar is in it: its hover reach works only on those.
local function HasBar(group)
	for _, entry in ipairs(ns.managed) do
		if (entry.group == "bars" or entry.group == "sidebars") and In(group, entry.row or ns.HoverRowFor(entry)) then return true end
	end
	return false
end

-- The unit frames' parts, for the group to bring or leave out (only what's left out is kept).
local UNITS = { player = { "Player", "UNIT_PARTS_PLAYER" }, petframe = { "Pet", "UNIT_PARTS_PET" }, target = { "Target", "UNIT_PARTS_TARGET" },
	tot = { "ToT", "UNIT_PARTS_TOT" }, focus = { "Focus", "UNIT_PARTS_TARGET" } }
local partsOf = {}
local function PartsOf(key)
	local info = UNITS[key]
	if not (info and ns.HasUnitFrameParts and ns.HasUnitFrameParts()) then return nil end
	if not partsOf[key] then
		local list = {}
		for _, part in ipairs(ns.UnitPartLabels()) do
			local only = ns.UNIT_PART_ONLY[part[1]]
			if ns[info[2]][part[1]] ~= nil and (not only or only[info[1]] == true) then list[#list + 1] = part end
		end
		partsOf[key] = list
	end
	return partsOf[key]
end
local function PartOff(group, key, part)
	local off = group.parts and group.parts[key]
	return off and off[part] or false
end
local function SetPartOff(group, key, part, value)
	local parts = group.parts or {}
	local off = parts[key] or {}
	off[part] = value or nil
	parts[key] = next(off) and off or nil
	group.parts = next(parts) and parts or nil
end

local FOUND = 8
Make["Mouseover groups"] = function()
	local page = { start = "world", rows = {}, anyFrame = true, faint = 0.42, done = WatchKeys }
	page.build = function(P)
		local kit, canvas, content = P.kit, P.canvas, P.content
		Catalog()
		kit.RecordKey(content, "hoverGroups")
		local card = P.Card()
		local slots, recorded = {}, {}
		local finding, text -- (the group whose search is open, and what's typed)
		local triggers = {}
		for _, trigger in ipairs(ns.HOVER_TRIGGERS) do
			if not trigger.gamepad or C_GamePad and not ns.isRetail then triggers[#triggers + 1] = trigger end
		end
		local picker
		local function Pick(owner, index)
			picker = picker or ns.IconBrowser(canvas, function(i, file)
				local group = Writable()[i]
				if group then group.icon = file end
				P.Touched()
			end)
			picker:Open(owner, index, ns.HoverGroupIcon(Groups()[index]))
		end
		local function Bound(group)
			local action = ns.HoverKeyAction(group)
			local key = action and GetBindingKey(action)
			return key and (GetBindingText and GetBindingText(key) or key) or nil
		end
		-- Adding a frame. One on the screen that isn't faded yet goes on the Advanced Frames list first, as /cine add does.
		local function AddMember(index, item)
			local key = item.key
			local name = key:match("^frame:(.+)$")
			if name then
				-- (One holding a row's frames can't be faded on its own: the row that fades them goes in, and the chat says so.)
				local row = ns.HeldMemberRow(name)
				if row and byKey[row] then
					ns.Print(L["%s holds frames that fade with the %s row: that row is in the group now."]:format(name, byKey[row].label))
					key = row
				else
					ns.AddUnderMouse(name)
					if not (DB().extraFrames or {})[name] then return end
					key = "extra:" .. name
					Add(key, name, L["custom"])
				end
			end
			local group = Writable()[index]
			if not In(group, key) then group.members[#group.members + 1] = key end
			Bump()
		end

		local function Body(line, index)
			local row = line.hoverRow
			local function Group() return Groups()[index] or Groups()[1] end
			local function Set(field, value)
				Writable()[index][field] = value
				Bump()
			end
			return function(body)
				-- Its frames: the x takes one out; one with parts opens them under it.
				local chips = {} -- (member -> its chip, kept)
				local function Chip(key)
					local how = chips[key]
					if how then return how end
					how = { on = function() return true end, picked = function() return P.pick == key and PartsOf(key) ~= nil end,
						text = function()
							local parts, left = PartsOf(key), 0
							if not parts then return Name(key) or key end
							for _, part in ipairs(parts) do if not PartOff(Group(), key, part[1]) then left = left + 1 end end
							return left == #parts and Name(key) .. " ..." or ("%s  %d / %d"):format(Name(key), left, #parts)
						end,
						click = PartsOf(key) and function() P.pick = P.pick ~= key and key or nil end or nil,
						remove = function()
							local group = Writable()[index]
							for i, member in ipairs(group.members) do
								if member == key then table.remove(group.members, i) break end
							end
							if group.parts then
								group.parts[key] = nil
								if not next(group.parts) then group.parts = nil end
							end
							if P.pick == key then P.pick = nil end
							Bump()
						end }
					chips[key] = how
					return how
				end
				local add = { text = "+ " .. L["Add"], button = true, on = function() return finding == index end, click = function()
					finding, text = finding ~= index and index or nil, nil
					if finding then Scan() end
				end }
				body:Chips(L["Frames"], function()
					local list = {}
					for _, key in ipairs(Group().members) do
						if Name(key) then
							local how, also = Chip(key), Others(key, index)
							how.tip = also ~= "" and L["also in %s"]:format(also) or nil
							list[#list + 1] = how
						end
					end
					list[#list + 1] = add
					return list
				end)
				local function Picked() return P.pick and In(Group(), P.pick) and PartsOf(P.pick) end
				local partChips = {}
				body:Chips(L["Parts"], function()
					local key, list = P.pick, {}
					for _, part in ipairs(Picked() or {}) do
						local id = key .. "/" .. part[1]
						partChips[id] = partChips[id] or { text = part[2], on = function() return not PartOff(Group(), key, part[1]) end,
							click = function(on)
								SetPartOff(Writable()[index], key, part[1], not on)
								Bump()
							end }
						list[#list + 1] = partChips[id]
					end
					return list
				end, { inset = 14, wanted = Picked, tip = L["Which parts of this frame come up with this group."] })

				-- A search for one to add.
				local function Finding() return finding == index end
				local search = body:Line("", nil)
				local box = Kit.Box(P, search, 230, L["Add a frame: type to search..."])
				box:SetPoint("TOPLEFT", CTRL_X, -4)
				box.searchSkip = true
				box:HookScript("OnTextChanged", function(self, typed)
					if not typed then return end
					text = self:GetText():lower()
					P.Layout()
				end)
				box:SetScript("OnEscapePressed", function(self)
					self:ClearFocus()
					finding = nil
					P.Layout()
				end)
				local found
				box:SetScript("OnEnterPressed", function(self)
					if text and text ~= "" and found and found[1] and found[1].click then
						found[1].click()
						self:SetText("")
						text = nil
						P.Touched()
					end
				end)
				local wasFinding
				body:Add(search, Finding, nil, function()
					if wasFinding ~= text and (text or "") == "" then box:SetText("") end
					wasFinding = text
				end)
				local results = body:Chips("", function()
					found = {}
					local group = Group()
					for _, item in ipairs(catalog) do
						if #found >= FOUND then break end
						if not In(group, item.key) and (not text or text == "" or item.find:find(text, 1, true)) then
							local also = Others(item.key, index)
							found[#found + 1] = { text = item.label, tip = also ~= "" and L["in %s"]:format(also) or item.tag,
								click = function() AddMember(index, item) end }
						end
					end
					if #found == 0 then found[1] = { text = L["No frames match"], dim = function() return "" end } end
					return found
				end, { wanted = Finding })
				line.search, line.results = box, results

				local events = {}
				for i, trigger in ipairs(triggers) do
					events[i] = { text = trigger.label, tip = trigger.tip, on = function() return (Group().triggers or {})[trigger.key] end,
						click = function(on)
							local group = Writable()[index]
							group.triggers = group.triggers or {}
							group.triggers[trigger.key] = on or nil
							Bump()
						end }
				end
				body:Chips(L["Also for"], events)
				body:Answer(row, { label = L["Works"], name = function() return Group().name end, noNever = true })
				body:Slide(L["Stays"], { label = L["Stays after mouseover"], min = -1, max = 60, step = 1,
					tip = L["How long this group stays after your mouse leaves it."],
					get = function() return Group().stay or -1 end, set = function(value) Set("stay", value >= 0 and value or nil) end,
					fmt = function(value)
						return value < 0 and L["Default (%s)"]:format(Kit.Seconds(DB().mouseoverHold or 0)) or Kit.Seconds(value)
					end })
				body:Slide(L["Hover reach"], { min = 0, max = 40, step = 1, fmt = L["%d px"],
					tip = L["How close the mouse must come to this group's buttons to bring it up."],
					get = function() return ns.HoverGroupReach(Group()) end, set = function(value) Set("reach", value) end },
					{ wanted = function() return HasBar(Group()) end })
				line.keys = Fields.keys(body, { label = L["Hide/show key"],
					tip = L["Press it to hide this group's frames, press it again to bring them back."],
					get = function(create)
						local group = Groups()[index]
						if group and group.keyId then return ns.HoverKeyAction(group) end
						if not (group and create) then return nil end
						group = Writable()[index]
						ns.NewHoverKeyId(group)
						return ns.HoverKeyAction(group)
					end, after = function() P.Layout() end }).keys

				-- Its icon, its name, and away with it.
				local last = body:Line(L["Name"], nil)
				local icon = CreateFrame("Button", nil, last)
				icon:SetSize(26, 26)
				icon:SetPoint("TOPLEFT", CTRL_X, -3)
				icon:SetFrameLevel(last:GetFrameLevel() + 2)
				ns.CardBox(icon, { 0.06, 0.06, 0.07 }, { 0.45, 0.38, 0.2, 1 }, 6)
				icon.art = icon:CreateTexture(nil, "ARTWORK")
				icon.art:SetPoint("TOPLEFT", 3, -3)
				icon.art:SetPoint("BOTTOMRIGHT", -3, 3)
				icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				icon:SetScript("OnClick", function(self, button)
					if not P.On() then return end
					if button ~= "RightButton" then return Pick(self, index) end
					if ns.HoverGroupPreset(Group()) and Group().icon then -- (a default group's own back)
						Set("icon", nil)
						P.Touched()
					end
				end)
				kit.Tooltip(icon, L["Click to pick its icon."])
				icon.searchSkip = true
				local name = Kit.Box(P, last, 230)
				name:SetPoint("TOPLEFT", CTRL_X + 34, -4)
				name.searchSkip = true
				kit.Tooltip(name, L["The group's name: click to change it."])
				name:SetScript("OnEscapePressed", function(self)
					self:SetText(Group().name or "")
					self:ClearFocus()
				end)
				name:SetScript("OnEditFocusLost", function(self)
					local typed, group = self:GetText(), Groups()[index]
					if not group or typed == "" or typed == group.name then return self:SetText(group and group.name or "") end
					local preset = ns.HoverGroupPreset(group)
					group = Writable()[index]
					local was = ns.HoverGroupRowKey(group)
					-- (A default group stays one, with its icon, under a new name.)
					group.preset = preset and preset.preset or group.preset
					group.name = typed
					ns.NameHoverKeyBinding(group)
					ns.RenameHoverGroupRow(DB(), was, ns.HoverGroupRowKey(group)) -- (when it works goes with it)
					Bump()
					P.Touched()
				end)
				local delete = ns.PanelButton(last)
				delete:SetSize(90, 24)
				delete:SetText(L["Delete"])
				delete:SetPoint("TOPRIGHT", -14, -4)
				delete.searchSkip = true
				kit.Tooltip(delete, L["Its frames come up on their own again (or with their other groups)."])
				delete:SetScript("OnClick", function()
					if not P.On() then return end
					-- (A name half typed goes with it: let go of after, it'd name the group that takes its place.)
					name:SetText(Group().name or "")
					name:ClearFocus()
					ns.ForgetHoverKey(Group()) -- (its keys unbound, its rows back to theirs)
					table.remove(Writable(), index)
					card.open, finding, P.pick = nil, nil, nil
					Bump()
					P.Touched()
					kit.Refresh()
				end)
				line.name, line.icon, line.delete = name, icon, delete
				body:Add(last, nil, nil, function()
					icon.art:SetTexture(ns.HoverGroupIcon(Group()))
					if not name:HasFocus() then name:SetText(Group().name or "") end
				end)
				line.body = body
			end
		end

		-- A line a group, by its place in the list: groups come, go and change names.
		local function Slot(index)
			local line = card:Line("", { opens = true, dot = true, wide = true, opensOff = true, when = function() return Groups()[index] ~= nil end,
				switch = { label = L["Mouseover"], tip = L["Off: the mouse won't bring its frames up."],
					get = function() local group = Groups()[index] return group and not group.off end,
					set = function(on)
						if not Groups()[index] then return end
						Writable()[index].off = not on or nil
						Bump()
					end },
				value = function()
					local group = Groups()[index]
					if not group then return "" end
					local out, first, n = {}, nil, 0
					for _, key in ipairs(group.members) do
						local name = Name(key)
						if name then first, n = first or name, n + 1 end
					end
					out[1] = first and (n > 1 and ("%s +%d"):format(first, n - 1) or first) or L["No frames yet."]
					if slots[index] and S.Read(slots[index].hoverRow) ~= "always" then
						local says, kind = S.Says(slots[index].hoverRow)
						if kind ~= "never" then out[2] = says end
					end
					out[#out + 1] = Bound(group)
					return table.concat(out, S.DOT)
				end })
			line.switch.searchSkip, line.noSettingId = true, true
			line.dot:SetSize(20, 20)
			line.dot:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			line.text:SetPoint("LEFT", 42, 0)
			line.text.searchSkip = nil
			line.hoverRow = { key = "", label = "", page = page, alone = true, anyFight = true, words = { nocombat = true },
				combat = { "combat", "nocombat" } }
			line.faint = function() local group = Groups()[index] return group and group.off end
			line.id = "group:" .. index
			P.lineOf[line.id] = line
			line:HookScript("OnEnter", function() P.hot = line.id P.Lit() end)
			line:HookScript("OnLeave", function() if P.hot == line.id then P.hot = nil P.Lit() end end)
			slots[index] = line
			P.OpenPart(line, Body(line, index))
			return line
		end
		local function Sync()
			local groups = Groups()
			for index, group in ipairs(groups) do
				local line = slots[index] or Slot(index)
				local key, row = ns.HoverGroupRowKey(group), line.hoverRow
				row.key, row.label = key, group.name
				if not recorded[key] then
					recorded[key] = true
					P.RecordRow(row)
				end
				if line.label ~= group.name then
					line.label = group.name or ""
					line.text:SetText(line.label)
					line.text:SetWidth(0)
					P.Fit(line.text, 200)
					line.switch.searchLabel = line.label
				end
				line.dot:SetTexture(ns.HoverGroupIcon(group))
				line.dot:SetDesaturated(group.off and true or false)
			end
			if card.open and not card.open:IsShown() and not groups[tonumber(card.open.id:match("%d+"))] then card.open = nil end
		end
		local Layout = P.Layout
		P.Layout = function()
			if not DB() then return end
			Sync()
			return Layout()
		end

		local new = P.Card({ gap = 8, bare = true })
		local button = ns.PanelButton(new.host)
		local spot = CreateFrame("Frame", nil, new.host)
		new:Part(spot)
		spot.fit = function() return 24 end
		button:SetSize(130, 24)
		button:SetText("+ " .. L["New group"])
		button:SetPoint("TOPLEFT", spot, "TOPLEFT", -4, 0)
		button:SetScript("OnClick", function()
			if not P.On() then return end
			local groups = Writable()
			groups[#groups + 1] = { name = L["Group %d"]:format(#groups + 1), members = {}, triggers = {}, icon = ns.UnusedHoverGroupIcon() }
			Bump()
			Sync()
			P.Open(slots[#groups], true)
			finding, text = #groups, nil -- (its frames first)
			Scan()
			P.Layout()
			P.RevealLine(slots[#groups])
		end)
		page.newGroup = button

		-- Frames in no group come up on their own.
		local alone, grouped = {}, {}
		local function Alone()
			for key in pairs(grouped) do grouped[key] = nil end
			for i = #alone, 1, -1 do alone[i] = nil end
			for _, group in ipairs(Groups()) do
				for _, key in ipairs(group.members) do grouped[key] = true end
			end
			for _, item in ipairs(Catalog()) do
				if not grouped[item.key] and not item.key:find("^frame:") then alone[#alone + 1] = item end
			end
			return alone
		end
		local loose = P.Card({ gap = 10, when = function() return #Alone() > 0 end })
		local line = loose:Line(L["In no group"], { opens = true, wide = true, dot = true, value = function() return tostring(#alone) end })
		line.dot:Hide()
		P.OpenPart(line, function(body)
			local chips = {}
			body:Chips(L["Frames"], function()
				local list = {}
				for i, item in ipairs(alone) do
					chips[item.key] = chips[item.key] or { text = item.label, tip = item.tag, on = function() return false end }
					list[i] = chips[item.key]
				end
				return list
			end)
		end)

		local more = P.More()
		more:Line(L["Stays after mouseover"], { slider = { key = "mouseoverHold", min = 0, max = 30, step = 1, fmt = Kit.Seconds,
			label = L["Stays after mouseover (default)"], tip = L["How long a frame stays after your mouse leaves it."] } })

		P.Opened = function() finding, text = nil, nil end
		canvas:HookScript("OnHide", function() if picker then picker:Hide() end end)

		-- The picture: what comes up with the frame or the group under the mouse, else the open group's.
		local up, own = {}, {}
		function page.Read()
			for key in pairs(up) do up[key] = nil end
			for key in pairs(own) do own[key] = nil end
			local open = card.open
			local hot = P.hot
			local at = hot and hot:match("^group:(%d+)$") or not hot and open and open.id:match("%d+")
			if at or not hot then
				local group = at and Groups()[tonumber(at)]
				local works = group and not group.off and S.Up(slots[tonumber(at)].hoverRow, P.facts)
				for _, key in ipairs(group and group.members or {}) do own[key], up[key] = true, works or nil end
				return
			end
			local grouped2, blocked = false, true
			for i, group in ipairs(Groups()) do
				if In(group, hot) then
					grouped2 = true
					if not group.off then
						blocked = false
						if S.Up(slots[i].hoverRow, P.facts) then
							for _, key in ipairs(group.members) do up[key] = true end
						end
					end
				end
			end
			own[hot], up[hot] = true, not (grouped2 and blocked) or nil
		end
		page.up = up
		page.IsLit = function(f) return own[f.id] == true end
		page.Up = function(id) return up[id] end
		if P.pic then
			local Lit = P.pic.Lit
			P.pic.Lit = function()
				page.Read()
				for _, f in ipairs(P.pic.stage.frames) do f.up = up[f.id] == true end
				Lit()
			end
		end
		-- (A click on a frame opens its group, the first it's in.)
		page.click = function(id)
			for i, group in ipairs(Groups()) do
				if In(group, id) then return P.OpenLine("group:" .. i) end
			end
			P.Open(line, true)
		end
	end
	return page
end

-- The whole screen, small: every frame a group starts with, where it is.
local MICRO = { "SpellbookAbilities", "SpecTalents", "Questlog", "Achievements", "Groupfinder", "GameMenu" }
Scenes["Mouseover groups"] = function(stage, D)
	Catalog()
	local function At(key, x, y, w, h, draw)
		local item = byKey[key]
		if not item then return end
		local f = stage:Frame(key, x, y, w, h, draw)
		f:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(item.label, 1, 1, 1)
			local names = Others(key)
			if names ~= "" then GameTooltip:AddLine(names, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
	end
	local function Icons(key, x, y, n, from, size, cols)
		At(key, x, y, cols * (size + 2) - 2, math.ceil(n / cols) * (size + 2) - 2, function(on)
			for i = 0, n - 1 do D.Icon(on, i + from + 1, i % cols * (size + 2), math.floor(i / cols) * (size + 2), size) end
		end)
	end
	local function Unit(key, x, y, scale, kind, face, name, strip)
		local shape = ns.SHOW_UNIT_SHAPES[kind]
		At(key, x, y, shape.w * scale, shape.h * scale, function(on)
			local unit = D.Unit(on, { scale = scale, kind = kind, face = face, name = name, health = 0.9, strip = strip })
			unit.Parts({ Portrait = true, Art = true, NameBack = true, Health = true, Power = true, Name = true }, false)
		end)
	end
	local function Bar(key, x, y, w, h, share, r, g, b)
		At(key, x, y, w, h, function(on) D.Bar(on, 0, 0, w, h, share, r, g, b) end)
	end
	local function Cells(key, x, y, n, cols)
		At(key, x, y, cols * 21 - 1, math.ceil(n / cols) * 8 - 1, function(on)
			for i = 0, n - 1 do
				local r, g, b = D.ClassColor(i * 3 % 10 + 1)
				D.Fill(on, i % cols * 21, math.floor(i / cols) * 8, 20, 7, 0, 0, 0, 1, "BACKGROUND")
				D.Fill(on, i % cols * 21 + 1, math.floor(i / cols) * 8 + 1, 18, 5, r, g, b)
			end
		end)
	end
	Unit("player", 8, 4, 0.5, "player", "PLAYER", "Thrall")
	Unit("target", 112, 4, 0.5, "target", "TARGET", "Gnoll Brute", { 0.82, 0.09, 0.06 })
	Unit("focus", 214, 4, 0.4, "target", "FOCUS", "Jaina", { 0.13, 0.31, 0.78 })
	Unit("petframe", 8, 42, 0.46, "small", "PET", "Wolf")
	Icons("totemtimers", 68, 46, 3, 4, 9, 3)
	Unit("tot", 150, 40, 0.46, "small", "PLAYER", "Thrall")
	Unit("focustot", 240, 33, 0.4, "small", "PARTY", "Varian")
	At("party", 8, 68, 50, 72, function(on)
		for i = 0, 2 do
			D.Face(on, ({ "PARTY", "FOCUS", "PET" })[i + 1], 0, i * 24, 20)
			D.Fill(on, 22, i * 24 + 5, 27, 5, 0.18, 0.66, 0.21)
			D.Fill(on, 22, i * 24 + 11, 27, 3, 0.18, 0.38, 0.85)
		end
	end)
	At("raidmanager", 0, 84, 6, 34, function(on)
		D.Fill(on, 0, 0, 6, 34, 0.47, 0.47, 0.49, 1, "BACKGROUND", 0)
		D.Fill(on, 0, 1, 5, 32, 0.15, 0.15, 0.17, 1, "BACKGROUND", 1)
	end)
	At("chat", 70, 72, 140, 68, function(on)
		D.Fill(on, 0, 12, 140, 56, 0, 0, 0, 0.66, "BACKGROUND")
		D.Words(on, _G.GENERAL or "General", 6, 1, 9, 1, 0.82, 0)
		for i, each in ipairs({ { "Guild: evening all", 0.25, 1, 0.25 }, { "The road is safe.", 1, 1, 1 }, { "Jaina whispers: ready?", 1, 0.5, 1 } }) do
			D.Words(on, each[1], 5, 3 + i * 15, 9.5, each[2], each[3], each[4])
		end
	end)
	Cells("raidplayers", 318, 4, 20, 5)
	Cells("raidpets", 318, 40, 2, 2)
	Icons("buffs", 428, 4, 6, 3, 11, 6)
	At("minimap", 508, 2, 60, 60, function(on)
		D.Ground(on, 3, 3, 54)
		D.Atlas(on, "ui-hud-minimap-frame", 0, -1, 60, 62)
	end)
	At("belowminimap", 508, 66, 60, 14, function(on)
		D.Box(on, 0, 0, 60, 14, 0.8)
		D.Words(on, "2/5", 0, 2, 9, 1, 1, 1, 60)
	end)
	At("quests", 468, 84, 100, 30, function(on)
		D.Words(on, "Red Linen Goods", 0, 0, 10, 1, 0.82, 0)
		D.Words(on, "- Red Linen: 2/6", 6, 13, 9.5)
	end)
	Icons("right1", 590, 2, 12, 2, 9.4, 1)
	Icons("right2", 577, 2, 12, 5, 9.4, 1)
	Bar("prd", 256, 56, 96, 7, 0.86, 0.18, 0.66, 0.21)
	Bar("prdpower", 256, 65, 96, 5, 0.35, 0.77, 0.16, 0.11)
	Icons("cooldownsbuffs", 366, 56, 4, 8, 11, 4)
	Icons("cooldowns", 256, 73, 8, 0, 11, 8)
	Icons("cooldownsutility", 366, 70, 4, 6, 11, 4)
	At("cooldownsbars", 366, 84, 50, 10, function(on)
		for i = 0, 1 do D.Fill(on, 0, i * 6, 50 - i * 14, 4, 0.79, 0.54, 0.11) end
	end)
	Bar("castbar", 256, 87, 96, 6, 0.6, 0.85, 0.63, 0.13)
	At("gamepadbars", 222, 56, 28, 28, function(on)
		for i, at in ipairs({ { 9, 0 }, { 0, 9 }, { 18, 9 }, { 9, 18 } }) do D.Icon(on, i, at[1], at[2], 8) end
	end)
	Icons("pet", 238, 97, 8, 7, 8, 8)
	Icons("stance", 330, 97, 3, 3, 8, 3)
	Icons("totems", 366, 97, 3, 4, 8, 3)
	Icons("bottomright", 238, 108, 12, 6, 8.6, 12)
	Icons("bottomleft", 238, 119, 12, 3, 8.6, 12)
	Icons("mainbar", 238, 130, 12, 0, 8.6, 12)
	Icons("bar6", 372, 108, 6, 1, 8.6, 6)
	Icons("bar7", 372, 119, 6, 4, 8.6, 6)
	Icons("bar8", 372, 130, 6, 8, 8.6, 6)
	At("micro", 470, 118, 66, 12, function(on)
		for i, name in ipairs(MICRO) do
			if not D.Atlas(on, "UI-HUD-MicroMenu-" .. name .. "-Up", (i - 1) * 11, 0, 10, 12) then D.Box(on, (i - 1) * 11, 0, 10, 12) end
		end
	end)
	At("bags", 540, 119, 30, 9, function(on) for i = 0, 2 do D.Box(on, i * 10, 0, 8, 8) end end)
	Bar("xp", 440, 133, 64, 4, 0.6, 0.54, 0.25, 0.75)
	Bar("rep", 506, 133, 64, 4, 0.4, 0.18, 0.61, 0.27)
end

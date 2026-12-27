-- Frame hider: a list of the game's frames a feature holds hidden while its moment runs.
-- Tools/frame-hider-plan.md, Tools/craft-vision-menu-v3-mock.html.
--
-- A feature (an owner) has a list of keys (db.hiderSets[owner], or its starting list from Register). It calls
-- Hide(owner) every frame while its moment shows (the game puts some frames back by itself: the cast bar sets
-- its alpha to full as a cast starts) and Release(owner) when it ends. Each frame's alpha goes to 0, never Hide
-- (a Hide closes a window, the trade skill). It is kept once per frame, whoever holds it: two owners on one
-- frame, and it comes back when the last one lets go, only if its alpha is still the one we set.
-- (Hide(owner, share): faded to that share of what it was, Teleport Vision's over the cast's first seconds.)
-- An owner can keep some of its keys as settings of their own (Register's settings: key -> setting), which
-- profiles carry; the rest of its list is in db.hiderSets, the account's.
--
-- A key is a friendly id (KEYS), "row:<key>" (a Standard Frames row's frames) or a global frame name.
-- Cost: nothing runs while no moment shows. Hide: a loop over the held names, one _G lookup and a
-- GetAlpha each, no garbage after the first frame. Search runs when the box changes, not per frame.
local _, ns = ...
ns.Module("visions", function() -- (with Visions loaded, Modules.lua)

local L = ns.L
local Hider = {}
ns.FrameHider = Hider

local KEYS = {
	castbar = { label = L["Cast bar"], bar = true,
		frames = { "PlayerCastingBarFrame", "CastingBarFrame", "GamepadPlayerCastingBarFrame" } },
	-- (It comes and goes as the mouse moves, and the game fades it by its alpha: held shown or not, put back at full.)
	tooltip = { label = L["Tooltip"], tip = true, frames = { "GameTooltip" } },
	profession = { label = L["Profession window"], frames = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" } },
	bags = { label = L["Bags"], frames = { "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2",
		"ContainerFrame3", "ContainerFrame4", "ContainerFrame5", "ContainerFrame6" } },
	bank = { label = L["Bank"], frames = { "BankFrame" } },
	character = { label = L["Character"], frames = { "CharacterFrame" } },
	spellbook = { label = L["Spellbook"], frames = { "PlayerSpellsFrame", "SpellBookFrame" } },
	map = { label = L["Map"], frames = { "WorldMapFrame" } },
	questlog = { label = L["Quest log"], frames = { "QuestLogFrame" } },
	merchant = { label = L["Vendor"], frames = { "MerchantFrame" } },
	mail = { label = L["Mail"], frames = { "MailFrame" } },
	auction = { label = L["Auction house"], frames = { "AuctionHouseFrame", "AuctionFrame" } },
	collections = { label = L["Collections"], frames = { "CollectionsJournal" } },
	social = { label = L["Social"], frames = { "FriendsFrame" } },
	finder = { label = L["Group finder"], frames = { "PVEFrame" } },
	achievements = { label = L["Achievements"], frames = { "AchievementFrame" } },
	calendar = { label = L["Calendar"], frames = { "CalendarFrame" } },
	guild = { label = L["Guild and communities"], frames = { "CommunitiesFrame", "GuildFrame" } },
	dressing = { label = L["Dressing room"], frames = { "DressUpFrame" } },
}
local KEY_ORDER = { "castbar", "tooltip", "profession", "bags", "bank", "character", "spellbook", "map", "questlog", "merchant",
	"mail", "auction", "collections", "social", "finder", "achievements", "calendar", "guild", "dressing" }
Hider.KEYS = KEYS
local GROUPS = { L["On screen now"], L["Game windows"], L["Other addons"] } -- (the search's groups)
-- (This file loads before the language is known: the words read above are looked up again then.)
ns.OnLanguage(function()
	ns.TranslateFields(KEYS, "label")
	for i = 1, #GROUPS do GROUPS[i] = L[GROUPS[i]] end
end)

local EMPTY = {}
local defaults, pages = {}, {} -- (owner -> its starting list; owner -> the settings page to come back to)
local backed = {} -- (owner -> { its starting list's keys -> their settings }, or nil)

function Hider.Register(owner, list, page, settings)
	defaults[owner] = list
	pages[owner] = page
	backed[owner] = settings
end

-- ---- the lists ----
local function SetsTable(make)
	local db = ns.GetDB()
	if not db then return nil end
	if not db.hiderSets and make then db.hiderSets = {} end
	return db.hiderSets
end
-- (An owner with settings: those ticked, then its own additions. Made again only when one of them changes, so the
-- list is the same table from frame to frame: the held names are kept by it.)
local composed = {}
local function Composed(owner, settings)
	local db, sets = ns.GetDB(), SetsTable()
	local extra = sets and sets[owner] or EMPTY
	local c = composed[owner]
	local base = defaults[owner]
	local same = c ~= nil and c.extra == extra and c.n == #extra
	local on = 0
	for i = 1, #base do
		if db and db[settings[base[i]]] then on = on + 2 ^ i end
	end
	if same and c.on == on then return c.list end
	local list = {}
	for i = 1, #base do if db and db[settings[base[i]]] then list[#list + 1] = base[i] end end
	for i = 1, #extra do list[#list + 1] = extra[i] end
	composed[owner] = { extra = extra, n = #extra, on = on, list = list }
	return list
end
function Hider.ListOf(owner)
	if backed[owner] then return Composed(owner, backed[owner]) end
	local sets = SetsTable()
	return (sets and sets[owner]) or defaults[owner] or EMPTY
end
local function Own(owner) -- (the owner's own list, made from its starting one the first time it is changed)
	local sets = SetsTable(true)
	local list = sets[owner]
	if not list then
		list = {}
		for i, key in ipairs(not backed[owner] and defaults[owner] or EMPTY) do list[i] = key end
		sets[owner] = list
	end
	return list
end
function Hider.IsDefault(owner)
	local sets = SetsTable()
	local list = sets and sets[owner]
	if backed[owner] then
		for _, setting in pairs(backed[owner]) do
			if ns.GetDB()[setting] ~= ns.DEFAULTS[setting] then return false end
		end
		return not list or #list == 0
	end
	if not list then return true end
	local base = defaults[owner] or EMPTY
	if #list ~= #base then return false end
	for i = 1, #base do if list[i] ~= base[i] then return false end end
	return true
end

-- What a key stands for: its frames' global names and a label.
local function RowItem(key)
	for _, item in ipairs(ns.COMBAT_SHOW or EMPTY) do
		if item.key == key then return item end
	end
end
local function Resolve(key)
	local k = KEYS[key]
	if k then return k.frames, k.label, k.bar and "bar" or k.tip and "tip" or nil end
	local row = key:match("^row:(.+)$")
	if row then
		local item = RowItem(row)
		if item then return item.frames or EMPTY, item.label or row end
		return EMPTY, row
	end
	return { key }, key
end
function Hider.LabelOf(key) local _, label = Resolve(key) return label end
function Hider.Has(owner, key)
	for _, each in ipairs(Hider.ListOf(owner)) do if each == key then return true end end
	return false
end

-- The names to hold, flattened once per list (kept while the list is the same table and length).
local flat = {}
local function Flat(owner)
	local list = Hider.ListOf(owner)
	local c = flat[owner]
	if c and c.list == list and c.n == #list then return c end
	c = { list = list, n = #list, names = {}, bar = {} }
	for _, key in ipairs(list) do
		local frames, _, kind = Resolve(key)
		for _, name in ipairs(frames) do
			c.names[#c.names + 1] = name
			if kind then c.bar[name] = kind end
		end
	end
	flat[owner] = c
	return c
end
local function Changed(owner) flat[owner] = nil if Hider.onChange then Hider.onChange(owner) end end
function Hider.Add(owner, key)
	if not key or key == "" or Hider.Has(owner, key) then return false end
	local setting = backed[owner] and backed[owner][key]
	if setting then ns.GetDB()[setting] = true Changed(owner) return true end
	local list = Own(owner)
	list[#list + 1] = key
	Changed(owner)
	return true
end
function Hider.Remove(owner, key)
	local setting = backed[owner] and backed[owner][key]
	if setting then ns.GetDB()[setting] = false Changed(owner) return true end
	local list = Own(owner)
	for i = 1, #list do
		if list[i] == key then table.remove(list, i) Changed(owner) return true end
	end
	return false
end
function Hider.Reset(owner)
	local sets = SetsTable()
	if sets then sets[owner] = nil end
	for _, setting in pairs(backed[owner] or EMPTY) do ns.GetDB()[setting] = ns.DEFAULTS[setting] end
	Changed(owner)
end

-- ---- holding ----
-- (frame -> { alpha, kind, set, owners = { owner = its share } }: what the frame was before we hid it, "bar", "tip" or
-- nil, and the alpha we last gave it. secret: its alpha couldn't be read, h.alpha is that value as it came)
local held = {}
local mine = {} -- (owner -> { frame = true }: what it has held, to let go of)

-- (A tooltip that comes up while it is held shows at full: put back to what it is held at straight away.)
local tipHooked = {}
local function HookTip(f)
	if tipHooked[f] then return end
	tipHooked[f] = true
	ns.TimedHookScript("Visions/FrameHider.lua", f, "OnShow", function()
		local h = held[f]
		if h then f:SetAlpha(h.set) end
	end)
end
-- An alpha set once from a secret value (a health or mana curve's, a Keep up slider) reads back secret for good, and
-- comparing it is an error (rule forever.alpha.secret-sticks; B251, a player 2026-12-27: it stopped Cinematic in a
-- Hearthstone cast). Such a frame can't be faded by shares, nor told from one already out of sight: it's held at 0
-- from the start, and gets the same alpha back.
local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Take(owner, f, kind, share)
	local h = held[f]
	if not h then
		if not (f.GetAlpha and f.SetAlpha) then return end
		if kind == "tip" then
			HookTip(f)
			h = { alpha = 1, kind = kind, owners = {} }
		else
			local a = f:GetAlpha()
			local secret = Secret(a)
			if not secret and a == 0 then return end -- (already out of sight: a bar the game hides idle, a frame CineMode has faded)
			if not kind then -- (a window that is not open needs nothing; one that won't say is held)
				local shown = f.IsShown and f:IsShown()
				if not Secret(shown) and not shown then return end
			end
			h = { alpha = kind == "bar" and 1 or a, kind = kind, secret = secret or nil, owners = {} }
		end
		held[f] = h
	end
	local new = h.owners[owner] == nil
	h.owners[owner] = share
	if new then
		local m = mine[owner]
		if not m then m = {} mine[owner] = m end
		m[f] = true
	end
	for _, each in pairs(h.owners) do if each < share then share = each end end -- (two on one frame: the lower)
	h.set = h.secret and 0 or h.alpha * share
	local now = kind ~= "tip" and f:GetAlpha()
	if kind == "tip" or Secret(now) or now ~= h.set then pcall(f.SetAlpha, f, h.set) end
end
function Hider.Hide(owner, share)
	share = share or 0
	local c = Flat(owner)
	local names, bars = c.names, c.bar
	for i = 1, #names do
		local f = _G[names[i]]
		if f then Take(owner, f, bars[names[i]], share) end
	end
end

local function Restore(f, h)
	if h.kind == "tip" then f:SetAlpha(1) return end
	local now = f:GetAlpha()
	if not Secret(now) and math.abs(now - h.set) > 0.01 then return end -- (something else set it since: theirs)
	if h.kind == "bar" then
		f:SetAlpha(1)
		-- (Idle, hidden, as the game's own fade would have: at alpha 0 it skips its finish fade and would show full.)
		if not (f.casting or f.channeling or f.reverseChanneling or f.isInEditMode) then f:Hide() end
		if ns.ReapplyCastBar then ns.ReapplyCastBar(f) end -- (unless CineMode has it faded: Cast bar row)
	elseif h.secret and ns.NO_SECRET_ALPHA and ns.NO_SECRET_ALPHA[f.GetName and f:GetName() or ""] then
		f:SetAlpha(1) -- (its addon's own hook does math on what it's given: ElvUI's player frame)
	else
		f:SetAlpha(h.alpha)
	end
end
function Hider.Release(owner)
	local m = mine[owner]
	if not m then return end
	mine[owner] = nil
	for f in pairs(m) do
		local h = held[f]
		if h then
			h.owners[owner] = nil
			if next(h.owners) == nil then
				held[f] = nil
				Restore(f, h)
			end
		end
	end
end
function Hider.Held(owner)
	if owner then return mine[owner] ~= nil end
	return next(held) ~= nil
end

-- ---- the search ----
local function Shown(names)
	for _, name in ipairs(names) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return true end
	end
	return false
end
local function Exists(names)
	for _, name in ipairs(names) do if rawget(_G, name) then return true end end
	return false
end
-- What matches q (a word of its label or name), not already on owner's list: { key, label, group }, at most max.
function Hider.Search(owner, q, max)
	local out = {}
	local raw = (q or ""):gsub("^%s+", ""):gsub("%s+$", "")
	q = raw:lower()
	if q == "" then return out end
	max = max or 8
	local seen = {} -- (one line for a label: a Standard Frames row that is a friendly key too is not offered twice)
	local function Offer(key, label, group, names)
		if #out >= max then return end
		local lk = label and label:lower()
		if lk and seen[lk] then return end
		if lk then seen[lk] = true end
		if Hider.Has(owner, key) then return end
		if (label and label:lower():find(q, 1, true)) or key:lower():find(q, 1, true) then
			out[#out + 1] = { key = key, label = label, group = group or (Shown(names) and GROUPS[1] or GROUPS[2]) }
		end
	end
	for _, key in ipairs(KEY_ORDER) do
		local k = KEYS[key]
		if Exists(k.frames) then Offer(key, k.label, nil, k.frames) end
	end
	for _, item in ipairs(ns.COMBAT_SHOW or EMPTY) do
		if item.frames and Exists(item.frames) then Offer("row:" .. item.key, item.label, nil, item.frames) end
	end
	local db = ns.GetDB()
	for _, source in ipairs({ db and db.extraFrames or EMPTY, db and db.foundFrames or EMPTY }) do
		for name in pairs(source) do
			if type(name) == "string" and rawget(_G, name) then Offer(name, name, GROUPS[3]) end
		end
	end
	if #out < max and type(rawget(_G, raw)) == "table" and rawget(_G, raw).SetAlpha then -- (a global name typed in full, as written)
		Offer(raw, raw, GROUPS[3])
	end
	return out
end

-- ---- picking a frame with the mouse ----
-- The settings close; the frame under the mouse is outlined and named; a left click adds it (the click still reaches
-- the frame: GLOBAL_MOUSE_DOWN is a listener); Escape cancels. The settings open again on the owner's page.
local picker
local function NamedFrame(f)
	local guard = 0
	while f and guard < 12 do
		local name = ns.Name(f) -- (a frame's name can be secret: nil then)
		if name and name ~= "UIParent" and name ~= "WorldFrame" and not name:find("^CinematicHider") then return name, f end
		f = f.GetParent and f:GetParent()
		guard = guard + 1
	end
end
local function ClosePicker(key, stayClosed)
	if not picker or not picker.owner then return end
	local o, page = picker.owner, pages[picker.owner]
	picker.owner = nil
	picker:Hide()
	picker:UnregisterAllEvents()
	if key then Hider.Add(o, key) end
	if page and not stayClosed and ns.OpenOptions then ns.OpenOptions(page) end
end
function Hider.Pick(owner)
	if InCombatLockdown() then return end
	if not picker then
		picker = CreateFrame("Frame", "CinematicHiderPicker", UIParent)
		picker:SetFrameStrata("FULLSCREEN_DIALOG")
		picker:SetAllPoints()
		picker:EnableKeyboard(true)
		picker:SetPropagateKeyboardInput(true)
		local banner = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		banner:SetPoint("TOP", 0, -60)
		banner:SetText(L["Click a frame to hide it. Escape to cancel."])
		local box = CreateFrame("Frame", "CinematicHiderOutline", UIParent)
		box:SetFrameStrata("TOOLTIP")
		for _, point in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
				{ "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
			local t = box:CreateTexture(nil, "OVERLAY")
			t:SetColorTexture(1, 0.82, 0, 1)
			t:SetPoint(point[1])
			t:SetPoint(point[2])
			if point[3] then t:SetHeight(2) else t:SetWidth(2) end
		end
		local fill = box:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints()
		fill:SetColorTexture(1, 0.82, 0, 0.12)
		box.name = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		box.name:SetPoint("BOTTOM", box, "TOP", 0, 4)
		picker.box = box
		picker:SetScript("OnUpdate", function(self)
			local name, f = NamedFrame(ns.MouseFocus())
			self.over = name
			if f and f.GetRect and f:GetWidth() and f:GetWidth() > 0 then
				box:ClearAllPoints()
				box:SetAllPoints(f)
				box.name:SetText(name)
				box:Show()
			else
				box:Hide()
			end
		end)
		picker:SetScript("OnKeyDown", function(self, key)
			if key == "ESCAPE" then
				self:SetPropagateKeyboardInput(false)
				ClosePicker()
				self:SetPropagateKeyboardInput(true)
			end
		end)
		picker:SetScript("OnEvent", function(self, event, button)
			-- (A fight ends the pick: Escape's SetPropagateKeyboardInput is blocked in one. The settings stay closed.)
			if event == "PLAYER_REGEN_DISABLED" then
				ClosePicker(nil, true)
			elseif button == "LeftButton" and self.over then
				ClosePicker(self.over)
			end
		end)
		picker:SetScript("OnHide", function(self) self.box:Hide() end)
	end
	picker.owner = owner
	picker.over = nil
	picker:Show()
	picker:RegisterEvent("GLOBAL_MOUSE_DOWN")
	picker:RegisterEvent("PLAYER_REGEN_DISABLED")
	if SettingsPanel and SettingsPanel:IsShown() then -- (the player picks from the settings: HideUIPanel is blocked in a fight, so :Hide() there)
		if InCombatLockdown() then SettingsPanel:Hide() else HideUIPanel(SettingsPanel) end -- dont-ok: test-close-settings-in-fight (guarded by InCombatLockdown; a player's click, not a test)
	end
end
function Hider.Picking() return picker ~= nil and picker.owner ~= nil end
function Hider.CancelPick() ClosePicker() end

-- ---- the list on a settings page (the mock: rows with an x, the last row a search) ----
-- parent: where it goes; owner; width. Returns a frame whose height follows its rows;
-- onSize() is called when it changes (the page fits itself). Not built until the page is.
function Hider.BuildList(parent, owner, width, onSize)
	local ROW, MAXRES = 36, 8
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(width, 1)
	local function Card(h)
		local card = CreateFrame("Frame", nil, box)
		card:SetSize(width, h)
		if ns.RoundBox then
			local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
			ns.RoundBox(card, LC.RAISED, LC.EDGE, 10)
		end
		return card
	end
	local function Line(row)
		local line = row:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", 10, 0)
		line:SetPoint("TOPRIGHT", -10, 0)
		return line
	end
	local listCard, resCard = Card(ROW + 8), Card(ROW + 8)
	listCard:SetPoint("TOPLEFT")
	local listRows, resRows = {}, {}
	local function Text(row, font, point, x)
		local t = row:CreateFontString(nil, "OVERLAY", font)
		t:SetPoint(point, x, 0)
		t.searchSkip = true
		return t
	end
	local function ListRow(i)
		local row = CreateFrame("Frame", nil, listCard)
		row:SetHeight(ROW)
		row:SetPoint("TOPLEFT", 4, -(4 + (i - 1) * ROW))
		row:SetPoint("TOPRIGHT", -4, -(4 + (i - 1) * ROW))
		row.line = Line(row)
		row.line:SetShown(i > 1)
		row.text = Text(row, "GameFontHighlight", "LEFT", 12)
		row.x = CreateFrame("Button", nil, row)
		row.x:SetSize(22, 22)
		row.x:SetPoint("RIGHT", -12, 0)
		row.x.text = Text(row.x, "GameFontNormal", "CENTER", 0)
		row.x.text:SetText("x")
		row.x:SetScript("OnClick", function() Hider.Remove(owner, row.key) end)
		listRows[i] = row
		return row
	end
	-- The last row of the list: the search box and Pick with mouse.
	local last = CreateFrame("Frame", nil, listCard)
	last:SetHeight(ROW)
	last.line = Line(last)
	local edit = CreateFrame("EditBox", nil, last, "InputBoxTemplate")
	edit:SetSize(width - 200, 20)
	edit:SetPoint("LEFT", 18, 0)
	edit:SetAutoFocus(false)
	edit:SetFontObject("GameFontHighlightSmall")
	edit.hint = edit:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	edit.hint:SetPoint("LEFT", 2, 0)
	edit.hint:SetText(L["Search a frame to add"])
	edit.hint.searchSkip = true
	local pick = CreateFrame("Button", nil, last)
	pick:SetSize(130, 22)
	pick:SetPoint("RIGHT", -10, 0)
	pick.text = Text(pick, "GameFontNormalSmall", "RIGHT", 0)
	pick.text:SetText(L["Pick with mouse"])
	pick:SetScript("OnClick", function() Hider.Pick(owner) end)
	local reset = CreateFrame("Button", nil, box)
	reset:SetSize(80, 20)
	reset.text = Text(reset, "GameFontNormalSmall", "RIGHT", 0)
	reset.text:SetText(L["Reset"])
	reset:SetScript("OnClick", function() Hider.Reset(owner) end)

	local function Results()
		local q = edit:GetText()
		return q ~= "" and Hider.Search(owner, q, MAXRES) or EMPTY
	end
	local function Refresh()
		local list = Hider.ListOf(owner)
		for i = 1, math.max(#list, #listRows) do
			local row = listRows[i] or ListRow(i)
			row:SetShown(list[i] ~= nil)
			if list[i] then
				row.key = list[i]
				row.text:SetText(Hider.LabelOf(list[i]))
			end
		end
		local n = #list
		last:ClearAllPoints()
		last:SetPoint("TOPLEFT", listCard, "TOPLEFT", 4, -(4 + n * ROW))
		last:SetPoint("TOPRIGHT", listCard, "TOPRIGHT", -4, -(4 + n * ROW))
		last.line:SetShown(n > 0)
		listCard:SetHeight((n + 1) * ROW + 8)
		local y = listCard:GetHeight()
		local res = Results()
		resCard:SetShown(#res > 0)
		if #res > 0 then
			for i = 1, math.max(#res, #resRows) do
				local row = resRows[i]
				if not row then
					row = CreateFrame("Frame", nil, resCard)
					row:SetHeight(ROW)
					row:SetPoint("TOPLEFT", 4, -(4 + (i - 1) * ROW))
					row:SetPoint("TOPRIGHT", -4, -(4 + (i - 1) * ROW))
					row.line = Line(row)
					row.line:SetShown(i > 1)
					row.text = Text(row, "GameFontHighlight", "LEFT", 12)
					row.add = CreateFrame("Button", nil, row)
					row.add:SetSize(50, 22)
					row.add:SetPoint("RIGHT", -12, 0)
					row.add.text = Text(row.add, "GameFontNormal", "RIGHT", 0)
					row.add.text:SetText(L["Add"])
					row.add:SetScript("OnClick", function()
						Hider.Add(owner, row.key)
						edit:SetText("")
						edit:ClearFocus()
					end)
					row.group = Text(row, "GameFontDisableSmall", "RIGHT", -76)
					resRows[i] = row
				end
				row:SetShown(res[i] ~= nil)
				if res[i] then
					row.key = res[i].key
					row.text:SetText(res[i].label)
					row.group:SetText(res[i].group)
				end
			end
			resCard:ClearAllPoints()
			resCard:SetPoint("TOPLEFT", listCard, "BOTTOMLEFT", 0, -8)
			resCard:SetHeight(#res * ROW + 8)
			y = y + 8 + resCard:GetHeight()
		end
		reset:ClearAllPoints()
		reset:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -(y + 6))
		reset:SetShown(not Hider.IsDefault(owner))
		if reset:IsShown() then y = y + 28 end
		box:SetHeight(y)
		if onSize then onSize() end
	end
	local function Hint() edit.hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
	edit:SetScript("OnEditFocusGained", Hint)
	edit:SetScript("OnEditFocusLost", Hint)
	edit:SetScript("OnTextChanged", function() Hint() Refresh() end)
	edit:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	edit:SetScript("OnEnterPressed", function(self)
		local first = Results()[1]
		if first then Hider.Add(owner, first.key) self:SetText("") end
		self:ClearFocus()
	end)
	local was = Hider.onChange
	Hider.onChange = function(o)
		if was then was(o) end
		if o == owner and box:IsVisible() then Refresh() end
	end
	box.Refresh = Refresh
	box:SetScript("OnShow", Refresh)
	Refresh()
	return box
end

Hider.Register("craft", { "castbar", "profession" }, "Craft Vision")
Hider.Register("teleport", { "castbar", "tooltip" }, "Teleport Vision",
	{ castbar = "teleportVisionHideCast", tooltip = "teleportVisionFadeTooltip" })

end) -- ns.Module

-- Backups of profiles: a few copies of each kept in the saved settings, to
-- go back to. A copy is taken once a day at login when a profile of your own
-- has changed (db.profileBackupsDaily, on unless unticked), and always just
-- before Delete or Reset (and on Save, the saved version it replaces). db.profileBackups[name] is a profile's,
-- newest first, at most db.profileBackupsKeep of them. Each is stored as
-- sharing stores a profile (ns.ProfileForSharing: changes from the
-- defaults), so one from an older version still restores. Restoring adds it
-- as a new profile; the one it came from stays as it is. A deleted profile's
-- go to db.deletedProfiles for DELETED_DAYS, to bring it back.
--
-- Addons can only keep what the game saves for them, so these live in the
-- same saved file as the profiles: written on /reload and logout, and gone
-- with Reset addon.

local _, ns = ...
local L = ns.L

local KEEP_DEFAULT, KEEP_MAX = 10, 20
local DELETED_DAYS = 30
local DAY = 24 * 60 * 60
local DAILY_DELAY = 10 -- seconds after login (out of the way of loading)

local window -- (the Backups window, below)

local function CopyTable(source)
	if type(source) ~= "table" then return source end
	local result = {}
	for k, v in pairs(source) do result[k] = CopyTable(v) end
	return result
end

local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do
		if not Same(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

local function Count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function Version()
	return ns.Version and ns.Version() or "?"
end

function ns.BackupKeep()
	local keep = ns.db and tonumber(ns.db.profileBackupsKeep) or KEEP_DEFAULT
	return math.max(1, math.min(KEEP_MAX, math.floor(keep)))
end

function ns.BackupDaily()
	return not ns.db or ns.db.profileBackupsDaily ~= false
end

-- Every profile's list down to the number kept. (Not while the window's up:
-- its slider dragged down and back up would lose them. As it closes.)
local function TrimAll()
	if window and window:IsShown() then return end
	local keep = ns.BackupKeep()
	for _, list in pairs(ns.db.profileBackups or {}) do
		-- (A Reset to the original makes two at once, the save it let go under what was on: with 1 kept too. B258.)
		local most = list[1] and list[1].pair and math.max(keep, 2) or keep
		for i = #list, most + 1, -1 do list[i] = nil end
	end
end

-- A copy of the profile's settings as they are now (why: "daily", "reset"
-- or "delete"), or of the given ones (as ns.ProfileForSharing has them: "save",
-- the saved version Save replaces). None when they're the same as its newest.
-- pair: made with the one before it, which stays as long as this is the newest.
function ns.BackupProfile(name, why, given, pair)
	local db = ns.db
	if not (db and db.profiles and name and ns.ProfileExists(name)) then return end
	db.profileBackups = db.profileBackups or {}
	local list = db.profileBackups[name] or {}
	local settings = CopyTable(given or ns.ProfileForSharing(name))
	if list[1] and Same(list[1].settings, settings) then return end
	table.insert(list, 1, { time = time(), version = Version(), why = why, settings = settings, pair = pair and list[1] ~= nil or nil,
		note = db.profileNotes and db.profileNotes[name], icon = ns.ProfileIcon(name) })
	db.profileBackups[name] = list
	TrimAll()
	ns.Log("state", "profile backed up (" .. why .. "): " .. name)
end

-- Just before Delete: its last copy, and the lot kept as a deleted profile's.
function ns.BackupDeleted(name)
	ns.BackupProfile(name, "delete")
	local db = ns.db
	local list = db.profileBackups and db.profileBackups[name]
	if not list or not list[1] then return end
	db.profileBackups[name] = nil
	db.deletedProfiles = db.deletedProfiles or {}
	table.insert(db.deletedProfiles, 1, { name = name, time = time(), backups = list })
end

-- After Rename: its backups go with it.
function ns.RenameBackups(old, new)
	local backups = ns.db.profileBackups
	if backups and backups[old] then backups[new], backups[old] = backups[old], nil end
end

-- name, or name with a number after it, whichever is free.
local function FreeName(name)
	local free, n = name, 1
	while ns.FindProfile(free) do
		n = n + 1
		free = name .. " " .. n
	end
	return free
end

-- A backup's settings this version has, of the right kind (as import keeps).
local function Known(settings)
	local known = {}
	-- (A backup from before Heal Vision's Nameplates tab had its own switch: its
	-- old switch onto the tab. Migrations.lua.)
	if ns.MoveHealVisionPlates then ns.MoveHealVisionPlates(settings) end
	-- (And from before the Cooldown Manager's grid: its lines made scenes.)
	if ns.MigrateCooldownLines then ns.MigrateCooldownLines(settings) end
	for k, v in pairs(settings or {}) do
		if ns.KnownProfileSetting(k, v) then known[k] = CopyTable(v) end
	end
	return known
end

-- A backup as a new profile, switched to. Its name: the profile's, with the day.
function ns.RestoreBackup(name, i)
	local list = ns.db.profileBackups and ns.db.profileBackups[name]
	local backup = list and list[i]
	if not backup then return end
	local day = date("%Y-%m-%d", backup.time)
	local new = FreeName(L["%s (%s)"]:format(ns.ProfileLabel(name), day))
	local note = L["Restored from a backup of %s from %s."]:format(ns.ProfileLabel(name), day)
	if ns.AddSharedProfile(new, Known(backup.settings), note, backup.icon) then
		ns.Print(L["backup restored as a new profile: %s"]:format(new))
		return new
	end
end

-- A deleted profile back, as it was when deleted, with its backups.
function ns.RestoreDeleted(i)
	local deleted = ns.db.deletedProfiles
	local entry = deleted and deleted[i]
	local backup = entry and entry.backups and entry.backups[1]
	if not backup then return end
	local new = FreeName(entry.name)
	if ns.AddSharedProfile(new, Known(backup.settings), backup.note, backup.icon) then
		table.remove(deleted, i)
		ns.db.profileBackups = ns.db.profileBackups or {}
		ns.db.profileBackups[new] = entry.backups
		ns.Print(L["profile restored: %s"]:format(new))
		return new
	end
end

-- At login: deleted ones past their time go, and each of your own profiles
-- gets the day's copy if it's changed since its newest.
local function Daily()
	local db = ns.db
	if not (db and db.profiles) then return end
	local deleted = db.deletedProfiles
	if deleted then
		for i = #deleted, 1, -1 do
			if time() - (deleted[i].time or 0) > DELETED_DAYS * DAY then table.remove(deleted, i) end
		end
	end
	TrimAll()
	-- (Your themes too, for the account: StyleThemes.lua.)
	if ns.DailyStyleThemeBackups then ns.DailyStyleThemeBackups(ns.BackupDaily()) end
	if not ns.BackupDaily() then return end
	local today = date("%Y-%m-%d")
	for _, name in ipairs(ns.ProfileNames()) do
		if not ns.IsBuiltinProfile(name) then
			local list = db.profileBackups and db.profileBackups[name]
			local newest = list and list[1]
			if not newest or date("%Y-%m-%d", newest.time) ~= today then
				ns.BackupProfile(name, "daily")
			end
		end
	end
end

local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("PLAYER_LOGIN")
loginFrame:SetScript("OnEvent", function()
	C_Timer.After(DAILY_DELAY, Daily)
end)

-- The Backups window (2026-12-27: the settings pages' look, on the Why
-- window's shell, UI/WhyList.lua): a line per profile that opens to its
-- backups, one at a time, then the deleted ones, then how they're kept under
-- + More. From the Profile page's Backups (all, the one in use open) or a
-- profile's "..." menu (that one open). Your themes' backups are the same
-- window, without + More.
-- Cost: nothing while it's closed. Up: laid out as it opens and at a click,
-- no OnUpdate; its lines are kept and used again.

local WIDTH, PAD, HEAD_H, MAX_H = 480, 16, 52, 650
local INNER = WIDTH - 2 * PAD
local LINE_H, ROW_H, SET_H, CAP_H = 42, 30, 36, 37 -- (a profile, a backup, a setting, "Recently deleted")
local MORE_H, FOOT = 34, 14
local SOFT, GRAY = { 0.78, 0.78, 0.78 }, { 0.565, 0.565, 0.585 }
local WHY = { reset = "Before reset", delete = "Before delete", save = "Before save" } -- (the daily ones say nothing)

local function When(t)
	local day = date("%Y-%m-%d", t)
	local clock = date("%H:%M", t)
	if day == date("%Y-%m-%d") then return L["Today, %s"]:format(clock) end
	if day == date("%Y-%m-%d", time() - DAY) then return L["Yesterday, %s"]:format(clock) end
	return day .. ", " .. clock
end

-- What's listed: { key, name, icon, backups, settings(backup), restore(i),
-- says } each, says being the tooltip of one with no backups; then the
-- deleted: { name, icon, time, days, restore() }.
local function Profiles()
	local db, list, gone = ns.db, {}, {}
	for _, name in ipairs(ns.ProfileNames()) do
		local backups = db.profileBackups and db.profileBackups[name] or {}
		if #backups > 0 or name == window.asked then
			list[#list + 1] = { key = name, name = ns.ProfileLabel(name), icon = ns.ProfileIcon(name), backups = backups,
				settings = function(backup) return backup.settings end,
				restore = function(i) return ns.RestoreBackup(name, i) end,
				says = ns.IsBuiltinProfile(name) and L["None yet. A built-in profile is backed up just before Reset."]
					or L["None yet. One's taken the first day this profile changes, and just before Delete."] }
		end
	end
	for i, entry in ipairs(db.deletedProfiles or {}) do
		gone[i] = { list = db.deletedProfiles, which = entry, name = entry.name, icon = entry.backups and entry.backups[1] and entry.backups[1].icon
			or ns.HOVER_GROUP_ICONS[1], time = entry.time or 0, days = DELETED_DAYS,
			restore = ns.RestoreDeleted }
	end
	return list, gone
end
local function Themes()
	local list, gone = {}, {}
	local mine, deleted = ns.StyleThemeBackups()
	local function Restored(key, why)
		if key then
			if window.onRestored then window.onRestored(key) end
		elseif why then
			ns.Print(why)
		end
		return key
	end
	for _, theme in ipairs(mine) do
		if #theme.backups > 0 or theme.key == window.asked then
			list[#list + 1] = { key = theme.key, name = theme.name, backups = theme.backups,
				settings = function(backup) return backup.theme and backup.theme.settings end,
				restore = function(i) return Restored(ns.RestoreStyleThemeBackup(theme.key, i)) end,
				says = L["None yet. One's taken the first day this theme changes, and just before Save changes and Delete."] }
		end
	end
	for i, entry in ipairs(deleted) do
		gone[i] = { list = deleted, which = entry, name = entry.name or "?", time = entry.time or 0, days = ns.STYLE_THEME_DELETED_DAYS or 30,
			restore = function(at) return Restored(ns.RestoreDeletedStyleTheme(at)) end }
	end
	return list, gone
end

local Fill -- (below)

-- A tooltip: words (or a function giving them) and, in gray, what's less asked for.
local function Tip(frame)
	if not frame.tip then return end
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	GameTooltip:SetText(frame.tip, 1, 1, 1, 1, true)
	if frame.tipMore then GameTooltip:AddLine(frame.tipMore, GRAY[1], GRAY[2], GRAY[3], true) end
	GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

-- Words in the room they have: smaller first, then cut with "...".
local function Fit(text, room, font)
	text:SetFontObject(font)
	text:SetWidth(0)
	if text:GetStringWidth() <= room then return end
	text:SetFontObject("GameFontHighlightSmall")
	if text:GetStringWidth() > room then text:SetWidth(room) end
end

-- A line you can click: lit under the mouse, its Restore (if it has one) gold.
local function Button(parent, height)
	local D = ns.whyDraw
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(INNER - 2, height)
	row.over = D.Flat(row, 1, 1, 1, 0.04)
	row.over:Hide()
	row.name = D.Text(row, "GameFontHighlight")
	row.value = D.Text(row, "GameFontHighlightSmall", "RIGHT")
	row.value:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	row.restore = D.Text(row, "GameFontHighlight", "RIGHT")
	row.restore:SetPoint("RIGHT", -14, 0)
	row.restore:SetText(L["Restore"])
	row.restore:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	row:SetScript("OnEnter", function(self)
		self.over:SetShown(self.click ~= nil)
		self.restore:SetTextColor(1, 0.82, 0)
		if self.soft then self.name:SetTextColor(1, 1, 1) end
		Tip(self)
	end)
	row:SetScript("OnLeave", function(self)
		self.over:Hide()
		self.restore:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
		if self.soft then self.name:SetTextColor(SOFT[1], SOFT[2], SOFT[3]) end
		HideTip()
	end)
	row:SetScript("OnClick", function(self)
		HideTip()
		if self.click then self.click() end
	end)
	return row
end
-- (Its place in list as it's clicked, not as it was drawn: one made or deleted since moves the others. B237.)
local function Restore(restore, list, which)
	return function()
		for i, each in ipairs(list) do
			if each == which then
				if restore(i) then window:Hide() end
				return
			end
		end
	end
end

-- A profile's line (or a theme's, or a deleted one's), the i-th of its card.
local function Line(card, i, info, y)
	local line = card.lines[i]
	if not line then
		line = Button(card, LINE_H)
		line.hair = ns.whyDraw.Hair(line)
		line.icon = line:CreateTexture(nil, "ARTWORK")
		line.icon:SetSize(28, 28)
		line.icon:SetPoint("LEFT", 12, 0)
		line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		if ns.FlatStyle and ns.FlatStyle.Rounded then ns.FlatStyle.Rounded(line, line.icon) end
		line.chev = ns.whyDraw.Text(line, "GameFontNormal", "RIGHT")
		line.chev:SetPoint("RIGHT", -14, 0)
		card.lines[i] = line
	end
	line:SetPoint("TOPLEFT", 1, -y)
	line.hair:SetShown(i > 1)
	line.icon:SetShown(info.icon ~= nil)
	if info.icon then line.icon:SetTexture(info.icon) end
	line.name:SetPoint("LEFT", info.icon and 52 or 12, 0)
	line:Show()
	return line
end

-- The i-th backup shown.
local function Row(i, item, n, y)
	local row = window.rows[i]
	if not row then
		row = Button(window.card, ROW_H)
		row.soft = true
		row.name:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
		row.value:SetPoint("RIGHT", row.restore, "LEFT", -16, 0)
		window.rows[i] = row
	end
	local backup = item.backups[n]
	row:SetPoint("TOPLEFT", 1, -y)
	row.name:SetPoint("LEFT", item.icon and 52 or 28, 0)
	row.name:SetText(When(backup.time))
	row.value:SetText(WHY[backup.why] and L[WHY[backup.why]] or "")
	Fit(row.value, INNER - (item.icon and 52 or 28) - 46 - row.name:GetStringWidth() - row.restore:GetStringWidth(),
		"GameFontHighlightSmall")
	row.value:SetTextColor(GRAY[1], GRAY[2], GRAY[3]) -- (a font given brings its own color)
	row.tip = (window.themes and L["Adds it as a new theme and uses it. %s stays as it is."]
		or L["Adds it as a new profile and switches to it. %s stays as it is."]):format(item.name)
	row.tipMore = L["Version %s, %d settings changed"]:format(backup.version or "?", Count(item.settings(backup) or {}))
	row.click = Restore(item.restore, item.backups, backup)
	row:Show()
end

local function CreateWindow()
	local D, C = ns.whyDraw, ns.CardColors()
	window = D.Shell("CinematicBackupsWindow", "", WIDTH, MAX_H)
	window:SetFrameStrata("DIALOG")
	window:ClearAllPoints()
	window:SetPoint("TOP", 0, -120) -- (it grows down)
	window.title:SetPoint("TOPRIGHT", -84, -17)
	-- (Its Pop out button is a line of the "..." menu, as the CQL window's.)
	local dock = ns.DockBeside(window, "backups")
	dock:Hide()
	local dots = CreateFrame("Button", nil, window)
	dots:SetSize(28, 28)
	dots:SetPoint("RIGHT", window.close, "LEFT", -2, 0)
	dots.text = D.Text(dots, "GameFontHighlightLarge", "CENTER")
	dots.text:SetPoint("CENTER", 0, 4)
	dots.text:SetText("...")
	dots.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	dots:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	dots:SetScript("OnLeave", function(self) self.text:SetTextColor(SOFT[1], SOFT[2], SOFT[3]) end)
	dots:SetScript("OnClick", function(self)
		ns.ContextMenu(self, function(_, root)
			root:CreateButton(dock:GetText() or L["Pop out"], function() dock:GetScript("OnClick")(dock) end)
		end)
	end)
	window.dots = dots
	-- (The number kept, once you're done with it. Hidden with the whole screen it's still up: not yet.)
	window:HookScript("OnHide", function(self)
		HideTip()
		if ns.db and not self:IsShown() then TrimAll() end
	end)

	local scroll = D.Scroll(window)
	scroll:SetPoint("TOPLEFT", PAD, -HEAD_H)
	local list = CreateFrame("Frame", nil, scroll)
	list:SetSize(INNER, 1)
	scroll:SetScrollChild(list)
	window.scroll, window.list, window.rows = scroll, list, {}
	local function Card(parent)
		local card = CreateFrame("Frame", nil, parent)
		card:SetWidth(INNER)
		ns.CardBox(card, C.RAISED, C.EDGE, 10)
		card.lines = {}
		return card
	end
	window.card, window.gone = Card(list), Card(list)
	window.card:SetPoint("TOPLEFT")
	window.goneTitle = D.Text(list, "GameFontHighlightSmall")
	window.goneTitle:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	window.goneTitle:SetText(L["Recently deleted"])
	window.goneTitle:SetPoint("BOTTOMLEFT", window.gone, "TOPLEFT", 4, 5)
	-- None at all: said on the card, when they're taken on its tooltip.
	local empty = CreateFrame("Frame", nil, window.card)
	empty:SetPoint("TOPLEFT", 0, -4)
	empty:SetSize(INNER, SET_H)
	empty.text = D.Text(empty, "GameFontHighlight")
	empty.text:SetPoint("LEFT", 12, 0)
	empty.text:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	empty.text:SetText(L["No backups yet"])
	empty:EnableMouse(true)
	empty:SetScript("OnEnter", Tip)
	empty:SetScript("OnLeave", HideTip)
	window.empty = empty

	-- + More: how they're kept.
	local more = CreateFrame("Button", nil, window)
	more:SetSize(160, 24)
	more:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 2, -10)
	more.text = D.Text(more, "GameFontNormal")
	more.text:SetPoint("LEFT", 2, 0)
	more:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
	more:SetScript("OnLeave", function(self) self.text:SetTextColor(1, 0.82, 0) end)
	more:SetScript("OnClick", function()
		window.moreOpen = not window.moreOpen
		Fill()
	end)
	local set = Card(window)
	set:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 0, -MORE_H - 8)
	set:SetHeight(2 * SET_H + 8)
	window.more, window.set = more, set
	local function Setting(i, words, room)
		local row = CreateFrame("Frame", nil, set)
		row:SetSize(INNER, SET_H)
		row:SetPoint("TOPLEFT", 0, -4 - (i - 1) * SET_H)
		if i > 1 then D.Hair(row) end
		row.text = D.Text(row, "GameFontHighlight")
		row.text:SetPoint("LEFT", 12, 0)
		row.text:SetText(words)
		Fit(row.text, room, "GameFontHighlight")
		return row
	end
	local daily = D.Switch(Setting(1, L["Back up daily"], INNER - 80), function(self)
		ns.db.profileBackupsDaily = not ns.BackupDaily()
		ns.PaintSwitchLook(self, ns.BackupDaily())
	end)
	daily:SetPoint("RIGHT", -14, 0)
	daily.tip = L["Once a day, when a profile has changed. Save, Reset and Delete always back up first."]
	daily:SetScript("OnEnter", Tip)
	daily:SetScript("OnLeave", HideTip)
	window.daily = daily

	local row = Setting(2, L["Keep per profile"], 128)
	local ok, keep = pcall(CreateFrame, "Slider", "CinematicBackupsKeep", row, "OptionsSliderTemplate")
	if not ok then
		keep = CreateFrame("Slider", "CinematicBackupsKeep", row)
		keep:SetOrientation("HORIZONTAL")
		keep:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	end
	for _, suffix in ipairs({ "Low", "High", "Text" }) do
		local fs = keep[suffix] or _G["CinematicBackupsKeep" .. suffix]
		if fs then fs:Hide() end
	end
	keep:SetSize(180, 16)
	keep:SetPoint("LEFT", 150, 0)
	keep:SetMinMaxValues(1, KEEP_MAX)
	keep:SetValueStep(1)
	if keep.SetObeyStepOnDrag then keep:SetObeyStepOnDrag(true) end
	ns.SkinSlider(keep)
	keep.number = D.Text(row, "GameFontNormal")
	keep.number:SetPoint("LEFT", keep, "RIGHT", 14, 0)
	-- (Only the number: what's over it goes as the window closes, TrimAll.)
	keep:SetScript("OnValueChanged", function(self, value)
		value = math.floor(value + 0.5)
		self.number:SetText(tostring(value))
		if not window.refreshing then ns.db.profileBackupsKeep = value end
	end)
	keep.tip = L["The oldest go first, once you close this window."]
	keep:SetScript("OnEnter", Tip)
	keep:SetScript("OnLeave", HideTip)
	window.keep = keep
end

-- The window as it is now, as tall as what's in it. reveal: the open line
-- brought into view.
function Fill(reveal)
	local list, gone = (window.themes and Themes or Profiles)()
	window.title:SetText(window.themes and L["Theme backups"] or L["Backups"])
	if window.fresh and #list == 1 then window.open = list[1].key end -- (the only one: open)
	window.fresh = nil
	local y, n, top, bottom = 4, 0, 0, 0
	for i, item in ipairs(list) do
		local line, has = Line(window.card, i, item, y), #item.backups > 0
		local open = has and item.key == window.open
		if open then top = y - 4 end
		line.key = item.key
		line.restore:Hide()
		line.chev:SetShown(has)
		line.chev:SetText(open and "v" or ">")
		line.value:SetPoint("RIGHT", has and -36 or -14, 0)
		line.value:SetText(open and "" or has and When(item.backups[1].time) or L["No backups yet"])
		line.name:SetText(item.name)
		Fit(line.name, INNER - (item.icon and 52 or 12) - 52 - line.value:GetStringWidth(), "GameFontHighlight")
		line.tip = not has and item.says or nil
		line.click = has and function()
			window.open = not open and item.key or nil
			Fill(true)
		end or nil
		y = y + LINE_H
		if open then
			for b = 1, #item.backups do
				n = n + 1
				Row(n, item, b, y)
				y = y + ROW_H
			end
			y = y + 6
			bottom = y
		end
	end
	for i = #list + 1, #window.card.lines do window.card.lines[i]:Hide() end
	for i = n + 1, #window.rows do window.rows[i]:Hide() end
	window.empty:SetShown(#list == 0)
	if #list == 0 then
		window.empty.tip = window.themes
			and L["None yet. Your own themes are backed up the first day they change, and just before Save changes and Delete."]
			or L["None yet. Your own profiles are backed up the first day they change, and just before Delete; " ..
				"built-in ones just before Reset."]
		y = y + SET_H
	end
	y = y + 4
	window.card:SetHeight(y)

	window.gone:SetShown(#gone > 0)
	window.goneTitle:SetShown(#gone > 0)
	if #gone > 0 then
		window.gone:SetPoint("TOPLEFT", 0, -y - CAP_H)
		for i, entry in ipairs(gone) do
			local line = Line(window.gone, i, entry, 4 + (i - 1) * LINE_H)
			local till = entry.time + entry.days * DAY
			local left = math.max(1, math.ceil((till - time()) / DAY))
			line.chev:Hide()
			line.value:SetPoint("RIGHT", line.restore, "LEFT", -16, 0)
			line.value:SetText(left == 1 and L["1 day left"] or L["%d days left"]:format(left))
			line.name:SetText(entry.name)
			Fit(line.name, INNER - (entry.icon and 52 or 12) - 46 - line.value:GetStringWidth()
				- line.restore:GetStringWidth(), "GameFontHighlight")
			line.tip = L["Brings it back with its backups."]
			line.tipMore = L["Deleted %s, kept until %s"]:format(date("%Y-%m-%d", entry.time), date("%Y-%m-%d", till))
			line.click = Restore(entry.restore, entry.list, entry.which)
		end
		local tall = #gone * LINE_H + 8
		window.gone:SetHeight(tall)
		y = y + CAP_H + tall
	end
	for i = #gone + 1, #window.gone.lines do window.gone.lines[i]:Hide() end

	local foot = FOOT
	window.more:SetShown(not window.themes)
	window.set:SetShown(not window.themes and window.moreOpen or false)
	if not window.themes then
		window.more.text:SetText((window.moreOpen and "- " or "+ ") .. L["More"])
		foot = foot + MORE_H + (window.moreOpen and 8 + window.set:GetHeight() or 0)
	end
	local view = math.min(y, MAX_H - HEAD_H - foot)
	local scroll = window.scroll
	window.list:SetHeight(y)
	scroll:SetSize(INNER, view)
	window:SetHeight(HEAD_H + view + foot)
	if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
	local at = scroll:GetVerticalScroll() or 0
	if reveal and bottom > 0 and (top < at or bottom > at + view) then at = top end
	scroll:SetVerticalScroll(math.max(0, math.min(at, y - view)))
end

-- Opened afresh: asked, the one whose backups they are (listed even with none yet); now: else, the one in use.
local function Open(themes, asked, now)
	if not window then CreateWindow() end
	window.themes, window.asked, window.open, window.moreOpen = themes, asked, asked or now, false
	window.fresh = true
	window.refreshing = true
	window.keep:SetValue(ns.BackupKeep())
	window.keep.number:SetText(tostring(ns.BackupKeep()))
	window.refreshing = nil
	ns.PaintSwitchLook(window.daily, ns.BackupDaily())
	window.scroll:SetVerticalScroll(0)
	Fill(true)
	window:Show()
end

-- Your themes' backups: key, one's (the one in use if none); onRestored(key): a
-- backup brought back as that new theme (the Themes tab uses it).
function ns.ShowStyleThemeBackups(key, onRestored)
	if not ns.db or not ns.StyleThemeBackups then return end
	Open(true, key, ns.GetDB().styleTheme)
	window.onRestored = onRestored
end

-- name: whose (the one in use if none).
function ns.ShowBackups(name)
	if not ns.db then return end
	Open(false, name, ns.ActiveProfile())
end

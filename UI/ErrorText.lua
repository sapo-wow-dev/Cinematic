-- The game's error text at the top of the screen (UIErrorsFrame: red errors,
-- and the yellow quest progress lines on the same frame), 2026-12-11.
-- When it shows: in CineMode its Show in row (errors, Menus & Info,
-- Frames.lua; Always ticked to start with); outside CineMode, Hide error
-- text outside CineMode with its two ticks, on this file's page (Error
-- Messages, the Menus & Info icon's third tab, handleErrors: the HUD or
-- Menus & Info off, it's off too). Quality of Life's two boxes till
-- then (Migrations.lua's ns.ErrorBoxesToRow).
-- And which errors never show (hideErrorTypes), CineMode or not, with the
-- game's own switch for a kind of message, UIErrorsFrame:SetMessageTypeEnabled:
-- its line, sound and voice all go (rule forever.uierrors.message-type-switch).
-- Most spell errors share one kind, ERR_SPELL_FAILED_S, whose text is only
-- "%s" ("Can't do that while moving", "Target needs to be in front of you.",
-- recorded, rule forever.uierrors.spell-failed-shared): those are told apart
-- by their words. With one of them hidden the kind is switched off, and the
-- others are handed back to the game's own TryDisplayMessage one at a time.
-- Saved by the game's names (ERR_OUT_OF_RAGE, SPELL_FAILED_MOVING): the same
-- in every language, and kept when a patch renumbers the kinds.
-- Cost: one handler call an error (no garbage for one seen last); the rest
-- only as the settings change. Finding the game's spell error texts (34 ms)
-- once a session, and only with a hidden error that has a blank or as the
-- page needs its full list (2 ms more, 227 KB): the first search, or an error
-- seen or hidden that isn't a common one.

local _, ns = ...
local L = ns.L
local DEFAULTS = ns.DEFAULTS

DEFAULTS.errorsHideOutside = false        -- hide it outside CineMode too
DEFAULTS.errorsOutsideInCombat = true     -- ...in fights (and the Calm Timer after)
DEFAULTS.errorsOutsideOutOfCombat = true  -- ...and out of them
DEFAULTS.hideErrorTypes = ""              -- the errors that never show: the game's names, with commas
ns.SetPageMaster({ "errorsHideOutside", "hideErrorTypes" }, "handleErrors") -- (handleErrors: Frames.lua's SHOW_IN_CHILDREN)
ns.SetPageMaster({ "errorsOutsideInCombat", "errorsOutsideOutOfCombat" }, "errorsHideOutside")

local ErrorText = {}
ns.ErrorText = ErrorText
local SHARED = "ERR_SPELL_FAILED_S"
local RECENT_MAX = 20

local function Plain(value, kind)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	return type(value) == kind and value or nil
end
local function Words(name) return Plain(_G[name], "string") end
local function HiddenList()
	return type(_G.BLACK_LISTED_MESSAGE_TYPES) == "table" and _G.BLACK_LISTED_MESSAGE_TYPES or nil
end
local function CanSwitch()
	local frame = UIErrorsFrame
	return frame and frame.SetMessageTypeEnabled and HiddenList() and true or false
end
ErrorText.CanSwitch = CanSwitch

-- A kind's number, by its name (nil: this client hasn't it).
local function IdOf(name) return Plain(_G["LE_GAME_" .. name], "number") end

-- The names in the setting, as a set. (Kept till the text changes.)
local setText, set
local function HiddenSet()
	local text = ns.db and ns.db.hideErrorTypes or ""
	if text ~= setText then
		setText, set = text, {}
		for name in text:gmatch("[%u%d_]+") do set[name] = true end
	end
	return set
end

-- Switching kinds off and back. others[id]: whether it was off without us
-- (the game's own list, another addon), put back as that. Their own calls
-- meanwhile are noted (and one we hide stays hidden).
local ours, others, busy, hooked = {}, {}, false, false
-- The shared kind's words that never show, as picked, and those in use: nil
-- while none is, or while the kind is off without us too (someone wants none
-- of them, so none come back). Its number.
local pickedWords, hiddenWords, sharedId
local function WordsInUse()
	hiddenWords = pickedWords and not others[sharedId] and pickedWords or nil
end
local function Switch(id, enabled)
	busy = true
	pcall(UIErrorsFrame.SetMessageTypeEnabled, UIErrorsFrame, id, enabled)
	busy = false
end
local function Hide(id)
	if ours[id] then return end
	if not hooked then
		hooked = true
		hooksecurefunc(UIErrorsFrame, "SetMessageTypeEnabled", function(_, kind, enabled)
			if busy or kind == nil or not ours[kind] then return end
			others[kind] = not enabled
			if enabled then Switch(kind, false) end
			if kind == sharedId then WordsInUse() end
		end)
	end
	others[id] = HiddenList()[id] and true or false
	ours[id] = true
	Switch(id, false)
end
local function PutBack(id)
	if not ours[id] then return end
	ours[id] = nil
	if not others[id] then Switch(id, true) end
	others[id] = nil
end

local sharedSecret = false -- (a number or words came secret once: its words are left alone this session)

-- The game's own spell error texts, read once: exact[words], and blanks,
-- those with something to fill in ("Missing reagent: %s") as patterns, most
-- words of their own first. (Which of them the game sends as the shared kind
-- isn't known.) One with hardly a word of its own ("%s", "%s: %s") is in
-- neither: its pattern would take every line.
local exact, blanks
local function Literal(words)
	return (words:gsub("|4[^;]*;", ""):gsub("|%d%-%d%(%%%d?%$?s%)", ""):gsub("%%%d?%$?[%d%.]*[sdif]", ""))
end
local function Letters(words)
	local _, count = Literal(words):gsub("[%a\128-\255]", "")
	return count
end
-- spellNames: their names and words, kept for the page's list (ErrorText.All):
-- finding them among all the game's globals is the cost, 34 ms (q817d), so once.
local spellNames
local function SpellTexts()
	if exact then return end
	exact, blanks, spellNames = {}, {}, {}
	for name, words in pairs(_G) do
		if type(name) == "string" and name:find("^SPELL_FAILED_") and Plain(words, "string") then spellNames[name] = words end
	end
	for _, words in pairs(spellNames) do
		if not exact[words] then
			local own = Literal(words)
			if own == words then
				if words ~= "" then exact[words] = true end
			elseif Letters(words) >= 4 then
				exact[words] = true
				-- (Every blank to one odd byte, the rest escaped, the byte to "anything".)
				local pattern = words:gsub("|4[^;]*;", "\1"):gsub("|%d%-%d%(%%%d?%$?s%)", "\1")
					:gsub("%%%d?%$?[%d%.]*[sdif]", "\1"):gsub("%%%%", "%%"):gsub("%p", "%%%0"):gsub("\1", ".+")
				blanks[#blanks + 1] = { words = words, pattern = "^" .. pattern .. "$", size = #own }
			end
		end
	end
	table.sort(blanks, function(a, b)
		if a.size ~= b.size then return a.size > b.size end
		return a.words < b.words
	end)
end
-- Which of those texts a line is: itself, or the one with blanks it fills
-- in, the closest. (The last line's answer kept: the same error comes again
-- and again.)
local lastLine, lastWords
local function TextOf(line)
	if line == lastLine then return lastWords end
	SpellTexts()
	local found = exact[line] and line or nil
	for i = 1, found and 0 or #blanks do
		if line:find(blanks[i].pattern) then found = blanks[i].words break end
	end
	lastLine, lastWords = line, found
	return found
end
ErrorText.TextOf = TextOf -- (tests)

local hasBlank = false -- (one of the hidden ones has a blank: lines not found as they are get matched)
local applied = ""
local function Apply(text)
	applied = text
	local want, words = {}, nil
	hasBlank = false
	if text ~= "" then
		sharedId = IdOf(SHARED)
		for name in pairs(HiddenSet()) do
			if name:find("^ERR_") then
				local id = name ~= SHARED and IdOf(name)
				if id then want[id] = true end
			else
				local line = Words(name)
				if line and sharedId and not sharedSecret then
					words = words or {}
					words[line] = true
					if Literal(line) ~= line then hasBlank = true end
				end
			end
		end
	end
	-- (The game's texts read now, once a session, not at the first error after:
	-- as one with a blank is ticked or a profile with one is picked, else in
	-- the first settings pass after login or a /reload. In a fight only if
	-- that itself happens in one.)
	if hasBlank then SpellTexts() end
	if words then want[sharedId] = true end
	for id in pairs(ours) do
		if not want[id] then PutBack(id) end
	end
	for id in pairs(want) do Hide(id) end
	pickedWords = words
	WordsInUse()
end

-- From ns.UpdateCVars's pass (Effects.lua): the frame hidden or put back,
-- and the hidden errors as the settings say now (a text compare while
-- nothing's changed).
-- (Always ticked, no rule: not asked further, most players.)
local function FrameHidden(cinematic, fighting)
	if not ns.db.enabled then return false end
	if cinematic then
		return ns.PageOn("showInInterface") and not ns.AlwaysTickOn("errors") and not ns.RowOnNow("errors", nil, true)
	end
	return ns.Setting(fighting and "errorsOutsideInCombat" or "errorsOutsideOutOfCombat")
end
function ErrorText.Update(cinematic, fighting)
	local frame = UIErrorsFrame
	if not frame then return end
	-- (1 written back only if we hid it: each pass wrote 1 over whatever
	-- another addon set. Audit 2026-11-25.)
	if FrameHidden(cinematic, fighting) then
		frame:SetAlpha(0)
		ns.errorsHiddenByUs = true
	elseif ns.errorsHiddenByUs then
		frame:SetAlpha(1)
		ns.errorsHiddenByUs = nil
	end
	local text = ns.db.enabled and ns.Setting("hideErrorTypes") or ""
	if text ~= applied and CanSwitch() then Apply(text) end
end

-- The errors seen since login, newest first: { key, id, text }, key the
-- kind's number, or the words for the shared kind.
local recent = {}
ErrorText.recent = recent
local function Note(id, text)
	local key = id == sharedId and text or id
	if recent[1] and recent[1].key == key then return end
	for i = 2, #recent do
		if recent[i].key == key then
			table.insert(recent, 1, table.remove(recent, i))
			if ErrorText.onSeen then ErrorText.onSeen() end
			return
		end
	end
	table.insert(recent, 1, { key = key, id = id, text = text })
	recent[RECENT_MAX + 1] = nil
	if ErrorText.onSeen then ErrorText.onSeen() end
end

-- One of the shared kind that isn't hidden: the game's own way to show it
-- (its line, flash and sound), the kind switched on for just that call.
-- (Not with /uierrorsoff typed: the game hears no errors then.)
local function HandBack(message)
	local frame = UIErrorsFrame
	if not frame:IsEventRegistered("UI_ERROR_MESSAGE") then return end
	Switch(sharedId, true)
	pcall(frame.TryDisplayMessage, frame, sharedId, message, _G.RED_FONT_COLOR:GetRGB())
	Switch(sharedId, false)
end

local function OnError(_, _, id, message)
	id = Plain(id, "number")
	if not id then
		-- (Which kind can't be told: none of the shared kind may be lost.)
		if hiddenWords then
			sharedSecret = true
			Apply(applied)
		end
		return
	end
	local text = Plain(message, "string")
	if hiddenWords and id == sharedId then
		if not text then
			-- (Words that can't be read: this one handed back, none after it dropped.)
			HandBack(message)
			sharedSecret = true
			Apply(applied)
			return
		end
		if not (hiddenWords[text] or hasBlank and hiddenWords[TextOf(text) or ""]) then HandBack(message) end
	end
	if text then Note(id, text) end
end
ErrorText.OnError = OnError -- (tests)
local listener = CreateFrame("Frame")
listener:RegisterEvent("UI_ERROR_MESSAGE")
listener:SetScript("OnEvent", OnError)
sharedId = IdOf(SHARED)

-- The page's lines. An entry: its names and its words as shown.

-- Words with nothing to fill in: "Requires %s" as "Requires ...".
local function Shown(words)
	return (words:gsub("%%%d?%$?[%d%.]*[sdif]", "..."):gsub("|%d%-?%d?%(%.%.%.%)", "..."))
end
-- Two lines the same but for capitals or the dot at the end: one entry.
local function Same(words) return (words:lower():gsub("[%.!%s]+$", "")) end

-- The common ones, at the top. (A name this client lacks is skipped.)
local COMMON = {
	{ "ERR_SPELL_OUT_OF_RANGE", "ERR_OUT_OF_RANGE", "SPELL_FAILED_OUT_OF_RANGE" },
	{ "SPELL_FAILED_LINE_OF_SIGHT" },
	{ "ERR_OUT_OF_MANA" }, { "ERR_OUT_OF_RAGE" }, { "ERR_OUT_OF_ENERGY" },
	{ "ERR_ABILITY_COOLDOWN", "ERR_SPELL_COOLDOWN" },
	{ "ERR_SPELL_FAILED_ANOTHER_IN_PROGRESS", "SPELL_FAILED_SPELL_IN_PROGRESS" },
	{ "ERR_GENERIC_NO_TARGET" },
	{ "ERR_BADATTACKFACING", "SPELL_FAILED_UNIT_NOT_INFRONT" },
	{ "ERR_BADATTACKPOS" },
	{ "ERR_NOT_WHILE_MOVING", "SPELL_FAILED_MOVING" },
	{ "ERR_INV_FULL" },
}
local function Entry(names)
	local parts, seen = {}, {}
	for _, name in ipairs(names) do
		local words = Words(name)
		if words and not seen[Same(words)] then
			seen[Same(words)] = true
			parts[#parts + 1] = Shown(words)
		end
	end
	return parts[1] and { names = names, text = table.concat(parts, " / ") } or nil
end
local common, commonOf -- (the entries, made once; a name's entry)
function ErrorText.Common()
	if common then return common end
	common, commonOf = {}, {}
	for _, names in ipairs(COMMON) do
		local entry = Entry(names)
		if entry then
			common[#common + 1] = entry
			for _, name in ipairs(names) do commonOf[name] = entry end
		end
	end
	return common
end

-- Every error the game names, same words as one entry, made once: sorted,
-- each with .find (lower case); all.byName: a name's entry; all.byWords: a
-- shared line's. (Its info lines too, "Quest accepted": the same frame.)
local all
function ErrorText.All()
	if all then return all end
	all = { byName = {}, byWords = {} }
	local bySame = {}
	local function Add(name, words)
		if not words or words == "" or not words:gsub("%%%d?%$?[sd]", ""):find("%a") and not words:find("[\128-\255]") then return end
		-- (As shown: two texts apart only in the kind of blank are one line.)
		local same = Same(Shown(words))
		local entry = bySame[same]
		if not entry then
			entry = { names = {}, text = Shown(words) }
			entry.find = entry.text:lower()
			bySame[same] = entry
			all[#all + 1] = entry
		end
		entry.names[#entry.names + 1] = name
		all.byName[name] = entry
		return entry
	end
	local misses, id = 0, 1
	while GetGameMessageInfo and misses < 50 and id < 5000 do
		local ok, name = pcall(GetGameMessageInfo, id)
		name = ok and Plain(name, "string") or nil
		if name then
			misses = 0
			if IdOf(name) then Add(name, Words(name)) end
		else
			misses = misses + 1
		end
		id = id + 1
	end
	SpellTexts()
	for name, words in pairs(spellNames) do
		if Literal(words) == words or Letters(words) >= 4 then -- (as SpellTexts)
			local entry = Add(name, words)
			if entry then all.byWords[words] = entry end
		end
	end
	table.sort(all, function(a, b) return a.text < b.text end)
	return all
end

-- An entry's state: "on" (hidden by us), "game" (off already, by the game or
-- another addon, nothing of it left to hide) or nil.
function ErrorText.State(entry)
	local hidden, list = HiddenSet(), HiddenList()
	local found, allOurs, allOff = false, true, true
	for _, name in ipairs(entry.names) do
		if Words(name) then
			found = true
			if not hidden[name] then allOurs = false end
			local id = name:find("^ERR_") and IdOf(name)
			if not (id and list and list[id] and (not ours[id] or others[id])) then allOff = false end
		end
	end
	if not found then return nil end
	return allOurs and "on" or allOff and "game" or nil
end
function ErrorText.SetHidden(entry, hide)
	local now = {}
	for name in pairs(HiddenSet()) do now[name] = true end
	for _, name in ipairs(entry.names) do now[name] = hide or nil end
	local names = {}
	for name in pairs(now) do names[#names + 1] = name end
	table.sort(names)
	ns.GetDB().hideErrorTypes = table.concat(names, ",")
	if ns.db.enabled and CanSwitch() then Apply(ns.Setting("hideErrorTypes") or "") end
end

-- The errors seen and the ones hidden that aren't in the common list.
function ErrorText.Others()
	local seenList, hiddenList, taken = {}, {}, {}
	for _, names in ipairs(COMMON) do
		for _, name in ipairs(names) do taken[name] = true end
	end
	local picked = HiddenSet()
	if not recent[1] and next(picked) == nil then return seenList, hiddenList end
	local full
	local function Take(list, entry)
		if not entry then return end
		for _, name in ipairs(entry.names) do
			if taken[name] then return end
		end
		for _, name in ipairs(entry.names) do taken[name] = true end
		list[#list + 1] = entry
	end
	for _, each in ipairs(recent) do
		full = full or ErrorText.All()
		local ok, name = pcall(GetGameMessageInfo, each.id)
		Take(seenList, each.id == sharedId and full.byWords[TextOf(each.text) or ""] or ok and full.byName[Plain(name, "string") or ""])
	end
	for name in pairs(HiddenSet()) do
		if not taken[name] then
			full = full or ErrorText.All()
			Take(hiddenList, full.byName[name])
		end
	end
	table.sort(hiddenList, function(a, b) return a.text < b.text end)
	return seenList, hiddenList
end

local FOUND_MAX = 15
-- The entries with every word typed in them, FOUND_MAX at most, and how many in all.
-- (One of the common ones: that entry itself, so both lines tick together.)
function ErrorText.Find(typed)
	local words, found, count, listed = {}, {}, 0, {}
	ErrorText.Common()
	for word in typed:lower():gmatch("%S+") do words[#words + 1] = word end
	if not words[1] then return found, 0 end
	for _, entry in ipairs(ErrorText.All()) do
		local match = true
		for _, word in ipairs(words) do
			if not entry.find:find(word, 1, true) then match = false break end
		end
		for _, name in ipairs(match and entry.names or {}) do
			if commonOf[name] then entry = commonOf[name] break end
		end
		if match and not listed[entry] then
			listed[entry] = true
			count = count + 1
			if count <= FOUND_MAX then found[count] = entry end
		end
	end
	return found, count
end

-- DaylightUI's Quality of Life part, with its Error text in Daylight UI style
-- on (as it starts): it takes every kind off the game's frame and draws them
-- on one of its own, sound and all, so nothing here reaches them (read in its
-- ErrorText.lua and Core.lua, both clients). Asked of its own answer for who
-- shows a kind: one is enough, and one we hid ourselves says "game".
local ASK = { "ERR_INV_FULL", "ERR_NO_ATTACK_TARGET", "ERR_SPELL_FAILED_S" }
function ErrorText.DrawnByDaylight()
	if not (ns.AddonUp and ns.AddonUp("DaylightUI_QoL")) then return false end
	local owner = type(_G.DaylightUI) == "table" and _G.DaylightUI.MessageTypeOwner
	if type(owner) ~= "function" then return false end
	for _, name in ipairs(ASK) do
		local id = IdOf(name)
		local ok, who = pcall(owner, id)
		if id and ok and who == "errortext" then return true end
	end
	return false
end

-- The page, the Menus & Info icon's third tab.
function ns.CreateErrorTextPage(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Error Messages"])
	local tabs = ns.PageTabs(content, ns.ShowInTabs("interface"), ns.ShowInIndex("interface", "Error Messages"))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title, L["Pick which of the game's error messages never show."])
	local switch = kit.PageSwitch(content, "handleErrors", L["Enable Page"],
		L["Turns this page's error message settings on or off."], intro)

	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	stack:Header(content, L["Outside CineMode"])
	local outside = stack:Add(kit.Check(content, "errorsHideOutside", L["Hide all error text outside CineMode"],
		L["Hides every error message while CineMode is off."]), "check")
	outside:HookScript("OnClick", kit.Refresh) -- grey out / enable the two below
	local last
	for _, each in ipairs({
		{ "errorsOutsideInCombat", L["In combat"], L["Hides the error text while you're fighting."] },
		{ "errorsOutsideOutOfCombat", L["Out of combat"], L["Hides the error text while you're out of combat."] },
	}) do
		last = stack:Add(kit.Check(content, each[1], each[2], each[3]), "check", 24)
		kit.GreyUnless(last, function(db) return db.errorsHideOutside end)
	end
	if not CanSwitch() then
		canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
		return
	end

	-- The lines below are laid out afresh each time (errors come as you play).
	local top = CreateFrame("Frame", nil, content)
	top:SetSize(1, 1)
	top:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -22, -18)
	local y, used, Lay, daylight
	local rows = {}
	local function Row(entry, enabled)
		used = used + 1
		local row = rows[used]
		if not row then
			row = ns.SkinCheck(CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate"))
			row:SetSize(26, 26)
			row.label = kit.Label(row, "GameFontHighlight", "")
			row.label:SetPoint("LEFT", row, "RIGHT", 2, 0)
			row.label:SetWordWrap(false)
			row.label.searchSkip = true
			row.noSettingId = true -- (one error's tick in a list: /cine find hideErrorTypes finds the list)
			row:SetScript("OnClick", function(self)
				ErrorText.SetHidden(self.entry, self:GetChecked() and true or false)
				Lay()
			end)
			kit.Tooltip(row, "")
			rows[used] = row
		end
		local state = ErrorText.State(entry)
		row.entry = entry
		row.label:SetWidth(math.max(200, (content:GetWidth() or 600) - 70))
		row.label:SetText(entry.text)
		-- (DaylightUI draws them: not hidden, and ours to change only where ticked here.)
		local usable = enabled and state ~= "game" and (not daylight or state == "on")
		row:SetChecked(state == "on" or state == "game" and not daylight)
		row:SetEnabled(usable)
		row.label:SetFontObject(usable and "GameFontHighlight" or "GameFontDisable")
		row.liveTip = daylight and state ~= "on" and L["DaylightUI shows this message, not the game."]
			or state == "game" and L["Already hidden by the game or another addon."]
			or L["Never shows this message or plays its sound."]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", top, "TOPLEFT", -2, -y)
		row:Show()
		y = y + 26
	end
	local function Place(widget, x, height)
		widget:ClearAllPoints()
		widget:SetPoint("TOPLEFT", top, "TOPLEFT", x, -y)
		widget:Show()
		y = y + height
	end

	local daylightNote = kit.Label(content, "GameFontNormal",
		L["DaylightUI shows the error text itself, so hiding it here does nothing. Turn off Error text in Daylight UI style in its settings to use this page."])
	daylightNote:SetJustifyH("LEFT")
	daylightNote:SetWordWrap(true)
	local commonHead = kit.Label(content, "GameFontNormal", L["Never show"])
	local findHead = kit.Label(content, "GameFontNormal", L["Find an error"])
	local seenHead = kit.Label(content, "GameFontNormal", L["Seen since you logged in"])
	local seenNone = kit.Label(content, "GameFontDisable", L["No other errors yet."])
	local hiddenHead = kit.Label(content, "GameFontNormal", L["Also hidden"])
	local more = kit.Label(content, "GameFontDisable", "")
	more.searchSkip = true
	local okBox, box = pcall(CreateFrame, "EditBox", nil, content, "SearchBoxTemplate")
	if not okBox or not box then
		box = ns.SkinEditBox(CreateFrame("EditBox", nil, content, "InputBoxTemplate"))
	end
	box:SetSize(260, 20)
	box:SetAutoFocus(false)
	if box.Instructions then box.Instructions:SetText(L["Words of the error"]) end
	box.noSettingId = true
	box.settingKey = "hideErrorTypes" -- (/cine find hideErrorTypes lands here)
	box.searchLabel = L["Find an error"]
	kit.Tooltip(box, L["Type words from an error message to hide it."])
	box:HookScript("OnTextChanged", function() if Lay then Lay() end end)
	box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local bottom = CreateFrame("Frame", nil, content)
	bottom:SetSize(1, 1)

	function Lay()
		local enabled = ns.PageSetting("handleErrors") and true or false
		y, used = 0, 0
		daylight = ErrorText.DrawnByDaylight()
		daylightNote:SetShown(daylight)
		if daylight then
			daylightNote:SetWidth(math.max(200, (content:GetWidth() or 600) - 50))
			Place(daylightNote, 0, math.max(28, daylightNote:GetStringHeight() or 28) + 14)
		end
		-- (The search over the common ones: under them, what it found was off the
		-- window's bottom, qcba2's shot.)
		Place(findHead, 0, 22)
		Place(box, 6, 26)
		box:SetEnabled(enabled)
		local found, count = ErrorText.Find(box:GetText() or "")
		for _, entry in ipairs(found) do Row(entry, enabled) end
		more:SetShown(count > #found)
		if count > #found then
			more:SetText(L["%d more: type another word."]:format(count - #found))
			Place(more, 0, 20)
		end
		y = y + 14
		Place(commonHead, 0, 20)
		for _, entry in ipairs(ErrorText.Common()) do Row(entry, enabled) end
		y = y + 14
		local seen, hidden = ErrorText.Others()
		Place(seenHead, 0, 20)
		for _, entry in ipairs(seen) do Row(entry, enabled) end
		seenNone:SetShown(#seen == 0)
		if #seen == 0 then Place(seenNone, 0, 20) end
		hiddenHead:SetShown(#hidden > 0)
		if #hidden > 0 then
			y = y + 14
			Place(hiddenHead, 0, 20)
			for _, entry in ipairs(hidden) do Row(entry, enabled) end
		end
		for i = used + 1, #rows do rows[i]:Hide() end
		Place(bottom, 0, 0)
		kit.FitContentHeight(content)
	end
	ErrorText.page = { canvas = canvas, content = content, box = box, rows = rows, top = top, Lay = Lay }
	kit.RecordKey(content, "hideErrorTypes") -- (for Reset page)
	kit.AddControl({ debugName = "error messages list", owner = content, Refresh = Lay })
	-- (One comes while the page is up: on it at once.)
	ErrorText.onSeen = function() if canvas:IsVisible() then Lay() end end
	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Error Messages", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Error Messages")
end

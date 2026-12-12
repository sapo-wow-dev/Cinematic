-- The game's error text (UI/ErrorText.lua, 2026-12-11): its Show in row and
-- the Error Messages page, offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/errortext.lua [forever|retail] < /dev/null
-- 1 The carry-over (Migrations.lua's ns.ErrorBoxesToRow): Quality of Life's
--   two old boxes, each on or off, in a fight or not, CineMode on or off: the
--   text's hidden after the update exactly where it was before; a saved copy
--   without tick lists (a rule) the same; boxes that did nothing aren't carried.
-- 2 Hiding one error: its line and sound never come, the rest do; the shared
--   spell kind told apart by words; put back as it was, with the game's own
--   hidden list and another addon's left as they were.
-- 3 The page: made, its lines, the search, errors seen.
-- The frame below acts as the game's UIErrorsFrame.lua does (read in its
-- export): a kind in BLACK_LISTED_MESSAGE_TYPES is dropped before its line and sound.
-- PASS or FAIL per check.
-- luacheck: globals BLACK_LISTED_MESSAGE_TYPES
local client = arg and arg[1] or "forever"
local fighting, now = false, 1000
local lines, sounds = {}, 0
-- (Numbers and words as recorded on WoW Forever: runs qe8b4 and the sim's scenarios.)
local KINDS = { [3] = "ERR_INV_FULL", [57] = "ERR_SPELL_FAILED_S", [61] = "ERR_SPELL_COOLDOWN", [62] = "ERR_ABILITY_COOLDOWN",
	[173] = "ERR_OUT_OF_RANGE", [217] = "ERR_NO_ATTACK", [244] = "ERR_GENERIC_NO_TARGET",
	[280] = "ERR_SPELL_FAILED_ANOTHER_IN_PROGRESS", [282] = "ERR_BADATTACKFACING", [359] = "ERR_OUT_OF_RAGE",
	[402] = "ERR_SPELL_OUT_OF_RANGE", [772] = "ERR_NOT_WHILE_MOVING" }
local WORDS = { ERR_INV_FULL = "Inventory is full.", ERR_SPELL_FAILED_S = "%s", ERR_SPELL_COOLDOWN = "Spell is not ready yet.",
	ERR_ABILITY_COOLDOWN = "Ability is not ready yet.", ERR_OUT_OF_RANGE = "Out of range.", ERR_NO_ATTACK = "You cannot attack that target.",
	ERR_GENERIC_NO_TARGET = "You have no target.", ERR_SPELL_FAILED_ANOTHER_IN_PROGRESS = "Another action is in progress",
	ERR_BADATTACKFACING = "You are facing the wrong way!", ERR_OUT_OF_RAGE = "Not enough rage", ERR_SPELL_OUT_OF_RANGE = "Out of range.",
	ERR_NOT_WHILE_MOVING = "Can't do that while moving.", SPELL_FAILED_MOVING = "Can't do that while moving",
	SPELL_FAILED_UNIT_NOT_INFRONT = "Target needs to be in front of you.", SPELL_FAILED_INTERRUPTED = "Interrupted",
	SPELL_FAILED_REAGENTS = "Missing reagent: %s", SPELL_FAILED_CUSTOM_S = "%s", SPELL_FAILED_PAIR = "%s: %s",
	SPELL_FAILED_REQ = "Requires %s", SPELL_FAILED_REQ_LEVEL = "Requires level %d", SPELL_FAILED_REQ_ROD = "Requires Fishing Pole",
	SPELL_FAILED_ODD = "You need 100%% (%1$s) |4point:points; more.", SPELL_FAILED_LINE_OF_SIGHT = "Target not in line of sight" }
local SECRET = {}
local frame
-- luacheck: push ignore 111 112 113 121 122 142 143
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	GetTime = function() return now end
	issecretvalue = function(value) return value == SECRET end
	for name, words in pairs(WORDS) do rawset(_G, name, words) end
	for id, name in pairs(KINDS) do rawset(_G, "LE_GAME_" .. name, id) end
	GetGameMessageInfo = function(id) return KINDS[id] or (id <= 800 and "ERR_FILLER_" .. id or nil), 1 end
	-- (The stand-in's own runs no hook.)
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	RED_FONT_COLOR = { GetRGB = function() return 1, 0.1, 0.1 end }
	BLACK_LISTED_MESSAGE_TYPES = { [280] = true }
	UIErrorsFrame = CreateFrame("Frame", "UIErrorsFrame", UIParent)
	frame = UIErrorsFrame
	rawset(frame, "AddMessage", function(_, text) lines[#lines + 1] = text end)
	rawset(frame, "SetMessageTypeEnabled", function(_, id, enabled) BLACK_LISTED_MESSAGE_TYPES[id] = not enabled end)
	rawset(frame, "TryDisplayMessage", function(self, id, text)
		if BLACK_LISTED_MESSAGE_TYPES[id] then return end
		self:AddMessage(text, 1, 0.1, 0.1, 1, id)
		sounds = sounds + 1
	end)
	rawset(frame, "hears", true)
	rawset(frame, "IsEventRegistered", function(self) return self.hears end)
end)
-- luacheck: pop
local db, E = ns.db, ns.ErrorText
local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end
local alpha = 1
rawset(frame, "SetAlpha", function(_, a) alpha = a end)
rawset(frame, "GetAlpha", function() return alpha end)
local function Pass(cinematic)
	now = now + 100
	ns.cvarsSeen.at = -math.huge
	ns.UpdateCVars(cinematic)
end

-- 1 The carry-over. (A player from before: every page on that the row needs.)
db.enabled, db.handleFrames, db.showInInterface, db.handleErrors = true, true, true, true
db.calmTime = 0
local function Clean()
	db.cineShow.errors, db.combatShow.errors, db.frameRules.errors = nil, nil, nil
	db.errorsHideOutside, db.errorsOutsideInCombat, db.errorsOutsideOutOfCombat = false, true, true
end
local KEYS = { "errorsHideOutside", "errorsOutsideInCombat", "errorsOutsideOutOfCombat" }
local wrong, cells = {}, 0
-- (Each of the row's two switches off: the text shows, the page a tab under
-- them. The boxes needed neither; the user's OK, 2026-12-11.)
for _, off in ipairs({ "none", "handleFrames", "showInInterface" }) do
db.handleFrames, db.showInInterface = off ~= "handleFrames", off ~= "showInInterface"
for _, kind in ipairs({ "live", "saved copy" }) do
	for _, inFight in ipairs({ false, true }) do
		for _, outOfFight in ipairs({ false, true }) do
			Clean()
			local t = { handleQuality = true, hideErrorsInCombat = inFight, hideErrorsOutOfCombat = outOfFight }
			if kind == "live" then t.cineShow, t.combatShow, t.frameRules = {}, {}, {} end
			ns.ErrorBoxesToRow(t)
			if t.hideErrorsInCombat ~= nil or t.hideErrorsOutOfCombat ~= nil then wrong[#wrong + 1] = "old keys left" end
			if kind ~= "live" and (t.cineShow or t.combatShow) then wrong[#wrong + 1] = "a tick list made" end
			for _, key in ipairs(KEYS) do if t[key] ~= nil then db[key] = t[key] end end
			db.cineShow.errors = t.cineShow and t.cineShow.errors
			db.combatShow.errors = t.combatShow and t.combatShow.errors
			db.frameRules.errors = t.frameRules and t.frameRules.errors
			for _, cine in ipairs({ false, true }) do
				for _, fight in ipairs({ false, true }) do
					fighting = fight
					Pass(cine)
					cells = cells + 1
					local was = off == "none" and (fight and inFight or not fight and outOfFight)
					if (alpha == 0) ~= (was and true or false) then
						wrong[#wrong + 1] = ("%s off, %s in=%s out=%s cine=%s fight=%s: alpha %s"):format(off, kind, tostring(inFight),
							tostring(outOfFight), tostring(cine), tostring(fight), tostring(alpha))
					end
				end
			end
		end
	end
end
end
db.handleFrames, db.showInInterface = true, true
Check(#wrong == 0 and cells == 96, "after the update the text hides just where the old boxes hid it, and shows with the HUD or Menus & Info off: " .. cells .. " states",
	table.concat(wrong, "; "))
fighting = false
Clean()
Pass(true)
Check(alpha == 1, "nothing set: shown in CineMode")
for _, each in ipairs({ { { hideErrorsInCombat = true, handleQuality = false }, false, "Quality of Life's page off" },
	{ { hideErrorsInCombat = true, handleQuality = true }, true, "Quality of Life left out" } }) do
	ns.ErrorBoxesToRow(each[1], each[2])
	Check(each[1].errorsHideOutside == nil and each[1].frameRules == nil and each[1].hideErrorsInCombat == nil,
		each[3] .. ": the boxes did nothing, nothing carried")
end
local whole = { handleQuality = true, hideErrorsOutOfCombat = true, cineShow = {}, combatShow = {},
	profiles = { Mine = { handleQuality = true, hideErrorsInCombat = true } },
	profileBackups = { Mine = { { settings = { handleQuality = true, hideErrorsOutOfCombat = true } } } },
	deletedProfiles = { { name = "Gone", backups = { { settings = { handleQuality = true, hideErrorsInCombat = true } } } } } }
ns.ErrorBoxesToRowAll(whole)
Check(whole.cineShow.errors == false and whole.combatShow.errors == true, "only Out of combat: Always off, In combat ticked")
Check(whole.profiles.Mine.frameRules.errors == "not combat" and whole.profileBackups.Mine[1].settings.frameRules.errors == "combat",
	"saved profiles and backups carried too")
local gone = whole.deletedProfiles[1].backups[1].settings
Check(gone.errorsHideOutside == true and gone.frameRules and gone.frameRules.errors == "not combat" and gone.hideErrorsInCombat == nil,
	"a deleted profile's backups carried too, for when it's restored")
local unpicked = { handleQuality = false, hideErrorsInCombat = true, offUntilPicked = { handleQuality = true } }
ns.ErrorBoxesToRow(unpicked)
Check(unpicked.errorsHideOutside == true, "no profile picked yet, the pages off till then: carried all the same")
db.errorsHideOutside, db.handleErrors = true, false
Pass(false)
Check(alpha == 1, "the page's own switch off: the text shows")
db.handleErrors, db.showInInterface = true, false
Pass(true)
Check(alpha == 1, "Menus & Info off, its tab off with it: shown in CineMode")
Pass(false)
Check(alpha == 1, "and outside it")
db.showInInterface = true
Pass(true)
Check(alpha == 1, "on: in CineMode its row decides (Always)")
db.errorsHideOutside = false

-- 2 Hiding one error. (An error as the game sends it: its own frame first,
-- or ours first: the order isn't ours to pick.)
local function Send(id, text, oursFirst)
	lines, sounds = {}, 0
	local heard = frame.hears
	if oursFirst then E.OnError(nil, "UI_ERROR_MESSAGE", id, text) end
	if heard then frame:TryDisplayMessage(id, text) end
	if not oursFirst then E.OnError(nil, "UI_ERROR_MESSAGE", id, text) end
	return #lines, sounds
end
local function Find(words)
	local list, count = E.Find(words)
	return list[1], count, list
end
Pass(false)
Check(Send(359, "Not enough rage") == 1, "nothing hidden: the line comes once")
local rage = Find("enough rage")
E.SetHidden(rage, true)
Check(db.hideErrorTypes == "ERR_OUT_OF_RAGE", "saved by its name", db.hideErrorTypes)
local n, s = Send(359, "Not enough rage")
Check(n == 0 and s == 0, "hidden: no line, no sound")
Check(Send(244, "You have no target.") == 1, "another error still comes")
for _, first in ipairs({ true, false }) do
	local front = Find("in front of you")
	E.SetHidden(front, true)
	n, s = Send(57, "Target needs to be in front of you.", first)
	local n2, s2 = Send(57, "Interrupted", first)
	Check(n == 0 and s == 0 and n2 == 1 and s2 == 1, "a shared spell error hidden alone, the others once each"
		.. (first and " (ours first)" or " (the game's first)"), ("%d/%d, %d/%d"):format(n, s, n2, s2))
	E.SetHidden(front, false)
	Check(Send(57, "Target needs to be in front of you.", first) == 1 and not BLACK_LISTED_MESSAGE_TYPES[57], "shown again: the kind back on")
end
local moving = Find("while moving")
E.SetHidden(moving, true)
Check(Send(772, "Can't do that while moving.") == 0 and Send(57, "Can't do that while moving") == 0,
	"one tick hides both of the game's lines for moving")
frame.hears = false
Check(Send(57, "Interrupted") == 0, "/uierrorsoff typed: none handed back")
frame.hears = true
Check(Send(57, SECRET) == 1 and Send(57, SECRET) == 1, "words that can't be read still show")
Send(SECRET, "Interrupted")
Check(not BLACK_LISTED_MESSAGE_TYPES[57] and Send(57, "Interrupted") == 1, "a kind that can't be read: no spell error is lost from then on")
frame:SetMessageTypeEnabled(359, false) -- (another addon hides it as well)
frame:SetMessageTypeEnabled(359, true) -- (and shows it again)
Check(BLACK_LISTED_MESSAGE_TYPES[359] == true, "another addon showing it: ours stays hidden")
frame:SetMessageTypeEnabled(359, false)
E.SetHidden(rage, false)
Check(BLACK_LISTED_MESSAGE_TYPES[359] == true, "unticked: another addon's hiding left as it was")
frame:SetMessageTypeEnabled(359, true)
E.SetHidden(rage, true)
db.handleErrors = false
Pass(false)
Check(not BLACK_LISTED_MESSAGE_TYPES[359], "the page's switch off: the error back")
db.handleErrors = true
Pass(true)
Check(BLACK_LISTED_MESSAGE_TYPES[359] == true, "on again: hidden, in CineMode too")
db.enabled = false
Pass(false)
Check(not BLACK_LISTED_MESSAGE_TYPES[359] and BLACK_LISTED_MESSAGE_TYPES[280] == true, "Cinematic off: the error back, the game's own hidden one untouched")
db.enabled = true
db.hideErrorTypes = ""
Pass(false)

-- 2b Errors with a blank in their text ("Missing reagent: %s"), filled in as
-- the game sends them. (sharedSecret is on from above: a fresh copy of the file.)
do
	local first, firstPage = E, ns.CreateErrorTextPage
	local chunk = assert(loadfile("UI/ErrorText.lua"))
	chunk("Cinematic", ns)
	E = ns.ErrorText
	-- (The game's texts are read as one with a blank is picked, not at the
	-- first error after it, maybe mid-fight: counted by the walks over _G.)
	local walks, rawPairs = 0, pairs
	rawset(_G, "pairs", function(t) if t == _G then walks = walks + 1 end return rawPairs(t) end)
	db.hideErrorTypes = "SPELL_FAILED_INTERRUPTED"
	Pass(false)
	local none = walks
	db.hideErrorTypes = "SPELL_FAILED_REAGENTS"
	Pass(false)
	local picked = walks
	Send(57, "Missing reagent: Ankh")
	Check(none == 0 and picked == 1 and walks == 1, "the spell texts read once, as one with a blank is picked; no error waits for it",
		("%d %d %d"):format(none, picked, walks))
	E.All()
	Check(walks == 1, "the page's full list reads them from the same walk", walks)
	rawset(_G, "pairs", rawPairs)
	db.hideErrorTypes = ""
	Pass(false)
	local function Pair(words, line, other, text)
		for _, first in ipairs({ true, false }) do
			E.SetHidden(Find(words), true)
			local a, b = Send(57, line, first), Send(57, other, first)
			local again = Send(57, line, first)
			E.SetHidden(Find(words), false)
			local back = Send(57, line, first)
			Check(a == 0 and again == 0 and b == 1 and back == 1, text .. (first and "" or " (the game's first)"),
				("%d %d %d %d"):format(a, again, b, back))
		end
	end
	Pair("missing reagent", "Missing reagent: Ankh (2)", "Interrupted", "a blank filled in: hidden when ticked, others still come")
	Pair("requires level", "Requires level 20", "Requires Mining Pick", "the one with more words of its own hidden: the broad one still comes")
	Pair("points", "You need 100% (Foo-Bar) points more.", "You need Foo more.", "signs, numbered blanks and plurals matched")
	local entry
	for _, each in ipairs(E.All()) do if each.text == "Requires ..." then entry = each end end
	E.SetHidden(entry, true)
	Check(Send(57, "Requires Mining Pick") == 0 and Send(57, "Requires level 20") == 1 and Send(57, "Requires Fishing Pole") == 1,
		"the broad one hidden: lines with a text of their own still come")
	E.SetHidden(entry, false)
	Check(E.TextOf("Something else entirely") == nil and E.TextOf("Foo: Bar") == nil, "texts that are only blanks take no line")
	db.hideErrorTypes = "SPELL_FAILED_CUSTOM_S,SPELL_FAILED_PAIR"
	Pass(false)
	Check(Send(57, "Interrupted") == 1 and Send(57, "Foo: Bar") == 1, "nor when a shared profile names them")
	db.hideErrorTypes = ""
	Pass(false)
	for i = #E.recent, 1, -1 do E.recent[i] = nil end
	Send(57, "Missing reagent: Ankh")
	Check(#(E.Others()) == 1 and E.Others()[1].text == "Missing reagent: ...", "seen: a filled in one listed as its text")
	-- Another addon switching the shared kind after us, both orders. ("want":
	-- how many lines of one we don't hide, of one we do, after each flip.)
	for _, order in ipairs({ { false, true }, { true, false } }) do
		for _, startOff in ipairs({ false, true }) do
			if startOff then frame:SetMessageTypeEnabled(57, false) end
			E.SetHidden(Find("missing reagent"), true)
			local got = {}
			for i, on in ipairs(order) do
				frame:SetMessageTypeEnabled(57, on)
				got[i] = Send(57, "Interrupted") == (on and 1 or 0) and Send(57, "Missing reagent: Ankh") == 0
			end
			E.SetHidden(Find("missing reagent"), false)
			Check(got[1] and got[2] and Send(57, "Interrupted") == (order[2] and 1 or 0),
				("another addon flips the shared kind %s: its wish for the rest followed, ours stays hidden"):format(
				(startOff and "(off before us) " or "") .. (order[1] and "on then off" or "off then on")), ("%s %s"):format(tostring(got[1]), tostring(got[2])))
			frame:SetMessageTypeEnabled(57, true)
		end
	end
	-- Two texts apart only in the kind of blank: one line, both hidden.
	rawset(_G, "SPELL_FAILED_TWIN_A", "Twins need %s here") rawset(_G, "SPELL_FAILED_TWIN_B", "Twins need %d here")
	chunk("Cinematic", ns)
	E = ns.ErrorText
	local _, twins = E.Find("twins need")
	E.SetHidden(Find("twins need"), true)
	Check(twins == 1 and Send(57, "Twins need 4 here") == 0 and Send(57, "Twins need Foo here") == 0, "two texts that read alike: one line, both hidden", twins)
	E.SetHidden(Find("twins need"), false)
	E, ns.ErrorText, ns.CreateErrorTextPage = first, first, firstPage
end

-- 3 The lists and the page.
local ranges, count = select(3, Find("out of range")), select(2, Find("out of range"))
Check(count == 1 and ranges[1] == E.Common()[1], "Out of range: one line, the common one, for both of the game's")
Check(select(2, Find("%s")) == 0 and Find("missing reagent").text == "Missing reagent: ...", "no line that's only a blank; blanks read as ...")
Check(select(2, Find("")) == 0, "nothing typed: nothing listed")
E.SetHidden(Find("another action"), true)
E.SetHidden(Find("another action"), false)
for i = #E.recent, 1, -1 do E.recent[i] = nil end
Send(217, "You cannot attack that target.")
Send(57, "Interrupted")
Send(57, "Interrupted")
Send(402, "Out of range.")
local seen, hidden = E.Others()
Check(#seen == 2 and seen[1].text == "Interrupted" and #hidden == 0, "seen: newest first, once each, the common ones left out", #seen)
for i = 1, 40 do E.OnError(nil, nil, 57, "line " .. i) end
Check(#E.recent == 20, "20 kept at most", #E.recent)
local canvas
for _, f in ipairs(wow.frames) do if f.pageName == "Error Messages" then canvas = f end end
Check(canvas ~= nil, "the page is there")
if ns.MakeLazyPages then pcall(ns.MakeLazyPages) end
if canvas and canvas._scripts.OnShow then
	local ok, err = pcall(canvas._scripts.OnShow, canvas)
	Check(ok, "it opens", err)
end
local page = E.page
Check(page ~= nil, "its lines are made")
if page then
	page.Lay()
	local function Row(text)
		for _, row in ipairs(page.rows) do if row:IsShown() and row.entry.text:find(text, 1, true) then return row end end
	end
	local row = Row("Not enough rage")
	Check(row ~= nil and not row:GetChecked(), "Not enough rage listed, not ticked")
	if row then
		row:SetChecked(true)
		row._scripts.OnClick(row)
		Check(db.hideErrorTypes == "ERR_OUT_OF_RAGE" and Row("Not enough rage"):GetChecked(), "its tick hides it")
		Check(Send(359, "Not enough rage") == 0, "and it's gone")
	end
end
-- DaylightUI drawing the errors itself (its calls as read in its Core.lua and ErrorText.lua).
if page then
	local function Line(text)
		for _, row in ipairs(page.rows) do if row:IsShown() and row.entry.text:find(text, 1, true) then return row end end
	end
	db.hideErrorTypes = ""
	Pass(false)
	local addonUp, up, style = ns.AddonUp, true, true
	ns.AddonUp = function(name) if name == "DaylightUI_QoL" then return up end return addonUp(name) end
	rawset(_G, "DaylightUI", { MessageTypeOwner = function(id)
		return style and id and "errortext" or BLACK_LISTED_MESSAGE_TYPES[id] and "game" or nil end })
	local before = BLACK_LISTED_MESSAGE_TYPES[3]
	BLACK_LISTED_MESSAGE_TYPES[3] = true -- (claimed)
	local function Says(text) page.Lay() local row = Line("Inventory is full") return row and row.liveTip:find(text, 1, true) ~= nil, row end
	-- (The stand-in's IsEnabled is always true: what the page sets, kept here.)
	for _, each in ipairs(page.rows) do rawset(each, "SetEnabled", function(self, on) self.usable = on end) end
	local says, row = Says("DaylightUI shows")
	Check(E.DrawnByDaylight() and says and not row:GetChecked() and not row.usable, "DaylightUI draws the errors: said so, not ticked as hidden")
	style = false
	says, row = Says("Already hidden")
	Check(not E.DrawnByDaylight() and says and row:GetChecked(), "its error text off: as any other addon's hiding")
	style, up = true, false
	Check(not E.DrawnByDaylight(), "DaylightUI not running: nothing asked")
	BLACK_LISTED_MESSAGE_TYPES[3], ns.AddonUp = before, addonUp
	rawset(_G, "DaylightUI", nil)
end
local item
for _, each in ipairs(ns.COMBAT_SHOW) do if each.key == "errors" then item = each end end
Check(item and item.page == "interface" and ns.IsCineShowOn("errors") == true, "the row: in Menus & Info, Always ticked to start with")
Check(ns.DEFAULTS.hideErrorsInCombat == nil and ns.DEFAULTS.hideErrorsOutOfCombat == nil, "the old boxes are gone")
print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)

-- /cine debug emotefit: checks that Emote Vision's buttons fit their names in
-- every card style (a "You're welcome" ran past its button's edges,
-- 2026-11-19). Nothing to do but watch: each style at text size 100% and
-- 150%, with three short emotes and with six long ones, a card each; for
-- every card it logs, per button, its name's width against the button's,
-- whether the game cut the name short, whether the button is out past the
-- card's edge (the wheel's may be, round its disc) and whether it covers
-- another button (or the wheel's face), a PASS/FAIL per card, and a
-- screenshot. Nothing saved is changed: the style and size are only
-- pretended while it runs.
--
-- (The measuring is Dev/EmoteCardChecks.lua's, shared with the offline lab.)
-- A kit test (Dev/TestKit.lua), one step per style, four cards each:
--   1 classic  2 parchment  3 bubble  4 subtitle  5 banner  6 wheel
-- and picker: the Add an emote window's filter buttons with French, German,
-- Spanish and Portuguese words.
-- Into CinematicDB.emoteFitLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local LOOKS = { "classic2", "quest", "classic", "parchment", "bubble", "subtitle", "banner", "wheel",
	"lootgold", "lootsilver", "recipe", "scroll", "lootwin", "cosmetic" }
local TITLES = { classic2 = "Classic", classiciron = "Classic iron", quest = "Quest window", classic = "Classic (old)", parchment = "Parchment letter", bubble = "Speech bubble", subtitle = "Subtitle",
	banner = "Banner", wheel = "Wheel", lootgold = "Loot toast", lootsilver = "Item received", recipe = "Recipe toast",
	scroll = "Achievement scroll", lootwin = "Loot window", cosmetic = "Cosmetic toast" }
local SIZES = { 1, 1.5 }
-- (The thank card's own three, and six of the longest names.)
local SETS = {
	{ "YW", "BOW", "SMILE" },
	{ "YW", "CONGRATULATE", "HIGHFIVE", "APPLAUD", "CURTSEY", "WELCOME" },
}
local SHOW_AT = 1.2 -- seconds into each card: measured and shot (faded in by then)

local run -- { r, oldOpt, oldLook }: while the test runs

local function Say(text)
	if run and run.r then run.r:Log(text) end
end

local function ShowCase(case)
	-- (The style and size pretended: what Show reads, nothing saved.)
	ns.EmoteOpt = function(key)
		if key == "emoteVisionLook" then return case.look end
		if key == "emoteVisionPortrait" then return not case.bare end
		if key == "emoteVisionScale" then return 1 end
		return run.oldOpt(key)
	end
	ns.StyleLook = function(prefix, ...)
		local look = run.oldLook(prefix, ...)
		if prefix ~= "emoteVision" or type(look) ~= "table" then return look end
		local copy = {}
		for k, v in pairs(look) do copy[k] = v end
		copy.emoteTextSize = case.size
		return copy
	end
	local ok, shown, card = pcall(ns.EmoteFitShow, { kind = "Emote", name = case.name or "Someone Longername", class = "PALADIN",
		icon = "Interface\\Icons\\INV_Misc_QuestionMark", line = "thanks you.", emotes = case.emotes, unit = case.unit, test = true })
	if not ok then
		Say("  ERROR " .. tostring(shown))
		return nil, 1
	end
	if not shown then Say("  no card (no emotes this client has)") end
	return shown and card or nil, 0
end

-- The real Emote Vision reads back (the end, a stop, a cut-off run).
local function PutBack()
	if not run then return end
	ns.EmoteOpt, ns.StyleLook = run.oldOpt, run.oldLook
	if ns.HideEmoteCard then ns.HideEmoteCard() end
	run = nil
end

-- The first button that shows a pad icon: its font string and words.
local function IconButton(card)
	for _, group in ipairs({ card.buttons or {}, card.words or {} }) do
		for _, button in ipairs(group) do
			local text = button:IsShown() and (button.text or (button.GetFontString and button:GetFontString()))
			local words = text and text:GetText()
			if words and words:find("^|[AT]") then return text, words end
		end
	end
end

-- The card's pad icons are letters or shapes, never numbers: for a controller the game can't
-- name it gives its "Generic" set, and every check above still passed on a card reading 1 3 4
-- (the user's screenshot, 2026-12-19). Once a step, on the first card.
local function Lettered(r, card)
	local ok, style = pcall(function()
		local state = C_GamePad.GetDeviceMappedState(C_GamePad.GetActiveDeviceID())
		return state and state.labelStyle
	end)
	local _, words = IconButton(card)
	r:Verdict(words ~= nil and not words:find("Gamepad_Gen_[1-4]_"),
		("pad: controller type %s, the game reads \"%s\", the card reads \"%s\""):format(tostring(ok and style or nil),
			tostring(ns.PadButtonText and ns.PadButtonText("PAD1")), tostring(words)))
end

-- The icon check's own control: the pad's icon put back at its full size, as
-- the cards had it before 2026-12-19, must be found on a 150% card.
local function Control(r, case, card, label)
	local text, words = IconButton(card)
	local raw = ns.PadButtonText and ns.PadButtonText("PAD1") or ""
	if not text then return r:Fail(label .. ": no pad icon on the card, so the icon check saw nothing") end
	if raw == "" then return r:Fail(label .. ": the game names no icon for the bottom face button") end
	text:SetText(raw .. " " .. words:gsub("^|[AT].-|[at] ", ""))
	local found
	ns.EmoteCardChecks.Measure(case, card, function(line)
		if line:find("tall in a button", 1, true) then found = found or line end
	end)
	text:SetText(words)
	r:Verdict(found ~= nil, label .. ": control, the full-size icon is found: " .. tostring(found))
end

-- One style's cards: sizes 100% and 150%, short and long emotes.
local function Style(look)
	return function(r)
		if InCombatLockdown() then return r:Skip("in a fight: the cards wait for out of one") end
		if not (ns.EmoteFitShow and ns.EmoteOpt and ns.StyleLook) then return r:Skip("Emote Vision isn't loaded") end
		run = run or { oldOpt = ns.EmoteOpt, oldLook = ns.StyleLook }
		run.r = r
		local n = 0
		-- (The four, then a name with its realm at 150%: the longest a card gets, as the lab's.)
			local list = {}
			for _, size in ipairs(SIZES) do
				for _, set in ipairs(SETS) do list[#list + 1] = { size = size, emotes = set } end
			end
				list[#list + 1] = { size = 1.5, emotes = SETS[2], name = "Someone Longername-Tarren Mill" }
				-- (The quest window: a real face in its ring, and the frame without one.)
				if look == "quest" then
					list[#list + 1] = { size = 1, emotes = SETS[1], name = "Twilight Enforcer", unit = "player" }
					list[#list + 1] = { size = 1, emotes = SETS[1], name = "Twilight Enforcer", bare = true }
				end
			do
			for _, each in ipairs(list) do
					local size, emotes = each.size, each.emotes
				n = n + 1
				local case = { look = look, size = size, emotes = emotes, name = each.name, unit = each.unit, bare = each.bare }
				-- (The menu look the panel buttons wear, as Skin.lua holds it and as
				-- it'd be read now: they went from the game's to flat mid-run once.)
				Say(("card %d: %s, size %d%%, %d emotes, menu look %s (now %s)"):format(n, look, size * 100, #emotes,
					tostring(ns.CurrentMenuSkin and ns.CurrentMenuSkin()), tostring(ns.MenuSkin and ns.MenuSkin())))
				local card, errors = ShowCase(case)
				r:Sleep(SHOW_AT)
				local label = ("%s, size %d%%, %d emotes%s"):format(TITLES[look], size * 100, #emotes,
						each.unit and ", a real face" or each.bare and ", no portrait" or each.name and ", name with its realm" or "")
				if InCombatLockdown() then return r:Skip("a fight began: the rest of this style left") end
				if card and card:IsShown() then
					local problems = ns.EmoteCardChecks.Measure(case, card, Say)
					r:Verdict(problems == 0, ("%s: %d problem(s)"):format(label, problems))
					if not IconButton(card) then r:Fail(label .. ": no pad icon on the card") end
					if n == 1 then Lettered(r, card) end
					-- (The test's box out of the card's shot, as the old run had it.)
					if ns.PadTestBoxHide then ns.PadTestBoxHide() end
					r:Shot(label, { behind = card })
					-- (Still up once shot: two shots of run qed7a, six emotes at 150%, showed the
					-- backing and no card, and every check above had passed.)
					local shown, alpha = card:IsShown(), tonumber((card:GetEffectiveAlpha())) or 0
					r:Verdict(shown and alpha > 0.9, ("%s: still up at the shot (shown %s, alpha %.2f, age %.1f, "
						.. "leaving %s, mouse over %s, strata %s level %s)"):format(label, tostring(shown), alpha,
						tonumber(card.age) or -1, tostring(card.leaving), tostring(ns.Flag(card:IsMouseOver())),
						tostring(card:GetFrameStrata()), tostring(card:GetFrameLevel())))
					if ns.padTestBox then ns.padTestBox:Show() end
					-- (On the card that had it: a look that shrinks its words shrinks the icon with them.)
					if n == 4 and look == "classic2" then Control(r, case, card, label) end
				elseif card then
					r:Fail(label .. ": card gone before it could be measured")
				elseif errors > 0 then
					r:Fail(label .. ": the card errored")
				else
					r:Skip(label .. ": no card (no emotes this client has)")
				end
				if ns.HideEmoteCard then ns.HideEmoteCard() end
			end
		end
	end
end

-- Every look with a background or a tray, a short card and a tall one each: the
-- card's background, the tray's and the rounded emotes' drawn (pieces and art)
-- with the tray's worn rim, the usual measures, a screenshot; then the Style
-- tab, for the two Classic tiles.
local BACKS = {
	{ look = "classic2", card = "parchment", tray = "tray" },
	{ look = "classiciron", card = "iron", tray = "trayIron" },
	{ look = "lootgold", tray = "trayLoot", button = "buttonLoot" },
	{ look = "lootsilver", tray = "traySilver", button = "buttonSilver" },
	{ look = "recipe", tray = "trayRecipe", button = "buttonRecipe" },
	{ look = "scroll", tray = "trayScroll", button = "buttonScroll" },
	{ look = "cosmetic", tray = "trayPurple", button = "buttonPurple" },
}

-- Whether frame has background kind, drawn (nil: none); and how many pieces.
local function Drawn(frame, kind)
	local used = frame.backUsed or 0
	if not kind then return frame.backKind == nil and used == 0, used end
	local first = used > 0 and frame.backPieces[1]
	return frame.backKind == kind and first and first:IsShown() and first:GetTexture() ~= nil, used
end

local function Backs(r)
	if InCombatLockdown() then return r:Skip("in a fight: the cards wait for out of one") end
	if not (ns.EmoteFitShow and ns.EmoteOpt and ns.StyleLook and ns.EMOTE_BACKS) then return r:Skip("Emote Vision isn't loaded") end
	run = run or { oldOpt = ns.EmoteOpt, oldLook = ns.StyleLook }
	run.r = r
	local lettered
	for _, want in ipairs(BACKS) do
		for _, set in ipairs(SETS) do
			local look = want.look
			local label = ("%s, %s card"):format(TITLES[look], #set > 3 and "tall" or "short")
			local case = { look = look, size = 1, emotes = set }
			local card, errors = ShowCase(case)
			r:Sleep(SHOW_AT)
			if InCombatLockdown() then return r:Skip("a fight began: the rest left") end
			if card and card:IsShown() then
				if not lettered then lettered = true Lettered(r, card) end
				local cardOk, cardPieces = Drawn(card.panel, want.card)
				local trayOk, trayPieces = Drawn(card.tray, want.tray)
				local rim = card.tray.wornEdge and card.tray.wornEdge[1]
				local pills, good = 0, 0
				for _, word in ipairs(card.words) do
					if word:IsShown() and word.pill:IsShown() then
						pills = pills + 1
						if Drawn(word.pill, want.button) then good = good + 1 end
					end
				end
				r:Verdict(cardOk and trayOk and rim ~= nil and rim:IsShown() and good == pills
					and (want.button == nil or pills > 0),
					("%s: background card %s (%d), tray %s (%d), rim %s, emotes %d of %d with %s"):format(label,
						tostring(card.panel.backKind), cardPieces, tostring(card.tray.backKind), trayPieces,
						tostring(rim ~= nil and rim:IsShown()), good, pills, tostring(want.button)))
				-- (The timer: a slim cast bar on each of these looks, the game's art drawn.)
				local bar = card.bar
				local shown = card.castBack ~= nil and card.castBack:IsShown() and card.castFrame:IsShown()
				r:Verdict(shown and card.barFill ~= nil and bar:IsShown() and bar:GetTexture() ~= nil
					and math.abs(bar:GetHeight() - 8) < 0.5,
					("%s: timer cast art %s, frame %s, %.0f x %.0f of %.0f"):format(label, tostring(ns.EMOTE_CAST.info ~= false),
						tostring(shown), bar:GetWidth() or 0, bar:GetHeight() or 0, card.barWidth or 0))
				local problems = ns.EmoteCardChecks.Measure(case, card, Say)
				r:Verdict(problems == 0, ("%s: %d problem(s)"):format(label, problems))
				if ns.PadTestBoxHide then ns.PadTestBoxHide() end
				r:Shot(label, { behind = card })
				if ns.padTestBox then ns.padTestBox:Show() end
			else
				r:Fail(label .. (errors > 0 and ": the card errored" or ": no card"))
			end
			if ns.HideEmoteCard then ns.HideEmoteCard() end
		end
	end
	PutBack()
	if ns.OpenOptions then
		ns.OpenOptions("Emote Vision Style")
		r:Sleep(1.2)
		r:Shot("Emote Vision, Style: the Classic and Classic iron tiles")
		ns.TestKit.CloseSettings()
	end
end

-- One Quest window card: the pad's buttons read as letters (see Lettered).
local function Letters(r)
	if InCombatLockdown() then return r:Skip("in a fight: the card waits for out of one") end
	if not (ns.EmoteFitShow and ns.EmoteOpt and ns.StyleLook) then return r:Skip("Emote Vision isn't loaded") end
	run = run or { oldOpt = ns.EmoteOpt, oldLook = ns.StyleLook }
	run.r = r
	local card = ShowCase({ look = "quest", size = 1, emotes = SETS[1] })
	r:Sleep(SHOW_AT)
	if not (card and card:IsShown()) then return r:Fail("no card to read") end
	Lettered(r, card)
	if ns.PadTestBoxHide then ns.PadTestBoxHide() end
	r:Shot("pad letters", { behind = card })
	if ns.padTestBox then ns.padTestBox:Show() end
	if ns.HideEmoteCard then ns.HideEmoteCard() end
end

-- The emote picker's filter buttons with the longest translations' words, in
-- the game's own font: none over the next, past the window or cut (French "En
-- boucle ou tenue" was under "Chat seulement", a player, 2026-12-20). The
-- words are the locale files', put on by hand: the client's language stays.
local CHIP_WORDS = {
	{ "English", { "All", "Common", "Full body", "Gesture", "Voice", "Sound", "Loops or holds", "Chat only" } },
	{ "French", { "Tout", "Courantes", "Corps entier", "Geste", "Voix", "Son", "En boucle ou tenue", "Chat seulement" } },
	{ "German", { "Alle", "Üblich", "Ganzer Körper", "Geste", "Stimme", "Ton", "Schleife oder Pose", "Nur Chat" } },
	{ "Spanish", { "Todos", "Comunes", "Cuerpo entero", "Gesto", "Voz", "Sonido", "En bucle o fijos", "Solo chat" } },
	{ "Portuguese", { "Todos", "Comuns", "Corpo inteiro", "Gesto", "Voz", "Som", "Repete ou mantém", "Só bate-papo" } },
}

local function Picker(r)
	if InCombatLockdown() then return r:Skip("in a fight: the picker waits for out of one") end
	if not ns.OpenEmotePicker then return r:Skip("Emote Vision isn't loaded") end
	local spot = CreateFrame("Frame", nil, UIParent)
	spot:SetSize(1, 1)
	spot:SetPoint("CENTER", UIParent, "CENTER", -220, 100)
	ns.OpenEmotePicker(spot, { name = "Someone buffs you", same = true }, function() return { "THANK", "BOW" } end,
		function() end)
	local f = _G.CinematicEmotePicker
	if not (f and f:IsShown() and f.LayoutChips) then return r:Fail("the picker didn't open") end
	local own = {}
	for i, chip in ipairs(f.chips) do own[i] = chip:GetText() end
	for _, each in ipairs(CHIP_WORDS) do
		for i, chip in ipairs(f.chips) do chip:SetText(each[2][i]) end
		f.LayoutChips()
		r:Sleep(0.3)
		local bad, sizes = {}, {}
		for i, chip in ipairs(f.chips) do
			local words = chip:GetFontString()
			sizes[i] = ("%.0f/%.0f"):format(words:GetUnboundedStringWidth(), chip:GetWidth())
			if words:IsTruncated() then bad[#bad + 1] = each[2][i] .. " cut" end
			local after = i % 4 ~= 0 and f.chips[i + 1]
			if after and chip:GetRight() > after:GetLeft() + 0.5 then bad[#bad + 1] = each[2][i] .. " over the next" end
			if chip:GetRight() > f:GetRight() - 4 then bad[#bad + 1] = each[2][i] .. " past the window" end
		end
		r:Verdict(#bad == 0, ("%s: %s (words/button %s)"):format(each[1], #bad > 0 and table.concat(bad, ", ")
			or "every filter button clear and whole", table.concat(sizes, " ")))
		if ns.PadTestBoxHide then ns.PadTestBoxHide() end
		r:Shot("emote picker, " .. each[1], { behind = f })
		if ns.padTestBox then ns.padTestBox:Show() end
	end
	local over = 0
	for _, row in ipairs(f.rows) do
		if row:IsShown() and row.name:GetRight() > row.tags:GetLeft() + 0.5 then over = over + 1 end
	end
	r:Verdict(over == 0, ("emote rows: %d name(s) over their tags"):format(over))
	for i, chip in ipairs(f.chips) do chip:SetText(own[i]) end
	f.LayoutChips()
	f:Hide()
end

-- (Written out, not built in a loop: the test queue picks a step by its key
-- and can't read keys made in a loop.)
local SECONDS = 5 * (SHOW_AT + 2)
local steps = {
	{ key = "letters", title = "Gamepad buttons read as letters: one card", seconds = SHOW_AT + 2, run = Letters },
	{ key = "classic2", title = TITLES.classic2 .. ": four cards", seconds = SECONDS, run = Style("classic2") },
	{ key = "quest", title = TITLES.quest .. ": seven cards", seconds = 7 * (SHOW_AT + 2), run = Style("quest") },
	{ key = "classic", title = TITLES.classic .. ": four cards", seconds = SECONDS, run = Style("classic") },
	{ key = "parchment", title = TITLES.parchment .. ": four cards", seconds = SECONDS, run = Style("parchment") },
	{ key = "bubble", title = TITLES.bubble .. ": four cards", seconds = SECONDS, run = Style("bubble") },
	{ key = "subtitle", title = TITLES.subtitle .. ": four cards", seconds = SECONDS, run = Style("subtitle") },
	{ key = "banner", title = TITLES.banner .. ": four cards", seconds = SECONDS, run = Style("banner") },
	{ key = "wheel", title = TITLES.wheel .. ": four cards", seconds = SECONDS, run = Style("wheel") },
	{ key = "lootgold", title = TITLES.lootgold .. ": four cards", seconds = SECONDS, run = Style("lootgold") },
	{ key = "lootsilver", title = TITLES.lootsilver .. ": four cards", seconds = SECONDS, run = Style("lootsilver") },
	{ key = "recipe", title = TITLES.recipe .. ": four cards", seconds = SECONDS, run = Style("recipe") },
	{ key = "scroll", title = TITLES.scroll .. ": four cards", seconds = SECONDS, run = Style("scroll") },
	{ key = "lootwin", title = TITLES.lootwin .. ": four cards", seconds = SECONDS, run = Style("lootwin") },
	{ key = "cosmetic", title = TITLES.cosmetic .. ": four cards", seconds = SECONDS, run = Style("cosmetic") },
	{ key = "backs", title = "Trays and backgrounds", seconds = 15 * (SHOW_AT + 2), run = Backs },
	{ key = "picker", title = "Add an emote: the filter buttons in long languages", seconds = 12, run = Picker },
}

ns.TestKit.Define({
	name = "emotefit",
	key = "emoteFit",
	title = "Emote button test",
	about = "Emote Vision's buttons fit their names in every card style, sizes 100% and 150%; nothing to do",
	needs = "Out of a fight",
	-- (The face button icons are on the buttons only in gamepad mode.)
	gamepad = true,
	files = { "Visions/EmoteVision.lua", "Skin.lua" },
	context = function()
		return ("emote cards: %d, locale %s, text scale %s, pad %s"):format(#LOOKS * #SIZES * #SETS, tostring(GetLocale()),
			tostring(ns.VisionTextScale and ns.VisionTextScale()), tostring(GetCVarBool and GetCVarBool("GamePadEnable")))
	end,
	finish = function() PutBack() end,
	steps = steps,
})

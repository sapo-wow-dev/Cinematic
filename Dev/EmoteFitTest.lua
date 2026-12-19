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
-- Into CinematicDB.emoteFitLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local LOOKS = { "classic2", "classic", "parchment", "bubble", "subtitle", "banner", "wheel",
	"lootgold", "lootsilver", "recipe", "scroll", "lootwin", "cosmetic" }
local TITLES = { classic2 = "Classic", classic = "Classic (old)", parchment = "Parchment letter", bubble = "Speech bubble", subtitle = "Subtitle",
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
		if key == "emoteVisionPortrait" then return true end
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
		icon = "Interface\\Icons\\INV_Misc_QuestionMark", line = "thanks you.", emotes = case.emotes, test = true })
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
			do
			for _, each in ipairs(list) do
					local size, emotes = each.size, each.emotes
				n = n + 1
				local case = { look = look, size = size, emotes = emotes, name = each.name }
				-- (The menu look the panel buttons wear, as Skin.lua holds it and as
				-- it'd be read now: they went from the game's to flat mid-run once.)
				Say(("card %d: %s, size %d%%, %d emotes, menu look %s (now %s)"):format(n, look, size * 100, #emotes,
					tostring(ns.CurrentMenuSkin and ns.CurrentMenuSkin()), tostring(ns.MenuSkin and ns.MenuSkin())))
				local card, errors = ShowCase(case)
				r:Sleep(SHOW_AT)
				local label = ("%s, size %d%%, %d emotes%s"):format(TITLES[look], size * 100, #emotes, each.name and ", name with its realm" or "")
				if InCombatLockdown() then return r:Skip("a fight began: the rest of this style left") end
				if card and card:IsShown() then
					local problems = ns.EmoteCardChecks.Measure(case, card, Say)
					r:Verdict(problems == 0, ("%s: %d problem(s)"):format(label, problems))
					if not IconButton(card) then r:Fail(label .. ": no pad icon on the card") end
					-- (The test's box out of the card's shot, as the old run had it.)
					if ns.PadTestBoxHide then ns.PadTestBoxHide() end
					r:Shot(label, { behind = card })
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

-- (Written out, not built in a loop: the test queue picks a step by its key
-- and can't read keys made in a loop.)
local SECONDS = 5 * (SHOW_AT + 2)
local steps = {
	{ key = "classic2", title = TITLES.classic2 .. ": four cards", seconds = SECONDS, run = Style("classic2") },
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

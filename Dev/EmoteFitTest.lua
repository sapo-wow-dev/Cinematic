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
-- A kit test (Dev/TestKit.lua), one step per style, four cards each:
--   1 classic  2 parchment  3 bubble  4 subtitle  5 banner  6 wheel
-- Into CinematicDB.emoteFitLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local LOOKS = { "classic", "parchment", "bubble", "subtitle", "banner", "wheel" }
local TITLES = { classic = "Classic", parchment = "Parchment letter", bubble = "Speech bubble", subtitle = "Subtitle",
	banner = "Banner", wheel = "Wheel" }
local SIZES = { 1, 1.5 }
-- (The thank card's own three, and six of the longest names.)
local SETS = {
	{ "YW", "BOW", "SMILE" },
	{ "YW", "CONGRATULATE", "HIGHFIVE", "APPLAUD", "CURTSEY", "WELCOME" },
}
local SHOW_AT = 1.2 -- seconds into each card: measured and shot (faded in by then)
local SLACK = 1 -- pixels a measure may be off by

local run -- { r, oldOpt, oldLook }: while the test runs

local function Say(text)
	if run and run.r then run.r:Log(text) end
end

local function Rect(region)
	local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
	if not (left and right and top and bottom) then return nil end
	return { left = left, right = right, top = top, bottom = bottom }
end
local function Overlap(a, b)
	return a and b and math.min(a.right, b.right) - math.max(a.left, b.left) > SLACK
		and math.min(a.top, b.top) - math.max(a.bottom, b.bottom) > SLACK
end

-- The card's shown buttons: each with its name's text, the font string.
local function Buttons(card)
	local list = {}
	for _, group in ipairs({ card.buttons or {}, card.words or {} }) do
		for _, button in ipairs(group) do
			if button:IsShown() then
				local text = button.text or (button.GetFontString and button:GetFontString())
				if text then list[#list + 1] = { button = button, text = text } end
			end
		end
	end
	return list
end

-- One card measured: a line per button, and its problems counted.
local function Measure(case, card)
	local problems = 0
	local look = case.look
	-- (Where the buttons should stay: the panel the card draws, the bubble's
	-- starting past the face that sits outside it.)
	local area = Rect(look == "bubble" and card.bubble or card)
	local list = Buttons(card)
	local face = look == "wheel" and card.portrait and card.portrait:IsShown() and Rect(card.portrait)
	if #list ~= #case.emotes then
		Say(("  %d buttons shown for %d emotes (one this client hasn't?)"):format(#list, #case.emotes))
	end
	for i, each in ipairs(list) do
		local box, text = each.button, each.text
		local wide, need = box:GetWidth(), text:GetStringWidth()
		local cut = text.IsTruncated and text:IsTruncated() or false
		local word = text:GetText() or "?"
		-- (Room each side: a panel's or tab's edge; a bare word needs none.)
		local pad = (box.edges or box.back) and 4 or 0
		if box.GetFontString and box:GetFontString() == text then pad = 6 end
		local bad = {}
		if need > wide - pad * 2 + SLACK then bad[#bad + 1] = ("name %.0f wider than its room %.0f"):format(need, wide - pad * 2) end
		if cut then bad[#bad + 1] = "name cut short" end
		local rect = Rect(box)
		if look ~= "wheel" and rect and area and (rect.left < area.left - SLACK or rect.right > area.right + SLACK
			or rect.bottom < area.bottom - SLACK) then
			bad[#bad + 1] = ("out past the card (%.0f..%.0f, card %.0f..%.0f)"):format(rect.left, rect.right,
				area.left, area.right)
		end
		for j = i + 1, #list do
			if Overlap(rect, Rect(list[j].button)) then
				bad[#bad + 1] = "covers " .. (list[j].text:GetText() or "?")
			end
		end
		-- (The face is round, in its ring: the button's nearest point to its
		-- middle inside the ring's circle.)
		if face and rect then
			local cx, cy = (face.left + face.right) / 2, (face.top + face.bottom) / 2
			local radius = (face.right - face.left) / 2 + 2
			local nx = math.max(rect.left - cx, 0, cx - rect.right)
			local ny = math.max(rect.bottom - cy, 0, cy - rect.top)
			if nx * nx + ny * ny < (radius - SLACK) ^ 2 then bad[#bad + 1] = "covers the face" end
		end
		problems = problems + #bad
		Say(("  %s: %s (button %.0f, name %.0f)%s"):format(#bad > 0 and "BAD" or "ok", word, wide, need,
			#bad > 0 and (" - " .. table.concat(bad, "; ")) or ""))
	end
	-- (The name over the buttons: cut short with "..." when long; a note, not
	-- counted.)
	if card.name and card.name.IsTruncated and card.name:IsTruncated() then
		Say(("  note: the name \"%s\" is cut short (%s wide, %s room)"):format(tostring(card.name:GetText() or "?"),
			tostring(card.name.GetUnboundedStringWidth and card.name:GetUnboundedStringWidth() or 0),
			tostring(card.name:GetWidth())))
	end
	return problems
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
	local ok, shown, card = pcall(ns.EmoteFitShow, { kind = "Emote", name = "Someone Longername", class = "PALADIN",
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

-- One style's four cards: sizes 100% and 150%, short and long emotes.
local function Style(look)
	return function(r)
		if InCombatLockdown() then return r:Skip("in a fight: the cards wait for out of one") end
		if not (ns.EmoteFitShow and ns.EmoteOpt and ns.StyleLook) then return r:Skip("Emote Vision isn't loaded") end
		run = run or { oldOpt = ns.EmoteOpt, oldLook = ns.StyleLook }
		run.r = r
		local n = 0
		for _, size in ipairs(SIZES) do
			for _, emotes in ipairs(SETS) do
				n = n + 1
				local case = { look = look, size = size, emotes = emotes }
				-- (The menu look the panel buttons wear, as Skin.lua holds it and as
				-- it'd be read now: they went from the game's to flat mid-run once.)
				Say(("card %d: %s, size %d%%, %d emotes, menu look %s (now %s)"):format(n, look, size * 100, #emotes,
					tostring(ns.CurrentMenuSkin and ns.CurrentMenuSkin()), tostring(ns.MenuSkin and ns.MenuSkin())))
				local card, errors = ShowCase(case)
				r:Sleep(SHOW_AT)
				local label = ("%s, size %d%%, %d emotes"):format(TITLES[look], size * 100, #emotes)
				if InCombatLockdown() then return r:Skip("a fight began: the rest of this style left") end
				if card and card:IsShown() then
					local problems = Measure(case, card)
					r:Verdict(problems == 0, ("%s: %d problem(s)"):format(label, problems))
					-- (The test's box out of the card's shot, as the old run had it.)
					if ns.PadTestBoxHide then ns.PadTestBoxHide() end
					r:Shot(label, { behind = card })
					if ns.padTestBox then ns.padTestBox:Show() end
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

local steps = {}
for _, look in ipairs(LOOKS) do
	steps[#steps + 1] = { key = look, title = TITLES[look] .. ": four cards", seconds = 4 * (SHOW_AT + 2), run = Style(look) }
end

ns.TestKit.Define({
	name = "emotefit",
	key = "emoteFit",
	title = "Emote button test",
	about = "Emote Vision's buttons fit their names in every card style, sizes 100% and 150%; nothing to do",
	needs = "Out of a fight",
	files = { "Visions/EmoteVision.lua", "Skin.lua" },
	context = function()
		return ("emote cards: %d, locale %s, text scale %s, pad %s"):format(#LOOKS * #SIZES * #SETS, tostring(GetLocale()),
			tostring(ns.VisionTextScale and ns.VisionTextScale()), tostring(GetCVarBool and GetCVarBool("GamePadEnable")))
	end,
	finish = function() PutBack() end,
	steps = steps,
})

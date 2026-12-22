-- The measuring behind Emote Vision's card tests: one card read back and its
-- problems found (text cut or past its room, a button over another, art and text
-- not inside each other, a row on the timer bar...). Shared by the in-game test
-- (Dev/EmoteFitTest.lua) and the offline Emote Vision lab
-- (Tools/style-lab/emote_dump.lua), so the two never drift. Dev copy only.
local _, ns = ...

local SLACK = 1 -- pixels a measure may be off by
local say = function() end -- where Measure writes its lines (set per call)
local function Say(text) say(text) end
-- Whether a font string shows less than its words: the game says so; the
-- offline stand-in doesn't, so its words' width against its room.
local function Cut(text)
	if text.IsTruncated then
		local cut = text:IsTruncated()
		-- (The offline stand-in's catch-all answers with a table: not an answer.)
		if type(cut) == "boolean" then return cut end
	end
	-- (The stand-in knows a wrapped text's second line is shown, not cut.)
	if text.wrapOk == true then return false end
	local room = text:GetWidth() or 0
	return room > 0 and (text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or 0) > room + SLACK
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

-- Whether a rect holds another (SLACK to spare).
local function Holds(outer, inner)
	return outer and inner and inner.left >= outer.left - SLACK and inner.right <= outer.right + SLACK
		and inner.top <= outer.top + SLACK and inner.bottom >= outer.bottom - SLACK
end
-- A text's own box (as wide as its words, as tall as they stand), not its room.
local function TextRect(text)
	if not (text and text:IsShown()) then return nil end
	local left, top = text:GetLeft(), text:GetTop()
	if not (left and top) then return nil end
	local wide = math.min(text:GetStringWidth() or 0, (text:GetRight() or left) - left)
	return { left = left, right = left + math.max(wide, 1), top = top, bottom = top - (text:GetStringHeight() or 0) }
end

-- The game-art looks: what a look at the shot would show as wrong, measured.
-- The art drawn (its sheet loaded, a size), the face inside its frame and the
-- art, every text inside the art and clear of the others and of the face, the
-- emote column under the line. Says a line per problem; gives how many.
local function ArtChecks(card, case)
	local bad = {}
	local art = Rect(card.art)
	if not art or art.right - art.left < 20 or art.top - art.bottom < 20 then
		bad[#bad + 1] = "the art has no size"
	end
	if not card.art:GetTexture() then bad[#bad + 1] = "the art has no sheet (a missing file draws nothing)" end
	local face = card.portrait:IsShown() and Rect(card.portrait) or nil
	if card.portrait:IsShown() and not card.portrait:GetTexture() then bad[#bad + 1] = "the face has no picture" end
	if face and art and not Holds(art, face) then bad[#bad + 1] = "the face sticks out of the art" end
	local frame = card.artFrame:IsShown() and Rect(card.artFrame) or nil
	if card.artFrame:IsShown() and not card.artFrame:GetTexture() then bad[#bad + 1] = "the face's frame has no sheet" end
	if frame and face and not Holds(frame, face) then bad[#bad + 1] = "the face sticks out of its frame" end
	if frame and not Holds(Rect(card), frame) then bad[#bad + 1] = "the face's frame is out past the card" end
	local texts = { heading = TextRect(card.heading), name = TextRect(card.name), line = TextRect(card.line) }
	for _, key in ipairs({ "heading", "name", "line" }) do
		local box = texts[key]
		if box and art and not Holds(art, box) then
			bad[#bad + 1] = ("the %s runs out of the art (%.0f..%.0f, art %.0f..%.0f; %.0f..%.0f high)"):format(key, box.left,
				box.right, art.left, art.right, box.bottom, art.bottom)
		end
		if box and (Overlap(box, face) or Overlap(box, frame)) then bad[#bad + 1] = "the " .. key .. " covers the face" end
	end
	for _, pair in ipairs({ { "heading", "name" }, { "name", "line" }, { "heading", "line" } }) do
		if Overlap(texts[pair[1]], texts[pair[2]]) then bad[#bad + 1] = ("the %s covers the %s"):format(pair[1], pair[2]) end
	end
	-- (An emote column: its first row under the line, none over the art's edge.)
	local first
	for _, word in ipairs(card.words or {}) do
		if word:IsShown() then
			local rect = Rect(word)
			if rect and (not first or rect.top > first.top) then first = rect end
		end
	end
	if first and Overlap(texts.line, first) then bad[#bad + 1] = "the line runs down onto the emotes" end
	-- (Seen in run q6936's shots, 2026-12-18, missed above: a line on the art's
	-- lower border, a line wrapped to two, a line touching the first emote.)
	if card.textBottom and art then
		local limit = art.top - card.textBottom
		for _, key in ipairs({ "heading", "name", "line" }) do
			local box = texts[key]
			if box and box.bottom < limit - SLACK then
				bad[#bad + 1] = ("the %s runs onto the art's lower border (%.0f, border at %.0f)"):format(key, box.bottom, limit)
			end
		end
	end
	local _, lineSize = card.line:GetFont()
	if texts.line and lineSize and texts.line.top - texts.line.bottom > lineSize * 2.6 then
		bad[#bad + 1] = ("the line wraps to three lines or more (%.0f high, font %.0f)"):format(
			texts.line.top - texts.line.bottom, lineSize)
	end
	if first and texts.line and texts.line.bottom < first.top + 2 and texts.line.bottom > first.bottom then
		bad[#bad + 1] = ("the line is %.0f from the first emote (under 2)"):format(texts.line.bottom - first.top)
	end
	-- (Seen in run qa20d's shots, 2026-12-18, missed by the checks above: a last
	-- row on the timer bar, a name cut short at 100%.)
	local bar = card.bar:IsShown() and Rect(card.bar) or nil
	for _, word in ipairs(card.words or {}) do
		if word:IsShown() and bar and Overlap(Rect(word), bar) then
			bad[#bad + 1] = "an emote covers the timer bar (" .. tostring(word.text:GetText()) .. ")"
		end
	end
	-- (At every size now: run qc031 showed "Someone Longername-Ta..." on three toasts at 150%, only a note.)
	if case and Cut(card.name) then
		bad[#bad + 1] = "the name is cut short at " .. tostring(case.size * 100) .. "% (" .. tostring(card.name:GetText()) .. ")"
	end
	for _, line in ipairs(bad) do Say("  BAD art: " .. line) end
	return #bad
end

-- What a player sees as unprofessional, measured (asked for by the user, 2026-12-18, of the
-- first Classic's card): hard square corners, emotes hanging in the air with no panel or
-- tray behind them, and a text or picture running over another frame or the card's edge.
-- STRICT looks (the restyled ones) fail on each; the others only say so as a note, until
-- they are restyled too.
local STRICT = { classic2 = true, classiciron = true, quest = true, parchment = true, bubble = true, subtitle = true, banner = true, wheel = true,
	lootgold = true, lootsilver = true, recipe = true, scroll = true, lootwin = true, cosmetic = true }
local ROUND = { "Tooltip-Border", "Tooltips", "DialogBox-Gold-Border" } -- (edge files with rounded corners)
local function Rounded(info)
	local file = type(info) == "table" and info.edgeFile
	if type(file) ~= "string" then return false end
	for _, part in ipairs(ROUND) do
		if file:find(part, 1, true) then return true end
	end
	return false
end
local function Backdrop(frame)
	if not (frame and frame.IsShown and frame:IsShown()) then return nil end
	if rawget(frame, "emoteRound") == true then return nil end -- (the round art: no backdrop left)
	local info = rawget(frame, "backdropInfo")
	if type(info) ~= "table" and frame.GetBackdrop then
		local got = frame:GetBackdrop()
		info = type(got) == "table" and got.bgFile and got or nil
	end
	return type(info) == "table" and info or nil
end
local function Shape(card, case)
	local look = case.look
	local bad = {}
	local cardBox = Rect(card)
	-- Square corners: the panel's and the tray's edge a plain line (or none), the emotes square tabs.
	local panelInfo = Backdrop(card.panel)
	-- (The addon's own round art (ns.EmoteRounded) is no backdrop: its frame says so.)
	local panelRound = card.panel.emoteRound == true and card.panel:IsShown()
	if panelInfo and not Rounded(panelInfo) then bad[#bad + 1] = "square corners: the panel has no rounded edge" end
	local trayInfo = Backdrop(card.tray)
	if trayInfo and not Rounded(trayInfo) then bad[#bad + 1] = "square corners: the tray has no rounded edge" end
	for _, each in ipairs(Buttons(card)) do
		local box = each.button
		local square = box.back and box.back:IsShown() or (box.edges and box.edges[1] and box.edges[1]:IsShown())
		if square and not (box.pill and box.pill:IsShown()) then
			bad[#bad + 1] = "square corners: an emote is a square tab (" .. tostring(each.text:GetText()) .. ")"
			break
		end
	end
	-- Hanging in the air: each emote inside some backing (the tray, panel, art or bubble).
	local backings = {}
	for _, frame in ipairs({ card.tray, card.panel, card.bubble, card.art, card.quest }) do
		if frame and frame:IsShown() and (frame ~= card.panel or panelInfo or panelRound) and Rect(frame) then
			backings[#backings + 1] = Rect(frame)
		end
	end
	if card.shade and card.shade[1] and card.shade[1]:IsShown() then backings[#backings + 1] = cardBox end
	if card.disc and card.disc:IsShown() and look == "wheel" then backings[#backings + 1] = cardBox end
	for _, each in ipairs(Buttons(card)) do
		local rect = Rect(each.button)
		local held = false
		-- (The wheel's buttons sit on the disc's rim, each a solid rounded box: held if it overlaps the disc.)
		if look == "wheel" and rect and card.disc and card.disc:IsShown() and Rect(card.disc) then
			local disc, back = Rect(card.disc), each.button.pill
			if back and back:IsShown() and Overlap(disc, rect) then held = true end
		end
		for _, back in ipairs(backings) do
			if Holds(back, rect) then held = true break end
		end
		if rect and not held then
			bad[#bad + 1] = "hanging in the air: " .. tostring(each.text:GetText()) .. " is not inside any panel, tray or art"
		end
		-- (and an emote with a tray: inside it with room, not on its curve)
		if rect and card.tray:IsShown() and Rect(card.tray) then
			local tray = Rect(card.tray)
			if rect.left < tray.left + 3 or rect.right > tray.right - 3 or rect.top > tray.top - 3 or rect.bottom < tray.bottom + 3 then
				bad[#bad + 1] = "an emote touches the tray's edge: " .. tostring(each.text:GetText())
			end
		end
	end
	-- The drain line too: on a backing, not floating in the air under the tray (2026-12-18, the recipe toast).
	if card.bar and card.bar:IsShown() and Rect(card.bar) and look ~= "wheel" then
		local held, line = false, Rect(card.bar)
		for _, back in ipairs(backings) do
			if Holds(back, line) then held = true break end
		end
		if not held then bad[#bad + 1] = "hanging in the air: the drain line is not inside any panel, tray or art" end
	end
	-- Sticking out: no emote and no word past the card's own edge (the wheel's side emotes and a long
	-- name did, run q90b0), and no word in the last 10 of an art look's piece (its border: the scroll's name touched it).
	if cardBox then
		for _, each in ipairs(Buttons(card)) do
			local rect = Rect(each.button)
			if rect and not Holds(cardBox, rect) then
				bad[#bad + 1] = "sticks out: " .. tostring(each.text:GetText()) .. " runs past the card's edge"
			end
		end
		local artBox = card.art:IsShown() and Rect(card.art) or nil
		local boxes = {}
		for _, key in ipairs({ "heading", "name", "line" }) do
			local text = card[key]
			if text:IsShown() and text:GetLeft() and (text:GetStringWidth() or 0) > 0 then
				local box = TextRect(text)
				if text.GetJustifyH and text:GetJustifyH() == "CENTER" then
					local middle = (text:GetLeft() + text:GetRight()) / 2
					local half = math.min(text:GetStringWidth(), text:GetRight() - text:GetLeft()) / 2
					box.left, box.right = middle - half, middle + half
				end
				boxes[key] = box
				if not Holds(cardBox, box) then bad[#bad + 1] = "sticks out: the " .. key .. " runs past the card's edge" end
				if artBox and box.right > artBox.right - 10 then bad[#bad + 1] = "overlap: the " .. key .. " touches the art's border" end
			end
		end
		-- (The name on the line: a wrapped name ran onto "thanks you." in the loot window, run q2ff3.)
		if boxes.name and boxes.line and Overlap(boxes.name, boxes.line) then bad[#bad + 1] = "overlap: the name runs into the line" end
		-- (The quest window: the name whole in the title bar, clear of the ring and the close
		-- button; the line clear of the ring; no emote on either.)
		if look == "quest" then
			-- (Its emotes in a tray, the timer line under it.)
			local tray = card.tray:IsShown() and Rect(card.tray) or nil
			if not tray then bad[#bad + 1] = "quest: no tray behind the emotes" end
			if tray and card.bar:IsShown() and Rect(card.bar) and Overlap(Rect(card.bar), tray) then
				bad[#bad + 1] = "overlap: the drain line runs into the tray"
			end
			if tray and boxes.line and Overlap(boxes.line, tray) then bad[#bad + 1] = "overlap: the tray covers the line" end
			local ring = card.portrait:IsShown() and Rect(card.portrait) or nil
			local close = card.close:IsShown() and Rect(card.close) or nil
			-- (A scaled button answers in its own units: into the card's.)
			local scale = close and card.close:GetScale() or 1
			if close then
				for side, at in pairs(close) do close[side] = at * scale end
			end
			for _, key in ipairs({ "name", "line" }) do
				if boxes[key] and ring and Overlap(boxes[key], ring) then bad[#bad + 1] = "overlap: the " .. key .. " covers the face" end
				if boxes[key] and close and Overlap(boxes[key], close) then bad[#bad + 1] = "overlap: the " .. key .. " covers the close button" end
			end
			if Cut(card.name) then bad[#bad + 1] = "overlap: the name is cut short in the title bar" end
			for _, each in ipairs(Buttons(card)) do
				local rect = Rect(each.button)
				if rect and ring and Overlap(rect, ring) then bad[#bad + 1] = "overlap: " .. tostring(each.text:GetText()) .. " covers the face" end
				if rect and boxes.line and Overlap(rect, boxes.line) then bad[#bad + 1] = "overlap: " .. tostring(each.text:GetText()) .. " covers the line" end
			end
		end
	end
	-- Overlapping: the texts and the face over each other, and nothing within 4 of the card's rounded edge.
	local face = card.portrait:IsShown() and Rect(card.portrait) or nil
	local edge = cardBox and { left = cardBox.left + 4, right = cardBox.right - 4, top = cardBox.top - 4, bottom = cardBox.bottom + 4 }
	for _, key in ipairs({ "heading", "name", "line" }) do
		-- (Only a left-aligned text's box is its words: a centered one's starts at its room's edge.)
		local left = card[key].GetJustifyH and card[key]:GetJustifyH() == "LEFT"
		local box = left and TextRect(card[key]) or nil
		if box and face and Overlap(box, face) and look ~= "wheel" then bad[#bad + 1] = "overlap: the " .. key .. " covers the face" end
		if box and edge and card.art and not card.art:IsShown() and not Holds(edge, box) and look ~= "bubble" then
			bad[#bad + 1] = "overlap: the " .. key .. " touches the card's edge"
		end
		if box and card.tray:IsShown() and Overlap(box, Rect(card.tray)) then bad[#bad + 1] = "overlap: the " .. key .. " runs into the tray" end
	end
	if face and edge and card.art and not card.art:IsShown() and not Holds(edge, face) and look ~= "bubble" and look ~= "quest" then
		bad[#bad + 1] = "overlap: the face touches the card's edge"
	end
	-- (A line cut to "..." : what the first Classic did at 150% on a long one.)
	-- (The game-art looks let a long line wrap onto a second line above the art's border: ArtChecks
	-- fails one that ends past textBottom or runs to three lines.)
	if card.line:IsShown() and not (card.textBottom and card.art:IsShown()) and Cut(card.line) then bad[#bad + 1] = "overlap: the line is cut short" end
	local strict = STRICT[look]
	for _, line in ipairs(bad) do Say((strict and "  BAD shape: " or "  note: shape: ") .. line) end
	return strict and #bad or 0
end

-- The pad's icon inside a button's name, as tall as it is drawn (it's square:
-- its width alone, in the button's own font). The game draws an inline atlas
-- bigger with the font (24 x 24 at 12 pt), so at 150% the icons ran into the
-- row above while every width check passed (run qe24d, 2026-12-19). nil: none.
local function IconHigh(text)
	local words = text:GetText()
	local icon = words and (words:match("|A.-|a") or words:match("|T.-|t"))
	if not icon then return nil end
	text:SetText(icon)
	local high = (text.GetUnboundedStringWidth or text.GetStringWidth)(text)
	text:SetText(words)
	return high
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
		local cut = Cut(text)
		local word = text:GetText() or "?"
		-- (Room each side: a panel's or tab's edge; a bare word needs none.)
		local pad = (box.edges or box.back) and 4 or 0
		if box.GetFontString and box:GetFontString() == text then pad = 6 end
		local bad = {}
		if need > wide - pad * 2 + SLACK then bad[#bad + 1] = ("name %.0f wider than its room %.0f"):format(need, wide - pad * 2) end
		if cut then bad[#bad + 1] = "name cut short" end
		local icon = IconHigh(text)
		if icon and icon > box:GetHeight() + SLACK then
			bad[#bad + 1] = ("icon %.0f tall in a button %.0f high: runs into the row above and below"):format(icon, box:GetHeight())
		end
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
		Say(("  %s: %s (button %.0f x %.0f, name %.0f%s)%s"):format(#bad > 0 and "BAD" or "ok", word, wide, box:GetHeight(), need,
			icon and (", icon %.1f"):format(icon) or "", #bad > 0 and (" - " .. table.concat(bad, "; ")) or ""))
	end
	-- (The name over the buttons: cut short with "..." when long; a note, not
	-- counted.)
	if card.name and Cut(card.name) then
		Say(("  note: the name \"%s\" is cut short (%s wide, %s room)"):format(tostring(card.name:GetText() or "?"),
			tostring(card.name.GetUnboundedStringWidth and card.name:GetUnboundedStringWidth() or 0),
			tostring(card.name:GetWidth())))
	end
	-- (Every card's texts, measured: the offline lab's word widths and heights
	-- are calibrated against these lines, Tools/style-lab/emote_dump.lua.)
	local sizes = {}
	for _, key in ipairs({ "heading", "name", "line" }) do
		local text = card[key]
		if text and text:IsShown() then
			sizes[#sizes + 1] = ("%s %.1f x %.1f (room %.0f, font %s)"):format(key, text:GetStringWidth() or 0,
				text:GetStringHeight() or 0, text:GetWidth() or 0, tostring(select(2, text:GetFont()) or "?"))
		end
	end
	Say("  texts: " .. table.concat(sizes, "; "))
	if card.art and card.art:IsShown() then problems = problems + ArtChecks(card, case) end
	-- (Every text of the card whole UTF-8: B134, a Russian first letter cut by byte.)
	local texts = { card.heading, card.name, card.line }
	for _, each in ipairs(Buttons(card)) do texts[#texts + 1] = each.text end
	for _, text in ipairs(texts) do
		local shown = text:GetText()
		if text:IsShown() and ns.Utf8Broken(shown) then
			Say(("  BAD broken UTF-8 (half a letter) in %q"):format(shown:sub(1, 40)))
			problems = problems + 1
		end
	end
	problems = problems + Shape(card, case)
	return problems
end


ns.EmoteCardChecks = {
	-- Measure(case, card, log): problems counted, a line each to log(text).
	Measure = function(case, card, log)
		say = log or say
		local n = Measure(case, card)
		say = function() end
		return n
	end,
}

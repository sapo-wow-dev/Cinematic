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
	if case and case.size == 1 and Cut(card.name) then
		bad[#bad + 1] = "the name is cut short at 100% (" .. tostring(card.name:GetText()) .. ")"
	end
	for _, line in ipairs(bad) do Say("  BAD art: " .. line) end
	return #bad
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

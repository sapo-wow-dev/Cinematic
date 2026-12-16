-- A card's small lines past the game's tallest font (120), offline, Lua 5.1
-- via run.py:
--   python -I Tools/offline/run.py Tools/offline/cardsmallbig.lua [forever|retail] < /dev/null
-- A player (2026-12-13) had a Discovered card's name at 300 and its small
-- lines bigger: "Discovered" drew blocky beside the sharp name. The name is
-- set at 120 and grown by its text scale; the small lines went to
-- SetPlateNameFont at their full size (SetTextHeight past 120). Now: both
-- lines over and under at 120 at most, grown by text scale; under 120 at
-- their size, text scale 1 (also after a big card on the same frame).
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	rawset(_G, "CreateFontFamily", false)
	C_Timer.After = function() end
end)
local failed = 0
local function Check(name, ok, detail)
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end

local M = wow.Methods
M.SetTextScale = function(self, scale) self._scale = scale end
M.GetTextScale = function(self) return rawget(self, "_scale") or 1 end
-- (The size asked of the font, whichever way it came: SetFont or SetTextHeight.)
local realSetFont = M.SetFont
M.SetFont = function(self, file, size, ...)
	self._asked = size
	if realSetFont then return realSetFont(self, file, size, ...) end
	return true
end
M.SetTextHeight = function(self, size) self._asked = size end

Check("the card drawing is there (Visions loaded)", ns.PlayCard ~= nil and ns.CardLookWith ~= nil)
if not (ns.PlayCard and ns.CardLookWith) then os.exit(1) end

local W, H = UIParent:GetWidth(), UIParent:GetHeight()
local frame = CreateFrame("Frame", nil, UIParent)
local function Play(size, small)
	-- (A boss card has both small lines: meta over the name, sub under it.)
	local look = ns.CardLookWith("discover", { Place = "screen", Style = "title", Anim = "fade", Size = size,
		SmallSize = small, Outline = 0, IconShow = false })
	ns.PlayCard(frame, look, W, H, 1, { meta = "Discovered", name = "FELWOOD", sub = "Kalimdor" })
	return frame.cue
end

for _, case in ipairs({ { 300, 2.5 }, { 300, 1 }, { 200, 2 } }) do
	local size, small = case[1], case[2]
	local cue = Play(size, small)
	for _, part in ipairs({ { "over (meta)", cue.meta, size * 0.36 }, { "under (sub)", cue.sub, size * 0.42 } }) do
		local label, line = part[1], part[2]
		local want = math.floor(part[3] * small + 0.5)
		local asked, scale = rawget(line, "_asked"), line:GetTextScale()
		local drawn = (asked or 0) * scale
		Check(("%d at %d%%: the line %s at 120 at most"):format(size, small * 100, label),
			type(asked) == "number" and asked <= 120, asked)
		Check(("%d at %d%%: the line %s drawn %d tall"):format(size, small * 100, label, want),
			math.abs(drawn - want) < 0.5, ("%s x %.3f = %.1f"):format(tostring(asked), scale, drawn))
	end
end

-- Small again on the same frame: no scale left over from the big one.
local cue = Play(36, 1)
for _, line in ipairs({ cue.meta, cue.sub }) do
	Check("a small card after a big one: text scale 1", line:GetTextScale() == 1, line:GetTextScale())
end

-- The name's width counted once. The game's GetStringWidth has the text
-- scale in (run q5313): a stand-in width of half the font a letter, times
-- the scale. A Chapter card's line under the name is 1.6 times its width
-- (when that's past 30% of the screen): at 300 (drawn at 65%: 195, font 120
-- x 1.625) it was 1.6 x the width x 1.625 again; after a big card, a small
-- one read at the big one's scale.
local function Letters(text)
	local _, n = tostring(text or ""):gsub("[^\128-\191]", "")
	return n
end
M.GetStringWidth = function(self)
	return Letters(rawget(self, "_text")) * 0.5 * (rawget(self, "_asked") or 12) * (rawget(self, "_scale") or 1)
end
local realSetText = M.SetText
M.SetText = function(self, text, ...)
	self._text = text
	if realSetText then return realSetText(self, text, ...) end
end
local NAME = "FELWOOD AND THE LONG ROAD"
local function Chapter(size)
	local look = ns.CardLookWith("discover", { Place = "screen", Style = "chapter", Anim = "fade", Size = size,
		SmallSize = 1, Outline = 0, IconShow = false })
	ns.PlayCard(frame, look, W, H, 1, { meta = "Discovered", name = NAME, sub = "" })
	return frame.cue
end
for _, size in ipairs({ 300, 120, 300 }) do
	local drawn = size * 0.65
	local font = math.min(math.floor(drawn + 0.5), 120)
	local wide = Letters(NAME) * 0.5 * font * (drawn > 120 and drawn / 120 or 1)
	local want = math.max(wide * 1.6, W * 0.3)
	local got = Chapter(size).lineWidth
	Check(("Chapter at %d: its line 1.6 x the name's width, once"):format(size),
		type(got) == "number" and math.abs(got - want) < 0.5, ("%s, want %.1f"):format(tostring(got), want))
end

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)

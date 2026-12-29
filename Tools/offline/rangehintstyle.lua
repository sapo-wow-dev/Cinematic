-- Range Hint Style (Style/RangeHintStyle.lua, the look in Visions/RangeHint.lua),
-- offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangehintstyle.lua [forever|retail]
-- Every option draws what it says on the mark: shapes and their weights,
-- size, color by custom / theme / class / school, opacity, glow, the spell's
-- icon (tint, round); the words (each kind, Too far / Too close on Forever
-- only, side, font, size, color, outline, shadow, case); the background
-- (pill, panel, border); motion (fade times, show after, hide after, rise,
-- grow, pulse); no sound (removed). The defaults draw the first
-- look; page off and each folder tab off give the defaults; a theme writes
-- the mark's colors and font; the page and its icon tab are wired.
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local client = arg and arg[1] or "forever"
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("CinematicDev.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "CinematicDev", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "CinematicDev")
wow.Fire("PLAYER_LOGIN")

local now = 1000
GetTime = function() return now end
local SPELLS = {
	[116] = { name = "Frostbolt", range = 30, min = 0, harmful = true, icon = "frostbolt-icon" },
	[75] = { name = "Auto Shot", range = 35, min = 5, harmful = true, icon = "autoshot-icon" },
	[99999] = { name = "Mystery Bolt", range = 30, min = 0, harmful = true, icon = "mystery-icon" },
}
local bars = { [1] = 116 }
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	local s = SPELLS[id]
	if s then return { name = s.name, maxRange = s.range, minRange = s.min } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.GetSpellTexture = function(id) return SPELLS[id] and SPELLS[id].icon end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] and SPELLS[id].harmful or false end
C_Spell.IsSpellHelpful = function() return false end
local answer = false
C_Spell.IsSpellInRange = function() return answer end
if client == "retail" then CheckInteractDistance = function() end end -- (blocked in fights: it says nothing there)
UnitExists = function(unit) return unit == "target" or unit == "player" end
UnitIsDeadOrGhost = function() return false end
UnitIsFriend = function(_, unit) return unit == "player" end -- (the target: an enemy)
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, U_CHAT_SCROLL_BUTTON = 1115, MAP_PING = 3175 }
local played = {}
PlaySound = function(id) played[#played + 1] = id end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then failed = failed + 1 end
end
local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.011 end

local RH = ns.RangeHint
Check(RH and ns.RangeHintDraw and ns.RangeHintMakeParts and ns.RangeHintLook, "the look's code loaded")
Check(ns.MakeRangeHintStylePreview ~= nil and ns.CreateRangeHintStylePanel == nil, "its preview loaded (Style module), no Style page of its own")
if not (RH and ns.RangeHintDraw) then print("FAIL stopping"); os.exit(1) end

-- Records what the drawing sets on each part (the stand-in's setters keep nothing).
-- A part with a gold rim (ns.RangeArtPair) keeps its pair's methods: the
-- recorders go under them (core<Method>), and the rim is recorded too (rec.rim).
local PAIRED = { "SetAlpha", "SetTexture", "SetTexCoord", "Show", "Hide", "SetShown" }
local function Record(object)
	local rec = { shown = true }
	local pair = object.rim and {}
	if pair then for _, m in ipairs(PAIRED) do pair[m] = object[m] end end
	object._rec = rec
	object.SetAlpha = function(_, a) rec.alpha = a end
	object.SetTexture = function(_, v) rec.texture = v end
	object.SetVertexColor = function(_, r, g, b, a) rec.color = { r, g, b, a } end
	object.SetDesaturated = function(_, v) rec.desat = v end
	object.SetSize = function(_, w, h) rec.size = { w, h } end
	object.SetWidth = function(_, w) rec.width = w end
	object.SetHeight = function(_, h) rec.height = h end
	object.Show = function() rec.shown = true end
	object.Hide = function() rec.shown = false end
	object.SetShown = function(_, v) rec.shown = v and true or false end
	object.IsShown = function() return rec.shown end
	object.ClearAllPoints = function() rec.points = {} end
	object.SetPoint = function(_, ...) rec.points = rec.points or {}; rec.points[#rec.points + 1] = { ... } end
	object.SetAllPoints = function() rec.all = true end
	object.SetTextColor = function(_, r, g, b) rec.textColor = { r, g, b } end
	object.SetFont = function(_, file, size, flags) rec.font = { file, size, flags } end
	object.SetShadowOffset = function(_, x, y) rec.shadow = { x, y } end
	object.SetText = function(_, t) rec.text = t end
	object.GetText = function() return rec.text end
	object.AddMaskTexture = function() rec.masked = true end
	object.RemoveMaskTexture = function() rec.masked = false end
	if pair then
		for _, m in ipairs(PAIRED) do
			if object[m] ~= pair[m] then -- (only the ones recorded: the rest keep their core methods)
				object["core" .. m] = object[m]
				object[m] = pair[m]
			end
		end
		rec.rim = Record(object.rim)
	end
	return rec
end
local p = RH.parts
local shape, glow, text = Record(p.shape), Record(p.glow), Record(p.text)
local backs, edges = {}, {}
for i = 1, 3 do backs[i] = Record(p.back[i]) end
for i = 1, 4 do edges[i] = Record(p.edges[i]) end
Record(p.holder)

local db = ns.db
db.styleGeneral = true
db.handleRangeHint = true
db.outsideCineRange = true -- (Always, as a player from before: only in CineMode since 510d8d2b, off here. 2026-12-26)
-- (The mark's own motion, apart from Show for at least, 2026-12-12, at 0 here: rangekeep.lua.)
for _, key in pairs(ns.RANGE_KEEP_KEY or {}) do db[key] = 0 end
db.showInRange = true
db.handleFrames = true
local function Draw(spell, why) return ns.RangeHintDraw(p, { spell = spell or 116, why = why or "out of range" }) end
local function Set(key, value) db[key] = value; return Draw() end
-- Reset(): every look setting on its default but Shows on Spell name, so the
-- checks below have words to draw. Reset(true): the defaults alone (Shows:
-- None since 2026-12-03, the user: "make the default chevron not have the text").
local function Reset(bare)
	for key in pairs(ns.RANGE_STYLE_TAB_OF) do db[key] = nil end
	for i = 1, 5 do db[("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, i)] = nil end
	db.rangeHintStyle = true
	if not bare then db.rangeHintText = "spell" end
end

-- The defaults: the first look, the spell's icon alone (the mark's only
-- shape since 2026-12-05, the user: Shape and Line gone with Under you's Mark).
Reset(true)
local w, h = Draw()
Check(shape.texture == "frostbolt-icon" and shape.desat == false and shape.shown,
	"default: the spell's icon, not greyed (" .. tostring(shape.texture) .. ")")
Check(shape.rim and shape.rim.texture == nil, "default: no gold rim over the icon (" .. tostring(shape.rim and shape.rim.texture) .. ")")
-- (36 px, 150%, since 2026-12-03: at 24 the two-layer art was lost, run q57bb.)
Check(shape.size and shape.size[1] == 36, "default: 36 px (150%)")
Check(shape.color[1] == 1 and shape.color[2] == 1 and shape.color[3] == 1, "default: the icon in its own colors, as its picture")
Check(not glow.shown, "default: no glow")
Check(not text.shown, "default: no words, the icon alone (" .. tostring(text.text) .. ")")
Check(ns.RangeHintLook.rangeHintText == "none", "default: Shows reads None")
Check(not backs[1].shown and not edges[1].shown, "default: nothing behind it, no border")
Check(w == 36 and h == 36, ("default: the frame fits the chevron alone (%s x %s)"):format(tostring(w), tostring(h)))
-- Spell name picked: the words' own defaults.
Reset()
w, h = Draw()
Check(text.text == "Frostbolt" and text.shown, "Spell name: the spell's name")
Check(Near(text.textColor[2], 0.89) and Near(text.textColor[3], 0.4), "default: the words in a light gold")
Check(text.shadow and text.shadow[1] == 1 and text.shadow[2] == -1, "default: a shadow under the words")
Check(text.font and text.font[3] == "", "default: no outline")
local TH = math.ceil(p.text:GetStringHeight() or 0) -- (the stand-in's text height)
Check(w == 50 and h == 36 + TH,("Spell name: the frame fits the mark over the words (%s x %s)"):format(tostring(w), tostring(h)))

-- Shape and Line gone (2026-12-05): an old saved one draws nothing else.
Reset()
for _, s in ipairs({ "ring", "chevron", "none" }) do
	db.rangeHintWeight = "bold"
	Set("rangeHintShape", s)
	Check(shape.texture == "frostbolt-icon" and shape.shown,
		("an old Shape %s saved: still the spell's icon (%s)"):format(s, tostring(shape.texture)))
end
db.rangeHintShape, db.rangeHintWeight = nil, nil
-- Whatever Under you shows: the same icon (Edit Mode's sample, the preview).
for _, you in ipairs({ "trail:chevrons", "none", "spell" }) do
	db.rangeLookYou = you
	Draw()
	Check(shape.texture == "frostbolt-icon", ("Under you %s: the mark drawn as the icon"):format(you))
end
db.rangeLookYou = "spell"
-- The Mark part off: no mark, the words alone (where Shape None was).
Set(("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, 1), false)
Check(not shape.shown and not shape.rim.shown and text.shown, "Mark off: just the words (no rim left behind)")
Reset()
Draw()
Check(shape.rim.texture == nil, "Spell icon: no gold rim over it (" .. tostring(shape.rim.texture) .. ")")
Set("rangeHintIconTint", true)
Check(shape.desat == true and Near(shape.color[1], 1) and Near(shape.color[2], 0.82) and Near(shape.color[3], 0),
	"Spell icon tinted: greyed, in the Look picker's gold")
Set("rangeHintIconTint", false)
Check(shape.desat == false and shape.color[2] == 1, "Spell icon untinted: its own colors")
Set("rangeHintIconRound", true)
Check(shape.masked == true, "Round icon: cut round")
Set("rangeHintIconRound", false)
Check(shape.masked == false, "and square again")
db.rangeLookYou = nil
Reset()
Set("rangeHintScale", 2)
Check(shape.size[1] == 48, "Size 200%: 48 px")
Reset()

-- Colors (on the icon while it's tinted).
Set("rangeHintIconTint", true)
Set("rangeHintColorBy", "class")
Check(Near(shape.color[1], 0.25) and Near(shape.color[3], 0.92), "Color by class: the mage's")
Set("rangeHintColorBy", "school")
Check(Near(shape.color[1], 0.5) and Near(shape.color[2], 1) and Near(shape.color[3], 1), "Color by school: Frostbolt frost blue")
db.rangeHintR, db.rangeHintG, db.rangeHintB = 0.1, 0.2, 0.3
Draw(99999)
Check(Near(shape.color[1], 0.1) and Near(shape.color[3], 0.3), "a spell the school list doesn't know: the custom color")
local accent = ns.ThemeAccent and ns.ThemeAccent()
Set("rangeHintColorBy", "theme")
if type(accent) == "table" then
	Check(Near(shape.color[1], accent[1]), "Color by theme: the theme's accent")
else
	Check(Near(shape.color[1], 0.1), "Color by theme with the game's theme (no accent): the custom color")
end
Reset()
Set("rangeHintGlow", 0.6)
Check(glow.shown and glow.texture:find("RangeArt_dot_glow$") and Near(glow.color[4], 0.6)
	and Near(glow.size[1], 60), "Glow: the round glow behind the icon, 60%, drawn 1/0.6 as big")
Reset()

-- The words.
Set("rangeHintText", "words")
Check(text.text == "Out of range", "Shows: Out of range")
Set("rangeHintText", "spellrange")
Check(text.text == "Frostbolt (30 yd)", "Shows: spell and range")
Set("rangeHintText", "farclose")
Check(text.text == "Too far", "Shows: Too far")
Draw(116, "too close")
Check(text.text == "Too close", "Shows: Too close when too close")
Set("rangeHintText", "none")
Check(not text.shown and shape.shown, "Shows: none, just the mark")
Reset()
Set("rangeHintCase", "upper")
Check(text.text == "FROSTBOLT", "Letters: capitals")
Reset()
Set("rangeHintOutline", 2)
Check(text.font[3] == "THICKOUTLINE", "Outline: thick")
Set("rangeHintShadow", "none")
Check(text.shadow[1] == 0, "Shadow: none")
Set("rangeHintTextSize", 2)
Check(text.font[2] == 24, "Size 200%: the words twice as big")
Set("rangeHintTextColor", "mark")
Check(Near(text.textColor[2], 0.82) and Near(text.textColor[3], 0), "Words in the mark's color")
Set("rangeHintTextColor", "white")
Check(text.textColor[1] == 1 and text.textColor[3] == 1, "Words in white")
Reset()
Set("rangeHintSide", "left")
local tp = text.points and text.points[1]
Check(tp and tp[1] == "LEFT", "Side left: the words on the left")
w, h = Draw()
Check(w == 36 + 50 and h == 36,("side by side: the frame as wide as both (%s x %s)"):format(w, h))
Set("rangeHintSide", "above")
tp = text.points and text.points[1]
Check(tp and tp[1] == "TOP", "Side over: the words on top")
Reset()

-- The background.
Set("rangeHintBack", "pill")
Check(backs[1].shown and backs[2].shown and backs[3].shown and backs[1].texture:find("RangeArt_pill_core$"),
	"Soft pill: its two round ends and middle")
Check(Near(backs[2].color[4], 0.5), "at 50%")
Check(backs[2].rim.texture and backs[2].rim.texture:find("RangeArt_pill_rim$") and backs[2].rim.shown
	and Near(backs[2].rim.color[4], 0.8), "Soft pill: its gold edge, a little stronger than the glass (80%)")
w, h = Draw()
Check(w == 50 + 12 and h == 36 + TH + 12,"padding 6 round it")
Set("rangeHintBorder", "thin")
Check(not edges[1].shown, "a pill keeps its round edge: no line")
Set("rangeHintBack", "panel")
Check(backs[1].shown and not backs[2].shown and edges[1].shown and edges[1].color[1] == 0, "Panel with a thin dark line")
Check(backs[1].rim.texture == nil and not backs[2].rim.shown, "Panel: no pill edge left behind")
Set("rangeHintBorder", "mark")
Check(Near(edges[1].color[1], 1) and Near(edges[1].color[2], 0.82), "a line in the mark's color")
Reset()
-- A line is never thinner than one of the screen's pixels, nor thick where one unit does (run q69cc).
do
	local was = _G.GetPhysicalScreenSize
	for _, tall in ipairs({ 720, 1080, 1440, 2160 }) do
		for _, scale in ipairs({ 0.3, 0.448, 0.64, 1 }) do
			_G.GetPhysicalScreenSize = function() return tall * 16 / 9, tall end
			local line = ns.RangeLineOn({ GetEffectiveScale = function() return scale end })
			local pixels = line * scale * tall / 768
			Check(pixels >= 1 and (line == 1 or pixels < 1.1), ("a line at scale %g on %d"):format(scale, tall), pixels)
		end
	end
	_G.GetPhysicalScreenSize = was
end
-- A round icon's border is a ring on the icon, whatever lies behind it, never the square lines (the user, 2026-12-29).
Check(p.ring == nil, "no ring made before a round icon has a border")
for _, round in ipairs({ true, false }) do
	for _, border in ipairs({ "none", "thin", "mark" }) do
		for _, back in ipairs({ "none", "panel", "pill" }) do
			Set("rangeHintIconRound", round)
			Set("rangeHintBorder", border)
			Set("rangeHintBack", back)
			Draw()
			local ring = p.ring and p.ring:IsShown() and true or false
			local name = ("%s, border %s, background %s"):format(round and "round" or "square", border, back)
			Check(ring == (round and border ~= "none"), name .. ": the ring", tostring(ring))
			Check(edges[1].shown == (not round and border ~= "none" and back ~= "pill"), name .. ": the straight lines", tostring(edges[1].shown))
			if edges[1].shown then
				-- (With nothing behind it the line is just outside: the icon covered it.)
				local out, ok = back == "none" and 1 or 0, true
				for _, edge in ipairs(edges) do
					for _, at in ipairs(edge.points) do
						ok = ok and at[2] == p.holder and at[3] == (at[1]:find("LEFT") and -out or out) and at[4] == (at[1]:find("TOP") and out or -out) -- (no screen size here: lines of 1)
					end
				end
				Check(ok, name .. ": the lines " .. (out == 1 and "just outside the icon" or "on the panel's edge"))
			end
		end
	end
end
Reset()

-- Page off: the first look. A part's Enable off: that part OFF, not its
-- default (the user, 2026-11-25: "I have text disabled and I still see
-- text"; this check had said "Mark tab off: the default shape" before).
local function PartOff(n, off)
	local key = ("tabOn:%s:%d"):format(ns.RANGE_STYLE_TABS, n)
	if off then db[key] = false else db[key] = nil end
end
db.rangeHintText, db.rangeHintBack = "words", "pill"
PartOff(1, true)
db.rangeHintStyle = false
Draw()
Check(shape.texture == "frostbolt-icon" and shape.shown and not text.shown and not backs[1].shown,
	"page off: the first look, the icon alone (the Mark part's switch not read)")
PartOff(1, false)
db.rangeHintStyle = true
PartOff(2, true)
Draw()
Check(not text.shown and (text.text == "" or text.text == nil) and shape.shown, "Text off: no words at all, the mark still up")
Check(ns.RangeHintLook.rangeHintText == "none", "Text off: its Shows reads None, not Spell name")
PartOff(2, false)
db.rangeHintText = "spell" -- (picked: off must still hide it)
PartOff(2, true)
Draw()
Check(not text.shown, "Text off with Shows on its default (Spell name): still no words")
PartOff(2, false)
PartOff(1, true)
db.rangeHintGlow = 0.8
Draw()
Check(not shape.shown and not glow.shown and text.shown, "Mark off: no shape, no glow, the words still up")
PartOff(1, false)
PartOff(3, true)
Draw()
Check(shape.texture == "frostbolt-icon" and not backs[1].shown and not edges[1].shown, "Background off: nothing behind it")
PartOff(3, false)
PartOff(1, true); PartOff(2, true)
Draw()
Check(not shape.shown and not text.shown, "Mark and Text both off: nothing to see")
PartOff(1, false); PartOff(2, false)
-- (The page off wins: the first look whatever the parts say.)
PartOff(2, true)
db.rangeHintStyle = false
Draw()
Check(shape.shown and shape.texture == "frostbolt-icon" and not text.shown,
	"page off with Text off: the first look, the icon alone")
db.rangeHintStyle = true
PartOff(2, false)
Reset()

-- Motion: drive the live watcher with a clock.
-- (The confirm off: this is about the fades and the motion, which start from the first
-- out answer. The confirm's own checks: rangeblipmatrix.lua.)
RH.SetConfirm(0)
local frame = RH.frame
local function Run(seconds)
	local fn = frame:GetScript("OnUpdate")
	local t = 0
	while fn and t < seconds - 1e-9 do
		now = now + 0.05
		fn(frame, 0.05)
		t = t + 0.05
		fn = frame:GetScript("OnUpdate")
	end
end
-- (The live mark's alpha: the mark frame's, recorded.)
local live = { alpha = 0 }
local markFrame = p.holder
markFrame.SetAlpha = function(_, a) live.alpha = a end
markFrame.SetScale = function(_, s) live.scale = s end
local offsets = {}
markFrame.SetPoint = function(_, _, _, _, _, y) offsets[#offsets + 1] = y end
markFrame.ClearAllPoints = function() end
-- (The mark shows as Under you's Spell icon only since 2026-12-05, the Mark
-- choice gone: picked for its motion.)
db.rangeLookYou = "spell"
answer = true
RH.Fake(nil)
Run(1)
Check(live.alpha == 0, "(in range: nothing)")
db.rangeHintFadeIn = 0
answer = false
RH.Fake(nil)
Run(0.15)
Check(live.alpha == 1, "Fade in 0: up at once")
answer = true; Run(1)
db.rangeHintFadeIn = 1
answer = false; Run(0.5)
Check(live.alpha > 0.3 and live.alpha < 0.7, ("Fade in 1 s: halfway after half a second (%.2f)"):format(live.alpha))
answer = true; Run(2)
db.rangeHintFadeIn = 0
db.rangeHintDelay = 0.5
answer = false; Run(0.3)
Check(live.alpha == 0, "Show after 0.5 s: not yet at 0.3 s")
Run(0.5)
Check(live.alpha == 1, "and up after it")
answer = true; Run(1)
db.rangeHintDelay = 0
db.rangeHintHideAfter = 2
answer = false; Run(1)
Check(live.alpha == 1, "Hide after 2 s: up at 1 s")
Run(2)
Check(live.alpha == 0, "gone after 2 s out of range")
answer = true; Run(0.5)
answer = false; Run(0.3)
Check(live.alpha == 1, "back in range and out again: up again")
answer = true; Run(1)
db.rangeHintHideAfter = 0
db.rangeHintFadeIn = 1
db.rangeHintEnter = "rise"
for i = #offsets, 1, -1 do offsets[i] = nil end
answer = false; Run(0.3)
Check(offsets[#offsets] and offsets[#offsets] < 0, "Rise: below its spot while coming in")
Run(1)
Check(offsets[#offsets] == 0, "and at its spot once up")
answer = true; Run(2)
db.rangeHintEnter = "grow"
answer = false; Run(0.3)
Check(live.scale and live.scale < 1, "Grow: smaller while coming in")
Run(1)
Check(live.scale == 1, "and full size once up")
answer = true; Run(2)
db.rangeHintEnter = "fade"
db.rangeHintFadeIn = 0
db.rangeHintPulse = "start"
answer = false; Run(0.6)
local low = live.alpha
Check(low < 1, ("Pulse: breathes as it comes up (%.2f)"):format(low))
Run(4)
Check(live.alpha == 1, "First 3 seconds: then holds still")
answer = true; Run(1)
db.rangeHintPulse = "off"
db.rangeHintAlpha = 0.5
answer = false; Run(0.2)
Check(Near(live.alpha, 0.5), "Opacity 50%: up at half")
answer = true; Run(1)
db.rangeHintAlpha = nil
-- Motion off: no motion, whatever its settings say (up and gone at once).
db.rangeHintFadeIn, db.rangeHintDelay, db.rangeHintPulse, db.rangeHintEnter = 1, 0.5, "always", "rise"
PartOff(4, true)
answer = false; Run(0.1)
Check(live.alpha == 1 and offsets[#offsets] == 0, "Motion off: up at once, no delay, no rise, no pulse")
Run(2)
Check(live.alpha == 1, "Motion off: holds still (no pulse)")
answer = true; Run(0.1)
Check(live.alpha == 0, "Motion off: gone at once")
PartOff(4, false)
db.rangeHintFadeIn, db.rangeHintDelay, db.rangeHintPulse, db.rangeHintEnter = 0, 0, "off", "fade"
-- A look changed while the mark is up (from any page, no refresh called):
-- drawn within a quarter second. (Run q946a: Text off kept its words.)
answer = false; Run(0.5)
Check(text.shown, "(up, with its words)")
PartOff(2, true)
Run(0.3)
Check(not text.shown, "Text switched off while it's up: the words go within 0.3 s")
PartOff(2, false)
-- (The spell icon's tint, not the mark's shape: the mark shows only as the
-- spell icon since 2026-12-05.)
db.rangeHintIconTint = true
Run(0.3)
Check(shape.texture == "frostbolt-icon" and shape.desat == true, "the icon's tint changed while it's up: drawn within 0.3 s")
db.rangeHintIconTint = nil
db.rangeHintShape = "chevron"
answer = true; Run(1)

-- No sound (built, then removed 2026-11-25, the user): it comes up silent.
for i = #played, 1, -1 do played[i] = nil end
answer = false; Run(0.5)
Check(#played == 0 and ns.RangeHintCue == nil and ns.DEFAULTS.rangeHintSound == nil, "no sound as it comes up")
answer = true; Run(1)
Reset()

-- Too close: Forever only (a spell with a least range, the target near).
bars = { [1] = 75 }
wow.Fire("ACTIONBAR_SLOT_CHANGED")
db.rangeHintText = "farclose"
RH.FakeNear(true)
answer = false; Run(0.3)
local st = RH.State()
if client == "retail" then
	Check(st.why == "out of range", "retail: no Too close (its check is blocked in fights)")
else
	Check(st.why == "too close" and text.text == "Too close", "Forever: Auto Shot with the target near: Too close")
end
RH.FakeNear(false)
Run(0.3)
Check(RH.State().why == "out of range" and text.text == "Too far", "the target far: Too far")
RH.FakeNear(nil)
answer = true; Run(1)
bars = { [1] = 116 }
wow.Fire("ACTIONBAR_SLOT_CHANGED")
Reset()

-- The Test button's demo: up with no target needed, then gone.
-- luacheck: push ignore 121 122
UnitExists = function(unit) return unit == "player" end
RH.Demo(5)
Run(0.5)
Check(RH.State().why == "test" and live.alpha == 1, "Test: the mark up for 5 s")
Run(5)
Check(live.alpha == 0 and not RH.Demoing(), "and gone after")
UnitExists = function(unit) return unit == "target" or unit == "player" end
-- luacheck: pop

-- A theme writes the mark's look.
local forge = ns.StyleThemeByKey and ns.StyleThemeByKey("forge")
local fs = forge and forge.settings
Check(fs and fs.rangeHintStyle == true and fs.rangeHintColorBy == "custom" and Near(fs.rangeHintR, 1)
	and fs.rangeHintFont == "general", "Emberforge theme: the mark in its cast color, its font")
local game = ns.StyleThemeByKey and ns.StyleThemeByKey("game")
Check(game and game.settings.rangeHintR == nil, "The game's theme leaves the mark as it is")

-- Wiring.
Check(ns.SHARED_STYLE.rangeHintFont ~= nil, "its font can follow General's")

-- The one-time update (2026-12-03): a saved 100%, the old default, to the new
-- 150%, in the settings and every saved profile copy; any other size stays.
Check(ns.RangeMarkScaleUp ~= nil, "the mark size update is there (Migrations.lua)")
if ns.RangeMarkScaleUp then
	local old = { rangeHintScale = 1, profiles = { A = { rangeHintScale = 1 }, B = { rangeHintScale = 2 }, C = {} },
		profileResetPoints = { A = { settings = { rangeHintScale = 1 } } } }
	ns.RangeMarkScaleUp(old)
	Check(old.rangeHintScale == 1.5 and old.profiles.A.rangeHintScale == 1.5
		and old.profileResetPoints.A.settings.rangeHintScale == 1.5, "a saved 100%: 150% now, profiles too")
	Check(old.profiles.B.rangeHintScale == 2 and old.profiles.C.rangeHintScale == nil,
		"a size picked stays; none saved, left alone (the new default)")
end

-- The spell icon split (2026-12-03): a saved Spell icon shape, the mark's shape
-- back to its default and Under you on Spell icon where it showed the mark; a
-- trail or None picked stays; other shapes left alone. Profiles too.
Check(ns.RangeSpellIconSplit ~= nil, "the spell icon update is there (Migrations.lua)")
if ns.RangeSpellIconSplit then
	local old = { rangeHintShape = "icon", profiles = { A = { rangeHintShape = "icon", rangeLookYou = "chevron" },
		B = { rangeHintShape = "icon", rangeLookYou = "trail:dots" }, C = { rangeHintShape = "ring" } },
		profileResetPoints = { A = { settings = { rangeHintShape = "icon", rangeLookYou = "none" } } } }
	ns.RangeSpellIconSplit(old)
	Check(old.rangeHintShape == nil and old.rangeLookYou == "spell", "the mark as the icon (default list): Spell icon now")
	Check(old.profiles.A.rangeHintShape == nil and old.profiles.A.rangeLookYou == "spell", "a profile's too")
	Check(old.profiles.B.rangeLookYou == "trail:dots" and old.profiles.B.rangeHintShape == nil, "a trail picked stays")
	Check(old.profileResetPoints.A.settings.rangeLookYou == "none", "None picked stays")
	Check(old.profiles.C.rangeHintShape == "ring" and old.profiles.C.rangeLookYou == nil, "another shape: left alone")
end

-- Shape and Line gone (2026-12-05): a saved Shape of None switches the Mark
-- part off (words only, as it showed); both keys cleared; a part switched on
-- or off by the player stays. Profiles and reset points too.
Check(ns.RangeMarkShapeGone ~= nil, "the Shape and Line update is there (Migrations.lua)")
if ns.RangeMarkShapeGone then
	local PART = "tabOn:Range Hint Style/look:1"
	local old = { rangeHintShape = "none", rangeHintWeight = "bold",
		profiles = { A = { rangeHintShape = "ring" }, B = { rangeHintShape = "none", [PART] = true } },
		profileResetPoints = { A = { settings = { rangeHintShape = "none" } } } }
	ns.RangeMarkShapeGone(old)
	Check(old.rangeHintShape == nil and old.rangeHintWeight == nil and old[PART] == false,
		"Shape None: the Mark part off, both keys cleared")
	Check(old.profiles.A.rangeHintShape == nil and old.profiles.A[PART] == nil, "another shape: cleared, the part as it was")
	Check(old.profiles.B[PART] == true and old.profiles.B.rangeHintShape == nil, "a part the player switched stays")
	Check(old.profileResetPoints.A.settings[PART] == false, "a reset point's too")
end

-- The editor's rows (Style/Studio/Frames/FloatingText.lua): no Shape or Line
-- since 2026-12-05; the Icon rows whatever Range Look Style shows.
local Studio = ns.Studio
local f = Studio and Studio.frames and Studio.frames.range
Check(f ~= nil, "the mark's editor is there")
if f then
	local props = {}
	for _, part in ipairs(f.parts) do
		for _, group in ipairs(part.groups) do
			for _, prop in ipairs(group.props) do if prop.key then props[prop.key] = prop end end
		end
	end
	local function Rows(picked)
		ns.rangeLookPicked = picked
		local out = {}
		for _, key in ipairs({ "rangeHintShape", "rangeHintWeight", "rangeHintIconTint", "rangeHintIconRound" }) do
			out[#out + 1] = props[key] and Studio.Shown(props[key], db) and key or nil
		end
		return table.concat(out, " ")
	end
	local spellRows, otherRows = Rows("spell"), Rows(nil)
	ns.rangeLookPicked = nil
	Check(props.rangeHintShape == nil and props.rangeHintWeight == nil, "no Shape or Line row")
	Check(spellRows == "rangeHintIconTint rangeHintIconRound" and otherRows == spellRows,
		"the Icon rows (" .. spellRows .. "; with nothing picked: " .. otherRows .. ")")
end

print(failed == 0 and ("ALL PASS " .. client) or (failed .. " FAILED " .. client))
if failed > 0 then os.exit(1) end

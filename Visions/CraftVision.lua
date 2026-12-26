-- Craft Vision (players' too since 2026-12-24; its page is at the bottom): while you craft
-- something with a profession (or cook), light and sparks come off your hands
-- in the profession's own style, and a ping closes it when the craft is done.
-- Asked for as "animations like hearthstone" (Tools/features/requests.md,
-- 2026-12-22); the plan and the mocks: Tools/crafting-animations-plan.md,
-- Tools/crafting-professions-mock.html.
-- A craft shows itself as TRADE_SKILL_CRAFT_BEGIN(spellID), then the player's
-- UNIT_SPELLCAST_START with the same id (its length), then SUCCEEDED and STOP
-- (probe q28ab, Forever 71542; an instant cast also names a recipe, so only
-- CRAFT_BEGIN starts it). The character's place on the screen can't be read
-- from an addon (plates and anchors are restricted), so the effect sits at a
-- fixed spot, where the hands are with the camera behind you, nudged by
-- craftVisionNudge_<look>.
-- Art: the game's own additive textures, drawn by file path (nothing copied):
-- Cooldown star4, starburst, ping4, the artifact rune sheet, and pieces of three
-- sheets (PowerSwirlAnimation spirals and soft stars, CastingBar UICastingBarFX
-- ribbons, Azerite AzeriteCenterBGParticles gold dust; the KINDS table). Bubbles
-- and crosses have no art: small rings and red stars stand in.
-- Cost: nothing runs unless a craft does; then one overlay frame and a pool of
-- at most POOL textures, restyled each frame for a few seconds (no tables).
local ADDON_NAME, ns = ...
ns.Module("visions", function() -- (with Visions loaded, Modules.lua)

local L = ns.L
local DEFAULTS = ns.DEFAULTS
DEFAULTS.craftVision = false      -- at all (its page's switch)
-- (Height is each profession's own: craftVisionNudge_<look>, below. Strength is one for all of them.)
DEFAULTS.craftVisionStrength = 0.8 -- how bright
DEFAULTS.craftVisionShowAll = false -- the page lists every profession, not only the ones you have learned
-- Focused Crafting, in four (the user 2026-12-24; the page itself starts off, so nothing shows until it is on):
DEFAULTS.craftVisionCamera = true -- while a craft shows, the camera swings round to face you
DEFAULTS.craftVisionStay = true   -- and stays there after it, until you move or jump
DEFAULTS.craftVisionEdge = true   -- the screen edge comes in. (The cast bar and profession window it hides are the frame hider's list: Visions/FrameHider.lua)
DEFAULTS.craftVisionVary = true   -- each craft differs a little (speed, mirror, colour, scatter)

local ART = "Interface\\Cooldown\\"
local RUNES = "Interface\\Artifacts\\ArtifactRunes"
-- Each kind: file, then (when it is a piece of a sheet) left, right, top, bottom of the
-- piece as shares of the sheet, then its height over its width.
local SWIRL = "Interface\\Animations\\PowerSwirlAnimation" -- 512 x 512: rings, stars, two spirals
local CASTFX = "Interface\\CastingBar\\UICastingBarFX"     -- 1024 x 512: soft gold ribbons
-- Ours (Textures/Craft*.tga, Tools/craft-textures.py): the game's 128 px ring, star and burst were drawn up to 8
-- times their size (the Craft Vision lab, build.py --craft): a sharp ring, a smooth glow, a flare and a spark's tail.
local OURS = ns.TEXTURES or ("Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\")
local KINDS = {
	star = { ART .. "star4" }, burst = { ART .. "starburst" }, ping = { OURS .. "CraftRing" },
	glow = { OURS .. "CraftGlow" }, flare = { OURS .. "CraftFlare" },
	dial0 = { OURS .. "CraftDial0" }, dial1 = { OURS .. "CraftDial1" },
	fog0 = { OURS .. "CraftFog0" }, fog1 = { OURS .. "CraftFog1" },
	streak = { OURS .. "CraftStreak", 0, 1, 0, 1, 0.25 }, -- (the head to the right: turn it along its way)
	stitch = { OURS .. "CraftStitch", 0, 1, 0, 1, 0.25 }, -- (a short dash of thread, the same at both ends)
	spiral = { SWIRL, 145 / 512, 275 / 512, 140 / 512, 255 / 512, 115 / 130 },
	soft = { SWIRL, 15 / 512, 120 / 512, 165 / 512, 270 / 512, 1 },
	wisp = { CASTFX, 5 / 1024, 480 / 1024, 245 / 512, 485 / 512, 240 / 475 },
	dust = { "Interface\\Azerite\\AzeriteCenterBGParticles", 0, 1, 0.25, 0.65, 1.6 }, -- (gold specks: the middle of a tall strip, so a puff and not a column)
}
-- (A rotated piece reads the sheet round its box, so the pieces next to other art
-- turn only a little or not at all: soft and wisp. Checked on the sheets 2026-12-23.)
-- The bright glyphs of the rune sheet (512 x 512, cells 78, from 6, 8): row, column,
-- the brightest first. Only these eleven: the other cells of the sheet are dim
-- (mean brightness 3-7 against 22-53), so a glyph from them hardly showed (q0c59's
-- Inscription shot).
local RUNE_CELLS = { { 3, 2 }, { 5, 0 }, { 1, 3 }, { 1, 5 }, { 3, 1 }, { 0, 2 }, { 1, 0 }, { 3, 0 }, { 1, 1 }, { 5, 1 },
	{ 0, 4 } }
local NR = #RUNE_CELLS
local POOL = 64           -- textures at most (the busiest look uses about 50)
local HX, HY = 0.5, 0.57  -- the hands: across and down the screen with the camera behind you
local RAMP, FADE_OK, FADE_BAD = 0.9, 1.4, 0.7 -- seconds in, and out after a good craft and a cancelled one
local DEFAULT_LEN = 3     -- a craft's length when the cast can't tell
local SAFETY = 4          -- seconds past its length with no end event: stopped anyway

-- The base profession (skill line) a recipe belongs to -> its look.
local LOOK_OF = { [171] = "alchemy", [185] = "cooking", [164] = "blacksmithing", [186] = "blacksmithing",
	[333] = "enchanting", [755] = "jewelcrafting", [202] = "engineering", [773] = "inscription",
	[197] = "tailoring", [165] = "leatherworking", [129] = "firstaid" }
local ORDER = { "alchemy", "blacksmithing", "enchanting", "jewelcrafting", "engineering", "inscription",
	"tailoring", "leatherworking", "cooking", "firstaid" } -- (cooking and first aid last: the user, 2026-12-23)
ns.CRAFT_VISION_LOOKS = ORDER
-- The names shown (the profession's), and who has it: Classic Era and Forever have no
-- Inscription or Jewelcrafting, retail has no First Aid (the user, 2026-12-23).
local NAME_OF = { alchemy = "Alchemy", cooking = "Cooking", blacksmithing = "Blacksmithing", enchanting = "Enchanting",
	jewelcrafting = "Jewelcrafting", engineering = "Engineering", inscription = "Inscription", tailoring = "Tailoring",
	leatherworking = "Leatherworking", firstaid = "First Aid" }
ns.CRAFT_VISION_NAMES = NAME_OF
local RETAIL_ONLY = { jewelcrafting = true, inscription = true }
local CLASSIC_ONLY = { firstaid = true }
local function Has(look)
	if ns.isRetail then return not CLASSIC_ONLY[look] end
	return not RETAIL_ONLY[look]
end
-- (Each one's tick on the page: on to start with.)
local function ShowKey(look) return "craftVisionShow_" .. look end
local function LookKey(base, look) return base .. "_" .. look end -- (a profession's own: craftVisionNudge_alchemy)
for _, look in ipairs(ORDER) do
	DEFAULTS[ShowKey(look)] = true
	DEFAULTS[LookKey("craftVisionNudge", look)] = 0      -- the spot moved down (+) or up (-), a share of the screen's height
end
ns.CraftVisionLookKey = LookKey

-- A single item skipped is kept in craftVisionFilter[look].items[itemID] (its name, for the page). (The page once had a "Show for"
-- switch for each kind of item too; the user dropped it 2026-12-24: some kinds made no sense.)

local sin, cos, floor, min, max, abs, pi, atan2 = math.sin, math.cos, math.floor, math.min, math.max, math.abs, math.pi, math.atan2
local function Clamp(x) return x < 0 and 0 or x > 1 and 1 or x end
local function Ease(x) return x * x * (3 - 2 * x) end
-- Each craft differs (craftVisionVary): its seed moves the scatter (Hash), its speed, mirror and colour turn
-- are set per frame by Update (SEEDN, flipW, hueC, hueS) and applied by Stamp.
local SEEDN, flipW, hueC, hueS = 0, nil, nil, nil
local tintK, tintC = nil, nil -- (a nudge toward the item's quality colour, while the base look draws)
local function Hash(n) -- (a steady scatter: the same n, the same number in one craft)
	local x = sin((n + SEEDN) * 127.1 + 311.7) * 43758.5453
	return x - floor(x)
end

local db
local frame, slots, used, loop
local cv, cs -- the canvas drawn on and its pool now: the world overlay's, or the page's picture (run.hero)
local run -- the craft showing: { look, start, len, endAt, ok, spell } (nil when none)
local W, H = 1, 1 -- the cover's size when it began

-- ---- the pool ----
local function Slot(i)
	local s = cs[i]
	if s then return s end
	s = cv:CreateTexture(nil, "ARTWORK")
	s:SetBlendMode("ADD")
	cs[i] = s
	return s
end

-- One piece: kind ("star", "burst", "ping" or a rune number), colour r, g, b
-- (0-1), centre x, y (from the top left), size, alpha, rotation, squash
-- (height over width: a ring seen flat). flat: the piece lies on the floor and turns there: its picture is turned
-- first and squashed after (SetRotation turns the squashed box, so a flattened spiral wobbled as a tall ellipse).
local function Stamp(kind, r, g, b, x, y, size, a, rot, squash, flat)
	if a <= 0.01 or size < 1 or used >= POOL then return end
	used = used + 1
	local s = Slot(used)
	if flipW then x, rot = flipW - x, -(rot or 0) end -- (this craft mirrored)
	if hueC then -- (this craft's colour turned: a rotation about grey)
		local c, sn = hueC, hueS
		r, g, b = r * (0.299 + 0.701 * c + 0.168 * sn) + g * (0.587 - 0.587 * c + 0.33 * sn) + b * (0.114 - 0.114 * c - 0.497 * sn),
			r * (0.299 - 0.299 * c - 0.328 * sn) + g * (0.587 + 0.413 * c + 0.035 * sn) + b * (0.114 - 0.114 * c + 0.292 * sn),
			r * (0.299 - 0.3 * c + 1.25 * sn) + g * (0.587 - 0.588 * c - 1.05 * sn) + b * (0.114 + 0.886 * c - 0.203 * sn)
		r, g, b = Clamp(r), Clamp(g), Clamp(b)
	end
	if tintK then r, g, b = r + (tintC[1] - r) * tintK, g + (tintC[2] - g) * tintK, b + (tintC[3] - b) * tintK end
	-- (The file set only when this slot's last piece was another kind.)
	if s.kind ~= kind or flat or s.flat then
		s.kind = kind
		s.flat = flat
		if flat then -- (the crop's middle, a square window turned by rot: the corners go UL, LL, UR, LR)
			local k = KINDS[kind]
			local cx, cy, h = ((k[2] or 0) + (k[3] or 1)) / 2, ((k[4] or 0) + (k[5] or 1)) / 2, ((k[3] or 1) - (k[2] or 0)) / 2
			local co, si = cos(rot or 0) * h, sin(rot or 0) * h
			s:SetTexture(k[1])
			s:SetTexCoord(cx - co + si, cy - si - co, cx - co - si, cy - si + co, cx + co + si, cy + si - co, cx + co - si, cy + si + co)
		elseif type(kind) == "number" then
			local cell = RUNE_CELLS[(kind - 1) % NR + 1]
			local l, t = (6 + cell[2] * 78) / 512, (8 + cell[1] * 78) / 512
			s:SetTexture(RUNES)
			s:SetTexCoord(l, l + 78 / 512, t, t + 78 / 512)
		else
			local k = KINDS[kind]
			s:SetTexture(k[1])
			s:SetTexCoord(k[2] or 0, k[3] or 1, k[4] or 0, k[5] or 1)
		end
	end
	s:SetVertexColor(r, g, b)
	s:SetAlpha(a > 1 and 1 or a)
	s:SetRotation(flat and 0 or rot or 0)
	s:SetSize(size, size * (squash or 1) * (flat and 1 or type(kind) == "number" and 1 or KINDS[kind][6] or 1))
	s:ClearAllPoints()
	s:SetPoint("CENTER", cv, "TOPLEFT", x, -y)
	s:Show()
end
local function Glow(r, g, b, x, y, radius, a) -- (a soft blob: big and faint, no shape)
	Stamp("glow", r, g, b, x, y, radius * 2, a, 0)
end

-- ---- the looks: each draws one frame at time t (seconds), s = strength now ----
-- Sizes are in U, the screen's height; x, y from the top left.
local LOOKS = {}
local COLS = {} -- (the looks' own color lists, made once: a draw runs every frame)

LOOKS.alchemy = { col = { 0.59, 0.94, 0.42 }, draw = function(t, s, U, x, y)
	-- (nothing over the hands, they are crafting there: the two spirals lie flat and turn in the fog at the feet, the
	-- bubbles rise from the fog's two edges and none through the middle: Tools/craft-vision-clear-center-mock.html, Alchemy A)
	local fy = y + U * 0.19
	local br = 0.8 + 0.2 * sin(t * 1.3)
	Glow(0.43, 0.86, 0.35, x, y + U * 0.16, U * 0.4, 0.25 * s * br) -- (a low carpet of fog round the feet that breathes, a glow under it)
	for i = 0, 6 do
		local ang = i / 7 * 2 * pi + t * (i % 2 == 1 and 0.12 or -0.1)
		local rx = U * (0.12 + 0.06 * sin(t * 0.6 + i))
		Stamp(i % 2 == 0 and "fog0" or "fog1", 0.51, 0.88, 0.41, x + cos(ang) * rx * 1.6, y + U * 0.18 + sin(ang) * rx * 0.25,
			U * (0.5 + 0.1 * Hash(i)), s * 0.6 * br * (0.8 + 0.2 * sin(t + i)), Hash(i) * 2 * pi + t * 0.04, 0.42)
	end
	Stamp("spiral", 0.59, 0.94, 0.42, x, fy, U * 0.2, s * 0.6, t * 1.2, 0.3, true) -- (two spirals lying flat, turning against each other)
	Stamp("spiral", 0.78, 1, 0.67, x, fy, U * 0.12, s * 0.45, -t * 1.9, 0.3, true)
	Glow(0.55, 0.94, 0.42, x, fy, U * 0.13, 0.25 * s * (0.8 + 0.2 * sin(t * 5)))
	for i = 0, 7 do -- (bubbles: small rings rising from the fog's edges)
		local life = 2.2
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local side = Hash(i * 5 + cyc) > 0.5 and 1 or -1
		local bx = x + side * (U * 0.14 + Hash(i * 3 + cyc) * U * 0.1) + sin(ph * 9 + i) * U * 0.02
		Stamp("ping", 0.8, 1, 0.75, bx, fy - ph * U * 0.4, U * (0.014 + 0.026 * Hash(i + 9)), s * sin(ph * pi), 0)
	end
end, finish = { 0.59, 0.94, 0.42 } }

LOOKS.cooking = { col = { 1, 0.67, 0.31 }, draw = function(t, s, U, x, y)
	-- (heat rising off the fire: tall faint warm puffs lift, sway and thin out, a dim glow under, a few embers:
	-- Tools/craft-vision-three-looks-mock.html, C1; run q1022 showed softer still too faint)
	Glow(1, 0.51, 0.18, x, y + U * 0.06, U * 0.28, 0.35 * s * (0.85 + 0.15 * sin(t * 8)))
	for i = 0, 7 do
		local life = 2.2 + Hash(i) * 1.1
		local ph = (t / life + Hash(i + 7)) % 1
		local cyc = floor(t / life + Hash(i + 7))
		local px = x + (Hash(i * 3 + cyc) - 0.5) * U * 0.17 + sin(ph * 7 + i * 2) * U * 0.025 * ph
		Stamp(i % 2 == 0 and "fog0" or "fog1", 1, 0.67, 0.35, px, y + U * 0.07 - ph * U * 0.24, U * (0.15 + ph * 0.1),
			s * 0.7 * sin(ph * pi) ^ 0.7, 0, 2)
	end
	for i = 0, 2 do
		local ph = (t * 0.5 + i / 3) % 1
		Stamp("star", 1, 0.78, 0.43, x + (Hash(i + 60) - 0.5) * U * 0.2 + sin(ph * 6 + i) * U * 0.02, y + U * 0.05 - ph * U * 0.3,
			U * 0.014, s * 0.7 * sin(ph * pi), 0)
	end
end, finish = { 1, 0.67, 0.31 } }

LOOKS.blacksmithing = { col = { 1, 0.55, 0.24 }, draw = function(t, s, U, x, y)
	local beat = 0.85
	local n = floor(t / beat)
	Glow(1, 0.35, 0.16, x, y, U * 0.2, 0.25 * s)
	for b = max(0, n - 1), n do
		local age = t - b * beat
		if age >= 0 and age <= 0.9 then
			local q = age / 0.9
			if age < 0.25 then -- (the strike: a flash and a turning burst)
				local f = 1 - age / 0.25
				Stamp("burst", 1, 0.78, 0.47, x, y, U * (0.1 + age * 0.9), f * s, Hash(b) * 6)
				Stamp("star", 1, 0.94, 0.82, x, y, U * 0.2 * f, f * s, 0)
			end
			-- the shockwave: a ring spreading round the hands, a second behind it, a flat one along the ground
			Stamp("ping", 1, 0.7, 0.35, x, y, U * (0.06 + q * 0.5), (1 - q) * (1 - q) * s * 1.6, 0)
			if q > 0.12 then
				local q2 = (q - 0.12) / 0.88
				Stamp("ping", 1, 0.85, 0.6, x, y, U * (0.05 + q2 * 0.42), (1 - q2) * s * 0.9, 0)
			end
			Stamp("ping", 1, 0.6, 0.28, x, y + U * 0.1, U * (0.08 + q * 0.8), (1 - q) * s * 1.4, 0, 0.3)
			for i = 0, 9 do -- (sparks thrown outward all round, a little weight: no column)
				local ang = Hash(i + b * 31) * 2 * pi
				local sp = U * (0.22 + 0.3 * Hash(i + b * 7))
				local vx, vy = cos(ang) * sp, sin(ang) * sp * 0.7
				Stamp("streak", 1, 0.6 + Hash(i) * 0.3, 0.3, x + vx * age, y + vy * age + U * 0.15 * age * age,
					U * 0.06, s * (1 - q), atan2(-(vy + U * 0.3 * age), vx))
			end
		end
	end
end, finish = { 1, 0.55, 0.24 } }

LOOKS.enchanting = { col = { 0.75, 0.55, 1 }, draw = function(t, s, U, x, y)
	-- (nothing over the hands: the circle on the floor, a thin second ring of runes turning at chest height, motes
	-- rising: Tools/craft-vision-clear-center-mock.html, Enchanting A)
	local fy = y + U * 0.1 -- (the feet: about 0.66 of the screen down, with the camera behind you)
	local rx = U * 0.2 * (0.6 + 0.4 * s)
	Stamp("ping", 0.75, 0.55, 1, x, fy, rx * 2.1, s * 0.9, 0, 0.32)
	Stamp("ping", 0.75, 0.55, 1, x, fy, rx * 1.55, s * 0.6, 0, 0.32)
	for i = 0, 9 do -- (the circle's glyphs, turning)
		local a = i / 10 * pi * 2 + t * 0.6
		Stamp(i + 1, 0.8, 0.6, 1, x + cos(a) * rx * 0.9, fy + sin(a) * rx * 0.32 * 0.9, U * 0.1,
			s * (0.8 + 0.2 * sin(t * 3 + i)), 0)
	end
	local cy, rr, ry = y - U * 0.02, U * 0.22, U * 0.045
	Stamp("ping", 0.75, 0.55, 1, x, cy, rr * 2.2, s * 0.3, 0, 0.2)
	for i = 0, 4 do -- (the ring of runes, the far side dimmer)
		local a = -t * 0.5 + i / 5 * pi * 2
		Stamp(i + 4, 0.92, 0.8, 1, x + cos(a) * rr, cy + sin(a) * ry, U * 0.1, s * (sin(a) < 0 and 0.45 or 1), 0)
	end
	for i = 0, 5 do -- (motes rising from the circle)
		local life = 2.6
		local ph = (t / life + Hash(i)) % 1
		local a = t * 2 + i
		local rr2 = rx * (1 - ph) * 0.9
		Stamp("star", 0.82, 0.67, 1, x + cos(a) * rr2, fy - ph * (fy - y + U * 0.1) + sin(a) * rr2 * 0.3, U * 0.03,
			s * sin(ph * pi), 0)
	end
end, finish = { 0.75, 0.55, 1 } }

COLS.gems = { { 1, 0.35, 0.47 }, { 0.35, 0.78, 1 }, { 0.47, 1, 0.63 }, { 1, 0.9, 0.43 } }
LOOKS.jewelcrafting = { col = { 1, 1, 1 }, draw = function(t, s, U, x, y)
	-- (facet glints twinkling in gem colours over a wide spread, none inside an oval round the character: each is pushed out
	-- to the oval's edge. Nothing in the middle, the user 2026-12-23: Tools/craft-vision-redo2-mock.html, Jewelcrafting A)
	local gems = COLS.gems
	y = y - U * 0.02
	for i = 0, 11 do
		local life = 1.1
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local c = gems[(i + cyc) % 4 + 1]
		local dx, dy = (Hash(i * 3 + cyc) - 0.5) * U * 0.7, (Hash(i * 5 + cyc) - 0.5) * U * 0.5
		local e = ((dx / (U * 0.13)) ^ 2 + (dy / (U * 0.2)) ^ 2) ^ 0.5
		if e < 1 then e = 1 / max(e, 0.05); dx, dy = dx * e, dy * e end
		local gx, gy = x + dx, y + dy
		local sz = U * 0.09 * sin(ph * pi) * (0.6 + 0.8 * Hash(i + 2))
		Stamp("soft", c[1], c[2], c[3], gx, gy, sz * 1.3, s, 0) -- (a round glow, a small white star in it)
		Stamp("star", 1, 1, 1, gx, gy, sz * 0.45, s * 0.8, ph * 1.5)
	end
end, finish = { 1, 0.94, 0.78 } }

LOOKS.engineering = { col = { 0.51, 0.82, 1 }, draw = function(t, s, U, x, y)
	y = y - U * 0.03
	local R = U * 0.13 * (0.75 + 0.25 * s)
	-- (two dials face on, turning against each other the whole craft: a flat turning piece would smear. Nothing
	-- in the middle, the user 2026-12-23: the spiral and the glow sat on the character; the weld flashes fly off the rim.)
	Stamp("dial0", 0.51, 0.82, 1, x, y, R * 3, s * 0.9, t * 0.45)
	Stamp("dial1", 0.67, 0.88, 1, x, y, R * 2.1, s * 0.85, -t * 0.7)
	local b = floor(t * 9) -- (weld flashes, now and then)
	if Hash(b) > 0.55 then
		local f = 1 - (t * 9) % 1
		local a = Hash(b + 3) * pi * 2
		local fx, fy = x + cos(a) * R * 1.45, y + sin(a) * R * 1.45
		Stamp("star", 0.92, 0.97, 1, fx, fy - U * 0.05 * (1 - f), U * 0.16 * f + 4, f * s, Hash(b) * 3)
		Stamp("burst", 0.78, 0.92, 1, fx, fy - U * 0.05 * (1 - f), U * 0.1 * (1.4 - f), f * s * 0.7, 0)
	end
end, finish = { 0.51, 0.82, 1 } }

LOOKS.inscription = { col = { 1, 0.84, 0.47 }, draw = function(t, s, U, x, y, len)
	-- (the glyphs light one at a time in an arc round the hands, then every glyph drops to the floor and becomes one seal that
	-- presses down with a ring; then it starts again. The loop fits the craft: at most 3.4 s, shorter for a short craft.
	-- Tools/craft-vision-redo2-mock.html, Inscription C)
	local P = min(3.4, max(2, (len or DEFAULT_LEN) * 0.9))
	local k = floor(t / P)
	local u = (t % P) / P * 3.4 -- (the mock's time: its numbers below)
	local ay, fy = y - U * 0.02, y + U * 0.2
	Glow(1, 0.82, 0.43, x, fy, U * 0.28, 0.12 * s)
	local fall = Clamp((u - 2.2) / 0.5)
	local e = Ease(fall)
	for i = 0, 7 do
		local age = u - i * 0.26
		if age >= 0 then
			local a = -pi * 0.95 + i / 7 * pi * 0.9
			local ax, ayy = x + cos(a) * U * 0.2, ay + sin(a) * U * 0.1
			local pop = Clamp(age / 0.5)
			local px, py = ax + (x - ax) * e, ayy + (fy - ayy) * e
			local al = s * (0.75 + 0.25 * sin(t * 5 + i)) * Ease(pop) * (1 - fall)
			Stamp(i + 2, 1, 0.84, 0.47, px, py, U * 0.12 * (0.6 + 0.4 * Ease(pop)) * (1 - 0.4 * e), al, 0)
			if age < 0.5 then Stamp("star", 1, 0.94, 0.67, px, py, U * 0.07 * (1 - pop) + 1, s * (1 - pop), 0) end
		end
	end
	if u > 2.65 then -- (the seal)
		local q = (u - 2.65) / 0.75
		local drop = Ease(Clamp(q / 0.22))
		local size = U * 0.11 * (1.3 - 0.3 * drop) -- (a rune cell is 78 px: bigger than this reads soft, the lab)
		local al = (q < 0.22 and drop or Clamp(1 - (q - 0.45) / 0.55)) * s * 1.1
		Glow(1, 0.82, 0.43, x, fy, U * 0.17, al * 0.45)
		Stamp(k * 3 + 2, 1, 0.84, 0.47, x, fy, size, al, 0, 0.55)
		if q > 0.2 and q < 0.8 then
			local f = (q - 0.2) / 0.6
			Stamp("ping", 1, 0.94, 0.67, x, fy, U * (0.16 + f * 0.34), s * (1 - f) * 1.3, 0, 0.3)
			if f < 0.25 then Stamp("burst", 1, 0.94, 0.67, x, fy, U * 0.14 * (1 - f * 4), s * (1 - f * 4), 0, 0.5) end
		end
	end
end, finish = { 1, 0.84, 0.47 } }

LOOKS.tailoring = { col = { 1, 0.78, 0.59 }, draw = function(t, s, U, x, y, len)
	-- (nothing over the hands: the cloth circles the character at hip height and the stitches are sewn round the same
	-- ring, dimmer on the far side: Tools/craft-vision-clear-center-mock.html, Tailoring B. The ribbons only lean a little:
	-- a turned piece of the game's sheet reads its neighbours.)
	local cy, rx, ry = y + U * 0.1, U * 0.25, U * 0.05
	for k = 0, 3 do
		local a = t * 0.45 + k * pi / 2
		local c = k % 2 == 1 and { 1, 0.67, 0.78 } or { 0.67, 0.88, 0.84 }
		Stamp("wisp", c[1], c[2], c[3], x + cos(a) * rx, cy + sin(a) * ry, U * 0.26, s * (sin(a) < 0 and 0.3 or 0.55), -cos(a) * 0.25)
	end
	local n = 36
	local prog = Clamp(t / max(1, len * 0.85))
	local seg = floor(n * prog)
	for i = 0, seg - 1, 2 do -- (the stitches sewn so far: small stars round the ring)
		local a = -pi / 2 + i / n * pi * 2
		Stamp("star", 1, 0.88, 0.59, x + cos(a) * rx, cy + sin(a) * ry, U * 0.026, s * (sin(a) < 0 and 0.45 or 1), 0)
	end
	local a = -pi / 2 + min(seg + (t * 6) % 1, n) / n * pi * 2
	local nx, ny = x + cos(a) * rx, cy + sin(a) * ry
	Stamp("star", 1, 0.96, 0.78, nx, ny, U * 0.08, s, t * 2) -- (the needle's glint)
	Glow(1, 0.86, 0.59, nx, ny, U * 0.06, s * 0.4)
end, finish = { 1, 0.78, 0.59 } }

-- Tan puffs that roll out low (the leatherworking finish and its hammer use it). sc: its size, life: its seconds, gain: its brightness.
local function Dust(age, s, U, x, y, sc, life, gain) -- (smooth tan puffs roll out low to each side, grow and thin away)
	sc, life, gain = sc or 1, life or 1.3, gain or 1.4
	if age < 0 or age > life then return end
	local q = age / life
	local al = s * (1 - q) ^ 0.9 * gain
	for i = 0, 7 do
		local k, j = i % 2 == 1 and -1 or 1, floor(i / 2)
		Stamp(i % 2 == 0 and "fog0" or "fog1", 0.86, 0.72, 0.52, x + k * U * sc * (0.07 + q * (0.12 + 0.05 * j)),
			y + U * 0.085 - sin(q * pi) * U * 0.03 * sc - j * U * 0.008 * sc, U * sc * (0.24 + q * 0.24) * (0.85 + 0.3 * Hash(i)),
			al * (1 - j * 0.15), Hash(i) * 2 * pi + q * k, 0.55)
	end
end
-- (a hammer beat's push on the embers: eased in over its first 0.3 s, and an ember has been pushed by every beat since it rose)
local function Pushed(b) local f = b % 1 / 0.3; return floor(b) + Ease(f > 1 and 1 or f) end
LOOKS.leatherworking = { col = { 0.82, 0.59, 0.35 }, draw = function(t, s, U, x, y)
	-- (nothing sewn and nothing over the hands: a warm pool on the floor beats like a hammer and each beat rolls a puff of dust
	-- out low; the embers that rise at the two sides are blown outward by every beat, and a few sparks fly at it:
	-- Tools/craft-vision-hammer-mock.html, A)
	local fy = y + U * 0.2
	local P = 0.95
	local B = t / P
	local k, q = floor(B), B % 1
	Glow(0.82, 0.47, 0.2, x, fy, U * 0.3, 0.16 * s * (0.85 + 0.15 * sin(t * 1.6)))
	Stamp("ping", 0.94, 0.67, 0.39, x, fy, U * (0.12 + q * 0.3), s * (1 - q) * 1.2, 0, 0.3)
	for n = 0, 1 do
		if k - n >= 0 then Dust(t - (k - n) * P, s, U, x, fy - U * 0.105, 1, 1.3, 0.75) end
	end
	local life = 2.6
	for i = 0, 7 do
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local side = i % 2 == 1 and 1 or -1
		local push = Pushed(B) - Pushed(B - ph * life / P)
		Stamp("star", 1, 0.67, 0.35, x + side * (U * (0.14 + 0.16 * Hash(i * 3 + cyc)) + push * U * 0.07) + sin(ph * 8 + i) * U * 0.015,
			fy - ph * U * 0.34, U * (0.04 + 0.025 * Hash(i + 9)), s * sin(ph * pi) * 1.8, 0)
	end
	if q < 0.3 then -- (sparks thrown out at the beat)
		local f = q / 0.3
		for i = 0, 3 do
			local a = -pi / 2 + (Hash(i + k * 4) - 0.5) * 2.2
			local d = U * 0.1 * f * (1 + i * 0.3)
			Stamp("star", 1, 0.84, 0.59, x + cos(a) * d, fy + sin(a) * d, U * 0.03, s * (1 - f) * 1.5, a)
		end
	end
end, finish = { 0.82, 0.59, 0.35 } }

LOOKS.firstaid = { col = { 0.92, 0.92, 0.88 }, draw = function(t, s, U, x, y)
	Glow(1, 0.94, 0.9, x, y, U * 0.16, 0.22 * s * (0.85 + 0.15 * sin(t * 4)))
	Stamp("spiral", 1, 0.96, 0.92, x, y, U * 0.17, s * 0.5, t * 1.2) -- (a soft spiral and a glow at its heart)
	Stamp("soft", 1, 0.96, 0.92, x, y, U * 0.07 * (0.85 + 0.15 * sin(t * 4)), s * 0.8, 0)
	for k = 0, 2 do -- (bandage loops winding down round the hands)
		local ph = (t * 0.5 + k / 3) % 1
		Stamp("ping", 0.96, 0.94, 0.9, x, y - U * 0.1 + ph * U * 0.2, U * 0.4, s * 0.9 * sin(ph * pi), 0, 0.25)
	end
	for i = 0, 6 do -- (small red crosses rising: the game has no cross, so a red star)
		local life = 2.2
		local ph = (t / life + Hash(i + 60)) % 1
		local cyc = floor(t / life + Hash(i + 60))
		Stamp("star", 1, 0.43, 0.43, x + (Hash(i * 3 + cyc) - 0.5) * U * 0.34, y - ph * U * 0.3, U * 0.06, s * sin(ph * pi), 0)
	end
	for i = 0, 4 do -- (glints)
		local life = 1.3
		local ph = (t / life + Hash(i + 80)) % 1
		local cyc = floor(t / life + Hash(i + 80))
		Stamp("star", 1, 0.96, 0.9, x + (Hash(i * 7 + cyc) - 0.5) * U * 0.38, y - U * 0.05 + (Hash(i * 9 + cyc) - 0.5) * U * 0.25,
			U * 0.08 * sin(ph * pi), s, ph)
	end
end, finish = { 0.78, 1, 0.78 } }

-- ---- the finish: the item rises out of the hands, a flourish of the profession's own ----
-- (Mock: Tools/craft-vision-polish-mock.html. The item comes with TRADE_SKILL_ITEM_CRAFTED_RESULT.)
local DEMO_ICON = { alchemy = "INV_Potion_54", cooking = "INV_Misc_Food_15", blacksmithing = "INV_Sword_04",
	enchanting = "INV_Enchant_EssenceMagicLarge", jewelcrafting = "INV_Jewelry_Ring_03", engineering = "INV_Gizmo_01",
	inscription = "INV_Scroll_03", tailoring = "INV_Chest_Cloth_21", leatherworking = "INV_Chest_Leather_01",
	firstaid = "INV_Misc_Bandage_15" }
-- (Each look's own flourish: a = seconds since the end, s = strength; x, y the hands, U the screen's height.)
local FLOURISH = {}
function FLOURISH.alchemy(a, s, U, x, y) -- (bubbles pop outward, the liquid ripples)
	for i = 0, 9 do
		local v = Clamp(a / 1.2 - Hash(i + 3) * 0.2)
		if v > 0 and v < 1 then
			local ang, sp = Hash(i + 1) * 2 * pi, U * (0.1 + 0.16 * Hash(i + 2))
			Stamp("ping", 0.8, 1, 0.75, x + cos(ang) * sp * v, y - U * 0.05 + sin(ang) * sp * v * 0.75 - v * U * 0.05,
				U * (0.014 + 0.02 * Hash(i + 4)) * (1 + v), (1 - v) * s, 0)
		end
	end
	local u = Clamp(a / 1.4)
	Stamp("ping", 0.59, 0.94, 0.42, x, y + U * 0.09, U * (0.1 + u * 0.4), (1 - u) * s, 0, 0.32)
end
function FLOURISH.cooking(a, s, U, x, y) -- (a puff of steam and a last sizzle)
	for i = 0, 3 do
		local v = Clamp(a / 1.6 - i * 0.06)
		Stamp("wisp", 0.96, 0.94, 0.9, x + (i - 2) * U * 0.03, y - U * 0.04 - v * U * 0.12, U * (0.09 + 0.1 * v),
			s * 0.5 * sin(v * pi), (i - 2) * 0.1)
	end
	for i = 0, 5 do
		local v = Clamp(a / 0.9 - Hash(i + 5) * 0.2)
		if v > 0 and v < 1 then
			local ang, d = -pi / 2 + (Hash(i + 6) - 0.5) * 2, U * 0.12 * v
			Stamp("streak", 1, 0.8, 0.47, x + cos(ang) * d, y + sin(ang) * d + v * v * U * 0.04, U * 0.07, (1 - v) * s, -ang)
		end
	end
end
function FLOURISH.blacksmithing(a, s, U, x, y) -- (a shower of sparks with weight)
	for i = 0, 11 do
		local v = Clamp(a / 1.5 - Hash(i + 7) * 0.12)
		if v > 0 and v < 1 then
			local ang, sp = -pi / 2 + (Hash(i + 8) - 0.5) * 2.4, U * (0.22 + 0.3 * Hash(i + 9))
			local vx, vy = cos(ang) * sp, sin(ang) * sp + U * 0.54 * v
			Stamp("streak", 1, 0.75, 0.4, x + cos(ang) * sp * v, y - U * 0.03 + sin(ang) * sp * v + U * 0.27 * v * v,
				U * 0.075 * (1 - v * 0.4), (1 - v) * s, atan2(-vy, vx))
		end
	end
	local u = Clamp(a / 1.4)
	Stamp("burst", 1, 0.78, 0.47, x, y, U * (0.1 + u * 0.35), (1 - u) * s, u * 2)
end
function FLOURISH.enchanting(a, s, U, x, y) -- (the runes pull in, then a column of light)
	for i = 0, 9 do
		local ang, v = i / 10 * 2 * pi + a * 0.8, Clamp(a / 0.9)
		local rr = U * 0.16 * (1 - Ease(v))
		Stamp(i, 0.78, 0.59, 1, x + cos(ang) * rr, y - U * 0.04 + sin(ang) * rr * 0.45, U * 0.06 * (1 - v * 0.4), s * (1 - v) * 0.9, 0)
	end
	local col = Clamp((a - 0.5) / 0.5) * Clamp(1 - (a - 0.9) / 1.2)
	if col > 0 then Stamp("glow", 0.75, 0.55, 1, x, y - U * 0.2, U * 0.12, col * 0.6 * s, 0, 4) end
end
COLS.facets = { { 1, 0.47, 0.59 }, { 0.47, 0.82, 1 }, { 0.55, 1, 0.7 }, { 1, 0.92, 0.51 } }
function FLOURISH.jewelcrafting(a, s, U, x, y) -- (a glint sweeps across, facets twinkle)
	local v = Clamp(a / 1.1)
	Stamp("flare", 1, 0.98, 0.92, x - U * 0.12 + v * U * 0.24, y - U * 0.06, U * 0.2, sin(v * pi) * s, 0)
	local cols = COLS.facets
	for i = 0, 7 do
		local w = Clamp(a / 1.4 - Hash(i + 11) * 0.3)
		if w > 0 and w < 1 then
			local c = cols[i % 4 + 1]
			Stamp("star", c[1], c[2], c[3], x + (Hash(i + 12) - 0.5) * U * 0.26, y - U * 0.08 + (Hash(i + 13) - 0.5) * U * 0.18,
				U * 0.05 * sin(w * pi), s, w * 2)
		end
	end
end
function FLOURISH.engineering(a, s, U, x, y) -- (two dials click into place, a blue pulse)
	for k = 0, 1 do -- (the two dials click round against each other and settle)
		local v = Clamp(a / 0.8)
		Stamp(k == 0 and "dial0" or "dial1", 0.59, 0.84, 1, x, y - U * 0.03, U * (0.34 - k * 0.12) * (1.2 - Ease(v) * 0.2), (1 - Clamp(a / 1.6)) * s,
			floor(a * 6) * 0.26 * (k == 1 and -1 or 1))
	end
	for i = 0, 5 do
		local v = Clamp(a / 0.5 - i * 0.05)
		if v > 0 and v < 1 then
			Stamp("star", 0.88, 0.96, 1, x + (Hash(i + 14) - 0.5) * U * 0.2, y - U * 0.05 + (Hash(i + 15) - 0.5) * U * 0.1,
				U * 0.05 * (1 - v), s, 0)
		end
	end
end
function FLOURISH.inscription(a, s, U, x, y) -- (the glyphs spiral in and seal)
	for i = 0, 7 do
		local v = Clamp(a / 0.9)
		local ang, rr = -pi / 2 + i / 8 * 2 * pi + (1 - v) * 2, U * 0.17 * (1 - Ease(v))
		Stamp(i, 1, 0.84, 0.47, x + cos(ang) * rr, y - U * 0.04 + sin(ang) * rr * 0.6, U * 0.06, s * (1 - v * 0.8), 0)
	end
	local v2 = Clamp((a - 0.8) / 0.6)
	if v2 > 0 and v2 < 1 then
		Stamp("star", 1, 0.92, 0.67, x, y - U * 0.04, U * 0.2 * (1 - v2), s * (1 - v2), 0)
		Stamp("dust", 1, 0.84, 0.47, x, y - U * 0.02 + v2 * U * 0.03, U * 0.14, s * 0.8 * sin(v2 * pi), 0)
	end
end
COLS.cloth = { { 0.67, 0.88, 0.84 }, { 1, 0.67, 0.78 }, { 0.67, 0.88, 0.84 } }
function FLOURISH.tailoring(a, s, U, x, y) -- (ribbons of cloth unfurl, a last stitch glints)
	local cols = COLS.cloth
	for k = 0, 2 do
		local v = Clamp(a / 1.6 - k * 0.12)
		local c = cols[k + 1]
		Stamp("wisp", c[1], c[2], c[3], x + (v - 0.5) * U * 0.12 * (k - 1), y - U * 0.01 - v * U * 0.06 + (k - 1) * U * 0.025,
			U * (0.2 + 0.1 * v), s * 0.55 * sin(v * pi), (k - 1) * 0.25)
	end
	Stamp("star", 1, 0.96, 0.78, x + U * 0.1, y - U * 0.01, U * 0.06 * sin(Clamp(a / 0.8) * pi), s, a * 3)
end
function FLOURISH.leatherworking(a, s, U, x, y) -- (a press: a thump ring on the ground and tan dust rolling out low)
	local u = Clamp(a / 1.4)
	Dust(a, s, U, x, y)
	Stamp("ping", 0.86, 0.59, 0.31, x, y + U * 0.1, U * (0.08 + u * 0.36), (1 - u) * s * 1.5, 0, 0.35)
end
function FLOURISH.firstaid(a, s, U, x, y) -- (a soft white pulse, small crosses rising)
	for i = 0, 5 do
		local v = Clamp(a / 1.8 - Hash(i + 16) * 0.15)
		if v > 0 and v < 1 then
			Stamp("star", 1, 0.43, 0.43, x + (Hash(i + 17) - 0.5) * U * 0.22, y - U * 0.04 - v * U * 0.18, U * 0.06, s * sin(v * pi), 0)
		end
	end
	local u = Clamp(a / 1.4)
	Glow(1, 0.96, 0.92, x, y - U * 0.04, U * (0.1 + u * 0.2), (1 - u) * 0.4 * s)
end

-- The item's icon: one texture on the canvas, drawn plain (not added), shown while the finish lasts.
local function ItemIcon(canvas, i) -- (i: 2 and 3 are the second and third kind of item, side by side)
	local key = i and i > 1 and ("craftIcon" .. i) or "craftIcon"
	local ic = canvas[key]
	if not ic then
		ic = canvas:CreateTexture(nil, "OVERLAY")
		ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		-- (Round, not a square: a mask texture over the icon. A plain SetMask scrambled the icon in run 28.)
		if canvas.CreateMaskTexture and ic.AddMaskTexture then
			local m = canvas:CreateMaskTexture()
			m:SetTexture(OURS .. "CraftCircle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			m:SetAllPoints(ic)
			ic:AddMaskTexture(m)
			ic.mask = m
		end
		canvas[key] = ic
	end
	return ic
end
-- The count on an item made more than once (mock: Tools/craft-vision-multi-mock.html, A): "x3" at its bottom-right,
-- a moment after the item (the game's later results are read each frame). n nil hides it.
local COUNT_WAIT = 0.55
local function Count(i, it, a, s, x, y, sz, U, al)
	local cn = cv.craftCnt
	if not cn then cn = {} cv.craftCnt = cn end
	local fs = cn[i]
	local g = it and it.n and it.n > 1 and a - max((it.t or 0) - run.endAt, COUNT_WAIT)
	if not g or g < 0 then
		if fs then fs:Hide() end
		return
	end
	if not fs then
		fs = cv:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		fs:SetTextColor(1, 1, 1)
		cn[i] = fs
	end
	local size = max(11, floor(U * 0.04))
	if fs.size ~= size then
		fs:SetFont(fs:GetFont(), size, "OUTLINE")
		fs.size = size
	end
	if fs.n ~= it.n then -- (text only when it changes: no garbage per frame)
		fs:SetText("x" .. it.n)
		fs.n = it.n
	end
	fs:SetAlpha(Clamp(g / 0.1) * al * Clamp(s))
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", cv, "TOPLEFT", x + sz * 0.42, -(y + sz * 0.4))
	fs:Show()
end
-- (Mock: Tools/craft-vision-quality-mock.html. Each step up adds to the one before; nothing rises in a column.)
-- rings = { delay, spread, turn direction }; light = the second colour; len = seconds the finish lasts
local QT = {
	{ col = { 0.92, 0.92, 0.92 }, light = { 0.92, 0.92, 0.92 }, K = 0.8, len = 2.0, rings = { { 0, 0.55, 1 } }, flare = 0, rays = 0, motes = 0, stars = 0, ground = false, shock = false, embers = 0, halo = false },
	{ col = { 0.47, 1, 0.5 }, light = { 0.75, 1, 0.75 }, K = 0.95, len = 2.2, rings = { { 0, 0.62, 1 }, { 0.3, 0.4, -1 } }, flare = 0.5, rays = 0, motes = 0, stars = 4, ground = false, shock = false, embers = 0, halo = false },
	{ col = { 0.43, 0.67, 1 }, light = { 0.7, 0.85, 1 }, K = 1.1, len = 2.6, rings = { { 0, 0.72, 1 }, { 0.22, 0.55, -1 } }, flare = 1, rays = 0, motes = 8, stars = 0, ground = true, shock = false, embers = 0, halo = false },
	{ col = { 0.8, 0.49, 1 }, light = { 0.94, 0.78, 1 }, K = 1.3, len = 3.0, rings = { { 0, 0.8, 1 }, { 0.2, 0.62, -1 }, { 0.4, 0.45, 1 } }, flare = 1, rays = 1, motes = 8, stars = 5, ground = true, shock = false, embers = 0, halo = false },
	{ col = { 1, 0.59, 0.2 }, light = { 1, 0.86, 0.59 }, K = 1.45, len = 3.6, rings = { { 0, 0.9, 1 }, { 0.18, 0.72, -1 }, { 0.36, 0.54, 1 }, { 0.54, 0.38, -1 } }, flare = 1.3, rays = 2, motes = 10, stars = 6, ground = true, shock = true, embers = 8, halo = true },
}
local function Tier(item) -- (poor and common: the first; artifact and heirloom: the last)
	local q = (item and item.quality) or 3
	return QT[max(1, min(5, q))]
end
-- The base look by the item's quality (mock: Tools/craft-vision-quality-base-mock.html, D): a little stronger and wider,
-- a nudge of its colour, then a few motes from uncommon and a slow flare for legendary (no ring: the user, it reads as the finish's).
-- Common is the look as it was. The quality is the recipe's output item, read at the start (nil: none of this).
local QB = {
	{ gain = 1, size = 1, tint = 0, motes = 0 },
	{ gain = 1.04, size = 1, tint = 0.05, motes = 2 },
	{ gain = 1.09, size = 1.03, tint = 0.08, motes = 4 },
	{ gain = 1.15, size = 1.07, tint = 0.11, motes = 7 },
	{ gain = 1.22, size = 1.12, tint = 0.14, motes = 8, rays = true },
}
local function QualityStep(q) return QB[max(1, min(5, q))] end
local function QualityExtras(q, t, s, U, x, y)
	local B, c = QB[max(1, min(5, q))], QT[max(1, min(5, q))].col
	for i = 1, B.motes do
		local ph = (t * 0.16 + Hash(i + 40)) % 1
		local ang = Hash(i + 50) * 2 * pi + t * 0.35 * (i % 2 == 0 and -1 or 1)
		local r = U * (0.1 + 0.09 * Hash(i + 60))
		Stamp("star", c[1], c[2], c[3], x + cos(ang) * r, y + U * 0.02 + sin(ang) * r * 0.55 - ph * U * 0.1,
			U * (0.02 + 0.012 * Hash(i + 70)), s * 0.7 * sin(ph * pi), 0)
	end
	if B.rays then Stamp("flare", c[1], c[2], c[3], x, y, U * 0.62, s * 0.12, t * 0.12) end
end
local function FinishRings(T, a, s, U, x, y)
	local c, l, K = T.col, T.light, T.K
	-- the flare at the first instant
	local f = Clamp(1 - a / 0.8)
	if T.flare > 0 and f > 0 then Stamp("flare", c[1], c[2], c[3], x, y - U * 0.04, U * (0.3 + 0.3 * K) * T.flare * (1.2 - f * 0.2), f * s, 0) end
	-- the rings, each turning its own way
	for i, r in ipairs(T.rings) do
		local v = Clamp((a - r[1]) / 1.4)
		if v > 0 and v < 1 then
			local k = (i % 2 == 0) and l or c
			Stamp("ping", k[1], k[2], k[3], x, y - U * 0.01, U * (0.1 + v * r[2] * K), (1 - v) * s * (i > 1 and 0.85 or 1), a * 0.4 * r[3])
		end
	end
	if T.shock then -- (a wide thin ring along the ground and one round the hands)
		local v = Clamp(a / 1.6)
		Stamp("ping", c[1], c[2], c[3], x, y + U * 0.1, U * (0.2 + v * 1.3), (1 - v) * (1 - v) * s * 1.4, 0, 0.3)
		local v2 = Clamp((a - 0.1) / 1.8)
		Stamp("ping", l[1], l[2], l[3], x, y, U * (0.1 + v2 * 1.15), (1 - v2) * s * 0.7, 0)
	elseif T.ground then
		local v = Clamp(a / 1.5)
		Stamp("ping", c[1], c[2], c[3], x, y + U * 0.1, U * (0.1 + v * 0.75 * K), (1 - v) * s * 1.2, 0, 0.3)
	end
end
local function Finish(look, a, s, U, x, y, item)
	local T = Tier(item)
	local c, l, K, len = T.col, T.light, T.K, T.len
	FinishRings(T, a, s, U, x, y)
	for r = 0, T.rays - 1 do -- (rays turning behind the item, the second against the first)
		local al = Clamp(a / 0.4) * Clamp((len * 0.8 - a) / 0.9)
		local k = r == 0 and c or l
		Stamp("flare", k[1], k[2], k[3], x, y - U * 0.1, U * (0.42 + r * 0.14) * K, al * 0.55 * s, a * (r == 0 and 0.5 or -0.45))
	end
	for i = 0, T.stars - 1 do -- (twinkles round the item)
		local v = Clamp(a / 1.6 - Hash(i + 3) * 0.3)
		if v > 0 and v < 1 then
			Stamp("star", l[1], l[2], l[3], x + (Hash(i + 4) - 0.5) * U * 0.34, y - U * 0.12 + (Hash(i + 5) - 0.5) * U * 0.22,
				U * 0.045 * sin(v * pi), s, v * 2)
		end
	end
	for i = 0, T.motes - 1 do -- (motes orbiting the item)
		local ang, al = i / T.motes * 2 * pi + a * 1.1, Clamp(a / 0.5) * Clamp((len - a) / 0.7)
		Stamp("star", c[1], c[2], c[3], x + cos(ang) * U * 0.11 * K, y - U * 0.1 + sin(ang) * U * 0.05 * K, U * 0.028, al * s * 0.9, 0)
	end
	for i = 0, T.embers - 1 do -- (embers drifting out all round, not in a column)
		local v = Clamp(a / 2.2 - Hash(i + 30) * 0.5)
		if v > 0 and v < 1 then
			local ang, d = Hash(i + 31) * 2 * pi, U * (0.06 + 0.2 * Hash(i + 32)) * v
			Stamp("streak", 1, 0.75, 0.4, x + cos(ang) * d, y - U * 0.08 + sin(ang) * d * 0.6 - v * U * 0.05, U * 0.05, sin(v * pi) * s, atan2(-sin(ang), cos(ang)))
		end
	end
	Glow(c[1], c[2], c[3], x, y, U * 0.25, (1 - Clamp(a / len)) * 0.2 * s * K)
	local flourish = FLOURISH[look]
	if flourish then flourish(a, s, U, x, y) end
	-- the item rises, with a little overshoot; more than one kind: side by side, each a moment after the last
	local list = run and run.items
	local nk = list and min(#list, 3) or 1
	for i = 1, 3 do
		local it = i == 1 and item or (list and list[i])
		local ic = ItemIcon(cv, i)
		if it and it.icon and i <= nk then
			local t0 = (i - 1) * 0.18
			local v = Clamp((a - t0) / 0.55)
			local back = 1 + 1.7 * (v - 1) ^ 3 + 1.7 * (v - 1) ^ 2
			local al = Clamp((a - t0) / 0.2) * Clamp((len - a) / 0.7)
			local full = U * 0.085 * K ^ 0.5 * (nk > 2 and 0.9 or 1) -- (a 64 px icon: not much bigger than it is)
			local sz = full * (0.45 + 0.55 * back)
			local ix = x + (i - (nk + 1) / 2) * full * (nk > 2 and 1.14 or 1.2)
			local iy = y - U * 0.05 - Ease(Clamp(a / 1.3)) * U * 0.11 + abs(i - (nk + 1) / 2) * U * 0.012
			Glow(c[1], c[2], c[3], ix, iy, sz * 0.95, (i == 1 and 0.45 or 0.3) * al * s)
			if i == 1 then
				if T.halo then -- (a halo that pulses round it)
					local p = 0.5 + 0.5 * sin(a * 5)
					Stamp("ping", l[1], l[2], l[3], ix, iy, sz * (1.9 + 0.25 * p), al * s * (0.45 + 0.3 * p), a * 0.3)
				end
				Stamp("ping", c[1], c[2], c[3], ix, iy, sz * 1.5, 0.5 * al * s, 0) -- (its frame: a ring of its quality)
			end
			ic:SetTexture(it.icon)
			ic:SetSize(sz, sz)
			ic:ClearAllPoints()
			ic:SetPoint("CENTER", cv, "TOPLEFT", ix, -iy) -- (at the middle: a mirrored craft leaves the item as it is)
			ic:SetAlpha(al)
			ic:Show()
			Count(i, it, a, s, ix, iy, sz, U, al)
		else
			ic:Hide()
			Count(i, nil)
		end
	end
end

-- The +1 of a skill-up (mock: Tools/craft-vision-skillup-mock.html, A): a number rises beside the item and fades, one glint.
-- run.up = the points, run.upAt = when the game's line came; it waits for the finish (or until half a second in) so the item shows first.
local UP_DELAY, UP_LEN = 0.5, 1.5
local function SkillUp(a, s, U, x, y)
	local fs = cv.craftUp
	local g = a - max(run.upAt - run.endAt, UP_DELAY)
	if g < 0 or g > UP_LEN then
		if fs then fs:Hide() end
		return
	end
	if not fs then
		fs = cv:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		fs:SetTextColor(1, 0.94, 0.67)
		cv.craftUp = fs
	end
	local v = g / UP_LEN
	local size = max(12, floor(U * 0.05))
	if fs.size ~= size then -- (the game's own font, at this screen's size)
		fs:SetFont(fs:GetFont(), size, "OUTLINE")
		fs.size = size
	end
	local px = x + U * 0.12
	local py = y - U * 0.05 - Ease(Clamp(a / 1.3)) * U * 0.11 - U * 0.03 - Ease(v) * U * 0.13
	Stamp("star", 1, 0.94, 0.67, px, py, U * 0.07 * sin(Clamp(g / 0.5) * pi), Clamp(s), g * 2)
	fs:SetText("+" .. run.up)
	fs:SetAlpha(Clamp(g / 0.15) * Clamp(1 - (v - 0.55) / 0.45) * Clamp(s))
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", cv, "TOPLEFT", px, -py)
	fs:Show()
end

-- ---- the loop ----
local function HideAll(from, pool)
	pool = pool or cs
	for i = from, #pool do pool[i]:Hide() end
end

-- ---- the camera swings round to the front (craftVisionCamera) ----
-- A camera script of our own (Camera/CameraScripts.lua) played by hand: turn 180 degrees, 8 lower and in to
-- FRONT_ZOOM yards together over FRONT_SWING seconds, then a slow sway; its When it ends puts the turn, tilt and
-- zoom back over 1.4 s (EndFront, as the craft's last frame goes). The looks sit at the hands as seen from behind
-- (HX, HY); from the front they sit lower and bigger: FRONT_K and FRONT_HY are by eye from one shot (qfd98, Tailoring: the ring sat about 0.07 of the screen too low and wide).
local FRONT_ID, FRONT_SWING, FRONT_ZOOM = "craftfront", 1.4, 4.2
local FRONT_K, FRONT_HY = 1.3, 0.54
local frontAt = nil -- (when our camera script started: how far round it is by the clock)

-- The slow sway while a craft shows, and the stand-in for it once the craft is over (a wait of an hour, again and again).
local function SwayLoop()
	local N = ns.NewCameraScriptStep
	local sway = N("sway")
	sway.arc, sway.min, sway.secs, sway.drift, sway.pause = 5, 3, 5, 0, 0
	local loop = N("repeat")
	loop.times, loop.steps = 0, { sway }
	return loop
end
local function HoldLoop()
	local N = ns.NewCameraScriptStep
	local wait = N("wait")
	wait.what, wait.secs = "time", 3600
	local loop = N("repeat")
	loop.times, loop.steps = 0, { wait }
	return loop
end

local function FrontScript()
	local N = ns.NewCameraScriptStep
	local turn = N("rotate")
	turn.deg, turn.secs, turn.way, turn.speedUp, turn.slowDown = 180, FRONT_SWING, "left", "long", "long"
	local lower = N("tilt")
	lower.deg, lower.secs, lower.speedUp, lower.slowDown = 8, FRONT_SWING, "long", "long"
	local together = N("together")
	together.steps = { turn, lower }
	if (GetCameraZoom and GetCameraZoom() or 0) > FRONT_ZOOM + 0.3 then -- (only in: never pulls you back out)
		local zoom = N("zoom")
		zoom.to, zoom.secs = FRONT_ZOOM, FRONT_SWING + 0.1
		together.steps[3] = zoom
	end
	local loop = SwayLoop()
	local back = N("putback")
	back.secs = 1.4
	return ns.CleanCameraScript({ id = FRONT_ID, name = L["Craft camera"], steps = { together, loop }, ending = { back },
		rules = { camera = "stop", fight = "putback", walk = "putback", zoom = "ignore", ends = "putback",
			cast = "ignore", window = "ignore", closed = "ignore", done = "hold" } }, FRONT_ID)
end

local function FrontPlaying()
	local playing = ns.PlayingCameraScript and ns.PlayingCameraScript()
	return playing and playing.id == FRONT_ID
end

-- A real craft starts it (not one already running: yours, a quest giver's, ours still putting back).
local frontHeld = false -- (the craft is over and the camera stays in front, until you move or jump)
local function StartFront()
	-- (No SceneScriptPlaying: Cameras left out. PlayCameraScript has a stand-in then, Modules.lua, so it can't tell.)
	if not ns.Setting("craftVisionCamera") or not ns.SceneScriptPlaying or ns.SceneScriptPlaying() then return end
	if frontHeld then -- (the next craft: the sway goes on from where the camera sits, no swing in again)
		frontHeld = false
		if frontAt and FrontPlaying() and GetTime() - frontAt < FRONT_SWING then return end -- (still swinging round: it sways after, as it was going to)
		if FrontPlaying() and ns.CameraScriptPlaySteps and ns.CameraScriptPlaySteps(nil, { SwayLoop() }, "craft again", 0.6) then return end
		frontAt = nil -- (it went back meanwhile: a swing as for the first)
	end
	if ns.PlayingCameraScript() then return end
	if (IsMounted and IsMounted()) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
	if (GetCameraZoom and GetCameraZoom() or 8) < 1 then return end -- (first person)
	if ns.PlayCameraScript(FrontScript()) then frontAt = GetTime() end
end

-- Its put back, once the craft's last frame is drawn (a craft right after keeps the camera: Begin).
local function EndFront()
	frontAt, frontHeld = nil, false
	if FrontPlaying() then ns.EndCameraScript() end
end

-- A jump puts it back as moving does (the script's own Walk rule sees the walking). Hooked once, the first time it holds.
local jumpHooked = false
local function HookJump()
	if jumpHooked or not hooksecurefunc or not _G.JumpOrAscendStart then return end
	jumpHooked = true
	hooksecurefunc("JumpOrAscendStart", function() if frontHeld then EndFront() end end)
end

-- The craft is over, finished or cancelled: the camera stays in front, the sway stopped, until you move or jump: only
-- those put it back (the user, 2026-12-24). Cancelled while it still swings round: it finishes the swing, then holds.
-- False when it can't (our script is gone): the caller puts it back.
local function HoldFront()
	if not ns.Setting("craftVisionStay") then return false end
	if not frontAt or not FrontPlaying() or not ns.CameraScriptPlaySteps then return false end
	local left, at = FRONT_SWING - (GetTime() - frontAt), frontAt
	if left > 0 then
		frontHeld = true
		HookJump()
		C_Timer.After(left, function()
			if frontHeld and frontAt == at and FrontPlaying() then
				ns.CameraScriptPlaySteps(nil, { HoldLoop() }, "craft over, the camera stays", 0.6)
			end
		end)
		return true
	end
	if not ns.CameraScriptPlaySteps(nil, { HoldLoop() }, "craft over, the camera stays", 0.6) then return false end
	frontHeld = true
	HookJump()
	return true
end

-- How far round the camera is, 0 (behind you) to 1 (in front), eased as its turn is; 0 once the script is gone.
local function FrontShare()
	if not frontAt then return 0 end
	if not FrontPlaying() then frontAt = nil return 0 end
	local k = Clamp((GetTime() - frontAt) / FRONT_SWING)
	return k * k * (3 - 2 * k)
end

-- ---- the screen edge (craftVisionEdge): one per profession, Tools/craft-focus-mock.html ----
-- Tint.lua's vignette on the overlay layer (shown with CineMode hiding the UI). Each profession has its own color and
-- motion: EDGES[look](k, t) returns the edge's size, its color r g b, and how dark each side is (top, bottom, left,
-- right: 0-1). Edge.Draw runs each frame of a real craft (Update) and sets only numbers: no tables, no strings.
-- ns.CraftEdgeDemo(look or "all") plays one loop of it (1 s in, the craft, 1 s out) with the look at the hands.
local Edge = {}
do
	local LOOP = 6.2
	-- (All gentle: slow swells of a few percent, never a flash or a tick.)
	local EDGES = {
		tailoring = function(_, t) local w = .15 * math.sin(t * 1.2) return .24, .224, .077, .196, .55, .6, .7 + w, .7 - w end,
		alchemy = function(_, t) return .24, .042, .182, .077, .5, .85 + .07 * math.sin(t * 1.4), .6, .6 end,
		enchanting = function(_, t)
			local w = t * 1.1
			return .22, .14, .07, .28, .6 + .08 * math.sin(w), .6 + .08 * math.sin(w + 1.6), .6 + .08 * math.sin(w + 3.1), .6 + .08 * math.sin(w + 4.7)
		end,
		cooking = function(_, t) return .24, .266, .112, .014, .45, .8 + .06 * math.sin(t * 2.1) * math.sin(t * 1.3), .55, .55 end,
		blacksmithing = function(_, t) -- (a slow swell, about every 3.5 s, in step with nothing)
			local h = .5 + .5 * math.sin(t * 1.8)
			return .2 + .02 * h, .308, .077, .021, .6 + .1 * h, .65 + .1 * h, .65 + .1 * h, .65 + .1 * h
		end,
		engineering = function(_, t) local h = .06 * math.sin(t * 1.2) return .2, .035, .098, .224, .6 + h, .6 + h, .6, .6 end,
		leatherworking = function(_, t) local w = .12 * math.sin(t * .8) return .24, .182, .112, .042, .5, .6, .65 + w, .65 - w end,
		inscription = function(_, t) local w = .08 * math.sin(t * 1) return .22, .126, .07, .196, .55, .6, .65 + w, .65 - w end,
		jewelcrafting = function(_, t) local w = .08 * math.sin(t * 1.2) return .22, .042, .168, .196, .6 + w, .6 - w, .6, .6 end,
		default = function() return .2, 0, 0, 0, .7, .7, .7, .7 end,
	}
	local EORDER = { "tailoring", "alchemy", "enchanting", "cooking", "blacksmithing", "engineering", "leatherworking" }
	local holder, pieces, label
	local started, nextOf, demoLook
	-- (A real craft's edge is one thing across crafts in a row: it comes in with the first, stays up between them, and lets go
	-- a moment after the last. lvl: how far in; edgeT0: the clock its swells run on; releaseAt: when the last craft ended.)
	local live, lvl, lvlAt, edgeT0, edgeLook, releaseAt, grace = false, 0, 0, 0, nil, nil, 0
	local EDGE_OUT, EDGE_GRACE, EDGE_GRACE_BAD = 0.8, 1.5, 0.3 -- (seconds out; the wait for the next craft after a good one and a cancelled one)

	local function Make()
		if holder or not ns.CreateVignette then return holder ~= nil end
		holder = CreateFrame("Frame", nil, UIParent)
		ns.CoverWorld(holder)
		holder:SetFrameStrata("FULLSCREEN_DIALOG")
		ns.AddOverlay(holder) -- (shown with the UI hidden too)
		pieces = ns.CreateVignette(holder)
		label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		label:SetPoint("TOP", holder, "TOP", 0, -90)
		holder:Hide()
		return true
	end

	-- k: how far in (0-1), t: seconds
	function Edge.Draw(look, k, t)
		if not Make() then return end
		local size, r, g, b, top, bottom, left, right = (EDGES[look] or EDGES.default)(k, t)
		top, bottom, left, right = min(1, top * k), min(1, bottom * k), min(1, left * k), min(1, right * k)
		local most = max(max(top, bottom), max(left, right))
		if not holder:IsShown() then holder:Show() end -- (never hidden here: the demo's own OnUpdate runs only while it shows)
		ns.SetVignette(pieces, size, most, r, g, b)
		pieces.top:SetVertexColor(r, g, b, top)
		pieces.bottom:SetVertexColor(r, g, b, bottom)
		pieces.left:SetVertexColor(r, g, b, left)
		pieces.right:SetVertexColor(r, g, b, right)
		pieces.topLeft:SetVertexColor(r, g, b, (top + left) / 2)
		pieces.topRight:SetVertexColor(r, g, b, (top + right) / 2)
		pieces.bottomLeft:SetVertexColor(r, g, b, (bottom + left) / 2)
		pieces.bottomRight:SetVertexColor(r, g, b, (bottom + right) / 2)
	end
	local function Ease(now, up)
		local dt = now - lvlAt
		lvlAt = now
		if dt < 0 then dt = 0 end
		if up then lvl = min(1, lvl + dt / RAMP) else lvl = max(0, lvl - dt / EDGE_OUT) end
		Edge.Draw(edgeLook, lvl * lvl * (3 - 2 * lvl), now - edgeT0)
	end
	local function Drive() -- (the holder's frame once no craft is running: holds the edge for the next craft, then lets it go)
		if started then return end -- (the demo has the holder)
		local now = GetTime()
		local up = releaseAt ~= nil and (now - releaseAt) < grace
		if not up and lvl <= 0 then Edge.Off() return end
		Ease(now, up)
	end
	function Edge.Run(look, up) -- (each frame of a real craft, up while it runs or finishes well: no ramp again if a craft's edge is still up)
		if started or not Make() then return end
		local now = GetTime()
		if not live then live, lvl, lvlAt, edgeT0 = true, 0, now, now end
		if releaseAt then releaseAt = nil ns.SetOnUpdate(holder, nil) end
		edgeLook = look
		Ease(now, up)
	end
	function Edge.Stop(ok) -- (a craft ended: the demo's own look starting calls Stop too, and must not end the demo)
		if started or not live or releaseAt then return end
		releaseAt, grace = GetTime(), ok and EDGE_GRACE or EDGE_GRACE_BAD
		ns.SetOnUpdate(holder, Drive)
	end
	function Edge.Off()
		live, lvl, releaseAt = false, 0, nil
		if holder and holder:IsShown() then holder:Hide() end
		if holder then ns.SetOnUpdate(holder, nil) end
		started, nextOf = nil, nil
	end

	local function Show(lookName)
		demoLook, started = lookName, GetTime()
		label:SetText(L[NAME_OF[lookName] or lookName] .. (nextOf and ("   (" .. nextOf .. ")") or ""))
		if Has(lookName) then ns.CraftVisionDemo(lookName, 3.5, true) end
	end
	local function NextLook(from)
		for i = from, #EORDER do
			if Has(EORDER[i]) then return i end
		end
	end
	local function Tick()
		if not started then return end
		local t = GetTime() - started
		if t >= LOOP then
			local nxt = nextOf and NextLook(nextOf + 1)
			if nxt then
				nextOf = nxt
				Show(EORDER[nxt])
			else
				Edge.Off()
			end
			return
		end
		local k = t < 1 and t or (t < 5.2 and 1 or Clamp(1 - (t - 5.2)))
		Edge.Draw(demoLook, k * k * (3 - 2 * k), t)
	end
	ns.CraftEdgeTick = function() Tick() if releaseAt then Drive() end end -- (the offline harness has no frame clock for the holder's own frame)
	function ns.CraftEdgeDemo(lookName) -- (lookName "all": each profession you have, one after another)
		if not Make() then return end
		nextOf = nil
		if lookName == "all" then
			nextOf = NextLook(1)
			if not nextOf then return end
			lookName = EORDER[nextOf]
		end
		ns.SetOnUpdate(holder, Tick)
		holder:Show()
		Show(lookName)
	end
	ns.CraftEdgeDemoStop = Edge.Off
	function ns.CraftEdgeState() -- (the kit test: is the edge up, and how dark is its darkest piece)
		local top = 0
		if holder and holder:IsShown() and pieces then
			for _, piece in pairs(pieces) do
				if piece:IsShown() then top = max(top, select(4, piece:GetVertexColor()) or 0) end
			end
		end
		return { shown = holder and holder:IsShown() or false, alpha = top, which = demoLook }
	end
end

-- ---- the show and the recording (dev): every profession's look, a title card on each ----
-- (/cine debug crafts plays them by itself. /cine debug craftsreal is the same show, a real craft for each: craft anything,
-- linen bandages, and each finished craft moves on to the next profession.)
local Rec = {}
do
	-- ---- the beats ----
	-- (Mock: Tools/craft-demo-title-mock.html, A: the profession's icon beside its name, a caption under it for the beat.
	-- No crafting needed: each beat is the page's demo, with the camera and edge of a real craft. The retail-only
	-- professions play on any client. A skill-up, three of one item and three different items are spread over the list.)
	Rec.ICON = { alchemy = "Trade_Alchemy", cooking = "INV_Misc_Food_15", blacksmithing = "Trade_BlackSmithing",
		enchanting = "Trade_Engraving", jewelcrafting = "INV_Misc_Gem_01", engineering = "Trade_Engineering",
		inscription = "INV_Inscription_Tradeskill01", tailoring = "Trade_Tailoring", leatherworking = "Trade_LeatherWorking",
		firstaid = "INV_Misc_Bandage_01" }
	local SHOW_LEN, SHOW_GAP, SHOW_Q = 3.5, 0.8, 4 -- (seconds a look runs before its finish, the pause between, Epic)
	local EXTRA = { blacksmithing = "up", jewelcrafting = "x3", inscription = "items", tailoring = "up",
		leatherworking = "x3", cooking = "items", firstaid = "up" }
	local CAPTION = { up = "Skill up +1", x3 = "x3", items = "3 items" }
	local card, beats, beatAt, waiting -- (waiting: each beat starts with a real craft)
	local function MakeCard()
		local c = CreateFrame("Frame", nil, UIParent)
		c:SetFrameStrata("FULLSCREEN_DIALOG")
		c:SetSize(10, 10)
		c.box = CreateFrame("Frame", nil, c)
		if ns.RoundBox then ns.RoundBox(c.box, { 0.17, 0.11, 0.04 }, { 0.79, 0.64, 0.29, 1 }, 10) end
		c.icon = c.box:CreateTexture(nil, "ARTWORK")
		c.icon:SetPoint("TOPLEFT", 5, -5)
		c.icon:SetPoint("BOTTOMRIGHT", -5, 5)
		c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		c.cap = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		c.cap:SetTextColor(0.62, 0.88, 0.54)
		ns.AddOverlay(c) -- (shown with the UI hidden too)
		c:Hide()
		return c
	end
	function Rec.CardSet(look, caption) -- (once a beat: the sizes follow the screen)
		if not card then card = MakeCard() end
		local H = UIParent:GetHeight()
		local sz = max(24, floor(H * 0.05))
		local path = card.name:GetFont() -- (the game's own font: the language's too)
		card.name:SetFont(path, max(14, floor(sz * 0.64)), "OUTLINE")
		card.cap:SetFont(path, max(10, floor(sz * 0.32)), "OUTLINE")
		card.name:SetText(NAME_OF[look] or look)
		card.cap:SetText(caption or "")
		card.icon:SetTexture("Interface\\Icons\\" .. (Rec.ICON[look] or "INV_Misc_QuestionMark"))
		card.box:SetSize(sz, sz)
		local gap = floor(sz * 0.26)
		card:SetSize(sz + gap + card.name:GetStringWidth(), sz)
		card.box:ClearAllPoints()
		card.box:SetPoint("LEFT", card, "LEFT", 0, 0)
		card.name:ClearAllPoints()
		card.name:SetPoint("LEFT", card.box, "RIGHT", gap, 0)
		card.cap:ClearAllPoints()
		card.cap:SetPoint("TOP", card, "BOTTOM", 0, -floor(sz * 0.2))
		card:ClearAllPoints()
		card:SetPoint("TOP", UIParent, "TOP", 0, -floor(H * 0.07))
		card:SetAlpha(0)
		card:Show()
	end
	-- (Each frame of the beat's run: in over the first half second, out over the last 0.6 s of the finish; the caption comes with the finish.)
	function Rec.CardAlpha(t, after)
		if not card then return end
		local a = Clamp(t / 0.5)
		if after > 0 then a = a * Clamp(((run.ok and Tier(run.item).len or FADE_BAD) + 0.1 - after) / 0.6) end
		card:SetAlpha(a)
		card.cap:SetAlpha(after > 0 and Clamp(after / 0.3) or 0)
	end
	function Rec.CardOff() if card then card:Hide() end end
	local function MakeBeats()
		beats, beatAt = {}, 1
		for _, look in ipairs(ORDER) do beats[#beats + 1] = { look = look, extra = EXTRA[look] } end
		return #beats
	end
	function Rec.Present(look, b) -- (a beat's finish extras on the run showing, and its title card)
		if b.extra == "up" then ns.CraftVisionDemoUp(1)
		elseif b.extra == "x3" then ns.CraftVisionDemoMore(3, 1)
		elseif b.extra == "items" then ns.CraftVisionDemoMore(1, 3) end
		Rec.CardSet(look, CAPTION[b.extra])
	end
	local Beat
	local function Wait() -- (until the beat's craft is over, then a pause, then the next)
		C_Timer.After(0.25, function()
			if not beats then return end
			if run then return Wait() end
			beatAt = beatAt + 1
			C_Timer.After(SHOW_GAP, function() if beats then Beat() end end)
		end)
	end
	function Beat()
		local b = beats and beats[beatAt]
		if not b then beats, beatAt = nil, nil return end
		if not (ns.CraftVisionDemo(b.look, SHOW_LEN, true, nil, SHOW_Q) and run) then -- (not made: on to the next)
			beatAt = beatAt + 1
			return Beat()
		end
		run.spell, run.title = -1, true -- (a craft's edge and hidden frames; no real cast event is that spell)
		StartFront() -- (the camera in front, as a craft's)
		Rec.Present(b.look, b)
		Wait()
	end
	function Rec.ShowRun(on) -- the number of beats
		if not on then
			beats, beatAt, waiting = nil, nil, nil
			Rec.CardOff()
			if ns.CraftVisionStop then ns.CraftVisionStop() end
			return 0
		end
		if beats then return #beats end
		local n = MakeBeats()
		Beat()
		return n
	end
	-- The same beats, a real craft each (craft anything: linen bandages): the craft plays the next profession's look and its
	-- extras, a finished one moves on, a cancelled one repeats; the last ends it. Every profession plays on any client.
	function Rec.Start() waiting = true return MakeBeats() end
	function Rec.Off() beats, beatAt, waiting = nil, nil, nil Rec.CardOff() end
	function Rec.Current() -- the look, the quality and the beat; nil when not waiting for a craft
		local b = waiting and beats and beats[beatAt]
		if b then return b.look, SHOW_Q, b end
	end
	function Rec.Done() -- a craft finished
		if not (waiting and beats) then return end
		beatAt = beatAt + 1
		if beatAt > #beats then beats, beatAt, waiting = nil, nil, nil end -- (the last one keeps its card until its craft ends)
	end
	function Rec.State()
		return { on = beats ~= nil, waiting = waiting == true, at = beatAt, n = beats and #beats or 0,
			card = card and card:IsShown() and card.name:GetText() or nil, cap = card and card.cap:GetText() or nil,
			alpha = card and card:GetAlpha() or 0, capAlpha = card and card.cap:GetAlpha() or 0 }
	end
end
ns.CraftVisionRecord = function(on) if on then return Rec.Start() end Rec.Off() end
ns.CraftVisionRecordState = Rec.State
ns.CraftVisionShow, ns.CraftVisionShowState = Rec.ShowRun, Rec.State

local lootEv = CreateFrame("Frame") -- (the loot events, only while a Disenchant plays: its handler is further down)
local function HideItems(c) -- (the finish's icons 2 and 3 and the counts)
	if c.craftIcon2 then c.craftIcon2:Hide() end
	if c.craftIcon3 then c.craftIcon3:Hide() end
	if c.craftCnt then for i = 1, 3 do if c.craftCnt[i] then c.craftCnt[i]:Hide() end end end
end
local carry -- (a craft cut off in its finish by the next one: its run, so its whole finish (rings, item, x3, +1) plays on over it)
local function Stop(keepCamera, release)
	local hero = run and run.hero
	if not keepCamera then carry = nil end
	local good = not run or run.ok ~= false -- (a craft cut short lets its edge go sooner)
	Rec.CardOff()
	ns.FrameHider.Release("craft") -- (the cast bar and window the player listed come back)
	Edge.Stop(good)
	if not keepCamera and frontAt and (release or not HoldFront()) then EndFront() end
	run = nil
	lootEv:UnregisterAllEvents()
	if frame then
		frame:Hide()
		if frame.craftIcon then frame.craftIcon:Hide() end
		HideItems(frame)
	end
	HideAll(1, slots)
	if hero then
		HideAll(1, hero.slots)
		if hero.fx.craftIcon then hero.fx.craftIcon:Hide() end
		HideItems(hero.fx)
	end
	used = 0
	flipW, hueC, hueS, SEEDN = nil, nil, nil, 0
end

local function Update()
	if not run then return end
	local now = GetTime()
	local t = now - run.start
	if t < 0 then return end
	local endT = run.endAt and (run.endAt - run.start) or nil
	local after = endT and (t - endT) or 0
	if endT and after > (run.ok and Tier(run.item).len or FADE_BAD) + 0.2 then Stop() return end
	if not run.endAt and t > run.len + SAFETY then run.endAt, run.ok = now, false end -- (no end event came)
	local strength = run.str
	local ramp = Clamp(t / RAMP)
	local fade = after > 0 and Clamp(1 - after / (run.ok and FADE_OK or FADE_BAD)) or 1
	local s = ramp * fade * strength
	used = 0
	local hero = run.hero
	if run.spell and db then
		ns.FrameHider.Hide("craft") -- (set each frame: the game puts the cast bar back to full as a cast starts)
		if db.craftVisionEdge then
			Edge.Run(run.look, strength > 0 and (not run.endAt or run.ok)) -- (in with the first craft, up through the finish and the next craft)
		end
	end
	if hero then
		cv, cs = hero.fx, hero.slots
		W, H = cv:GetSize()
	else
		cv, cs = frame, slots
	end
	local front = not hero and frontAt and FrontShare() or 0 -- (the camera in front: the hands lower and bigger)
	local U = H * (hero and hero.scale or 1) * (1 + (FRONT_K - 1) * front)
	local x, y = W * HX, H * ((hero and hero.hy or HY) + run.nud + (FRONT_HY - HY) * front)
	if not hero and ns.ShoulderCraftFollows and ns.ShoulderCraftFollows() then -- (over your shoulder, the Follow HUD's row: round where you stand, in front too:
		-- the game's offset is the camera's sideways, so you stand on the same side from the front; the user's shot, 2026-12-23)
		local sx, sy = ns.ShoulderCraftSpot()
		x, y = x + sx * W / UIParent:GetWidth(), y + sy * H / UIParent:GetHeight()
	end
	run.hx, run.hy = x, y -- (where the hands are drawn: the tests read it)
	local look = LOOKS[run.look]
	SEEDN, hueC, hueS = run.seed or 0, run.hueC, run.hueS
	flipW = run.flip and 2 * x or nil
	local tt = (endT and min(t, endT + 0.001) or t) * (run.spd or 1)
	local q = run.q
	if q then -- (the base look by the item's quality)
		local B = QualityStep(q)
		tintK, tintC = B.tint > 0 and B.tint or nil, QT[max(1, min(5, q))].col
		look.draw(tt, s * B.gain, U * B.size, x, y, run.len)
		tintK = nil
	else
		look.draw(tt, s, U, x, y, run.len)
	end
	if after > 0 and run.ok then -- (the finish: the item rises, once)
		Finish(run.look, after, strength, U, x, y, run.item)
		if run.up then SkillUp(after, strength, U, x, y) end -- (the finish's own strength: s has faded by now)
	elseif cv.craftUp then
		cv.craftUp:Hide()
	end
	if q then -- (the extras last: when the pool is full they are the pieces cut, never the look or its finish)
		local ex = after > 0 and Clamp(1 - after / 0.4) or 1 -- (and they leave as the finish begins)
		if ex > 0 then QualityExtras(q, tt, s * ex, U, x, y) end
	end
	if carry then
		local a = now - carry.endAt
		if a < Tier(carry.item).len and not (run.endAt and run.ok) then
			local cur = run
			run = carry -- (the finish reads its own run: items, counts, +1)
			Finish(carry.look, a, strength, U, x, y, carry.item)
			if carry.up then SkillUp(a, strength, U, x, y) end
			run = cur
		else
			if not (run.endAt and run.ok) then -- (this craft's own finish has drawn its items already)
				if cv.craftIcon then cv.craftIcon:Hide() end
				HideItems(cv)
				if cv.craftUp then cv.craftUp:Hide() end
			end
			carry = nil
		end
	end
	if run.title then Rec.CardAlpha(t, after) end -- (the show's title card)
	HideAll(used + 1)
	run.drawn = used
end

local function Begin(lookName, len, hero)
	if not frame then return end
	if run then
		carry = run.ok and run.endAt and GetTime() - run.endAt < Tier(run.item).len and run or nil
		Stop(true)
	end
	W, H = ns.CoverSize()
	run = { look = lookName, start = GetTime(), len = len or DEFAULT_LEN, hero = hero,
		str = ns.Setting("craftVisionStrength"), nud = ns.Setting(LookKey("craftVisionNudge", lookName)) } -- (this profession's own, read once)
	if not (db and db.craftVisionVary == false) then -- (each craft differs: its speed, mirror, colour turn and scatter)
		local deg = (math.random() - 0.5) * 28 * pi / 180
		run.seed, run.spd, run.flip = math.random() * 9973, 0.88 + 0.27 * math.random(), math.random() > 0.5
		run.hueC, run.hueS = cos(deg), sin(deg)
	end
	frame:Show()
	if loop then loop() end
end

-- Casts that are not a recipe but make things (the probe q1c04: no CRAFT_BEGIN, no crafted result; the cast, then the loot window).
local NONRECIPE = { [13262] = "enchanting" } -- (Disenchant)
local LOOT_WINDOW = 2.5 -- (seconds after the cast's end that its loot still counts)
-- The look for a recipe's spell: its base profession's, else Alchemy's.
local function LookOfSpell(spellID)
	local trade = _G.C_TradeSkillUI
	local info = trade and trade.GetProfessionInfoByRecipeID and trade.GetProfessionInfoByRecipeID(spellID)
	if info then
		return LOOK_OF[info.parentProfessionID or 0] or LOOK_OF[info.professionID or 0] or "alchemy", info
	end
	return "alchemy"
end
ns.CraftVisionLookOfSpell = LookOfSpell

-- ---- the game's events ----
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end

-- The quality (1 common ... 5 legendary) of what a recipe makes, or nil when the game gives no item for it.
local function ItemOfRecipe(spell) -- (what a recipe makes: its item id, or nil: an enchant, or the game can't say)
	local T = _G.C_TradeSkillUI
	local info = T and T.GetRecipeOutputItemData and T.GetRecipeOutputItemData(spell)
	local id = type(info) == "table" and info.itemID
	if id and Plain(id) and type(id) == "number" then return id end
end
local function QualityOfItem(id)
	local C = _G.C_Item
	if id and C and C.GetItemQualityByID then
		local q = C.GetItemQualityByID(id)
		if type(q) == "number" and Plain(q) then return q end
	end
end

-- The professions this character has learned, as a set of looks (retail: its profession list, then a skill line's
-- number; Classic: its skill lines by name). nil when the client can't tell: the page then lists all.
-- Mining isn't a look: Smelting plays Blacksmithing's, under its switch. set.mining is its name as the game says it,
-- so the page's row says Mining to a miner who is no blacksmith.
local MINING_LINE, MINING_SPELL = 186, 2575
local SPELL_OF = { alchemy = 2259, blacksmithing = 2018, enchanting = 7411, jewelcrafting = 25229, engineering = 4036,
	inscription = 45357, tailoring = 3908, leatherworking = 2108, cooking = 2550, firstaid = 3273 } -- (each one's first rank)
local function Learned()
	local set, told = {}, false
	if _G.GetProfessions and _G.GetProfessionInfo then
		told = true
		local list = { GetProfessions() }
		for i = 1, 5 do
			if list[i] then
				local ok, name, _, _, _, _, _, line = pcall(GetProfessionInfo, list[i])
				local look = ok and Plain(line) and LOOK_OF[line]
				if look and line == MINING_LINE then set.mining = name
				elseif look then set[look] = true end
			end
		end
	end
	if _G.GetNumSkillLines and _G.GetSkillLineInfo then
		told = true
		local names = {}
		local SpellName = (_G.C_Spell and _G.C_Spell.GetSpellName) or function(id) return (_G.GetSpellInfo(id)) end
		for _, look in ipairs(ORDER) do
			names[NAME_OF[look]], names[L[NAME_OF[look]]] = look, look
			-- (the line is in the game's language, and its spell has the same name)
			local ok, name = pcall(SpellName, SPELL_OF[look])
			if ok and type(name) == "string" and Plain(name) then names[name] = look end
		end
		names.Mining = "mining"
		local ok, mining = pcall(SpellName, MINING_SPELL)
		if ok and type(mining) == "string" and Plain(mining) then names[mining] = "mining" end
		for i = 1, tonumber(GetNumSkillLines()) or 0 do
			local name, header = GetSkillLineInfo(i)
			local look = not header and Plain(name) and names[name]
			if look then set[look] = look == "mining" and name or true end
		end
	end
	return told and set or nil
end
ns.CraftVisionLearned = Learned

-- Does this profession's page say to stay quiet for this item (a single one skipped)?
local function Skipped(look, itemID)
	local f = db and db.craftVisionFilter and db.craftVisionFilter[look]
	if not f then return false end
	if itemID and f.items and f.items[itemID] then return true end
	return false
end
ns.CraftVisionSkips = Skipped
local rankPattern -- (the game's "Your skill in %s has increased to %d." as a pattern, made once)
local lastRank = {} -- (skill name -> the rank its last line said: the +1 is the new rank minus this)
local lastItem = {} -- (look -> the item id of the last craft, skipped or not: the page's "Skip it")
ns.CraftVisionLastItem = function(look) return lastItem[look] end

-- An item made: more of one already in the finish's list, or a new kind (three at most). icon nil: nothing added.
local function AddMade(id, n, icon, quality)
	local list = run.items
	if not list then list = {} run.items = list end
	for i = 1, #list do
		if list[i].id == id then list[i].n = list[i].n + n return end
	end
	if icon and #list < 3 then
		list[#list + 1] = { id = id, icon = icon, n = n, t = GetTime(), quality = quality }
		run.item = list[1]
	end
end
local function OnEvent(self, event, a, _, c)
	if event == "PLAYER_LOGIN" then
		db = ns.GetDB()
		self.Sync() -- (the craft and cast events listen only while the page is on)
		return
	end
	if event == "TRADE_SKILL_CRAFT_BEGIN" then
		if not ns.Setting("craftVision") or not Plain(a) or type(a) ~= "number" then return end
		local rl, rq, rb = Rec.Current()
		if rl then -- (recording: this craft plays the next look at the next quality, whatever it makes)
			Begin(rl, DEFAULT_LEN)
			if run then
				run.spell, run.q, run.rec = a, rq, true
				run.item = { icon = "Interface\\Icons\\" .. (DEMO_ICON[rl] or "INV_Misc_QuestionMark"), quality = rq }
				run.title = true
				Rec.Present(rl, rb)
				StartFront()
			end
			return
		end
		local look = LookOfSpell(a)
		if not Has(look) or not ns.Setting(ShowKey(look)) then return end -- (this profession's tick is off)
		local item = ItemOfRecipe(a)
		lastItem[look] = item
		if Skipped(look, item) then return end -- (its type or the item itself is turned off on the page)
		Begin(look, DEFAULT_LEN)
		if run then run.spell, run.q = a, QualityOfItem(item) StartFront() end
		return
	end
	if event == "CHAT_MSG_SKILL" then -- (the line comes with the craft: the +1 floats up with the finish)
		if type(a) ~= "string" or not Plain(a) then return end -- (secret in some fights)
		if not rankPattern then
			local f = _G.SKILL_RANK_UP
			if type(f) ~= "string" then return end
			local p = f:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
			p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
			rankPattern = "^" .. p .. "$"
		end
		local name, rank = a:match(rankPattern)
		rank = tonumber(rank)
		if not (name and rank) then return end
		local last = lastRank[name]
		lastRank[name] = rank
		if run and run.spell and ns.Setting("craftVision") then
			local d = last and rank - last or 1 -- (the first line seen: one point, what a skill-up is)
			run.up, run.upAt = d >= 1 and d or 1, GetTime()
		end
		return
	end
	if event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then -- (what was made: icon and quality for the finish, and how many; a craft can send several)
		if run and run.spell and not run.rec and type(a) == "table" and Plain(a.itemID) and type(a.itemID) == "number"
			and not (Plain(a.firstCraftReward) and a.firstCraftReward) then
			local n = Plain(a.quantity) and type(a.quantity) == "number" and a.quantity >= 1 and floor(a.quantity) or 1
			local C = _G.C_Item
			AddMade(a.itemID, n, C and C.GetItemIconByID and C.GetItemIconByID(a.itemID),
				C and C.GetItemQualityByID and C.GetItemQualityByID(a.itemID) or 1)
		end
		return
	end
	if event == "UNIT_SPELLCAST_START" and (not run or run.endAt) and Plain(c) and NONRECIPE[c] and ns.Setting("craftVision") then
		local look = NONRECIPE[c] -- (a Disenchant: it starts on the cast, and reads its loot at the end)
		if Has(look) and ns.Setting(ShowKey(look)) then
			Begin(look, DEFAULT_LEN)
			if run then
				run.spell, run.dis = c, true
				lootEv:RegisterEvent("LOOT_READY")
				lootEv:RegisterEvent("LOOT_OPENED")
				lootEv:RegisterEvent("CHAT_MSG_LOOT")
				StartFront()
			end
		end
	end
	if not run or not run.spell then return end
	-- (The player's own cast events: unit, castGUID, spellID.)
	local spell = c
	if not Plain(spell) or spell ~= run.spell then return end
	if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		local _, _, _, startMs, endMs = UnitCastingInfo("player")
		if Plain(startMs) and Plain(endMs) and startMs and endMs and endMs > startMs then
			run.len = (endMs - startMs) / 1000
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if not run.endAt then
			run.endAt, run.ok = GetTime(), true
			if run.rec then Rec.Done() end
		end
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_STOP"
		or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if not run.endAt then run.endAt, run.ok = GetTime(), false end -- (STOP follows SUCCEEDED: only a cancel gets here first)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
-- (Off, nothing listens: every player cast would reach the handler for nothing. On at login and on the page switch,
-- and the loop's once-a-second check below picks up any other change (a profile, an import). Not while a craft shows:
-- its end events are still wanted.)
events.plain = { "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "CHAT_MSG_SKILL" }
events.cast = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }
events.on = false
function events.Sync()
	local want = db ~= nil and ns.Setting("craftVision") and true or false
	-- (turned off while the camera stays in front: it goes back. Not between two looks of the show.)
	if not want and frontHeld and not run and not Rec.State().on then EndFront() end
	if want == events.on or (not want and run) then return end
	events.on = want
	-- (A client that has no such event: the call errors, so pcall. Classic Era is unchecked in the game.)
	for _, e in ipairs(events.plain) do
		pcall(want and events.RegisterEvent or events.UnregisterEvent, events, e)
	end
	for _, e in ipairs(events.cast) do
		if want then pcall(events.RegisterUnitEvent, events, e, "player") else pcall(events.UnregisterEvent, events, e) end
	end
end
ns.CraftVisionSync = events.Sync -- (CineMode came on or went off: ns.RefreshOutsideCine)
events:SetScript("OnEvent", ns.Profiled("Craft Vision events", OnEvent))
-- What a Disenchant gave, two ways (the probes: q1c04 the window opened, q81b4 it never did, autoloot took it):
-- the loot window's slots, read as it is ready or opens (only readable then); else the chat line "You receive loot: [item]x3."
local lootPattern, lootPattern2 -- (the game's own lines as patterns, made once)
local function LootLine(text)
	if not lootPattern then
		local function Pat(f)
			if type(f) ~= "string" then return "^$" end
			f = f:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
			return "^" .. f:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
		end
		lootPattern, lootPattern2 = Pat(_G.LOOT_ITEM_SELF_MULTIPLE), Pat(_G.LOOT_ITEM_SELF)
	end
	local link, qty = text:match(lootPattern)
	if not link then link, qty = text:match(lootPattern2) end
	local id = link and tonumber(link:match("|Hitem:(%d+)"))
	return id, tonumber(qty) or 1
end
lootEv:SetScript("OnEvent", function(_, event, text)
	if not (run and run.dis) or (run.endAt and GetTime() - run.endAt > LOOT_WINDOW) then return end
	if event == "CHAT_MSG_LOOT" then
		if run.lootRead or type(text) ~= "string" or not Plain(text) then return end -- (the window's slots said it already)
		local id, n = LootLine(text)
		local C = _G.C_Item
		if id and C and C.GetItemIconByID then AddMade(id, n, C.GetItemIconByID(id), C.GetItemQualityByID and C.GetItemQualityByID(id) or 1) end
		return
	end
	local count = _G.GetNumLootItems and _G.GetNumLootItems()
	if not (Plain(count) and type(count) == "number" and count > 0) then return end
	local info, kind = _G.GetLootSlotInfo, _G.GetLootSlotType
	if not info or run.lootRead then return end
	run.lootRead = true -- (the first window with slots: one read per Disenchant)
	for i = 1, min(count, 6) do
		if not (kind and _G.LOOT_SLOT_ITEM) or kind(i) == _G.LOOT_SLOT_ITEM then -- (not coin, not currency)
			local tex, name, qty, _, quality = info(i)
			if tex and Plain(tex) and Plain(name) and Plain(qty) then
				local q = Plain(quality) and type(quality) == "number" and quality or 1 -- (the game's 0 poor, 1 common, 2 uncommon...: as the craft path reads it)
				AddMade(type(name) == "string" and name or tex, type(qty) == "number" and qty >= 1 and floor(qty) or 1, tex, q)
			end
		end
	end
end)

-- The overlay: one frame over the world, under the UI (shown with the UI hidden too).
frame = CreateFrame("Frame", nil, UIParent)
ns.CoverWorld(frame)
frame:SetFrameStrata("BACKGROUND")
frame:SetFrameLevel(3)
frame:EnableMouse(false)
ns.AddOverlay(frame)
frame:Hide()
slots, used = {}, 0
cv, cs = frame, slots
-- (Every frame only while a craft shows: nothing on the rest of the time.)
loop = ns.FeatureLoop(frame, ns.Profiled("Craft Vision", Update), function() events.Sync() return run ~= nil end, nil, function() Stop(false, true) end)

-- ---- the demo and the test's reads ----
-- Plays a look now (ok: a good ending, else a cancel at 60%).
function ns.CraftVisionDemo(lookName, len, ok, hero, quality)
	if not LOOKS[lookName] then return false end
	len = len or DEFAULT_LEN
	Begin(lookName, len, hero)
	run.spell = nil
	run.demoEnd = true
	run.item = { icon = "Interface\\Icons\\" .. (DEMO_ICON[lookName] or "INV_Misc_QuestionMark"), quality = quality or 4 } -- (a sample item)
	run.q = run.item.quality
	-- (The end comes from a timer, as a cast's would from its event.)
	local mine = run -- (only this demo's: an earlier demo's timer must not end the next one, q8cf's quality shots)
	C_Timer.After(ok == false and len * 0.6 or len, function()
		if run == mine and not run.endAt then run.endAt, run.ok = GetTime(), ok ~= false end
	end)
	return true
end
function ns.CraftVisionStop() Stop(false, true) end
function ns.CraftVisionDemoMore(count, kinds) -- (the test's: the demo item made `count` times, and up to 2 other kinds, as the game's results would set it)
	if not run then return end
	local first = run.item
	local list = { { id = 1, icon = first.icon, quality = first.quality, n = count or 1, t = GetTime() } }
	local more = { "INV_Misc_Food_15", "INV_Sword_04" }
	for i = 1, min(kinds or 1, 3) - 1 do list[#list + 1] = { id = i + 1, icon = "Interface\\Icons\\" .. more[i], quality = 1, n = 1, t = GetTime() } end
	run.items, run.item = list, list[1]
end
function ns.CraftVisionDemoUp(points) -- (the test's: the +1 of a skill-up on the demo showing, as the game's line would set it)
	if run then run.up, run.upAt = points or 1, GetTime() end
end
ns.CraftVisionHas = Has
ns.CraftVisionFollowsShoulder = true -- (the Follow HUD tab shows its row only with this loaded)
ns.CraftVisionShowKey = ShowKey

-- ---- its page (in the Visions hub, Moments; Options.lua calls it with the page helpers it shares) ----
-- As Tools/craft-vision-menu-v2-mock.html draws it: the picture, the professions you have learned (a last row
-- shows the rest), and under the list the open profession's own options: strength, height, finish ring,
-- the kinds of item to show it for and single items to skip. Nothing is open until a row is clicked.
function ns.CreateCraftVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Craft Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local spot = CreateFrame("Frame", nil, content)
	spot:SetSize(1, 18)
	spot:SetPoint("LEFT", title, "RIGHT", 1, 0)
	content.pageHelp, content.pageTitle = spot, title
	local switch = kit.PageSwitch(content, "craftVision", L["Enable Page"],
		L["On: everything below works as ticked. Off: none of it does, and each keeps its tick for " ..
		"when you turn this back on."], title, function() events.Sync() end)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local CARD_W, ROW_H = 560, 36
	local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
	local function Card(height, parent, fill, edge, corner)
		local card = CreateFrame("Frame", nil, parent or content)
		card:SetSize(CARD_W, height)
		if ns.RoundBox then ns.RoundBox(card, fill or LC.RAISED, edge or LC.EDGE, corner or 10) end
		return card
	end
	local function Caption(parent, text)
		local label = kit.Label(parent, "GameFontNormalSmall", text)
		label:SetTextColor(0.62, 0.6, 0.52)
		return label
	end
	local function PageOn() return ns.PageSetting("craftVision") and true or false end -- (open out of CineMode too)
	local function Fit() if ns.GRID_KIT and ns.GRID_KIT.FitContentHeight then ns.GRID_KIT.FitContentHeight(content) end end
	local function FilterOf(look, make) -- (db.craftVisionFilter[look]: made when asked to)
		local db = ns.GetDB()
		local all = db.craftVisionFilter
		if not all then if not make then return nil end all = {} db.craftVisionFilter = all end
		local f = all[look]
		if not f and make then f = { items = {} } all[look] = f end
		return f
	end

	-- The picture. fx: where the look's pieces are drawn; slots: their pool.
	local picture = Card(190, nil, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	stack:Add(picture, "label", 2)
	if picture.SetClipsChildren then picture:SetClipsChildren(true) end
	local glow = picture:CreateTexture(nil, "BACKGROUND", nil, 2)
	glow:SetTexture(ns.TEXTURES .. "SoftGlow")
	glow:SetPoint("TOPLEFT", picture, "TOPLEFT", 120, -6)
	glow:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", -120, 6)
	glow:SetVertexColor(0.45, 0.58, 0.66, 0.32)
	-- (No character: no crafting pose of a model's looks right, runs 15 to 22. The look plays by itself in the middle.)
	local fx = CreateFrame("Frame", nil, picture)
	fx:SetAllPoints()
	local pill = fx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pill:SetPoint("TOPLEFT", 16, -14)
	local hero = { fx = fx, slots = {}, hy = 0.5, scale = 1.7 } -- (hy: where the look is centered, down the picture; scale: a look is made for a screen, the picture is a card)

	-- The professions.
	local ICON = Rec.ICON
	local list = {}
	for _, look in ipairs(ORDER) do if Has(look) then list[#list + 1] = look end end
	local listCap = Caption(content, L["Professions"])
	stack:Add(listCap, "label", 8)
	local card = Card(ROW_H + 8)
	stack:Add(card, "label", 2)
	local rows, open, learned = {}, nil, nil
	local Relayout, RefreshDetail
	local function Mined(look) -- (Blacksmithing's row for a miner who is no blacksmith: Mining's name, else nil)
		return look == "blacksmithing" and learned and not learned.blacksmithing and learned.mining or nil
	end
	local function NameOf(look) return Mined(look) or L[NAME_OF[look]] end
	local function IconOf(look) return "Interface\\Icons\\" .. (Mined(look) and "Trade_Mining" or ICON[look]) end

	local function Hover(each) -- (the eye shows while the row is pointed at, or while it plays)
		if each.eye then each.eye:SetAlpha((each.row:IsMouseOver() or each.eye.running) and 1 or 0) end
	end
	for i, look in ipairs(list) do
		local key, name, demo = ShowKey(look), L[NAME_OF[look]], "craft_" .. look
		local row = CreateFrame("Button", nil, card)
		row:SetSize(CARD_W - 8, ROW_H)
		row.lit = row:CreateTexture(nil, "BACKGROUND")
		row.lit:SetAllPoints()
		row.lit:SetColorTexture(1, 0.82, 0, 0.1)
		row.lit:Hide()
		row.over = row:CreateTexture(nil, "BACKGROUND")
		row.over:SetAllPoints()
		row.over:SetColorTexture(1, 1, 1, 0.04)
		row.over:Hide()
		row.open = row:CreateTexture(nil, "BACKGROUND")
		row.open:SetAllPoints()
		row.open:SetColorTexture(1, 0.82, 0, 0.07)
		row.open:Hide()
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(24, 24)
		icon:SetPoint("LEFT", 10, 0)
		icon:SetTexture("Interface\\Icons\\" .. ICON[look])
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", icon, "RIGHT", 12, 0)
		text:SetText(name)
		text.searchSkip = true
		local tag = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		tag:SetPoint("LEFT", text, "RIGHT", 10, 0)
		tag:SetText(L["Not learned"])
		tag.searchSkip = true
		local chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		chev:SetPoint("RIGHT", -14, 0)
		chev:SetText(">")
		chev.searchSkip = true
		local line = row:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", 54, 0)
		line:SetPoint("TOPRIGHT", -10, 0)

		ns.DemoNames[demo] = { name, L["Plays this look in the picture."] }
		ns.ShowMeAdd(demo, { seconds = 6.8, -- (3.5 s of craft and its 3.0 s finish, a sample epic)
			start = function() ns.CraftVisionDemo(look, 3.5, true, hero) pill:SetText(NameOf(look)) end,
			running = function() return ns.CraftVisionState().running end,
			stop = function() ns.CraftVisionStop() pill:SetText("") end })

		local tick = CreateFrame("Button", nil, card) -- (its switch: this profession shows when ticked)
		ns.MakeSwitchLook(tick, 36, 18)
		tick:SetPoint("RIGHT", row, "RIGHT", -36, 0)
		tick:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.RecordKey(content, key)
		tick.settingKey = key
		tick.searchLabel = name
		function tick:Refresh()
			local on = ns.Setting(key) and true or false
			ns.PaintSwitchLook(self, on, not PageOn())
			text:SetFontObject((on and not row.notLearned) and "GameFontHighlight" or "GameFontDisable")
			icon:SetAlpha((on and not row.notLearned) and 1 or 0.45)
		end
		tick:SetScript("OnClick", function(self)
			ns.GetDB()[key] = not ns.Setting(key)
			kit.Refresh()
		end)
		kit.AddControl(tick)
		kit.RecordKey(content, LookKey("craftVisionNudge", look))

		local eye
		if ns.MakeDemoEye and ns.ShowMeAvailable(demo) then
			eye = ns.MakeDemoEye(card, demo, { size = 22 })
			eye:SetPoint("RIGHT", tick, "LEFT", -18, 0)
			eye:SetFrameLevel(row:GetFrameLevel() + 2)
			eye:SetTip(name, L["Click to see it."])
			eye:SetAlpha(0)
		end
		local each = { row = row, eye = eye, tick = tick, line = line, tag = tag, chev = chev, look = look, text = text, icon = icon,
			name = name, demo = demo }
		row:SetScript("OnClick", function() -- (a click opens this profession's options, or closes them)
			open = (open ~= look) and look or nil
			Relayout()
		end)
		row:SetScript("OnEnter", function() row.over:Show() if eye then eye:LookRound() end Hover(each) end)
		row:SetScript("OnLeave", function() row.over:Hide() Hover(each) end)
		if eye then
			eye:HookScript("OnEnter", function() Hover(each) end)
			eye:HookScript("OnLeave", function() Hover(each) end)
		end
		rows[i] = each
	end
	ns.ShowMeListen(function() -- (an eye's demo starting or ending: its row lit, its eye searching)
		for _, each in ipairs(rows) do
			if each.eye then
				each.eye:Update()
				each.row.lit:SetShown(each.eye.running and true or false)
				Hover(each)
			end
		end
	end)
	content:HookScript("OnHide", function()
		for _, each in ipairs(rows) do
			if each.eye and each.eye.running then ns.StopShowMe() break end
		end
	end)

	local none = card:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	none:SetPoint("TOPLEFT", 16, -14)
	none:SetText(L["No profession learned yet"])
	none.searchSkip = true

	-- Under the list: the open profession's own options.
	local detail = CreateFrame("Frame", nil, content)
	detail:SetSize(CARD_W, 1)
	detail:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -2)
	local dHead = Caption(detail, "")
	dHead:SetPoint("TOPLEFT", 28, -8)
	local dIcon = detail:CreateTexture(nil, "ARTWORK")
	dIcon:SetSize(16, 16)
	dIcon:SetPoint("TOPLEFT", 8, -7)
	dIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local function DetailRow(parent, n, label)
		local row = CreateFrame("Frame", nil, parent)
		row:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -(4 + (n - 1) * ROW_H))
		row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -(4 + (n - 1) * ROW_H))
		row:SetHeight(ROW_H)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", 12, 0)
		text:SetText(label or "")
		text.searchSkip = true
		row.line = row:CreateTexture(nil, "ARTWORK") -- (on the row: a hidden row takes its line with it)
		row.line:SetColorTexture(1, 1, 1, 0.07)
		row.line:SetHeight(1)
		row.line:SetPoint("TOPLEFT", 10, 0)
		row.line:SetPoint("TOPRIGHT", -10, 0)
		row.line:SetShown(n > 1)
		return row, text
	end
	local function Switch(row, getOn, setOn, greyed) -- (greyed: a function, true while another setting holds it off)
		local sw = CreateFrame("Button", nil, row)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", -12, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		function sw:Refresh() ns.PaintSwitchLook(self, getOn() and true or false, not PageOn() or (greyed and greyed()) or false) end
		sw:SetScript("OnClick", function() if greyed and greyed() then return end setOn(not getOn()) kit.Refresh() end)
		kit.AddControl(sw)
		return sw
	end
	local function OwnKey(base, default) -- (the open profession's value of a setting: a slider's key, whichever it is)
		return { get = function() return open and ns.Setting(LookKey(base, open)) or default end,
			set = function(v) if open then ns.GetDB()[LookKey(base, open)] = v end end }
	end
	local look = Card(ROW_H + 8, detail)
	look:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -28)
	local function SliderIn(card, n, label, setting, minV, maxV, step, fmt, tip) -- (setting: a key, or { get, set })
		local row = DetailRow(card, n, label)
		local slider = kit.Slider(content, setting, "", minV, maxV, step, fmt, 100)
		slider.valueOnly = true
		slider:SetParent(row)
		slider:SetWidth(250)
		slider:SetPoint("LEFT", row, "LEFT", 150, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		if tip then kit.Tooltip(slider, tip) end
	end
	SliderIn(look, 1, L["Height"], OwnKey("craftVisionNudge", 0), -20, 20, 1, "%d%%",
		L["Moves the effect up (minus) or down, a share of the screen's height."])
	-- Skipped items: single ones, added from the last craft or a pasted link.
	local skipCap = Caption(detail, L["Skipped items"])
	local skipCard = Card(ROW_H + 8, detail)
	local MAXSKIP = 8
	local skipRows = {}
	local function ItemName(id)
		local f = open and FilterOf(open)
		local saved = f and f.items and f.items[id]
		local got = _G.C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
		return got or (type(saved) == "string" and saved) or (L["Item"] .. " " .. id)
	end
	local function ItemIcon2(id) return _G.C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or 134400 end
	for n = 1, MAXSKIP + 1 do
		local row, text = DetailRow(skipCard, n)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(24, 24)
		row.icon:SetPoint("LEFT", 10, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		text:ClearAllPoints()
		text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
		row.x = CreateFrame("Button", nil, row)
		row.x:SetSize(22, 22)
		row.x:SetPoint("RIGHT", -12, 0)
		row.x.text = row.x:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.x.text:SetPoint("CENTER")
		row.x.text:SetText("x")
		row.x:SetScript("OnClick", function()
			local f = open and FilterOf(open)
			if f and row.id then f.items[row.id] = nil end
			RefreshDetail()
		end)
		row.add = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.add:SetSize(80, 22)
		row.add:SetPoint("RIGHT", -12, 0)
		row.add:SetText(L["Skip it"])
		row.add:SetScript("OnClick", function()
			local id = open and ns.CraftVisionLastItem(open)
			if id then FilterOf(open, true).items[id] = ItemName(id) end
			RefreshDetail()
		end)
		skipRows[n] = { row = row, text = text }
	end
	local boxRow = DetailRow(skipCard, 1)
	local box = CreateFrame("EditBox", nil, boxRow, "InputBoxTemplate")
	box:SetSize(CARD_W - 60, 20)
	box:SetPoint("LEFT", 18, 0)
	box:SetAutoFocus(false)
	box:SetFontObject("GameFontHighlightSmall")
	box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	box.hint:SetPoint("LEFT", 2, 0)
	box.hint:SetText(L["Paste an item link here"])
	box.hint.searchSkip = true
	local function HintShow() box.hint:SetShown(box:GetText() == "" and not box:HasFocus()) end
	box:SetScript("OnEditFocusGained", HintShow)
	box:SetScript("OnEditFocusLost", HintShow)
	box:SetScript("OnTextChanged", HintShow)
	box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self)
		local id = tonumber((self:GetText():match("item:(%d+)"))) or tonumber(self:GetText():match("^%s*(%d+)%s*$"))
		if id and open then FilterOf(open, true).items[id] = ItemName(id) end
		self:SetText("")
		self:ClearFocus()
		RefreshDetail()
	end)

	-- General: Strength (one for all the professions) and the frames hidden while a craft shows; + More folds the rest.
	local general = Card(2 * ROW_H + 8)
	local generalCap = Caption(content, L["General"])
	generalCap:SetPoint("TOPLEFT", detail, "BOTTOMLEFT", 0, -18)
	general:SetPoint("TOPLEFT", generalCap, "BOTTOMLEFT", 0, -8)
	SliderIn(general, 1, L["Strength"], "craftVisionStrength", 20, 100, 5, "%d%%")
	kit.RecordKey(content, "craftVisionStrength")
	local hiderOpen, moreOpen, hbox = false, false, nil
	local moreSwitches = {} -- (key -> its switch: the kit test clicks them)
	local moreBtn = CreateFrame("Button", nil, content)
	local moreCard = Card(5 * ROW_H + 8)
	local function LayoutBottom()
		local anchor = general
		if hbox then
			hbox:SetShown(hiderOpen)
			if hiderOpen then
				hbox:ClearAllPoints()
				hbox:SetPoint("TOPLEFT", general, "BOTTOMLEFT", 0, -8)
				anchor = hbox
			end
		end
		moreBtn:ClearAllPoints()
		moreBtn:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
		moreBtn.words:SetText((moreOpen and "- " or "+ ") .. L["More"])
		moreCard:SetShown(moreOpen)
		if moreOpen then
			moreCard:ClearAllPoints()
			moreCard:SetPoint("TOPLEFT", moreBtn, "BOTTOMLEFT", 0, -4)
		end
		Fit()
	end
	do -- (Hidden while crafting: a row that opens the frame hider's list under it, as a profession's row opens its options)
		local row, words = DetailRow(general, 2, L["Hidden while crafting"])
		local value = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		value:SetPoint("RIGHT", row, "RIGHT", -36, 0)
		value:SetWidth(math.min(320, CARD_W - 8 - 36 - 12 - 10 - math.ceil(words:GetStringWidth() or 0))) -- (never over its name)
		value:SetJustifyH("RIGHT")
		value:SetWordWrap(false)
		value.searchSkip = true
		local chev = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		chev:SetPoint("RIGHT", -14, 0)
		chev.searchSkip = true
		local button = CreateFrame("Button", nil, row)
		button:SetAllPoints()
		local over = button:CreateTexture(nil, "HIGHLIGHT")
		over:SetAllPoints()
		over:SetColorTexture(1, 1, 1, 0.04)
		local function Paint()
			local names = {}
			for _, key in ipairs(ns.FrameHider.ListOf("craft")) do names[#names + 1] = ns.FrameHider.LabelOf(key) end
			value:SetText(#names > 0 and table.concat(names, ", ") or L["None"])
			chev:SetText(hiderOpen and "v" or ">")
		end
		button:SetScript("OnClick", function() hiderOpen = not hiderOpen Paint() LayoutBottom() end)
		hbox = ns.FrameHider.BuildList(content, "craft", CARD_W, function() Fit() end)
		hbox:Hide()
		local was = ns.FrameHider.onChange
		ns.FrameHider.onChange = function(o) if was then was(o) end if o == "craft" then Paint() end end
		general:HookScript("OnShow", Paint)
		Paint()
	end
	moreBtn:SetSize(160, 24)
	moreBtn.words = moreBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	moreBtn.words:SetPoint("LEFT", 2, 0)
	moreBtn.words:SetWidth(160)
	moreBtn.words:SetJustifyH("LEFT")
	moreBtn.words.searchSkip = true
	local moreGlow = moreBtn:CreateTexture(nil, "HIGHLIGHT")
	moreGlow:SetAllPoints()
	moreGlow:SetColorTexture(1, 1, 1, 0.05)
	moreBtn:SetScript("OnClick", function() moreOpen = not moreOpen LayoutBottom() end)
	local function MoreSwitch(n, key, label, tip, setOn, greyed)
		local row = DetailRow(moreCard, n, label)
		local sw = Switch(row, function() return ns.Setting(key) end, setOn or function(v) ns.GetDB()[key] = v end, greyed)
		sw.settingKey, sw.searchLabel = key, label
		moreSwitches[key] = sw
		kit.RecordKey(content, key)
		if tip then kit.Tooltip(sw, tip) end
		return sw
	end
	local function BackAgain(key) -- (off while the camera stays in front: it goes back)
		return function(v) ns.GetDB()[key] = v if not v and frontHeld then EndFront() end end
	end
	MoreSwitch(1, "craftVisionCamera", L["Camera"], L["The camera turns round to face you and moves in while you craft."],
		BackAgain("craftVisionCamera"))
	MoreSwitch(2, "craftVisionStay", L["Stay until you move"], L["The camera stays in front after a craft, until you move or jump."],
		BackAgain("craftVisionStay"), function() return not ns.Setting("craftVisionCamera") end)
	MoreSwitch(3, "craftVisionEdge", L["Screen edge"], L["The edges of the screen darken in each profession's color while you craft."])
	MoreSwitch(4, "craftVisionVary", L["Each craft differs"], L["Speed, mirror, color and scatter change a little each time."])
	MoreSwitch(5, "craftVisionShowAll", L["Show every profession"], L["Not only the ones you have learned."],
		function(v) ns.GetDB().craftVisionShowAll = v Relayout() end)
	LayoutBottom()
	stack:Continue(general, "label")

	function RefreshDetail()
		if not open then
			detail:Hide()
			detail:SetHeight(1)
			Fit()
			return
		end
		detail:Show()
		dHead:SetText(NameOf(open))
		dIcon:SetTexture(IconOf(open))
		local y = 28 + look:GetHeight() + 22
		skipCap:ClearAllPoints()
		skipCap:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -(y - 16))
		local f = FilterOf(open)
		local ids = {}
		for id in pairs(f and f.items or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		local n = 0
		for i = 1, math.min(#ids, MAXSKIP) do
			n = n + 1
			local each = skipRows[n]
			each.row.id = ids[i]
			each.row.icon:SetTexture(ItemIcon2(ids[i]))
			each.text:SetText(ItemName(ids[i]))
			each.text:SetTextColor(1, 1, 1)
			each.row.x:Show()
			each.row.add:Hide()
			each.row:Show()
		end
		local last = ns.CraftVisionLastItem(open) -- (the last craft: Skip it, unless it is skipped already)
		n = n + 1
		local each = skipRows[n]
		each.row.id = nil
		each.row.x:Hide()
		if last then
			each.row.icon:SetTexture(ItemIcon2(last))
			each.text:SetText(L["Last crafted"] .. ": " .. ItemName(last))
			each.text:SetTextColor(0.62, 0.6, 0.52)
			each.row.add:SetShown(not (f and f.items and f.items[last]) and #ids < MAXSKIP)
			each.row:Show()
		else
			each.row:Hide()
			n = n - 1
		end
		for k = n + 1, MAXSKIP + 1 do skipRows[k].row:Hide() end
		boxRow:ClearAllPoints()
		boxRow:SetPoint("TOPLEFT", skipCard, "TOPLEFT", 4, -(4 + n * ROW_H))
		boxRow:SetPoint("TOPRIGHT", skipCard, "TOPRIGHT", -4, -(4 + n * ROW_H))
		boxRow.line:SetShown(n > 0)
		skipCard:ClearAllPoints()
		skipCard:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -y)
		skipCard:SetHeight((n + 1) * ROW_H + 8)
		detail:SetHeight(y + skipCard:GetHeight())
		kit.Refresh()
		Fit()
	end

	-- The list: this character's professions first, the rest (when asked for) after, dimmed.
	function Relayout()
		learned = Learned()
		local showAll = ns.Setting("craftVisionShowAll")
		local y, shown = 4, 0
		for pass = 1, 2 do
			for _, each in ipairs(rows) do
				local mine = (not learned or learned[each.look] or Mined(each.look)) and true or false
				if (pass == 1) == mine then
					local name = NameOf(each.look)
					if name ~= each.name then -- (Mining learned or dropped, or Blacksmithing learned)
						each.name = name
						each.text:SetText(name)
						each.icon:SetTexture(IconOf(each.look))
						each.tick.searchLabel = name
						ns.DemoNames[each.demo][1] = name
						if each.eye then each.eye:SetTip(name, L["Click to see it."]) end
					end
					local show = mine or showAll
					each.row.notLearned = not mine
					each.row:SetShown(show)
					each.tick:SetShown(show)
					each.tag:SetShown(show and not mine)
					each.line:SetShown(show and shown > 0)
					if each.eye then each.eye:SetShown(show) end
					if show then
						each.row:ClearAllPoints()
						each.row:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -y)
						y, shown = y + ROW_H, shown + 1
					end
					each.row.open:SetShown(show and open == each.look)
					each.chev:SetText(open == each.look and "v" or ">")
					if not show and open == each.look then open = nil end
				end
			end
		end
		none:SetShown(shown == 0)
		if shown == 0 then y = y + ROW_H end
		card:SetHeight(y + 4)
		kit.Refresh()
		RefreshDetail()
	end

	ns.CraftVisionPageTest = { -- (the kit test's reads and clicks)
		Open = function(which) open = which Relayout() end,
		ShowAll = function(on) ns.GetDB().craftVisionShowAll = on Relayout() end,
		OpenMore = function(on) moreOpen = on LayoutBottom() end,
		OpenHider = function(on) hiderOpen = on LayoutBottom() end,
		Switch = function(key) return moreSwitches[key] end,
		General = function()
			return { more = moreCard:IsShown(), hider = hbox and hbox:IsShown() or false, hiderH = hbox and hbox:GetHeight() or 0,
				moreH = moreCard:GetHeight(), strength = ns.Setting("craftVisionStrength") }
		end,
		Scroll = function(share) -- (down the page: 0 the top, 1 the bottom)
			local scroll = content:GetParent()
			if scroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll((scroll:GetVerticalScrollRange() or 0) * share) end
		end,
		State = function()
			local shown, eyes, order, names = 0, 0, {}, {}
			for _, each in ipairs(rows) do
				if each.row:IsShown() then
					shown = shown + 1
					order[#order + 1] = each.look
					names[#names + 1] = each.text:GetText()
					if each.eye and each.eye:GetAlpha() > 0 then eyes = eyes + 1 end
				end
			end
			return { open = open, shown = shown, eyes = eyes, order = order, names = names, detail = detail:IsShown(), height = detail:GetHeight(),
				more = moreCard and moreCard:IsShown() or false }
		end }
	canvas:SetScript("OnShow", kit.PageShown(function() Relayout() end, content))
	end
	ns.LazyPageBody(canvas, "Craft Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Craft Vision")
end
function ns.CraftVisionState()
	return { running = run ~= nil, look = run and run.look, drawn = run and run.drawn or 0, shown = frame:IsShown(),
		ok = run and run.ok, up = run and run.up, dis = run and run.dis or false, kinds = run and run.items and #run.items or 0, n1 = run and run.item and run.item.n,
		cntShown = frame and frame.craftCnt and frame.craftCnt[1] and frame.craftCnt[1]:IsShown() or false, icon2Shown = frame and frame.craftIcon2 and frame.craftIcon2:IsShown() or false, upShown = frame and frame.craftUp and frame.craftUp:IsShown() or false, ended = run and run.endAt ~= nil or false, pool = #slots, len = run and run.len,
		item = run and run.item, q = run and run.q, str = run and run.str, nud = run and run.nud, seed = run and run.seed, hx = run and run.hx, hy = run and run.hy, front = run and frontAt and FrontShare() or 0, held = frontHeld, iconShown = frame.craftIcon and frame.craftIcon:IsShown() or false,
		frame = frame }
end

end) -- (ns.Module "visions")

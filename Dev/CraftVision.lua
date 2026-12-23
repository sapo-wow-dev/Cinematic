-- Craft Vision (dev copy only, CinematicDev.toc; its page is at the bottom): while you craft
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
-- craftVisionNudge.
-- Art: the game's own additive textures, drawn by file path (nothing copied):
-- Cooldown star4, starburst, ping4, the artifact rune sheet, and pieces of three
-- sheets (PowerSwirlAnimation spirals and soft stars, CastingBar UICastingBarFX
-- ribbons, Azerite AzeriteCenterBGParticles gold dust; the KINDS table). Bubbles
-- and crosses have no art: small rings and red stars stand in.
-- Cost: nothing runs unless a craft does; then one overlay frame and a pool of
-- at most POOL textures, restyled each frame for a few seconds (no tables).
local _, ns = ...
ns.Module("visions", function() -- (with Visions loaded, Modules.lua)

local L = ns.L
local DEFAULTS = ns.DEFAULTS
DEFAULTS.craftVision = false      -- at all (its page's switch; dev only for now)
DEFAULTS.craftVisionStrength = 0.8 -- how bright
DEFAULTS.craftVisionNudge = 0     -- the spot moved down (+) or up (-), a share of the screen's height
DEFAULTS.craftVisionFinish = true -- the ring, burst and flash when a craft is done
DEFAULTS.craftVisionHideCast = false -- your cast bar hidden while a craft shows

local ART = "Interface\\Cooldown\\"
local RUNES = "Interface\\Artifacts\\ArtifactRunes"
-- Each kind: file, then (when it is a piece of a sheet) left, right, top, bottom of the
-- piece as shares of the sheet, then its height over its width.
local SWIRL = "Interface\\Animations\\PowerSwirlAnimation" -- 512 x 512: rings, stars, two spirals
local CASTFX = "Interface\\CastingBar\\UICastingBarFX"     -- 1024 x 512: soft gold ribbons
local KINDS = {
	star = { ART .. "star4" }, burst = { ART .. "starburst" }, ping = { ART .. "ping4" },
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
local ORDER = { "alchemy", "cooking", "blacksmithing", "enchanting", "jewelcrafting", "engineering", "inscription",
	"tailoring", "leatherworking", "firstaid" }
ns.CRAFT_VISION_LOOKS = ORDER
-- The names shown (the profession's), and who has it: Classic Era and Forever have no
-- Inscription or Jewelcrafting, retail has no First Aid (the user, 2026-12-23).
local NAME_OF = { alchemy = "Alchemy", cooking = "Cooking", blacksmithing = "Blacksmithing", enchanting = "Enchanting",
	jewelcrafting = "Jewelcrafting", engineering = "Engineering", inscription = "Inscription", tailoring = "Tailoring",
	leatherworking = "Leatherworking", firstaid = "First Aid" }
local RETAIL_ONLY = { jewelcrafting = true, inscription = true }
local CLASSIC_ONLY = { firstaid = true }
local function Has(look)
	if ns.isRetail then return not CLASSIC_ONLY[look] end
	return not RETAIL_ONLY[look]
end
-- (Each one's tick on the page: on to start with.)
local function ShowKey(look) return "craftVisionShow_" .. look end
for _, look in ipairs(ORDER) do DEFAULTS[ShowKey(look)] = true end

local sin, cos, floor, min, max, pi = math.sin, math.cos, math.floor, math.min, math.max, math.pi
local function Clamp(x) return x < 0 and 0 or x > 1 and 1 or x end
local function Ease(x) return x * x * (3 - 2 * x) end
local function Hash(n) -- (a steady scatter: the same n, the same number)
	local x = sin(n * 127.1 + 311.7) * 43758.5453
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
-- (height over width: a ring seen flat).
local function Stamp(kind, r, g, b, x, y, size, a, rot, squash)
	if a <= 0.01 or size < 1 or used >= POOL then return end
	used = used + 1
	local s = Slot(used)
	-- (The file set only when this slot's last piece was another kind.)
	if s.kind ~= kind then
		s.kind = kind
		if type(kind) == "number" then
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
	s:SetRotation(rot or 0)
	s:SetSize(size, size * (squash or 1) * (type(kind) == "number" and 1 or KINDS[kind][6] or 1))
	s:ClearAllPoints()
	s:SetPoint("CENTER", cv, "TOPLEFT", x, -y)
	s:Show()
end
local function Glow(r, g, b, x, y, radius, a) -- (a soft blob: the star's core, big and faint)
	Stamp("star", r, g, b, x, y, radius * 2.2, a * 0.7, 0)
end

-- ---- the looks: each draws one frame at time t (seconds), s = strength now ----
-- Sizes are in U, the screen's height; x, y from the top left.
local LOOKS = {}

LOOKS.alchemy = { col = { 0.59, 0.94, 0.42 }, draw = function(t, s, U, x, y)
	Glow(0.55, 0.94, 0.42, x, y, U * 0.2, 0.3 * s * (0.8 + 0.2 * sin(t * 5)))
	Stamp("spiral", 0.59, 0.94, 0.42, x, y - U * 0.02, U * 0.2, s * 0.7, t * 1.4) -- (two spirals turning against each other)
	Stamp("spiral", 0.78, 1, 0.67, x, y - U * 0.02, U * 0.12, s * 0.5, -t * 2.1)
	for k = 0, 3 do
		local ph = (t * 0.45 + k / 4) % 1
		Stamp("ping", 0.59, 0.94, 0.42, x, y + U * 0.02, U * (0.08 + ph * 0.5), s * (1 - ph) * 1.2, 0, 0.4)
	end
	for i = 0, 11 do -- (bubbles: small rings rising)
		local life = 2.2
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local bx = x + (Hash(i * 3 + cyc) - 0.5) * U * 0.16 + sin(ph * 9 + i) * U * 0.02
		Stamp("ping", 0.8, 1, 0.75, bx, y - ph * U * 0.34, U * (0.014 + 0.026 * Hash(i + 9)), s * sin(ph * pi), 0)
	end
end, finish = { 0.59, 0.94, 0.42 } }

LOOKS.cooking = { col = { 1, 0.67, 0.31 }, draw = function(t, s, U, x, y)
	Glow(1, 0.59, 0.24, x, y + U * 0.02, U * 0.26, 0.7 * s * (0.85 + 0.15 * sin(t * 9)))
	for i = 0, 9 do -- (steam: gold ribbons (the first five) and soft pale blobs drifting up)
		local life = 3
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local sx = x + (Hash(i * 5 + cyc) - 0.5) * U * 0.1 + sin(ph * 5 + i) * U * 0.04 * ph
		if i < 5 then
			Stamp("wisp", 0.92, 0.92, 0.88, sx, y - ph * U * 0.38, U * (0.1 + 0.1 * ph), s * 0.35 * sin(ph * pi), sin(ph * 4 + i) * 0.1)
		else
			Glow(0.92, 0.92, 0.9, sx, y - ph * U * 0.38, U * (0.05 + 0.08 * ph), s * 0.45 * sin(ph * pi))
		end
	end
	for i = 0, 11 do -- (embers)
		local life = 1.5
		local ph = (t / life + Hash(i + 40)) % 1
		local cyc = floor(t / life + Hash(i + 40))
		Stamp("star", 1, 0.67, 0.27, x + (Hash(i + cyc * 7) - 0.5) * U * 0.12 + sin(ph * 6 + i) * 6, y - ph * U * 0.22,
			U * 0.06 * (1 - ph * 0.5), s * (1 - ph) * (0.7 + 0.3 * sin(t * 20 + i)), 0)
	end
end, finish = { 1, 0.67, 0.31 } }

LOOKS.blacksmithing = { col = { 1, 0.55, 0.24 }, draw = function(t, s, U, x, y)
	local beat = 0.85
	local n = floor(t / beat)
	Glow(1, 0.35, 0.16, x, y, U * 0.2, 0.25 * s)
	for b = max(0, n - 1), n do
		local age = t - b * beat
		if age >= 0 and age <= 0.9 then
			if age < 0.5 then
				local q = 1 - age / 0.5
				Stamp("dust", 1, 0.84, 0.59, x, y - U * 0.04, U * 0.32, min(1, q * s * 1.6), 0) -- (gold specks thrown up)
				Stamp("burst", 1, 0.78, 0.47, x, y, U * (0.12 + age * 0.7), q * s, Hash(b) * 6)
				Stamp("star", 1, 0.94, 0.82, x, y, U * 0.22 * q, q * s, 0)
			end
			for i = 0, 11 do -- (sparks flying up and falling)
				local ang = -pi / 2 + (Hash(i + b * 31) - 0.5) * 2.6
				local sp = U * (0.25 + 0.4 * Hash(i + b * 7))
				Stamp("star", 1, 0.6 + Hash(i) * 0.3, 0.3, x + cos(ang) * sp * age, y + sin(ang) * sp * age + U * 0.7 * age * age,
					U * 0.026, s * (1 - age / 0.9), 0)
			end
		end
	end
end, finish = { 1, 0.55, 0.24 } }

LOOKS.enchanting = { col = { 0.75, 0.55, 1 }, draw = function(t, s, U, x, y)
	local fy = y + U * 0.1 -- (the feet: about 0.66 of the screen down, with the camera behind you)
	local rx = U * 0.2 * (0.6 + 0.4 * s)
	Stamp("ping", 0.75, 0.55, 1, x, fy, rx * 2.1, s * 0.9, 0, 0.32)
	Stamp("ping", 0.75, 0.55, 1, x, fy, rx * 1.55, s * 0.6, 0, 0.32)
	for i = 0, 9 do -- (the circle's glyphs, turning)
		local a = i / 10 * pi * 2 + t * 0.6
		Stamp(i + 1, 0.8, 0.6, 1, x + cos(a) * rx * 0.9, fy + sin(a) * rx * 0.32 * 0.9, U * 0.1,
			s * (0.8 + 0.2 * sin(t * 3 + i)), 0)
	end
	Glow(0.67, 0.43, 1, x, y, U * 0.15, 0.3 * s)
	Stamp("spiral", 0.75, 0.55, 1, x, y - U * 0.03, U * 0.2, s * 0.8, t * 1.1) -- (spirals over the hands)
	Stamp("spiral", 0.9, 0.78, 1, x, y - U * 0.03, U * 0.11, s * 0.6, -t * 1.9)
	Stamp("soft", 0.9, 0.78, 1, x, y - U * 0.03, U * 0.08 * (0.8 + 0.2 * sin(t * 4)), s * 0.8, 0)
	for i = 0, 9 do -- (motes rising from the circle)
		local life = 2.6
		local ph = (t / life + Hash(i)) % 1
		local a = t * 2 + i
		local rr = rx * (1 - ph) * 0.9
		Stamp("star", 0.82, 0.67, 1, x + cos(a) * rr, fy - ph * (fy - y + U * 0.1) + sin(a) * rr * 0.3, U * 0.03,
			s * sin(ph * pi), 0)
	end
end, finish = { 0.75, 0.55, 1 } }

LOOKS.jewelcrafting = { col = { 1, 1, 1 }, draw = function(t, s, U, x, y)
	Glow(1, 1, 1, x, y, U * 0.14, 0.16 * s)
	local gems = { { 1, 0.35, 0.47 }, { 0.35, 0.78, 1 }, { 0.47, 1, 0.63 }, { 1, 0.9, 0.43 } }
	for i = 0, 11 do -- (facet glints twinkling in gem colours)
		local life = 1.1
		local ph = (t / life + Hash(i)) % 1
		local cyc = floor(t / life + Hash(i))
		local c = gems[(i + cyc) % 4 + 1]
		local gx, gy = x + (Hash(i * 3 + cyc) - 0.5) * U * 0.34, y + (Hash(i * 5 + cyc) - 0.5) * U * 0.24 - U * 0.04
		local sz = U * 0.09 * sin(ph * pi) * (0.6 + 0.8 * Hash(i + 2))
		Stamp("soft", c[1], c[2], c[3], gx, gy, sz * 1.3, s, 0) -- (a round glow, a small white star in it)
		Stamp("star", 1, 1, 1, gx, gy, sz * 0.45, s * 0.8, ph * 1.5)
	end
end, finish = { 1, 0.94, 0.78 } }

LOOKS.engineering = { col = { 0.51, 0.82, 1 }, draw = function(t, s, U, x, y)
	y = y - U * 0.03
	local R = U * 0.13 * (0.75 + 0.25 * s)
	Glow(0.43, 0.75, 1, x, y, U * 0.16, 0.14 * s)
	Stamp("ping", 0.51, 0.82, 1, x, y, R * 2.6, s * 0.9, 0, 0.62)
	Stamp("ping", 0.51, 0.82, 1, x, y, R * 1.8, s * 0.7, 0, 0.62)
	Stamp("spiral", 0.59, 0.84, 1, x, y - U * 0.01, R * 1.3, s * 0.9, t * 0.9) -- (a spiral turning in the dial; not squashed: a turning squashed piece smears)
	for i = 0, 15 do -- (dial ticks: small stars round the ring, turning)
		local a = i / 16 * pi * 2 + t * 0.35
		Stamp("star", 0.75, 0.92, 1, x + cos(a) * R * 1.3, y + sin(a) * R * 1.3 * 0.62, U * (i % 4 == 0 and 0.03 or 0.018), s * 0.8, 0)
	end
	local b = floor(t * 9) -- (weld flashes, now and then)
	if Hash(b) > 0.55 then
		local f = 1 - (t * 9) % 1
		local fx, fy = x + (Hash(b + 3) - 0.5) * R * 0.9, y + (Hash(b + 4) - 0.5) * R * 0.4
		Stamp("star", 0.92, 0.97, 1, fx, fy, U * 0.16 * f + 4, f * s, Hash(b) * 3)
		Stamp("burst", 0.78, 0.92, 1, fx, fy, U * 0.1 * (1.4 - f), f * s * 0.7, 0)
	end
end, finish = { 0.51, 0.82, 1 } }

LOOKS.inscription = { col = { 1, 0.84, 0.47 }, draw = function(t, s, U, x, y)
	y = y - U * 0.1
	Glow(1, 0.82, 0.43, x, y + U * 0.08, U * 0.16, 0.18 * s)
	for i = 0, 7 do -- (glyphs lighting one after another in an arc)
		local age = t - i * 0.35 -- (one every 0.35 s: the arc is whole in 2.5 s)
		if age >= 0 then
			local a = -pi * 0.95 + i / 7 * pi * 0.9
			-- (an arc closer in than the mock's: round the hands, not above the head)
			local px, py = x + cos(a) * U * 0.2, y + sin(a) * U * 0.1 + U * 0.08
			local pop = Clamp(age / 0.5)
			local flick = 0.75 + 0.25 * sin(t * 5 + i)
			py = py - pop * U * 0.02
			Stamp(i + 2, 1, 0.84, 0.47, px, py, U * 0.12 * (0.6 + 0.4 * Ease(pop)), s * flick * Ease(pop), 0)
			Stamp("star", 1, 0.94, 0.67, px, py, U * 0.07 * (1 - pop) + 1, s * (1 - pop), 0)
		end
	end
end, finish = { 1, 0.84, 0.47 } }

LOOKS.tailoring = { col = { 1, 0.78, 0.59 }, draw = function(t, s, U, x, y, len)
	for k = 0, 3 do -- (cloth: soft ribbons drifting up, pink and teal)
		local ph = (t * 0.16 + k / 4) % 1
		local c = k % 2 == 1 and { 1, 0.67, 0.78 } or { 0.67, 0.88, 0.84 }
		Stamp("wisp", c[1], c[2], c[3], x + sin(t * 0.8 + k * 2) * U * 0.02, y - U * 0.02 - ph * U * 0.26, U * 0.3,
			s * 0.5 * sin(ph * pi), sin(t * 1.1 + k) * 0.05)
	end
	local n = 36
	local prog = Clamp(t / max(1, len * 0.85))
	local seg = floor(n * prog)
	local function Pt(i)
		local u = i / n
		return x - U * 0.15 + u * U * 0.3, y - U * 0.07 + sin(u * pi * 3) * U * 0.025
	end
	for i = 0, seg - 1, 2 do -- (the stitch line, sewn so far: small stars in a row)
		local ax, ay = Pt(i)
		Stamp("star", 1, 0.88, 0.59, ax, ay, U * 0.028, s, 0)
	end
	local nx, ny = Pt(min(seg + (t * 6) % 1, n))
	local lift = sin((t * 6) % 1 * pi) * U * 0.03
	Stamp("star", 1, 0.96, 0.78, nx, ny - lift, U * 0.09, s, t * 2) -- (the needle's glint)
end, finish = { 1, 0.78, 0.59 } }

LOOKS.leatherworking = { col = { 0.82, 0.59, 0.35 }, draw = function(t, s, U, x, y, len)
	local beat = 0.7
	local n = floor(t / beat)
	Glow(0.78, 0.5, 0.24, x, y, U * 0.17, 0.2 * s)
	local holes = min(14, floor(Clamp(t / max(1, len)) * 13) + 2)
	for i = 0, holes - 1 do -- (the awl's holes of a saddle stitch, one more as the craft goes on)
		local u = i / 13
		Stamp("star", 1, 0.84, 0.59, x - U * 0.13 + u * U * 0.26, y - U * 0.06 + sin(u * 3) * U * 0.012, U * 0.04,
			s * (0.8 + 0.2 * sin(t * 4 + i)), 0)
	end
	for b = max(0, n - 1), n do -- (a punch every beat: a flash, a ring on the ground and brown dust)
		local age = t - b * beat
		if age >= 0 and age <= 0.7 then
			local q = age / 0.7
			Stamp("ping", 0.86, 0.59, 0.31, x, y + U * 0.1, U * (0.08 + q * 0.3), min(1, (1 - q) * s * 1.8), 0, 0.35)
			Stamp("dust", 1, 0.84, 0.59, x, y + U * 0.02 - q * U * 0.08, U * 0.4, min(1, s * 1.6 * (1 - q)), 0) -- (gold dust)
			for i = 0, 4 do
				Glow(0.84, 0.63, 0.39, x + (i - 2) * U * 0.04 * (1 + q * 2), y + U * 0.1 - q * U * 0.06, U * (0.025 + 0.04 * q),
					s * 0.5 * (1 - q))
			end
			if age < 0.15 then
				local f = 1 - age / 0.15
				Stamp("burst", 1, 0.86, 0.63, x, y - U * 0.02, U * 0.1 * f + 4, s * f * 0.9, 0)
			end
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

-- ---- the loop ----
local function HideAll(from, pool)
	pool = pool or cs
	for i = from, #pool do pool[i]:Hide() end
end

-- Your cast bar hidden while a real craft shows (craftVisionHideCast): set each frame
-- by Update (the game puts it back to full as a cast starts), put back by Stop.
local CAST_BARS = { "PlayerCastingBarFrame", "CastingBarFrame", "GamepadPlayerCastingBarFrame" }
local barsHidden = false
local function HideCastBars()
	barsHidden = true
	for i = 1, #CAST_BARS do
		local bar = _G[CAST_BARS[i]]
		if bar and bar.SetAlpha and bar:GetAlpha() ~= 0 then bar:SetAlpha(0) end
	end
end
local function ShowCastBars()
	barsHidden = false
	for i = 1, #CAST_BARS do
		local bar = _G[CAST_BARS[i]]
		if bar and bar.SetAlpha and bar:GetAlpha() == 0 then
			bar:SetAlpha(1)
			-- (Idle, hidden, as the game's own fade would have: at alpha 0 it skips its finish fade and would show full.)
			if not (bar.casting or bar.channeling or bar.reverseChanneling or bar.isInEditMode) then bar:Hide() end
			if ns.ReapplyCastBar then ns.ReapplyCastBar(bar) end -- (unless CineMode has it faded: Cast bar row)
		end
	end
end

local function Stop()
	local hero = run and run.hero
	if barsHidden then ShowCastBars() end
	run = nil
	if frame then frame:Hide() end
	HideAll(1, slots)
	if hero then HideAll(1, hero.slots) end
	used = 0
end

local function Update()
	if not run then return end
	local now = GetTime()
	local t = now - run.start
	if t < 0 then return end
	local endT = run.endAt and (run.endAt - run.start) or nil
	local after = endT and (t - endT) or 0
	if endT and after > (run.ok and FADE_OK or FADE_BAD) + 0.2 then Stop() return end
	if not run.endAt and t > run.len + SAFETY then run.endAt, run.ok = now, false end -- (no end event came)
	local strength = db and db.craftVisionStrength or DEFAULTS.craftVisionStrength
	local ramp = Clamp(t / RAMP)
	local fade = after > 0 and Clamp(1 - after / (run.ok and FADE_OK or FADE_BAD)) or 1
	local s = ramp * fade * strength
	used = 0
	local hero = run.hero
	if run.spell and db and db.craftVisionHideCast then HideCastBars() end
	if hero then
		cv, cs = hero.fx, hero.slots
		W, H = cv:GetSize()
	else
		cv, cs = frame, slots
	end
	local U, x, y = H * (hero and hero.scale or 1), W * HX, H * ((hero and hero.hy or HY) + ((db and db.craftVisionNudge) or 0))
	local look = LOOKS[run.look]
	look.draw(endT and min(t, endT + 0.001) or t, s, U, x, y, run.len)
	if after > 0 and run.ok and not (db and db.craftVisionFinish == false) then -- (the ping: a ring, a burst and a flash, once)
		local q = Clamp(after / 1.1)
		local c = look.finish
		Stamp("ping", c[1], c[2], c[3], x, y, U * (0.1 + q * 0.9), (1 - q) * strength, 0, 0.5)
		Stamp("burst", c[1], c[2], c[3], x, y, U * (0.15 + q * 0.3), (1 - q) * 0.8 * strength, q)
		Glow(c[1], c[2], c[3], x, y, U * 0.25, (1 - q) * 0.3 * strength)
	end
	HideAll(used + 1)
	run.drawn = used
end

local function Begin(lookName, len, hero)
	if not frame then return end
	if run then Stop() end
	W, H = ns.CoverSize()
	run = { look = lookName, start = GetTime(), len = len or DEFAULT_LEN, hero = hero }
	frame:Show()
	if loop then loop() end
end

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

local function OnEvent(_, event, a, _, c)
	if event == "PLAYER_LOGIN" then
		db = ns.GetDB()
		return
	end
	if event == "TRADE_SKILL_CRAFT_BEGIN" then
		if not ns.Setting("craftVision") or not Plain(a) or type(a) ~= "number" then return end
		local look = LookOfSpell(a)
			if not Has(look) or not ns.Setting(ShowKey(look)) then return end -- (this profession's tick is off)
		Begin(look, DEFAULT_LEN)
		if run then run.spell = a end
		return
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
		if not run.endAt then run.endAt, run.ok = GetTime(), true end
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_STOP"
		or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if not run.endAt then run.endAt, run.ok = GetTime(), false end -- (STOP follows SUCCEEDED: only a cancel gets here first)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("TRADE_SKILL_CRAFT_BEGIN")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
	events:RegisterUnitEvent(e, "player")
end
events:SetScript("OnEvent", ns.Profiled("Craft Vision events", OnEvent))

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
loop = ns.FeatureLoop(frame, ns.Profiled("Craft Vision", Update), function() return run ~= nil end, nil, Stop)

-- ---- the demo and the test's reads ----
-- Plays a look now (ok: a good ending, else a cancel at 60%).
function ns.CraftVisionDemo(lookName, len, ok, hero)
	if not LOOKS[lookName] then return false end
	len = len or DEFAULT_LEN
	Begin(lookName, len, hero)
	run.spell = nil
	run.demoEnd = true
	-- (The end comes from a timer, as a cast's would from its event.)
	C_Timer.After(ok == false and len * 0.6 or len, function()
		if run and not run.endAt then run.endAt, run.ok = GetTime(), ok ~= false end
	end)
	return true
end
function ns.CraftVisionStop() Stop() end
ns.CraftVisionHas = Has
ns.CraftVisionShowKey = ShowKey

-- ---- its page (in the Visions hub, World; Options.lua calls it with the page helpers it shares) ----
function ns.CreateCraftVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Craft Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local switch = kit.PageSwitch(content, "craftVision", L["Enable Page"],
		L["On: everything below works as ticked. Off: none of it does, and each keeps its tick for " ..
		"when you turn this back on."], title, function() end)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	-- The page as its mock draws it (Tools/craft-vision-menu-mock.html): your character from
	-- behind with the look playing over it, then two rounded cards: the professions (icon,
	-- name, the welcome window's eye, a switch) and the look (strength, height, finish ring).
	local CARD_W, ROW_H = 560, 36
	local LC = ns.LOOK_C or { RAISED = { 0.11, 0.11, 0.12 }, EDGE = { 0.24, 0.24, 0.26, 0.8 } }
	local function Card(height, fill, edge, corner)
		local card = CreateFrame("Frame", nil, content)
		card:SetSize(CARD_W, height)
		if ns.RoundBox then ns.RoundBox(card, fill or LC.RAISED, edge or LC.EDGE, corner or 10) end
		return card
	end
	local function Caption(text)
		local label = kit.Label(content, "GameFontNormalSmall", text)
		label:SetTextColor(0.62, 0.6, 0.52)
		stack:Add(label, "label", 8)
		return label
	end
	local function Hairline(card, y, left)
		local line = card:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", card, "TOPLEFT", left or 14, -y)
		line:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -y)
	end

	-- The picture. fx: where the look's pieces are drawn; slots: their pool.
	local picture = Card(190, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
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
	local ICON = { alchemy = "Trade_Alchemy", cooking = "INV_Misc_Food_15", blacksmithing = "Trade_BlackSmithing",
		enchanting = "Trade_Engraving", jewelcrafting = "INV_Misc_Gem_01", engineering = "Trade_Engineering",
		inscription = "INV_Inscription_Tradeskill01", tailoring = "Trade_Tailoring", leatherworking = "Trade_LeatherWorking",
		firstaid = "INV_Misc_Bandage_01" }
	local list = {}
	for _, look in ipairs(ORDER) do if Has(look) then list[#list + 1] = look end end
	Caption(L["Professions"])
	local COLS, COL_W = 2, (CARD_W - 8) / 2 -- (two columns, filled across: the next one is to the right)
	local card = Card(math.ceil(#list / COLS) * ROW_H + 8)
	stack:Add(card, "label", 2)
	local divider = card:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(1, 1, 1, 0.07)
	divider:SetWidth(1)
	divider:SetPoint("TOP", card, "TOP", 0, -10)
	divider:SetPoint("BOTTOM", card, "BOTTOM", 0, 10)
	local rows = {}
	local function PageOn() return ns.Setting("craftVision") and true or false end
	for i, look in ipairs(list) do
		local key, name, demo = ShowKey(look), L[NAME_OF[look]], "craft_" .. look
		local col, line = (i - 1) % COLS, math.floor((i - 1) / COLS)
		local top = 4 + line * ROW_H
		local row = CreateFrame("Button", nil, content) -- (anywhere on the row plays it, as the welcome window's rows do)
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 4 + col * COL_W, -top)
		row:SetSize(COL_W, ROW_H)
		row.lit = row:CreateTexture(nil, "BACKGROUND")
		row.lit:SetAllPoints()
		row.lit:SetColorTexture(1, 0.82, 0, 0.1)
		row.lit:Hide()
		row.over = row:CreateTexture(nil, "BACKGROUND")
		row.over:SetAllPoints()
		row.over:SetColorTexture(1, 1, 1, 0.04)
		row.over:Hide()
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(24, 24)
		icon:SetPoint("LEFT", 10, 0)
		icon:SetTexture("Interface\\Icons\\" .. ICON[look])
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", icon, "RIGHT", 12, 0)
		text:SetText(name)
		text.searchSkip = true
		if line > 0 and col == 0 then Hairline(card, top, 14) end

		ns.DemoNames[demo] = { name, L["Plays this look on your screen, as a craft would."] }
		ns.ShowMeAdd(demo, { seconds = 5.2,
			start = function() ns.CraftVisionDemo(look, 3.5, true, hero) pill:SetText(name) end,
			running = function() return ns.CraftVisionState().running end,
			stop = function() ns.CraftVisionStop() pill:SetText("") end })

		local tick = CreateFrame("Button", nil, content) -- (its switch: this profession shows when ticked)
		ns.MakeSwitchLook(tick, 36, 18)
		tick:SetPoint("RIGHT", row, "RIGHT", -12, 0)
		tick:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.RecordKey(content, key)
		tick.settingKey = key
		tick.searchLabel = name
		function tick:Refresh()
			local on, page = ns.Setting(key) and true or false, PageOn()
			ns.PaintSwitchLook(self, on, not page)
			text:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
			icon:SetAlpha(on and 1 or 0.45)
		end
		tick:SetScript("OnClick", function(self)
			ns.GetDB()[key] = not ns.Setting(key)
			kit.Refresh()
		end)
		kit.AddControl(tick)

		local eye
		if ns.MakeDemoEye and ns.ShowMeAvailable(demo) then
			eye = ns.MakeDemoEye(content, demo, { size = 22 })
			eye:SetPoint("RIGHT", tick, "LEFT", -18, 0)
			eye:SetFrameLevel(row:GetFrameLevel() + 2)
			eye.RowEnter = function()
				eye:LookRound()
				eye:Update()
				GameTooltip:SetOwner(eye, "ANCHOR_RIGHT")
				GameTooltip:SetText(name, 1, 0.82, 0)
				GameTooltip:AddLine(eye.blocked or (eye.running and L["Click to stop it."] or L["Click to see it."]), 1, 1, 1, true)
				GameTooltip:Show()
			end
			eye.RowLeave = function() GameTooltip:Hide() end
			row:SetScript("OnClick", function() eye:GetScript("OnClick")(eye) end)
		end
		row:SetScript("OnEnter", function() row.over:Show() if eye then eye:LookRound() end end)
		row:SetScript("OnLeave", function() row.over:Hide() end)
		rows[i] = { row = row, eye = eye }
	end
	ns.ShowMeListen(function() -- (an eye's demo starting or ending: its row lit, its eye searching)
		for _, each in ipairs(rows) do
			if each.eye then
				each.eye:Update()
				each.row.lit:SetShown(each.eye.running and true or false)
			end
		end
	end)
	content:HookScript("OnHide", function()
		for _, each in ipairs(rows) do
			if each.eye and each.eye.running then ns.StopShowMe() break end
		end
	end)

	-- The look.
	Caption(L["Look"])
	local look = Card(4 * ROW_H + 8)
	stack:Add(look, "label", 2)
	local function Row(n, label)
		local row = CreateFrame("Frame", nil, content)
		row:SetPoint("TOPLEFT", look, "TOPLEFT", 4, -(4 + (n - 1) * ROW_H))
		row:SetPoint("TOPRIGHT", look, "TOPRIGHT", -4, -(4 + (n - 1) * ROW_H))
		row:SetHeight(ROW_H)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", 12, 0)
		text:SetText(label)
		text.searchSkip = true
		if n > 1 then Hairline(look, 4 + (n - 1) * ROW_H, 14) end
		return row
	end
	local function SliderRow(n, label, key, minV, maxV, step, fmt, tip)
		local row = Row(n, label)
		local slider = kit.Slider(content, key, "", minV, maxV, step, fmt, 100)
		slider.valueOnly = true
		slider:SetWidth(250)
		slider:SetPoint("LEFT", row, "LEFT", 150, 0)
		slider.title:ClearAllPoints()
		slider.title:SetPoint("LEFT", slider, "RIGHT", 12, 0)
		slider:SetFrameLevel(row:GetFrameLevel() + 2)
		if tip then kit.Tooltip(slider, tip) end
	end
	SliderRow(1, L["Strength"], "craftVisionStrength", 20, 100, 5, "%d%%")
	SliderRow(2, L["Height"], "craftVisionNudge", -20, 20, 1, "%d%%",
		L["Moves the effect up (minus) or down, a share of the screen's height."])
	local function SwitchRow(n, label, key, tip)
		local row = Row(n, label)
		local sw = CreateFrame("Button", nil, content)
		ns.MakeSwitchLook(sw, 36, 18)
		sw:SetPoint("RIGHT", row, "RIGHT", -12, 0)
		sw:SetFrameLevel(row:GetFrameLevel() + 2)
		kit.RecordKey(content, key)
		sw.settingKey = key
		sw.searchLabel = label
		function sw:Refresh() ns.PaintSwitchLook(self, ns.Setting(key) and true or false, not PageOn()) end
		sw:SetScript("OnClick", function()
			ns.GetDB()[key] = not ns.Setting(key)
			kit.Refresh()
		end)
		kit.Tooltip(sw, tip)
		kit.AddControl(sw)
	end
	SwitchRow(3, L["Finish ring"], "craftVisionFinish", L["A ring spreads out when the craft is done."])
	SwitchRow(4, L["Hide cast bar"], "craftVisionHideCast", L["Your cast bar is hidden while you craft."])
	stack:Continue(look, "label")
	canvas:SetScript("OnShow", kit.PageShown(kit.Refresh, content))
	end
	ns.LazyPageBody(canvas, "Craft Vision", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Craft Vision")
end
function ns.CraftVisionState()
	return { running = run ~= nil, look = run and run.look, drawn = run and run.drawn or 0, shown = frame:IsShown(),
		ok = run and run.ok, ended = run and run.endAt ~= nil or false, pool = #slots, len = run and run.len,
		frame = frame }
end

end) -- (ns.Module "visions")

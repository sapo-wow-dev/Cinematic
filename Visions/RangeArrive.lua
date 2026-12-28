-- Cinematic: how Range Vision's looks move and arrive (Tools/range-vision-menu-plan.md, the mock
-- Tools/range-vision-improve-mock.src.html): the light running through them while you're out of range, the moment you come
-- into range (a launch, a snap, a ring out), Always's in-range pose in its In range color, and the pieces of the looks made
-- 2026-12-25 (the cone, the claws, the beam). Drawn from Visions/RangeLooks.lua's own draw functions, on its rigs: the
-- screen's and the previews' alike.
-- Cost: out of range, the game's own animation groups, none of our code a frame. An arrival runs in the looks' frame loop,
-- which is up then anyway, under a second a crossing: numbers and a few writes, no garbage. At rest nothing.
local ADDON_NAME, ns = ...
ns.Module("visions", function()
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\RangeArt_"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLOW = ART .. "lineglow"
local PI = math.pi
local min, max, sin, cos, exp = math.min, math.max, math.sin, math.cos, math.exp

local A = {}
ns.RangeArrive = A
local kit -- (RangeLooks' own readers and drawers: S, Num, LookColor, K, TargetOf, Pair, Art, Run, GameArt, Choice)
function A.Use(readers) kit = readers end

-- Numbers ----------------------------------------------------------------------------------------------------------------
local function Clamp(v) return v < 0 and 0 or v > 1 and 1 or v end
local function Mix(a, b, k) return a + (b - a) * k end
local function Out3(k) k = 1 - Clamp(k) return 1 - k * k * k end
local function In2(k) k = Clamp(k) return k * k end
local function Soft(k) k = Clamp(k) return k * k * (3 - 2 * k) end
-- (A small overshoot, then it settles.)
local function Spring(k) return k >= 1 and 1 or k <= 0 and 0 or 1 - exp(-6 * k) * cos(9 * k) end
local function Bump(k) return (k <= 0 or k >= 1) and 0 or sin(PI * k) end
A.Clamp, A.Mix, A.Out3, A.In2, A.Soft, A.Spring, A.Bump = Clamp, Mix, Out3, In2, Soft, Spring, Bump

-- The state ----------------------------------------------------------------------------------------------------------------
-- Each look's arrival: how long it runs, and the switch that turns it off (its own old one where it had one).
local LEN = { Trail = 0.65, Reticle = 1.5, RippleYou = 1.05, March = 0.55, Halo = 1, Brackets = 1, Arrows = 0.95, Beacon = 0.75,
	FrameFade = 0.6, FrameRing = 0.85, Vignette = 0.65, Letterbox = 0.65, Cone = 1 }
local SWITCH = { Halo = "Flash", Brackets = "Shut", Arrows = "Shut", Beacon = "Land", FrameRing = "Glint" }
A.SWITCH = SWITCH
-- The looks Always keeps up in range, in their in-range pose (the rest arrive, then go).
local STAYS = { Reticle = true, Halo = true, Brackets = true, Arrows = true, Beacon = true, FrameRing = true, Cone = true }
A.STAYS = STAYS
-- (arr: seconds since a look arrived; from: how far out it was then; hold: how much it's held up in range, 0 to 1; m: how much
-- of the in-range pose is drawn, over the out-of-range one; tone: how much of the In range color.)
function A.State(st)
	st.arr, st.from, st.hold, st.m, st.tone = {}, {}, {}, {}, {}
	return st
end
function A.Clear(st)
	wipe(st.arr) wipe(st.from) wipe(st.hold) wipe(st.m) wipe(st.tone)
end
local function Switched(id) return kit.S(id, SWITCH[id] or "Arrive") ~= false end
-- A look comes into range. Gives whether its arrival plays (not if it wasn't up: nothing there to arrive; one still running
-- runs on, as the range flips at its edge).
function A.Start(st, id)
	local k = kit.K(st, id)
	if not LEN[id] or not Switched(id) then return false end
	if st.arr[id] then return true end
	if k < 0.05 or kit.TargetOf(st, id) > 0 then return false end -- (a row up only in range comes up as it always did)
	st.arr[id], st.from[id], st.m[id] = 0, k, 1
	return true
end
local function Toward(now, want, step)
	if now < want then return min(want, now + step) end
	return max(want, now - step)
end
-- One look on by dt. holds: Always, in range. Gives whether it still moves.
local function StepOne(st, id, dt, holds)
	local s, moving = st.arr[id], false
	local out = kit.TargetOf(st, id) > 0
	if s then
		s = s + dt
		moving = true
		if s >= LEN[id] then s = nil end
		st.arr[id] = s
	end
	local hold = st.hold[id] or 0
	local want = holds and STAYS[id] and 1 or 0
	if hold ~= want then
		hold = Toward(hold, want, dt / max(0.05, kit.Num(id, "Fade")))
		st.hold[id], moving = hold, true
	end
	local m = st.m[id] or 0
	want = not out and (s or hold > 0) and 1 or 0
	if m ~= want then
		-- (Gone altogether: at once. Out again mid-way: turned back where it is, no jump.)
		m = not out and want == 0 and 0 or Toward(m, want, dt / 0.15)
		st.m[id], moving = m, true
	end
	local tone = st.tone[id] or 0
	want = m > 0 and not out and ((s and s > 0.08) or hold > 0) and 1 or 0
	if tone ~= want then
		tone = m == 0 and 0 or Toward(tone, want, dt / 0.12)
		st.tone[id], moving = tone, true
	end
	return moving
end
function A.Step(st, dt, ids, HoldsNow)
	local moving = false
	if ids then
		for i = 1, #ids do
			local id = ids[i]
			if LEN[id] and StepOne(st, id, dt, HoldsNow(st, id)) then moving = true end
		end
	else
		for id in pairs(LEN) do
			if StepOne(st, id, dt, HoldsNow(st, id)) then moving = true end
		end
	end
	return moving
end

-- The In range color: the look's own, else the page's.
local function InColor(id)
	if kit.S(id, "InOwn") then return kit.Num(id, "InR", 0, 1), kit.Num(id, "InG", 0, 1), kit.Num(id, "InB", 0, 1) end
	if ns.RangeHintMarkColor then return ns.RangeHintMarkColor(nil, true) end
	return 0.36, 0.72, 1
end
A.InColor = InColor
-- A look's color now, between its own (r, g, b) and its In range one.
local function Tone(st, id, r, g, b)
	local c = st.tone[id] or 0
	if c <= 0 then return r, g, b end
	local ir, ig, ib = InColor(id)
	return Mix(r, ir, c), Mix(g, ig, c), Mix(b, ib, c)
end
A.Tone = Tone
-- The game's own gold art, colored for in range: gray first, then tinted, from about its gold.
local function ToneArt(t, st, id, tint, r, g, b)
	local c = st.tone[id] or 0
	local gray = c > 0 or t.artGray == true -- (artGray: green or plain art, drawn gray to be colored)
	if t.toneGray ~= gray and t.SetDesaturated then
		t.toneGray = gray
		t:SetDesaturated(gray)
	end
	if not gray then
		t:SetVertexColor(r, g, b)
		return
	end
	if not tint then r, g, b = 1, 0.82, 0.2 end
	t:SetVertexColor(Tone(st, id, r, g, b))
end
A.ToneArt = ToneArt

-- Pieces ------------------------------------------------------------------------------------------------------------------
-- (Made the first time a rig needs them, kept on it.)
local function Piece(parent, layer, sub, file, add, pair)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	if pair then t = kit.Pair(t) end
	if file then t:SetTexture(file) end
	if add then t:SetBlendMode("ADD") end
	t:SetAlpha(0)
	return t
end
local function Extra(rig, name)
	local extra = rig.extra
	if not extra then
		extra = {}
		rig.extra = extra
	end
	return extra[name]
end
-- Lights: a copy of a look's piece, added over it, lit and moved a little by its own group: light running through the look,
-- the nearest first. A frame of their own, so their group's alpha is only ever theirs.
local LIGHT = { go = 0.16, back = 0.26, lag = 0.12, rest = 0.7 } -- (March's own beat, Visions/RangeLooks.lua)
local function Lights(rig, name, parent, count, up)
	local lights = Extra(rig, name)
	if lights then return lights end
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(1, 1)
	frame:SetPoint("CENTER", parent, "CENTER", 0, 0)
	frame:SetAlpha(0)
	lights = { frame = frame }
	for i = 1, count do
		local t = Piece(frame, "OVERLAY", 1, nil, true)
		local group = t:CreateAnimationGroup()
		group:SetLooping("REPEAT")
		local function Move(order, from, to, seconds)
			local fade = group:CreateAnimation("Alpha")
			fade:SetFromAlpha(from)
			fade:SetToAlpha(to)
			fade:SetDuration(seconds)
			fade:SetOrder(order)
			local go
			if up ~= 0 then
				go = group:CreateAnimation("Translation")
				go:SetOffset(0, order == 1 and up or -up)
				go:SetDuration(seconds)
				go:SetOrder(order)
				go:SetSmoothing(order == 1 and "OUT" or "IN_OUT")
			end
			if order == 1 then
				fade:SetStartDelay((i - 1) * LIGHT.lag)
				if go then go:SetStartDelay((i - 1) * LIGHT.lag) end
			else
				fade:SetEndDelay(LIGHT.rest + (count - i) * LIGHT.lag)
			end
		end
		Move(1, 0, 0.75, LIGHT.go)
		Move(2, 0.75, 0, LIGHT.back)
		t.group = group
		lights[i] = t
	end
	rig.extra[name] = lights
	return lights
end
local function LightsOff(rig, name)
	local lights = rig.extra and rig.extra[name]
	if not lights or not lights.lit then return end
	lights.lit = false
	lights.frame:SetAlpha(0)
	for i = 1, #lights do kit.Run(lights[i].group, false) end
end
-- alpha: the look's; place(t, i): put on its piece, giving false where there's none.
local function LightsOn(lights, alpha, pieces, most, r, g, b)
	lights.lit = true
	lights.frame:SetAlpha(alpha)
	for i = 1, #lights do
		local t, over = lights[i], pieces[i]
		local on = i <= most and over ~= nil and over:GetAlpha() > 0.3
		if on then
			if t.over ~= over then
				t.over = over
				t:ClearAllPoints()
				t:SetAllPoints(over)
			end
			t:SetVertexColor(r, g, b)
		end
		kit.Run(t.group, on)
	end
end

-- A ring out from a point, and a soft glow on it: (0 to 1) p, drawn or cleared.
local function Burst(t, parent, x, y, size, squash, alpha, r, g, b)
	if alpha <= 0 then
		t:SetAlpha(0)
		return
	end
	t:ClearAllPoints()
	t:SetPoint("CENTER", parent, "CENTER", x, y)
	t:SetSize(size, size * squash)
	t:SetVertexColor(r, g, b)
	t:SetAlpha(alpha)
end
local function Bursts(rig, name, parent, count, art)
	local list = Extra(rig, name)
	if list then return list end
	list = {}
	for i = 1, count do list[i] = Piece(parent, "ARTWORK", 3, kit.Art(art), false, true) end
	list.glow = Piece(parent, "ARTWORK", 2, GLOW, true)
	rig.extra[name] = list
	return list
end
local function Dark(rig, name)
	local list = rig.extra and rig.extra[name]
	if not list or list.dark then return end
	list.dark = true
	for i = 1, #list do list[i]:SetAlpha(0) end
	if list.glow then list.glow:SetAlpha(0) end
end

-- Under you ---------------------------------------------------------------------------------------------------------------
-- Chevrons and dots. Out: light runs ahead through them. In: the chevrons gather, then launch with a streak behind; the dots
-- meet and burst into rings.
function A.Trail(rig, st, on, shape, alpha, r, g, b)
	local m, pips = st.m.Trail or 0, rig.pips
	local moves = on and kit.S("Trail", "Motion") and alpha > 0 and m == 0 and kit.K(st, "Trail") > 0.3
	if moves then
		local lights = Lights(rig, "trail", rig.you, 4, 4)
		for i = 1, 4 do
			local t = lights[i]
			if t.shape ~= shape then
				t.shape = shape
				t:SetTexture(shape == "chevrons" and kit.Art("chevron_normal") or kit.Art("dot_normal"))
				if shape == "chevrons" then t:SetTexCoord(0, 1, 1, 0) else t:SetTexCoord(0, 1, 0, 1) end
			end
		end
		LightsOn(lights, alpha * kit.Num("Trail", "Alpha", 0, 1), pips, 4, r, g, b)
	else
		LightsOff(rig, "trail")
	end
	if not on or m <= 0 then return Dark(rig, "trailBurst") end
	local s, from = st.arr.Trail or 9, st.from.Trail or 1
	local size, spacing, rise = kit.Num("Trail", "Size", 0.3, 3), kit.Num("Trail", "Spacing", 4), kit.Num("Trail", "Rise", 0)
	local most, opacity = kit.Num("Trail", "Most", 1, 4), alpha * kit.Num("Trail", "Alpha", 0, 1)
	local cr, cg, cb = Tone(st, "Trail", r, g, b)
	local meet = rise + min(1, most - 1) * spacing * 0.8
	local rings = Bursts(rig, "trailBurst", rig.you, 2, "ring_normal")
	rings.dark = false
	local chevrons = shape == "chevrons"
	local j = Out3(s / 0.16)
	local go = chevrons and In2((s - 0.14) / 0.34) * 36 * size or 0
	for i = 1, #pips do
		local t = pips[i]
		local up = i <= most and Clamp(from - (i - 1)) or 0
		if up > 0 then
			local a, w
			local own = chevrons and 36 * size or (10 - (i - 1) * 1.5) * 3 * size
			if chevrons then
				w = Mix(own, 44 * size, j)
				a = (1 - In2((s - 0.26) / 0.26)) * (i > 1 and 1 - j * 0.6 or 1)
			else
				w = Mix(own, 30 * size, j) + 18 * size * Bump((s - 0.06) / 0.24)
				a = 1 - In2((s - 0.15) / 0.15)
			end
			local y = rise + (i - 1) * spacing
			t:ClearAllPoints()
			t:SetPoint("CENTER", rig.you, "CENTER", 0, Mix(y, Mix(y, meet, j) + go, m))
			w = Mix(own, w, m)
			t:SetSize(w, w)
			t:SetVertexColor(cr, cg, cb)
			local was = i <= most and Clamp(kit.K(st, "Trail") - (i - 1)) or 0
			t:SetAlpha(Mix(was, a * up, m) * opacity * (1 - (i - 1) * 0.12))
		end
	end
	if chevrons then
		-- (The streak it leaves: our beam of light, stood up.)
		rings[1]:SetAlpha(0) rings[2]:SetAlpha(0)
		local a = s > 0.14 and s < 0.5 and 0.6 * (1 - In2((s - 0.2) / 0.3)) or 0
		Burst(rings.glow, rig.you, 0, meet + go * 0.5, 14 * size, (go + 14 * size) / (14 * size), a * opacity * m, cr, cg, cb)
	else
		local p = (s - 0.13) / 0.5
		local shown = p > 0 and p < 1 and m or 0
		Burst(rings[1], rig.you, 0, meet, (24 + Out3(p) * 74) * size, 1, shown * (1 - p) * opacity, cr, cg, cb)
		Burst(rings[2], rig.you, 0, meet, (12 + Out3(p) * 42) * size, 1, shown * (1 - p) * 0.6 * opacity, cr, cg, cb)
		rings.glow:SetAlpha(0)
	end
end

-- The reticle. Out: a scan down its rows. In (its lock is RangeLooks' own): a ring out as it shuts.
function A.Reticle(rig, st, on, whole, at, r, g, b)
	local size, rise = kit.Num("Reticle", "Size", 0.3, 3), kit.Num("Reticle", "Rise", -80, 160)
	if on and kit.S("Reticle", "Motion") and whole > 0 and (st.m.Reticle or 0) == 0 and kit.K(st, "Reticle") > 0.9 then
		local lights = Lights(rig, "reticle", rig.you, 4, 0)
		if lights.line ~= rig.retLine then
			lights.line = rig.retLine
			for i = 1, 4 do lights[i]:SetTexture(kit.Art("reticlerow" .. i .. "_" .. rig.retLine)) end
		end
		LightsOn(lights, whole, rig.retRows, 4, r, g, b)
	else
		LightsOff(rig, "reticle")
	end
	local p = on and st.arr.Reticle and at and (at - 0.1) / 0.55 or 0
	if p <= 0 or p >= 1 then return Dark(rig, "retBurst") end
	local rings = Bursts(rig, "retBurst", rig.you, 1, "ring_normal")
	rings.dark = false
	r, g, b = Tone(st, "Reticle", r, g, b)
	Burst(rings[1], rig.you, 0, rise, (20 + Out3(p) * 72) * size, 1, 0.8 * (1 - p) * whole, r, g, b)
end

-- The ripple closes in on you, then one small ring out.
function A.Ripple(rig, st, on, alpha, r, g, b)
	local s = on and st.arr.RippleYou
	if not s then return Dark(rig, "rippleIn") end
	local rings = Bursts(rig, "rippleIn", rig.you, 3, "wave_normal")
	rings.dark = false
	r, g, b = Tone(st, "RippleYou", r, g, b)
	local full, a, m = kit.Num("RippleYou", "Size", 20) / 0.8, alpha * kit.Num("RippleYou", "Alpha", 0, 1), st.m.RippleYou or 0
	a = a * m
	for i = 1, 2 do
		local p = (s - (i - 1) * 0.13) / 0.42
		Burst(rings[i], rig.you, 0, -6, Mix(full, full * 0.28, In2(p)), 0.36, p > 0 and p < 1 and min(1, p / 0.2) * a or 0, r, g, b)
	end
	local p = (s - 0.42) / 0.6
	Burst(rings[3], rig.you, 0, -6, full * (0.28 + 0.1 * Out3(p)), 0.36, p > 0 and p < 1 and (1 - p) * a or 0, r, g, b)
	Burst(rings.glow, rig.you, 0, -6, full * 0.52, 0.36, Bump((s - 0.38) / 0.4) * 0.7 * a, r, g, b)
end

-- March. Out: the lit arrow glows. In: they all dash ahead, the farthest first.
function A.March(rig, st, on, alpha, art, r, g, b, w, h)
	local m, arrows = st.m.March or 0, rig.march
	if on and art and kit.S("March", "Motion") and alpha > 0 and m == 0 and kit.K(st, "March") > 0.3 then
		local lights = Lights(rig, "march", rig.you, 4, 5)
		if lights.art ~= art then
			lights.art = art
			for i = 1, 4 do
				kit.Paint(lights[i], art)
				lights[i]:SetBlendMode("ADD")
			end
		end
		LightsOn(lights, alpha * kit.Num("March", "Alpha", 0, 1), arrows, 4, r, g, b)
	else
		LightsOff(rig, "march")
	end
	if not on or m <= 0 then return end
	local s, from = st.arr.March or 9, st.from.March or 1
	local spacing, rise, most = kit.Num("March", "Spacing", 4, 60), kit.Num("March", "Rise", -80, 160), kit.Num("March", "Most", 1, 4)
	local opacity = alpha * kit.Num("March", "Alpha", 0, 1)
	local count = min(most, math.ceil(from - 0.02))
	for i = 1, #arrows do
		local t = arrows[i]
		local up = i <= most and Clamp(from - (i - 1)) or 0
		if up > 0 then
			local p = Clamp((s - (count - i) * 0.07) / 0.36)
			local y = rise + (i - 1) * spacing
			t:ClearAllPoints()
			t:SetPoint("CENTER", rig.you, "CENTER", 0, y + In2(p) * 44 * m)
			t:SetSize(w, h * (1 + 0.4 * p * m))
			local was = i <= most and Clamp(kit.K(st, "March") - (i - 1)) or 0
			t:SetAlpha(Mix(was, (1 - In2((p - 0.5) / 0.5)) * up, m) * opacity * (1 - (i - 1) * 0.15))
		end
	end
end

-- The halo tightens round your feet, and one echo goes out. Gives its width and alpha now, from what it'd be out of range.
function A.Halo(rig, st, on, w, a, alpha, rise, r, g, b)
	local m = on and st.m.Halo or 0
	local s = st.arr.Halo
	local p = on and s and (s - 0.16) / 0.6 or 0
	if p > 0 and p < 1 and rig.haloArt then
		local rings = Bursts(rig, "haloOut", rig.you, 1, "ring_normal")
		rings.dark = false
		if rings.art ~= rig.haloArt then
			rings.art = rig.haloArt
			kit.Paint(rings[1], rig.haloArt)
			if rings[1].SetDesaturated then rings[1]:SetDesaturated(true) end
		end
		local small = kit.HaloPx() * 0.76
		Burst(rings[1], rig.you, 0, rise, small + Out3(p) * small * 1.15, 0.4, 0.75 * (1 - p) * alpha, Tone(st, "Halo", r, g, b))
	else
		Dark(rig, "haloOut")
	end
	if m <= 0 then return w, a end
	s = s or 9
	local tight = kit.HaloPx() * 0.76
	local wide = kit.HaloPx() + (st.from.Halo or 1) * kit.Num("Halo", "Grow", 0, 40)
	local inA = max(st.arr.Halo and 1 - Soft((s - 0.55) / 0.4) or 0, st.hold.Halo or 0)
	return Mix(w, Mix(wide, tight, st.arr.Halo and Spring(s / 0.5) or 1), m), min(1, Clamp(kit.K(st, "Halo")) * (1 - m) + inA * m)
end

-- The cone: from you, up the screen. Out: faint. In: it opens, bright.
function A.Cone(rig, st, on, alpha, r, g, b)
	local cone = Extra(rig, "cone")
	if not on then
		if cone and cone.lit then
			cone.lit = false
			cone:SetAlpha(0)
			kit.Run(cone.group, false)
		end
		return
	end
	if not cone then
		cone = Piece(rig.you, "BACKGROUND", 1, ns.TEXTURES .. "RangeArt_cone") -- (ours: the game's lines are a hair wide, q1a6a)
		local group = cone:CreateAnimationGroup()
		kit.OutAndBack(group, "Scale", 1.03, 1.03, 1.25, "IN_OUT", "IN_OUT", "BOTTOM")
		cone.group = group
		rig.extra.cone = cone
	end
	cone.lit = true
	local m, s = st.m.Cone or 0, st.arr.Cone
	local k = Clamp(kit.K(st, "Cone"))
	local px = 190 * kit.Num("Cone", "Size", 0.3, 3)
	local inA = max(s and 1 - Soft((s - 0.6) / 0.35) or 0, st.hold.Cone or 0)
	local w = px * Mix(1, s and 0.6 + 0.4 * Spring(s / 0.6) or 1, m)
	local a = (k * 0.85 * (1 - m) + inA * m) * alpha * kit.Num("Cone", "Alpha", 0, 1)
	cone:ClearAllPoints()
	cone:SetSize(w, w * 0.66)
	cone:SetPoint("BOTTOM", rig.you, "CENTER", 0, kit.Num("Cone", "Rise", -80, 80))
	cone:SetVertexColor(Tone(st, "Cone", r, g, b))
	cone:SetAlpha(a)
	kit.Run(cone.group, a > 0 and m == 0 and kit.S("Cone", "Motion") and true or false)
end

-- On the nameplate ----------------------------------------------------------------------------------------------------------
-- The bar lit white for a moment (over the bar itself, wherever the plate has it).
local function BarFlash(rig, a)
	local flash = Extra(rig, "barFlash")
	if a <= 0 then
		if flash and flash.lit then
			flash.lit = false
			flash:SetAlpha(0)
		end
		return
	end
	if not flash then
		flash = Piece(rig.plate, "OVERLAY", 2, WHITE, true)
		rig.extra.barFlash = flash
	end
	if flash.over ~= rig.bar then
		flash.over = rig.bar
		flash:ClearAllPoints()
		flash:SetAllPoints(rig.bar or rig.plate)
	end
	flash.lit = true
	flash:SetAlpha(min(1, a))
end
-- Brackets: they snap shut on the bar. Gives their gap and alpha now.
function A.Brackets(rig, st, gap, a)
	local m = st.m.Brackets or 0
	local s = st.arr.Brackets
	if m <= 0 then
		if rig.flashBy == "Brackets" then BarFlash(rig, 0) rig.flashBy = nil end
		return gap, a
	end
	rig.flashBy = "Brackets"
	BarFlash(rig, s and Bump((s - 0.08) / 0.3) * 0.55 * m * rig.plateAlpha or 0)
	local from = kit.Eased(st.from.Brackets or 1) * kit.Num("Brackets", "Gap", 0) + 3
	local inA = max(s and 1 - Soft((s - 0.6) / 0.35) or 0, st.hold.Brackets or 0)
	return Mix(gap, s and from * (1 - Spring(s / 0.42)) or 0, m), min(1, Clamp(kit.K(st, "Brackets")) * (1 - m) + inA * m)
end
-- Their drift while out of range: the frame they're on, in and out a little.
function A.Drift(rig, on)
	local box = rig.cornerBox
	if not box then return end
	if not box.drift then
		if not on then return end
		box.drift = box:CreateAnimationGroup()
		kit.OutAndBack(box.drift, "Scale", 1.03, 1.12, 1.05, "IN_OUT", "IN_OUT", "CENTER")
	end
	kit.Run(box.drift, on)
end
-- Arrows: they wind up and hit the bar. Gives how far out they are, how wide, and their alpha.
function A.Arrows(rig, st, out, w, a, r, g, b)
	local m = st.m.Arrows or 0
	local s = st.arr.Arrows
	if m <= 0 then
		if rig.flashBy == "Arrows" then BarFlash(rig, 0) rig.flashBy = nil end
		Dark(rig, "hits")
		return out, w, a
	end
	rig.flashBy = "Arrows"
	BarFlash(rig, s and Bump((s - 0.18) / 0.26) * 0.7 * m * rig.plateAlpha or 0)
	local from = 2 + kit.Eased(st.from.Arrows or 1) * kit.Num("Arrows", "Gap", 0)
	local at, inA, wide = 2, st.hold.Arrows or 0, w
	if s then
		at = s < 0.12 and from + 9 * Out3(s / 0.12) or s < 0.2 and Mix(from + 9, 2, In2((s - 0.12) / 0.08)) or 2 + 7 * Bump((s - 0.2) / 0.3)
		inA = max(inA, 1 - Soft((s - 0.6) / 0.3))
		wide = w * (1 - 0.22 * Bump((s - 0.2) / 0.12))
	end
	local glow = s and Bump((s - 0.18) / 0.3) * m or 0 -- (m: out again mid-way it all fades with the pose, none cut off)
	if glow > 0 then
		local hits = Extra(rig, "hits")
		if not hits then
			hits = { Piece(rig.plate, "OVERLAY", 3, GLOW, true), Piece(rig.plate, "OVERLAY", 3, GLOW, true) }
			hits[1]:SetPoint("CENTER", rig.plate, "LEFT", 0, 0)
			hits[2]:SetPoint("CENTER", rig.plate, "RIGHT", 0, 0)
			hits[1]:SetSize(50, 50)
			hits[2]:SetSize(50, 50)
			rig.extra.hits = hits
		end
		hits.dark = false
		local cr, cg, cb = Tone(st, "Arrows", r, g, b)
		for i = 1, 2 do
			hits[i]:SetVertexColor(cr, cg, cb)
			hits[i]:SetAlpha(glow * rig.plateAlpha)
		end
	else
		Dark(rig, "hits")
	end
	return Mix(out, at, m), Mix(w, wide, m), min(1, Clamp(kit.K(st, "Arrows")) * (1 - m) + inA * m)
end
-- The beacon falls, squashes and sends a ring out; held up in range, it goes back up. Gives its rise, width, height, alpha.
function A.Beacon(rig, st, rise, w, h, a, r, g, b)
	local m = st.m.Beacon or 0
	local s = st.arr.Beacon
	local p = m > 0 and s and (s - 0.17) / 0.5 or 0
	if p > 0 and p < 1 then
		local rings = Bursts(rig, "beaconOut", rig.plate, 1, "wave_normal")
		rings.dark = false
		local cr, cg, cb = Tone(st, "Beacon", r, g, b)
		local t, size = rings[1], (50 + Out3(p) * 170) / 0.8
		t:ClearAllPoints()
		t:SetPoint("CENTER", rig.mid or rig.plate, "TOP", rig.midX or 0, 0)
		t:SetSize(size, size * 0.36)
		t:SetVertexColor(cr, cg, cb)
		t:SetAlpha((1 - p) * m * rig.plateAlpha)
	else
		Dark(rig, "beaconOut")
	end
	if m <= 0 then
		if rig.flashBy == "Beacon" then BarFlash(rig, 0) rig.flashBy = nil end
		return rise, w, h, a
	end
	rig.flashBy = "Beacon"
	BarFlash(rig, s and Bump((s - 0.16) / 0.3) * 0.55 * m * rig.plateAlpha or 0)
	local hold = st.hold.Beacon or 0
	local at, inA, squash = rise, hold, 0
	if s then
		at = rise * (1 - In2(s / 0.18))
		if hold > 0 then at = Mix(at, rise, Soft((s - 0.36) / 0.3)) end
		inA = max(1 - Soft((s - 0.34) / 0.3), hold)
		squash = Bump((s - 0.17) / 0.2) * m
	end
	return Mix(rise, at, m), w * (1 + 0.3 * squash), h * (1 - 0.45 * squash), min(1, Clamp(kit.K(st, "Beacon")) * (1 - m) + inA * m)
end
-- The claws: the game's slash over the enemy, once each time they're due (19 pictures in 0.75 s).
local CLAW = { cols = 8, rows = 3, count = 19, time = 0.75, w = 416 / 512, h = 256 / 512 }
function A.Claws(rig, st, on, dt, alpha, r, g, b)
	local claw = Extra(rig, "claw")
	local due = on and kit.TargetOf(st, "Claws") > 0
	if not due then st.clawDone = nil end
	if due and not st.clawDone and alpha > 0 then -- (hidden by its Show in: not played yet)
		st.clawDone, st.claw = true, 0
	elseif st.claw then
		st.claw = st.claw + dt
	end
	local s = st.claw
	if not on or not s or s >= CLAW.time then
		st.claw = nil
		if claw and claw.lit then
			claw.lit = false
			claw:SetAlpha(0)
		end
		return false
	end
	if not claw then
		claw = Piece(rig.plate, "OVERLAY", 4, "Interface\\HUD\\UIDruidComboPoints2x")
		rig.extra.claw = claw
	end
	claw.lit = true
	local n = min(CLAW.count - 1, math.floor(s / CLAW.time * CLAW.count))
	if claw.n ~= n then
		claw.n = n
		local x, y = n % CLAW.cols, math.floor(n / CLAW.cols)
		claw:SetTexCoord(x / CLAW.cols * CLAW.w, (x + 1) / CLAW.cols * CLAW.w, y / CLAW.rows * CLAW.h, (y + 1) / CLAW.rows * CLAW.h)
	end
	local size = kit.Num("Claws", "Size", 0.3, 3)
	claw:ClearAllPoints()
	claw:SetSize(78 * size, 96 * size)
	claw:SetPoint("CENTER", rig.mid or rig.plate, "CENTER", rig.midX or 0, kit.Num("Claws", "Rise", -160, 80))
	claw:SetVertexColor(r, g, b)
	claw:SetAlpha(alpha * kit.Num("Claws", "Alpha", 0, 1))
	return true
end

-- The screen's edges --------------------------------------------------------------------------------------------------------
-- The vignette breathes while you're out: a second, fainter one over it comes and goes, on a frame with one group (made at
-- the first). The vignette itself stands still under it.
function A.Breathe(rig, on, reach, a, r, g, b, wide, tall)
	local frame = rig.vignetteBreath
	if not frame then
		if not on then return end
		frame = CreateFrame("Frame", nil, rig.edge)
		frame:SetAllPoints(rig.edge)
		frame:EnableMouse(false)
		frame.pieces = ns.CreateVignette(frame)
		rig.vignetteBreath = frame
		local group = frame:CreateAnimationGroup()
		group:SetLooping("REPEAT")
		for order = 1, 2 do
			local fade = group:CreateAnimation("Alpha")
			fade:SetFromAlpha(order == 1 and 0 or 1)
			fade:SetToAlpha(order == 1 and 1 or 0)
			fade:SetDuration(1.4)
			fade:SetSmoothing("IN_OUT")
			fade:SetOrder(order)
		end
		frame.breathe = group
	end
	if on or frame.lit then ns.SetVignette(frame.pieces, reach, on and a * 0.35 or 0, r, g, b, wide, tall) end
	frame.lit = on
	kit.Run(frame.breathe, on)
end
-- In range it opens past the edge: how far in it reaches and how dark, and the glow of the In range color with it.
function A.Vignette(rig, st, reach, a, full, wide, tall)
	local m, s = st.m.Vignette or 0, st.arr.Vignette
	local blue = rig.vignetteIn
	local glow = m > 0 and s and Bump(s / 0.6) * 0.28 * full * m or 0
	if glow > 0 then
		if not blue then
			blue = ns.CreateVignette(rig.edge)
			rig.vignetteIn = blue
		end
		local r, g, b = InColor("Vignette")
		rig.vignetteInLit = true
		ns.SetVignette(blue, 0.16, glow, r, g, b, wide, tall)
	elseif rig.vignetteInLit then
		rig.vignetteInLit = false
		ns.SetVignette(blue, 0.16, 0, 0, 0, 0, wide, tall)
	end
	if m <= 0 or not s then return reach, a end
	local share = min(1, st.from.Vignette or 1)
	return Mix(reach, reach * (1 - 0.92 * Out3(s / 0.4)), m), Mix(a, full * share * (1 - Soft(s / 0.45)), m)
end
-- The letterbox: a thin line of light on each bar's inner edge while you're out; in, the bars snap open and it runs in to the
-- middle and out. Gives the bars' height.
function A.Letterbox(rig, st, on, bar, barOne, alpha, r, g, b)
	local m, s = st.m.Letterbox or 0, st.arr.Letterbox
	local height = bar
	if m > 0 and s then
		local from = (st.from.Letterbox or 1) * barOne
		height = Mix(bar, max(0, from * (1 - Spring(s / 0.4)) + (s < 0.16 and Bump(s / 0.16) * from * 0.4 or 0)), m)
	end
	local lines = Extra(rig, "barLines")
	local lit = on and alpha > 0 and (kit.S("Letterbox", "Motion") and bar > 0.5 or m > 0 and s) and true or false
	if not lit then
		if lines then Dark(rig, "barLines") end
		return height
	end
	if not lines then
		lines = { Piece(rig.edge, "ARTWORK", 1, GLOW, true), Piece(rig.edge, "ARTWORK", 1, GLOW, true) }
		lines[1]:SetPoint("CENTER", rig.barTop, "BOTTOM", 0, 0)
		lines[2]:SetPoint("CENTER", rig.barBottom, "TOP", 0, 0)
		rig.extra.barLines = lines
	end
	lines.dark = false
	local wide = rig.width and rig.width() or 1000
	local a, w, thick = Clamp(kit.K(st, "Letterbox")) * 0.8, wide, 5
	if m > 0 and s then
		a = Mix(a, 1 - Soft((s - 0.1) / 0.5), m)
		w, thick = wide * (1 - Soft((s - 0.05) / 0.55) * m), Mix(5, 9, m)
	end
	r, g, b = Tone(st, "Letterbox", r, g, b)
	for i = 1, 2 do
		lines[i]:SetSize(max(1, w), thick)
		lines[i]:SetVertexColor(r, g, b)
		lines[i]:SetAlpha(a * alpha)
	end
	return height
end

-- Click ----------------------------------------------------------------------------------------------------------------------
A.SHORT = 0.56 -- (too far: how much of the way it gets)
A.BREAK_FOR = 0.6
-- Too far: it breaks up where it stopped. after: seconds since. Its sparks: up to 9, made the first time, on that click's rig.
function A.Shatter(rig, after, x, y, size, a, r, g, b, big)
	local sparks = Extra(rig, "sparks")
	local p = after / A.BREAK_FOR
	if p <= 0 or p >= 1 or a <= 0 then return Dark(rig, "sparks") end
	if not sparks then
		sparks = {}
		for i = 1, 9 do sparks[i] = Piece(rig.clickLayer, "ARTWORK", 3, GLOW, true) end
		sparks.glow = Piece(rig.clickLayer, "ARTWORK", 3, GLOW, true)
		rig.extra.sparks = sparks
	end
	sparks.dark = false
	local layer, count = rig.clickLayer, big and 9 or 6
	local out = Out3(p)
	for i = 1, 9 do
		local t = sparks[i]
		if i <= count then
			local turn = 1.3 + (i - 1) * (big and 0.42 or 0.6)
			local far = (big and 46 or 32) * (0.6 + 0.4 * (((i - 1) * 7) % 5) / 4) * size * out
			local w = (big and 15 or 12) * size
			t:ClearAllPoints()
			t:SetPoint("CENTER", layer, "BOTTOMLEFT", x + cos(turn) * far, y - sin(turn) * far * 0.8 - 34 * p * p * size)
			t:SetSize(w, w)
			t:SetVertexColor(r, g, b)
			t:SetAlpha(a * (1 - p * p))
		else
			t:SetAlpha(0)
		end
	end
	local w = (big and 80 or 50) * (1 - p * 0.5) * size
	sparks.glow:ClearAllPoints()
	sparks.glow:SetPoint("CENTER", layer, "BOTTOMLEFT", x, y)
	sparks.glow:SetSize(w, w)
	sparks.glow:SetVertexColor(r, g, b)
	sparks.glow:SetAlpha(a * (1 - Clamp(after / 0.2)))
end
-- The ring at the click. In range it closes, then one ring out; too far it shakes and breaks in four. t: seconds at its first
-- Length; gives false once it's done.
A.RING_FOR = 0.62
function A.ClickRing(rig, t, inside, x, y, size, a, r, g, b)
	local ring, layer = rig.clickRing, rig.clickLayer
	local parts = Extra(rig, "ringParts")
	if inside then
		if parts then Dark(rig, "ringParts") end
		local p, q = t / 0.24, (t - 0.22) / 0.4
		local w, alpha = 0, 0
		if q <= 0 then
			w, alpha = Mix(50, 12, In2(p)), 0.4 + 0.6 * p
		elseif q < 1 then
			w, alpha = 12 + Out3(q) * 30, 1 - q
		end
		ring:ClearAllPoints()
		ring:SetPoint("CENTER", layer, "BOTTOMLEFT", x, y)
		ring:SetSize(max(1, w * size), max(1, w * size))
		ring:SetVertexColor(r, g, b)
		ring:SetAlpha(alpha * a)
		return q < 1
	end
	ring:SetAlpha(0)
	local p = t / 0.6
	if p >= 1 then
		Dark(rig, "ringParts")
		return false
	end
	if not parts then
		parts = {}
		for i = 1, 4 do
			local right, low = i % 2 == 0, i > 2
			local piece = Piece(layer, "OVERLAY", 0, kit.Art("ring_bold"), false, true)
			piece:SetTexCoord(right and 0.5 or 0, right and 1 or 0.5, low and 0.5 or 0, low and 1 or 0.5)
			piece.sx, piece.sy = right and 1 or -1, low and -1 or 1
			parts[i] = piece
		end
		rig.extra.ringParts = parts
	end
	parts.dark = false
	local shake = t < 0.12 and sin(t * 90) * 2 or 0
	local apart = Out3((t - 0.1) / 0.5)
	local half = 13 * size
	for i = 1, 4 do
		local piece = parts[i]
		local d = half / 2 + apart * 7 * size
		piece:ClearAllPoints()
		piece:SetPoint("CENTER", layer, "BOTTOMLEFT", x + shake + piece.sx * d, y + piece.sy * d - apart * apart * 5 * size)
		piece:SetSize(half, half)
		piece:SetVertexColor(r, g, b)
		piece:SetAlpha((1 - In2(p)) * a)
	end
	return true
end
-- The beam: the game's stream of light, running to you along a line (its sheet's strip stood on end, tiled).
local STREAM = { file = "Interface\\AnimaChannelingDevice\\AnimaChannelingDeviceLineAnima", l = 652 / 1024, r = 781 / 1024, px = 170, speed = 190 }
function A.Stream(rig, on, age, x0, y0, x1, y1, len, size, a, r, g, b)
	local line = Extra(rig, "stream")
	if not on or a <= 0 or len < 2 then
		if line and line.lit then
			line.lit = false
			line:SetAlpha(0)
		end
		return
	end
	if not line then
		line = rig.clickLayer:CreateLine(nil, "ARTWORK", nil, 2)
		line:SetTexture(STREAM.file, "REPEAT", "REPEAT")
		line:SetBlendMode("ADD")
		rig.extra.stream = line
	end
	line.lit = true
	line:SetStartPoint("BOTTOMLEFT", rig.clickLayer, x0, y0)
	line:SetEndPoint("BOTTOMLEFT", rig.clickLayer, x1, y1)
	line:SetThickness(30 * size)
	local v0 = -(age * STREAM.speed / STREAM.px % 1)
	local v1 = v0 + len / (STREAM.px * size)
	line:SetTexCoord(STREAM.l, v0, STREAM.r, v0, STREAM.l, v1, STREAM.r, v1)
	line:SetVertexColor(r, g, b)
	line:SetAlpha(a)
end

-- The target frame ----------------------------------------------------------------------------------------------------------
local function CanMake(fr) return not (fr.unitFrame and InCombatLockdown()) end
-- Its color back with a sweep of light across the portrait: two pictures under a round mask on it. (On the game's frame made
-- out of fights: till then its color just comes back.)
function A.FrameFade(fr, st, on, alpha)
	local s = on and st.arr.FrameFade
	local list = fr.extra and fr.extra.sweep
	if not s or alpha <= 0 then
		if list then Dark(fr, "sweep") end
		return
	end
	if not list then
		if not CanMake(fr) or not fr.parent.CreateMaskTexture then return end
		Extra(fr, "sweep")
		local mask = fr.parent:CreateMaskTexture()
		mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(fr.portrait)
		list = { Piece(fr.parent, fr.layer, 6, GLOW, true), Piece(fr.parent, fr.layer, 5, WHITE, true) }
		list[2]:SetAllPoints(fr.portrait)
		for i = 1, 2 do list[i]:AddMaskTexture(mask) end
		fr.extra.sweep = list
	end
	list.dark = false
	local w = fr.size or fr.w or 58
	local p = (s - 0.04) / 0.5
	list[1]:ClearAllPoints()
	list[1]:SetPoint("CENTER", fr.portrait, "CENTER", Mix(-w * 0.85, w * 0.85, p), 0)
	list[1]:SetSize(w * 0.5, w * 1.9)
	if list[1].SetRotation then list[1]:SetRotation(-0.4) end
	list[1]:SetAlpha(p > 0 and p < 1 and 0.75 * alpha or 0)
	list[2]:SetAlpha(0.2 * Bump((s - 0.1) / 0.55) * alpha)
end
function A.Ready(fr) -- (its pieces made ahead, out of fights: the ring's)
	if not CanMake(fr) then return end
	local list = Extra(fr, "ringOut")
	if not list then
		list = {}
		for i = 1, 2 do list[i] = Piece(fr.parent, fr.layer, 4, nil, false, true) end
		list.glow = Piece(fr.parent, fr.layer, 2, GLOW, true)
		fr.extra.ringOut = list
	end
	return list
end
-- The portrait ring closes, then bursts outward. art: its own picture; size: its width.
function A.FrameRing(fr, st, on, art, size, alpha, r, g, b)
	local s = on and st.arr.FrameRing
	if not s or not size then
		if fr.extra and fr.extra.ringOut then Dark(fr, "ringOut") end
		return
	end
	local list = fr.extra and fr.extra.ringOut or A.Ready(fr)
	if not list then return end
	list.dark = false
	if list.art ~= art then
		list.art = art
		list[1]:SetTexture(art)
		list[2]:SetTexture(art)
	end
	r, g, b = Tone(st, "FrameRing", r, g, b)
	for i = 1, 2 do
		local p = (s - 0.14 - (i - 1) * 0.1) / 0.55
		Burst(list[i], fr.portrait, 0, 0, size * (1 + Out3(p) * (0.75 - (i - 1) * 0.3)), 1,
			p > 0 and p < 1 and (1 - p) * (1 - (i - 1) * 0.35) * alpha or 0, r, g, b)
	end
	Burst(list.glow, fr.portrait, 0, 0, size * 1.7, 1, Bump(s / 0.4) * 0.3 * alpha, r, g, b)
end

-- Everything of a rig's gone at once (the looks cleared, the plate let go).
function A.Hide(rig, plateOnly)
	if not rig or not rig.extra then return end
	if not plateOnly then
		for _, name in ipairs({ "trail", "reticle", "march" }) do LightsOff(rig, name) end
		for _, name in ipairs({ "trailBurst", "retBurst", "rippleIn", "haloOut", "barLines", "sparks", "ringParts" }) do Dark(rig, name) end
		local cone, stream = rig.extra.cone, rig.extra.stream
		if cone then
			cone.lit = false
			cone:SetAlpha(0)
			kit.Run(cone.group, false)
		end
		if stream then stream:SetAlpha(0) end
	end
	Dark(rig, "hits")
	Dark(rig, "beaconOut")
	BarFlash(rig, 0)
	if rig.extra.claw then rig.extra.claw:SetAlpha(0) end
	A.Drift(rig, false)
end
end) -- (ns.Module "visions")

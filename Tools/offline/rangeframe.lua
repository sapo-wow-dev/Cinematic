-- Range Vision's Target frame row (the user, 2026-12-12: "maybe we could add
-- some stuff to the target frame itself too"): Faded portrait and Portrait ring.
--   python -I Tools/offline/run.py Tools/offline/rangeframe.lua [forever|retail]
-- A stand-in TargetFrame with a portrait that keeps its color, alpha and
-- desaturation. The portrait grayed out of range and put back exactly (in
-- range, a friend, a corpse, no target, the look or the page off); the game's
-- own color on it kept (a mob someone else tapped, set again mid-fade); the
-- ring's fill by how many attacks reach, its glint, then nothing at rest; each
-- Style shape; the portrait hidden by its row; made out of fights only; the
-- frame left alone; CineMode's Show in row; the menu's tiles, preview, style page.
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end

local frame = CreateFrame("Frame", "TargetFrame", UIParent)
_G.TargetFrame = frame
frame.TargetFrameContainer = CreateFrame("Frame", nil, frame)
local p = frame.TargetFrameContainer:CreateTexture()
frame.TargetFrameContainer.Portrait = p
local gray, writes, c = 0, 0, { 1, 1, 1, 1 }
p.SetDesaturation = function(_, v) gray, writes = v, writes + 1 end
p.SetVertexColor = function(_, r, g, b, a) c = { r, g, b, a or 1 } end
p.GetVertexColor = function() return c[1], c[2], c[3], c[4] end
p.SetAlpha = function(_, a) c[4] = a end
p.GetAlpha = function() return c[4] end
p.GetWidth = function() return 58 end
p.GetParent = function() return frame.TargetFrameContainer end
-- (The stand-in's hooksecurefunc only notes hooks: here they run.)
local plainHook = hooksecurefunc
hooksecurefunc = function(t, name, fn)
	if t ~= p then return plainHook(t, name, fn) end
	local was = p[name]
	p[name] = function(...) was(...) fn(...) end
end
local function Near(a, b) return math.abs(a - b) < 0.002 end
local function Is(g, shade) return Near(gray, g) and Near(c[1], shade) and Near(c[2], shade) and Near(c[3], shade) end
local function Now() return ("gray %.2f, color %.2f %.2f %.2f"):format(gray, c[1], c[2], c[3]) end
local inFight = false
InCombatLockdown = function() return inFight end

env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
local function Set(key, value) ns.db[key] = value ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Far() Answer(116, false) Answer(133, false) end
local function Near1() Answer(116, true) Answer(133, true) end

Check(ns.DEFAULTS.rangeLookFrame == "none" and ns.DEFAULTS.rangePlaceWhenFrame == "out" and ns.DEFAULTS.rangePlaceAlwaysFrame == true
	and ns.DEFAULTS.rangePlaceSpellFrameMAGE == "auto", "starts on None; While out, Always and Auto as the other rows")

-- Another row's look on, this one None: the target frame never touched.
env.Only("rangeLookTrail")
Far()
env.Target(true)
Run(1)
Check(RL.Frame() == nil and writes == 0, "None picked: the target frame isn't touched")

-- Every row on None, an enemy far, then Faded portrait picked, as the menu does it
-- (both refreshed): gray at once (run q58b2's step refreshed only the drawing).
env.Only()
ns.RangeHintRefresh()
Run(1)
Set("rangeLookFrame", "fade")
Run(1)
Check(RH.Places().Frame.show and Is(1, 0.55), "the first look picked with an enemy far: gray (" .. Now() .. ")")

-- Faded portrait.
env.Only("rangeLookFrameFade")
Run(1)
Check(Is(1, 0.55), "out of range: gray and darker (" .. Now() .. ")")
Check(not RL.State().watching, "at rest: nothing drawn")
Near1()
Run(0.1)
Check(gray > 0 and gray < 1, "coming in: fading back (" .. Now() .. ")")
Run(1)
Check(Is(0, 1), "in range: its colors back exactly (" .. Now() .. ")")
Far()
Run(1)
local before = Is(1, 0.55)
env.Target(true, false, true)
Run(0.06)
Check(before and Is(0, 1), "a friend targeted: its portrait its own at once (" .. Now() .. ")")
env.Target(true)
Run(1)
before = Is(1, 0.55)
env.Target(true, true)
Run(0.06)
Check(before and Is(0, 1), "a corpse: its own at once (" .. Now() .. ")")
env.Target(true)
Run(1)
before = Is(1, 0.55)
env.Target(false)
Run(0.06)
Check(before and Is(0, 1), "no target: put back (" .. Now() .. ")")
-- The game's own color: a mob someone else tapped, half gray; set again mid-fade.
env.Target(true)
Run(1)
p:SetVertexColor(0.5, 0.5, 0.5)
Check(Is(1, 0.275), "tapped by someone else while gray: the game's color under ours (" .. Now() .. ")")
Near1()
Run(1)
Check(Is(0, 0.5), "in range: the game's own half gray back, not white (" .. Now() .. ")")
p:SetVertexColor(1, 1, 1)
Far()
Run(1)
p:SetAlpha(0.3)
Near1()
Run(1)
Check(Near(c[4], 0.3) and Is(0, 1), ("a fade on the portrait is left as it is (alpha %.2f)"):format(c[4]))
p:SetAlpha(1)
-- The look off, the page off.
Far()
Run(1)
Set("rangeLookFrame", "none")
Run(0.1)
Check(Is(0, 1), "None picked again: put back (" .. Now() .. ")")
Set("rangeLookFrame", "fade")
Run(1)
before = Is(1, 0.55)
Set("handleRangeHint", false)
Run(0.1)
Check(before and Is(0, 1), "Range Vision off: put back (" .. Now() .. ")")
Set("handleRangeHint", true)
Run(1)
-- Left alone (another addon's target frame), and back.
local alone = ns.IsLeftAlone
ns.IsLeftAlone = function(name) return name == "TargetFrame" end
ns.RangeLooksRefresh()
Run(0.1)
Check(Is(0, 1), "the target frame left alone: put back (" .. Now() .. ")")
ns.IsLeftAlone = alone
-- Its Gray and Darker.
ns.db.styleGeneral, ns.db.rangeHintStyle = true, true
ns.db.rangeLookFrameFadeGray, ns.db.rangeLookFrameFadeDim = 0.5, 0
ns.RangeLooksRefresh()
Run(1)
Check(Is(0.5, 1), "its style: half gray, no darker (" .. Now() .. ")")
ns.db.rangeLookFrameFadeGray, ns.db.rangeLookFrameFadeDim, ns.db.rangeHintStyle = nil, nil, nil
-- In CineMode, its Show in row says not here.
ns.RangeLooksRefresh()
Run(1)
before = Is(1, 0.55)
local here = ns.RangeVisionHere
ns.RangeVisionHere = function(place) return place ~= "Frame" end
RL.Wake()
Run(0.5)
Check(before and Is(0, 1), "its Show in row says not here: its own portrait (" .. Now() .. ")")
ns.RangeVisionHere = here

-- Portrait ring. (Turned on in a fight: made only after it.)
inFight = true
env.Only("rangeLookFrameRing")
Run(0.5)
Check(Is(0, 1) and RL.Frame() ~= nil and RL.Frame().track == nil, "turned on in a fight: nothing made on the game's frame")
inFight = false
ns.RangeLooksRefresh()
Run(1)
local fr = RL.Frame()
Check(fr.track ~= nil and #fr.arcs == 16, "after it: its ring made")
local function Arcs()
	local n = 0
	for _, t in ipairs(fr.arcs) do n = n + (t.lit or 0) end
	return n
end
local function Ring() return ("track %.2f, arcs %.2f of 16, whole %.2f, line %.2f, glint %.2f, fill %.2f"):format(fr.track.lit or 0, Arcs(),
	fr.whole.lit or 0, fr.lines[1].lit or 0, fr.glint.lit or 0, RL.State().fill) end
-- (Frostbolt 30, Fireball 35 as long: two attacks to go by, so thirds.)
Check(Near(RL.State().fill, 1 / 3) and Near(Arcs(), 16 / 3) and Near(fr.track.lit, 0.4), "two attacks short: a third of it lit (" .. Ring() .. ")")
Check(fr.arcs[1].lit == 1 and fr.arcs[2].lit == 1 and fr.arcs[16].lit == 0, "from the top, both sides alike")
Answer(133, true)
Run(1)
Check(Near(Arcs(), 32 / 3), "one attack reaches: two thirds (" .. Ring() .. ")")
Answer(116, true)
Run(0.3)
Check(Arcs() > 10.6 and fr.glint.lit > 0, "in range: closing with a glint (" .. Ring() .. ")")
Run(2)
Check(Arcs() == 0 and fr.track.lit == 0 and fr.glint.lit == 0 and not RL.State().watching, "then gone, nothing drawn (" .. Ring() .. ")")
-- One attack to go by: a faint ring, closing the same way.
ns.RangeHintPickSpell(133)
Set("rangePlaceSpellFrameMAGE", 133)
Far()
Run(1)
Check(Arcs() == 0 and Near(fr.track.lit, 0.4), "one range to go by: the faint ring alone (" .. Ring() .. ")")
Near1()
Run(0.4)
Check(Arcs() > 8, "in range: it closes too (" .. Ring() .. ")")
Run(2)
Set("rangePlaceSpellFrameMAGE", "auto")
ns.RangeHintPickSpell(116)
-- A friend targeted with it up: gone at once.
Far()
Run(1)
before = fr.track.lit
env.Target(true, false, true)
Run(0.06)
Check(before > 0 and fr.track.lit == 0 and Arcs() == 0, "a friend targeted: the ring gone at once (" .. Ring() .. ")")
env.Target(true)
Run(1)
-- The portrait hidden by its HUD row: the ring with it.
p:SetAlpha(0)
Run(0.2)
before = fr.track.lit
p:SetAlpha(1)
Run(0.2)
Check(before == 0 and Near(fr.track.lit, 0.4), "the portrait hidden by its row: no ring; shown again: back")
-- While in range: the whole ring, not an empty one.
Near1()
Set("rangePlaceWhenFrame", "in")
Run(2)
Check(Near(Arcs(), 16), "When: While in range: the whole ring (" .. Ring() .. ")")
Set("rangePlaceWhenFrame", "out")
-- Show for at least (the row's own time, 1.5 s to start with): in range 0.3 s
-- after it came up, both looks stay their time, then go as they always do.
do
	local key = ns.RANGE_KEEP_KEY.Frame
	ns.db[key] = 1.5
	for _, look in ipairs({ "portraitring", "fade" }) do
		Near1()
		env.Target(false)
		Set("rangeLookFrame", look)
		Run(2)
		Far()
		env.Target(true)
		Run(0.3)
		Near1()
		Run(0.8)
		local up = look == "fade" and gray > 0.9 or look ~= "fade" and fr.track.lit > 0.3
		local glint = 0
		for _ = 1, 60 do
			Run(0.05)
			glint = math.max(glint, fr.glint.lit)
		end
		Check(up and Is(0, 1) and fr.track.lit == 0 and Arcs() == 0 and (look == "fade" or glint > 0.3),
			("%s with Show for at least 1.5 s: still up at 1.1 s, then gone (%s, %s, glint seen %.2f)"):format(look, Ring(), Now(), glint))
	end
	ns.db[key] = 0
	Set("rangeLookFrame", "portraitring")
end
-- Its animations (2026-12-12): each moves by the game's animation groups while
-- the ring is up, at rest (no frames of ours), one at a time, its pieces made
-- once and out of fights; stopped and gone as it closes; Speed its durations.
-- (The stand-in's groups: played and their alphas kept here.)
do
	local made, makeTexture = 0, fr.parent.CreateTexture
	fr.parent.CreateTexture = function(self, ...)
		made = made + 1
		local t = makeTexture(self, ...)
		t.CreateAnimationGroup = function()
			local group = { anims = {}, plays = 0 }
			function group.SetLooping(g, how) g.loop = how end
			function group.IsPlaying(g) return g.on == true end
			function group.Play(g) g.on, g.plays = true, g.plays + 1 end
			function group.Stop(g) g.on = false end
			function group.CreateAnimation(g, kind)
				local anim = setmetatable({ kind = kind }, { __index = function() return function() end end })
				function anim.SetDuration(a, s) a.secs = s end
				function anim.SetFromAlpha(a, v) a.from = v end
				function anim.SetToAlpha(a, v) a.to = v end
				g.anims[#g.anims + 1] = anim
				return anim
			end
			return group
		end
		return t
	end
	ns.db.styleGeneral, ns.db.rangeHintStyle = true, true
	local COUNT = { sweep = 1, breathe = 1, tips = 2, echo = 1, chase = 2, dashes = 1 }
	local function Playing()
		local n = 0
		for _, m in pairs(fr.motions or {}) do for _, g in ipairs(m.groups) do if g.on then n = n + 1 end end end
		return n
	end
	fr.motions = nil -- (the default's, made above on the plain stand-in)
	Near1()
	Run(2)
	for _, each in ipairs(ns.RangeRingAnims()) do
		local anim = each[1]
		Near1()
		Run(2)
		ns.db.rangeLookFrameRingAnim = anim
		Far()
		ns.RangeLooksRefresh()
		Run(1.5)
		local want = COUNT[anim] or 0
		local m = fr.motions and fr.motions[anim]
		Check(Playing() == want and (want == 0 or m and m.groups[1].loop == "REPEAT" and m.pieces[1].lit > 0) and not RL.State().watching,
			("%s: %d of its loops playing, ours at rest"):format(each[2], Playing()))
		Check(anim == "dashes" and fr.track.lit == 0 or anim ~= "dashes" and fr.track.lit > 0.2, each[2] .. ": its faint ring (" .. Ring() .. ")")
		local before2, plays = made, m and m.groups[1].plays
		RL.Wake()
		Run(0.5)
		Check(made == before2 and (not m or m.groups[1].plays == plays), each[2] .. ": drawn again, nothing made, its loop not started over")
		Near1()
		Run(0.1)
		local going = not m or Playing() == want
		Run(2)
		Check(going and Playing() == 0 and (not m or m.pieces[1].lit == 0) and Arcs() == 0, each[2] .. ": goes as the ring closes, then stopped")
	end
	-- The opacity into its alphas; Speed.
	ns.db.rangeLookFrameRingAnim, ns.db.rangeLookFrameRingAlpha, ns.db.rangeLookFrameRingSpeed = "tips", 0.5, 2
	Far()
	ns.RangeLooksRefresh()
	Run(1.5)
	local first = fr.motions.tips.groups[1].anims[1]
	Check(Near(first.to, 0.5) and Near(first.from, 0.1) and Near(first.secs, 0.275), ("half opacity, twice the speed (%.2f to %.2f in %.3f s)"):format(first.from, first.to, first.secs))
	ns.db.rangeLookFrameRingAlpha, ns.db.rangeLookFrameRingSpeed = nil, nil
	-- Hidden and shown again at rest: its loop played again.
	for _, g in ipairs(fr.motions.tips.groups) do g.on = false end
	local shown = frame:GetScript("OnShow")
	if shown then shown(frame) end
	Run(0.2)
	Check(Playing() == 2, "the frame shown again: its loops on again")
	-- A friend: stopped at once. Picked in a fight: still, till after it.
	env.Target(true, false, true)
	Run(0.06)
	Check(Playing() == 0, "a friend targeted: stopped at once")
	env.Target(true)
	fr.motions.echo = nil
	ns.db.rangeLookFrameRingAnim = "echo"
	inFight = true
	ns.RangeLooksRefresh()
	Run(1)
	Check(Playing() == 0 and fr.motions.echo == nil and fr.track.lit > 0.3, "a new one picked in a fight: the still ring, nothing made")
	inFight = false
	ns.RangeLooksRefresh()
	Run(1)
	Check(Playing() == 1, "after it: it moves")
	-- Picked out of fights with nothing in range to show, first due in one: made ahead.
	Near1()
	Run(2)
	ns.db.rangeLookFrameRingAnim, fr.motions.chase = "chase", nil
	ns.RangeLooksRefresh()
	inFight = true
	Far()
	Run(1)
	Check(Playing() == 2 and fr.moving == fr.motions.chase, "picked before a fight, first due in it: it moves")
	inFight = false
	-- A shape with no way round: it breathes, whichever is picked; Still stays still.
	local shapeWas = ns.UnitPortraitShape
	local other = CreateFrame("Frame", nil, frame)
	local now
	ns.UnitPortraitShape = function() return now, other, 3, ns.ThemePortraitRing(now, 1) end
	for _, want in ipairs({ { "hex", "breathe", 1 }, { "square", "lines", 4 }, { "circle", "sweep", 1 } }) do
		now = want[1]
		ns.db.rangeLookFrameRingAnim = "sweep"
		ns.RangeLooksRefresh()
		Run(1)
		Check(Playing() == want[3] and fr.moving == fr.motions[want[2]], ("%s portrait, Sweep picked: %s"):format(now, tostring(fr.moving and fr.moving.kind)))
		ns.db.rangeLookFrameRingAnim = "still"
		ns.RangeLooksRefresh()
		Run(1)
		Check(Playing() == 0, now .. " portrait, Still: still")
	end
	ns.UnitPortraitShape = shapeWas
	ns.db.rangeLookFrameRingAnim, ns.db.rangeHintStyle = nil, nil
	ns.RangeLooksRefresh()
	Run(1)
end
-- Style's shapes: inside each one's own ring, on that ring's frame.
Far()
local holder = CreateFrame("Frame", nil, frame)
local shapeNow
ns.UnitPortraitShape = function(f)
	if f ~= frame or shapeNow == "game" or shapeNow == "none" then return shapeNow end
	return shapeNow, holder, 3, ns.ThemePortraitRing(shapeNow, 1)
end
for _, each in ipairs({ { "circle", "round" }, { "hex", "shape" }, { "shield", "shape" }, { "diamond", "shape" },
	{ "square", "lines" }, { "none", "none" }, { "game", "round" } }) do
	shapeNow = each[1]
	ns.RangeLooksRefresh()
	Run(1)
	local lit = { round = fr.track.lit, shape = fr.whole.lit, lines = fr.lines[4].lit }
	local ok = fr.mode == each[2]
	for mode, a in pairs(lit) do if (a > 0) ~= (mode == each[2]) then ok = false end end
	Check(ok, ("%s portrait: drawn as %s only (%s)"):format(each[1], tostring(fr.mode), Ring()))
end
-- Its cost: nothing made while it moves.
collectgarbage() collectgarbage()
Near1()
Run(2)
Far()
Run(2)
env.record = false
collectgarbage() collectgarbage("stop")
local kb = collectgarbage("count")
for _ = 1, 20 do
	ns.RangeLooks.Wake()
	local fn = RL.driver:GetScript("OnUpdate")
	for _ = 1, 10 do fn(RL.driver, 0.02) end
end
kb = collectgarbage("count") - kb
collectgarbage("restart")
print(("INFO cost: 200 frames of the ring drawn: %.2f KB"):format(kb))

-- The menu: the row's tiles, the preview's walk, the style pages' stage.
local scene = ns.MakeRangeLookScene(UIParent)
Check(scene:Draw("fade") and scene.unit.rig.gray == 1, "the Faded portrait tile: a gray portrait")
Check(scene:Draw("portraitring") and scene.unit.rig.gray == 0 and scene.unit.rig.ringLit == true, "the Portrait ring tile: its ring, in color")
-- (Its ring by the portrait's made size, whatever it answers: a new region says
-- 0 wide till it's laid out, and the button drew a 58 px ring, run q58b2.)
Check(scene.unit.rig.w == 30, ("its ring sized for its own 30 px portrait (%s)"):format(tostring(scene.unit.rig.w)))
scene:Draw("brackets", "ours")
Check(not scene.unit:IsShown(), "another look's tile: no portrait")
env.Only("rangeLookFrameFade")
local preview = ns.MakeRangeVisionPreview(UIParent, function(key) return ns.db[key] end)
if preview.Refresh then preview:Refresh() end
preview:ReadLooks()
preview:Seek(1.2)
Check(preview.small.rig.gray == 1, "the preview out of range: its target frame's portrait gray")
preview:Seek(6.5)
Check(preview.small.rig.gray == 0, "in range: in color")
env.Only("rangeLookFrameRing")
preview:ReadLooks()
preview:Seek(3.9)
Check(preview.small.rig.w == 44, ("the preview's ring sized for its 44 px portrait (%s)"):format(tostring(preview.small.rig.w)))
Check(preview.small.rig.ringLit == true, "with the ring: its ring up one step out")
preview:Seek(preview.walkAt.friend)
Check(not preview.small.rig.ringLit and preview.small.other:IsShown() and not preview.small.unit:IsShown(), "the friend: its own portrait, no ring")
local stage = ns.RangeLookPreview(UIParent, 400, "rangeLookTrail")
Check(stage.small == nil, "the trail's style page: no target frame on its stage")
stage:SetLook("rangeLookFrameRing")
stage:Seek(3)
Check(stage.small ~= nil and stage.small:IsShown() and stage.small.rig.ringLit == true, "Portrait ring's: one, its ring up")
stage:SetLook("rangeLookMarch")
Check(not stage.small:IsShown(), "on to March's: hidden")
-- Every look picked has its picture on its row (2026-12-12: a comment in the
-- middle of the line took Vignette's and Letterbox's out of the list).
do
	if ns.MakeLazyPages and ns.SettingsPageCanvas then
		ns.MakeLazyPages("rangeframe", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
	end
	env.record = true
	local rows, bare, seen = ns.rangePlaceRows or {}, {}, 0
	for _, choice in ipairs(ns.RANGE_LOOK_CHOICES) do
		local place = choice.key:match("^rangeLook(%a+)$")
		local cell = rows[place] and rows[place].look
		local was = ns.db[choice.key]
		for _, value in ipairs(choice.list) do
			if value ~= "none" and cell and cell.pic then
				ns.db[choice.key] = value
				cell.pic._tex = "nil"
				cell:Refresh()
				seen = seen + 1
				if cell.pic._tex == "nil" then bare[#bare + 1] = place .. " " .. value end
			end
		end
		ns.db[choice.key] = was
	end
	Check(seen > 12 and #bare == 0, ("every look's picture on its row (%d looks; none on: %s)"):format(seen, #bare > 0 and table.concat(bare, ", ") or "-"))
end
Check(RH ~= nil, "Range Vision loaded")
env.Done("rangeframe")
-- luacheck: pop

-- Range Hint's looks (Visions/RangeLooks.lua, Tools/range-looks-plan.md), offline
-- (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangelooks.lua [forever|retail]
-- Steps from your bars (each attack at least as long as your spell that
-- doesn't reach), each look shown out of range and gone in range, the
-- ripple pulsing while out and once more on coming into range, the nameplate
-- looks only with a plate, each tab's switch, the click's line shapes, the
-- camera put back, the 2026-12-05 trim's update of saved settings. PASS or
-- FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local client = arg and arg[1] or "forever"
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
-- (Each region's first anchor, kept: the stand-in's GetPoint keeps none, and
-- the page check at the end asks what each heading and tick hangs from.)
local anchorOf = setmetatable({}, { __mode = "k" })
wow.Methods.SetPoint = function(self, _, to)
	if anchorOf[self] == nil then anchorOf[self] = to or false end
end
wow.Methods.ClearAllPoints = function(self) anchorOf[self] = nil end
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

local SPELLS = {
	[116] = { name = "Frostbolt", range = 30 }, [133] = { name = "Fireball", range = 35 },
	[2136] = { name = "Fire Blast", range = 20 },
}
local bars = { [1] = 116, [2] = 133, [3] = 2136 }
local target = { exists = false }
local answer = {}
GetActionInfo = function(slot) if bars[slot] then return "spell", bars[slot] end end
C_Spell = C_Spell or {}
C_Spell.GetSpellInfo = function(id)
	local spell = SPELLS[id]
	if spell then return { name = spell.name, maxRange = spell.range, minRange = 0 } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id].name end
C_Spell.IsSpellHarmful = function(id) return SPELLS[id] ~= nil end
C_Spell.IsSpellHelpful = function() return false end
local asks = {} -- spell id: how often the looks' range checks asked it
C_Spell.IsSpellInRange = function(id, unit)
	asks[id] = (asks[id] or 0) + 1
	if unit == "target" and target.exists then return answer[id] end
end
UnitExists = function(unit) return unit == "target" and target.exists or unit == "player" end
UnitIsDeadOrGhost = function(unit) return unit == "target" and target.dead == true end
UnitCanAttack = function(_, unit) return not (unit == "target" and target.friend == true) end
UnitIsFriend = function(_, unit) return unit == "player" or (unit == "target" and target.friend == true) end
UnitClass = function() return "Mage", "MAGE" end
UnitIsUnit = function(a, b) return a == b end
-- The target's plate (a frame with a bar and a name), or none.
local plate = CreateFrame("Frame")
plate.UnitFrame = CreateFrame("Frame", nil, plate)
plate.UnitFrame.healthBar = CreateFrame("Frame", nil, plate.UnitFrame)
plate.UnitFrame.name = plate.UnitFrame:CreateFontString()
plate.UnitFrame.name.GetText = function() return "Gnarlpine Warrior" end
local hasPlate = true
C_NamePlate = { GetNamePlateForUnit = function(unit) return unit == "target" and target.exists and hasPlate and plate or nil end }
local zoom = 0
CameraZoomOut = function(v) zoom = zoom + v end
CameraZoomIn = function(v) zoom = zoom - v end
GetCameraZoom = function() return 10 + zoom end
local cvars = { test_cameraTargetFocusEnemyEnable = "0", test_cameraTargetFocusEnemyStrengthYaw = "0.7",
	test_cameraTargetFocusEnemyStrengthPitch = "0.3",
	-- (Self Highlight, yours: Outline only, Anywhere off. The Self highlight tick's.)
	findYourselfAnywhere = "0", findYourselfModeCircle = "0", findYourselfModeOutline = "1", findYourselfModeIcon = "0",
	findYourselfInRaid = "1", findYourselfInBG = "1" }
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. text)
	if not ok then failed = failed + 1 end
end

local RL, RH = ns.RangeLooks, ns.RangeHint
Check(RL and RH and ns.RangeLooksRefresh, "the file loaded")
if not RL then os.exit(1) end
-- (The stand-in frames keep no alpha: these do, for the checks.)
local function Track(object)
	object.SetAlpha = function(self, a) self._a = a end
	object.GetAlpha = function(self) return self._a or 1 end
end
local F = RL.frames
for _, list in ipairs({ F.pips, F.corners }) do for _, t in ipairs(list) do Track(t) end end
for _, t in ipairs({ F.ringYou, F.barTop, F.barBottom, RH.mark }) do Track(t) end
local function A(t) return t._a or 0 end
local function Count(list) local n = 0 for _, t in ipairs(list) do if A(t) > 0.5 then n = n + 1 end end return n end
-- The vignette (the edge look since 2026-12-05): its strength is its pieces'
-- vertex color alpha, and each piece shown or not (Atmosphere/Tint.lua's
-- ns.SetVignette). VIG: its eight pieces' names.
local VIG = { "topLeft", "topRight", "bottomLeft", "bottomRight", "top", "bottom", "left", "right" }
for _, name in ipairs(VIG) do
	local t = F.vignette[name]
	t.SetVertexColor = function(self, r, g, b, a) self._r, self._g, self._b, self._va = r, g, b, a end
end
-- Its darkness now: the least of its pieces' (0 if any is hidden), so "on"
-- means all eight shown and dark.
local function VigA()
	local least = 1
	for _, name in ipairs(VIG) do
		local t = F.vignette[name]
		least = math.min(least, t:IsShown() and (t._va or 0) or 0)
	end
	return least
end
local function VigShown()
	for _, name in ipairs(VIG) do if F.vignette[name]:IsShown() then return true end end
	return false
end

-- Defaults: one look at a time per tab (the user, 2026-12-02). Since
-- 2026-12-05 (the user's notes: the Mark gone, "if a player wants they can
-- use trail of chevron and style it to have 1"): a trail of chevrons under
-- you (three since 2026-12-12, the user: "should be 3"; it was one), nothing
-- else, the click's line None.
local Set = ns.RangeLookSet
Check(ns.DEFAULTS.rangeLookYou == "trail:chevrons" and ns.DEFAULTS.rangeLookTrailMost == 3
	and ns.DEFAULTS.rangeLookPlate == "none" and ns.DEFAULTS.rangeLookEdge == "none"
	and ns.DEFAULTS.rangeLookCamera == "none" and ns.DEFAULTS.rangeLookClick == "none",
	("starts: a trail of three chevrons, nothing else (%s, Most %s, edge %s, click %s)"):format(
	tostring(ns.DEFAULTS.rangeLookYou), tostring(ns.DEFAULTS.rangeLookTrailMost), tostring(ns.DEFAULTS.rangeLookEdge),
	tostring(ns.DEFAULTS.rangeLookClick)))
do
	local left = {}
	for _, key in ipairs({ "rangeLookRippleYou", "rangeLookEdgeFlash", "rangeLookClickLine", "rangeLookClickShape",
		"rangeLookTrailArcWidth", "rangeLookWarmStrength", "rangeLookHazeFade", "rangeLookTopFade", "rangeLookFlashFade" }) do
		if ns.DEFAULTS[key] ~= nil then left[#left + 1] = key end
	end
	Check(#left == 0, "starts: no ripple or flash tick, no line tick or Shape, no gone looks' style ("
		.. (#left > 0 and table.concat(left, ", ") or "none left") .. ")")
end
-- The lists (2026-12-05): Under you without Mark or Arc of dots, Ripple one of
-- them; Screen edge None, Vignette or Letterbox; Click's line a list, the
-- ring alone one of its looks (2026-12-12).
do
	local lists = {}
	for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do lists[c.key] = table.concat(c.list, ",") end
	Check(lists.rangeLookYou == "none,spell,trail:dots,trail:chevrons,reticle,ripple,march,halo",
		"Under you's choices: " .. tostring(lists.rangeLookYou))
	Check(lists.rangeLookEdge == "none,vignette,letterbox", "Screen edge's choices: " .. tostring(lists.rangeLookEdge))
	Check(lists.rangeLookClick == "none,ring,tracer,bolt,lightning", "Click's choices: " .. tostring(lists.rangeLookClick))
	local ticks = {}
	for _, t in ipairs(ns.RANGE_LOOK_TICKS) do ticks[#ticks + 1] = t.key end
	-- (Self highlight on Under you since 2026-12-10, the user's pick: its own tick.)
	Check(table.concat(ticks, ",") == "rangeLookSelfHighlight",
		"the ticks: Self highlight only (" .. table.concat(ticks, ",") .. ")")
	local gone = {}
	for _, look in ipairs({ "rangeLookMark", "rangeLookEdgeWarm", "rangeLookEdgeHaze", "rangeLookEdgeTop", "rangeLookEdgeFlash" }) do
		if ns.RangeLookTab(look) or ns.RANGE_LOOK_STYLE_OF[look] then gone[#gone + 1] = look end
	end
	for _, id in ipairs({ "Warm", "Haze", "Top", "Flash" }) do
		if ns.RANGE_LOOK_STYLE[id] then gone[#gone + 1] = id end
	end
	Check(#gone == 0 and ns.RANGE_LOOK_STYLE.Vignette ~= nil and ns.RangeLookTab("rangeLookVignette") == 3,
		"Mark and the gone edge looks have no tab or style; the vignette on Screen edge (left: "
		.. (#gone > 0 and table.concat(gone, ", ") or "none") .. ")")
end
-- (The user, 2026-12-03: "keep the corner option and remove the rest": the
-- Nameplate tab is None or Lock-on brackets, no ripple tick, no styles left.)
do
	local plateList, gone = nil, {}
	for _, c in ipairs(ns.RANGE_LOOK_CHOICES) do
		if c.key == "rangeLookPlate" then plateList = table.concat(c.list, ",") end
	end
	for _, t in ipairs(ns.RANGE_LOOK_TICKS) do if t.tab == 2 then gone[#gone + 1] = t.key end end
	for _, look in ipairs({ "rangeLookHang", "rangeLookUnderline", "rangeLookNameWarm", "rangeLookDim",
		"rangeLookRippleMob" }) do
		if ns.RangeLookTab(look) or ns.RANGE_LOOK_STYLE_OF[look] then gone[#gone + 1] = look end
	end
	for _, id in ipairs({ "Hang", "Underline", "Name", "Dim", "RippleMob" }) do
		if ns.RANGE_LOOK_STYLE[id] or ns.DEFAULTS["rangeLook" .. id .. "Fade"] ~= nil then gone[#gone + 1] = id end
	end
	Check(plateList == "none,brackets,arrows,beacon" and #gone == 0, ("Nameplate: None, Lock-on brackets, Arrows, Beacon (%s; left: %s)"):format(
		tostring(plateList), #gone > 0 and table.concat(gone, ", ") or "none"))
end
Check(ns.DEFAULTS.rangeLookTrailShape == nil and ns.DEFAULTS.rangeLookTrail == nil, "no Trail tick or Shape left")

-- (A clock that moves with Run, 2026-12-22: the harness's GetTime is a constant 0, and an
-- in-range place told "out" is asked again 0.25 s later, RangeHint.lua's Blip.Wait, which
-- never came. The later sections with a clock of their own set Advance to theirs.)
local runClock = 1000
GetTime = function() return runClock end -- luacheck: ignore 121
local Advance = function(dt) runClock = runClock + dt end
local function Run(seconds)
	local t = 0
	while t < seconds do
		Advance(0.05)
		local fn = RH.frame:GetScript("OnUpdate")
		if fn then fn(RH.frame, 0.05) end
		-- (Only while its frame is shown, as in the game: the looks rest hidden.)
		local looks = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
		if looks then looks(RL.driver, 0.05) end
		t = t + 0.05
	end
end
local function Target(exists)
	target.exists = exists
	wow.Fire("PLAYER_TARGET_CHANGED")
end

ns.db.handleRangeHint, ns.db.handleFrames = true, true
-- (These check the looks apart from Show for at least, 2026-12-12, which keeps
-- one up 1.5 s: at 0, gone as you cross, as before it. Its own: rangekeep.lua.)
for _, key in pairs(ns.RANGE_KEEP_KEY or {}) do ns.db[key] = 0 end
ns.RangeHintPickSpell(116) -- (Frostbolt 30: Fireball 35 counts too, Fire Blast 20 doesn't)
RH.frame:Show()
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge = "trail:dots", "brackets", "vignette"
-- (The trail's Most marks: 3 to start with since 2026-12-12; 4 here, through
-- Range Hint Style (its page on, as every Style page), so the trail shows the
-- steps. The style checks below turn it back.)
ns.db.styleGeneral, ns.db.rangeHintStyle, ns.db.rangeLookTrailMost = true, true, 4
ns.RangeLooksRefresh()

-- One per tab: picking one turns the tab's other off.
Check(RL.On("rangeLookTrail") and not RL.On("rangeLookSpell") and not RL.On("rangeLookRippleYou")
	and not RL.On("rangeLookMark"), "Under you: the trail picked, so no spell icon or ripple (and no Mark look at all)")
Check(RL.On("rangeLookBrackets"), "Nameplate: brackets picked")
Check(RL.On("rangeLookVignette") and not RL.On("rangeLookLetterbox"), "Screen edge: the vignette picked, the letterbox off")
Set("rangeLookBrackets", false)
Check(ns.db.rangeLookPlate == "none" and not RL.On("rangeLookBrackets"), "brackets off: the Nameplate tab on None")
Set("rangeLookBrackets", true)

-- (Run qad1f: the looks stopped before Range Hint's first check of a new
-- target and the first look group stayed dark. The looks rest between
-- changes now (Range Vision's cost, the user's OK 2026-12-02), so: a
-- target, one frame of the looks first (Range Hint not asked yet), then
-- Range Hint's first check says out: the looks are woken and light up.)
answer[133], answer[116], answer[2136] = false, false, false
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
local first = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
if first then first(RL.driver, 0.05) end
Run(0.1)
Check(RH.State().out and RL.State().watching and A(F.pips[1]) > 0,
	("a new target: lit once Range Hint's first check says out (out %s, watching %s, first mark %.2f)"):format(
	tostring(RH.State().out), tostring(RL.State().watching), A(F.pips[1])))
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
Run(0.5)

-- Two steps out: Fireball and Frostbolt both short.
answer[133], answer[116], answer[2136] = false, false, false
Target(true)
Run(1.5)
local s = RH.State()
Check(s.steps == 2 and s.stepsMax == 2, ("two steps out (%s of %s)"):format(tostring(s.steps), tostring(s.stepsMax)))
Check(Count(F.pips) == 2, "trail: two marks (" .. Count(F.pips) .. ")")
Check(A(RH.mark) == 0, "the mark hidden: the trail is Under you's one look")
Check(A(F.corners[1]) > 0.5, "the plate: brackets")
Check(VigA() > 0.3 and A(F.barTop) == 0,
	("the edges: the vignette only, all eight pieces shown and dark (alpha in their vertex color, %.2f)"):format(VigA()))
Check(RL.State().hung, "hung on the target's plate")
-- The level box (the user's screenshot 2026-12-04: Goretusk's "14" box sat
-- outside the brackets): the holder's right side hangs on it while it shows,
-- its top lifted by half the box's extra height; back to the bar alone when
-- it hides, fades to 0, or the Layout tab hangs it elsewhere or moves it left.
-- (Positions error as on Forever's plates, rule forever.plate.getpoint-restricted:
-- run qca93 read none and fell back to the bar. Sizes read plain.)
do
	local bar, uf = plate.UnitFrame.healthBar, plate.UnitFrame
	local function Sized(f, w, h)
		rawset(f, "GetWidth", function() return w end); rawset(f, "GetHeight", function() return h end)
		for _, m in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom", "GetCenter", "GetRect" }) do
			rawset(f, m, function() error("Can't measure restricted regions") end)
		end
	end
	Sized(bar, 207.5, 15.83)
	local box = CreateFrame("Frame", nil, uf)
	Sized(box, 35, 20.83)
	box:Show()
	local boxAlpha = 1
	rawset(box, "GetAlpha", function() return boxAlpha end)
	uf.PlayerLevelDiffFrame = box
	-- (Wake: what a new target, plate or range answer does; at rest nothing's drawn.)
	local function Settle() RL.Wake(); Run(0.2) end
	local function Right() local s2 = RL.State() return s2.plateRight, s2.plateLift end
	local function Name(f) return f == box and "box" or f == bar and "bar" or tostring(f) end
	Settle()
	local right, lift = Right()
	Check(right == box and lift and math.abs(lift - 2.5) < 0.01,
		("level box shown: the brackets' right side on the box, top up 2.5 (%s, %s; error %s)"):format(
		Name(right), tostring(lift), tostring(RL.State().placeError)))
	Check(RL.State().hung and A(F.corners[1]) > 0.5, "level box shown: still hung, brackets on")
	boxAlpha = 0
	Settle()
	Check(Right() == bar, "level box faded out: the bar alone (" .. Name(Right()) .. ")")
	boxAlpha = 1
	box:Hide()
	Settle()
	Check(Right() == bar, "level box hidden: the bar alone")
	box:Show()
	-- The Layout tab: the box hung on another part, or moved left: the bar
	-- alone; nudged right or up, or resized: still round the box.
	local kept = { ns.PlateLayoutActive, ns.PlateLayoutFor, ns.PlateLayoutPart }
	local part = {}
	ns.PlateLayoutActive = function() return true end
	ns.PlateLayoutFor = function() return { parts = { level = part } } end
	ns.PlateLayoutPart = function(layout, key) return layout and layout.parts[key] end
	for _, case in ipairs({
		{ { to = "marker", side = "left" }, bar, "hung on the marker" }, { { x = -30 }, bar, "moved 30 left" },
		{ { x = 12, y = 4, scale = 1.3 }, box, "nudged right and up, bigger" },
	}) do
		wipe(part)
		for k, v in pairs(case[1]) do part[k] = v end
		Settle()
		Check(Right() == case[2], ("level box %s (Layout tab): the brackets on the %s (%s)"):format(
			case[3], Name(case[2]), Name(Right())))
	end
	ns.PlateLayoutActive, ns.PlateLayoutFor, ns.PlateLayoutPart = kept[1], kept[2], kept[3]
	box:Hide()
	uf.PlayerLevelDiffFrame = nil
	Settle()
	Check(A(F.corners[1]) > 0.5 and RL.State().hung, "the brackets still on after the box checks")
end
-- Each other choice on its own, two steps out.
-- (Screen edge: the letterbox alone, the vignette's pieces hidden; the
-- vignette back, the bars clear. Focus pull and Top edge: gone 2026-12-05.)
for _, each in ipairs({
	{ "rangeLookLetterbox", function() return A(F.barTop) > 0.5 and not VigShown() end, "letterbox alone, no vignette" },
	{ "rangeLookVignette", function() return VigA() > 0.3 and A(F.barTop) == 0 end, "vignette alone, no bars" },
}) do
	Set(each[1], true)
	Run(0.6)
	Check(each[2](), each[3])
end
Set("rangeLookBrackets", true)
Set("rangeLookTrail", true, "chevrons")
Run(0.3)
Check(ns.db.rangeLookYou == "trail:chevrons" and Count(F.pips) == 2, "trail as chevrons: two marks")
Set("rangeLookTrail", true, "dots")

-- The game's own art on the plate (2026-12-09, the user's picks): Brackets'
-- Art, Arrows (> bar <, the right one flipped, a nudge playing while out of
-- range) and Beacon (a mark over the plate, its motion playing), two steps
-- out. (The stand-in game keeps no textures or coords: these do. Atlases:
-- pretend sheets, coords 0.1-0.3 across, 0.5-0.7 down.)
do
	local atlasKept = C_Texture.GetAtlasInfo
	C_Texture.GetAtlasInfo = function(atlas) -- luacheck: ignore 122
		return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7,
			width = 40, height = 60 }
	end
	local saved = {} -- (each texture's own methods, put back after: the recording ones make garbage)
	local function Keep(t)
		saved[t] = { t.SetTexture, t.SetTexCoord, t.SetVertexColor, t.SetPoint }
		Track(t)
		t.SetTexture = function(self, path) self._tex = path end
		t.SetTexCoord = function(self, l, r, top, b) self._l, self._r, self._t, self._b = l, r, top, b end
		t.SetVertexColor = function(self, r, g, b) self._vc = { r, g, b } end
		t.SetPoint = function(self, point, rel, relPoint, x, y) self._pt = { point, rel, relPoint, x, y } end
	end
	for _, t in ipairs(F.corners) do Keep(t) end
	for _, t in ipairs(F.ends) do Keep(t) end
	Keep(F.beacon)
	local plays = {}
	local function Pick(key, value)
		ns.db[key] = value
		RL.Wake()
		Run(0.6)
	end
	-- Brackets, the game's bold corner: its file, each corner flipped from top left.
	Pick("rangeLookBracketsArt", "bold")
	local c1, c4 = F.corners[1], F.corners[4]
	Check(A(c1) > 0.5 and c1._tex == "Interface\\COMMON\\ThinBorder2-Corner" and c1._l == 0 and c1._t == 0
		and c4._l == 1 and c4._t == 1, ("Brackets' Art bold: the game's corner, bottom right flipped both ways (%s, %s %s / %s %s)"):format(
		tostring(c1._tex), tostring(c1._l), tostring(c1._t), tostring(c4._l), tostring(c4._t)))
	Pick("rangeLookBracketsArt", "ornate")
	Check(c1._tex == 1000 + #"AdventuresFrame-Corner-Small-TopLeft" and c1._vc and c1._vc[1] == 1 and c1._vc[3] == 1,
		"Brackets' Art ornate: Adventures' corner in its own colors")
	Pick("rangeLookBracketsArt", nil)
	Check(type(c1._tex) == "string" and c1._tex:find("RangeArt_corner_") ~= nil, "Brackets' Art back to ours: " .. tostring(c1._tex))
	-- Arrows: picked, the brackets go (one look a tab).
	Pick("rangeLookPlate", "arrows")
	local e1, e2 = F.ends[1], F.ends[2]
	for _, t in ipairs(F.ends) do
		local nudge = t.nudge
		if nudge then nudge.Play = function() plays[t] = true end end
	end
	RL.Wake()
	Run(0.3)
	Check(A(e1) > 0.5 and A(e2) > 0.5 and A(c1) == 0, ("Arrows: both ends lit, no brackets (%.2f %.2f, corner %.2f)"):format(A(e1), A(e2), A(c1)))
	Check(e1._l == 0.1 and e1._r == 0.3 and e2._l == 0.3 and e2._r == 0.1,
		("Arrows: the left as the art is, the right flipped (%s-%s, %s-%s)"):format(tostring(e1._l), tostring(e1._r), tostring(e2._l), tostring(e2._r)))
	local out = e1._pt and -e1._pt[4]
	Check(e1._pt and e1._pt[1] == "RIGHT" and e1._pt[3] == "LEFT" and out and out > 10 and e2._pt[1] == "LEFT" and e2._pt[4] == out,
		("Arrows: two steps out, each end %s px off the bar"):format(tostring(out)))
	Check(e1._vc[1] == 1 and e1._vc[2] == 1 and e1._vc[3] == 1, "Arrows: Tint off, the art's own gold")
	Check(e1.nudge and plays[e1] and plays[e2], "Arrows: the nudge plays while out of range")
	-- Beacon: over the plate, its motion (the ring turns) playing.
	Pick("rangeLookPlate", "beacon")
	local b = F.beacon
	local turn = b.motions and b.motions.turn
	if turn then turn.Play = function() plays[b] = true end end
	RL.Wake()
	Run(0.3)
	Check(A(b) > 0.5 and A(e1) == 0 and b._pt and b._pt[1] == "BOTTOM" and b._pt[3] == "TOP",
		("Beacon: lit over the plate, the arrows gone (%.2f, %s)"):format(A(b), tostring(b._pt and b._pt[1])))
	Check(turn ~= nil and plays[b] == true, "Beacon: the ring's turn plays while out of range")
	-- (Centered over the unit, level box or not: the user 2026-12-12, "icons
	-- aren't centered over the unit". On the game's HealthBarsContainer, which
	-- stays over the unit, never on the holder that reaches round the box; the
	-- Layout tab's move of the bar undone, in the holder's units.)
	do
		local uf = plate.UnitFrame
		local box, container = CreateFrame("Frame", nil, uf), CreateFrame("Frame", nil, uf)
		rawset(box, "GetAlpha", function() return 1 end)
		rawset(box, "GetHeight", function() return 20.83 end)
		rawset(uf.healthBar, "GetHeight", function() return 15.83 end)
		uf.PlayerLevelDiffFrame, uf.HealthBarsContainer = box, container
		local shift, keptShift, keptScale = 0, ns.PlateLayoutBarShift, uf.GetEffectiveScale
		ns.PlateLayoutBarShift = function() return shift end
		local y = {}
		for i, case in ipairs({ { true, 0, "level box shown" }, { false, 0, "level box hidden" },
			{ true, -20, "level box shown, the bar 20 left (Layout)" }, { false, 8, "no box, the bar 8 right (Layout)" } }) do
			box:SetShown(case[1])
			shift = case[2]
			RL.Wake()
			Run(0.3)
			y[i] = b._pt[5]
			Check(RL.State().plateRight == (case[1] and box or uf.healthBar) and b._pt[2] == container and b._pt[4] == -case[2],
				("Beacon, %s: over the unit (on the bar's container %s, x %s)"):format(case[3], tostring(b._pt[2] == container), tostring(b._pt[4])))
		end
		Check(math.abs(y[1] - y[2] - 2.5) < 0.01, ("Beacon: as high over the box's top as before (%s, %s)"):format(tostring(y[1]), tostring(y[2])))
		shift = -20
		rawset(uf, "GetEffectiveScale", function() return F.plate:GetEffectiveScale() * 0.5 end)
		RL.Wake()
		Run(0.3)
		Check(b._pt[4] == 10, "Beacon: a plate drawn half the size, the shift halved (" .. tostring(b._pt[4]) .. ")")
		rawset(uf, "GetEffectiveScale", rawget(uf, "GetEffectiveScale") ~= keptScale and keptScale or nil)
		ns.PlateLayoutBarShift = keptShift
		box:Hide()
		uf.PlayerLevelDiffFrame, uf.HealthBarsContainer = nil, nil
		RL.Wake()
		Run(0.3)
	end
	Pick("rangeLookBeaconArt", "diamond")
	Check(b.motions.spin ~= nil, "Beacon diamond: its spin made")
	Pick("rangeLookBeaconArt", nil)
	Pick("rangeLookPlate", "brackets")
	Check(A(c1) > 0.5 and A(b) == 0, "brackets back: the beacon gone")
	-- Under you's March and Halo (2026-12-10, the user's picks, run qb958):
	-- March's arrows, one per step out (two here), a wave playing; Halo's
	-- ring flat at your feet, pulsing, or an echo rippling out of it.
	local m = F.march
	for _, t in ipairs(m) do Keep(t) end
	Keep(F.haloRing)
	Keep(F.haloEcho)
	Track(F.halo)
	local sizeOf = {}
	for _, t in ipairs({ F.haloRing, F.haloEcho }) do
		saved[t][5] = t.SetSize
		t.SetSize = function(self, w, h) sizeOf[self] = { w, h } end
	end
	Pick("rangeLookYou", "march")
	for i, t in ipairs(m) do
		if t.march then t.march.Play = function() plays["march" .. i] = true end end
	end
	RL.Wake()
	Run(0.3)
	Check(A(m[1]) > 0.3 and A(m[2]) > 0.3 and A(m[3]) == 0 and A(F.pips[1]) == 0,
		("March: two arrows two steps out, the third gone, no trail (%.2f %.2f %.2f)"):format(A(m[1]), A(m[2]), A(m[3])))
	Check(m[1]._tex == 1000 + #"NPE_ArrowUp" and m[1]._l == 0.1 and m[1]._vc[1] == 1,
		("March: the tutorial arrow, as the art is, its own gold (%s, %s)"):format(tostring(m[1]._tex), tostring(m[1]._l)))
	Check(m[2]._pt and m[1]._pt and m[2]._pt[5] > m[1]._pt[5], "March: the second arrow further ahead than the first")
	Check(plays.march1 and plays.march2 and plays.march4, "March: the wave plays on every arrow, all started together")
	Pick("rangeLookMarchArt", "cursor")
	Pick("rangeLookMarchTint", true)
	Check(m[1]._tex == 1000 + #"gamepad-largecursor-white" and m[1]._l == 0.3 and m[1]._r == 0.5 and m[1]._vc[2] ~= 1,
		("March cursor, tinted: the white cursor, turned to point up (coords %s %s), tinted (%s)"):format(
		tostring(m[1]._l), tostring(m[1]._r), tostring(m[1]._vc[2])))
	Pick("rangeLookMarchTint", nil)
	Pick("rangeLookMarchArt", nil)
	Pick("rangeLookYou", "halo")
	local ring, echo = F.haloRing, F.haloEcho
	local pulse = ring.motions and ring.motions.pulse
	if pulse then pulse.Play = function() plays.pulse = true end end
	RL.Wake()
	Run(0.3)
	local sz = sizeOf[ring]
	Check(A(F.halo) > 0.5 and A(m[1]) == 0 and ring._tex == 1000 + #"charactercreate-ring-select",
		("Halo: lit at your feet, March gone (%.2f, %s)"):format(A(F.halo), tostring(ring._tex)))
	Check(sz and sz[1] > 110 and math.abs(sz[2] / sz[1] - 0.4) < 0.01,
		("Halo: flat (height 0.4 of width), wider two steps out (%s x %s)"):format(tostring(sz and sz[1]), tostring(sz and sz[2])))
	Check(pulse ~= nil and plays.pulse == true, "Halo: the bright ring's pulse plays while out of range")
	Pick("rangeLookHaloArt", "ping")
	local echoGroup = echo.motions and echo.motions.echo
	if echoGroup then echoGroup.Play = function() plays.echo = true end end
	RL.Wake()
	Run(0.3)
	Check(echo._tex == "Interface\\Minimap\\UI-Minimap-Ping-Expand" and echo:IsShown() and plays.echo == true,
		("Halo ping: an echo of the minimap ping rippling out (%s, shown %s)"):format(tostring(echo._tex), tostring(echo:IsShown())))
	-- Spin (2026-12-10, the user: "can the rings under you rotate?"): the
	-- spinner turns inside its box (its coords, the box still flat), its own
	-- frame's OnUpdate set only while it turns, no pulse; an even ring doesn't.
	Pick("rangeLookHaloArt", "spinner")
	local spinArt = ns.RangeLookGameArt("spinner")
	plays.pulse = nil
	if ring.motions and ring.motions.pulse then ring.motions.pulse.Play = function() plays.pulse = true end end
	RL.Wake()
	Run(0.3)
	local spinTurn = F.haloSpin:GetScript("OnUpdate")
	Check(spinTurn ~= nil and plays.pulse == nil, ("Halo spinner, Spin on: its turn running, no pulse (turn %s, pulse %s)"):format(
		tostring(spinTurn ~= nil), tostring(plays.pulse)))
	local l0 = ring._l
	if spinTurn then spinTurn(F.haloSpin, 0.5) end
	local midU = spinArt and (spinArt.l + spinArt.r) / 2
	Check(spinTurn ~= nil and ring._l ~= l0 and midU and math.abs(ring._l - midU) <= math.abs(spinArt.r - spinArt.l),
		("Halo spinner: half a second turns its coords round the art's middle (%s to %s, middle %s)"):format(
		tostring(l0), tostring(ring._l), tostring(midU)))
	local sz2 = sizeOf[ring]
	Check(sz2 and math.abs(sz2[2] / sz2[1] - 0.4) < 0.01, "Halo spinner: its box still flat as it turns")
	Pick("rangeLookHaloSpin", false)
	Check(F.haloSpin:GetScript("OnUpdate") == nil and plays.pulse == true and spinArt and ring._l == spinArt.l,
		("Halo spinner, Spin off: no turn, it pulses, its art back square (%s)"):format(tostring(ring._l)))
	Pick("rangeLookHaloSpin", nil)
	Pick("rangeLookHaloArt", "select")
	Check(F.haloSpin:GetScript("OnUpdate") == nil, "Halo's bright ring (even round): no turn")
	Check(not echo:IsShown(), "Halo back to the bright ring: no echo")
	Pick("rangeLookHaloArt", nil)
	Pick("rangeLookYou", "trail:chevrons")
	Check(A(F.halo) == 0 and A(m[1]) == 0, "trail back: March and Halo gone")
	for t, sz2 in pairs(saved) do if sz2[5] then t.SetSize = sz2[5] end end
	C_Texture.GetAtlasInfo = atlasKept -- luacheck: ignore 122
	for t, m in pairs(saved) do t.SetTexture, t.SetTexCoord, t.SetVertexColor, t.SetPoint = m[1], m[2], m[3], m[4] end
	collectgarbage("collect") -- (its own garbage out of the way of the garbage checks below)
end

-- One step: Fireball reaches, Frostbolt doesn't.
answer[133] = true
Run(1)
s = RH.State()
Check(s.steps == 1, "one step out (" .. tostring(s.steps) .. ")")
Check(Count(F.pips) == 1, "trail: one mark")

-- In range: everything goes, the brackets flash as they shut (st.flash: only
-- theirs since the edge flash went, 2026-12-05).
answer[116] = true
Run(0.15)
local st = RL.State()
Check(st.flash > 0 and A(F.corners[1]) > 0, ("coming into range: the brackets' shut flash plays (%.2f s left)"):format(st.flash))
Run(1.5)
Check(Count(F.pips) == 0 and A(F.corners[1]) == 0, "in range: trail and brackets gone")
Check(not VigShown(), "in range: the vignette's pieces hidden")
Check(RL.State().flash == 0 and A(F.ringYou) == 0, "the flash over, no ring (the ripple not picked)")

-- Spell icon (its own choice since 2026-12-03, the user): the mark up, the
-- trail gone. (The Mark choice gone 2026-12-05: the mark shows only as this.)
answer[116], answer[133] = false, false
Set("rangeLookSpell", true)
Run(1.5)
Check(ns.db.rangeLookYou == "spell" and not RL.On("rangeLookMark") and RH.State().out and A(RH.mark) > 0.5
	and Count(F.pips) == 0, "Spell icon picked: the mark up as the spell's icon, no trail")
Check(ns.RangeMarkShape and ns.RangeMarkShape() == "icon", "Spell icon picked: drawn as the icon ("
	.. tostring(ns.RangeMarkShape and ns.RangeMarkShape()) .. ")")
Set("rangeLookSpell", false)
Run(1)
Check(ns.db.rangeLookYou == "none" and A(RH.mark) == 0, "Spell icon off: no mark")
-- (A trail of chevrons, the Mark's place: the mark stays hidden.)
Set("rangeLookTrail", true, "chevrons")
Run(1)
Check(A(RH.mark) == 0 and Count(F.pips) == 2, "Trail of chevrons picked: the mark hidden, the chevrons up")
Set("rangeLookTrail", true, "dots")

-- A place set to None: nothing of it. (Its tab's switch till the tabs went, 2026-12-11.)
local plateWas = ns.db.rangeLookPlate
ns.db.rangeLookPlate = "none"
Run(0.5)
Check(not F.plate:IsShown(), "Nameplate row set to None: nothing on the plate")
ns.db.rangeLookPlate = plateWas
Run(0.5)
Check(F.plate:IsShown(), "Nameplate row's look picked again: back")

-- No plate: the nameplate looks skip, the rest go on.
hasPlate = false
ns.RangeLooksRefresh()
Run(0.5)
Check(not F.plate:IsShown() and Count(F.pips) == 2, "no plate: nameplate looks skip, the trail stays")
hasPlate = true

-- The camera, one at a time: breathes out a step out of range, back in
-- range; then leans and puts your settings back.
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge = "none", "none", "none"
Set("rangeLookBreathe", true)
Check(not RL.On("rangeLookLean"), "Camera: breathes picked, so no lean")
ns.RangeLooksRefresh()
Run(1.5)
Check(zoom > 0, "breathes: eased back (" .. zoom .. ")")
answer[116] = true
Run(1.5)
Check(zoom == 0, "in range: the camera back in (" .. zoom .. ")")
answer[116] = false
Set("rangeLookLean", true)
Run(1.5)
Check(zoom == 0 and cvars.test_cameraTargetFocusEnemyEnable == "1"
	and tonumber(cvars.test_cameraTargetFocusEnemyStrengthYaw) > 0.4,
	"leans: the game's enemy focus up, no breathing (" .. tostring(cvars.test_cameraTargetFocusEnemyStrengthYaw) .. ")")
answer[116] = true
Run(1.5)
Check(tonumber(cvars.test_cameraTargetFocusEnemyStrengthYaw) == 0, "in range: the lean eased off")
Set("rangeLookLean", false)
Run(0.5)
Check(cvars.test_cameraTargetFocusEnemyEnable == "0" and cvars.test_cameraTargetFocusEnemyStrengthYaw == "0.7"
	and cvars.test_cameraTargetFocusEnemyStrengthPitch == "0.3", "lean off: your settings back")

-- Each look's own style (Range Look Style, Tools/range-looks-style-plan.md):
-- a setting changed changes its look; its defaults are today's. (Most marks
-- 3 since 2026-12-12, dots and chevrons.)
Check(ns.DEFAULTS.rangeLookTrailMost == 3 and ns.DEFAULTS.rangeLookTrailSpacing == 18
	and ns.DEFAULTS.rangeLookBracketsCorner == 12
	and ns.DEFAULTS.rangeLookTrailOwn == false and ns.DEFAULTS.rangeLookLetterboxOwn == true,
	"each look's style starts as today's look")
answer[116], answer[133] = false, false
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge, ns.db.rangeLookCamera = "trail:dots", "brackets", "none", "none"
ns.RangeLooksRefresh()
-- (Style's pages work with Enable Style and the page on, as every Style page.)
ns.db.styleGeneral, ns.db.rangeHintStyle = true, true
Run(1.5)
Check(Count(F.pips) == 2, "two steps out, Most marks 4: two marks")
-- (As it starts: stand-in steps, 4 out then 1 out, so Most marks is what
-- stops it at three; both shapes.)
ns.db.rangeLookTrailMost = nil
RH.Fake(false)
for _, shape in ipairs({ "trail:dots", "trail:chevrons" }) do
	ns.db.rangeLookYou = shape
	RH.FakeSteps(4, 4)
	ns.RangeLooksRefresh()
	Run(1.5)
	Check(Count(F.pips) == 3, ("Most marks as it starts, %s, four steps out: three marks (%d)"):format(shape, Count(F.pips)))
	RH.FakeSteps(1, 4)
	Run(1.5)
	Check(Count(F.pips) == 1, ("%s, one step out: one mark (%d)"):format(shape, Count(F.pips)))
end
RH.FakeSteps(nil)
RH.Fake(nil)
ns.db.rangeLookYou = "trail:dots"
ns.db.rangeLookTrailMost = 4
ns.RangeLooksRefresh()
local vr, vg, vb
F.pips[1].SetVertexColor = function(_, r2, g2, b2) vr, vg, vb = r2, g2, b2 end
ns.db.rangeLookTrailOwn, ns.db.rangeLookTrailR, ns.db.rangeLookTrailG, ns.db.rangeLookTrailB = true, 0.1, 0.2, 0.3
Run(0.3)
Check(vr == 0.1 and vg == 0.2 and vb == 0.3, "its own color: " .. tostring(vr) .. "," .. tostring(vg) .. "," .. tostring(vb))
ns.db.rangeLookTrailOwn = nil
local cornerW
F.corners[1].SetSize = function(_, w) cornerW = w end
ns.db.rangeLookBracketsCorner = 20
Run(0.3)
Check(cornerW == 20, "brackets' Corner 20: arms 20 long (" .. tostring(cornerW) .. ")")
ns.db.rangeLookBracketsCorner = nil
-- Range Hint Style's switch off: every look's style back to its start.
ns.db.rangeHintStyle = false
Run(0.3)
Check(ns.RangeLookStyle("Trail", "Most") == 3, "Range Hint Style off: its settings read as they start ("
	.. tostring(ns.RangeLookStyle("Trail", "Most")) .. ")")
ns.db.rangeHintStyle = true
ns.RangeLooksRefresh()
-- The vignette's style (new 2026-12-05): its own black to start with, Reach
-- 0.35, Strength 0.6; two steps out its pieces as dark as Strength through
-- ns.VignetteAlpha (Tint's), lighter at a lower Strength; Own off, the mark's color.
Check(ns.DEFAULTS.rangeLookVignetteOwn == true and ns.DEFAULTS.rangeLookVignetteR == 0
	and ns.DEFAULTS.rangeLookVignetteG == 0 and ns.DEFAULTS.rangeLookVignetteB == 0
	and ns.DEFAULTS.rangeLookVignetteReach == 0.35 and ns.DEFAULTS.rangeLookVignetteStrength == 0.6
	and ns.DEFAULTS.rangeLookVignetteFade == 0.2, "the vignette starts black, Reach 0.35, Strength 0.6, Fade 0.2")
ns.db.rangeLookEdge = "vignette"
ns.RangeLooksRefresh()
Run(0.6)
do
	local want = ns.VignetteAlpha(0.6)
	local top = F.vignette.topLeft
	Check(math.abs(VigA() - want) < 0.01 and top._r == 0 and top._g == 0 and top._b == 0,
		("vignette two steps out: black, as dark as Strength 0.6 (%.2f, want %.2f)"):format(VigA(), want))
	ns.db.rangeLookVignetteStrength = 0.2
	ns.RangeLooksRefresh()
	Run(0.1)
	Check(math.abs(VigA() - ns.VignetteAlpha(0.2)) < 0.01, ("Strength 0.2: lighter (%.2f)"):format(VigA()))
	ns.db.rangeLookVignetteStrength, ns.db.rangeLookVignetteOwn = nil, false
	ns.RangeLooksRefresh()
	Run(0.1)
	local mr, mg, mb = ns.RangeHintMarkColor(RH.Live and RH.Live() and RH.Live().spell)
	Check(top._r == mr and top._g == mg and top._b == mb, ("Own off: the mark's color (%s,%s,%s)"):format(
		tostring(top._r), tostring(top._g), tostring(top._b)))
	ns.db.rangeLookVignetteOwn = nil
end
ns.db.rangeLookEdge = "none"
ns.RangeLooksRefresh()
Run(0.3)

-- Letterbox's Feather: a soft edge inside each bar; 0 (as it starts) none.
Check(ns.DEFAULTS.rangeLookLetterboxFeather == 0 and ns.DEFAULTS.rangeLookBreatheSpeed == 0,
	"Feather and Speed start at none and the game's")
ns.db.rangeLookEdge = "letterbox"
ns.RangeLooksRefresh()
Run(0.6)
Check(A(F.barTop) > 0.5 and not F.featherTop:IsShown(), "letterbox, Feather 0: hard bars, no feather")
ns.db.rangeLookLetterboxFeather = 20
Run(0.3)
Check(F.featherTop:IsShown() and F.featherBottom:IsShown(), "Feather 20: a soft edge inside each bar")
-- (Own color off: the mark's color since 2026-12-05, as its tip says; it drew black.)
do
	local bc = {}
	F.barTop.SetColorTexture = function(_, r2, g2, b2) bc[1], bc[2], bc[3] = r2, g2, b2 end
	ns.db.rangeLookLetterboxOwn = false
	ns.RangeLooksRefresh()
	Run(0.1)
	local mr, mg, mb = ns.RangeHintMarkColor(RH.Live and RH.Live() and RH.Live().spell)
	Check(bc[1] == mr and bc[2] == mg and bc[3] == mb and (mr + mg + mb) > 0,
		("letterbox, Own off: the bars in the mark's color, not black (%s,%s,%s)"):format(tostring(bc[1]), tostring(bc[2]),
		tostring(bc[3])))
	ns.db.rangeLookLetterboxOwn = nil
	F.barTop.SetColorTexture = nil
end
-- From CineMode's own bars' inner edge while they're up (the user,
-- 2026-12-05: under them, the squeeze's start was hidden), from the screen's
-- edge with them down.
do
	local hTop, hBottom
	F.barTop.SetHeight = function(_, v) hTop = v end
	F.barBottom.SetHeight = function(_, v) hBottom = v end
	local lbWas, coverWas = ns.letterbox, ns.letterboxCover
	local shown = true
	ns.letterbox = { IsShown = function() return shown end }
	ns.letterboxCover = { top = 40, bottom = 30 }
	ns.RangeLooksRefresh()
	Run(0.3)
	local withTop, withBottom = hTop, hBottom
	shown = false
	ns.RangeLooksKick()
	Run(0.1)
	local bareTop, bareBottom = hTop, hBottom
	Check(withTop and bareTop and bareTop > 0.5 and math.abs(withTop - 40 - bareTop) < 0.01
		and math.abs(withBottom - 30 - bareBottom) < 0.01,
		("letterbox: from CineMode's bars' inner edge while up (top %s, bottom %s), from the screen's edge without (%s, %s)"):format(
		tostring(withTop), tostring(withBottom), tostring(bareTop), tostring(bareBottom)))
	ns.letterbox, ns.letterboxCover = lbWas, coverWas
	F.barTop.SetHeight, F.barBottom.SetHeight = nil, nil
end
ns.db.rangeLookLetterboxFeather, ns.db.rangeLookEdge = nil, "none"
-- Camera breathes' Speed: the game's zoom speed held at it while it moves.
ns.db.rangeLookCamera, ns.db.rangeLookBreatheSpeed = "breathe", 5
cvars.cameraZoomSpeed = "20"
answer[116], answer[133] = false, false
ns.RangeLooksRefresh()
Run(0.5)
Check(zoom > 0 and tonumber(cvars.cameraZoomSpeed) == 5, "breathes at Speed 5: the zoom speed 5 while it moves ("
	.. tostring(cvars.cameraZoomSpeed) .. ")")
answer[116] = true
Run(0.5)
Check(zoom == 0, "back in range: back to your zoom")
ns.db.rangeLookCamera, ns.db.rangeLookBreatheSpeed = "none", nil
answer[116] = false
Run(0.3)

-- Click line (the user 2026-12-02): a mouse press, then the target changes
-- within half a second: the line from the press to you, held, then gone. No
-- press (Tab): no line. None picked: no line. Its own setting names apart
-- from its list's. (A list since 2026-12-05, None, Tracer, Bolt, Lightning:
-- the tick and its Shape gone, the Streak and Comet with their 12 sprites.)
Check(ns.DEFAULTS.rangeLookClick == "none" and ns.DEFAULTS.rangeLookClickLine == nil
	and ns.DEFAULTS.rangeLookClickShape == nil and ns.DEFAULTS.rangeLookClickSpeed == 0.35,
	"Click's line starts None, 0.35 s a screen height; no line tick or Shape left")
Check(F.clickDots == nil and RL.Rig().clickDots == nil, "no sprites left (the streak's 12)")
Track(F.clickRing)
-- The line's parts: each beam piece's glow and core, its head, the bolt's
-- rays, the landing's flash and ring. Lit(): pieces whose core shows.
local beamParts = {}
for _, seg in ipairs(F.clickBeams) do
	Track(seg.glow)
	Track(seg.core)
	beamParts[#beamParts + 1] = seg.glow
	beamParts[#beamParts + 1] = seg.core
end
for _, t in ipairs({ F.clickHead, F.clickRays[1], F.clickRays[2], F.clickFlash, F.clickHit }) do
	Track(t)
	beamParts[#beamParts + 1] = t
end
local function Lit(least)
	local n = 0
	for _, seg in ipairs(F.clickBeams) do if A(seg.core) > (least or 0.3) then n = n + 1 end end
	return n
end
local function BeamLeft() local n = 0 for _, t in ipairs(beamParts) do if A(t) > 0 then n = n + 1 end end return n end
-- (The stand-ins' frames: places to measure from.)
F.you.GetCenter = function() return 600, 200 end
F.you.GetEffectiveScale = function() return 1 end
F.clickLayer.GetEffectiveScale = function() return 1 end
F.clickLayer.GetLeft = function() return 0 end
F.clickLayer.GetBottom = function() return 0 end
-- (The line's Speed is seconds a screen height since 2026-12-12: the screen
-- as tall as this click's way, 900, 700 to 600, 200, so it flies it in Speed.)
F.clickLayer.GetHeight = function() return math.sqrt(300 ^ 2 + 500 ^ 2) end
GetCursorPosition = function() return 900, 700 end -- luacheck: ignore 121
ns.db.rangeLookClick = "tracer"
ns.RangeLooksRefresh()
local clock2 = 500
GetTime = function() return clock2 end -- luacheck: ignore 121
Advance = function(dt) clock2 = clock2 + dt end
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
clock2 = clock2 + 0.1
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(ns.rangeClickProbe.drawn == true, "a click, then the target: the line drawn ("
	.. tostring(ns.rangeClickProbe.downAge) .. " s after the press)")
-- (Its far end follows your turning, Wind Guide's way: you turn left, it slides right.)
local facing = 1.0
GetPlayerFacing = function() return facing end -- luacheck: ignore 121
F.clickLayer.GetWidth = function() return 1920 end
-- (Read off the ring, at the far end: on for this. Its tick off, it isn't
-- placed at all since 2026-12-03.)
ns.db.rangeLookClickRing = true
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
Run(1.5) -- (the click above landed and gone: this one's the first line, F.clickRing, not a second's)
RL.Click(900, 700)
local where = {}
F.clickRing.SetPoint = function(_, _, _, _, x) where.x = x end
Run(0.05)
local before = where.x
facing = 1.2
Run(0.05)
Check(before and where.x and where.x > before + 20, ("turning left: the far end slides right (%s to %s)"):format(
	tostring(before), tostring(where.x)))
ns.db.rangeLookClickRing = nil
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
Run(0.1)
Check(Lit() >= 4, "the tracer on its way: its beam's pieces lit mid-flight (" .. Lit() .. " of 6)")
Run(0.8) -- (its landing after it since 2026-12-11: 0.35 + 0.45 s)
Check(Lit(0) == 0 and RL.ClickState() == nil, "gone once its tail reaches you and it's landed (0.35 s, tail 0.35, landing 0.45)")
-- Tab: no press just before.
clock2 = clock2 + 5
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(not ns.rangeClickProbe.drawn and RL.ClickState() == nil, "Tab (no press just before): no line")
-- Only a live target you can attack (the user, 2026-12-03: "click line is
-- working on dead targets"): a dead mob's plate clicked, or a friend, no line.
for _, case in ipairs({ { "dead", "a dead mob clicked", "target dead" },
	{ "friend", "a friend clicked", "not an enemy" } }) do
	clock2 = clock2 + 5
	target.exists = false
	wow.Fire("PLAYER_TARGET_CHANGED")
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.1
	target.exists, target[case[1]] = true, true
	wow.Fire("PLAYER_TARGET_CHANGED")
	Check(not ns.rangeClickProbe.drawn and RL.ClickState() == nil and ns.rangeClickProbe.whyNot == case[3],
		("%s: no line (%s)"):format(case[2], tostring(ns.rangeClickProbe.whyNot)))
	target[case[1]] = nil
end
-- And the live enemy clicked again: drawn (the gate let go).
clock2 = clock2 + 5
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
clock2 = clock2 + 0.1
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(ns.rangeClickProbe.drawn == true and ns.rangeClickProbe.whyNot == false, "a live enemy clicked again: the line drawn")
Run(1.5)
-- The enemy you already have, clicked again (the user, 2026-12-04: "each time
-- you click an enemy"): no target change; the press on your target, the
-- button up quickly and in place, draws it. Held (turning the camera), moved,
-- off the target, or a friend: no line. A new target's click: one line, not two.
do
	local onTarget = true
	local realUnitIsUnit = UnitIsUnit
	UnitIsUnit = function(a, b) -- luacheck: ignore 121
		if a == "mouseover" and b == "target" then return onTarget end
		return realUnitIsUnit(a, b)
	end
	local cx, cy = 900, 700
	GetCursorPosition = function() return cx, cy end -- luacheck: ignore 121
	local function Press(hold, dx, button)
		button = button or "LeftButton"
		clock2 = clock2 + 5
		cx, cy = 900, 700
		wow.Fire("GLOBAL_MOUSE_DOWN", button)
		clock2 = clock2 + hold
		cx = cx + (dx or 0)
		wow.Fire("GLOBAL_MOUSE_UP", button)
		local drawn = ns.rangeReclickProbe.drawn == true and RL.ClickState() ~= nil
		Run(1.5)
		return drawn
	end
	Check(Press(0.15), "your target clicked again: the line drawn (" .. tostring(ns.rangeReclickProbe.upAge) .. " s)")
	Check(Press(0.15, 0, "RightButton"), "right-clicked again: the line drawn")
	Check(Press(0.15) and Press(0.15), "and again each click")
	Check(not Press(0.9), "held to turn the camera (0.9 s): no line")
	Check(not Press(0.15, 40), "the mouse moved 40 px while down: no line")
	onTarget = false
	Check(not Press(0.15), "a press off your target: no line")
	onTarget = true
	target.friend = true
	Check(not Press(0.15) and ns.rangeReclickProbe.whyNot == "not an enemy", "a friend clicked again: no line")
	target.friend = nil
	-- (A secret answer at the press: no line.)
	local realSecret = issecretvalue
	issecretvalue = function(v) return v == true end -- luacheck: ignore 121
	clock2 = clock2 + 5
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	issecretvalue = realSecret -- luacheck: ignore 121
	clock2 = clock2 + 0.15
	wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
	Check(RL.ClickState() == nil, "mouse on target secret at the press: no line")
	Run(1.5)
	-- A new target's click: the target change draws it, the button up adds none.
	onTarget = false
	clock2 = clock2 + 5
	target.exists = false
	wow.Fire("PLAYER_TARGET_CHANGED")
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.06
	target.exists, onTarget = true, true
	wow.Fire("PLAYER_TARGET_CHANGED")
	local first = RL.ClickState()
	ns.rangeReclickProbe.drawn = false
	clock2 = clock2 + 0.05
	wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
	Check(first ~= nil and RL.ClickState() == first and not ns.rangeReclickProbe.drawn,
		"a new target clicked: one line (the button up adds none)")
	Run(1.5)
	-- Clicked out of range, then the target cleared mid-flight (the user,
	-- 2026-12-04: "if i click and untarget the unit the ring color goes from the
	-- out of range color to the in range color"): the ring and line keep their
	-- out of range color.
	ns.db.rangeLookClickRing, ns.db.rangeLookClickRingLength = true, 1
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	local ringC, dotC = {}, {}
	F.clickRing.SetVertexColor = function(_, r2, g2, b2) ringC[1], ringC[2], ringC[3] = r2, g2, b2 end
	-- (The line's color: its first beam piece's glow, the tracer's.)
	F.clickBeams[1].glow.SetVertexColor = function(_, r2, g2, b2) dotC[1], dotC[2], dotC[3] = r2, g2, b2 end
	answer[133], answer[116], answer[2136] = false, false, false
	onTarget = true
	Run(0.3)
	Check(RH.State().out, "set up: your target out of range")
	clock2 = clock2 + 5
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.1
	wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
	Run(0.1)
	local outR, outG, outB = ringC[1], ringC[2], ringC[3]
	local outDot = dotC[1]
	Check(outR and math.abs(outR - ns.DEFAULTS.rangeLookClickRingInR) > 0.05, ("clicked out of range: the ring in its out of range color (%s)"):format(tostring(outR)))
	Target(false)
	Run(0.1)
	Check(RL.ClickState() ~= nil and A(F.clickRing) > 0, "the target cleared: the ring still fading")
	Check(outDot and ringC[1] == outR and ringC[2] == outG and ringC[3] == outB and dotC[1] == outDot,
		("the target cleared: the ring and line keep their color (ring %s to %s)"):format(tostring(outR), tostring(ringC[1])))
	Run(1.5)
	-- (In range, cleared: the In range color kept.)
	answer[133], answer[116], answer[2136] = true, true, true
	clock2 = clock2 + 5 -- (no press just before: not a click)
	Target(true)
	Run(0.3)
	clock2 = clock2 + 5
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.1
	wow.Fire("GLOBAL_MOUSE_UP", "LeftButton")
	Run(0.1)
	local inR = ringC[1]
	Target(false)
	Run(0.1)
	Check(inR and math.abs(inR - ns.DEFAULTS.rangeLookClickRingInR) < 0.01 and ringC[1] == inR,
		("in range, then cleared: the In range color kept (%s to %s)"):format(tostring(inR), tostring(ringC[1])))
	Run(1.5)
	ns.db.rangeLookClickRing, ns.db.rangeLookClickRingLength = nil, nil
	F.clickRing.SetVertexColor, F.clickBeams[1].glow.SetVertexColor = nil, nil
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	clock2 = clock2 + 5
	Target(true)
	Run(0.3)
	UnitIsUnit = realUnitIsUnit -- luacheck: ignore 121
	GetCursorPosition = function() return 900, 700 end -- luacheck: ignore 121
end
-- Its own tab (the fifth, 2026-12-03): that tab off, no line; its Test draws
-- one pretend click, only with the tick and tab on.
-- (Its row set to None since the tabs went, 2026-12-11: the line none, the ring off.)
local clickWas, ringWas = ns.db.rangeLookClick, ns.db.rangeLookClickRing
ns.db.rangeLookClick, ns.db.rangeLookClickRing = "none", false
Check(not RL.On("rangeLookClickLine"), "Click row set to None: the look off")
clock2 = clock2 + 5
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
clock2 = clock2 + 0.1
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(RL.ClickState() == nil, "Click row set to None: a click draws no line")
Check(RL.ClickTest() == false and RL.ClickState() == nil, "Click row set to None: its Test draws nothing")
ns.db.rangeLookClick, ns.db.rangeLookClickRing = clickWas, ringWas
Check(RL.On("rangeLookClickLine"), "Click row's line picked again: the look on")
-- (Its Test never measures the target's nameplate: the game refuses it,
-- rule forever.plate.region-restricted, run q9c83. A plate that throws as
-- the game's does, up for the target.)
local restricted = CreateFrame("Frame")
local function Refuse() error("Can't measure restricted regions") end
restricted.GetCenter, restricted.GetPoint, restricted.GetRect, restricted.GetLeft = Refuse, Refuse, Refuse, Refuse
restricted.IsVisible = function() return true end
local keptPlateFor = C_NamePlate and C_NamePlate.GetNamePlateForUnit
C_NamePlate = C_NamePlate or {} -- luacheck: ignore 121
C_NamePlate.GetNamePlateForUnit = function(unit) if unit == "target" then return restricted end end -- luacheck: ignore 122
local okTest, drew = pcall(RL.ClickTest)
C_NamePlate.GetNamePlateForUnit = keptPlateFor -- luacheck: ignore 122
Check(okTest and drew == true and RL.ClickState() ~= nil, "its Test: one pretend click drawn, the plate never measured ("
	.. tostring(okTest and drew or drew) .. ")")
Run(1.5)
Check(RL.ClickState() == nil, "the Test's line gone by itself")
-- Click ring and Line apart (the user, 2026-12-03: "some people just wanting
-- a click but not maybe a line"; the line a list since 2026-12-05): each
-- alone, both off.
local function ClickNow()
	clock2 = clock2 + 5
	target.exists = false
	wow.Fire("PLAYER_TARGET_CHANGED")
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.1
	target.exists = true
	wow.Fire("PLAYER_TARGET_CHANGED")
end
-- (Its Look on Ring since 2026-12-12: the ring alone, its style's Show off or not.)
ns.db.rangeLookClick, ns.db.rangeLookClickRing = "ring", false
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
Check(ns.rangeClickProbe.drawn == true, "Click ring alone: a click is taken")
Run(0.05)
Check(A(F.clickRing) > 0.1 and Lit(0) == 0, ("Click's Look on Ring: the ring, no line (ring %.2f, %d pieces)"):format(
	A(F.clickRing), Lit(0)))
Run(1.5)
Check(RL.ClickState() == nil and A(F.clickRing) == 0, "Click ring alone: gone by itself")
-- Click ring's own style (the user, 2026-12-03: "didnt we separate?"): its
-- Length, Size and color its own, the line's style not read for it.
Check(ns.DEFAULTS.rangeLookClickRingLength == 0.175 and ns.DEFAULTS.rangeLookClickRingSize == 1
	and ns.DEFAULTS.rangeLookClickRingOwn == false and ns.DEFAULTS.rangeLookClickRing == true,
	"Click ring's own style keys, starting as the line's was (0.175 s = half its 0.35 s), its Show on")
local ringW
local keptRingSize = F.clickRing.SetSize
F.clickRing.SetSize = function(self, w, h) ringW = w return keptRingSize(self, w, h) end
ns.db.rangeLookClickRingLength, ns.db.rangeLookClickRingSize, ns.db.rangeLookClickSize = 0.6, 2, 0.5
ns.db.rangeLookClickSpeed = 0.2
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
Run(0.4)
Check(A(F.clickRing) > 0.05, ("Click ring: its own Length (0.6 s), still on at 0.4 s with the line's Speed 0.2 (%.2f)")
	:format(A(F.clickRing)))
Check(ringW and ringW > 40, ("Click ring: its own Size (200%%), not the line's 50%% (%s px)"):format(tostring(ringW)))
Run(1.5)
Check(RL.ClickState() == nil and A(F.clickRing) == 0, "Click ring: gone after its Length")
ns.db.rangeLookClickRingLength, ns.db.rangeLookClickRingSize, ns.db.rangeLookClickSize = nil, nil, nil
ns.db.rangeLookClickSpeed = nil
F.clickRing.SetSize = keptRingSize
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ns.db.rangeLookClick, ns.db.rangeLookClickRing = "tracer", false
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
Run(0.1)
Check(A(F.clickRing) == 0 and Lit() >= 1, ("Line alone: the line, no ring (ring %.2f, %d pieces)"):format(
	A(F.clickRing), Lit()))
Run(1.5)
-- (On by itself with a line, the user 2026-12-12: "it should just be on and
-- they can turn it off in style"; its Show off with the style page off: on.)
do
	local pageWas = ns.db.rangeHintStyle
	ns.db.rangeLookClickRing = nil
	Check(RL.On("rangeLookClickRing") and RL.On("rangeLookClickLine"), "a line picked: its ring on by itself")
	ns.db.rangeLookClickRing = false
	ns.db.rangeHintStyle = true
	Check(not RL.On("rangeLookClickRing"), "its Show off on Click's style: no ring")
	ns.db.rangeHintStyle = false
	Check(RL.On("rangeLookClickRing"), "Range Look Style's page off: the ring as it starts, on")
	ns.db.rangeHintStyle = pageWas
	ns.db.rangeLookClick = "none"
	Check(not RL.On("rangeLookClickRing") and not RL.On("rangeLookClickLine"), "Look None: no ring, no line")
	ns.db.rangeLookClick = "tracer"
end
-- Click's own When and range (the user, 2026-12-12: "range vision Click needs
-- an option for when"): the answer at the click, of Click's own spell.
do
	local COLOR = {}
	local keptColor = F.clickRing.SetVertexColor
	F.clickRing.SetVertexColor = function(_, r2, g2, b2) COLOR[1], COLOR[2], COLOR[3] = r2, g2, b2 end
	local function InColor() return COLOR[1] and math.abs(COLOR[1] - ns.DEFAULTS.rangeLookClickRingInR) < 0.01
		and math.abs(COLOR[3] - ns.DEFAULTS.rangeLookClickRingInB) < 0.01 end
	ns.db.rangeLookClick, ns.db.rangeLookClickRing, ns.db.rangeLookClickRingLength = "ring", nil, 1
	local keptWhen, keptYou = ns.db.rangePlaceWhenYou, ns.db[ns.RangeHintSpellKey("You")]
	ns.RangeHintPickSpell(116, "Click")
	ns.RangeHintPickSpell(2136, "You")
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	-- { When, Click's answer, drawn?, in range color? }
	for _, case in ipairs({ { nil, false, true, false }, { nil, true, true, true }, { "any", false, true, false },
		{ "out", false, true, false }, { "out", true, false }, { "in", true, true, true }, { "in", false, false } }) do
		ns.db.rangePlaceWhenClick = case[1]
		answer[116], answer[2136] = case[2], not case[2] -- (Under you's the other way: it must not matter)
		COLOR[1] = nil
		ClickNow()
		Run(0.1)
		local drawn = ns.rangeClickProbe.drawn == true and RL.ClickState() ~= nil
		Check(drawn == case[3] and (not drawn or InColor() == case[4]), ("Click's When %s, %s: %s (drawn %s, its color %s)"):format(
			tostring(case[1]), case[2] and "in range" or "out of range", case[3] and "plays" or "nothing", tostring(drawn),
			COLOR[1] and (InColor() and "in range" or "out of range") or "none"))
		Run(1.5)
	end
	-- (The bug this fixed, 2026-12-12: Under you's When on While in turned the
	-- click's colors over. Its color read Under you's row.)
	for _, when in ipairs({ "out", "in", "arrive", "leave" }) do
		ns.db.rangePlaceWhenYou, ns.db.rangePlaceWhenClick = when, nil
		local good = true
		for _, isIn in ipairs({ true, false }) do
			answer[116], answer[2136] = isIn, isIn
			ClickNow()
			Run(0.1)
			if InColor() ~= isIn then good = false end
			Run(1.5)
		end
		Check(good, "Under you's When on " .. when .. ": the click's color still right, in range and out")
	end
	ns.db.rangePlaceWhenYou = keptWhen
	-- No answer as the target changes: asked again a few times, then given up.
	-- (Its own timers, run by hand.)
	local keptAfter, due = C_Timer.After, {}
	C_Timer.After = function(_, fn) due[#due + 1] = fn end -- luacheck: ignore 122
	local function Timers() local list = due due = {} for _, fn in ipairs(list) do fn() end return #list end
	answer[116], answer[2136] = nil, nil
	ns.db.rangePlaceWhenClick = "out"
	ClickNow()
	Check(not ns.rangeClickProbe.drawn and RL.ClickState() == nil, "While out, no answer yet: nothing drawn yet")
	Timers()
	Check(not ns.rangeClickProbe.drawn, "While out, still none: still nothing")
	answer[116] = false
	Timers()
	Check(ns.rangeClickProbe.drawn == true and RL.ClickState() ~= nil and ns.rangeClickProbe.asks == 3,
		("While out, the answer out of range 2 asks later: drawn then (%s asks)"):format(tostring(ns.rangeClickProbe.asks)))
	Run(1.5)
	answer[116] = nil
	ClickNow()
	answer[116] = true
	Timers()
	Check(not ns.rangeClickProbe.drawn and RL.ClickState() == nil, "While out, the late answer in range: nothing")
	answer[116] = nil
	ClickNow()
	local rounds = 0
	while rounds < 20 and Timers() > 0 do rounds = rounds + 1 end
	Check(rounds < 20 and ns.rangeClickProbe.asks == 6 and RL.ClickState() == nil,
		("never an answer: given up after %s asks, nothing drawn"):format(tostring(ns.rangeClickProbe.asks)))
	-- (The target gone before the answer: nothing, whatever comes.)
	ClickNow()
	target.exists = false
	answer[116] = false
	Timers()
	Check(RL.ClickState() == nil, "the target cleared before the answer: nothing")
	answer[116] = nil
	ns.db.rangePlaceWhenClick = "any"
	ClickNow()
	Run(0.05)
	Check(ns.rangeClickProbe.drawn == true and InColor() == false, "Every click, no answer yet: drawn at once, as out of range")
	answer[116] = true
	Timers()
	Run(0.05)
	Check(InColor(), "Every click, the answer a moment later: the color follows")
	C_Timer.After = keptAfter -- luacheck: ignore 122
	Run(1.5)
	-- A friend, a corpse: nothing, whatever the When (the master gate).
	for _, when in ipairs({ "any", "out", "in" }) do
		ns.db.rangePlaceWhenClick = when
		for _, kind in ipairs({ "friend", "dead" }) do
			answer[116] = when ~= "out"
			target[kind] = true
			ClickNow()
			Check(not ns.rangeClickProbe.drawn and RL.ClickState() == nil, ("%s: a %s clicked: nothing"):format(when, kind))
			target[kind] = nil
		end
	end
	-- Only Click on: one range question a click, none between (Under you's was
	-- kept watching for it before).
	local kept = {}
	for _, key in ipairs({ "rangeLookYou", "rangeLookPlate", "rangeLookEdge", "rangeLookCamera", "rangeLookSelfHighlight" }) do
		kept[key] = ns.db[key]
		ns.db[key] = key == "rangeLookSelfHighlight" and false or key ~= "rangeLookSelfHighlight" and "none"
	end
	ns.db.rangePlaceWhenClick = "out"
	answer[116] = false
	ns.RangeHintRefresh()
	ns.RangeLooksRefresh()
	local asked, realAsk = 0, ns.SpellReachesUnit
	ns.SpellReachesUnit = function(...) asked = asked + 1 return realAsk(...) end
	ns.RangeHintRecheck()
	Run(0.5)
	local atRest = asked
	ClickNow()
	Check(atRest == 0 and asked == 1, ("only Click on: no range asked at rest (%d), one a click (%d)"):format(atRest, asked - atRest))
	ns.SpellReachesUnit = realAsk
	Run(1.5)
	-- The Test's walk: a click out and one in, each as Click's When says.
	for _, case in ipairs({ { "any", 2 }, { "out", 1 }, { "in", 1 } }) do
		ns.db.rangePlaceWhenClick = case[1]
		local n, last = 0, nil
		RL.Test(true)
		for _ = 1, 140 do
			clock2 = clock2 + 0.05
			Run(0.05)
			local now2 = RL.ClickState()
			if now2 and now2 ~= last then n = n + 1 end
			last = now2
		end
		RL.Test(false)
		Check(n == case[2], ("the Test, Click's When %s: %d clicks played (%d)"):format(case[1], case[2], n))
		Run(1.5)
	end
	for key, value in pairs(kept) do ns.db[key] = value end
	ns.db.rangePlaceWhenClick, ns.db.rangeLookClickRingLength = nil, nil
	ns.db[ns.RangeHintSpellKey("Click")], ns.db[ns.RangeHintSpellKey("You")] = nil, keptYou
	answer[116], answer[133], answer[2136] = false, false, false
	F.clickRing.SetVertexColor = keptColor
	ns.RangeHintRefresh()
	ns.db.rangeLookClick, ns.db.rangeLookClickRing = "tracer", false
	ns.RangeLooksRefresh()
	Run(0.3)
end
-- (Picked through the look's name, as the Style pages do: Tracer when none
-- was picked, the shape asked for, off back to None.)
do
	ns.db.rangeLookClick = "none"
	local _, v1 = Set("rangeLookClickLine", true)
	local _, v2 = Set("rangeLookClickLine", true, "lightning")
	local _, v3 = Set("rangeLookClickLine", false)
	Check(v1 == "tracer" and v2 == "lightning" and v3 == "none",
		("the line set by its look's name: Tracer to start, a shape asked for, off None (%s, %s, %s)"):format(
		tostring(v1), tostring(v2), tostring(v3)))
end
-- The beam shapes (the user 2026-12-04: the streak "looks really dinky",
-- "build all 3"; only these three since 2026-12-05): a beam of Lines; the
-- bolt's flare rays; the bolt and the lightning land under you with a flash
-- and a ring after their Speed, the tracer doesn't; all of it gone after.
do
	local headX
	local keptHeadPoint = F.clickHead.SetPoint
	F.clickHead.SetPoint = function(_, _, _, _, x) headX = x end
	local headAt = {}
	local hitW
	local keptHitSize = F.clickHit.SetSize
	local hitH
	F.clickHit.SetSize = function(self, w, h) hitW, hitH = w, h return keptHitSize(self, w, h) end
	for _, shape in ipairs({ "tracer", "bolt" }) do
		ns.db.rangeLookClick = shape
		if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
		ClickNow()
		Run(0.15)
		headAt[shape] = headX
		local cores = Lit()
		Check(cores >= 1 and A(F.clickHead) > 0.3,
			("%s: a beam on its way (%d pieces lit, head %.2f)"):format(shape, cores, A(F.clickHead)))
		local rays = A(F.clickRays[1]) > 0.3 and A(F.clickRays[2]) > 0.3
		Check(rays == (shape == "bolt"), ("%s: flare rays on its head only for the bolt (%s)"):format(shape, tostring(rays)))
		Run(0.35) -- (0.5 s: its head at you 0.35 s in, the landing playing)
		-- (Since 2026-12-11 the tracer lands too, smaller: its head went out
		-- at once as it reached you, the user "some dont have a good landing".)
		local lands = A(F.clickHit) > 0.1 and A(F.clickFlash) > 0.1
		headAt[shape .. "Hit"] = hitW
		Check(lands, ("%s: lands under you with a ring and a flash (ring %.2f, flash %.2f)"):format(shape,
			A(F.clickHit), A(F.clickFlash)))
		-- (2026-12-12, the user: the gold ring "looks really cheap": the ripple's
		-- flat art, in its own proportions (250 x 90), still spreading.)
		local tex, early = tostring(F.clickHit.rimPath), hitW
		Check(tex:find("RangeArt_wave_", 1, true) ~= nil and math.abs(hitH / hitW - 0.36) < 0.001,
			("%s: its landing ring the ripple's art, not squashed (%s, %.2f)"):format(shape, tex, hitH / hitW))
		Run(0.1)
		Check(hitW > early, ("%s: its landing ring spreads (%.0f to %.0f px)"):format(shape, early, hitW))
		Run(1.4)
		Check(RL.ClickState() == nil and BeamLeft() == 0, ("%s: all of it gone after (%d parts left on)"):format(shape, BeamLeft()))
	end
	Check((headAt.tracerHit or 0) > 0 and headAt.tracerHit < (headAt.boltHit or 0),
		("tracer: its landing smaller than the bolt's (%s, %s)"):format(tostring(headAt.tracerHit), tostring(headAt.boltHit)))
	-- Each click its own line (the user 2026-12-11: "multiple clicks restart
	-- the animation", "Own line each click"): three quick clicks, three lines;
	-- the first one's not started over; a fourth replaces the oldest.
	ns.db.rangeLookClick = "tracer"
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	ClickNow()
	Run(0.1)
	local firstClick, firstAge = RL.ClickState(), RL.ClickState() and RL.ClickState().age
	local firstHead = headX
	RL.Click(800, 500)
	Run(0.05)
	RL.Click(820, 520)
	Run(0.05)
	Check(RL.ClicksInFlight() == 3 and RL.ClickState() == firstClick and firstClick.age > firstAge,
		("three quick clicks: three lines, the first flying on (%d in flight, first age %.2f from %.2f)"):format(
		RL.ClicksInFlight(), firstClick and firstClick.age or -1, firstAge or -1))
	Check(firstHead and headX and RL.Rig().clickMore and RL.Rig().clickMore[1].clickRing ~= F.clickRing,
		"the second and third lines: their own pieces, not the first's")
	RL.Click(840, 540)
	Run(0.02)
	Check(RL.ClicksInFlight() == 3 and RL.ClickState() ~= firstClick,
		("a fourth: the oldest's slot taken, still 3 (%d)"):format(RL.ClicksInFlight()))
	Run(1.5)
	Check(RL.ClicksInFlight() == 0 and BeamLeft() == 0, ("three lines: all gone after (%d parts left on)"):format(BeamLeft()))
	-- (The bolt no longer speeds up, 2026-12-12: 0.15 s in it's where the tracer is.)
	Check(headAt.bolt and headAt.tracer and math.abs(headAt.bolt - headAt.tracer) < 1,
		("bolt: the tracer's speed (0.15 s in, its head at x %s, the tracer's %s, from 900 to 600)"):format(
		tostring(headAt.bolt), tostring(headAt.tracer)))
	F.clickHead.SetPoint = keptHeadPoint
	F.clickHit.SetSize = keptHitSize
	-- The lightning (rebuilt 2026-12-05, the user: "looks a bit fake"), its
	-- stages at Speed 0.35: a faint leader part of the way before Speed, no
	-- flash yet; at Speed the first stroke, its 8 pieces and both forks lit,
	-- a flash where you clicked and the landing (flash and ring) on you;
	-- dimmer between strokes; bright again at the second (+0.085 s) and third
	-- (+0.2 s), its path a little moved; all of it off after Speed + 0.45.
	-- (Frames of our own length: the stages are hundredths apart.)
	local function Frame(dt)
		local fn = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
		if fn then fn(RL.driver, dt) end
	end
	local function MostCore()
		local most = 0
		for i = 1, 8 do most = math.max(most, A(F.clickBeams[i].core)) end
		return most
	end
	-- (Its main path's pieces lit, 1 to 8; 9 to 12 are its forks'.)
	local function Main()
		local n = 0
		for i = 1, 8 do if A(F.clickBeams[i].core) > 0 then n = n + 1 end end
		return n
	end
	ns.db.rangeLookClick = "lightning"
	ns.RangeLooksRefresh()
	ClickNow()
	Frame(0.15)
	local leaderLit = Main()
	Check(leaderLit >= 1 and leaderLit < 8 and MostCore() < 0.35 and A(F.clickHead) == 0 and A(F.clickFlash) == 0,
		("lightning, 0.15 s: a faint leader part of the way (%d of 8 pieces, brightest %.2f), no flash yet"):format(
		leaderLit, MostCore()))
	local jag, kinked = RL.Rig().clickJag, 0
	for i = 1, 7 do if math.abs(jag[i]) > 0.5 then kinked = kinked + 1 end end
	Check(kinked >= 4 and jag[0] == 0 and jag[8] == 0,
		("lightning: kinked along the way, its ends on the click and you (%d of 7)"):format(kinked))
	Frame(0.21) -- (0.36 s: the first stroke)
	local stroke1 = MostCore()
	Check(Lit(0.1) == 12 and stroke1 > 0.6 and A(F.clickHead) > 0.3,
		("lightning at Speed: the stroke, 8 pieces and both forks lit (%d of 12, brightest %.2f), a flash at the click (%.2f)")
		:format(Lit(0.1), stroke1, A(F.clickHead)))
	Check(A(F.clickFlash) > 0.5 and A(F.clickHit) > 0.5 and A(F.clickRays[1]) == 0,
		("lightning at Speed: lands under you, a flash and a ring (%.2f, %.2f), no flare rays"):format(
		A(F.clickFlash), A(F.clickHit)))
	local mid = jag[4]
	Frame(0.05) -- (0.41 s: between the first and second strokes)
	local between = MostCore()
	Check(between > 0 and between < stroke1 * 0.6,
		("lightning between strokes: dimmer (%.2f, the stroke %.2f)"):format(between, stroke1))
	Frame(0.03) -- (0.44 s: the second stroke, 0.085 s after Speed)
	Check(MostCore() > between * 1.8 and jag[4] ~= mid,
		("lightning's second stroke: bright again (%.2f), its path a little moved"):format(MostCore()))
	Frame(0.12) -- (0.56 s: the third, 0.2 s after)
	Check(MostCore() > 0.6, ("lightning's third stroke: bright again (%.2f)"):format(MostCore()))
	Frame(0.26) -- (0.82 s: past Speed + 0.45)
	Check(BeamLeft() == 0, ("lightning after Speed + 0.45: all of it off (%d parts left on)"):format(BeamLeft()))
	Run(1.5)
	Check(RL.ClickState() == nil and BeamLeft() == 0, "lightning: done, nothing left")
	-- Cost: a flight's frames (after the click itself) make no more garbage
	-- than the tracer's: every part made once, nothing new per frame (the
	-- lightning's path filled again in place, its forks' tables kept).
	local function FlightKB(shape)
		ns.db.rangeLookClick = shape
		ClickNow()
		Run(0.05)
		collectgarbage("collect")
		collectgarbage("stop")
		Run(0.05)
		local before = collectgarbage("count")
		Run(0.8)
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		Run(1)
		return kb
	end
	local base = FlightKB("tracer")
	for _, shape in ipairs({ "bolt", "lightning" }) do
		local kb = FlightKB(shape)
		Check(kb <= base + 0.05, ("%s: a flight's frames make no new garbage (%.2f KB, the tracer %.2f KB)"):format(
			shape, kb, base))
	end
	-- (Switched mid-flight, tracer and lightning both ways: no stray pieces.
	-- Lightning to tracer at 0.4 s: the tracer's 6 pieces, the lightning's
	-- last kinks and forks (7 to 12) and its landing dark. Tracer to
	-- lightning at 0.2 s: the leader, the tracer's head gone.)
	local function Stray(from, to)
		local n = 0
		for i = from, to do if A(F.clickBeams[i].core) > 0 or A(F.clickBeams[i].glow) > 0 then n = n + 1 end end
		return n
	end
	ns.db.rangeLookClick = "lightning"
	ClickNow()
	Frame(0.39)
	ns.db.rangeLookClick = "tracer"
	ns.RangeLooksRefresh()
	Frame(0.01)
	-- (Its landing on is the tracer's own: it lands too since 2026-12-11.)
	Check(Stray(7, 12) == 0 and Lit() >= 1,
		("lightning to tracer mid-flight: no stray pieces (%d of 7-12 on, %d of the tracer's lit, landing %.2f)"):format(
		Stray(7, 12), Lit(), A(F.clickHit)))
	Run(1.5)
	ClickNow()
	Frame(0.15)
	local tracerHead = A(F.clickHead)
	ns.db.rangeLookClick = "lightning"
	ns.RangeLooksRefresh()
	Frame(0.05)
	Check(tracerHead > 0.3 and A(F.clickHead) == 0 and A(F.clickRays[1]) == 0 and Main() >= 1 and Main() < 8
		and MostCore() < 0.35, ("tracer to lightning mid-flight: the tracer's head gone, the leader faint (%d of 8, %.2f)")
		:format(Main(), MostCore()))
	Run(1.5)
	Check(RL.ClickState() == nil and BeamLeft() == 0, "after the switches: nothing left")
	-- One speed, near or far (the user 2026-12-12: "faster if they are far away
	-- and slow if they are close ... should be one constant fast rate"): clicks
	-- 100, 400 and 900 px above you on a screen 1000 px tall. Each lands after
	-- its way at Speed (0.35 s a screen height); the head's step each frame the
	-- same all the way, in every flight and shape; the lightning's leader too.
	do
		local tallWas, headPoint = F.clickLayer.GetHeight, F.clickHead.SetPoint
		F.clickLayer.GetHeight = function() return 1000 end
		local headY
		F.clickHead.SetPoint = function(_, _, _, _, _, y) headY = y end
		local tip -- (the lightning's: the lowest end of a lit main piece)
		local cores = {}
		for i = 1, 8 do
			local core = F.clickBeams[i].core
			cores[i] = core.SetEndPoint
			core.SetEndPoint = function(_, _, _, _, y) tip = math.min(tip or y, y) end
		end
		local dt, want = 0.005, 1000 / 0.35
		for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
			ns.db.rangeLookClick = shape
			ns.RangeLooksRefresh()
			for _, far in ipairs({ 100, 400, 900 }) do
				RL.Click(600, 200 + far, false)
				local landed, slowest, fastest, lastY
				for i = 1, 100 do
					tip = nil
					Frame(dt)
					if A(F.clickHit) > 0 then landed = i * dt break end
					local y = shape == "lightning" and tip or shape ~= "lightning" and headY or nil
					if y and lastY then
						local rate = (lastY - y) / dt
						slowest, fastest = math.min(slowest or rate, rate), math.max(fastest or rate, rate)
					end
					lastY = y
				end
				local due = far / want
				Check(landed and landed >= due - 1e-6 and landed <= due + 2 * dt and slowest
					and slowest > want * 0.98 and fastest < want * 1.02,
					("%s from %d px: lands after %.3f s (%.3f due), %.0f to %.0f px a second (%.0f)"):format(shape, far,
					landed or -1, due, slowest or -1, fastest or -1, want))
				Run(1.5)
			end
		end
		-- (Turned mid-flight: its way kept as measured, the flight doesn't jump.)
		ns.db.rangeLookClick = "tracer"
		ns.RangeLooksRefresh()
		RL.Click(600, 600, false)
		Frame(dt)
		local way, facingWas = RL.ClickState().way, facing
		facing = facing + 0.4
		Frame(dt)
		Check(math.abs(way - 0.4) < 1e-6 and RL.ClickState().way == way, ("turned mid-flight: its way kept (%.2f screens)"):format(way))
		facing = facingWas
		Run(1.5)
		Check(RL.ClickState() == nil and BeamLeft() == 0, "one speed: nothing left after")
		for i = 1, 8 do F.clickBeams[i].core.SetEndPoint = cores[i] end
		F.clickLayer.GetHeight, F.clickHead.SetPoint = tallWas, headPoint
	end
	ns.db.rangeLookClick = "tracer"
end
ns.db.rangeLookClick, ns.db.rangeLookClickRing = "none", false
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
-- (Both off: the mouse and the target change aren't even listened to.)
local heard = RL.State().listening or {}
Check(not heard.GLOBAL_MOUSE_DOWN and not heard.GLOBAL_MOUSE_UP and not heard.PLAYER_TARGET_CHANGED and RL.ClickState() == nil,
	"both off: not listening for clicks, nothing drawn")
Check(RL.ClickTest() == false, "both off: the Test draws nothing")
ns.db.rangeLookClick, ns.db.rangeLookClickRing = nil, nil
-- Click line on before the split: the ring on too, once (Migrations.lua).
do
	local old = { rangeLookClickLine = true, profiles = { A = { rangeLookClickLine = true },
		B = { rangeLookClickLine = true, rangeLookClickRing = false }, C = { rangeLookClickLine = false } },
		profileResetPoints = { A = { settings = { rangeLookClickLine = true } } } }
	ns.RangeClickRingFromLine(old)
	Check(old.rangeLookClickRing == true and old.profiles.A.rangeLookClickRing == true
		and old.profileResetPoints.A.settings.rangeLookClickRing == true, "Click line on before: the ring on too")
	Check(old.profiles.B.rangeLookClickRing == false and old.profiles.C.rangeLookClickRing == nil,
		"a ring turned off stays off; the line off, the ring left alone")
end
-- A line style saved before the ring had its own: the ring's the same, once
-- (Migrations.lua); its time half the line's Speed; a ring style kept.
do
	local old = { rangeLookClickOwn = true, rangeLookClickR = 0.2, rangeLookClickSize = 1.5, rangeLookClickSpeed = 0.8,
		profiles = { A = { rangeLookClickInG = 0.1, rangeLookClickRingInG = 0.9 } },
		profileResetPoints = { A = { settings = { rangeLookClickAlpha = 0.5 } } } }
	ns.RangeClickRingStyle(old)
	Check(old.rangeLookClickRingOwn == true and old.rangeLookClickRingR == 0.2 and old.rangeLookClickRingSize == 1.5
		and old.rangeLookClickRingLength == 0.4, "saved line style: the ring's the same, Length half its Speed")
	Check(old.rangeLookClickRingG == nil and old.rangeLookClickShape == nil and old.rangeLookClickRingShape == nil,
		"only what was saved is copied, the line's own (Shape) not")
	Check(old.profiles.A.rangeLookClickRingInG == 0.9 and old.profileResetPoints.A.settings.rangeLookClickRingAlpha == 0.5,
		"a ring style already saved stays; the saved profile copies too")
end
-- The removed nameplate looks (2026-12-03): a saved pick of one is brackets,
-- once (Migrations.lua); None and brackets stay; the ripple's tick cleared.
Check(ns.RangePlateLooksTrim ~= nil, "the nameplate looks update is there (Migrations.lua)")
if ns.RangePlateLooksTrim then
	local old = { rangeLookPlate = "dots", rangeLookRippleMob = true,
		profiles = { A = { rangeLookPlate = "dim" }, B = { rangeLookPlate = "none" }, C = { rangeLookPlate = "brackets" } },
		profileResetPoints = { A = { settings = { rangeLookPlate = "name", rangeLookRippleMob = false } } } }
	ns.RangePlateLooksTrim(old)
	Check(old.rangeLookPlate == "brackets" and old.rangeLookRippleMob == nil,
		"hanging dots saved: brackets now, the ripple's tick gone")
	Check(old.profiles.A.rangeLookPlate == "brackets" and old.profileResetPoints.A.settings.rangeLookPlate == "brackets"
		and old.profileResetPoints.A.settings.rangeLookRippleMob == nil, "the saved profile copies too")
	Check(old.profiles.B.rangeLookPlate == "none" and old.profiles.C.rangeLookPlate == "brackets",
		"None and brackets picked: left alone")
end
-- The looks trimmed 2026-12-05 (Migrations.lua's ns.RangeLooksTrim, the
-- user's notes): saved picks moved once, in the settings, the saved profiles
-- and their reset points. Mark: Trail of chevrons; Arc of dots: Trail of
-- dots; the ripple's tick on with nothing under you: Ripple (with something
-- else: that kept, the tick dropped); Warm edge, Focus pull, Top edge:
-- Vignette; the line's tick on: its Shape if Tracer, Bolt or Lightning, else
-- Tracer (off: no line); a line already picked kept. The gone keys cleared.
Check(ns.RangeLooksTrim ~= nil, "the looks trim update is there (Migrations.lua)")
if ns.RangeLooksTrim then
	local old = { rangeLookYou = "chevron", rangeLookEdge = "warm", rangeLookRippleYou = false, rangeLookEdgeFlash = true,
		rangeLookClickLine = true, rangeLookClickShape = "streak", rangeLookTrailArcWidth = 40,
		rangeLookWarmStrength = 0.4, rangeLookHazeFade = 0.3, rangeLookTopR = 0.2, rangeLookFlashOwn = true,
		rangeLookTrailMost = 2, rangeLookVignetteStrength = 0.5,
		profiles = {
			A = { rangeLookYou = "trail:arc", rangeLookEdge = "haze", rangeLookClickLine = true, rangeLookClickShape = "bolt" },
			B = { rangeLookYou = "none", rangeLookRippleYou = true, rangeLookEdge = "top", rangeLookClickLine = false,
				rangeLookClickShape = "lightning" },
			C = { rangeLookYou = "reticle", rangeLookRippleYou = true, rangeLookEdge = "letterbox",
				rangeLookClickLine = true, rangeLookClick = "lightning", rangeLookClickShape = "comet" },
			-- (The ripple ticked with Under you as it started (the Mark): Ripple,
			-- not a silent trail. Run by a subagent's note, 2026-12-05.)
			D = { rangeLookRippleYou = true },
		},
		profileResetPoints = { A = { settings = { rangeLookYou = "chevron", rangeLookEdge = "warm", rangeLookRippleYou = true,
			rangeLookClickLine = true, rangeLookClickShape = "lightning", rangeLookHazeStrength = 0.5 } } } }
	ns.RangeLooksTrim(old)
	Check(old.rangeLookYou == "trail:chevrons" and old.rangeLookEdge == "vignette" and old.rangeLookClick == "tracer",
		("the settings: Mark to Trail of chevrons, Warm edge to Vignette, the line's tick (Streak) to Tracer (%s, %s, %s)")
		:format(tostring(old.rangeLookYou), tostring(old.rangeLookEdge), tostring(old.rangeLookClick)))
	local left = {}
	for _, key in ipairs({ "rangeLookRippleYou", "rangeLookEdgeFlash", "rangeLookClickLine", "rangeLookClickShape",
		"rangeLookTrailArcWidth", "rangeLookWarmStrength", "rangeLookHazeFade", "rangeLookTopR", "rangeLookFlashOwn" }) do
		if old[key] ~= nil then left[#left + 1] = key end
	end
	Check(#left == 0 and old.rangeLookTrailMost == 2 and old.rangeLookVignetteStrength == 0.5,
		"the gone keys cleared (the ripple's and flash's ticks, the line's tick and Shape, Arc width, Warm, Haze, Top, Flash"
		.. " styles), the kept looks' styles left (left: " .. (#left > 0 and table.concat(left, ", ") or "none") .. ")")
	local pA, pB, pC = old.profiles.A, old.profiles.B, old.profiles.C
	Check(pA.rangeLookYou == "trail:dots" and pA.rangeLookEdge == "vignette" and pA.rangeLookClick == "bolt"
		and pA.rangeLookClickLine == nil and pA.rangeLookClickShape == nil,
		("a profile: Arc of dots to Trail of dots, Focus pull to Vignette, the line's tick to its Bolt (%s, %s, %s)"):format(
		tostring(pA.rangeLookYou), tostring(pA.rangeLookEdge), tostring(pA.rangeLookClick)))
	Check(pB.rangeLookYou == "ripple" and pB.rangeLookEdge == "vignette" and pB.rangeLookClick == nil
		and pB.rangeLookRippleYou == nil and pB.rangeLookClickShape == nil,
		("nothing under you with the ripple's tick: Ripple; Top edge to Vignette; the line's tick off, no line (%s, %s, %s)")
		:format(tostring(pB.rangeLookYou), tostring(pB.rangeLookEdge), tostring(pB.rangeLookClick)))
	Check(pC.rangeLookYou == "reticle" and pC.rangeLookRippleYou == nil and pC.rangeLookEdge == "letterbox"
		and pC.rangeLookClick == "lightning" and pC.rangeLookClickLine == nil,
		"the reticle with the ripple's tick: the reticle kept, the tick dropped; Letterbox and a picked line kept")
	local R = old.profileResetPoints.A.settings
	Check(old.profiles.D.rangeLookYou == "ripple" and old.profiles.D.rangeLookRippleYou == nil,
		"Under you as it started (the Mark) with the ripple's tick: Ripple (" .. tostring(old.profiles.D.rangeLookYou) .. ")")
	Check(R.rangeLookYou == "ripple" and R.rangeLookEdge == "vignette" and R.rangeLookClick == "lightning"
		and R.rangeLookRippleYou == nil and R.rangeLookClickLine == nil and R.rangeLookHazeStrength == nil,
		("a profile's reset point too, the Mark with the ripple's tick: Ripple (%s, %s, %s)"):format(tostring(R.rangeLookYou), tostring(R.rangeLookEdge),
		tostring(R.rangeLookClick)))
	-- (Once is enough, and twice changes nothing.)
	ns.RangeLooksTrim(old)
	Check(old.rangeLookYou == "trail:chevrons" and old.rangeLookClick == "tracer" and pB.rangeLookYou == "ripple",
		"run again: nothing changes")
end
-- None picked: a click draws nothing.
ns.db.rangeLookClick = "none"
ns.RangeLooksRefresh()
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(RL.ClickState() == nil, "Click's line None: no line")
-- Range Look Style off doesn't turn the line off (its list is the look's switch, not a style).
ns.db.rangeLookClick, ns.db.rangeHintStyle = "tracer", false
Check(RL.On("rangeLookClickLine"), "Range Look Style off: Click's line still on")
ns.db.rangeLookClick, ns.db.rangeHintStyle = "none", true
target.exists = true

-- The preview: the walk in on a stage, drawn by the same code, only its look.
local stage = ns.RangeLookPreview and ns.RangeLookPreview(UIParent, 480, "rangeLookTrail")
Check(stage ~= nil and stage.rig ~= nil, "a look's preview stage")
if stage then
	for _, t in ipairs(stage.rig.pips) do Track(t) end
	for _, t in ipairs(stage.rig.corners) do Track(t) end
	local fn = stage:GetScript("OnUpdate")
	for _ = 1, 20 do fn(stage, 0.05) end
	local on = 0
	for _, t in ipairs(stage.rig.pips) do if A(t) > 0.5 then on = on + 1 end end
	Check(on == 3 and A(stage.rig.corners[1]) == 0, "preview of the trail: three marks at three steps, nothing else ("
		.. on .. ")")
end
-- Seek: a moment of the walk in drawn at once (the kit test's two moments).
local ripple = ns.RangeLookPreview and ns.RangeLookPreview(UIParent, 480, "rangeLookRippleYou")
-- Click's one style page (2026-12-12): its line and ring as your settings have
-- them; a Tracer with no line picked; Ring: the ring alone; clicked out of
-- range, then once in range, each in its color.
do
	local view = ns.RangeLookPreview(UIParent, 480, "rangeLookClick")
	local r = view.rig
	r.you.GetCenter = function() return 240, 40 end
	r.you.GetEffectiveScale = function() return 1 end
	r.clickLayer.GetEffectiveScale = function() return 1 end
	r.clickLayer.GetLeft = function() return 0 end
	r.clickLayer.GetBottom = function() return 0 end
	Track(r.clickRing)
	local ringC
	r.clickRing.SetVertexColor = function(_, r2) ringC = r2 end
	local was = { ns.db.rangeLookClick, ns.db.rangeLookClickRing, ns.db.rangeHintStyle }
	ns.db.rangeHintStyle = true
	for _, case in ipairs({ { "none", nil, true, true }, { "bolt", nil, true, true }, { "bolt", false, true, false },
		{ "ring", nil, false, true }, { "ring", false, false, true } }) do
		ns.db.rangeLookClick, ns.db.rangeLookClickRing = case[1], case[2]
		view:Seek(view.clickAt + 0.1)
		for _, seg in ipairs(r.clickBeams or {}) do if not rawget(seg.core, "_tracked") then rawset(seg.core, "_tracked", true) Track(seg.core) end end
		view:Seek(view.clickAt + 0.1)
		local lit = 0
		for _, seg in ipairs(r.clickBeams or {}) do if A(seg.core) > 0.05 then lit = lit + 1 end end
		Check((lit > 0) == case[3] and (A(r.clickRing) > 0.05) == case[4], ("Click's style preview, Look %s, Show %s: line %s, ring %s (%d pieces, ring %.2f)")
			:format(case[1], tostring(case[2] ~= false), tostring(case[3]), tostring(case[4]), lit, A(r.clickRing)))
	end
	view:Seek(view.clickAt + 0.1)
	local out = ringC
	view:Seek(4.7 + 0.1)
	Check(out ~= ringC and math.abs(ringC - ns.DEFAULTS.rangeLookClickRingInR) < 0.01, ("Click's style preview: clicked again in range, in its In range color (%s, %s)"):format(
		tostring(out), tostring(ringC)))
	ns.db.rangeLookClick, ns.db.rangeLookClickRing, ns.db.rangeHintStyle = was[1], was[2], was[3]
end
if ripple and ripple.Seek then
	for _, t in ipairs(ripple.rig.ringYou) do Track(t) end
	-- (The ripple pulses while out of range since 2026-12-05: a ring already
	-- half a second in, three steps out.)
	ripple:Seek(0.5)
	Check(A(ripple.rig.ringYou[1]) > 0.1, ("Seek 0.5 (three steps out): a ring pulsing (%.2f)"):format(A(ripple.rig.ringYou[1])))
	-- (2026-12-12, thin rings one after the other: three, each inside the one
	-- before it, the widest never past its Size (its art: the ring 0.8 of it).)
	do
		local rings, size = ripple.rig.ringYou, ns.DEFAULTS.rangeLookRippleYouSize
		local lit, inOrder, widest = 0, true, 0
		for _, t in ipairs(rings) do t.SetSize = function(self, w) self._w = w end end
		for _, at in ipairs({ 0.5, 0.7, 0.9, 1.1, 1.3 }) do
			ripple:Seek(at)
			local now = 0
			for i, t in ipairs(rings) do
				if A(t) > 0.01 then
					now = now + 1
					widest = math.max(widest, t._w or 0)
					if i > 1 and A(rings[i - 1]) > 0.01 and (t._w or 0) >= (rings[i - 1]._w or 0) then inOrder = false end
				end
			end
			lit = math.max(lit, now)
		end
		Check(#rings == 3 and lit == 3 and inOrder and widest > 0 and widest <= size / 0.8 + 0.01,
			("the ripple: three rings at once, each inside the last, none past its Size (%d lit, widest %.0f of %.0f)"):format(
			lit, widest * 0.8, size))
	end
	ripple:Seek(ripple.walkIn + 0.3)
	Check(A(ripple.rig.ringYou[1]) > 0.3, "Seek just in range: the ripple playing (" .. A(ripple.rig.ringYou[1]) .. ")")
	-- (Run q4cd5: Seek ran on to 1.5 s whatever t was, past the click line's
	-- flight.) The Line style page's preview with the line None on the screen:
	-- the tracer drawn there all the same (2026-12-05), so the page shows a line.
	local function Line(withLines)
		local view = ns.RangeLookPreview(UIParent, 480, "rangeLookClickLine")
		local r = view.rig
		r.you.GetCenter = function() return 240, 40 end
		r.you.GetEffectiveScale = function() return 1 end
		r.clickLayer.GetEffectiveScale = function() return 1 end
		r.clickLayer.GetLeft = function() return 0 end
		r.clickLayer.GetBottom = function() return 0 end
		if not withLines then rawset(r.clickLayer, "CreateLine", false) end
		view:Seek(view.clickAt + 0.15) -- (its beam made at its first draw)
		for _, seg in ipairs(r.clickBeams or {}) do Track(seg.core) end
		view:Seek(view.clickAt + 0.15)
		local lit = 0
		for _, seg in ipairs(r.clickBeams or {}) do if A(seg.core) > 0.05 then lit = lit + 1 end end
		return lit, r
	end
	local live0 = ns.db.rangeLookClick
	ns.db.rangeLookClick = "none"
	local lit = Line(true)
	Check(lit > 0, "Seek just after the preview's click, the line None: a tracer on its way all the same (" .. lit .. " lit)")
	Check(ns.db.rangeLookClick == "none" and not RL.On("rangeLookClickLine") and RL.ClickState() == nil,
		"the screen's line still None (only the preview draws it)")
	-- (A client without Lines: no line, nothing made, no error.)
	local okNo, litNo, rigNo = pcall(Line, false)
	Check(okNo and litNo == 0 and rigNo.clickBeams == nil, ("no CreateLine: no line drawn (%s)"):format(tostring(litNo)))
	ns.db.rangeLookClick = live0
else
	Check(false, "the preview has Seek")
end

-- No target: it stops.
Target(false)
Run(1)
Check(not RL.State().watching, "no target: nothing runs")
-- The Settings tab's Test: a walk in with no target (3, 2, 1 steps, then in
-- range: the trail gone, the arrival played), Stop while it plays, done by itself.
local clock = 0
GetTime = function() return clock end -- luacheck: ignore 121
Advance = function(dt) clock = clock + dt end
local function Tick(seconds)
	local t = 0
	while t < seconds do
		clock = clock + 0.05
		local fn = RL.driver:GetScript("OnUpdate")
		if fn then fn(RL.driver, 0.05) end
		t = t + 0.05
	end
end
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge, ns.db.rangeLookCamera = "trail:dots", "none", "none", "none"
ns.RangeLooksRefresh()
RL.Test()
Check(RL.Testing(), "Test: playing (its button reads Stop)")
Tick(1.2)
Check(Count(F.pips) == 3, "Test, no target: three steps out, three marks (" .. Count(F.pips) .. ")")
Tick(2.8)
Check(Count(F.pips) == 1, "Test: one step out, one mark (" .. Count(F.pips) .. ")")
Tick(0.6)
Check(RL.State().flash > 0 and Count(F.pips) == 0, "Test: in range, the trail gone, the arrival played")
Tick(3)
Check(not RL.Testing() and Count(F.pips) == 0, "Test: over by itself, nothing left")
RL.Test()
Tick(0.5)
RL.Test()
Check(not RL.Testing(), "Test clicked again: stopped")
Tick(0.5)
-- The Test with an enemy targeted, each plate look: lit 3 steps out, gone
-- in the walk's in-range part (4.2-6.8 s). (Runs qc4e3 and q4b88: in game
-- every plate look, ours too, stayed lit through 6.6 s.)
do
	-- (Range Hint's checks too, so it knows the enemy: Tick runs only the looks.)
	local function Both(seconds)
		local t = 0
		while t < seconds do
			local fn = RH.frame:GetScript("OnUpdate")
			if fn then fn(RH.frame, 0.05) end
			Tick(0.05)
			t = t + 0.05
		end
	end
	answer[133], answer[116], answer[2136] = false, false, false
	Target(true)
	Both(1)
	for _, case in ipairs({ { "brackets", F.corners[1] }, { "arrows", F.ends[1] }, { "beacon", F.beacon } }) do
		if not rawget(case[2], "_a") then Track(case[2]) end
		ns.db.rangeLookPlate = case[1]
		ns.RangeLooksRefresh()
		RL.Test(true)
		Both(1)
		local lit = A(case[2])
		local goneAt
		for i = 1, 112 do
			Both(0.05)
			if not goneAt and A(case[2]) < 0.05 then goneAt = 1 + i * 0.05 end
		end
		Check(lit > 0.5 and goneAt and goneAt > 4.2 and goneAt < 6.8,
			("Test with a target, %s: lit 3 steps out (%.2f), gone in range at %s s"):format(case[1], lit, tostring(goneAt)))
		RL.Test(false)
		Both(0.5)
	end
	ns.db.rangeLookPlate = "none"
	Target(false)
	Tick(0.5)
end

-- The ripple (an Under you choice since 2026-12-05, the user: "pulse while
-- out, once in"; it was a tick that rang once on coming into range): while
-- out of range a ring, then a gap (0.25 s a step) before the next, the looks
-- resting in it and a timer waking them for the next ring; one more ring on
-- coming into range; in range, no more. (The timers kept here, run as the
-- clock passes them: the stand-in's C_Timer.After runs nothing.)
do
	local timers = {}
	local keptAfter = C_Timer.After
	C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = clock + seconds, fn = fn } end -- luacheck: ignore 122
	local starts, restedInGap, lastRipple = {}, false, 0
	local function Live(seconds)
		local t = 0
		while t < seconds - 1e-9 do
			clock = clock + 0.05
			for i = #timers, 1, -1 do
				if timers[i].at <= clock + 1e-9 then
					local fn = table.remove(timers, i).fn
					fn()
				end
			end
			local fn = RH.frame:GetScript("OnUpdate")
			if fn then fn(RH.frame, 0.05) end
			local looks = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
			if looks then looks(RL.driver, 0.05) end
			local s2 = RL.State()
			if s2.rippleYou > lastRipple + 1e-6 then starts[#starts + 1] = clock end
			if s2.rippleYou == 0 and s2.pulseIn > 0 and not s2.watching then restedInGap = true end
			lastRipple = s2.rippleYou
			t = t + 0.05
		end
	end
	ns.db.rangeLookYou = "none"
	Set("rangeLookRippleYou", true)
	Check(ns.db.rangeLookYou == "ripple" and RL.On("rangeLookRippleYou") and not RL.On("rangeLookTrail"),
		"Ripple: an Under you choice (set by its look's name: rangeLookYou ripple)")
	ns.RangeLooksRefresh()
	answer[116], answer[133], answer[2136] = false, false, false
	Target(true)
	Live(0.3)
	Check(RL.State().rippleYou > 0 and A(F.ringYou) > 0.1, ("two steps out: a ring under you (%.2f)"):format(A(F.ringYou)))
	Live(1.3) -- (1.6 s: the ripple (1.4 s) over, in its gap)
	local s3 = RL.State()
	Check(s3.rippleYou == 0 and s3.pulseIn > 0 and not s3.watching and s3.pulseAt ~= nil and #timers >= 1,
		("between rings: resting, the next ring in %.2f s, a timer set (%d)"):format(s3.pulseIn, #timers))
	Live(6)
	local gaps2 = {}
	for i = 2, #starts do gaps2[#gaps2 + 1] = starts[i] - starts[i - 1] end
	Check(#starts >= 4 and restedInGap, ("out of range: rings keep pulsing, resting between (%d rings)"):format(#starts))
	local okGap = #gaps2 > 0
	for _, g in ipairs(gaps2) do if math.abs(g - 1.9) > 0.12 then okGap = false end end
	Check(okGap, ("two steps out: a ripple each 1.9 s (its 1.4 s, then 0.25 s a step) (%s)"):format(
		table.concat((function() local o = {} for i, g in ipairs(gaps2) do o[i] = ("%.2f"):format(g) end return o end)(), ", ")))
	-- One step out: the gap shorter.
	answer[133] = true
	Live(2.1)
	wipe(starts)
	Live(5.5)
	local okOne = #starts >= 3
	for i = 2, #starts do if math.abs(starts[i] - starts[i - 1] - 1.65) > 0.12 then okOne = false end end
	Check(okOne, ("one step out: closer, a ripple each 1.65 s (%d ripples)"):format(#starts))
	-- Into range (from the gap between two): one more ripple at once, then none.
	for _ = 1, 60 do
		if RL.State().rippleYou == 0 and RL.State().pulseIn > 0.1 then break end
		Live(0.05)
	end
	wipe(starts)
	answer[116] = true
	Live(0.3)
	Check(#starts == 1 and RL.State().rippleYou > 0 and A(F.ringYou) > 0.1,
		("coming into range: one more ring (%d, %.2f)"):format(#starts, A(F.ringYou)))
	Live(3)
	local s4 = RL.State()
	Check(#starts == 1 and s4.rippleYou == 0 and s4.pulseIn == 0 and not s4.watching and A(F.ringYou) == 0,
		("in range: no more rings, the looks at rest (%d rings)"):format(#starts))
	Target(false)
	Live(0.5)
	C_Timer.After = keptAfter -- luacheck: ignore 122
	ns.db.rangeLookYou = "trail:dots"
	ns.RangeLooksRefresh()
end

-- The reticle (2026-12-04, the user: "each row drops off one at a time", "i
-- dont want it looking cheap"): an Under you choice, the chevron gone with
-- it; all its rows up while out of range (the user, 2026-12-04: "it should
-- remove bottom up when you go in range and show top down when you leave
-- it"), whatever the steps; into range they go bottom up, one row moving at
-- a time, falling as it fades, then its hooks close on the dot with a
-- glint, then it's gone; out again, top down; its art set once, not each frame.
do
	local R = F.retRows
	local hooks, dot, glint = F.retHooks, F.retDot, F.retGlint
	for _, t in ipairs(R) do Track(t) end
	for _, t in ipairs({ hooks[1], hooks[2], dot, glint }) do Track(t) end
	local rowY, hookX, sets = {}, {}, 0
	for i, t in ipairs(R) do
		local place = t.SetPoint
		t.SetPoint = function(self, point, to, rel, x, y) rowY[i] = y; return place(self, point, to, rel, x, y) end
	end
	local placeHook = hooks[1].SetPoint
	hooks[1].SetPoint = function(self, point, to, rel, x, y) hookX[1] = x; return placeHook(self, point, to, rel, x, y) end
	local setTex = R[1].SetTexture
	R[1].SetTexture = function(self, ...) sets = sets + 1; return setTex(self, ...) end
	local dotTex
	local setDot = dot.SetTexture
	dot.SetTexture = function(self, path, ...) dotTex = path; return setDot(self, path, ...) end
	ns.db.rangeLookYou = "reticle"
	ns.RangeLooksRefresh()
	Check(RL.On("rangeLookReticle") and not RL.On("rangeLookSpell") and not RL.On("rangeLookTrail")
		and not RL.On("rangeLookRippleYou"), "Reticle picked: Under you's one look, no spell icon, trail or ripple")
	Check(not RL.State().needSteps, "Reticle: no steps asked (its rows are in or out of range, no other spell asked)")
	Check(ns.DEFAULTS.rangeLookYou == "trail:chevrons" and ns.DEFAULTS.rangeLookReticleFade == 0.28
		and ns.DEFAULTS.rangeLookReticleLine == "normal" and ns.DEFAULTS.rangeLookReticleMost == 2,
		"Reticle: not picked to start with; its Fade 0.28, Line normal, Most rows 2 (the user, 2026-12-04)")
	-- (Most rows 2 to start with: three steps out, two rows. Then 3 for the
	-- rest of these checks, the third row's fall among them.)
	RL.Test()
	Tick(1.2)
	Check(Count(R) == 2 and A(R[3]) == 0, ("Most rows 2 to start with: three steps out, two rows (%d)"):format(Count(R)))
	RL.Test(false)
	Tick(2)
	ns.db.rangeLookReticleMost = 3
	ns.RangeLooksRefresh()
	local rest = {}
	-- Each moment of a stretch: how many rows move at once, the order rows
	-- come up (past half) or go (under half), a row below its place as it goes.
	local most, fell, midFall, cameOrder, wentOrder = 0, false, false, {}, {}
	local was = {}
	local function Watch(seconds)
		for _ = 1, math.floor(seconds / 0.05 + 0.5) do
			Tick(0.05)
			local moving = 0
			for i = 1, 4 do
				local a = A(R[i])
				if a > 0.02 and a < 0.98 then
					moving = moving + 1
					if rest[i] and rowY[i] and rowY[i] < rest[i] - 1 then fell = true end
					if i == 3 and A(R[1]) > 0.98 and A(R[2]) > 0.98 then midFall = true end
				end
				local up = a > 0.5
				if up and not was[i] then cameOrder[#cameOrder + 1] = i end
				if not up and was[i] then wentOrder[#wentOrder + 1] = i end
				was[i] = up
			end
			most = math.max(most, moving)
		end
	end
	RL.Test()
	Watch(1.2)
	local top = A(hooks[1]) > 0.9 and A(hooks[2]) > 0.9 and A(dot) > 0.9
	Check(top and Count(R) == 3 and A(R[4]) == 0, ("Test, out of range: the top row and three rows (%d)"):format(Count(R)))
	Check(table.concat(cameOrder, ",") == "1,2,3", "out of range: the rows come top down (" .. table.concat(cameOrder, ",") .. ")")
	for i = 1, 3 do rest[i] = rowY[i] end
	Check(rest[1] and rest[2] and rest[3] and rest[1] > rest[2] and rest[2] > rest[3], "its rows stacked down from the top")
	-- (At 3.2 s: one step out. The rows are in or out of range, not steps.)
	Watch(2)
	Check(Count(R) == 3 and #wentOrder == 0 and top, "one step out: still all three rows, none gone (" .. Count(R) .. ")")
	-- In range (4.2 s): the rows go bottom up, then the lock: hooks in, a glint, gone.
	Watch(1)
	local locked, glinted = false, false
	most = 0
	for _ = 1, 28 do
		Watch(0.05)
		if (hookX[1] or 0) > 1 then locked = true end
		if A(glint) > 0.3 then glinted = true end
	end
	Check(most == 1, ("into range: one row on its way at a time (most at once: %d)"):format(most))
	Check(table.concat(wentOrder, ",") == "3,2,1", "into range: the rows go bottom up (" .. table.concat(wentOrder, ",") .. ")")
	Check(midFall, "the bottom row goes first, the two above it still whole")
	Check(fell, "a row going falls below its place as it fades")
	Check(locked, ("into range: the hooks close in on the dot (%.1f px)"):format(hookX[1] or 0))
	Check(glinted, "into range: a glint as they close")
	Tick(1.5)
	Check(Count(R) == 0 and A(hooks[1]) == 0 and A(dot) == 0 and A(glint) == 0 and RL.State().reticle == 0,
		"in range: all of it gone after the lock")
	Check(sets == 1, ("its art set once, not each frame (%d sets)"):format(sets))
	-- (Run q2244: the mark's dot art read as a spiky speck: its own dot now.)
	Check(tostring(dotTex):find("RangeArt_reticledot_normal_core", 1, true) ~= nil,
		"its dot: its own art (" .. tostring(dotTex) .. ")")
	Tick(1)
	Check(not RL.Testing() and not RL.State().watching, "the walk in over: nothing runs")
	-- Lost its target while out: all of it fades at once, no lock. (Range
	-- Hint's checks and the looks both, the clock moving: GetTime is ours here.)
	local function RunBoth(seconds)
		local t = 0
		while t < seconds do
			clock = clock + 0.05
			local fn = RH.frame:GetScript("OnUpdate")
			if fn then fn(RH.frame, 0.05) end
			local looks = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
			if looks then looks(RL.driver, 0.05) end
			t = t + 0.05
		end
	end
	answer[116], answer[133] = false, false
	Target(true)
	RunBoth(1.5)
	Check(Count(R) == 3 and A(hooks[1]) > 0.9, "a target out of range: the top row and all three rows (" .. Count(R) .. ")")
	Target(false)
	RunBoth(0.3)
	Check(Count(R) == 0 and A(R[1]) < 0.05 and A(hooks[1]) < 0.05 and RL.State().reticle == 0,
		("target lost: all of it gone at once, no lock (row 1 %.2f, top %.2f)"):format(A(R[1]), A(hooks[1])))
	-- The range answer flipping at the edge (the user's log 2026-12-04
	-- 11:36:51-53: in, out 0.8 s later, in 0.2 s after; "the animation when you
	-- come in range is a bit glitchy"): in, out mid-lock, in again. Every frame
	-- (100 a second) moves the hooks and the top row a little, never a jump:
	-- the old lock snapped the hooks 4 px and the top row's fade to full in one.
	local function Fine(seconds, record)
		local t = 0
		while t < seconds - 1e-9 do
			clock = clock + 0.01
			local fn = RH.frame:GetScript("OnUpdate")
			if fn then fn(RH.frame, 0.01) end
			local looks = RL.driver:IsShown() and RL.driver:GetScript("OnUpdate")
			if looks then looks(RL.driver, 0.01) end
			if record then record() end
			t = t + 0.01
		end
	end
	answer[116], answer[133] = false, true
	Target(true)
	Fine(1.5)
	local lastX, lastTop, jumpX, jumpTop, widest = hookX[1] or 0, A(hooks[1]), 0, 0, 0
	local function Record()
		local x, top = hookX[1] or 0, A(hooks[1])
		jumpX, jumpTop = math.max(jumpX, math.abs(x - lastX)), math.max(jumpTop, math.abs(top - lastTop))
		widest = math.max(widest, x)
		lastX, lastTop = x, top
	end
	Check(Count(R) == 3 and A(hooks[1]) > 0.9, "the flip: out of range to start with (" .. Count(R) .. " rows)")
	-- (In: the three rows go, 0.28 s each, the lock from about 0.73 s.)
	answer[116] = true
	Fine(0.95, Record)
	local closed = widest
	answer[116] = false
	Fine(0.25, Record)
	answer[116] = true
	Fine(2.5, Record)
	Check(closed > 2, ("the flip: the hooks were closing when it went out again (%.1f px)"):format(closed))
	Check(jumpX < 1.2, ("the flip: the hooks never jump (most in one frame %.2f px)"):format(jumpX))
	Check(jumpTop < 0.15, ("the flip: the top row never pops (most in one frame %.2f)"):format(jumpTop))
	Check(A(hooks[1]) == 0 and A(dot) == 0 and Count(R) == 0, "the flip: in range at last, the lock plays out and it's gone")
	Target(false)
	Fine(0.5)
	-- Its cost (the user's "how is performance for this one?" 2026-12-04): a
	-- whole walk in and out (out 1 s, in 3 s, out 2 s) asks only the spell
	-- Range Vision follows, never the longer ones on your bars (the reticle
	-- shows no steps), and its drawing makes no garbage.
	-- (The full collect first, then half a second's frames before counting: a
	-- collect shrinks Lua's stack, and its first deep call after grows it
	-- back, 640 B the reticle's walk would otherwise count as made.)
	local function Walk()
		answer[116], answer[133] = false, false
		collectgarbage("collect")
		collectgarbage("stop")
		Target(true)
		Fine(0.5)
		wipe(asks)
		local before = collectgarbage("count")
		Fine(1)
		answer[116] = true
		Fine(3)
		answer[116] = false
		Fine(2)
		local kb = collectgarbage("count") - before
		collectgarbage("restart")
		Target(false)
		Fine(0.5)
		return kb
	end
	Walk() -- (once first: a kept table growing to its size the first time isn't the drawing's)
	local kb = Walk()
	local asked, others = 0, {}
	for id, n in pairs(asks) do
		asked = asked + n
		if id ~= 116 then others[#others + 1] = id .. "x" .. n end
	end
	Check(#others == 0, ("cost: a walk in and out asks only the followed spell (%d asks of 116; others: %s)")
		:format(asks[116] or 0, #others > 0 and table.concat(others, ", ") or "none"))
	-- (The same walk with no look under you: what Range Hint and this test's
	-- stand-ins make on their own; the reticle's own share is the difference.)
	ns.db.rangeLookYou = "none"
	ns.RangeLooksRefresh()
	local bare = Walk()
	-- (And a look that shows steps, the Trail, as the reticle did before
	-- 2026-12-04: every longer attack on your bars asked too.)
	ns.db.rangeLookYou = "trail:dots"
	ns.RangeLooksRefresh()
	Walk()
	local stepAsks, stepSpells = 0, 0
	for _, n in pairs(asks) do stepAsks, stepSpells = stepAsks + n, stepSpells + 1 end
	ns.db.rangeLookYou = "reticle"
	ns.RangeLooksRefresh()
	print(("INFO cost: the same walk with a look showing steps (the reticle before): %d range asks over %d spells")
		:format(stepAsks, stepSpells))
	-- (Under 0.25 KB over 600 frames: one string or table a frame would be
	-- 20 KB or more; the stand-ins' own tables wobble by a hundred bytes.)
	Check(kb - bare < 0.25, ("cost: the reticle's drawing makes no garbage (%.2f KB with it, %.2f KB without)"):format(kb, bare))
	print(("INFO cost: a 6 s walk in and out, 600 frames: %d range asks, %.2f KB with the reticle, %.2f KB without"):format(asked, kb, bare))
	Target(false)
	Fine(0.5)
	-- The preview draws it too (the Style page's).
	local view = ns.RangeLookPreview(UIParent, 480, "rangeLookReticle")
	for _, t in ipairs(view.rig.retRows) do Track(t) end
	view:Seek(1.2)
	local on = 0
	for _, t in ipairs(view.rig.retRows) do if A(t) > 0.5 then on = on + 1 end end
	Check(on == 3, "preview of the reticle: three rows, out of range (" .. on .. ")")
	ns.db.rangeLookReticleMost = nil
end

-- Range Hint off: the looks off too.
ns.db.rangeLookYou = "trail:dots"
ns.db.handleRangeHint = false
Check(not RL.On("rangeLookTrail"), "Range Hint off: every look off")

-- The page: each tab's list at its top; no "Coming into range" headings
-- since 2026-12-05 (the ripple a choice, the edge flash gone: no tick left
-- under them). Click its own fifth tab (the user, 2026-12-03: "its kind of
-- both nameplate and under you"): its Line list, then the Click ring tick.
-- (The page made first: on first open since 2026-12-03, Options.lua's lazyPages.)
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangelooks test", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
-- (The page since 2026-12-11, Tools/range-vision-alerts-plan.md: a row per
-- place, its Look, Range and When; its Show in rows; the picked row's looks
-- as tiles, each art its own, its tick, Test and palette. The tabs gone.)
do
	local rows = ns.rangePlaceRows or {}
	local places = ns.RANGE_PLACES or {}
	local count = 0
	-- (The copies' rows are made hidden, shown once added: counted when shown.)
	for _, row in pairs(rows) do
		if not row.name or row.name:IsShown() then count = count + 1 end
	end
	-- (Self highlight its own row since 2026-12-11, under Under you.)
	-- (Target frame, 2026-12-12, after Nameplate.)
	-- (Sound, 2026-12-12, the last row: nothing to show, so not a place.)
	-- (2026-12-18, rows: a new page lists one row, Under you; every place's row is made, and
	-- listed as it's added. Was: all eight shown. Expectation-changed, pending the user's OK.)
	local made = 0
	for _, row in pairs(rows) do if row.name then made = made + 1 end end
	Check(count == 1 and made >= 8 and rows.Sound ~= nil and rows.You.name:IsShown() and #places == 7 and places[2] == "Self"
		and places[3] == "Plate" and places[4] == "Frame",
		("a row per place made (%d), one listed (%d), Self highlight second, Target frame after Nameplate"):format(made, count))
	Check(ns.rangeLookTabs == nil, "no look tabs any more")
	local function Names(list)
		local names = {}
		for _, item in ipairs(list and rawget(list, "rangeLookItems") or {}) do names[#names + 1] = item.text end
		return table.concat(names, ", ")
	end
	local rangeOk = true
	for _, place in ipairs({ "You", "Self", "Plate", "Frame", "Edge", "Camera", "Click" }) do
		local row = rows[place] or {}
		if not (row.look and row.range and row.when) then rangeOk = false end
	end
	Check(rangeOk, "every row, Click's too: its Look, Range and When")
	-- (Spell icon its own choice since 2026-12-03; March and Halo, the game's
	-- art, 2026-12-10; each art its own entry since 2026-12-11.)
	local got = Names(rows.You and rows.You.look)
	Check(got:find("^None, Spell icon, Trail of dots, Trail of chevrons, Reticle, Ripple, March: Gold chevrons, ") ~= nil
		and got:find("Halo: Spinner$") ~= nil, "Under you's list: each art its own (" .. got .. ")")
	got = Names(rows.Plate and rows.Plate.look)
	Check(got:find("Arrows, Arrows: Pointers", 1, true) ~= nil and got:find("Beacon: Diamond", 1, true) ~= nil,
		"Nameplate's list: Pointers and the beacon's marks in it, none hid on Style (" .. got .. ")")
	got = Names(rows.Frame and rows.Frame.look)
	-- (Each of the ring's animations its own entry, 2026-12-12.)
	Check(got == "None, Faded portrait, Portrait ring: Still, Portrait ring: Sweep, Portrait ring: Breathe, Portrait ring: Live tips, "
		.. "Portrait ring: Closing echo, Portrait ring: Chase, Portrait ring: Turning dashes",
		"Target frame's list: None, Faded portrait, the Portrait ring's seven animations (" .. got .. ")")
	got = Names(rows.Edge and rows.Edge.look)
	Check(got == "None, Vignette, Letterbox squeeze", "Screen edge's list: None, Vignette, Letterbox squeeze (" .. got .. ")")
	Check(Names(rows.Click and rows.Click.look) == "None, Ring, Tracer, Bolt, Lightning", "Click's list: None, Ring, Tracer, Bolt, Lightning")
	got = Names(rows.Self and rows.Self.look)
	Check(got == "None, Circle, Outline, Icon, Circle and outline, Circle and icon, Outline and icon, Circle, outline and icon",
		"Self highlight's list: the game's parts, each mix its own (" .. got .. ")")
	-- Its tiles: Circle and icon switches it on with those parts; None off, parts kept.
	-- (The popup's tiles made on its first open, since 2026-12-11's pickers.)
	-- (Atlases with a size, as the game's: the look scenes keep its proportions.)
	C_Texture.GetAtlasInfo = function(atlas) -- luacheck: ignore 122
		return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7,
			width = 40, height = 60 }
	end
	Check(ns.rangePlaceOpen ~= nil and ns.rangePlaceOpen("Self", "look") ~= nil, "Self highlight's Look picker opens its popup")
	local tiles = ns.rangePlaceTiles or {}
	local function SelfTile(text)
		for _, tile in ipairs(tiles.Self or {}) do if tile.lookItem and tile.lookItem.text == text then return tile end end
	end
	local was = { ns.db.rangeLookSelfHighlight, ns.db.rangeLookSelfHighlightCircle, ns.db.rangeLookSelfHighlightOutline,
		ns.db.rangeLookSelfHighlightIcon }
	ns.db.handleRangeHint = true
	local tile = SelfTile("Circle and icon")
	if tile and tile:GetScript("OnClick") then tile:GetScript("OnClick")(tile) end
	Check(ns.db.rangeLookSelfHighlight == true and ns.db.rangeLookSelfHighlightCircle == true
		and ns.db.rangeLookSelfHighlightOutline == false and ns.db.rangeLookSelfHighlightIcon == true
		and ns.RangePlaceOn("Self"), "Self highlight's Circle and icon tile: on, its parts Circle and Icon, its row asked")
	tile = SelfTile("None")
	if tile and tile:GetScript("OnClick") then tile:GetScript("OnClick")(tile) end
	Check(ns.db.rangeLookSelfHighlight == false and ns.db.rangeLookSelfHighlightIcon == true and not ns.RangePlaceOn("Self"),
		"Self highlight's None tile: off (its parts kept), its row not asked")
	ns.db.rangeLookSelfHighlight, ns.db.rangeLookSelfHighlightCircle, ns.db.rangeLookSelfHighlightOutline,
		ns.db.rangeLookSelfHighlightIcon = was[1], was[2], was[3], was[4]
	-- The tiles: one per look (since 2026-12-11's pickers), the arts as
	-- swatches; the Arrows tile leaves the popup open, its Pointers swatch
	-- picks the art and closes it.
	ns.db.handleRangeHint = true
	local function Click(frame)
		local fn = frame and frame:GetScript("OnClick")
		if fn then fn(frame, "LeftButton") end
	end
	Click(rows.Plate.look)
	local pop = ns.rangePlacePopup
	Check(pop ~= nil and pop:IsShown() and pop.anchor == rows.Plate.look, "the plate's Look picker: its popup open on it")
	tiles = ns.rangePlaceTiles or {}
	Check(tiles.Plate and #tiles.Plate == #(rows.Plate.look.tileItems or {})
		and #tiles.Plate < #(rows.Plate.look.rangeLookItems or {}), ("a tile per Nameplate look, not per art (%d tiles, %d entries)")
		:format(tiles.Plate and #tiles.Plate or 0, #(rows.Plate.look.rangeLookItems or {})))
	local arrows
	for _, tile in ipairs(tiles.Plate or {}) do if tile.lookValue == "arrows" then arrows = tile end end
	Click(arrows)
	Check(ns.db.rangeLookPlate == "arrows" and pop:IsShown(), "the Arrows tile: Arrows picked, the popup still open")
	local pointers
	for _, swatch in ipairs(ns.rangePlaceSwatches and ns.rangePlaceSwatches.Plate and ns.rangePlaceSwatches.Plate.arrows or {}) do
		if swatch.value == "arrows|pointers" then pointers = swatch end
	end
	Click(pointers)
	Check(ns.db.rangeLookPlate == "arrows" and ns.db.rangeLookArrowsArt == "pointers" and not pop:IsShown(),
		("the Pointers swatch: its art Pointers, the popup closed (%s, %s)"):format(tostring(ns.db.rangeLookPlate),
		tostring(ns.db.rangeLookArrowsArt)))
	-- Under you's and Nameplate's tiles: each look a scene (2026-12-12, the
	-- user: "a little cheap": one 20 px piece, the reticle half its top row).
	-- How many pieces each draws, and only what's drawn shown.
	local PIECES = { You = { spell = { 0, 1 }, ["trail:dots"] = { 3, 0 }, ["trail:chevrons"] = { 3, 0 }, reticle = { 5, 0 },
		ripple = { 3, 0 }, march = { 0, 3 }, halo = { 0, 1 } },
		Plate = { brackets = { 4, 2 }, arrows = { 0, 4 }, beacon = { 0, 3 } } }
	ns.db.rangeLookBracketsArt = "ours"
	for place, wants in pairs(PIECES) do
		ns.rangePlaceOpen(place, "look")
		ns.rangePlaceClose()
		local wrong, seen = {}, 0
		for _, t in ipairs(tiles[place] or {}) do
			local want = wants[t.lookValue]
			if want then
				seen = seen + 1
				local s = t.scene
				if not (s and s.drew and s.ours.used == want[1] and s.game.used == want[2]) then
					wrong[#wrong + 1] = ("%s %s/%s"):format(t.lookValue, tostring(s and s.ours.used), tostring(s and s.game.used))
				end
			elseif t.scene and t.scene.drew then
				wrong[#wrong + 1] = tostring(t.lookValue) .. " drew something"
			end
		end
		local count = 0
		for _ in pairs(wants) do count = count + 1 end
		Check(seen == count and #wrong == 0, ("%s's tiles: each look its whole scene (%d of %d; %s)"):format(place, seen, count,
			table.concat(wrong, ", ")))
	end
	-- Brackets: ours, then the game's corners and back: the other kind's put away.
	do
		local scene = ns.MakeRangeLookScene(UIParent)
		scene:Draw("brackets", "ours")
		local a = scene.ours.used
		scene:Draw("brackets", "bold")
		local b, c = scene.ours.used, scene.game.used
		Check(a == 4 and b == 0 and c == 6, ("Brackets' art changed: its corners swapped (%d, then %d and %d)"):format(a, b, c))
		Check(scene:Draw("none") == false and scene.game.used == 0, "None: nothing drawn")
	end
	-- The same picker clicked twice: open, then closed.
	Click(rows.Plate.look)
	local opened = pop:IsShown()
	Click(rows.Plate.look)
	Check(opened and not pop:IsShown(), "the same picker again closes its popup")
	-- Esc closes it (the window's own Esc kept from it).
	Click(rows.Plate.look)
	local key = pop:GetScript("OnKeyDown")
	if key then key(pop, "ESCAPE") end
	Check(not pop:IsShown(), "Esc closes the popup")
	-- A click elsewhere closes it.
	Click(rows.Plate.look)
	local event = pop:GetScript("OnEvent")
	pop.IsMouseOver = function() return false end
	rows.Plate.look.IsMouseOver = function() return false end
	if event then event(pop, "GLOBAL_MOUSE_DOWN", "LeftButton") end
	Check(not pop:IsShown(), "a click elsewhere closes the popup")
	-- No dropdowns since 2026-12-11 (the user: "all the dropdowns are kind of
	-- ugly"): Alerts and Show in tabs; a row per place, its pickers saying
	-- what's picked; their popups the spells as icons, the When as four buttons.
	do
		Check(ns.rangeVisionPickTab ~= nil, "Alerts and Show in: the page's two tabs")
		rows.Plate.look:Refresh()
		local said = rows.Plate.look:GetText() or ""
		Check(said == "Arrows: Pointers", "Nameplate's Look picker says its look (" .. said .. ")")
		-- Search, the look picked: the match lands on its stand-in (an
		-- openSection over it), not on the picker saying the same words (q825a:
		-- search keeps a text's first match, the popup never opened).
		if ns.BuildSearchIndex then
			local entries = ns.BuildSearchIndex({ { canvas = ns.SettingsPageCanvas("Range Vision"), key = "Range Vision",
				name = "Range Vision" } }) or {}
			local hit, holder
			for _, entry in ipairs(entries) do if entry.text == "Arrows: Pointers" then hit = entry end end
			local object = hit and hit.edges and hit.edges.top
			while object and not holder do
				if rawget(object, "openSection") then holder = object end
				object = object:GetParent()
			end
			Check(holder ~= nil and rows.Plate.look.searchSkip == true,
				("search, Arrows: Pointers picked: found %s, on a stand-in that opens its popup %s"):format(tostring(hit ~= nil),
				tostring(holder ~= nil)))
		end
		rows.Plate.when:Refresh()
		said = rows.Plate.when:GetText() or ""
		Check(said == "While out", "Nameplate's When picker says While out (" .. said .. ")")
		ns.db.rangeLookEdge = "none"
		rows.Edge.look:Refresh()
		rows.Edge.range:Refresh()
		Check(rows.Edge.look:GetText() == "None" and rows.Edge.range:GetText() == "-",
			("a place with no look: None, its Range \"-\" (%s, %s)"):format(tostring(rows.Edge.look:GetText()),
			tostring(rows.Edge.range:GetText())))
		-- When: four buttons, a click picks it and closes.
		Click(rows.Plate.when)
		local pills = ns.rangePlaceWhens and ns.rangePlaceWhens.Plate or {}
		Check(#pills == 6 and pop:IsShown(), ("Nameplate's When: six buttons in the popup (%d)"):format(#pills))
		for _, pill in ipairs(pills) do
			if pill.whenValue == "arrive" then Click(pill) end
		end
		Check(ns.db.rangePlaceWhenPlate == "arrive" and not pop:IsShown(),
			"the Coming in button: Nameplate's When Coming into range, closed (" .. tostring(ns.db.rangePlaceWhenPlate) .. ")")
		ns.db.rangePlaceWhenPlate = nil
		-- Range: Auto, Melee, then the bars' attacks, as buttons; a click picks one.
		Click(rows.Plate.range)
		local strip = ns.rangePlaceSpells and ns.rangePlaceSpells.Plate
		if strip then strip:Refresh() end
		local buttons = strip and rawget(strip, "buttons") or {}
		local first, second = buttons[1], buttons[2]
		Check(first and first.entry and first.entry.value == "auto" and second and second.entry
			and second.entry.value == "melee", "Nameplate's Range: Auto, then Melee, as buttons")
		if second and second:GetScript("OnClick") then second:GetScript("OnClick")(second) end
		Check(ns.db[ns.RangeHintSpellKey("Plate")] == "melee", "the Melee button: Nameplate checks melee range")
		ns.db[ns.RangeHintSpellKey("Plate")] = nil
		-- Click's When: three buttons, its own (the user, 2026-12-12); no ring
		-- tick, no Test of its own in its row.
		do
			local was = ns.db.rangeLookClick
			ns.db.rangeLookClick = "ring"
			if ns.RefreshOptions then ns.RefreshOptions() end
			Click(rows.Click.when)
			local names, outPill = {}, nil
			for _, pill in ipairs(ns.rangePlaceWhens and ns.rangePlaceWhens.Click or {}) do
				names[#names + 1] = pill.whenValue
				if pill.whenValue == "out" then outPill = pill end
			end
			Check(table.concat(names, ",") == "any,out,in", "Click's When: Every click, While out, While in (" .. table.concat(names, ",") .. ")")
			if outPill then Click(outPill) end
			Check(ns.db.rangePlaceWhenClick == "out" and not pop:IsShown(), "its While out button: picked, closed")
			Check(ns.DEFAULTS.rangePlaceWhenClick == "any", "Click's When starts on Every click")
			ns.db.rangePlaceWhenClick, ns.db.rangeLookClick = nil, was
		end
		Check(rows.Click.ring == nil and rows.Click.test == nil, "Click's row: no ring tick, no Test of its own")
		-- The Alerts tab off: every look off, as the page's switch.
		local tabKey = "tabOn:" .. ns.RANGE_ALERTS_TABS .. ":1"
		ns.db.handleRangeHint = true
		ns.db[tabKey] = false
		Check(not ns.RangeHintOn(), "the Alerts tab off: Range Vision off")
		ns.db[tabKey] = nil
		Check(ns.RangeHintOn(), "the Alerts tab on: back")
	end
	ns.db.rangeLookArrowsArt = nil
	if ns.rangePlaceClose then ns.rangePlaceClose() end
	-- (One Test: the walk's, Click's two clicks in it, 2026-12-12.)
	Check(ns.rangeLookTests and #ns.rangeLookTests == 1, "one Test on the page: the walk's")
	-- (On the preview, by Pause, the user 2026-12-12. Where it sits: the Menu
	-- Lab; the stand-in here gives every frame one anchor and width.)
	do
		local test = ns.rangeLookTests[1]
		local preview = test:GetParent()
		Check(preview.testButton == test and preview.pauseButton ~= nil and preview.pauseButton:GetParent() == preview,
			"the Test is on the preview, with its Pause")
		ns.RangeLooks.Test(true)
		preview:Refresh()
		Check(test:GetText() == ns.L["Stop"], "the Test reads Stop while it plays (" .. tostring(test:GetText()) .. ")")
		ns.RangeLooks.Test(false)
		preview:Refresh()
		Check(test:GetText() == ns.L["Test"], "the Test reads Test once stopped (" .. tostring(test:GetText()) .. ")")
	end
	ns.db.handleRangeHint = true
	-- (No palette beside a look since 2026-12-16: none made.)
	Check(next(ns.rangeLookPalettes or {}) == nil, "no palette beside any look")
	-- Its tab switched off: its look off on the screen; on again: back. (The
	-- cause of qda23's 16 fails: the player's tabs off. The palette's greying
	-- with it is the kit test's: this stand-in's menu refreshes only pages on
	-- screen, none here.)
	-- (The tabs' switches gone, 2026-12-11: one left off from before reads as
	-- nothing now; Migrations.lua set that place's looks to None.)
	local tabKey = ("tabOn:%s:%d"):format(ns.RANGE_LOOK_TABS, 1)
	ns.db.rangeLookYou = "trail:dots"
	ns.db[tabKey] = false
	Check(RL.On("rangeLookTrail"), "an old Under you tab switch left off no longer hides the trail")
	ns.db[tabKey] = nil
	local shWas = ns.db.rangeLookSelfHighlight
	-- (Self highlight on: its own row asked, Under you's not.)
	ns.db.rangeLookYou, ns.db.rangeLookSelfHighlight = "none", true
	Check(not RL.On("rangeLookTrail") and not ns.RangePlaceOn("You") and ns.RangePlaceOn("Self"),
		"Under you set to None, Self highlight on: the trail off, Under you not asked, Self highlight's row asked")
	ns.db.rangeLookYou, ns.db.rangeLookSelfHighlight = "trail:dots", shWas
	Check(RL.On("rangeLookTrail") and ns.RangePlaceOn("You"), "Under you's trail picked again: on, the place asked")
end

-- Self highlight (Under you's tick, 2026-12-10, the user: "maybe we could
-- have a range vision tab for self highlight?"): the game's Self Highlight
-- held while out of range (its parts as its style picks), yours back in
-- range, with the tick off and with no target; CineMode's "Self highlight
-- off" lets go while it holds; a client without the setting: never on.
do
	local function Yours()
		return cvars.findYourselfAnywhere == "0" and cvars.findYourselfModeCircle == "0"
			and cvars.findYourselfModeOutline == "1" and cvars.findYourselfModeIcon == "0"
	end
	local function Now()
		return ("anywhere %s circle %s outline %s icon %s, held %s"):format(tostring(cvars.findYourselfAnywhere),
			tostring(cvars.findYourselfModeCircle), tostring(cvars.findYourselfModeOutline),
			tostring(cvars.findYourselfModeIcon), tostring(ns.RangeSelfHighlightHeld()))
	end
	ns.db.handleRangeHint = true
	ns.db.rangeHintStyle = false -- (its style as it starts: Circle only)
	ns.db.rangeLookSelfHighlight = true
	Check(ns.DEFAULTS.rangeLookSelfHighlight == false and ns.DEFAULTS.rangeLookSelfHighlightCircle == true
		and ns.DEFAULTS.rangeLookSelfHighlightOutline == false and ns.RangeLookTab("rangeLookSelfHighlight") == 6,
		"Self highlight: its own row (tab 6), off to start with, Circle only")
	-- (CineMode's off holding it first, as in CineMode with the HUD row hiding it.)
	ns.ApplyCVarSet(ns.selfHighlightCVars, true)
	Check(cvars.findYourselfAnywhere == "0" and cvars.findYourselfInRaid == "0",
		"Self highlight: CineMode's off holds it to start with (" .. Now() .. ")")
	answer[116], answer[133], answer[2136] = false, false, false
	Target(true)
	RL.Wake()
	Run(1)
	Check(ns.RangeSelfHighlightHeld() and cvars.findYourselfAnywhere == "1" and cvars.findYourselfModeCircle == "1"
		and cvars.findYourselfModeOutline == "0" and cvars.findYourselfModeIcon == "0",
		"Self highlight: out of range, the game's circle on (" .. Now() .. ")")
	Check(not ns.selfHighlightCVars.active and cvars.findYourselfInRaid == "1",
		"Self highlight: CineMode's off let go first, your raid and battleground ones back")
	Check(ns.db.savedCVars.findYourselfModeOutline == "1" and ns.db.savedCVars.findYourselfAnywhere == "0",
		"Self highlight: yours saved under it (outline " .. tostring(ns.db.savedCVars.findYourselfModeOutline) .. ")")
	-- Its parts changed while held: written again.
	ns.db.rangeHintStyle, ns.db.rangeLookSelfHighlightIcon = true, true
	RL.Wake()
	Run(0.3)
	Check(cvars.findYourselfModeIcon == "1" and cvars.findYourselfModeCircle == "1" and ns.RangeSelfHighlightHeld()
		and ns.db.savedCVars.findYourselfModeOutline == "1",
		"Self highlight: Icon picked while held, written at once, yours still saved (" .. Now() .. ")")
	ns.db.rangeLookSelfHighlightIcon = nil
	RL.Wake()
	Run(0.3)
	-- In range: yours back, CineMode's rule asked again at once.
	ns.cvarsSeen.at = 0
	answer[116], answer[133] = true, true
	Run(1)
	Check(not ns.RangeSelfHighlightHeld() and Yours() and ns.db.savedCVars.findYourselfModeOutline == nil,
		"Self highlight: in range, yours back (" .. Now() .. ")")
	Check(ns.cvarsSeen.at == -math.huge, "Self highlight: CineMode's rule asked again at its next pass")
	-- The tick off while held: yours back.
	answer[116], answer[133] = false, false
	Run(1)
	local heldAgain = ns.RangeSelfHighlightHeld()
	ns.db.rangeLookSelfHighlight = false
	ns.RangeLooksSettingsTick()
	Run(0.3)
	Check(heldAgain and not ns.RangeSelfHighlightHeld() and Yours(),
		("Self highlight: held out of range again (%s), the tick off lets go (%s)"):format(tostring(heldAgain), Now()))
	-- No target: not held.
	ns.db.rangeLookSelfHighlight = true
	ns.RangeLooksSettingsTick()
	Target(false)
	Run(1)
	Check(not ns.RangeSelfHighlightHeld() and Yours(), "Self highlight: no target, not held (" .. Now() .. ")")
	-- A client without the setting: never on.
	local had = cvars.findYourselfAnywhere
	cvars.findYourselfAnywhere = nil
	Check(not RL.On("rangeLookSelfHighlight"), "Self highlight: a client without findYourselfAnywhere, the tick never on")
	cvars.findYourselfAnywhere = had
	ns.db.rangeLookSelfHighlight = false
	ns.RangeLooksSettingsTick()
end

-- The looping motions go out and back as two moves, never the game's BOUNCE
-- (it jumps for a frame as it turns; the user, 2026-12-12, of the Beacon's
-- circle: "glitches out a bit as it gets to the largest size").
do
	local function Recorder()
		local group = { anims = {} }
		function group.SetLooping(_, how) group.loop = how end
		function group.CreateAnimation(_, kind)
			local a = { kind = kind }
			a.SetScale = function(_, x, y) a.x, a.y = x, y end
			a.SetOffset = a.SetScale
			a.SetDuration = function(_, s) a.seconds = s end
			a.SetSmoothing = function(_, how) a.smooth = how end
			a.SetOrder = function(_, n) a.order = n end
			a.SetOrigin = function(_, point) a.origin = point end
			group.anims[#group.anims + 1] = a
			return a
		end
		return { CreateAnimationGroup = function() return group end }, group
	end
	local MIRROR = { IN = "OUT", IN_OUT = "IN_OUT" }
	for _, case in ipairs({ { "pulse", "Scale", 1.25, 1.25, "BOTTOM" }, { "spin", "Scale", 0.04, 1, "CENTER" }, { "bob", "Translation", 0, 5 } }) do
		local tex, group = Recorder()
		ns.RangeLookMotion(tex, case[1])
		local out, back = group.anims[1], group.anims[2]
		local closes = out and back and #group.anims == 2 and out.order == 1 and back.order == 2 and out.seconds == back.seconds
			and out.kind == case[2] and back.kind == case[2] and out.x == case[3] and out.y == case[4]
			and out.origin == case[5] and back.origin == case[5] and back.smooth == MIRROR[out.smooth]
		if closes and case[2] == "Scale" then
			closes = math.abs(out.x * back.x - 1) < 1e-9 and math.abs(out.y * back.y - 1) < 1e-9
		elseif closes then
			closes = out.x + back.x == 0 and out.y + back.y == 0
		end
		Check(group.loop == "REPEAT" and closes, ("Beacon %s: out and back to where it began, no BOUNCE (%s)"):format(case[1], tostring(group.loop)))
	end
	local bounces = 0
	for line in io.lines("Visions/RangeLooks.lua") do
		if line:find('SetLooping("BOUNCE")', 1, true) then bounces = bounces + 1 end
	end
	Check(bounces == 0, ("Range Vision's looks: no BOUNCE looping (%d)"):format(bounces))
end

print(failed == 0 and ("ALL PASS " .. client) or (failed .. " FAILED " .. client))
if failed > 0 then os.exit(1) end

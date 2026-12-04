-- Range Hint's looks (Visions/RangeLooks.lua, Tools/range-looks-plan.md), offline
-- (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangelooks.lua [forever|retail]
-- Steps from your bars (each attack at least as long as your spell that
-- doesn't reach), each look shown out of range and gone in range, the
-- one-shots (ripples, edge flash) on coming into range, the nameplate looks
-- only with a plate, each tab's switch, the chevron's tick, the camera put
-- back. PASS or FAIL lines.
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
	test_cameraTargetFocusEnemyStrengthPitch = "0.3" }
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
for _, set in ipairs({ F.warm, F.flashEdges }) do for _, t in pairs(set) do Track(t) end end
for _, t in ipairs({ F.ringYou, F.haze, F.barTop, F.barBottom,
	F.topGlow, RH.mark }) do Track(t) end
local function A(t) return t._a or 0 end
local function Count(list) local n = 0 for _, t in ipairs(list) do if A(t) > 0.5 then n = n + 1 end end return n end

-- Defaults: one look at a time per tab (the user, 2026-12-02): today's chevron
-- under you, nothing else; the in-range ticks off.
local Set = ns.RangeLookSet
Check(ns.DEFAULTS.rangeLookYou == "chevron" and ns.DEFAULTS.rangeLookPlate == "none"
	and ns.DEFAULTS.rangeLookEdge == "none" and ns.DEFAULTS.rangeLookCamera == "none", "starts: the chevron, nothing else")
Check(ns.DEFAULTS.rangeLookRippleYou == false and ns.DEFAULTS.rangeLookEdgeFlash == false, "starts: no ripple, no flash")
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
	Check(plateList == "none,brackets" and #gone == 0, ("Nameplate: only None and Lock-on brackets (%s; left: %s)"):format(
		tostring(plateList), #gone > 0 and table.concat(gone, ", ") or "none"))
end
Check(ns.DEFAULTS.rangeLookTrailShape == nil and ns.DEFAULTS.rangeLookTrail == nil, "no Trail tick or Shape left")

local function Run(seconds)
	local t = 0
	while t < seconds do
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
ns.db.rangeHintSpellMAGE = 116 -- (Frostbolt 30: Fireball 35 counts too, Fire Blast 20 doesn't)
RH.frame:Show()
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge = "trail:dots", "brackets", "warm"
ns.db.rangeLookRippleYou, ns.db.rangeLookEdgeFlash = true, true
ns.RangeLooksRefresh()

-- One per tab: picking one turns the tab's other off.
Check(RL.On("rangeLookTrail") and not RL.On("rangeLookMark"), "Under you: the trail picked, so no chevron")
Check(RL.On("rangeLookBrackets"), "Nameplate: brackets picked")
Check(RL.On("rangeLookEdgeWarm") and not RL.On("rangeLookEdgeHaze"), "Screen edge: warm picked, the others off")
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
Check(A(RH.mark) == 0, "the chevron hidden: the trail is Under you's one look")
Check(A(F.corners[1]) > 0.5, "the plate: brackets")
Check(F.warm.TOP:IsShown() and A(F.haze) == 0 and not F.topGlow:IsShown() and A(F.barTop) == 0,
	"the edges: the warm edge only (gradients shown, not faded: rule forever.texture.gradient-keeps-alpha)")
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
for _, each in ipairs({
	{ "rangeLookEdgeHaze", function() return A(F.haze) > 0.3 and not F.warm.TOP:IsShown() end, "focus pull alone" },
	{ "rangeLookLetterbox", function() return A(F.barTop) > 0.5 and A(F.haze) == 0 end, "letterbox alone" },
	{ "rangeLookEdgeTop", function() return F.topGlow:IsShown() and A(F.barTop) == 0 end, "top edge alone" },
}) do
	Set(each[1], true)
	Run(0.6)
	Check(each[2](), each[3])
end
Set("rangeLookBrackets", true)
Set("rangeLookEdgeWarm", true)
for shape, check in pairs({ chevrons = 2, arc = 2 }) do
	Set("rangeLookTrail", true, shape)
	Run(0.3)
	Check(ns.db.rangeLookYou == "trail:" .. shape and Count(F.pips) == check, "trail as " .. shape .. ": two marks")
end
Set("rangeLookTrail", true, "dots")

-- One step: Fireball reaches, Frostbolt doesn't.
answer[133] = true
Run(1)
s = RH.State()
Check(s.steps == 1, "one step out (" .. tostring(s.steps) .. ")")
Check(Count(F.pips) == 1, "trail: one mark")

-- In range: everything goes, the one-shots fire.
answer[116] = true
Run(0.15)
local st = RL.State()
Check(st.rippleYou > 0 and st.flash > 0, "coming into range: the ripple and the edge flash fire")
Run(1.5)
Check(Count(F.pips) == 0 and A(F.corners[1]) == 0, "in range: trail and brackets gone")
Check(not F.warm.TOP:IsShown(), "in range: the warm edge hidden")
Check(A(F.ringYou) == 0 and not F.flashEdges.TOP:IsShown(), "the one-shots are over")

-- The chevron picked again: back, the trail gone.
answer[116], answer[133] = false, false
Set("rangeLookMark", true)
Run(1.5)
Check(RH.State().out and A(RH.mark) > 0.5 and Count(F.pips) == 0, "chevron picked: the mark back, no trail")
-- Spell icon (its own choice since 2026-12-03, the user): the same mark up,
-- the trail still gone; Mark's choice off.
Set("rangeLookSpell", true)
Run(1.5)
Check(ns.db.rangeLookYou == "spell" and not RL.On("rangeLookMark") and RH.State().out and A(RH.mark) > 0.5
	and Count(F.pips) == 0, "Spell icon picked: the mark up as the spell's icon, no trail")
Check(ns.RangeMarkShape and ns.RangeMarkShape() == "icon", "Spell icon picked: drawn as the icon ("
	.. tostring(ns.RangeMarkShape and ns.RangeMarkShape()) .. ")")
Set("rangeLookSpell", false)
Run(1)
Check(ns.db.rangeLookYou == "none" and A(RH.mark) == 0, "Spell icon off: no mark")
Set("rangeLookMark", true)
Set("rangeLookMark", false)
Run(1)
Check(ns.db.rangeLookYou == "none" and A(RH.mark) == 0, "None under you: no mark")
Set("rangeLookTrail", true, "dots")

-- A tab off: everything on it off.
ns.db["tabOn:Range Hint/looks:2"] = false
Run(0.5)
Check(not F.plate:IsShown(), "Nameplate tab off: nothing on the plate")
ns.db["tabOn:Range Hint/looks:2"] = nil
Run(0.5)
Check(F.plate:IsShown(), "Nameplate tab on again: back")

-- No plate: the nameplate looks skip, the rest go on.
hasPlate = false
ns.RangeLooksRefresh()
Run(0.5)
Check(not F.plate:IsShown() and Count(F.pips) == 2, "no plate: nameplate looks skip, the trail stays")
hasPlate = true

-- The camera, one at a time: breathes out a step out of range, back in
-- range; then leans and puts your settings back.
ns.db.rangeLookYou, ns.db.rangeLookPlate, ns.db.rangeLookEdge = "none", "none", "none"
ns.db.rangeLookRippleYou, ns.db.rangeLookEdgeFlash = false, false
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
-- a setting changed changes its look; its defaults are today's.
Check(ns.DEFAULTS.rangeLookTrailMost == 4 and ns.DEFAULTS.rangeLookTrailSpacing == 18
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
ns.db.rangeLookTrailMost = 1
Run(0.3)
Check(Count(F.pips) == 1, "Most marks 1: one mark")
ns.db.rangeLookTrailMost = nil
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
ns.db.rangeLookTrailMost = 1
Run(0.3)
Check(ns.RangeLookStyle("Trail", "Most") == 4, "Range Hint Style off: its settings read as they start ("
	.. tostring(ns.RangeLookStyle("Trail", "Most")) .. ")")
ns.db.rangeHintStyle, ns.db.rangeLookTrailMost = true, nil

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
-- press (Tab): no line. Its tick off: no line. Its own setting names apart
-- from its tick's.
Check(ns.DEFAULTS.rangeLookClickLine == false and ns.DEFAULTS.rangeLookClickShape == "streak"
	and ns.DEFAULTS.rangeLookClickSpeed == 0.35, "Click line starts off; a streak, 0.35 s to you, its own settings apart from its tick")
for _, t in ipairs(F.clickDots) do Track(t) end
Track(F.clickRing)
local function ClickDots() local n = 0 for _, t in ipairs(F.clickDots) do if A(t) > 0.3 then n = n + 1 end end return n end
-- (The stand-ins' frames: places to measure from.)
F.you.GetCenter = function() return 600, 200 end
F.you.GetEffectiveScale = function() return 1 end
F.clickLayer.GetEffectiveScale = function() return 1 end
F.clickLayer.GetLeft = function() return 0 end
F.clickLayer.GetBottom = function() return 0 end
GetCursorPosition = function() return 900, 700 end -- luacheck: ignore 121
ns.db.rangeLookClickLine = true
local clock2 = 500
GetTime = function() return clock2 end -- luacheck: ignore 121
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
Check(ClickDots() >= 2, "a quick streak on its way (" .. ClickDots() .. " lit)")
Run(0.6)
Check(ClickDots() == 0 and RL.ClickState() == nil, "gone once its tail reaches you (0.35 s, tail 0.35)")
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
	F.clickDots[1].SetVertexColor = function(_, r2, g2, b2) dotC[1], dotC[2], dotC[3] = r2, g2, b2 end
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
	Check(outR and math.abs(outR - 0.43) > 0.05, ("clicked out of range: the ring in its out of range color (%s)"):format(tostring(outR)))
	Target(false)
	Run(0.1)
	Check(RL.ClickState() ~= nil and A(F.clickRing) > 0, "the target cleared: the ring still fading")
	Check(ringC[1] == outR and ringC[2] == outG and ringC[3] == outB and dotC[1] == outDot,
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
	Check(inR and math.abs(inR - 0.43) < 0.01 and ringC[1] == inR,
		("in range, then cleared: the In range color kept (%s to %s)"):format(tostring(inR), tostring(ringC[1])))
	Run(1.5)
	ns.db.rangeLookClickRing, ns.db.rangeLookClickRingLength = nil, nil
	F.clickRing.SetVertexColor, F.clickDots[1].SetVertexColor = nil, nil
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	clock2 = clock2 + 5
	Target(true)
	Run(0.3)
	UnitIsUnit = realUnitIsUnit -- luacheck: ignore 121
	GetCursorPosition = function() return 900, 700 end -- luacheck: ignore 121
end
-- Its own tab (the fifth, 2026-12-03): that tab off, no line; its Test draws
-- one pretend click, only with the tick and tab on.
local CLICK_TAB = ("tabOn:%s:%d"):format(ns.RANGE_LOOK_TABS, 5)
ns.db[CLICK_TAB] = false
Check(not RL.On("rangeLookClickLine"), "Click line tab off: the look off")
clock2 = clock2 + 5
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
clock2 = clock2 + 0.1
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(RL.ClickState() == nil, "Click line tab off: a click draws no line")
Check(RL.ClickTest() == false and RL.ClickState() == nil, "Click line tab off: its Test draws nothing")
ns.db[CLICK_TAB] = nil
Check(RL.On("rangeLookClickLine"), "Click line tab on again: the look on")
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
-- Click ring and Line, two ticks (the user, 2026-12-03: "some people just
-- wanting a click but not maybe a line"): each alone, both off.
local function ClickNow()
	clock2 = clock2 + 5
	target.exists = false
	wow.Fire("PLAYER_TARGET_CHANGED")
	wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	clock2 = clock2 + 0.1
	target.exists = true
	wow.Fire("PLAYER_TARGET_CHANGED")
end
ns.db.rangeLookClickLine, ns.db.rangeLookClickRing = false, true
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
Check(ns.rangeClickProbe.drawn == true, "Click ring alone: a click is taken")
Run(0.05)
Check(A(F.clickRing) > 0.1 and ClickDots() == 0, ("Click ring alone: the ring, no line (ring %.2f, %d dots)"):format(
	A(F.clickRing), ClickDots()))
Run(1.5)
Check(RL.ClickState() == nil and A(F.clickRing) == 0, "Click ring alone: gone by itself")
-- Click ring's own style (the user, 2026-12-03: "didnt we separate?"): its
-- Length, Size and color its own, the line's style not read for it.
Check(ns.DEFAULTS.rangeLookClickRingLength == 0.175 and ns.DEFAULTS.rangeLookClickRingSize == 1
	and ns.DEFAULTS.rangeLookClickRingOwn == false and ns.DEFAULTS.rangeLookClickRing == false,
	"Click ring's own style keys, starting as the line's was (0.175 s = half its 0.35 s), apart from its tick")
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
ns.db.rangeLookClickLine, ns.db.rangeLookClickRing = true, false
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
Run(0.1)
Check(A(F.clickRing) == 0 and ClickDots() >= 1, ("Line alone: the line, no ring (ring %.2f, %d dots)"):format(
	A(F.clickRing), ClickDots()))
Run(1.5)
-- The beam shapes (the user 2026-12-04: the streak "looks really dinky",
-- "build all 3"): a beam of Lines, no sprites; the bolt's flare rays; the
-- bolt and the lightning land under you with a flash and a ring after their
-- Speed, the tracer doesn't; all of it gone after; back to the streak, the
-- sprites again and no beam left.
do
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
	local function Cores() local n = 0 for _, seg in ipairs(F.clickBeams) do if A(seg.core) > 0.3 then n = n + 1 end end return n end
	local function Left() local n = 0 for _, t in ipairs(beamParts) do if A(t) > 0 then n = n + 1 end end return n end
	local headX
	local keptHeadPoint = F.clickHead.SetPoint
	F.clickHead.SetPoint = function(_, _, _, _, x) headX = x end
	local headAt = {}
	for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
		ns.db.rangeLookClickShape = shape
		if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
		ClickNow()
		Run(0.15)
		headAt[shape] = headX
		local cores = Cores()
		Check(cores >= 1 and ClickDots() == 0 and A(F.clickHead) > 0.3,
			("%s: a beam on its way, no sprites (%d pieces lit, %d sprites, head %.2f)"):format(shape, cores, ClickDots(),
			A(F.clickHead)))
		local rays = A(F.clickRays[1]) > 0.3 and A(F.clickRays[2]) > 0.3
		Check(rays == (shape == "bolt"), ("%s: flare rays on its head only for the bolt (%s)"):format(shape, tostring(rays)))
		if shape == "lightning" then
			local jag, kinked = RL.Rig().clickJag, 0
			for i = 1, 9 do if math.abs(jag[i]) > 0.5 then kinked = kinked + 1 end end
			Check(kinked >= 5 and jag[0] == 0 and jag[10] == 0, ("lightning: kinked along the way, its ends on the click and you (%d of 9)")
				:format(kinked))
		end
		Run(0.35) -- (0.5 s: its head at you 0.35 s in, the landing playing)
		local lands = A(F.clickHit) > 0.1 and A(F.clickFlash) > 0.1
		Check(lands == (shape ~= "tracer"), ("%s: %s (ring %.2f, flash %.2f)"):format(shape,
			shape == "tracer" and "no landing" or "lands under you with a ring and a flash", A(F.clickHit), A(F.clickFlash)))
		Run(1.5)
		Check(RL.ClickState() == nil and Left() == 0, ("%s: all of it gone after (%d parts left on)"):format(shape, Left()))
	end
	-- (The bolt speeds up: 0.15 s in it's further back than the tracer.)
	Check(headAt.bolt and headAt.tracer and headAt.bolt > headAt.tracer + 20,
		("bolt: speeds up as it flies (0.15 s in, its head at x %s, the tracer's %s, from 900 to 600)"):format(
		tostring(headAt.bolt), tostring(headAt.tracer)))
	F.clickHead.SetPoint = keptHeadPoint
	-- Cost: a flight's frames (after the click itself) make no more garbage
	-- than the streak's: every part made once, nothing new per frame.
	local function FlightKB(shape)
		ns.db.rangeLookClickShape = shape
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
	local base = FlightKB("streak")
	for _, shape in ipairs({ "tracer", "bolt", "lightning" }) do
		local kb = FlightKB(shape)
		Check(kb <= base + 0.05, ("%s: a flight's frames make no new garbage (%.2f KB, the streak %.2f KB)"):format(
			shape, kb, base))
	end
	ns.db.rangeLookClickShape = nil
	-- (Changed mid-flight: the beam cleared at once, the sprites take over.)
	ns.db.rangeLookClickShape = "bolt"
	ClickNow()
	Run(0.1)
	ns.db.rangeLookClickShape = nil
	if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
	Run(0.05)
	Check(Left() == 0 and ClickDots() >= 1, ("back to the streak mid-flight: no beam left (%d), the sprites (%d)"):format(
		Left(), ClickDots()))
	Run(1.5)
end
ns.db.rangeLookClickLine, ns.db.rangeLookClickRing = false, false
if ns.RangeLooksRefresh then ns.RangeLooksRefresh() end
ClickNow()
-- (Both off: the mouse and the target change aren't even listened to.)
local heard = RL.State().listening or {}
Check(not heard.GLOBAL_MOUSE_DOWN and not heard.GLOBAL_MOUSE_UP and not heard.PLAYER_TARGET_CHANGED and RL.ClickState() == nil,
	"both off: not listening for clicks, nothing drawn")
Check(RL.ClickTest() == false, "both off: the Test draws nothing")
ns.db.rangeLookClickLine, ns.db.rangeLookClickRing = nil, nil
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
-- Its tick off: a click draws nothing.
ns.db.rangeLookClickLine = false
wow.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
target.exists = false
wow.Fire("PLAYER_TARGET_CHANGED")
target.exists = true
wow.Fire("PLAYER_TARGET_CHANGED")
Check(RL.ClickState() == nil, "Click line off: no line")
-- Range Look Style off doesn't turn the tick off (it's the look's switch, not a style).
ns.db.rangeLookClickLine, ns.db.rangeHintStyle = true, false
Check(RL.On("rangeLookClickLine"), "Range Look Style off: Click line's tick still on")
ns.db.rangeLookClickLine, ns.db.rangeHintStyle = false, true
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
if ripple and ripple.Seek then
	for _, t in ipairs(ripple.rig.ringYou) do Track(t) end
	ripple:Seek(1.0)
	Check(A(ripple.rig.ringYou[1]) == 0, "Seek 1.0 (three steps out): no ripple yet")
	ripple:Seek(ripple.walkIn + 0.3)
	Check(A(ripple.rig.ringYou[1]) > 0.3, "Seek just in range: the ripple playing (" .. A(ripple.rig.ringYou[1]) .. ")")
	-- (Run q4cd5: Seek ran on to 1.5 s whatever t was, past the click line's streak.)
	local streak = ns.RangeLookPreview(UIParent, 480, "rangeLookClickLine")
	for _, t in ipairs(streak.rig.clickDots) do Track(t) end
	streak.rig.you.GetCenter = function() return 240, 40 end
	streak.rig.you.GetEffectiveScale = function() return 1 end
	streak.rig.clickLayer.GetEffectiveScale = function() return 1 end
	streak.rig.clickLayer.GetLeft = function() return 0 end
	streak.rig.clickLayer.GetBottom = function() return 0 end
	streak:Seek(streak.clickAt + 0.15)
	local lit = 0
	for _, t in ipairs(streak.rig.clickDots) do if A(t) > 0.05 then lit = lit + 1 end end
	Check(lit > 0, "Seek just after the preview's click: its streak on its way (" .. lit .. " lit)")
else
	Check(false, "the preview has Seek")
end

-- No target: it stops.
Target(false)
Run(1)
Check(not RL.State().watching, "no target: nothing runs")
-- The Settings tab's Test: a walk in with no target (3, 2, 1 steps, then in
-- range: the ripple), Stop while it plays, done by itself.
local clock = 0
GetTime = function() return clock end -- luacheck: ignore 121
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
ns.db.rangeLookRippleYou = true
ns.RangeLooksRefresh()
RL.Test()
Check(RL.Testing(), "Test: playing (its button reads Stop)")
Tick(1.2)
Check(Count(F.pips) == 3, "Test, no target: three steps out, three marks (" .. Count(F.pips) .. ")")
Tick(2.8)
Check(Count(F.pips) == 1, "Test: one step out, one mark (" .. Count(F.pips) .. ")")
Tick(0.6)
Check(RL.State().rippleYou > 0, "Test: in range, the ripple")
Tick(3)
Check(not RL.Testing() and Count(F.pips) == 0, "Test: over by itself, nothing left")
RL.Test()
Tick(0.5)
RL.Test()
Check(not RL.Testing(), "Test clicked again: stopped")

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
	ns.db.rangeLookYou, ns.db.rangeLookRippleYou = "reticle", false
	ns.RangeLooksRefresh()
	Check(RL.On("rangeLookReticle") and not RL.On("rangeLookMark") and not RL.On("rangeLookTrail"),
		"Reticle picked: Under you's one look, no chevron or trail")
	Check(not RL.State().needSteps, "Reticle: no steps asked (its rows are in or out of range, no other spell asked)")
	Check(ns.DEFAULTS.rangeLookYou == "chevron" and ns.DEFAULTS.rangeLookReticleFade == 0.28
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
	ns.db.rangeLookRippleYou, ns.db.rangeLookReticleMost = true, nil
end

-- Range Hint off: the looks off too.
ns.db.rangeLookYou = "trail:dots"
ns.db.handleRangeHint = false
Check(not RL.On("rangeLookTrail"), "Range Hint off: every look off")

-- The page: each tick under its section's heading (the user, 2026-12-03),
-- headings not inner tabs. Under you, Nameplate, Screen edge: Coming into
-- range; Camera none; Click line its own fifth tab (the user, 2026-12-03:
-- "its kind of both nameplate and under you"), its tick alone, no heading.
-- Hung in order: the list, the heading, its tick.
-- (The page made first: on first open since 2026-12-03, Options.lua's lazyPages.)
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangelooks test", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
do
	local heads = ns.rangeLookHeadings or {}
	-- (Nameplate: no heading since 2026-12-03, its ripple tick removed with the other plate looks.)
	local WANT = { { into = "Coming into range" }, {},
		{ into = "Coming into range" }, {}, {} }
	local function AnchorOf(region) return region and anchorOf[region] or nil end
	local tickOf = {}
	for _, host in ipairs(ns.rangeLookTabs and ns.rangeLookTabs.hosts or {}) do
		for _, child in ipairs({ host:GetChildren() }) do
			if rawget(child, "settingKey") then tickOf[child.settingKey] = child end
		end
	end
	local hosts = ns.rangeLookTabs and ns.rangeLookTabs.hosts or {}
	Check(#hosts == 5 and ns.RANGE_LOOK_TAB_COUNT == 5, ("five look tabs (%d)"):format(#hosts))
	-- (Click: its ring, then its line, two ticks, 2026-12-03.)
	local ringTick, lineTick = tickOf.rangeLookClickRing, tickOf.rangeLookClickLine
	Check(hosts[5] and ringTick and ringTick:GetParent() == hosts[5] and anchorOf[ringTick] == hosts[5],
		"Click tab: Click ring first, at the top of its own tab")
	Check(lineTick and lineTick:GetParent() == hosts[5] and anchorOf[lineTick] == ringTick, "Click tab: Line under it")
	Check(ns.rangeLookTabs.buttons[5] and ns.rangeLookTabs.buttons[5]:GetText() == "Click",
		"the tab reads Click (" .. tostring(ns.rangeLookTabs.buttons[5] and ns.rangeLookTabs.buttons[5]:GetText()) .. ")")
	Check(ns.rangeLookTests and ns.rangeLookTests[5] ~= nil, "Click tab: its Test button")
	for i = 1, 5 do
		local count, want = 0, 0
		for _ in pairs(heads[i] or {}) do count = count + 1 end
		for section, words in pairs(WANT[i]) do
			want = want + 1
			local h = heads[i] and heads[i][section]
			Check(h and h:GetText() == words, ("tab %d: the %s heading (%s)"):format(i, words, tostring(h and h:GetText())))
			for _, t in ipairs(ns.RANGE_LOOK_TICKS) do
				if t.tab == i and t.section == section then
					Check(h and AnchorOf(tickOf[t.key]) == h, ("tab %d: %s hangs under %s"):format(i, t.key, words))
				end
			end
		end
		Check(count == want, ("tab %d: %d section headings (want %d)"):format(i, count, want))
	end
	local list
	for _, child in ipairs({ ns.rangeLookTabs.hosts[1]:GetChildren() }) do
		if rawget(child, "rangeLookChoice") then list = child end
	end
	Check(heads[1] and AnchorOf(heads[1].into) == list, "Under you: Coming into range under the Out of range list")
	-- (The mark, any shape it has, is "Mark" in the list, the user 2026-12-03: "Chevron" read
	-- wrong with the spell's icon picked.)
	-- (Spell icon after it, its own choice since 2026-12-03, the user: "split mark and
	-- spell into 2 different options".)
	local names = {}
	for _, item in ipairs(list and rawget(list, "rangeLookItems") or {}) do names[#names + 1] = item.text end
	local got = table.concat(names, ", ")
	Check(got == "None, Mark, Spell icon, Trail of dots, Trail of chevrons, Arc of dots, Reticle",
		"Under you's list: None, Mark, Spell icon, the trails, Reticle (" .. got .. ")")
end

print(failed == 0 and ("ALL PASS " .. client) or (failed .. " FAILED " .. client))
if failed > 0 then os.exit(1) end

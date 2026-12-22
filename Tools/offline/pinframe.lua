-- The pin key (Frames.lua ns.PinFrameUnderMouse, CINEMATIC_PINFRAME), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/pinframe.lua [forever|retail] < /dev/null
-- The frame under the mouse and its group stay up: the hovered row goes up to the row it
-- follows (the clock: the minimap), with the rows that follow it (ripple frames), and the
-- key groups holding it; the smallest managed frame under the mouse is the one; pressed
-- again they go back; nothing under the mouse changes nothing; the state is the frame
-- keys' own (db.frameForce), so it resets with them; the ripple frames are reused and
-- only made for a frame with a size. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return 100 end
	InCombatLockdown = function() return false end
end)
ns.db.enabled = true
ns.db.frameForce, ns.db.frameForceAt, ns.db.keyGroups = {}, {}, {}
ns.db.rowFollow = ns.db.rowFollow or {}

-- Fake managed frames: a map with a clock on it, action bar 1 with its art, bar 2.
local function Fake(name, w, h)
	local f = CreateFrame("Frame", name, UIParent)
	f.w, f.h = w, h
	function f:GetWidth() return self.w end
	function f:GetHeight() return self.h end
	function f:GetRect() if self.w and self.w > 0 then return self.x or 10, self.y or 20, self.w, self.h end end
	function f:GetEffectiveScale() return 1 end
	function f:IsVisible() return not self.hidden end
	return f
end
UIParent.GetWidth = function() return 1920 end
UIParent.GetHeight = function() return 1080 end
UIParent.GetEffectiveScale = function() return 1 end
local map, clock = Fake("PinMap", 170, 170), Fake("PinClock", 40, 14)
local bar1, art, bar2 = Fake("PinBar1", 400, 50), Fake("PinArt", 500, 80), Fake("PinBar2", 400, 50)
bar2.y = 100 -- (stacked above bar 1, not on it)
local inner = Fake("PinClockText", 30, 10)
inner:SetParent(clock)
local stray = Fake("PinStray", 10, 10)
local saved = ns.managed
ns.managed = {
	{ frame = map, group = "minimap" }, { frame = clock, group = "minimapclock" },
	{ frame = bar1, name = "MainActionBar" }, { frame = art, group = "barart" },
	{ frame = bar2, name = "MultiBarBottomLeft" },
}
local function Has(list, value)
	for _, each in ipairs(list) do if each == value then return true end end
	return false
end
local function Groups(entries)
	local out = {}
	for _, e in ipairs(entries) do out[#out + 1] = e.group or e.name end
	return out
end

-- The pick.
local pick = ns.PinPick(inner)
Check("the clock's text is the clock row", pick and pick.hovered[1].key == "minimapclock", pick and pick.hovered[1].key)
Check("the clock goes up to the minimap", pick and #pick.targets == 1 and pick.targets[1] == "minimap", pick and table.concat(pick.targets, ","))
Check("the minimap and its clock are rippled, no bars", pick and #pick.entries >= 2 and Has(Groups(pick.entries), "minimap")
	and Has(Groups(pick.entries), "minimapclock") and not Has(Groups(pick.entries), "barart"), pick and table.concat(Groups(pick.entries), ","))
pick = ns.PinPick(bar1)
Check("bar 1 pins itself", pick and pick.targets[1] == "mainbar" and #pick.targets == 1, pick and table.concat(pick.targets, ","))
Check("bar 1 takes its art along", pick and Has(Groups(pick.entries), "barart") and not Has(Groups(pick.entries), "MultiBarBottomLeft"),
	pick and table.concat(Groups(pick.entries), ","))
Check("nothing managed under the mouse", ns.PinPick(stray) == nil)
Check("no focus", ns.PinPick(nil) == nil)
-- (The smallest holder: the clock on the map's frame.)
clock:SetParent(map)
Check("the smallest managed frame is the one", ns.PinPick(clock).hovered[1].key == "minimapclock")

-- The press.
local focus
ns.MouseFocus = function() return focus end
focus = inner
ns.PinFrameUnderMouse()
Check("pressed: the minimap is kept up", ns.db.frameForce.minimap == "show", ns.db.frameForce.minimap)
Check("the clock row's own key untouched", ns.db.frameForce.minimapclock == nil)
-- (The clock sits in the map's frame here: one ring, round the map.)
local rings = ns.PinRippleFrames()
Check("one ring, round the map, none round its clock", rings[1] and rings[1].label == "minimap" and rings[2] == nil,
	rings[1] and (tostring(rings[1].label) .. "," .. tostring(rings[2] and rings[2].label)))
Check("its state shows on the Frames tab", ns.FrameKeyState("minimap") == "show")
-- (What the fades read: the map and the clock up, the bar art not.)
Check("the map and its clock are held up, the bar art not", ns.FrameForcedTarget(ns.managed[1], 0.2) == 1
	and ns.FrameForcedTarget(ns.managed[2], 0.2) == 1 and ns.FrameForcedTarget(ns.managed[4], 0.2) == 0.2,
	ns.FrameForcedTarget(ns.managed[1], 0.2) .. "," .. ns.FrameForcedTarget(ns.managed[2], 0.2) .. "," .. ns.FrameForcedTarget(ns.managed[4], 0.2))
Check("pinned: gold rings, three, not the let-go ones", rings[1].release == false and #rings[1].rings == 3, tostring(rings[1].release))
ns.PinFrameUnderMouse()
Check("pressed again: let go", ns.db.frameForce.minimap == nil and ns.db.frameForceAt.minimap == nil)
Check("let go plays its own rings (the let-go ones)", ns.PinRippleFrames()[1].release == true and ns.PinRippleFrames()[1]:IsShown())
-- (Hidden by its key, pinned: shown.)
ns.db.frameForce.mainbar = "hide"
focus = bar1
ns.PinFrameUnderMouse()
Check("a frame hidden by its key comes up, its art with it", ns.db.frameForce.mainbar == "show"
	and ns.FrameForcedTarget(ns.managed[4], 0.2) == 1, ns.FrameForcedTarget(ns.managed[4], 0.2))
ns.PinFrameUnderMouse()
Check("and goes back to its row", ns.db.frameForce.mainbar == nil)

-- Key groups holding the row.
ns.AddKeyGroup("All bars", { "mainbar", "bottomleft" })
local id = "g" .. tostring(ns.db.keyGroups[1].id)
pick = ns.PinPick(bar1)
Check("the key group holding bar 1 is pinned too", pick and Has(pick.targets, "mainbar") and Has(pick.targets, id), pick and table.concat(pick.targets, ","))
Check("and its other bar is rippled", pick and Has(Groups(pick.entries), "MultiBarBottomLeft"), pick and table.concat(Groups(pick.entries), ","))
ns.PinFrameUnderMouse()
Check("pressed: row and group up", ns.db.frameForce.mainbar == "show" and ns.db.frameForce[id] == "show")
-- (A group waves: each frame starts a step after the one before.)
local wave = ns.PinRippleFrames()
Check("a group waves, a step apart", wave[1].startDelay == 0 and wave[2] and math.abs(wave[2].startDelay - 0.09) < 1e-6 and wave[3] and math.abs(wave[3].startDelay - 0.18) < 1e-6,
	tostring(wave[1].startDelay) .. "," .. tostring(wave[2] and wave[2].startDelay) .. "," .. tostring(wave[3] and wave[3].startDelay))
ns.PinFrameUnderMouse()
Check("pressed again: both let go", ns.db.frameForce.mainbar == nil and ns.db.frameForce[id] == nil
	and ns.db.frameForceAt.mainbar == nil and ns.db.frameForceAt[id] == nil)
-- (A press on a group's other bar: the group, and the bar's own row.)
focus = bar2
pick = ns.PinPick(bar2)
Check("the group's other bar pins the group", pick and Has(pick.targets, "bottomleft") and Has(pick.targets, id))
ns.PinFrameUnderMouse()
ns.PinFrameUnderMouse()

-- Two frames on one spot (a bar and its art): one ring.
art.w, art.h = 400, 50
focus = bar1
for _, box in ipairs(ns.PinRippleFrames()) do box:Hide() end
ns.PinFrameUnderMouse()
local twinCount = 0
for _, box in ipairs(ns.PinRippleFrames()) do
	if box:IsShown() and (box.label == "barart" or box.label == "MainActionBar") then twinCount = twinCount + 1 end
end
Check("a frame on a bar's own spot gets no ring of its own", twinCount == 1, twinCount)
ns.PinFrameUnderMouse()
art.w, art.h = 500, 80

-- Nothing there.
focus = stray
ns.PinFrameUnderMouse()
Check("nothing under the mouse: nothing changed", next(ns.db.frameForce) == nil)

-- The ripple.
Check("a frame with a size ripples", ns.PinRipple(map, 1) == true)
Check("a frame with no size doesn't", ns.PinRipple(Fake("PinFlat", 0, 0), 2) == false)
local hidden = Fake("PinHidden", 100, 100)
hidden.hidden = true
Check("a hidden frame doesn't", ns.PinRipple(hidden, 2) == false)
local away = Fake("PinAway", 100, 100)
function away:GetRect() return 5000, 20, 100, 100 end
Check("a frame off the screen doesn't", ns.PinRipple(away, 2) == false)
Check("a tiny frame doesn't", ns.PinRipple(Fake("PinTiny", 8, 8), 2) == false)
ns.PinRipple(map, 1, "PinMapLabel")
Check("the ripple knows what it is round", ns.PinRippleFrames()[1].label == "PinMapLabel")
Check("a frame past the cap doesn't", ns.PinRipple(map, 13) == false)

-- The key itself.
local xml = io.open("Bindings.xml", "rb"):read("*a")
Check("Bindings.xml has the key", xml:find('name="CINEMATIC_PINFRAME"', 1, true) and xml:find("Cinematic_PinFrame()", 1, true))
Check("the key has its name", type(BINDING_NAME_CINEMATIC_PINFRAME) == "string")
Check("the key is on the Frames tab", ns.KEYBIND_TAB_OF and ns.KEYBIND_TAB_OF.CINEMATIC_PINFRAME == ns.KEYBIND_TAB_OF.frameKeys,
	ns.KEYBIND_TAB_OF and ns.KEYBIND_TAB_OF.CINEMATIC_PINFRAME)
ns.managed = saved
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

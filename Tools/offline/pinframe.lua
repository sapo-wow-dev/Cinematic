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
ns.db.mouseover = true -- (the Mouseover page on: its groups are what a press follows)
-- (To start: each of these frames in a group of its own.)
ns.db.hoverGroups = { { name = "Bar 1", members = { "mainbar" }, triggers = {} },
	{ name = "Map", members = { "minimap", "minimapclock" }, triggers = {} } }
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

-- Mouseover groups holding the row (what shows when the mouse is on it), not key groups.
ns.db.hoverGroups = { { name = "Bars", members = { "mainbar", "bottomleft" }, triggers = {} } }
ns.AddKeyGroup("All of it", { "mainbar", "bottomleft", "micro", "bags", "xp" })
pick = ns.PinPick(bar1)
Check("the Mouseover group holding bar 1 is pinned too", pick and Has(pick.targets, "mainbar") and Has(pick.targets, "bottomleft"), pick and table.concat(pick.targets, ","))
Check("a key group holding it adds nothing (no micro menu, bags, XP)", pick and not Has(pick.targets, "micro") and not Has(pick.targets, "bags")
	and not Has(pick.targets, "xp"), pick and table.concat(pick.targets, ","))
Check("and its other bar is rippled", pick and Has(Groups(pick.entries), "MultiBarBottomLeft"), pick and table.concat(Groups(pick.entries), ","))
ns.PinFrameUnderMouse()
Check("pressed: the rows up", ns.db.frameForce.mainbar == "show" and ns.db.frameForce.bottomleft == "show")
-- (A group waves: each frame starts a step after the one before.)
local wave = ns.PinRippleFrames()
Check("a group waves, a step apart", wave[1].startDelay == 0 and wave[2] and math.abs(wave[2].startDelay - 0.09) < 1e-6 and wave[3] and math.abs(wave[3].startDelay - 0.18) < 1e-6,
	tostring(wave[1].startDelay) .. "," .. tostring(wave[2] and wave[2].startDelay) .. "," .. tostring(wave[3] and wave[3].startDelay))
ns.PinFrameUnderMouse()
Check("pressed again: both let go", ns.db.frameForce.mainbar == nil and ns.db.frameForce.bottomleft == nil
	and ns.db.frameForceAt.mainbar == nil and ns.db.frameForceAt.bottomleft == nil)
-- (A press on a group's other bar: the group, and the bar's own row.)
focus = bar2
pick = ns.PinPick(bar2)
Check("the group's other bar pins the group", pick and Has(pick.targets, "bottomleft") and Has(pick.targets, "mainbar"))
ns.PinFrameUnderMouse()
ns.PinFrameUnderMouse()

-- The player's own saved groups (their account's SavedVariables, if this machine has them):
-- what a press on bar 1 keeps up is what the mouse on it shows, row for row, nothing more.
do
	local dir = "C:/Program Files (x86)/World of Warcraft/_forever_/WTF/Account"
	local saved
	local p = io.popen('dir /b "' .. dir:gsub("/", "\\") .. '" 2>nul')
	if p then
		for account in p:lines() do
			local chunk = loadfile(dir .. "/" .. account .. "/SavedVariables/Cinematic.lua")
			if chunk then
				local env = {}
				setfenv(chunk, env)
				if pcall(chunk) and type(env.CinematicDB) == "table" and type(env.CinematicDB.hoverGroups) == "table" then
					saved = env.CinematicDB
					break
				end
			end
		end
		p:close()
	end
	if not saved then
		print("SKIP the player's own saved groups (no SavedVariables here)")
	else
		ns.db.hoverGroups, ns.db.keyGroups = saved.hoverGroups, saved.keyGroups or {}
		local hover
		for _, group in ipairs(saved.hoverGroups) do
			for _, member in ipairs(group.members or {}) do
				if member == "mainbar" then hover = group end
			end
		end
		focus = bar1
		pick = ns.PinPick(bar1)
		local same = hover ~= nil and pick ~= nil
		if same then
			for _, member in ipairs(hover.members) do
				if not Has(pick.targets, member) then same = false end
			end
			for _, target in ipairs(pick.targets) do
				if not Has(hover.members, target) then same = false end
			end
		end
		Check("on the player's own groups, bar 1 pins exactly its Mouseover group", same,
			(hover and hover.name or "no group") .. ": " .. (pick and table.concat(pick.targets, ",") or "nil"))
		Check("and not the micro menu, bags or XP bars their key group holds", pick and not Has(pick.targets, "micro")
			and not Has(pick.targets, "bags") and not Has(pick.targets, "xp") and not Has(pick.targets, "rep"))
	end
	ns.db.hoverGroups = nil
end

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

-- A frame with no row (a custom or an addon's), a gap with no mouse focus, and a frame that fades itself.
do
	ns.db.frameForce, ns.db.frameForceAt = {}, {}
	local custom = Fake("PinCustom", 120, 60)
	local mine = { frame = custom, name = "PinCustom", group = "extra:PinCustom", alpha = 0 }
	local unnamed = { frame = Fake("PinUnnamed", 100, 40), group = "extra:guess1", alpha = 0 }
	local huge = Fake("PinHuge", 1800, 1000)
	table.insert(ns.managed, mine)
	table.insert(ns.managed, unnamed)
	table.insert(ns.managed, { frame = huge, group = "extra:huge", alpha = 1 })
	local pick = ns.PinPick(custom)
	Check("a custom frame is picked by its own key", pick and pick.targets[1] == "n:PinCustom" and #pick.hovered == 0 and pick.entries[1] == mine,
		pick and pick.targets[1])
	Check("and its ripple knows its name", pick and pick.label == "PinCustom")
	ns.MouseFocus = function() return custom end
	ns.PinFrameUnderMouse()
	Check("pressed: its key reads shown", ns.db.frameForce["n:PinCustom"] == "show")
	Check("and the frame pass holds it up", ns.FrameForcedTarget(mine, 0) == 1 and ns.frameForceOn == true)
	Check("the other custom frame isn't touched", ns.FrameForcedTarget(unnamed, 0) == 0)
	ns.PinFrameUnderMouse()
	Check("pressed again: let go", ns.db.frameForce["n:PinCustom"] == nil and ns.FrameForcedTarget(mine, 0) == 0)
	-- (A frame with no name: by its group.)
	pick = ns.PinPick(unnamed.frame)
	Check("one with no name is picked by its group", pick and pick.targets[1] == "G:extra:guess1", pick and pick.targets[1])
	ns.MouseFocus = function() return unnamed.frame end
	ns.PinFrameUnderMouse()
	Check("and held by it", ns.FrameForcedTarget(unnamed, 0) == 1)
	ns.PinFrameUnderMouse()
	Check("and let go", ns.FrameForcedTarget(unnamed, 0) == 0)
	-- The gap: no focus, the mouse over a frame's rectangle.
	ns.pinOver = function(frame) return frame == map end
	pick = ns.PinPick(nil)
	Check("no mouse focus, the mouse over the map's rectangle: the map's row", pick and pick.hovered[1] and pick.hovered[1].key == "minimap",
		pick and pick.targets[1])
	ns.pinOver = function(frame) return frame == custom end
	pick = ns.PinPick(nil)
	Check("no focus, over a custom frame: its key", pick and pick.targets[1] == "n:PinCustom")
	ns.pinOver = function(frame) return frame == huge end
	Check("no focus, over a frame that fills the screen: nothing", ns.PinPick(nil) == nil)
	ns.pinOver = function(frame) return frame == custom or frame == map end
	pick = ns.PinPick(nil)
	Check("over two: the smaller", pick and pick.targets[1] == "n:PinCustom", pick and pick.targets[1])
	ns.pinOver = nil
	Check("no focus and the mouse nowhere: nothing", ns.PinPick(nil) == nil)
	-- A frame that fades itself.
	local wheel = Fake("PinWheel", 150, 150)
	local shown = true
	ns.RegisterPin("pinwheel", "Wheel", function() return shown and wheel or nil end)
	pick = ns.PinPick(wheel)
	Check("a registered frame is picked by its own key", pick and pick.targets[1] == "p:pinwheel" and pick.entries[1].frame == wheel,
		pick and pick.targets[1])
	ns.MouseFocus = function() return wheel end
	ns.PinFrameUnderMouse()
	Check("pressed: it reads on", ns.PinIsOn("pinwheel") == true)
	ns.PinFrameUnderMouse()
	Check("pressed again: off", ns.PinIsOn("pinwheel") == false)
	shown = false
	Check("hidden, it isn't picked", ns.PinPick(wheel) == nil)
	ns.MouseFocus = function() return nil end
	for i = #ns.managed, 1, -1 do
		if ns.managed[i] == mine or ns.managed[i] == unnamed or ns.managed[i].frame == huge then table.remove(ns.managed, i) end
	end
	ns.db.frameForce, ns.db.frameForceAt = {}, {}
	ns.RefreshFrameForce()
end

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

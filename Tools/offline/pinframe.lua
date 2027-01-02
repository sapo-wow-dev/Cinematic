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
Check("the key is on the key groups' old tab", ns.KeybindTabKey("CINEMATIC_PINFRAME") == ns.KeybindTabKey("CLICK " .. ns.FRAME_KEY_BUTTON .. ":g1"),
	ns.KeybindTabKey("CINEMATIC_PINFRAME"))

-- The pin key as a mouse click (ns.db.pinClick, Frames.lua; the Pin row's slots, Options.lua).
do
	-- the chord parser: what is taken and what is not
	local function Parse(chord)
		local button, shift, ctrl, alt = ns.ParsePinClick(chord)
		return button, shift, ctrl, alt
	end
	local b, sh, ct, al = Parse("CTRL-BUTTON1")
	Check("Ctrl+Left parses", b == "LeftButton" and not sh and ct and not al, tostring(b))
	Check("Middle, 4 and 5 parse with no modifier", Parse("BUTTON3") == "MiddleButton" and Parse("BUTTON4") == "Button4" and Parse("BUTTON5") == "Button5")
	Check("Alt+Button4 and Shift+Ctrl+Middle parse", Parse("ALT-BUTTON4") == "Button4" and Parse("SHIFT-CTRL-BUTTON3") == "MiddleButton")
	Check("a plain Left or Right is refused", Parse("BUTTON1") == nil and Parse("BUTTON2") == nil)
	Check("a key, nothing and a wrong value are refused", Parse("F8") == nil and Parse("CTRL-F8") == nil and Parse(false) == nil and Parse(nil) == nil and Parse("CTRL-") == nil)

	-- off by default; the listener on only while one is set
	local frame = ns.pinClickFrame
	Check("the click frame exists", frame ~= nil)
	local registered = {}
	local reg, unreg = frame.RegisterEvent, frame.UnregisterEvent
	frame.RegisterEvent = function(self, event) registered[event] = true end
	frame.UnregisterEvent = function(self, event) registered[event] = nil end
	Check("off by default", ns.db.pinClick == false or ns.db.pinClick == nil)
	ns.ApplyPinClick()
	Check("off: nothing registered", next(registered) == nil)
	ns.SetPinClick("CTRL-BUTTON1", 2)
	Check("set: listening for the press", registered.GLOBAL_MOUSE_DOWN == true)
	Check("saved with its slot", ns.db.pinClick == "CTRL-BUTTON1" and ns.db.pinClickSlot == 2)
	ns.SetPinClick("BUTTON1", 1)
	Check("a plain Left is not kept", ns.db.pinClick == false and registered.GLOBAL_MOUSE_DOWN == nil)
	ns.SetPinClick("CTRL-BUTTON1", 2)

	-- the press: exact button, exact modifiers, the tab's switch, over nothing silent
	local fire = frame:GetScript("OnEvent")
	Check("the frame has its handler", type(fire) == "function")
	local held = { shift = false, ctrl = false, alt = false }
	IsShiftKeyDown = function() return held.shift end
	IsControlKeyDown = function() return held.ctrl end
	IsAltKeyDown = function() return held.alt end
	Cinematic_KeyOn = function() return true end
	ns.MouseFocus = function() return map end
	ns.db.frameForce, ns.db.frameForceAt = {}, {}
	local function Press(button) fire(frame, "GLOBAL_MOUSE_DOWN", button) end
	local function Pinned() return ns.db.frameForce.minimap == "show" end

	Press("LeftButton")
	Check("Left with no Ctrl does nothing", not Pinned())
	held.ctrl = true
	Press("RightButton")
	Check("Ctrl+Right does nothing", not Pinned())
	held.shift = true
	Press("LeftButton")
	Check("Ctrl+Shift+Left does nothing (exact modifiers)", not Pinned())
	held.shift = false
	Cinematic_KeyOn = function() return false end
	Press("LeftButton")
	Check("the Keybinds tab switched off: does nothing", not Pinned())
	Cinematic_KeyOn = function() return true end
	Press("LeftButton")
	Check("Ctrl+Left over the minimap keeps it up", Pinned())
	Press("LeftButton")
	Check("again lets it go", not Pinned())

	-- over nothing: silent (the key says a line)
	local lines = {}
	local print0 = ns.Print
	ns.Print = function(text) lines[#lines + 1] = text end
	ns.MouseFocus = function() return nil end
	Press("LeftButton")
	Check("a click over nothing says nothing", #lines == 0, lines[1])
	ns.PinFrameUnderMouse()
	Check("the key over nothing still says its line", #lines == 1, lines[1])
	ns.Print = print0
	ns.MouseFocus = function() return map end

	-- Middle with no modifier
	held.ctrl = false
	ns.SetPinClick("BUTTON3", 1)
	Press("MiddleButton")
	Check("Middle works with no modifier", Pinned())
	held.alt = true
	Press("MiddleButton")
	Check("Alt+Middle does not (exact modifiers)", Pinned())
	held.alt = false
	Press("MiddleButton")
	ns.SetPinClick(false)
	Check("cleared: no longer listening", registered.GLOBAL_MOUSE_DOWN == nil and ns.db.pinClick == false)

	-- one count for every profile, like the keys
	local profiles = io.open("Profiles/Profiles.lua", "rb"):read("*a")
	Check("pinClick is account-wide, not per profile", profiles:find("pinClick = true, pinClickSlot = true", 1, true) ~= nil)
	Check("a default for both", ns.DEFAULTS and ns.DEFAULTS.pinClick == false and ns.DEFAULTS.pinClickSlot == 2)
	frame.RegisterEvent, frame.UnregisterEvent = reg, unreg
	ns.db.frameForce, ns.db.frameForceAt = {}, {}
	ns.RefreshFrameForce()
end


-- The Pin row's two slots (Options.lua): a click holds one slot, a key the other.
do
	local kit = ns.lowHealthKit
	Check("the page helpers are there", kit and kit.CreateKeybindButton ~= nil)
	local ACTION = "CINEMATIC_PINFRAME"
	local order = {} -- the game's binding list: keys of the action, in the order bound
	local gk, gba, sb, sv, gcs, gbt = GetBindingKey, GetBindingAction, SetBinding, SaveBindings, GetCurrentBindingSet, GetBindingText
	GetBindingKey = function(action) if action == ACTION then return unpack(order) end end
	GetBindingAction = function() return "" end
	GetBindingText = function(key) return key end
	SetBinding = function(key, action)
		for i = #order, 1, -1 do if order[i] == key then table.remove(order, i) end end
		if action == ACTION then order[#order + 1] = key end
		return true
	end
	SaveBindings, GetCurrentBindingSet = function() end, function() return 1 end
	local held = { shift = false, ctrl = false, alt = false }
	IsShiftKeyDown = function() return held.shift end
	IsControlKeyDown = function() return held.ctrl end
	IsAltKeyDown = function() return held.alt end
	local parent = CreateFrame("Frame", nil, UIParent)
	local first, second = kit.CreateKeybindButton(parent, ACTION, 1), kit.CreateKeybindButton(parent, ACTION, 2)
	first.pinClickSlot, second.pinClickSlot = true, true
	local plain = kit.CreateKeybindButton(parent, "SOMETHING_ELSE", 1) -- (another row: no click)
	local texts = {}
	for _, b in ipairs({ first, second, plain }) do
		b.SetText = function(self, text) texts[self] = text end
	end
	local function Text(b) return texts[b] end
	local function Click(b, mouse) b:GetScript("OnClick")(b, mouse) end
	local function Key(b, key) b:GetScript("OnKeyDown")(b, key) end
	ns.db.pinClick, ns.db.pinClickSlot = false, 2
	kit.RefreshKeybinds()
	Check("nothing bound: both slots say so", (Text(first) or ""):find("Not bound") and (Text(second) or ""):find("Not bound"))

	-- listen on slot 2, Ctrl+Left click: kept as the click, shown in slot 2
	Click(second, "LeftButton")
	held.ctrl = true
	Click(second, "LeftButton")
	held.ctrl = false
	Check("Ctrl+Left in slot 2 is the click", ns.db.pinClick == "CTRL-BUTTON1" and ns.db.pinClickSlot == 2, tostring(ns.db.pinClick))
	Check("and no game binding was made for it", #order == 0)
	Check("slot 2 reads it", Text(second) == "CTRL-BUTTON1", Text(second))
	-- a plain Left while listening stops listening, a plain Right clears
	Click(second, "LeftButton")
	Click(second, "LeftButton")
	Check("a plain Left stops listening and keeps the click", ns.db.pinClick == "CTRL-BUTTON1")
	Click(first, "LeftButton")
	Key(first, "F8")
	Check("a key in slot 1 is a real binding", order[1] == "F8" and #order == 1)
	Check("slot 1 shows the key, slot 2 the click", Text(first) == "F8" and Text(second) == "CTRL-BUTTON1", tostring(Text(first)) .. " / " .. tostring(Text(second)))
	Check("the click is still there", ns.db.pinClick == "CTRL-BUTTON1")

	-- a key typed in the click's slot lets the click go
	Click(second, "LeftButton")
	Key(second, "F9")
	Check("a key in the click's slot clears the click", ns.db.pinClick == false)
	Check("both keys are bound now", order[1] == "F8" and order[2] == "F9")
	Check("and the listener is off", ns.db.pinClick == false)

	-- Middle in slot 1 with two keys: the click takes slot 1, one key stays
	Click(first, "LeftButton")
	Click(first, "MiddleButton")
	Check("Middle in slot 1 is the click", ns.db.pinClick == "BUTTON3" and ns.db.pinClickSlot == 1, tostring(ns.db.pinClick))
	Check("one key is left beside it", #order == 1, #order)
	Check("slot 1 shows the click, slot 2 the key left", Text(first) == "BUTTON3" and Text(second) == order[1], tostring(Text(first)) .. " / " .. tostring(Text(second)))
	-- a key typed in the other slot replaces the key, the click stays
	Click(second, "LeftButton")
	Key(second, "F10")
	Check("a key in the other slot replaces the key", #order == 1 and order[1] == "F10" and ns.db.pinClick == "BUTTON3", table.concat(order, ","))
	-- right-click on the click's slot clears it
	Click(first, "RightButton")
	Check("right-click on the click's slot clears the click", ns.db.pinClick == false)
	Check("and leaves the key", #order == 1 and order[1] == "F10")
	-- a key typed in a click in slot 1: it goes first, the key beside it after
	Click(first, "LeftButton")
	Click(first, "MiddleButton")
	Click(first, "LeftButton")
	Key(first, "F11")
	Check("a key in slot 1 over the click goes first, the other key after", ns.db.pinClick == false and order[1] == "F11" and order[2] == "F10", table.concat(order, ","))
	-- Right with Ctrl while listening is a click (4 and 5 too)
	Click(second, "LeftButton")
	held.ctrl = true
	Click(second, "RightButton")
	held.ctrl = false
	Check("Ctrl+Right while listening is the click", ns.db.pinClick == "CTRL-BUTTON2", tostring(ns.db.pinClick))
	Click(first, "LeftButton")
	Click(first, "Button4")
	Check("Button 4 is the click", ns.db.pinClick == "BUTTON4" and ns.db.pinClickSlot == 1)
	-- (B152: a key typed in the click's slot in a fight is refused, and the click it would replace stays)
	local lockWas = InCombatLockdown
	InCombatLockdown = function() return true end
	Click(first, "LeftButton")
	Key(first, "F12")
	InCombatLockdown = lockWas
	Check("a key in the click's slot in a fight: refused, the click stays", ns.db.pinClick == "BUTTON4", tostring(ns.db.pinClick))
	-- another row is untouched: a mouse button there is still a binding
	Click(plain, "LeftButton")
	Click(plain, "MiddleButton")
	Check("another row: Middle stays a binding", ns.db.pinClick == "BUTTON4" and plain.pinClickSlot == nil)
	ns.SetPinClick(false)
	GetBindingKey, GetBindingAction, SetBinding, SaveBindings, GetCurrentBindingSet, GetBindingText = gk, gba, sb, sv, gcs, gbt
end

-- A frame that can't be measured ("Can't measure restricted regions", what hangs on a nameplate): the pin and the
-- hover checks skip it and the rest still work, its name logged once (B356, a player's log, v2.1.85).
do
	local logged = {}
	local logWas = ns.Log
	ns.Log = function(kind, text, ...)
		if tostring(text):find("^mouse check") then logged[#logged + 1] = kind .. ": " .. text end
		return logWas(kind, text, ...)
	end
	local function Refuse() error("Can't measure restricted regions") end
	local bad = Fake("PinRefuses", 50, 50)
	bad.IsMouseOver = Refuse
	map.IsMouseOver = function() return true end
	for _, each in ipairs({ clock, bar1, art, bar2 }) do each.IsMouseOver = function() return false end end
	local entry = { frame = bad, name = "PinRefuses", group = "extra:PinRefuses" }
	table.insert(ns.managed, 1, entry)
	ns.db.frameForce = {}
	local ok, got = pcall(ns.PinPick, nil)
	Check("a frame refuses: the pin takes the next one under the mouse", ok and got and got.targets[1] == "minimap", got)
	focus = nil
	ok, got = pcall(ns.PinFrameUnderMouse, true)
	Check("a frame refuses: the press pins", ok and ns.db.frameForce.minimap == "show", got)
	Check("its name is logged, once", #logged == 1 and logged[1]:find("^safety: .*PinRefuses") ~= nil, #logged .. ": " .. tostring(logged[1]))
	-- The hover check: something else has the mouse, then its own child has. (It keeps the
	-- mouse's frame for the moment, so the clock moves with each.)
	local timeWas, focusWas, now = GetTime, ns.MouseFocus, 200
	GetTime = function() return now end
	ns.MouseFocus = function() return focus end
	local function On(frame) focus, now = frame, now + 1 end
	On(stray)
	ok, got = pcall(ns.IsEntryHovered, entry)
	Check("a frame refuses: not hovered, no error", ok and got == false, got)
	local child = Fake("PinRefusesChild", 10, 10)
	child:SetParent(bad)
	On(child)
	ok, got = pcall(ns.IsEntryHovered, entry)
	Check("a frame refuses, the mouse on its own button: hovered", ok and got == true, got)
	-- (By its rect, its scroll bar, a quest section: each has its own ask.)
	On(nil)
	local byRect = ns.HoverByRect
	ns.HoverByRect = function() return true end
	ok, got = pcall(ns.IsEntryHovered, entry)
	ns.HoverByRect = byRect
	Check("a frame hovered by its rect refuses: not hovered, no error", ok and got == false, got)
	local chat = Fake("PinChat", 300, 200)
	chat.ScrollBar = Fake("PinChatBar", 10, 200)
	chat.ScrollBar.IsMouseOver, chat.IsMouseOver = Refuse, function() return true end
	ok, got = pcall(ns.IsEntryHovered, { frame = chat, name = "PinChat", group = "chat" })
	Check("a chat window's scroll bar refuses: the window still counts", ok and got == true, got)
	local trackerWas, tracker = _G.ObjectiveTrackerFrame, Fake("PinTracker", 200, 400)
	local first, second = Fake("PinQuests1", 200, 50), Fake("PinQuests2", 200, 50)
	first.IsMouseOver = Refuse
	local pads
	second.IsMouseOver = function(_, ...) pads = table.concat({ ... }, ",") return true end
	tracker.GetChildren = function() return first, second end
	_G.ObjectiveTrackerFrame = tracker
	ok, got = pcall(ns.IsEntryHovered, { frame = tracker, name = "ObjectiveTrackerFrame", group = "quests" })
	_G.ObjectiveTrackerFrame = trackerWas
	Check("a quest section refuses: the next one counts, with its reach", ok and got == true and pads == "4,-4,-4,4", tostring(got) .. " " .. tostring(pads))
	table.remove(ns.managed, 1)
	ns.Log, GetTime, ns.MouseFocus = logWas, timeWas, focusWas
end

ns.managed = saved
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

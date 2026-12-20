-- /cine debug azertykeys: what the game calls each key of a French (AZERTY)
-- keyboard, for the Keyboard Map's French layout (QoL/KeyboardMap.lua). You
-- switch Windows to the French keyboard, then press the four main rows; each
-- key's name is logged, and the form a binding on it is stored in. Keys are
-- taken by the test while a row is read (nothing casts or moves; Escape still
-- works). Never in a fight. Each binding tried is put back at once, never saved.
-- Into CinematicDB.azertyKeysTestLog. Dev copy only.
local _, ns = ...

local ROWS = {
	{ key = "digits", title = "the NUMBER row",
		ask = "Press every key of the NUMBER row once, left to right: from the key left of 1 to the key left of Backspace." },
	{ key = "top", title = "the row next to Tab",
		ask = "Press every key from the one right of Tab, left to right, up to Enter (not Tab or Enter themselves)." },
	{ key = "home", title = "the row next to Caps Lock",
		ask = "Press every key from the one right of Caps Lock, left to right, up to Enter (not Caps Lock or Enter)." },
	{ key = "bottom", title = "the row between the Shifts",
		ask = "Press every key BETWEEN the two Shift keys, left to right (not the Shifts)." },
}
local SKIPPED = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, ESCAPE = true }

local catch, got -- the key catcher, and what it has read

local function Release()
	if not catch then return end
	catch:SetScript("OnKeyDown", nil)
	catch:EnableKeyboard(false)
	catch:UnregisterAllEvents()
end

-- Takes every key until Release; false in a fight (the game won't let a frame
-- keep keys then, and it must never hold them into one).
local function Catch()
	if InCombatLockdown() then return false end
	if not catch then
		catch = CreateFrame("Frame", nil, UIParent)
		catch:SetScript("OnEvent", Release)
	end
	got = {}
	catch:RegisterEvent("PLAYER_REGEN_DISABLED")
	catch:SetScript("OnKeyDown", function(self, key)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(key == "ESCAPE") end
		if not SKIPPED[key] then got[#got + 1] = key end
	end)
	catch:EnableKeyboard(true)
	return true
end

-- The form the game stores a binding on that key in: bound to Jump with all
-- three modifiers, read back, and put back as it was (never saved).
local function Stored(key)
	local combo = "ALT-CTRL-SHIFT-" .. key
	local was = GetBindingAction(combo)
	if not SetBinding(combo, "JUMP") then return "refused" end
	local found = "not listed"
	for _, each in ipairs({ GetBindingKey("JUMP") }) do
		if each:sub(1, 15) == "ALT-CTRL-SHIFT-" then found = each:sub(16) end
	end
	SetBinding(combo, was ~= "" and was or nil)
	return found
end

local function Describe(key)
	return ("[%s] shown as [%s], bound now [%s], stored as [%s]"):format(key,
		tostring(GetBindingText and GetBindingText(key)), tostring(GetBindingAction(key, true)), tostring(Stored(key)))
end

local PROVEN = "azertykeys run 1 (q3e72, 2026-12-20): every key's name read"

local steps = {
	{ key = "french", title = "the French keyboard on", proven = PROVEN, run = function(r)
		r:Keep("catch", true)
		if not Catch() then return r:Fail("in a fight: run it out of one") end
		local how = r:WaitFor("Switch Windows to the FRENCH keyboard (Win + Space), then press the key right of Tab.",
			{ check = function() return got[#got] == "A" and "french" end, buttons = { "Can't do it" } })
		r:Log("keys seen while waiting: " .. table.concat(got, " "))
		Release()
		r:Verdict(how == "french", "the key right of Tab reads A: the French keyboard is on")
	end },
}
for _, row in ipairs(ROWS) do
	steps[#steps + 1] = { key = row.key, title = row.title, proven = PROVEN, run = function(r)
		r:Keep("catch", true)
		local how, button
		repeat
			if not Catch() then return r:Fail("in a fight: run it out of one") end
			how, button = r:WaitFor(row.ask .. " Then click Row done.", { buttons = { "Row done", "Start row again" } })
			Release()
		until button ~= "Start row again"
		r:Log(("%s: %d keys (%s %s): %s"):format(row.key, #got, tostring(how), tostring(button), table.concat(got, " ")))
		for i, key in ipairs(got) do r:Log(("  %d %s"):format(i, Describe(key))) end
		r:Verdict(#got >= 9, ("%d keys read"):format(#got))
	end }
end
steps[#steps + 1] = { key = "back", title = "your own keyboard again", proven = PROVEN, run = function(r)
	Release()
	r:WaitFor("Done. Switch Windows back to your own keyboard (Win + Space), then click Back on it.",
		{ buttons = { "Back on it" } })
	r:Log("locale " .. tostring(GetLocale()))
end }

-- The built layout: the map drawn as French, a binding on each of the two
-- accented keys (put back at once after the shot, never saved). No French
-- keyboard needed, nothing to do.
local SHOWN = { ["²"] = "JUMP", ["ù"] = "SITORSTAND" }
local was -- what those keys were bound to

local function PutKeys()
	if not was or InCombatLockdown() then return end
	for key, action in pairs(was) do SetBinding(key, action ~= "" and action or nil) end
	was = nil
end

-- The map is Quality of Life's: left out, it's loaded for the run (one Reload;
-- the switch is put back at the end).
steps[#steps + 1] = { key = "load", title = "the Keyboard Map loaded", run = function(r)
	if ns.ModuleLoaded("qol") then return r:Log("Quality of Life already loaded") end
	if InCombatLockdown() then return r:Fail("in a fight: run it out of one") end
	r:Set("loadQoL", true)
	r:WaitFor("Click Reload, to load the Keyboard Map (it's switched off again at the end).",
		{ check = function() return false end, buttons = { { kind = "reload" } } })
end }

steps[#steps + 1] = { key = "map", title = "the map on the French layout", handsOff = true, seconds = 8, run = function(r)
	if not (ns.KeyboardMapOpen and ns.KeyboardMapTestInfo) then return r:Fail("the Keyboard Map isn't loaded") end
	if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
	r:Keep("catch", true)
	r:Set("keyboardMap", true)
	r:Set("kbLayout", "fr")
	was = {}
	for key, action in pairs(SHOWN) do
		was[key] = GetBindingAction(key)
		SetBinding(key, action)
	end
	ns.KeyboardMapOpen(true)
	ns.KeyboardMapChanged()
	r:Sleep(1.5)
	local info = ns.KeyboardMapTestInfo()
	r:Log(info)
	r:Shot("the Keyboard Map, French (AZERTY)", { behind = _G.CinematicKeyboardMap })
	ns.KeyboardMapClose()
	PutKeys()
	r:Verdict(info:find("layout fr,", 1, true) ~= nil, "the map drew the French layout")
end }

ns.TestKit.Define({
	name = "azertykeys",
	key = "azertyKeysTest",
	title = "French keyboard key names",
	about = "what the game calls each key of a French keyboard, for the Keyboard Map",
	needs = "Out of a fight (no French keyboard needed unless run full)",
	settings = { "loadQoL", "keyboardMap", "kbLayout" },
	files = { "QoL/KeyboardMap.lua" },
	putBack = function()
		Release()
		PutKeys()
		if ns.KeyboardMapClose then pcall(ns.KeyboardMapClose) end
		return "keys let go, the map closed"
	end,
	steps = steps,
})

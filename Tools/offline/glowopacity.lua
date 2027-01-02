-- An action button another addon detaches from its bar's fade while it glows
-- (Glowing Bars: SetIgnoreParentAlpha(true) on every glowing button, false as
-- the glow ends), with Interface > Action Bars > Style's Opacity: each glow
-- must leave the button's alpha as it found it (a player, 2027-01-02: one slot
-- more see-through over time till a /reload).
--   python -I Tools/offline/run.py Tools/offline/glowopacity.lua [forever|retail] < /dev/null
-- The real FadeDetached.lua and Style/ActionBarStyle.lua, on a stand-in button.
-- Each case: 6 glows, the button's alpha with the bar up after each.
local client = arg and arg[1] or "forever"
-- (Real hooks on the test's own buttons: the stand-in's do nothing, and every case passed.)
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	hooksecurefunc = function(target, method, fn)
		if type(target) ~= "table" or not rawget(target, "_glowTest") then return end
		local was = target[method]
		rawset(target, method, function(...)
			was(...)
			fn(...)
		end)
	end
end)
-- luacheck: pop
ns.db.enabled = true
local fails = 0

local function Case(name, slider, glow, later, goal)
	local barAlpha, alpha, ignoring = 1, 1, false
	local bar = wow.CreateFrame("Frame", nil, UIParent)
	rawset(bar, "SetAlpha", function(_, a) barAlpha = a end)
	rawset(bar, "GetAlpha", function() return barAlpha end)
	rawset(bar, "GetEffectiveAlpha", function() return barAlpha end)
	rawset(bar, "IsIgnoringParentAlpha", function() return false end)
	local button = wow.CreateFrame("CheckButton", nil, bar)
	rawset(button, "_glowTest", true)
	rawset(button, "GetParent", function() return bar end)
	rawset(button, "IsIgnoringParentAlpha", function() return ignoring end)
	rawset(button, "IsForbidden", function() return false end)
	rawset(button, "GetAlpha", function() return alpha end)
	rawset(button, "SetAlpha", function(_, a) alpha = a end)
	_G.ActionButton1 = button
	local function Slide(to)
		ns.db.styleGeneral, ns.db.abStyle, ns.db.abAlpha = true, true, to
		if ns.BumpSettings then ns.BumpSettings() end
		ns.RefreshActionBarStyle()
	end
	local function Glow(on)
		ignoring = on
		ns.OnIgnoreParentAlpha(button, on)
	end
	local function Fade(to)
		barAlpha = to
		ns.SyncDetached(bar)
	end
	Slide(slider)
	if later then Slide(later) end
	local want = goal or later or slider
	local seen = {}
	local ok, err = pcall(function()
		if not goal and math.abs(alpha - want) > 0.001 then error("the slider didn't reach the button: " .. alpha) end
		for i = 1, 6 do
			glow(Glow, Fade, function() ns.RefreshActionBarStyle() end, button, Slide, want)
			seen[i] = ("%.2f"):format(alpha)
		end
	end)
	local good = ok and math.abs(alpha - want) < 0.001
	if not good then fails = fails + 1 end
	print(("%s %s, Opacity %d%%: %s"):format(good and "PASS" or "FAIL", name, want * 100, ok and table.concat(seen, " ") or err))
end

local GLOWS = {
	{ "bar up all along", function(Glow) Glow(true) Glow(false) end },
	{ "glow starts and ends with the bar hidden", function(Glow, Fade) Fade(0) Glow(true) Glow(false) Fade(1) end },
	{ "glowing as the bar fades out and back", function(Glow, Fade) Glow(true) Fade(0.5) Fade(0) Fade(0.5) Fade(1) Glow(false) end },
	{ "bar half faded", function(Glow, Fade) Fade(0.5) Glow(true) Glow(false) Fade(1) end },
	{ "looks refreshed while it glows hidden", function(Glow, Fade, Refresh) Fade(0) Glow(true) Refresh() Glow(false) Fade(1) end },
	-- (The other addon fades the button itself while it glows, then puts it back: Glowing Bars' own bar fade.)
	{ "its addon fades it while it glows hidden", function(Glow, Fade, _, button)
		Fade(0) Glow(true) button:SetAlpha(0.5) button:SetAlpha(1) Glow(false) Fade(1)
	end },
	{ "Opacity moved while it glows hidden", function(Glow, Fade, _, _, Slide, want)
		Fade(0) Glow(true) Slide(0.5) Slide(want) Glow(false) Fade(1)
	end },
}
-- (Opacity first asked for while the button glows hidden: our hook goes on after the fade's.)
do
	local function First(glow)
		return function(Glow, Fade, Refresh, button, Slide, want)
			if want < 1 and not button._slid then
				button._slid = true
				Fade(0) Glow(true) Slide(want) Glow(false) Fade(1)
			end
			glow(Glow, Fade, Refresh, button, Slide, want)
		end
	end
	for _, glow in ipairs(GLOWS) do Case(glow[1] .. ", Opacity first set in a glow", 1, First(glow[2]), nil, 0.8) end
end
for _, glow in ipairs(GLOWS) do
	Case(glow[1], 1, glow[2])
	Case(glow[1], 0.8, glow[2])
	Case(glow[1] .. " (was 80%)", 0.8, glow[2], 1)
end

-- The siblings: our other code that holds a part at 0 and keeps the alpha it was given. A part (its own alpha 0.6)
-- detached under a faded frame: held, let go, its frame back up. Each local is taken off the functions that use it.
local function Find(file, name)
	local seen = {}
	local function Look(fn, depth)
		if seen[fn] or depth > 6 then return end
		seen[fn] = true
		for i = 1, 200 do
			local key, value = debug.getupvalue(fn, i)
			if not key then return end
			if type(value) == "function" then
				if key == name and debug.getinfo(value, "S").source:gsub("\\", "/"):find(file, 1, true) then return value end
				local found = Look(value, depth + 1)
				if found then return found end
			end
		end
	end
	-- (ns's functions, and those in its tables: Class themes' kit is one.)
	for _, value in pairs(ns) do
		for _, fn in pairs(type(value) == "table" and value or { value }) do
			if type(fn) == "function" and debug.getinfo(fn, "S").source:gsub("\\", "/"):find(file, 1, true) then
				local found = Look(fn, 0)
				if found then return found end
			end
		end
	end
end
local function Held(name, Hold, Free)
	if not (Hold and Free) then
		fails = fails + 1
		return print("FAIL " .. name .. ": its hold isn't found")
	end
	for _, order in ipairs({ "held before the glow", "held in the glow", "let go after the glow" }) do
		local barAlpha, alpha, ignoring = 1, 0.6, false
		local bar = wow.CreateFrame("Frame", nil, UIParent)
		rawset(bar, "SetAlpha", function(_, a) barAlpha = a end)
		rawset(bar, "GetEffectiveAlpha", function() return barAlpha end)
		rawset(bar, "IsIgnoringParentAlpha", function() return false end)
		local part = wow.CreateFrame("Frame", nil, bar)
		rawset(part, "_glowTest", true)
		rawset(part, "GetParent", function() return bar end)
		rawset(part, "IsIgnoringParentAlpha", function() return ignoring end)
		rawset(part, "IsForbidden", function() return false end)
		rawset(part, "GetAlpha", function() return alpha end)
		rawset(part, "SetAlpha", function(_, a) alpha = a end)
		local taken = false
		local function Glow(on)
			ignoring = on
			ns.OnIgnoreParentAlpha(part, on)
			for _, found in ipairs(on and ns.DetachedFor(bar) or {}) do taken = found ~= nil end
		end
		local function Fade(to) barAlpha = to ns.SyncDetached(bar) end
		if order == "held before the glow" then
			Hold(part) Fade(0.5) Glow(true) Free(part) Fade(1) Glow(false)
		elseif order == "held in the glow" then
			Fade(0.5) Glow(true) Hold(part) Fade(0.2) Free(part) Glow(false) Fade(1)
		else
			Fade(0.5) Glow(true) Hold(part) Fade(0.2) Glow(false) Fade(1) Free(part)
		end
		local good = taken and math.abs(alpha - 0.6) < 0.001
		if not good then fails = fails + 1 end
		print(("%s %s, %s: %.2f"):format(good and "PASS" or "FAIL", name, order, alpha) .. (taken and "" or " (the fade never took it: nothing tested)"))
	end
end
Held("unit frame part", function(p) ns.UnitPartSetHidden(p, true) end, function(p) ns.UnitPartSetHidden(p, false) end)
Held("Addon Conflicts hide", Find("Conflicts.lua", "Hold"), Find("Conflicts.lua", "Release"))
local Veil = Find("Style/Class/ClassKit.lua", "Veil")
Held("class theme veil", Veil and function(p) Veil(p, true) end, Veil and function(p) Veil(p, false) end)
local Mini = Find("Style/MinimapStyle.lua", "SetHidden")
Held("minimap art", Mini and function(p) Mini(p, true) end, Mini and function(p) Mini(p, false) end)
print(("%s glowopacity %s: %d failed"):format(fails == 0 and "PASS" or "FAIL", client, fails))
os.exit(fails == 0 and 0 or 1)

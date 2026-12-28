-- EllesmereUI's own quest tracker on retail and the game's boss list (B190), offline:
--   python -I Tools/offline/run.py Tools/offline/euikeptscenario.lua [retail|forever] < /dev/null
-- With its custom tracker on, EllesmereUI holds the game's ObjectiveTrackerFrame
-- at alpha 0 and keeps the scenario section drawn by having it ignore that
-- (EllesmereUIQuestTracker_Skin.lua MuteBlizzardTracker, SetKept, read in
-- v10.2.3). The section must follow the Quest tracker row (ns.heldRoots, set by
-- Support/EllesmereUI.lua's scan): drawn when the row is up, gone when it's
-- hidden, at the row's Opacity while hidden, back when the row is let go.
-- The same without EllesmereUI as the control. On Forever it keeps nothing of
-- the game's tracker: nothing is set there. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "retail"
local loaded = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
	-- (The loader's does nothing: a part's own alpha is kept by a hook.)
	hooksecurefunc = function(obj, name, fn)
		if type(obj) == "string" then obj, name, fn = _G, obj, name end
		local orig = obj[name]
		if type(orig) ~= "function" then return end
		rawset(obj, name, function(...)
			local a, b, c = orig(...)
			fn(...)
			return a, b, c
		end)
	end
end)
local now = 1000
rawset(_G, "GetTime", function() return now end)
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Frame(parent)
	local f = wow.CreateFrame("Frame", nil, parent)
	local alpha, ignore = 1, false
	rawset(f, "GetAlpha", function() return alpha end)
	rawset(f, "SetAlpha", function(_, a) alpha = a end)
	rawset(f, "IsForbidden", function() return false end)
	rawset(f, "GetParent", function() return parent end)
	rawset(f, "GetRegions", function() end)
	rawset(f, "GetChildren", function() end)
	rawset(f, "IsIgnoringParentAlpha", function() return ignore end)
	rawset(f, "SetIgnoreParentAlpha", function(self, on) ignore = on ns.OnIgnoreParentAlpha(self, on) end)
	rawset(f, "GetEffectiveAlpha", function()
		return alpha * (not ignore and parent ~= UIParent and parent:GetEffectiveAlpha() or 1)
	end)
	return f
end

-- Support/EllesmereUI.lua's own scan for its tracker, as the game would run it.
local scans = {}
local addScanner = ns.AddScanner
ns.AddScanner = function(fn) scans[#scans + 1] = fn return addScanner(fn) end
loaded.EllesmereUI, loaded.EllesmereUIQuestTracker = true, true
wow.Fire("ADDON_LOADED", "EllesmereUIQuestTracker")
ns.AddScanner = addScanner
assert(#scans > 0, "Support/EllesmereUI.lua's scan not found")
local function Scan() for _, fn in ipairs(scans) do fn() end end

local tracker, section, entry
local function Fresh(eui)
	tracker = Frame(UIParent)
	section = Frame(tracker)
	rawset(tracker, "GetChildren", function() return section end)
	_G.ObjectiveTrackerFrame = tracker
	_G.EUI_CustomQuestTracker = eui and Frame(UIParent) or nil
	if eui then
		tracker:SetAlpha(0)
		local set = tracker.SetAlpha
		rawset(tracker, "SetAlpha", function(self, a)
			set(self, a)
			if a ~= 0 then set(self, 0) end
		end)
		section:SetIgnoreParentAlpha(true)
	end
	for i = #ns.managed, 1, -1 do
		if ns.managed[i].group == "quests" then table.remove(ns.managed, i) end
	end
	entry = { frame = tracker, alpha = 1, baseAlpha = tracker:GetAlpha(), applied = tracker:GetAlpha(),
		ownAlpha = true, group = "quests", name = "ObjectiveTrackerFrame" }
	table.insert(ns.managed, entry)
end
local who
local function Row(alpha)
	for _ = 1, 2 do
		now = now + 1
		ns.SetEntryAlpha(entry, alpha)
	end
end
local function Drawn(want, text)
	local seen = section:GetEffectiveAlpha()
	Check(math.abs(seen - want) < 0.01, ("%s, %s: the boss list is drawn at %.2f, want %.2f"):format(who, text, seen, want))
end

if client ~= "retail" then
	Fresh(true)
	Scan()
	Check(ns.heldRoots[tracker] == nil, "Forever: the game's tracker isn't taken as held")
	print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
	return
end

for _, eui in ipairs({ false, true }) do
	who = eui and "EllesmereUI's tracker" or "the game's tracker"
	Fresh(eui)
	Scan()
	Drawn(1, "nothing faded yet")
	Row(1) Drawn(1, "the row up")
	Row(0.5) Drawn(0.5, "half way")
	-- (A real fade: small steps, the cheap ones between the full looks.)
	for step = 1, 9 do
		now = now + 0.02
		ns.SetEntryAlpha(entry, 0.5 - step * 0.05)
	end
	Drawn(0.05, "stepped down")
	Row(0) Drawn(0, "the row hidden")
	Row(1) Drawn(1, "the row up again")
	entry.hiddenFloor = 0.3
	Row(0) Drawn(0.3, "hidden at Opacity while hidden 30%")
	entry.hiddenFloor = nil
	Row(0) Drawn(0, "hidden")
end

-- (EllesmereUI lets its kept parts go and takes them back while the row is hidden.)
Row(0)
section:SetIgnoreParentAlpha(false)
Drawn(0, "its own hide while the row is hidden")
section:SetIgnoreParentAlpha(true)
Drawn(0, "kept again while the row is hidden")
Row(1) Drawn(1, "then the row up")
section:SetIgnoreParentAlpha(false)
Drawn(0, "hidden by EllesmereUI's own rule, the row up")
section:SetIgnoreParentAlpha(true)
Drawn(1, "shown by EllesmereUI again, the row up")

-- (Its own alpha, set meanwhile, is kept.)
Row(0)
section:SetAlpha(0.8)
Drawn(0, "its own alpha set while hidden")
Row(1) Drawn(0.8, "back at its own alpha")
section:SetAlpha(1)

-- (The row let go while hidden: its page's Show in switched off.)
Row(0)
ns.RemoveGroupFrames("quests")
Drawn(1, "the row let go while hidden")

-- (Faded before our scan has seen EllesmereUI's tracker: right at the scan.)
Fresh(true)
Row(1)
Scan()
Drawn(1, "faded before the scan, the row up")
Fresh(true)
Row(0)
Scan()
Drawn(0, "faded before the scan, the row hidden")
Row(1) Drawn(1, "then up")
print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))

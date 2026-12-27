-- A look's switch under its feature's too (the user 2026-12-11: a look, its feature's
-- Style tab since 5a57ca8b, goes off when its feature's switch is off; Core.lua's
-- LOOK_FEATURE), on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/lookfeature.lua [forever|retail] < /dev/null
-- 1. Every Interface look made (ns.STYLE_PAGES) has a feature: its switch, or one it's under, in
--    LOOK_FEATURE, or it's one of LEFT_OUT below (said why). A new look must be placed.
-- 2. Each LOOK_FEATURE look, its feature's switch off (every one, for a list): ns.StyleOn,
--    ns.Setting, ns.PageSetting and ns.PageOn read it off, ns.MasterOff and
--    ns.FeatureHeldOff held, and its page's switch greyed (ns.PageSwitchOff). Back on: on.
--    Each look under it (Nameplate Layout, Your Cast Bar...) off with it too.
-- 3. Raid Style: off only with both party and raid off.
-- 4. ns.LookFeaturesChanged: true after a feature flips, false with nothing changed (the
--    options' Refresh refreshes the looks by it).
-- 5. The options' "Off with ..." line names the page's switch for a look held by its
--    feature, the General page's for one held by Enable Style.
-- 7. Every look's switch is under Enable Style (styleGeneral): with it off, held and its
--    tab greyed, as ns.StyleOn already reads it (Range Vision's was missed 2026-12-02 to
--    12-11: its look went off, its tab stayed on). Names' and the Visions' aren't, since
--    31ff8c34 (NOT_UNDER): on, not held, with it off. (2026-12-26)
-- Exit 1 on any FAIL.
local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
end)
RunTimers()
local fails, passes = 0, 0
local function Check(ok, text)
	if ok then passes = passes + 1 else fails = fails + 1 print("FAIL " .. text) end
end
if ns.MakeLazyPages then ns.MakeLazyPages("lookfeature test") end
RunTimers()
local L, db = ns.L, ns.db

-- (Looks with no feature over them, by their switch: Combat Text's and Text on You's icon
-- is only looks; the Visions' and Atmosphere effects' looks (the user 2026-12-11, "Interface
-- looks only": they draw nothing with their feature off, and Vitals' theme read through its
-- look broke a Reset with Vitals off). A look made in another hub fails here: place it.)
local LEFT_OUT = { combatTextStyle = true, selfTextStyle = true }
local OTHER_HUBS = { Visions = true, Atmosphere = true, Style = true }
local LOOK_FEATURE = ns.LOOK_FEATURE or {}
local function FeatureOf(key)
	local node = key
	for _ = 1, 10 do
		if not node then return nil end
		if LOOK_FEATURE[node] then return LOOK_FEATURE[node], node end
		node = ns.PageSwitchOf(node)
	end
end
local function List(feature) return type(feature) == "table" and feature or { feature } end
-- (Keys and every switch they're under: a fresh install has the HUD's and Atmosphere's
-- own switches off, so "its feature on" turns the whole way up on.)
local function Chain(keys)
	local out, seen = {}, {}
	for _, key in ipairs(keys) do
		local node = key
		for _ = 1, 10 do
			if not node or seen[node] then break end
			seen[node] = true
			out[#out + 1] = node
			node = ns.PageSwitchOf(node)
		end
	end
	return out
end

-- 1.
local checked = 0
for page in pairs(ns.STYLE_PAGES) do
	local key = (not ns.PageMade or ns.PageMade(page)) and ns.PageSwitchKey(page) or nil
	if key then
		checked = checked + 1
		local otherHub = OTHER_HUBS[ns.PageHub(page) or ""]
		if otherHub then
			Check(FeatureOf(key) == nil, ("%s (%s): a %s look, kept off LOOK_FEATURE"):format(page, key, ns.PageHub(page)))
		else
			Check(FeatureOf(key) ~= nil or LEFT_OUT[key], ("%s (%s): no feature over it (LOOK_FEATURE)"):format(page, key))
		end
	end
end
-- (Text on You's only on WoW Forever. 20 or more till 2026-12-26: the one page each redesigns took the rest; Chat Bubbles' went 2026-12-27.)
Check(checked >= (client == "retail" and 13 or 14), "looks made: " .. checked)

-- 2.
local function Set(keys, value)
	local was = {}
	for i, key in ipairs(keys) do was[i] = db[key] db[key] = value end
	return was
end
local function Put(keys, was)
	for i, key in ipairs(keys) do db[key] = was[i] end
end
for page in pairs(ns.STYLE_PAGES) do
	local key = ns.PageSwitchKey(page)
	local feature = key and FeatureOf(key)
	if feature then
		local keys = List(feature)
		local wasLook, wasStyle = db[key], db.styleGeneral
		db[key], db.styleGeneral = true, true
		-- (Whatever the look's own masters between it and its feature: Nameplate Layout's,
		-- Nameplate Style's switch; Your Cast Bar's, Unit Style's.)
		local masters, m = {}, ns.PageSwitchOf(key)
		for _ = 1, 10 do
			if not m or m == "styleGeneral" then break end
			masters[#masters + 1] = m
			m = ns.PageSwitchOf(m)
		end
		local wasMasters = Set(masters, true)
		local wasOn = Set(Chain(keys), true)
		local onBefore = ns.StyleOn(key)
		local was = Set(keys, false)
		local name = ("%s (%s, under %s)"):format(page, key, table.concat(keys, "+"))
		Check(onBefore, name .. ": on with its feature on")
		Check(not ns.StyleOn(key), name .. ": ns.StyleOn off with its feature off")
		Check(not ns.Setting(key), name .. ": ns.Setting off")
		Check(not ns.PageSetting(key), name .. ": ns.PageSetting off")
		Check(not ns.PageOn(key), name .. ": ns.PageOn off")
		Check(ns.MasterOff(key), name .. ": ns.MasterOff held")
		Check(ns.FeatureHeldOff(key), name .. ": ns.FeatureHeldOff")
		Check(ns.PageSwitchOff(page), name .. ": its page's switch greyed (ns.PageSwitchOff)")
		Check(ns.HeldSwitchLine and ns.HeldSwitchLine(key) == L["Off with this page's switch."],
			name .. ": says it's off with the page's switch")
		Put(keys, was)
		Check(ns.StyleOn(key) == onBefore, name .. ": back as it was with its feature back on")
		Put(Chain(keys), wasOn)
		Put(masters, wasMasters)
		db[key], db.styleGeneral = wasLook, wasStyle
	end
end

-- 3.
do
	local all = Chain({ "rfStyle", "styleGeneral", "showInParty", "showInRaid" })
	local was = Set(all, true)
	db.showInRaid = false
	Check(ns.StyleOn("rfStyle"), "Raid Style: on with party frames on, raid off")
	db.showInRaid, db.showInParty = true, false
	Check(ns.StyleOn("rfStyle"), "Raid Style: on with raid frames on, party off")
	db.showInRaid = false
	Check(not ns.StyleOn("rfStyle"), "Raid Style: off with both off")
	Put(all, was)
end

-- 4.
do
	local all = Chain({ "showInBars" })
	local wasAll = Set(all, true)
	ns.LookFeaturesChanged()
	Check(not ns.LookFeaturesChanged(), "LookFeaturesChanged: false with nothing changed")
	local was = db.showInBars
	db.showInBars = false -- (on above, with the switches it's under)
	Check(ns.LookFeaturesChanged(), "LookFeaturesChanged: true after Action Bars' Show flipped")
	db.showInBars = was
	Check(ns.LookFeaturesChanged(), "LookFeaturesChanged: true after it flipped back")
	Put(all, wasAll)
	ns.LookFeaturesChanged()
end

-- 5.
do
	local all = Chain({ "styleGeneral", "showInBars", "abStyle" })
	local was = Set(all, true)
	db.styleGeneral = false
	Check(ns.HeldSwitchLine("abStyle") == L["Off with the General page's switch."],
		"Action Style held by Enable Style: the General page's line")
	-- (Both off: Enable Style named first, as turning the page on alone leaves the look
	-- held by it. Checkup 2026-12-11.)
	db.showInBars = false
	Check(ns.HeldSwitchLine("abStyle") == L["Off with the General page's switch."],
		"Action Style held by Enable Style and its feature: the General page's line")
	Put(all, was)
end

-- 7. (Before the kit's step, 6, which swaps the clock.)
do
	-- (What Cinematic draws itself: its own switch, never Enable Style's.)
	local NOT_UNDER = { plateNameStyle = true, lowHealthStyle = true, visionsStyle = true }
	local seen = {}
	for page in pairs(ns.STYLE_PAGES) do
		local key = (not ns.PageMade or ns.PageMade(page)) and ns.PageSwitchKey(page) or nil
		if key and not seen[key] then
			seen[key] = true
			local under, m = false, key
			for _ = 1, 10 do
				m = ns.PageSwitchOf(m)
				if not m then break end
				if m == "styleGeneral" then under = true break end
			end
			local free = NOT_UNDER[key] == true
			Check(under == not free, ("%s (%s): %s Enable Style (styleGeneral)"):format(page, key, free and "not under" or "under"))
			local on = { key }
			for _, feature in ipairs(List(FeatureOf(key))) do on[#on + 1] = feature end
			local all = Chain(on)
			local was = Set(all, true)
			db.styleGeneral = false
			-- (Name Style's own answer is ns.NameStyleOn.)
			local drawn = ns.StyleOn(key) and true or false
			if key == "plateNameStyle" then drawn = drawn and ns.NameStyleOn() end
			local held, off = ns.MasterOff(key) and true or false, ns.PageSwitchOff(page) and true or false
			Check(held == not free and off == not free and drawn == free,
				("%s (%s): Enable Style off: held %s, greyed %s, StyleOn %s"):format(page, key,
				tostring(ns.MasterOff(key)), tostring(ns.PageSwitchOff(page)), tostring(ns.StyleOn(key))))
			Put(all, was)
		end
	end
end

-- 5b. Vitals Style stays on with Vitals Vision off (its theme read through its look:
-- a Reset with Vitals off must keep the theme picked, check.lua's Vitals theme check).
do
	local all = Chain({ "lowHealthStyle", "styleGeneral" })
	local was = Set(all, true)
	local vitals = db.lowHealth
	db.lowHealth = false
	Check(ns.StyleOn("lowHealthStyle"), "Vitals Style: still on with Vitals Vision off")
	db.lowHealth = vitals
	Put(all, was)
end

-- 6. The in-game step (Dev/StyleLinksTest.lua's lookfeature) run here through the kit, as
-- Slash.lua's debug fallback does: its two verdicts PASS (Action Bars' Show flipped off as
-- its right-click does: Action Style off, its tab greyed, the bars' look refreshed; back on).
do
	local now = 1000
	local clock = {}
	GetTime = function() return now end -- luacheck: ignore 121
	C_Timer.After = function(delay, fn) clock[#clock + 1] = { at = now + (delay or 0), fn = fn } end -- luacheck: ignore 122
	C_Timer.NewTicker = function(every, fn) -- luacheck: ignore 122
		local t = { every = every, at = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		clock[#clock + 1] = t
		return t
	end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			for i = #clock, 1, -1 do
				local t = clock[i]
				if t.cancelled then
					table.remove(clock, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(clock, i) end
					pcall(t.fn, t)
				end
			end
			RunTimers()
			if ns.TestKitTick then pcall(ns.TestKitTick, 0.1) end
		end
	end
	if not (ns.TestKitRun and ns.TestKit and ns.TestKit.Has and ns.TestKit.Has("stylelinks")) then
		Check(false, "stylelinks: no kit test (Dev/StyleLinksTest.lua in CinematicDev.toc?)")
	else
		ns.TestKitRun("stylelinks lookfeature")
		Advance(20)
		local log = CinematicDB.styleLinksTestLog or {}
		local pass, fail, text = 0, 0, {}
		for _, line in ipairs(log) do
			-- (Each verdict's own line, not the "verdicts:" summary that repeats them.)
			if not line:find("verdicts:") then
				if line:find("PASS lookfeature") then pass = pass + 1 end
				if line:find("FAIL ") or line:find("UNSURE ") then fail = fail + 1 text[#text + 1] = line end
			end
		end
		Check(pass == 2 and fail == 0, ("stylelinks lookfeature: 2 PASS, no FAIL (%d, %d: %s; log %d lines, last: %s)")
			:format(pass, fail, table.concat(text, " | "), #log, tostring(log[#log])))
		Check(db.showInBars ~= false, "stylelinks lookfeature: Action Bars' Show back on")
	end
end

print(("%s: %d passed, %d failed"):format(client, passes, fails))
-- (The all-passed end Tools/prerelease.py reads: this test prints only its FAILs.)
if fails == 0 then print("ALL PASS") end
os.exit(fails > 0 and 1 or 0)

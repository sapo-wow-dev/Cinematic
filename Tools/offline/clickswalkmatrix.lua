-- The faded action bars' clicks (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/clickswalkmatrix.lua [forever|retail]
-- A bar faded right out stops taking clicks (its buttons), and a fight's
-- start gives them back (protected in it); the first frames pass after it
-- takes them off again (Frames.lua ns.UpdateEntryClicks). That walked each
-- bar and all below it, a table a frame, every fight's end: 5.8 ms and 270 KB
-- in one frame in game (18 bars, 180 frames, /cine debug perf clickswalk
-- 2026-12-03). Now each bar's frames that take clicks are found once and
-- kept. Checked on 18 stand-in bars of 12 buttons (each with 2 parts that
-- take none): the same frames off and back as ever, through two fights;
-- the fight's end walks nothing and makes (almost) nothing; a button the
-- game adds later, and an Edit Mode layout change, are walked again; one
-- the game turned off itself stays off and is still kept; at most 2 bars
-- walked a frame. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", "")
	if line ~= "" and not line:find("^#") then
		local chunk = loadfile((line:gsub("\\", "/")))
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local now, locked = 100, false
GetTime = function() return now end
InCombatLockdown = function() return locked end
-- (The real check wants a game frame; these stand-ins are all reachable.)
ns.Reachable = function(frame) return type(frame) == "table" end
-- (Edit Mode closed: the stand-in's catch-all answers it open, and bars in
-- it keep their clicks, as they should.)
EditModeManagerFrame = { IsEditModeActive = function() return false end }
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(ns.UpdateEntryClicks and ns.EntryClicksBack, "the click helpers found")
if not ns.UpdateEntryClicks then return print("1 FAILED") end

-- Stand-in frames: clicks on or off, children, and the walk's reads counted.
local walked = 0
local Frame = {}
Frame.__index = Frame
local function New(clicks)
	return setmetatable({ clicks = clicks, kids = {} }, Frame)
end
function Frame:IsMouseClickEnabled() return self.clicks end
function Frame:SetMouseClickEnabled(on) self.clicks = on and true or false end
function Frame:GetChildren()
	walked = walked + 1
	return unpack(self.kids)
end
function Frame:GetNumChildren() return #self.kids end
function Frame:IsForbidden() return false end
local entries, buttons = {}, {}
for b = 1, 18 do
	local bar = New(false)
	for i = 1, 12 do
		local button = New(true)
		button.kids = { New(false), New(false) }
		bar.kids[i] = button
		buttons[#buttons + 1] = button
	end
	entries[b] = { frame = bar, group = b % 3 == 0 and "sidebars" or "bars", name = "Bar" .. b, alpha = 0 }
end
-- (Managed, as a fight's start gives clicks back to the managed bars.)
ns.managed = ns.managed or {}
for _, entry in ipairs(entries) do ns.managed[#ns.managed + 1] = entry end
local function On()
	local n = 0
	for _, button in ipairs(buttons) do if button.clicks then n = n + 1 end end
	return n
end
-- One frames pass over the faded bars (as the pass calls it, each a frame).
local function Pass()
	now = now + 0.2
	for _, entry in ipairs(entries) do ns.UpdateEntryClicks(entry, 0) end
end
local function FightStart()
	wow.Fire("PLAYER_REGEN_DISABLED")
	locked = true
end
local function FightEnd()
	locked = false
	wow.Fire("PLAYER_REGEN_ENABLED")
end

-- Faded: every bar walked, 2 a frame, its buttons' clicks off.
for _ = 1, 9 do Pass() end
Check(On() == 0, ("faded: every button's clicks off after 9 passes, 2 bars walked a frame (%d still on)"):format(On()))
walked = 0
now = now + 0.2
ns.UpdateEntryClicks(entries[1], 0)
Check(walked == 0, "faded and off already: nothing walked again")

-- Two fights: clicks back at each start, off again at each end.
for fight = 1, 2 do
	FightStart()
	Check(On() == #buttons, ("fight %d's start: every button's clicks back (%d of %d)"):format(fight, On(), #buttons))
	Pass()
	Check(On() == #buttons, ("fight %d: nothing turned off while locked down (%d)"):format(fight, On()))
	FightEnd()
	walked = 0
	collectgarbage("collect")
	collectgarbage("stop")
	local kb0 = collectgarbage("count")
	Pass()
	local kb = collectgarbage("count") - kb0
	collectgarbage("restart")
	Check(On() == 0, ("fight %d's end: every button's clicks off in one pass (%d still on)"):format(fight, On()))
	Check(walked == 0, ("fight %d's end: no bar walked (%d frames' children read; was every bar's)"):format(fight, walked))
	Check(kb < 2, ("fight %d's end: %.2f KB made (under 2; the old walk: 57 KB here, 270 in game)"):format(fight, kb))
end

-- A button the game adds later: the bar's child count changed, walked again.
local late = New(true)
entries[4].frame.kids[13] = late
FightStart() FightEnd()
walked = 0
Pass()
-- (One bar: itself, 13 buttons, 24 parts read: 38.)
Check(not late.clicks and walked == 38,
	("a button added later: its clicks off too, that bar alone walked again (%d frames read, 38; the old walk read every bar: 667)"):format(walked))
buttons[#buttons + 1] = late

-- An Edit Mode layout change: every bar walked again (2 a frame).
wow.Fire("EDIT_MODE_LAYOUTS_UPDATED")
FightStart() FightEnd()
walked = 0
Pass()
Check(walked > 0 and walked <= 2 * 40, ("a layout change: walked again, 2 bars a frame (%d frames read)"):format(walked))
for _ = 1, 9 do Pass() end
Check(On() == 0, ("a layout change: every button off again after the walks (%d on)"):format(On()))

-- A button the game turned off itself: stays off when the clicks come back,
-- and is still kept: taken off again once the game turns it on.
local own = buttons[5]
FightStart()
own.clicks = false -- (the game turns it off in the fight: not ours)
FightEnd()
Pass()
FightStart()
Check(own.clicks == false, "a button the game turned off: not given clicks back by us")
own.clicks = true
FightEnd()
Pass()
Check(own.clicks == false, "...still kept: turned off again once the game gave it clicks")

-- Up again (hovered, alpha 1): clicks back at once, out of a fight.
for _, entry in ipairs(entries) do ns.UpdateEntryClicks(entry, 1) end
Check(On() == #buttons, ("up again: every button's clicks back (%d of %d)"):format(On(), #buttons))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))

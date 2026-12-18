-- Hidden frames let clicks through, in every group (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/clickthrough.lua [forever|retail]
-- 2026-12-17, the user: a Mouseover group turned off (the quest tracker's)
-- still took clicks in CineMode. Clicks used to go through for the action bars
-- only. Now: hidden (alpha 0) or fading in (alpha under its target) = clicks go
-- through; arrived at its target, or full = the frame behaves as usual.
-- Left alone: the faint look (Opacity while hidden), Edit Mode, fights, the
-- groups with no clicks of their own, the secret curve. PASS or FAIL per check.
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
local locked, editing, now = false, false, 100
GetTime = function() return now end
InCombatLockdown = function() return locked end
ns.Reachable = function(frame) return type(frame) == "table" end
EditModeManagerFrame = { IsEditModeActive = function() return editing end }
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if not ns.UpdateEntryClicks then return print("1 FAILED (no ns.UpdateEntryClicks)") end

local Frame = {}
Frame.__index = Frame
local function New(clicks)
	return setmetatable({ clicks = clicks, kids = {} }, Frame)
end
function Frame:IsMouseClickEnabled() return self.clicks end
function Frame:SetMouseClickEnabled(on) self.clicks = on and true or false end
function Frame:GetChildren() return unpack(self.kids) end
function Frame:GetNumChildren() return #self.kids end
function Frame:IsForbidden() return false end

ns.managed = ns.managed or {}
-- A frame with a child that takes clicks, in a group.
local function Make(group)
	local frame = New(true)
	frame.kids = { New(true) }
	local entry = { frame = frame, group = group, name = "T_" .. group, alpha = 1, dirtyTarget = 1 }
	ns.managed[#ns.managed + 1] = entry
	return entry
end
local function Clicks(entry) return entry.frame.clicks and entry.frame.kids[1].clicks end
-- The pass's own order: its target, then the alpha it draws.
local function Step(entry, alpha, target)
	now = now + 0.2 -- (a walk is two bars a frame)
	entry.dirtyTarget = target
	entry.alpha = alpha
	ns.UpdateEntryClicks(entry, alpha)
end

-- Every group but the left-out ones: the quest tracker (the user's), and the
-- others a player sees hidden in CineMode.
for _, group in ipairs({ "quests", "buffs", "player", "target", "party", "chat", "cooldowns", "castbar",
	"questtimer", "swing", "meters", "encounter", "bars", "sidebars", "addon:Test" }) do
	local entry = Make(group)
	Step(entry, 1, 1)
	Check(Clicks(entry), group .. ": shown, clicks as usual")
	Step(entry, 0.6, 0) -- (fading out: on its way to hidden)
	Check(not Clicks(entry), group .. ": fading out to hidden, clicks go through")
	Step(entry, 0, 0)
	Check(not Clicks(entry), group .. ": hidden, clicks go through (it and what's under it)")
	Step(entry, 0.3, 1)
	Check(not Clicks(entry), group .. ": fading in (0.3 of 1), clicks still go through")
	Step(entry, 0.99, 1)
	Check(not Clicks(entry), group .. ": nearly there (0.99 of 1), clicks still go through")
	Step(entry, 1, 1)
	Check(Clicks(entry), group .. ": arrived, clicks back")
end

-- The mouse on it, coming up (B93, 2026-12-18): clicks work while it fades in, from the
-- first step above 0; the mouse gone, the rest of the fade takes none again.
for _, group in ipairs({ "bars", "sidebars", "quests", "buffs", "chat", "player" }) do
	local entry = Make(group)
	Step(entry, 0, 0)
	entry.hoverUp = true
	Step(entry, 0.05, 1)
	Check(Clicks(entry), group .. ": mouse on it, fading in at 0.05, clicks work")
	Step(entry, 0.6, 1)
	Check(Clicks(entry), group .. ": mouse on it, fading in at 0.6, clicks work")
	entry.hoverUp = nil
	Step(entry, 0.7, 0)
	Check(not Clicks(entry), group .. ": mouse gone, fading out, clicks go through")
	entry.hoverUp = true
	Step(entry, 0, 0)
	Check(not Clicks(entry), group .. ": hidden, even with hoverUp, clicks go through (alpha 0)")
end

-- A frame whose target is a share (half): arrived at it, clicks back.
local share = Make("buffs")
Step(share, 0, 0)
Step(share, 0.3, 0.5)
Check(not Clicks(share), "a share of 0.5: at 0.3, clicks go through")
Step(share, 0.5, 0.5)
Check(Clicks(share), "a share of 0.5: arrived at 0.5, clicks back")

-- The faint look keeps its clicks (Opacity while hidden).
local faint = Make("quests")
faint.hiddenFloor = 0.3
Step(faint, 0, 0)
ns.UpdateEntryClicks(faint, 0.3)
Check(Clicks(faint), "Opacity while hidden: the faint frame still takes clicks")

-- A texture some row fades (q7b19: CompactPartyFrameMember1AggroHighlight): it has
-- SetMouseClickEnabled here but no GetChildren; skipped, no error.
do
	local texture = { SetMouseClickEnabled = function() end, IsMouseClickEnabled = function() return true end }
	local entry = { frame = texture, group = "raidthreat", name = "AggroTexture", alpha = 0, dirtyTarget = 0 }
	local ok, err = pcall(ns.UpdateEntryClicks, entry, 0)
	Check(ok, "a texture entry (no GetChildren): skipped, no error" .. (ok and "" or (": " .. tostring(err))))
end

-- Left out: no clicks of their own, the minimap, the raid tiles, secret curve.
for _, group in ipairs({ "prd", "prdpower", "waypoint", "gamepadreticle", "minimap", "raidplayers", "raidpets" }) do
	local entry = Make(group)
	Step(entry, 0, 0)
	Check(Clicks(entry), group .. ": left alone, clicks untouched")
end
local secret = Make("buffs")
secret.manaSecret = true
Step(secret, 0, 0)
Check(Clicks(secret), "drawn from the game's secret curve at 0: clicks untouched")

-- A fight gives them back (protected), and they go off again after it.
local fought = Make("quests")
Step(fought, 0, 0)
Check(not Clicks(fought), "fight: hidden before it")
wow.Fire("PLAYER_REGEN_DISABLED") -- (the event comes just before the lockdown)
locked = true
Check(Clicks(fought), "fight: clicks back as it starts")
Step(fought, 0, 0)
Check(Clicks(fought), "fight: nothing turned off while locked down")
locked = false
wow.Fire("PLAYER_REGEN_ENABLED")
Step(fought, 0, 0)
Check(not Clicks(fought), "fight: off again after it")

-- Edit Mode: clicks stay on.
local edit = Make("quests")
editing = true
Step(edit, 0, 0)
Check(Clicks(edit), "Edit Mode: a hidden frame keeps its clicks (dragged there)")
editing = false
Step(edit, 0, 0)
Check(not Clicks(edit), "Edit Mode closed: off again")

-- Made under a hidden frame later (a quest block): found by its child count.
local late = New(true)
local tracker = Make("quests")
Step(tracker, 0, 0)
tracker.frame.kids[2] = late
Step(tracker, 0, 0)
Check(not late.clicks, "a block made under a hidden frame: its clicks off too")
-- A child the game turned off itself stays off, and is given back off.
local own = New(false)
local owner = Make("quests")
owner.frame.kids[2] = own
Step(owner, 0, 0)
Step(owner, 1, 1)
Check(own.clicks == false, "a child the game turned off: not turned on by us")
Check(Clicks(owner), "shown again: the rest back")

-- Twenty frames hidden in one frame: the cap puts most off, a timer of its own
-- finishes them (q4d24: 25 of 45 waited seconds for the pass at rest).
do
	local timers = {}
	local api = rawget(_G, "C_Timer") or {}
	rawset(_G, "C_Timer", api)
	api.After = function(_, fn) timers[#timers + 1] = fn end
	local many = {}
	for i = 1, 20 do many[i] = Make("bars") end
	now = now + 1
	for _, entry in ipairs(many) do entry.dirtyTarget, entry.alpha = 0, 0 ns.UpdateEntryClicks(entry, 0) end
	local off = 0
	for _, entry in ipairs(many) do if not Clicks(entry) then off = off + 1 end end
	Check(off == 6, ("20 hidden at once: 6 walked in the frame, the rest wait (%d off)"):format(off))
	Check(#timers == 1, ("one timer armed for the rest (%d)"):format(#timers))
	local drains = 0
	while #timers > 0 and drains < 10 do
		now = now + 0.1
		local fn = table.remove(timers, 1)
		fn()
		drains = drains + 1
	end
	off = 0
	for _, entry in ipairs(many) do if not Clicks(entry) then off = off + 1 end end
	Check(off == 20 and drains == 3, ("the timer finished them: all 20 off in %d drains (3 expected: 6 in the frame, 6, 6, 2)"):format(drains))
	Check(#timers == 0, "no timer left once nothing waits")
end

-- Settled hidden frame: nothing walked or made on the next passes.
local steady = Make("quests")
Step(steady, 0, 0)
local walked = 0
steady.frame.GetChildren = function(self) walked = walked + 1 return unpack(self.kids) end
collectgarbage("collect")
collectgarbage("stop")
local kb0 = collectgarbage("count")
for _ = 1, 50 do now = now + 0.2 ns.UpdateEntryClicks(steady, 0) end
local kb = collectgarbage("count") - kb0
collectgarbage("restart")
Check(walked == 0, ("hidden and off already: 50 passes walked nothing (%d)"):format(walked))
Check(kb < 2, ("hidden and off already: 50 passes made %.2f KB (under 2)"):format(kb))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))

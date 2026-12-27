-- /cine debug rolllook's page and takeover steps (Dev/RollLookTest.lua) run through offline: to DONE with no fail, your settings back
-- after it, and a test that can fail: a page that never plays its roll.
--   python -I Tools/offline/run.py Tools/offline/rolllookkit.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
	C_Texture = C_Texture or {}
	C_Texture.GetAtlasInfo = function() return { width = 20, height = 18, file = 1, leftTexCoord = 0, rightTexCoord = 1,
		topTexCoord = 0, bottomTexCoord = 1 } end
end)
if not ns.hasRollWindow then print("PASS no Roll Vision on this client") return end
local fails, now, shots = 0, 100, 0
ns.noRealLayout = true
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
local timers = {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { Cancel = function(self) self.cancelled = true end }
	local function Tick()
		if t.cancelled then return end
		fn(t)
		C_Timer.After(every, Tick)
	end
	C_Timer.After(every, Tick)
	return t
end
Screenshot = function() shots = shots + 1 end
ns.IsCineModeOn = function() return false end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
InCombatLockdown = function() return false end
debugprofilestop = function() return os.clock() * 1000 end
ns.HideUIPanel = nil
HideUIPanel = function(frame) frame:Hide() end

-- (The stand-in's Click runs no OnClick: the page's buttons given the game's.)
local MakeFrame = CreateFrame
CreateFrame = function(...)
	local frame = MakeFrame(...)
	frame.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn and self:IsEnabled() ~= false then fn(self, button or "LeftButton") end
	end
	return frame
end
-- (The page made, as on first open: the stand-in's OpenOptions makes none.)
local open = ns.OpenOptions
ns.OpenOptions = function(page, ...)
	if ns.MakeLazyPages then ns.MakeLazyPages("rolllook test", { { canvas = ns.SettingsPageCanvas("Roll Vision") } }) end
	return open(page, ...)
end

local stuck = false
local function Go(what, wantFails, step)
	shots = 0
	local was = {}
	for key, value in pairs(ns.db) do if type(value) ~= "table" then was[key] = value end end
	ns.HandleSlash("debug rolllook " .. (step or "page"))
	local till = now + 300
	while now < till and ns.TestKit.Running() do
		now = now + 0.05
		local due = timers
		timers = {}
		for _, t in ipairs(due) do
			if t.at <= now then
				local ok, err = pcall(t.fn)
				if not ok and tostring(err):find("Roll") then print("timer: " .. tostring(err)) fails = fails + 1 end
			else
				timers[#timers + 1] = t
			end
		end
		-- (The picture's loop, as the game runs it while its eye plays.)
		local P = ns.cardPages and ns.cardPages["Roll Vision"]
		if P and P.pictureFrame.Playing() and not stuck then
			for _, child in ipairs({ P.pictureFrame:GetChildren() }) do
				local update = child:IsShown() and child:GetScript("OnUpdate")
				if update then update(child, 0.05) end
			end
		end
	end
	local bad, done = 0, 0
	local log = CinematicDB.rollLookTestLog or {}
	for _, line in ipairs(log) do
		if line:find("verdict FAIL") then bad = bad + 1 end
		if line:find("DONE: ") then done = done + 1 end
	end
	local ok = done == 1 and (wantFails == 0 and bad == 0 or wantFails > 0 and bad >= wantFails)
	Check(ok, ("%s: DONE with %d fail(s), %d shots"):format(what, bad, shots))
	if not ok then for _, line in ipairs(log) do print("    " .. line:sub(1, 230)) end end
	local lost = {}
	for key, value in pairs(was) do if ns.db[key] ~= value and key:find("^roll") then lost[#lost + 1] = key end end
	Check(#lost == 0, what .. ": your settings back " .. table.concat(lost, " "))
end
ns.db.rollLook, ns.db.rollShowPartyRare = "plain", "winner" -- (settings of your own, to find again)
Go("as it should be", 0)
-- (In place of the game's roll window: its four frames and its roll calls stood in for.)
for i = 1, 4 do _G["GroupLootFrame" .. i] = CreateFrame("Frame", nil, UIParent) _G["GroupLootFrame" .. i]:Hide() end
UIParent.IsEventRegistered = function() return true end
RollOnLoot, GetLootRollItemInfo = function() end, function() end
GetLootRollItemLink, GetLootRollTimeLeft = function() end, function() return 0 end
Go("in place of the game's roll window", 0, "takeover")
stuck = true
Go("a roll that never plays out", 1)
print(fails == 0 and "PASS all" or ("FAIL " .. fails))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)

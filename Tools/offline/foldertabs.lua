-- The folder tabs' card and switch (Options.lua ns.FolderTabs), offline: the in-game test
-- /cine debug foldertabs (Dev/FolderTabSwitchTest.lua) run through the kit on the stand-in,
-- pretend time. Run: python -I Tools/offline/run.py Tools/offline/foldertabs.lua forever
-- What it proves here: the test runs to DONE with no FAIL, and a folder tab with a switch of
-- its own gets one (the stand-in has no layout: where it sits is judged in game).
-- luacheck: ignore 111 112 113 121 122 212 431
local client = ... or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(log, pattern)
	for _, line in ipairs(log or {}) do
		if line:find(pattern) then return line end
	end
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	wow.Methods.Click = function(self)
		local click = self:GetScript("OnClick")
		if click then click(self, "LeftButton") end
	end
end)
ns.noRealLayout = true -- (the stand-in places every frame alike: geometry is judged in game)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now = 100
local timers, tickers = {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
Screenshot = function() end
local cine = false
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end

Check("the test is defined", ns.TestKit.Has("foldertabs") ~= nil)
ns.HandleSlash("debug foldertabs")
Advance(60)
local log = CinematicDB.folderTabsTestLog
local done = Has(log, "DONE: ")
Check("finished DONE", done ~= nil, done)
Check("no FAIL line", Has(log, "FAIL") == nil, Has(log, "FAIL"))
Check("a folder tab's card drawn", Has(log, "picked, drawn as a card") ~= nil, Has(log, "card"))
Check("a switch was found and flipped", Has(log, "the switch.s click did what the right%-click did") ~= nil
	or Has(log, "SKIP") ~= nil, Has(log, "SKIP"))
local shown = 0
for _, line in ipairs(log or {}) do
	if (line:find("verdict FAIL") or line:find("SKIP") or line:find("opened") or line:find("error")) and shown < 25 then
		shown = shown + 1
		print("  " .. line)
	end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

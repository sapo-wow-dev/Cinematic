-- The CQL window's game test, rehearsed (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cqlwindowtest.lua < /dev/null
-- Runs /cine debug mousewords' hands-off steps for UI/RuleEditor.lua (editor, cqlchips,
-- camerabuttons) through the kit with pretend timers: each must end with no FAIL and no Lua error
-- before the run is queued. The stand-in has no layout: what's cut or covered is the game's to say.
-- luacheck: ignore 111 112 113 121 122 212 431
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local now, timers, tickers = 100, {}, {}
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
			if not t.cancelled and now >= t.next then t.next = now + t.every t.fn() end
		end
	end
end
local fails = 0
ns.noRealLayout = true
-- (As the game, which the stand-in isn't: a menu's generator runs as it opens; a SetText that
-- changes a box runs its OnTextChanged; Hide runs OnHide; a box keeps a cursor.)
ns.ContextMenu = function(owner, build)
	local any
	any = setmetatable({}, { __index = function() return function() return any end end })
	build(owner, any)
end
local OpenEditor, dressed = ns.OpenRuleEditor, false
ns.OpenRuleEditor = function(target)
	OpenEditor(target)
	if dressed then return end
	dressed = true
	local editor = _G.CinematicRuleEditor
	local SetText = editor.find.SetText
	editor.find.SetText = function(self, text)
		local was = self:GetText()
		SetText(self, text)
		if was ~= text then self:GetScript("OnTextChanged")(self, false) end
	end
	local Hide = editor.Hide
	editor.Hide = function(self)
		local was = self:IsShown()
		Hide(self)
		if was then self:GetScript("OnHide")(self) end
	end
	editor.box.GetCursorPosition = function(self) return #self:GetText() end
end
for _, step in ipairs({ "editor", "cqlchips", "camerabuttons" }) do
	ns.TestKitRun("mousewords " .. step)
	Advance(150)
	local done, passes = false, 0
	for _, line in ipairs(CinematicDB.mouseWordsTestLog or {}) do
		if line:find("DONE: ", 1, true) then done = true end
		if line:find("PASS", 1, true) then passes = passes + 1 end
		if line:find("FAIL ", 1, true) or line:find("Lua error", 1, true) or line:find("SKIP ", 1, true) then
			fails = fails + 1
			print("FAIL " .. step .. ": " .. line)
		end
	end
	if not done or passes == 0 then fails = fails + 1 end
	print((done and passes > 0 and "PASS " or "FAIL ") .. step .. ": ends, " .. passes .. " checks passed")
end
print(fails == 0 and "ALL PASS" or fails .. " FAILED")
if fails > 0 then os.exit(1) end

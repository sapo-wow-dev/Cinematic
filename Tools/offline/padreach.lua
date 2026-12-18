-- The gamepad-cursor reach test (Dev/PadReachTest.lua, /cine debug padreach) run through
-- the kit on the stand-in, pretend time. Run:
--   python -I Tools/offline/run.py Tools/offline/padreach.lua forever < /dev/null
-- What it proves here: the test runs to DONE with no Lua error; the static step reads every
-- page against a stand-in of the game's focus rule (a Slider is found, a Button is not
-- flagged); the browse step reads a page that is "on screen" against a stand-in
-- SmartNavigation (its found list, a dead end and a stand-alone button found in a map made
-- by hand), and "Done" ends it. What it can't: the game's real rule, real positions, a real
-- cursor (the stand-in has no layout): that's the in-game run.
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

if client == "retail" then
	print("Forever only: the gamepad UI is WoW Forever's (retail has none of its own)")
	return
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow, nsIn)
	nsIn.padMenuForce = true
	-- (Mouse on for what has a click script or is a button: the stand-in's frames take none.)
	wow.Methods.IsMouseEnabled = function(self)
		return self._kind == "Button" or self._kind == "Slider" or self._kind == "CheckButton" or self.mouseOn == true
	end
	wow.Methods.IsObjectType = function(self, kind)
		if kind == "Button" then return self._kind == "Button" or self._kind == "CheckButton" end
		return self._kind == kind
	end
	wow.Methods.HasScript = function() return true end
	-- (A slider that keeps its range, step and value: the - and + probe reads them. Our sliders carry a - and + only
	-- with the gamepad UI on: ns.padMenuForce is set below, before the pages are made.)
	local M = wow.Methods
	M.SetMinMaxValues = function(self, low, high) self._low, self._high = low, high end
	M.GetMinMaxValues = function(self) return self._low or 0, self._high or 1 end
	M.SetValueStep = function(self, step) self._step = step end
	M.GetValueStep = function(self) return self._step or 0 end
	M.SetValue = function(self, value)
		local low, high = self:GetMinMaxValues()
		self._value = math.max(low, math.min(high, value))
		local fn = self:GetScript("OnValueChanged")
		if fn then fn(self, self._value) end
	end
	M.SetEnabled = function(self, on) self._enabled = on and true or false end
	M.IsEnabled = function(self) return self._enabled ~= false end
	wow.Methods.Click = function(self)
		local click = self:GetScript("OnClick")
		if click then click(self, "LeftButton") end
	end
end)
ns.noRealLayout = true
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

-- The gamepad UI on, the game's focus rule (Utility.lua) as read, and a SmartNavigation with a list by hand.
_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
InCombatLockdown = function() return false end
local function Ignored() return false end
function SmartNavigation_IsFrameIgnored(frame) return Ignored(frame) end
function SmartNavigation_CanFocusFrame(frame)
	local isButton = frame:IsObjectType("Button") or frame:IsObjectType("EditBox")
	if not isButton then
		isButton = frame:GetScript("OnMouseUp") ~= nil or frame:GetScript("OnMouseDown") ~= nil
	end
	return isButton and true or false
end

-- One slider and one button of ours, on a page canvas that is "on screen", plus a stand-alone button.
local pages = ns.SettingsPages()
Check("the pages are there", #pages > 0, #pages)
local canvas = pages[1].canvas
canvas:Show()
local slider = CreateFrame("Slider", nil, canvas)
slider:SetScript("OnValueChanged", function() end)
slider:Show()
local button = CreateFrame("Button", nil, canvas)
button:SetScript("OnClick", function() end)
button:Show()
local lone = CreateFrame("Button", nil, canvas)
lone:SetScript("OnClick", function() end)
lone:Show()
for _, f in ipairs({ slider, button, lone }) do
	f.GetCenter = function() return 10, 10 end
end
button.GetCenter = function() return 0, 0 end
lone.GetCenter = function() return 500, 500 end

local panel = CreateFrame("Frame", "SettingsPanel", UIParent)
panel:Show()
local info = { frame = panel, buttonGroups = { mainGroup = { buttons = { button, lone }, scrollFrames = {} }, subGroups = {} } }
SmartNavigation = {
	activePanels = { info },
	GetActiveGroup = function(_, i) return i.buttonGroups.mainGroup end,
	IsButtonValid = function(_, b)
		local x, y = b:GetCenter()
		return true, x, y
	end,
	FindTopLeftButton = function() return button end,
	RefreshButtonGroups = function() end,
}
Check("the stand-ins are up", ns.GamepadUIOn() == true)

-- (The tab show calls, stand-ins that ask the cursor to look again as the page's tab pick does: the tabs step's wiring.)
ns.ShowKeybindsTab = function() ns.PadRescan() end
ns.ShowProfilesTab = function() ns.PadRescan() end
Check("the test is defined", ns.TestKit.Has("padreach") ~= nil)
ns.HandleSlash("debug padreach")
Advance(150) -- (the static step, 8 slider pages, 5 stale pages, 4 tabs: each waits a second or two)
local log = CinematicDB.padReachTestLog
Check("the static step read the pages", Has(log, "PADREACH static total: %d+ pages") ~= nil, Has(log, "PADREACH static total"))
Check("the static step found the slider", Has(log, "CAN'T FOCUS Slider") ~= nil, Has(log, "CAN'T FOCUS"))
Check("the static step did not flag the button", Has(log, "CAN'T FOCUS Button") == nil, Has(log, "CAN'T FOCUS Button"))
Check("the stale step read the page on screen", Has(log, "PADREACH page .-: main group 2 buttons") ~= nil, Has(log, "PADREACH page"))
Check("the stale step ended with its total and the one refresh call", Has(log, "PADREACH stale total") ~= nil
	and Has(log, "RefreshButtonGroups called once") ~= nil, Has(log, "PADREACH stale"))
Check("the tabs step: a second visit of each tab asked the game's rescan", Has(log, "PADREACH tabs Keybinds %(second visit%).-1 call%(s%)") ~= nil
	and Has(log, "PADREACH tabs Profiles %(second visit%).-1 call%(s%)") ~= nil, Has(log, "PADREACH tabs"))
Check("the rescan step: five shows made one call to the game's rescan", Has(log, "PADREACH rescan .-: 5 shows, 1 call%(s%) made") ~= nil, Has(log, "PADREACH rescan"))
Check("a page that is not the one asked for is not counted", Has(log, "not the page on screen") ~= nil or Has(log, "PADREACH sliders total: [1-9]") ~= nil,
	Has(log, "PADREACH sliders"))
-- (A slider with its - and + is no finding any more, run q5939: it is counted as reached another way.)
Check("the slider with its - and + is not a finding", Has(log, "NOT LISTED Slider") == nil and Has(log, "reached another way") ~= nil,
	Has(log, "NOT LISTED"))
Check("the hands-off slider step ran and gave its total", Has(log, "PADREACH sliders total") ~= nil, Has(log, "PADREACH sliders"))
Check("a list out of date is read again", Has(log, "reading it again in 2 s") ~= nil, Has(log, "out of date"))
Check("the lone button is a dead end", Has(log, "DEAD END Button") ~= nil, Has(log, "DEAD END"))
Check("no Lua error in the log", Has(log, "errors %+[1-9]") == nil and Has(log, "rule errored") == nil
	and Has(log, "ERROR") == nil, Has(log, "errors %+[1-9]") or Has(log, "rule errored") or Has(log, "ERROR"))
local shown = 0
for _, line in ipairs(log or {}) do
	if (line:find("PADREACH") or line:find("verdict") or line:find("rror")) and shown < 30 then
		shown = shown + 1
		print("  " .. line)
	end
end
Check("the run is over (nothing waits for the user)", not ns.TestKit.Running(), "still running")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

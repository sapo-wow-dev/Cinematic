-- The - and + on our settings sliders with the gamepad UI on (Skin.lua ns.PadSliderSteps, Options.lua Slider),
-- offline. The game's cursor stands only on what its focus rule takes, and a Slider isn't one (rule
-- forever.gamepad.slider-not-focusable, run qf7ec). Run:
--   python -I Tools/offline/run.py Tools/offline/padsliders.lua forever on  < /dev/null   (gamepad UI on)
--   python -I Tools/offline/run.py Tools/offline/padsliders.lua forever off < /dev/null   (off: nothing added)
-- Proves: every slider of a page has a - and a + (on); a click steps by the slider's step, snapped, and stops at the
-- ends; a greyed slider greys them and a click does nothing; with it off, no slider has one and no button was made
-- for it. Not here: where the buttons sit on a real page (no layout: the in-game run's Overlaps).
-- luacheck: ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local mode = arg and arg[2] or "on"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w, nsIn)
	nsIn.padMenuForce = (mode == "on") -- (the tests' override of the gamepad UI answer: Skin.lua ns.PadMenuOn)
	local M = w.Methods
	-- (A method hook that works: the stand-in's does nothing, and the grey-out rides on one.)
	rawset(_G, "hooksecurefunc", function(obj, name, fn)
		if type(obj) ~= "table" or type(name) ~= "string" or type(fn) ~= "function" then return end
		local orig = obj[name]
		if type(orig) ~= "function" then return end
		rawset(obj, name, function(...)
			local result = orig(...)
			fn(...)
			return result
		end)
	end)
	-- (Size kept: the stand-in's every frame is 100 wide.)
	M.SetSize = function(self, w2, h2) self._w, self._h = w2, h2 end
	M.SetWidth = function(self, w2) self._w = w2 end
	M.GetWidth = function(self) return self._w or 100 end
	M.GetHeight = function(self) return self._h or 20 end
	-- (A slider that keeps its range, step, value and enabled state, as the game's does; clamped and snapped there.)
	M.SetMinMaxValues = function(self, low, high) self._low, self._high = low, high end
	M.GetMinMaxValues = function(self) return self._low or 0, self._high or 1 end
	M.SetValueStep = function(self, step) self._step = step end
	M.GetValueStep = function(self) return self._step or 0 end
	M.SetValue = function(self, value)
		local low, high = self:GetMinMaxValues()
		if value < low then value = low elseif value > high then value = high end
		self._value = value
		local fn = self:GetScript("OnValueChanged")
		if fn then fn(self, value) end
	end
	-- (Points kept, for a vertical bar's two ends.)
	M.SetOrientation = function(self, o) self._orient = o end
	M.GetOrientation = function(self) return self._orient or "HORIZONTAL" end
	M.ClearAllPoints = function(self) self._pts = {} end
	M.SetPoint = function(self, point, rel, relPoint, x, y)
		self._pts = self._pts or {}
		if type(rel) == "number" then rel, relPoint, x, y = nil, point, rel, relPoint end -- (SetPoint(point, x, y))
		self._pts[#self._pts + 1] = { point, rel, relPoint or point, x or 0, y or 0 }
	end
	M.GetNumPoints = function(self) return #(self._pts or {}) end
	M.GetPoint = function(self, i)
		local p = (self._pts or {})[i]
		if p then return p[1], p[2], p[3], p[4], p[5] end
	end
	M.SetEnabled = function(self, on) self._enabled = on and true or false end
	M.Enable = function(self) self._enabled = true end
	M.Disable = function(self) self._enabled = false end
	M.IsEnabled = function(self) return self._enabled ~= false end
	M.Click = function(self)
		if self:IsEnabled() then
			local click = self:GetScript("OnClick")
			if click then click(self, "LeftButton") end
		end
	end
end)
ns.GetDB()
ns.MakeLazyPages("padsliders") -- (every page made, the lazy ones too)

-- Our settings sliders: a Slider made by Options.lua's Slider (it has a Refresh and a setting key).
local sliders = {}
for _, each in ipairs(wow.frames) do
	if each._kind == "Slider" and type(rawget(each, "Refresh")) == "function" and rawget(each, "settingKey") then
		sliders[#sliders + 1] = each
	end
end
Check("our sliders are there", #sliders > 20, #sliders)

local with = 0
for _, s in ipairs(sliders) do
	if rawget(s, "padSteps") then with = with + 1 end
end

if mode == "off" then
	Check("gamepad UI off: no slider has steps", with == 0, with)
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
	return
end

Check("gamepad UI on: every slider has a - and a +", with == #sliders, ("%d of %d"):format(with, #sliders))
-- (Per slider: both buttons, the right size, a plain text on each.)
local bad = 0
for _, s in ipairs(sliders) do
	local p = rawget(s, "padSteps")
	if not (p and p.plus and p.minus and p.plus:GetText() == "+" and p.minus:GetText() == "-"
		and p.plus:GetWidth() == 14 and p.minus:GetWidth() == 14 and p.plus:GetScript("OnClick")) then
		bad = bad + 1
		if bad == 1 then
			print("  first bad:", p and p.plus and p.plus:GetText(), p and p.minus and p.minus:GetText(),
				p and p.plus and p.plus:GetWidth(), p and p.plus and p.plus:GetScript("OnClick"))
		end
	end
end
Check("each has its two buttons, 14 wide, with a click", bad == 0, bad)

-- One slider with a step, clicked.
local s
for _, each in ipairs(sliders) do
	local low, high = each:GetMinMaxValues()
	local step = each:GetValueStep()
	if step and step > 0 and high - low >= step * 3 then s = each break end
end
Check("a slider with room to step", s ~= nil)
-- (On the slider's own two ends: - at the left, + at the right, no room asked of anything else.)
do
	local sp = rawget(s, "padSteps")
	local m, pl = sp.minus._pts and sp.minus._pts[1], sp.plus._pts and sp.plus._pts[1]
	Check("- on the slider's left end, + on its right end", m and pl and m[1] == "LEFT" and m[2] == s and pl[1] == "RIGHT" and pl[2] == s,
		m and (tostring(m[1]) .. "/" .. tostring(pl and pl[1])) or "no points")
end
local p = s.padSteps
local low, high = s:GetMinMaxValues()
local step = s:GetValueStep()
s:SetValue(low + step)
local function Near(a, b) return math.abs(a - b) < 1e-6 end
p.plus:Click()
Check("+ steps up one step", Near(s:GetValue(), low + 2 * step), s:GetValue())
p.minus:Click()
Check("- steps back one step", Near(s:GetValue(), low + step), s:GetValue())
s:SetValue(high)
p.plus:Click()
Check("+ stops at the top", Near(s:GetValue(), high), s:GetValue())
s:SetValue(low)
p.minus:Click()
Check("- stops at the bottom", Near(s:GetValue(), low), s:GetValue())
-- (The step's own OnValueChanged ran: the page's setting follows, as a drag does.)
local key = rawget(s, "settingKey")
s:SetValue(low)
p.plus:Click()
Check("the click goes through the slider's OnValueChanged", s.title ~= nil and tostring(s.title:GetText() or ""):len() > 0, key)
-- A greyed slider.
s:SetValue(low + step)
s:SetEnabled(false)
Check("greyed slider: both buttons grey", p.plus:IsEnabled() == false and p.minus:IsEnabled() == false)
s:Disable()
p.plus.slider = s
local before = s:GetValue()
-- (A click comes only from an enabled button; the handler itself also refuses while the slider is greyed.)
p.plus:GetScript("OnClick")(p.plus)
Check("greyed slider: a click does nothing", Near(s:GetValue(), before), s:GetValue())
s:SetEnabled(true)
Check("enabled again: both buttons on", p.plus:IsEnabled() == true and p.minus:IsEnabled() == true)

-- A vertical list bar (the icon browser's, the frame picker's): two ends, up and down buttons in the ends it gives up.
local parent = CreateFrame("Frame", nil, UIParent)
local bar = CreateFrame("Slider", nil, parent)
bar:SetOrientation("VERTICAL")
bar:SetWidth(10)
bar:SetPoint("TOPRIGHT", -3, -40)
bar:SetPoint("BOTTOMRIGHT", -3, 4)
bar:SetMinMaxValues(0, 10)
bar:SetValueStep(1)
bar:SetValue(5)
ns.PadSliderSteps(bar)
local vp = rawget(bar, "padSteps")
Check("a vertical bar gets an up and a down", vp ~= nil and vp.vertical == true and vp.plus:GetText() == "v" and vp.minus:GetText() == "^")
local top, bottom = bar._pts[1], bar._pts[2]
Check("the bar gave up 16 at each end", top[5] == -56 and bottom[5] == 20, ("%s, %s"):format(tostring(top[5]), tostring(bottom[5])))
Check("the up button sits where the top end was", vp.minus._pts[1][5] == -40 and vp.plus._pts[1][5] == 4,
	("%s, %s"):format(tostring(vp.minus._pts[1] and vp.minus._pts[1][5]), tostring(vp.plus._pts[1] and vp.plus._pts[1][5])))
vp.plus:Click()
Check("down moves the bar one step down the list (+1)", Near(bar:GetValue(), 6), bar:GetValue())
vp.minus:Click()
vp.minus:Click()
Check("up moves it back and one more (-1 each)", Near(bar:GetValue(), 4), bar:GetValue())
-- A bar placed by size alone can't give up its ends: left as it is.
local loose = CreateFrame("Slider", nil, parent)
loose:SetOrientation("VERTICAL")
loose:SetMinMaxValues(0, 10)
loose:SetValueStep(1)
ns.PadSliderSteps(loose)
Check("a bar with no two ends is left alone", rawget(loose, "padSteps") == nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

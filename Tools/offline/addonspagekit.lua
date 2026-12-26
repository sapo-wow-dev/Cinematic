-- /cine debug addonspage (Dev/SupportLabTest.lua) run whole through the kit on the stand-in game:
--   python -I Tools/offline/run.py Tools/offline/addonspagekit.lua < /dev/null
-- Its verdicts pass on the page as it is, and the scroll ones fail when a back button forgets the place
-- (CINE_BREAK=scroll) or the reason isn't read (CINE_BREAK=reason): it can fail.
-- luacheck: ignore 111 112 113 121 122
local broken = os.getenv("CINE_BREAK")
local names = { "TipTac", "TipTacOptions", "Sue", "Zed" }
for i = 1, 12 do names[#names + 1] = "Sue_" .. i end
for i = 1, 20 do names[#names + 1] = "Plain" .. i end
local loaded = { TipTac = true, CinematicDev = true }
local demand = { TipTacOptions = true, Zed = true }
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_AddOns.GetNumAddOns = function() return #names end
C_AddOns.GetAddOnInfo = function(i)
	local name = type(i) == "number" and names[i] or i
	local reason = not loaded[name] and (name == "TipTacOptions" and broken ~= "reason" and "DEMAND_LOADED" or "DISABLED") or nil
	return name, name, "", reason == nil, reason, "INSECURE"
end
C_AddOns.GetAddOnDependencies = function(name)
	if name:find("^Sue_") then return "Sue" end
	if name == "TipTacOptions" then return "TipTac" end
end
C_AddOns.IsAddOnLoadOnDemand = function(name) return demand[name] or false end
C_AddOns.GetAddOnEnableState = function(name) return (loaded[name] or name == "TipTacOptions") and 2 or 0 end
ns.AddOnLoaded = function(name) return loaded[name] or false end
ns.AddonUp = ns.AddOnLoaded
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
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
Screenshot = function() end
ns.IsCineModeOn = function() return false end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
-- the page, on a scroll frame that holds its offset
local AP = ns.AddonsPage
ns.MakeLazyPages("addonspagekit")
local function Open()
	local canvas = ns.PageCanvas("Advanced Frames")
	canvas:Show()
	local onShow = canvas:GetScript("OnShow")
	if onShow then onShow(canvas) end
	ns.ShowHubPage("Advanced Frames")
end
Open()
ns.OpenOptions = Open
local scroll, at = AP.Panel():GetParent(), 0
while scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
rawset(scroll, "GetVerticalScroll", function() return at end)
rawset(scroll, "GetVerticalScrollRange", function() return 500 end)
rawset(scroll, "SetVerticalScroll", function(_, y) at = math.max(0, math.min(500, y)) end)
-- (the stand-in's Click does nothing: run the button's own script)
local buttons = { AP.homeView.whereBtns.loaded, AP.detailView.back }
for _, row in ipairs(AP.homeView.rows) do buttons[#buttons + 1] = row end
local function Real(b) rawset(b, "Click", function(self) self:GetScript("OnClick")(self, "LeftButton") end) end
for _, b in ipairs(buttons) do Real(b) end
setmetatable(AP.detailView.cards, { __newindex = function(t, k, card) Real(card) rawset(t, k, card) end })
if broken == "scroll" then
	local home = AP.Home
	AP.Home = function() AP.state.scrolls = {} home() end
end
ns.HandleSlash("debug addonspage full")
Advance(40)
local fails, passes, done = 0, 0, nil
for _, line in ipairs(CinematicDB.addonsPageTestLog or {}) do
	if line:find("verdict") or line:find("DONE") or line:find("settled") or line:find("error") or line:find("FAIL") then print("  " .. line) end
	if line:find("verdict FAIL", 1, true) then fails = fails + 1 elseif line:find("verdict PASS", 1, true) then passes = passes + 1 end
	if line:find("DONE: ", 1, true) then done = line end
end
local good
if broken then good = done ~= nil and fails > 0 else good = done ~= nil and fails == 0 and passes >= 13 end
print((good and "PASS " or "FAIL ") .. "addonspage through the kit" .. (broken and " fails when broken: " .. broken or "")
	.. (" (%d pass, %d fail)"):format(passes, fails))
os.exit(good and 0 or 1)

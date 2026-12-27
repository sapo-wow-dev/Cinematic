-- Page snapshot check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/pagestate.lua < /dev/null
-- /cine debug pagestate (Dev/PageStateDebug.lua, a kit test, dev copy) on the
-- stand-in, through the kit (ns.TestKitRun, as Slash.lua's debug fallback
-- does): with no preview on screen it asks you to open the page and waits;
-- with a Style page's preview shown it goes on by itself and
-- logs the preview, its spot, the page's view and what hangs from it (the
-- tab row's base), with no errors, and a frame the game couldn't place is
-- called out. Says PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
Screenshot = function() end
ns.Print = function() end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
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
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(text)
	for _, line in ipairs(CinematicDB.pageStateLog or {}) do
		if line:find(text, 1, true) then return line end
	end
end

Check("a kit test, the old command gone", ns.TestKit.Has("pagestate") ~= nil and ns.PageStateDebug == nil)

-- (A page with a preview that pops out, made now as opening it would: Combat Text's has a stage since 2026-12-25.)
for _, entry in ipairs(ns.lazySettingsPages or {}) do
	if entry.name == "Vitals Style" and not entry.made then pcall(entry.Make, "pagestate test") end
end
-- 1. No preview on screen: it asks, and waits.
for _, preview in ipairs(ns.STYLE_PREVIEWS or {}) do
	preview:Hide()
	if preview.stackSpot then preview.stackSpot:Hide() end
end
ns.TestKitRun("pagestate")
Advance(3)
Check("no preview: asks for the page", Has("asked: Open the Style page") ~= nil)
Check("no preview: still waiting", Has("DONE: ") == nil)

-- 2. A Style page's preview on screen (its page's: the tab row hangs from it).
local target
for _, preview in ipairs(ns.STYLE_PREVIEWS or {}) do
	if preview.stackSpot and preview.stackSpot:GetParent() then
		local ok, text = pcall(function() return preview.popTitle end)
		if ok and text == nil and not target then target = preview end
	end
end
target = target or (ns.STYLE_PREVIEWS or {})[1]
Check("a preview to look at", target ~= nil)
if target then
	-- (The stand-in has no anchors: one frame hung from it, as the tab row's base.)
	local base = CreateFrame("Frame", nil, target.stackSpot:GetParent())
	base.GetNumPoints = function() return 1 end
	base.GetPoint = function() return "TOPLEFT", target, "BOTTOMLEFT", 0, -36 end
	base.GetRect = function() return nil end
	target:Show()
	Advance(10)
	Check("goes on once it's up: DONE", Has("DONE: 1 pass, 0 fail") ~= nil, Has("DONE: ") or Has("STOPPED: "))
	Check("header logged", Has("pagestate ") ~= nil)
	Check("preview logged", Has("preview [preview]") ~= nil)
	Check("spot logged", Has("spot [spot]") ~= nil)
	Check("sticky state logged", Has("sticky:") ~= nil)
	Check("the base hanging from it", Has("hangs from preview") ~= nil)
	Check("its chain", Has("chain: hanging1 -> preview") ~= nil)
	Check("unplaced called out", Has("place: NONE") ~= nil)
	Check("no errors", not Has("  error: ") and not Has("Lua error"))
	Check("a screenshot", Has("screenshot the page") ~= nil)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

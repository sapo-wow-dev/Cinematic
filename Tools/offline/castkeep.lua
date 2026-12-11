-- A nameplate cast bar's per-frame hook (Style/PlateCastStyle.lua onUpdate),
-- offline (Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/castkeep.lua [forever|retail] < /dev/null
-- 2026-12-03, fights: the bar's look kept between its events (not asked
-- through two lookup proxies every frame) and the seconds-left text written
-- only as its tenth changes. A cast of 2.5 s at uneven frame times, an
-- interrupt mid-way (the game's OnEvent, then its barType), a second cast, the
-- timer turned off by a settings bump: run old (ns.perfOld.castHook) and new,
-- the timer's text and shown state the same after every frame, the look asked
-- far less, the text written far less.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local writes = 0
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	issecretvalue = function() return false end
	local M = stub.Methods
	M.SetFormattedText = function(self, fmt, ...)
		if rawget(self, "_castTimer") then writes = writes + 1 end
		self._text = fmt:format(...)
	end
	M.SetStatusBarTexture = M.SetStatusBarTexture or function() end
	M.GetStatusBarTexture = M.GetStatusBarTexture or function(self)
		if not rawget(self, "_fill") then rawset(self, "_fill", stub.NewObject("Texture", nil, self)) end
		return rawget(self, "_fill")
	end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.styleGeneral, db.plateCastStyle, db.plateCastTimer = true, true, true
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates = true
db.plateCastFill = "flat" -- (a look not the game's: the bar is ours)
local switch = "plateCastStyle" -- (every page switch over it on, as a fresh install has them)
while switch do
	db[switch] = true
	switch = ns.PageSwitchOf and ns.PageSwitchOf(switch)
end
ns.BumpSettings()

local plate = CreateFrame("Frame", nil, UIParent)
plate.UnitFrame = CreateFrame("Frame", nil, plate)
local bar = CreateFrame("StatusBar", nil, plate.UnitFrame)
plate.UnitFrame.castBar = bar
bar.unit, bar.barType, bar.notInterruptible = "nameplate1", "standard", false
bar.value, bar.maxValue = 0, 2.5
ns.StylePlateCast(plate)
local update = bar._scripts.OnUpdate
local onEvent = bar._scripts.OnEvent
Check("the bar hooked (OnUpdate, OnEvent)", update ~= nil and onEvent ~= nil)

-- (The look's own asks: ns.StyleLook, behind both proxies.)
local looks = 0
local StyleLook = ns.StyleLook
ns.StyleLook = function(...) looks = looks + 1 return StyleLook(...) end

local function Timer()
	for _, region in ipairs(bar._regions) do
		if region._kind == "FontString" and region._text and region._text:match("^%d+%.%d$") then return region end
	end
end

local DTS = { 0.016, 0.017, 0.0167, 0.033, 0.008, 0.021 }
local function Run(old)
	ns.perfOld = old and { castHook = true } or nil
	writes, looks = 0, 0
	bar.barType, bar.value, bar.maxValue = "standard", 0, 2.5
	pcall(onEvent, bar, "UNIT_SPELLCAST_START", "nameplate1")
	local frames = {}
	local t = 0
	for step = 1, 260 do
		local dt = DTS[step % #DTS + 1]
		t = t + dt
		bar.value = math.min(bar.maxValue, (bar.value or 0) + dt)
		if step == 90 then
			bar.barType = "interrupted" -- (as the game's OnEvent sets it, then ours runs after)
			pcall(onEvent, bar, "UNIT_SPELLCAST_INTERRUPTED", "nameplate1")
		elseif step == 120 then
			bar.barType, bar.value, bar.maxValue = "standard", 0, 1.7
			pcall(onEvent, bar, "UNIT_SPELLCAST_START", "nameplate1")
		elseif step == 200 then
			db.plateCastTimer = false
			ns.BumpSettings()
		end
		pcall(update, bar, dt)
		local timer = Timer() or rawget(bar, "_castTimerFs")
		if timer and not rawget(bar, "_castTimerFs") then
			rawset(bar, "_castTimerFs", timer)
			rawset(timer, "_castTimer", true)
		end
		frames[step] = timer and (tostring(timer._shown) .. " " .. tostring(timer._text)) or "none"
	end
	db.plateCastTimer = true
	ns.BumpSettings()
	ns.perfOld = nil
	return frames, writes, looks
end
-- (A first run to find the timer's font string and mark it: writes counted from the second.)
Run(true)
local oldFrames, oldWrites, oldLooks = Run(true)
local newFrames, newWrites, newLooks = Run(false)
local same, first = 0, nil
for step = 1, #oldFrames do
	if oldFrames[step] == newFrames[step] then same = same + 1 elseif not first then first = step end
end
Check("a timer shown", rawget(bar, "_castTimerFs") ~= nil)
Check("the timer's text and shown state the same every frame, old and new", same == #oldFrames,
	("%d of %d, first apart %s: old %s, new %s"):format(same, #oldFrames, tostring(first),
		tostring(first and oldFrames[first]), tostring(first and newFrames[first])))
Check("the text written only as its tenth changes", newWrites < oldWrites * 0.5, ("%d, old %d"):format(newWrites, oldWrites))
Check("the look asked far less", newLooks < oldLooks * 0.3, ("%d, old %d"):format(newLooks, oldLooks))
Check("the timer off after a settings bump (new)", newFrames[#newFrames]:find("^false") ~= nil or newFrames[#newFrames]
	== oldFrames[#oldFrames], newFrames[#newFrames])
ns.StyleLook = StyleLook
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

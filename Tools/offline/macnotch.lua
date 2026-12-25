-- Cards and each MacBook's real camera notch (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/macnotch.lua [forever|retail] < /dev/null
-- For each Mac in Dev/FakeNotch.lua (pro16: the game's own answers from a
-- player's log), at three UI scales, on the style lab's real-layout stand-in:
--   the game's raw answers -> ns.NotchRect -> a top middle card's words: under
--     the notch with Keep cards clear of the camera notch off, beside it and
--     on the screen with it on;
--   the dev copy's Fake camera notch (ns.FakeNotch) on a screen without one:
--     the same place and size as the real reading, its box drawn there, the
--     same card just as clear; fitted again when the UI's scale changes; the
--     other Mac's swaps it; again takes it away.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
local now, timers = 1000, {}

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.SetUISize(1856, 1200)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	GetTime = function() return now end
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
end)
-- luacheck: pop
local db = ns.db
ns.RunMigrations()
db.enabled, db.visions, db.cards = true, true, true
db.styleGeneral, db.visualEffects, db.letterboxPage, db.letterbox = true, true, true, true
db.cardPlace_combatIn, db.cardAnim_combatIn, db.cardAlign_combatIn, db.cardStyle_combatIn = "top", "fade", "center", "title"
ns.lastCinematic = true
local BAR = 36
ns.LetterboxHeight = function() return BAR, BAR end
ns.LetterboxUp = function() return true end
ns.letterbox = { IsShown = function() return true end, top = { GetHeight = function() return BAR end } }

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.5 end

local function Run(seconds)
	for _ = 1, seconds * 10 do
		now = now + 0.1
		for _, slot in pairs(ns.Cards.Spots()) do
			local up = slot.frame and slot.frame:GetScript("OnUpdate")
			if up then up(slot.frame, 0.1) end
		end
	end
end
-- A top middle card, played now: where its words are drawn.
local function Words()
	ns.Cards.Cut("combatIn")
	Run(6)
	ns.Cards.Fire("combatIn", { name = "Entering Combat", sub = "" }, true)
	Run(0.8)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == "combatIn" then
			local text = slot.frame.cue.text
			local left, _, width = F.Rect(text)
			local words = text:GetStringWidth() * (slot.frame.cue.textBoost or 1)
			local justify = text:GetJustifyH()
			if justify == "RIGHT" then left = left + width - words
			elseif justify ~= "LEFT" then left = left + (width - words) / 2 end
			return left, left + words
		end
	end
end
local function Said(l, r) return l and ("%.0f-%.0f"):format(l, r) or "not up" end

local wasUI, wasCVar, wasSize = _G.C_UI, _G.GetCVar, _G.GetPhysicalScreenSize
local function OnMac(mac)
	ns.notchKept = nil
	if not mac then
		_G.C_UI, _G.GetCVar, _G.GetPhysicalScreenSize = wasUI, wasCVar, wasSize
		return
	end
	_G.C_UI = {
		DoesAnyDisplayHaveNotch = function() return true end,
		ShouldUIParentAvoidNotch = function() return false end,
		GetTopLeftNotchSafeRegion = function() return 0, mac.left, 0, mac.bottom end,
		GetTopRightNotchSafeRegion = function() return mac.right, mac.width, 0, mac.bottom end,
	}
	_G.GetCVar = function(name) if name == "NotchedDisplayMode" then return "0" end return wasCVar(name) end
	_G.GetPhysicalScreenSize = function() return mac.width, mac.height end
end

for _, key in ipairs({ "pro14", "pro16" }) do
	local mac = ns.MAC_NOTCHES[key]
	for _, scale in ipairs({ 0.64, 0.8, 1 }) do
		local high = 768 / scale
		local wide = high * mac.width / mac.height
		local at = ("%s, UI scale %.2f: "):format(key, scale)
		F.SetUISize(wide, high)
		OnMac(mac)
		local left, right, bottom = ns.NotchRect()
		Check(at .. "the notch read", Near(left, mac.left / mac.width * wide) and Near(right, mac.right / mac.width * wide)
			and Near(bottom, mac.bottom / mac.height * high), left and ("%.0f-%.0f, %.0f high"):format(left, right, bottom))
		local function Clear(l, r) return l and (r <= left or l >= right) and l >= 0 and r <= wide or false end
		db.cardNotchClear = false
		local l, r = Words()
		Check(at .. "switch off, the card under it", l and not Clear(l, r), Said(l, r))
		db.cardNotchClear = true
		l, r = Words()
		Check(at .. "switch on, the card beside it", Clear(l, r), Said(l, r))

		-- The dev copy's stand-in, on a screen without one.
		OnMac(nil)
		Check(at .. "no notch on this screen", ns.NotchRect() == nil and not ns.NotchPresent())
		ns.FakeNotch(key)
		local fl, fr, fb = ns.NotchRect()
		Check(at .. "the fake one the same", ns.NotchPresent() and Near(fl, left) and Near(fr, right) and Near(fb, bottom),
			fl and ("%.0f-%.0f, %.0f high"):format(fl, fr, fb))
		local x, y, w, h = F.Rect(_G.CinematicFakeNotch)
		Check(at .. "its box drawn there", _G.CinematicFakeNotch:IsShown() and Near(x, left) and Near(y + h, high) -- (y: from the screen's bottom)
			and Near(w, right - left) and Near(h, bottom), x and ("%.0f, %.0f, %.0f x %.0f"):format(x, y, w, h))
		l, r = Words()
		Check(at .. "the card beside the fake one", Clear(l, r), Said(l, r))
		ns.FakeNotch(key)
		Check(at .. "again: gone", ns.notchFake == nil and not ns.NotchPresent() and not _G.CinematicFakeNotch:IsShown())
	end
end

-- The UI's scale changed with it up: fitted again. The other Mac's: swapped.
do
	F.SetUISize(1856, 1200)
	ns.FakeNotch("pro16")
	local before = ns.notchFake.right - ns.notchFake.left
	F.SetUISize(928, 600)
	timers = {}
	local box = _G.CinematicFakeNotch
	box:GetScript("OnEvent")(box, "UI_SCALE_CHANGED")
	for _, fn in ipairs(timers) do fn() end
	Check("UI scale changed: fitted again", Near(ns.notchFake.right - ns.notchFake.left, before / 2),
		("%.0f -> %.0f"):format(before, ns.notchFake.right - ns.notchFake.left))
	Check("the other Mac's: swapped", ns.FakeNotch("pro14") == "pro14" and box:IsShown()
		and Near(ns.notchFake.left, 1327 / 3024 * 928), ns.notchFake.left)
	Check("taken away", ns.FakeNotch("pro14") == nil and ns.notchFake == nil and not box:IsShown())
end
if fails > 0 then os.exit(1) end

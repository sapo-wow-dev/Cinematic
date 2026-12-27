-- "Health under" and "Mana under" at 100% (B247): the page's real sliders. 100% saves "not full", so the frame hides once
-- you're full; a 1 saved from before stays, keeps the frame up and reads Always.
--   python -I Tools/offline/run.py Tools/offline/limitfull.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local health, mana = 100, 100
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return 5000 end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitClass = function() return "Mage", "MAGE" end
	UnitHealth = function() return health end
	UnitHealthMax = function() return 100 end
	UnitPower = function() return mana end
	UnitPowerMax = function(_, kind) return (kind or 0) == 0 and 100 or 0 end
	UnitPowerType = function() return 0, "MANA" end
end)
local db, L, S = ns.db, ns.L, ns.ShowRow
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.personalResources, db.prOwn = true, nil
assert(ns.PersonalResourcesOn(db, "player"), "the feature is off: nothing asked")
local fails, checks = 0, 0
local function Check(ok, text)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. text) end
end
ns.MakeLazyPages("limitfull")
local P = assert(ns.showPages and ns.showPages["HUD:units"], "the Unit Frames page is there")
P.Open(P.lineOf.player, true) -- (a line's sliders are made as it opens)
local sliders = {}
for _, frame in ipairs(wow.frames) do
	local key = frame._kind == "Slider" and rawget(frame, "settingKey")
	if key then sliders[key] = frame end
end
local function Up() return ns.KeepYourFrameUp("portraitWhenNotFull", { name = "PlayerFrame" }, false, false) and true or false end
local function Drag(slider, value) slider:GetScript("OnValueChanged")(slider, value) end
local function Reads(slider)
	slider:Refresh()
	return (slider.title:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end
local function Start()
	health, mana, db.prOwn = 100, 100, nil
	ns.SetKeepUp(function(k, v) db[k] = v end, "prHealthPlayer", 1, 0.99, 0.95)
	ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 1, 0.99, 0.5)
end
local function Lower(which) if which == "health" then health = 97 else mana = 97 end end

for _, case in ipairs({ { "health", "prHealthPlayerAlways", "prHealthPlayer" }, { "mana", "prPowerPlayerAlways", "prPowerPlayer" } }) do
	local which, key, base = case[1], case[2], case[3]
	local slider = sliders[key]
	Check(slider ~= nil, which .. ": its slider is on the page")
	if slider then
		Start()
		Check(not Up(), which .. ": hidden when full, as set up")
		Drag(slider, 100)
		Check(Reads(slider) == "100%", which .. " dragged to 100% reads " .. Reads(slider))
		Check(not Up(), which .. " at 100%: hidden when full")
		Lower(which)
		Check(Up(), which .. " at 100%: up at 97%")
		Drag(slider, 95)
		Check(Reads(slider) == "95%" and not Up(), which .. " at 95%: hidden at 97%, reads " .. Reads(slider))
		-- A 1 saved from before.
		Start()
		db[key] = 1
		Check(Reads(slider) == L["Always"] and db[key] == 1, which .. " saved 1 reads " .. Reads(slider))
		Check(Up(), which .. " saved 1: still up when full")
		local limit = { key = base, kind = which }
		S.LimitSwitch(limit, false)
		S.LimitSwitch(limit, true)
		Check(db[key] == 1, which .. " saved 1: its switch off and on keeps it")
		Drag(slider, 95)
		Drag(slider, 100)
		Check(Reads(slider) == "100%" and not Up(), which .. " moved off Always and back to 100%: hides when full")
		Start()
	end
end
local row = { key = "player", label = "Player frame", page = { rows = {} }, limits = { { key = "prHealthPlayer", kind = "health",
	name = function() return "Health" end } } }
db.prHealthPlayerAlways = ns.PR_NOT_FULL
Check(S.Says(row):find("Health < 100%%") ~= nil, "the line says: " .. S.Says(row))
print(("%s: %d checks, %d fail"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)

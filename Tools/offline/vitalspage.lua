-- Vitals Vision's page (redone 2026-12-24: a live picture, a few rows, the rest under More).
--   python -I Tools/offline/run.py Tools/offline/vitalspage.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, fails = ns.db, 0
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
for _, key in ipairs({ "visionsAll", "styleGeneral", "lowHealth", "lowHealthStyle" }) do db[key] = true end
ns.ManaVisionHasMana = function() return true end
local eye -- (the picture's demo eye)
local makeEye = ns.MakeDemoEye
ns.MakeDemoEye = function(parent, demo, ...)
	local made = makeEye(parent, demo, ...)
	if demo == "vitals_picture" then eye = made end
	return made
end
ns.MakeLazyPages("vitalspage test")
ns.OpenOptions("Vitals Vision")
local T = assert(ns.VitalsVisionPageTest, "the page wasn't made")
local HEALTH, MANA, BREATH = ns.VITALS_HEALTH_TAB, "tabOn:VitalsVision:mana", "tabOn:VitalsVision:breath"
local function Click(key) local c = T.Control(key) c:GetScript("OnClick")(c, "LeftButton") end

-- Every setting the old tabs had is still on the page.
for _, key in ipairs({ "lowHealthTheme", "lowHealthStrength", "lowHealthReachAll", "lowHealthPulse", "lowHealthFlash",
	"lowHealthSound", "lowHealthEdges", "lowHealthStart", "lowHealthFull", "lowHealthRamp", "lowHealthCalm", "lowHealthFollow",
	"lowHealthLiftSpeed", "lowHealthFlashHit", "lowHealthFlashAdded", MANA, "lowManaVisionStart", "lowManaVisionFull",
	"lowManaVisionCalm", "lowManaVisionLook", "lowManaVisionStrength", BREATH, "lowBreathStart", "lowBreathFull",
	"lowBreathCalm", "lowBreathLook", "lowBreathStrength", "lowBreathHideBar", "lowBreathPulse" }) do
	Check(T.Control(key) ~= nil, "on the page: " .. key)
end

-- Health's one switch stands for the two it had: on only with both, and each way round.
for _, was in ipairs({ { true, true, true }, { true, false, false }, { false, true, false }, { false, false, false } }) do
	db[HEALTH], db.lowHealthEdges = was[1], was[2]
	ns.RefreshOptions()
	Check(((T.State().health or "") ~= "") == was[3], ("Health tab %s, edges %s: reads %s"):format(tostring(was[1]), tostring(was[2]),
		was[3] and "on" or "off"))
	Click("lowHealthEdges")
	Check((db[HEALTH] and db.lowHealthEdges and true or false) == not was[3], "a click turns it over")
end
db[HEALTH], db.lowHealthEdges = true, true

-- Mana and Breath each by their own.
for _, key in ipairs({ MANA, BREATH }) do
	local was = db[key] and true or false
	Click(key)
	Check((db[key] and true or false) == not was, key .. " turns over")
	Click(key)
	Check((db[key] and true or false) == was, key .. " and back")
	db[key] = true
end

-- One row open at a time; the picture shows the open row's, still, with no loop running.
for which, mode in pairs({ theme = "health", health = "health", mana = "mana", breath = "breath" }) do
	T.Open(which)
	local s = T.State()
	Check(s.open == which and s.mode == mode, which .. " open: the picture shows " .. mode)
	Check(not s.loop and not s.playing, which .. ": a still picture, no loop")
	Check((mode == "health") == s.healthShown and (mode == "mana") == s.manaShown and (mode == "breath") == s.breathShown,
		which .. ": that one drawn alone")
end
T.Open(nil)
Check(T.State().open == nil and T.State().mode == "health", "closed: health's picture")
Check(not T.State().more, "More starts closed")
T.OpenMore(true, "calm")
Check(T.State().more, "More opens")
T.OpenMore(false)

-- The eye's tooltip follows its demo while the mouse stays on it (it kept the line it came up with:
-- "Plays a fall" all through a run, 2026-12-25), and a demo ending elsewhere brings none up.
do
	local PLAY, STOP = ns.L["Plays a fall in the picture."], ns.L["Click to stop it."]
	local line
	local addLine = GameTooltip.AddLine
	rawset(GameTooltip, "AddLine", function(tip, text, ...) line = text return addLine(tip, text, ...) end)
	local function On(script) eye:GetScript(script)(eye, "LeftButton") end
	On("OnEnter")
	Check(line == PLAY, "pointed at: it says what it plays")
	On("OnClick")
	Check(T.State().playing and line == STOP, "clicked: it plays, and says a click stops it")
	On("OnClick")
	Check(not T.State().playing and not eye.running and line == PLAY, "clicked again: stopped, and says what it plays")
	On("OnClick")
	ns.StopShowMe()
	Check(not T.State().playing and line == PLAY, "ended, the mouse still on it: says what it plays")
	On("OnLeave")
	GameTooltip:SetOwner(UIParent, "ANCHOR_RIGHT")
	line = nil
	T.Play()
	ns.StopShowMe()
	Check(line == nil, "the mouse elsewhere: a run leaves the tooltip alone")
	rawset(GameTooltip, "AddLine", addLine)
end

-- Full stays at least 5% under Starts.
for _, pair in ipairs({ { "lowHealthStart", "lowHealthFull" }, { "lowManaVisionStart", "lowManaVisionFull" },
	{ "lowBreathStart", "lowBreathFull" } }) do
	db[pair[1]], db[pair[2]] = 0.6, 0.4
	ns.RefreshOptions()
	local slider = T.Control(pair[1])
	slider:GetScript("OnValueChanged")(slider, 30, true) -- (its values are the percent shown)
	Check(math.abs(db[pair[1]] - 0.3) < 0.001 and db[pair[2]] >= 0.2499 and db[pair[2]] <= 0.2501, ("%s 30%%: Full %s under it"):format(pair[1],
		tostring(db[pair[2]])))
end

-- The page's own switch off: the picture has no edges, the page's settings do nothing.
db.lowHealth = false
ns.RefreshOptions()
local s = T.State()
Check(not s.healthShown and not s.manaShown and not s.breathShown, "the page off: nothing in the picture")
db.lowHealth = true
ns.RefreshOptions()
Check(T.State().healthShown, "and back")

-- No mana on this character: Mana's row says so.
ns.ManaVisionHasMana = function() return false end
ns.RefreshOptions()
Check(T.State().mana == "No mana on this character", "a warrior's Mana row says so: " .. tostring(T.State().mana))
print(("%s: %d failed"):format(client, fails))
if fails > 0 then os.exit(1) end

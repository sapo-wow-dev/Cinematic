-- Each page's demo eye and its tooltip (UI/DemoEye.lua's SetTip, 2026-12-25):
--   python -I Tools/offline/run.py Tools/offline/demoeyetips.lua [forever|retail] < /dev/null
-- With the mouse kept on the eye, its line turns to "Click to stop it." as its demo starts and back
-- as it ends; with the mouse elsewhere a run leaves the tooltip alone. PASS or FAIL per eye.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, fails = ns.db, 0
local function Check(ok, text)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
for _, key in ipairs({ "visionsAll", "styleGeneral", "lowHealth", "teleportVision", "deathScreen", "craftVision" }) do db[key] = true end
local eyes = {}
local makeEye = ns.MakeDemoEye
ns.MakeDemoEye = function(parent, demo, ...)
	local eye = makeEye(parent, demo, ...)
	eyes[demo] = eye
	return eye
end
ns.MakeLazyPages("demoeyetips")
for _, page in ipairs({ "Vitals Vision", "Death Vision", "Teleport Vision", "Craft Vision", "Letterbox", "Weather",
	"Screen Effects", "Audio", "Damage Vision", "Emote Vision", "Quest Vision", "Range Vision" }) do ns.OpenOptions(page) end

-- (The window a demo fades: the stand-in's lists itself as its own child, for ever.)
if SettingsPanel then rawset(SettingsPanel, "GetChildren", function() end) end
local line
local addLine = GameTooltip.AddLine
rawset(GameTooltip, "AddLine", function(tip, text, ...) line = text return addLine(tip, text, ...) end)
local STOP = ns.L["Click to stop it."]
-- (Auto Cams' eyes play real cameras, which never start in the stand-in's world: a pretend run each.)
local test, script
ns.CameraTestStart = function(key) test = key return true end
ns.CameraTestLeft = function(key) return test == key and 30 or nil end
ns.CameraTestStop = function() test = nil end
ns.PlayCameraScript = function(played) script = played return true end
ns.CameraScriptState = function() return script and { script = script } or nil end
ns.StopCameraScript = function() script = nil end
local list, craft = {}, 0
for demo, eye in pairs(eyes) do
	-- (rawget: the stand-in says yes to any field. Damage Vision's plays by itself: its page has its own tooltip.)
	if rawget(eye, "ShowTip") and demo ~= "damage_picture" then list[#list + 1] = demo end
end
table.sort(list)
for _, demo in ipairs(list) do
	local eye = eyes[demo]
	if demo:find("^craft_") then craft = craft + 1 end
	eye:GetScript("OnEnter")(eye)
	local rest = line
	if eye.blocked then
		Check(rest == eye.blocked, demo .. ": can't play here, and says why")
	else
		eye:GetScript("OnClick")(eye, "LeftButton")
		-- (One that fades the window hides the tooltip as it starts: MouseOff has the mouse off the eye.)
		local up = GameTooltip:IsOwned(eye)
		Check(ns.ShowMeRunning(demo) and rest ~= STOP and (line == STOP or not up), demo .. ": playing" .. (up and ", says a click stops it" or ", the window faded"))
		ns.StopShowMe()
		Check(not eye.running and (line == rest), demo .. ": ended, says what it plays")
	end
	GameTooltip:SetOwner(UIParent, "ANCHOR_RIGHT")
	line = nil
	ns.ShowMe(demo, nil, true)
	ns.StopShowMe()
	Check(line == nil, demo .. ": the mouse elsewhere, the tooltip left alone")
	GameTooltip:Hide()
end
for _, demo in ipairs({ "vitals_picture", "death_picture", "teleport_picture", "letterbox_picture", "weather_picture",
	"screeneffects_picture", "audio_picture", "emote_picture", "quest_picture", "roll_picture", "rangePage" }) do
	Check(eyes[demo] and rawget(eyes[demo], "ShowTip") ~= nil, demo .. ": has an eye with a tooltip")
end
Check(craft > 0, craft .. " of Craft Vision's eyes")
print(("%s: %d eyes, %d failed"):format(client, #list, fails))
if fails > 0 then os.exit(1) end

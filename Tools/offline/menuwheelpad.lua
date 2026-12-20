-- The Menu wheel's gamepad look (QoL/MenuWheel.lua), on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/menuwheelpad.lua < /dev/null
-- What each place clicks as laid out, the art drawn page by page, the secure
-- snippets (read from the file: the stand-in runs none) giving the place the
-- cursor's at, the pager turning once a notch, and off again.
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true, menuWheelPad = true })
end)

local failed = 0
local function check(ok, text)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end

rawset(_G, "C_Texture", { GetAtlasInfo = function() return { width = 100, height = 128 } end })
rawset(_G, "NORMAL_FONT_COLOR", { r = 1, g = 0.82, b = 0 })
rawset(_G, "DISABLED_FONT_COLOR", { r = 0.5, g = 0.5, b = 0.5 })
rawset(_G, "GetCursorPosition", function() return 0, 0 end)
-- (The stand-in's login settles a fresh install over what the pre-hook saved.)
ns.db.menuWheelPad = true

local NAMES = { "LFDMicroButton", "LegacyMicroButton", "StoreMicroButton", "GuildMicroButton",
	"QuickJoinToastButton", "CollectionsMicroButton", "MainMenuBarBackpackButton", "ProfessionMicroButton",
	"CharacterMicroButton", "TalentMicroButton", "QuestLogMicroButton", "MainMenuMicroButton",
	"SpellbookMicroButton", "TimeManagerClockButton", "GameTimeFrame" }
for _, name in ipairs(NAMES) do
	local button = CreateFrame("Button", nil, UIParent)
	button:Show()
	rawset(_G, name, button)
end

local function Keep(frame)
	local attrs = {}
	rawset(frame, "SetAttribute", function(_, k, v) attrs[k] = v end)
	rawset(frame, "GetAttribute", function(_, k) return attrs[k] end)
	return attrs
end
local wheel = _G.CinematicMenuWheel
local attrs, key, area = Keep(wheel), Keep(_G.CinematicMenuWheelButton), Keep(_G.CinematicMenuWheelArea)

attrs.deadzone = 64 -- (set as the file loads, before these attributes are kept)
ns.BuildMenuWheel()
check(attrs.pad == true and attrs.count == 8, "laid out as the gamepad look")
check(key["type-p2s1"] == "macro" and key["macrotext-p2s1"] == "/click MainMenuBarBackpackButton",
	"Bags: a /click")
check(area["type-p2s3"] == "click" and area["clickbutton-p2s3"] == _G.CharacterMicroButton,
	"Character: its micro button, the catcher too")
check(key["clickbutton-p2s7"] == ns.MenuWheelGameMenuButton(), "Game Menu: our opener")
check(key["type-p2s6"] == "macro" and key["macrotext-p2s6"] == "/run ChatFrame_OpenChat('')", "Chat: opens the chat box")
check(key["type-p3s5"] == "macro" and key["macrotext-p3s5"] == "/pvp", "PvP: the typed /pvp")
check(key["type-p1s6"] == nil and key["type-p1s7"] == nil, "View Buffs and Minimap Settings are left out")
check(key["macrotext-p1s5"] == "/click QuickJoinToastButton", "Social: the chat's button")
check(#ns.MenuWheelPreview() == 17, "the page's preview has all 17")

-- The snippets, as the game would run them.
local file = assert(io.open("QoL/MenuWheel.lua", "rb"))
local source = file:read("*a"):gsub("\r", "")
file:close()
local function Snippet(start, args)
	local from = assert(source:find(start, 1, true), start)
	local a = assert(source:find("[[", from, true))
	local b = assert(source:find("]])", a, true))
	local body = source:sub(a + 2, b - 1):gsub('%]%] %.%. AREA %.%. %[%[', "CinematicMenuWheelArea")
	return assert(loadstring("local " .. args .. " = ...\n" .. body))
end
local at = { 0, 0 } -- the cursor from the middle
local fake = {
	GetMousePosition = function() return (500 + at[1]) / 1000, (500 + at[2]) / 1000 end,
	GetRect = function() return 0, 0, 1000, 1000 end,
	EnableMouse = function() end,
}
local owner = {
	GetAttribute = function(_, k) return attrs[k] end,
	GetFrameRef = function() return fake end,
	GetRect = function() return 400, 400, 200, 200 end,
	IsShown = function() return true end,
	Hide = function() end,
}
local click = Snippet("wheel:WrapScript(area, \"OnClick\"", "self, owner, button")
attrs.page = 2
local right = 0
for i = 1, 8 do
	local angle = math.rad((i - 1) * 45)
	at[1], at[2] = 150 * math.cos(angle), 150 * math.sin(angle)
	if click(fake, owner, "LeftButton") == "p2s" .. i then right = right + 1 end
end
check(right == 8, "a click at each of the 8 places gives that place (" .. right .. ")")
at[1], at[2] = 0, 0
check(click(fake, owner, "LeftButton") == false, "the middle picks nothing")
at[1], at[2] = 225, 0
check(click(fake, owner, "LeftButton") == "p2s1", "out at the art's edge still picks")
at[1], at[2] = 250, 0
check(click(fake, owner, "LeftButton") == false, "off the art picks nothing")

-- (The key's: its own "held" is a global of the snippets' world.)
local keyClick = Snippet("wheel:WrapScript(keyButton, \"OnClick\"", "self, owner, button, down")
rawset(_G, "held", true)
at[1], at[2] = 0, -150
attrs.page = 3
check(keyClick(fake, owner, "LeftButton", false) == "p3s7", "letting go gives the place on the page shown")

local pager = Snippet("pager:SetAttribute(\"_onclick\"", "self, button, down")
local self = { GetFrameRef = function() return { GetAttribute = owner.GetAttribute,
	SetAttribute = function(_, k, v) attrs[k] = v end } end }
attrs.page = 2
pager(self, "next", true)
pager(self, "next", false)
check(attrs.page == 3, "a notch sent as press and release turns one page")
pager(self, "next", true)
pager(self, "next", false)
check(attrs.page == 1, "past the last page comes the first")
pager(self, "prev", false)
check(attrs.page == 3, "a notch sent as a release only still turns")

-- The art follows the page (the wheel's OnUpdate).
wheel:Show()
for page = 1, 3 do
	attrs.page = page
	local ok, err = pcall(function() wheel:GetScript("OnUpdate")(wheel, 0.3) end)
	check(ok, "page " .. page .. " draws" .. (ok and "" or ": " .. tostring(err)))
end

-- Where the icons sit, the game's way: the place's middle (150 on the axes,
-- 112 on the diagonals), less 50 times the icon's fit (57 over its art:
-- 100 x 128 here) along the place's angle.
attrs.page = 2
local pad = ns.MenuWheelPadFrame()
local put = {}
for i = 1, 8 do
	rawset(pad.places[i].icon, "SetPoint", function(_, _, _, _, x, y) put[i] = { x, y } end)
end
attrs.page = 1 -- (the art draws again when the page changes)
wheel:GetScript("OnUpdate")(wheel, 0.3)
attrs.page = 2
wheel:GetScript("OnUpdate")(wheel, 0.3)
local fit = math.min(57 / 100, 57 / 128)
local far = 0
for i = 1, 8 do
	local x, y = unpack(put[i] or { 0, 0 })
	local angle = math.rad((i - 1) * 45)
	local seg = i % 2 == 1 and 150 or 112
	local wantX = (i % 2 == 1 and 150 * math.cos(angle) or seg * (math.cos(angle) > 0 and 1 or -1))
		- 50 * fit * math.cos(angle)
	local wantY = (i % 2 == 1 and 150 * math.sin(angle) or seg * (math.sin(angle) > 0 and 1 or -1))
		- 50 * fit * math.sin(angle)
	if pad.places[i].icon:IsShown() and (math.abs(x - wantX) > 0.01 or math.abs(y - wantY) > 0.01) then
		far = far + 1
		print(("  place %d at %.2f, %.2f, want %.2f, %.2f"):format(i, x, y, wantX, wantY))
	end
end
check(far == 0, "every drawn icon sits where the game puts it (" .. far .. " off)")
wheel:Hide()

ns.db.menuWheelPad = false
ns.BuildMenuWheel()
check(attrs.pad == nil, "off again: the plain Menu wheel")
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)

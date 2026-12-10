-- Name Style's warning (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/namesoffwarning.lua <forever|retail>
-- 2026-12-10, the user: "most people might not know or realize we need this
-- to make a lot happen", then "Yes, build it". A click turning off Name Style,
-- the Names icon's switch or Enable Style while names are styled asks first
-- (CINEMATIC_NAMES_OFF): Keep leaves it on, Turn off turns it off. Every click
-- path: the box (FlipSettingKey, an icon's right-click), a hub card's Off
-- (FlipPageSwitch). No ask when names aren't styled anyway, or turning on.
-- The Name Style page's note shows while names aren't styled. Says PASS or
-- FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("names off warning test") end
ns.OpenOptions("Name Style")

local asked
local keptPopup = ns.ShowPopup
ns.ShowPopup = function(name) asked = name end
local function Reset()
	local db = ns.GetDB()
	db.styleGeneral, db.plateNameStyle, db.handleNames = true, true, true
	asked = nil
end
local function Accept() StaticPopupDialogs.CINEMATIC_NAMES_OFF.OnAccept() end
local function Note() return ns.nameStyleOffText and ns.nameStyleOffText:IsShown() and true or false end

Check(ns.nameStyleOffText ~= nil, "the Name Style page has its off note")
for _, key in ipairs({ "plateNameStyle", "handleNames", "styleGeneral" }) do
	Reset()
	Check(ns.NameStyleOn() == true, key .. ": names styled before")
	ns.FlipSettingKey(key)
	Check(asked == "CINEMATIC_NAMES_OFF" and ns.GetDB()[key] == true and ns.NameStyleOn() == true,
		("%s clicked off: asked %s, still %s (asked, still on wanted)"):format(key, tostring(asked),
			tostring(ns.GetDB()[key])))
	-- (Keep: nothing more; the popup just goes.)
	Check(ns.GetDB()[key] == true, key .. ": Keep leaves it on")
	Accept()
	Check(ns.GetDB()[key] == false and ns.NameStyleOn() == false,
		("%s: Turn off turns it off (%s, styled %s)"):format(key, tostring(ns.GetDB()[key]), tostring(ns.NameStyleOn())))
	Check(Note(), key .. ": the Name Style note shows after Turn off")
	asked = nil
	ns.FlipSettingKey(key)
	Check(asked == nil and ns.GetDB()[key] == true, key .. ": clicked on again, no ask, on")
	ns.NameStyleOffNote()
	Check(not Note(), key .. ": the note hidden once styled again")
end

-- (Names not styled anyway: Enable Style off asks nothing.)
Reset()
ns.GetDB().plateNameStyle = false
ns.FlipSettingKey("styleGeneral")
Check(asked == nil and ns.GetDB().styleGeneral == false, "Name Style already off: Enable Style turns off, no ask")

-- (A hub card's Off and an icon's right-click: FlipPageSwitch, the box's click.)
Reset()
ns.FlipPageSwitch("Name Style")
Check(asked == "CINEMATIC_NAMES_OFF" and ns.GetDB().plateNameStyle == true,
	("Name Style card's Off: asked %s, still %s"):format(tostring(asked), tostring(ns.GetDB().plateNameStyle)))
Accept()
Check(ns.GetDB().plateNameStyle == false and ns.PageSwitchOff("Name Style"),
	"Name Style card: Turn off, the page off")
-- (Its off card in its place says what's missing: run qb8f7 showed the card
-- hid the page's note.)
ns.OpenOptions("Name Style")
if ns.ShowHubPage then ns.ShowHubPage("Name Style") end
local cardText = ns.offCardText and ns.offCardText:GetText() or ""
Check(ns.PageOffCardWanted("Name Style") == true and cardText:find("name colors", 1, true) ~= nil,
	("Name Style off: its off card says what's missing (%q)"):format(cardText))

-- (A setting set, not clicked (profiles, Reset, tests): never asks.)
Reset()
ns.GetDB().plateNameStyle = false
Check(asked == nil, "set without a click: no ask")
-- (A profile switch while the page is open: the note follows the refresh.)
ns.RefreshOptions()
Check(Note(), "set without a click, then the pages refreshed: the note shows")
ns.GetDB().plateNameStyle = true
ns.RefreshOptions()
Check(not Note(), "back on, refreshed: the note hidden")

Reset()
ns.ShowPopup = keptPopup
print(("namesoffwarning %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop

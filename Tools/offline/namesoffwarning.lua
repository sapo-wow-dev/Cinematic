-- Names off, no warning (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/namesoffwarning.lua <forever|retail>
-- 2026-12-10 a click turning off Name Style, the Names icon's switch or Enable
-- Style while names were styled asked first (CINEMATIC_NAMES_OFF). 2026-12-17,
-- the user: style is per feature now, "if someone turns off names we should
-- turn off its style too. no warning needed". So: no click path asks (the box,
-- FlipSettingKey, a hub card's Off: FlipPageSwitch), the popup is gone, and
-- Names off holds names unstyled (Core.lua LOOK_FEATURE) with Name Style's own
-- saved choice kept for when Names comes back. The Name Style page's note
-- shows while names aren't styled. Says PASS or FAIL per check; exit 1 on any FAIL.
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
if ns.MakeLazyPages then ns.MakeLazyPages("names off test") end
ns.OpenOptions("Name Style")

local asked
local keptPopup = ns.ShowPopup
ns.ShowPopup = function(name) asked = name end
local function Reset()
	local db = ns.GetDB()
	db.styleGeneral, db.plateNameStyle, db.handleNames = true, true, true
	asked = nil
end
local function Note() return ns.nameStyleOffText and ns.nameStyleOffText:IsShown() and true or false end

Check(ns.nameStyleOffText ~= nil, "the Name Style page has its off note")
Check(StaticPopupDialogs.CINEMATIC_NAMES_OFF == nil and ns.NamesOffWouldUnstyle == nil, "the warning is gone")
for _, key in ipairs({ "plateNameStyle", "handleNames" }) do
	Reset()
	Check(ns.NameStyleOn() == true, key .. ": names styled before")
	ns.FlipSettingKey(key)
	Check(asked == nil and ns.GetDB()[key] == false and ns.NameStyleOn() == false,
		("%s clicked off: asked %s, now %s, styled %s"):format(key, tostring(asked), tostring(ns.GetDB()[key]),
			tostring(ns.NameStyleOn())))
	ns.NameStyleOffNote()
	Check(Note(), key .. ": the Name Style note shows once unstyled")
	ns.FlipSettingKey(key)
	Check(asked == nil and ns.GetDB()[key] == true and ns.NameStyleOn() == true, key .. ": clicked on again, no ask, on")
	ns.NameStyleOffNote()
	Check(not Note(), key .. ": the note hidden once styled again")
end

-- (Enable Style isn't over names since 2026-12-25, OK'd by the user:
-- Tools/audits/2026-12-25-style-only-the-games-frames.md.)
-- (Its switch: the Style page's Interface one, 582e050f, no box ns.FlipSettingKey finds: set as that writes it. 2026-12-26.)
local function EnableStyle(on)
	ns.Studio.Apply(ns.Studio.frames.general, "Interface", { { "styleGeneral", on } })
	ns.RefreshOptions()
end
Reset()
EnableStyle(false)
Check(asked == nil and ns.GetDB().styleGeneral == false and ns.NameStyleOn() == true, "Enable Style off: names still styled, no ask")
ns.NameStyleOffNote()
Check(not Note(), "Enable Style off: no note, names are styled")
EnableStyle(true)
Check(ns.GetDB().styleGeneral == true and asked == nil and ns.NameStyleOn() == true, "Enable Style on again")

-- (Names off holds the style off and keeps Name Style's own choice.)
Reset()
ns.FlipSettingKey("handleNames")
Check(ns.GetDB().plateNameStyle == true and ns.NameStyleOn() == false and asked == nil,
	"Names off: Name Style's own choice kept, names unstyled, no ask")

-- (A hub card's Off: FlipPageSwitch, the box's click.)
Reset()
ns.FlipPageSwitch("Name Style")
Check(asked == nil and ns.GetDB().plateNameStyle == false and ns.PageSwitchOff("Name Style"),
	("Name Style card's Off: asked %s, now %s"):format(tostring(asked), tostring(ns.GetDB().plateNameStyle)))
-- (Its off card in its place says what's missing.)
ns.OpenOptions("Name Style")
if ns.ShowHubPage then ns.ShowHubPage("Name Style") end
local cardText = ns.offCardText and ns.offCardText:GetText() or ""
Check(ns.PageOffCardWanted("Name Style") == true and cardText:find("name colors", 1, true) ~= nil,
	("Name Style off: its off card says what's missing (%q)"):format(cardText))

-- (A setting set, not clicked (profiles, Reset, tests): the note follows the refresh.)
Reset()
ns.GetDB().plateNameStyle = false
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

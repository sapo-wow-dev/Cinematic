-- Solid settings background check (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/menubacking.lua < /dev/null
-- menuBacking (Settings tab, off by default): a texture on the game's settings
-- window itself, fitted to all its edges, lowest layer; shown only while the
-- setting is on; the Settings tab has its switch. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema" }
local ns = dofile("Tools/offline/load.lua")("forever", arg and arg[1])
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

Check("default is off", ns.DEFAULTS.menuBacking == false, ns.DEFAULTS.menuBacking)

local panel = CreateFrame("Frame", "SettingsPanel", UIParent)
local made = {}
local real = panel.CreateTexture
panel.CreateTexture = function(self, ...)
	local texture = real(self, ...)
	made[#made + 1] = { texture = texture, args = { ... } }
	return texture
end

ns.db.menuBacking = false
ns.ApplyMenuBacking()
Check("off: nothing made", #made == 0 and ns.menuBackingTexture == nil, #made)

ns.db.menuBacking = true
ns.ApplyMenuBacking()
Check("on: one texture on the window", #made == 1 and ns.menuBackingTexture == made[1].texture, #made)
Check("on: lowest layer (BACKGROUND, -8)", made[1] and made[1].args[2] == "BACKGROUND" and made[1].args[4] == -8,
	made[1] and tostring(made[1].args[2]) .. "," .. tostring(made[1].args[4]))
Check("on: shown", ns.menuBackingTexture and ns.menuBackingTexture:IsShown())

ns.ApplyMenuBacking()
Check("again: no second texture", #made == 1, #made)

ns.db.menuBacking = false
ns.ApplyMenuBacking()
Check("off again: hidden", ns.menuBackingTexture and not ns.menuBackingTexture:IsShown())
ns.db.menuBacking = true
ns.ApplyMenuBacking()
Check("on again: shown, same texture", ns.menuBackingTexture:IsShown() and #made == 1)

-- The kit's shots of the settings: forced on for the shot, the setting's own answer put back after.
ns.db.menuBacking = false
ns.ApplyMenuBacking(true)
Check("forced: shown with the setting off", ns.menuBackingTexture:IsShown())
ns.ApplyMenuBacking()
Check("forced then released: hidden again", not ns.menuBackingTexture:IsShown())
ns.db.menuBacking = true
ns.ApplyMenuBacking(true)
ns.ApplyMenuBacking()
Check("forced then released with the setting on: stays shown", ns.menuBackingTexture:IsShown())
local kit = io.open("Dev/TestKit.lua"):read("*a")
Check("the kit's Shot forces it for the settings window", kit:find("ns.ApplyMenuBacking(true)", 1, true) ~= nil
	and kit:find("noBacking", 1, true) ~= nil)

-- (2026-12-26: a line under + More on the Cinematic page's Settings since dc79410e; was a check in Options.lua. Clicked,
-- not only there: the setting and the window follow.)
ns.MakeLazyPages("menubacking")
local line = ns.menuBackingCheck
Check("the Settings tab has its switch", line ~= nil and line.settingKey == "menuBacking", line and line.settingKey)
if line then
	line:GetScript("OnClick")(line)
	Check("its switch clicked: off, the window's backing hidden", ns.db.menuBacking == false and not ns.menuBackingTexture:IsShown())
	line:GetScript("OnClick")(line)
	Check("clicked again: on, shown", ns.db.menuBacking == true and ns.menuBackingTexture:IsShown())
end
local profiles = io.open("Profiles/Profiles.lua"):read("*a")
Check("an account key (same in every profile)", profiles:find("menuBacking = true", 1, true) ~= nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

-- A Style tab's switch held off by Enable Style (Support 2026-12-23, B141): offline.
-- Run: python -I Tools/offline/run.py Tools/offline/heldtabswitch.lua forever
-- What it proves here: ns.HeldMasterKey names the switch a held one is off with (the first
-- off one up its chain), is nil when none is off, and a folder tab's Flip on a held switch
-- opens that switch (ns.FindSetting) instead of flipping anything. Where the line shows on
-- the tab's tooltip is judged in game.
-- luacheck: ignore 111 112 113 121 122 212 431
local client = ... or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.GetDB()

db.styleGeneral = true
-- (The held one: Text on You's, emoteStyle till 2026-12-26. Enable Style isn't over the Visions' looks since 31ff8c34.)
Check("Enable Style on: nothing holds selfTextStyle", ns.HeldMasterKey("selfTextStyle") == nil, ns.HeldMasterKey("selfTextStyle"))
db.styleGeneral = false
Check("Enable Style off: selfTextStyle is held by styleGeneral", ns.HeldMasterKey("selfTextStyle") == "styleGeneral",
	ns.HeldMasterKey("selfTextStyle"))
Check("Enable Style off: a Vision's look isn't held (emoteStyle)", ns.HeldMasterKey("emoteStyle") == nil,
	ns.HeldMasterKey("emoteStyle"))
Check("Enable Style off: a Style page's own switch too (abStyle)", ns.HeldMasterKey("abStyle") == "styleGeneral",
	ns.HeldMasterKey("abStyle"))
Check("the master itself is held by nothing", ns.HeldMasterKey("styleGeneral") == nil, ns.HeldMasterKey("styleGeneral"))
Check("no key: nil, no error", ns.HeldMasterKey(nil) == nil)
db.styleGeneral = true

-- A folder tab with a switch of its own, held: its Flip goes to the master.
local opened, flipped = nil, false
local realFind, realFlip = ns.FindSetting, ns.FlipSettingKey
ns.FindSetting = function(query, quiet) opened = query end
ns.FlipSettingKey = function() flipped = true end
local parent = CreateFrame("Frame", nil, UIParent)
parent:SetSize(400, 300)
local _, tabs = ns.FolderTabs(parent, { { "A" }, { "B" } }, function() end)
local tab = tabs and tabs[1]
Check("a folder tab was made", tab ~= nil)
if tab and tab.SetFlip then
	tab:SetFlip("selfTextStyle")
	db.styleGeneral = false
	tab:Flip()
	Check("held: Flip opens Enable Style", opened == "styleGeneral", opened)
	Check("held: Flip flips nothing", not flipped)
	opened, flipped = nil, false
	db.styleGeneral = true
	tab:Flip()
	Check("not held: Flip flips its switch", flipped and opened == nil, tostring(flipped) .. " / " .. tostring(opened))
end
ns.FindSetting, ns.FlipSettingKey = realFind, realFlip

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

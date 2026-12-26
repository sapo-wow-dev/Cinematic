-- The Interface rows that had the mouse's demo alone till 2026-12-26 (Personal Resources, Party & Raid, Gamepad Frames,
-- Buffs & Debuffs): their old demos are gone, and each now has its story (UI/InterfaceDemos.lua; interfacedemos.lua plays
-- them all). Offline:
--   python -I Tools/offline/run.py Tools/offline/combatdemos.lua <forever|retail>
-- Checked: the old keys play nothing; each row's own is there, says its name and line, is never greyed (none of it on
-- screen: its card; no group: no mock party needed), and playing and stopping it adds no saved key.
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

for _, key in ipairs({ "mouseoverUnits", "mouseoverPrd", "mouseoverParty", "mouseoverGamepad", "mouseoverBuffs" }) do
	Check(not ns.ShowMeAvailable(key), key .. " is gone")
end
Check(ns.ShowMeAvailable("mouseover"), "the welcome window's mouseover stays")

local keys = {}
for k in pairs(ns.GetDB()) do keys[k] = true end
local window = CreateFrame("Frame", nil, UIParent)
for _, page in ipairs({ "HUD:units", "HUD:prd", "HUD:party", "Gamepad", "HUD:buffs" }) do
	local key = ns.INTERFACE_DEMOS[page]
	Check(key and ns.ShowMeAvailable(key), page .. " has its demo here")
	if key then
		local name, line = ns.DemoInfo(key)
		Check(name and line and line ~= "", page .. " has a name and line for the notice")
		for _, fades in ipairs({ true, false }) do
			ns.ProfileChosen = function() return true end
			ns.AnyFramePageOn = function() return fades end
			Check(ns.ShowMeBlocked(key, true) == nil, page .. " is never greyed (a level that fades: " .. tostring(fades) .. ")")
		end
		local ok, why = pcall(ns.ShowMe, key, window, true, nil, "hide")
		Check(ok and ns.ShowMeRunning(key), page .. " plays " .. tostring(ok and "" or why))
		ns.StopShowMe()
		Check(not ns.ShowMeRunning(key), page .. ": Stop ends it")
	end
end
local after = {}
for k in pairs(ns.GetDB()) do if not keys[k] then after[#after + 1] = k end end
Check(#after == 0, "playing and stopping them adds no saved key (" .. table.concat(after, ",") .. ")")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop

-- The Interface > Combat rows' demo eyes (Profiles/ShowMe.lua ROW_HOVER), offline:
--   python -I Tools/offline/run.py Tools/offline/combatdemos.lua <forever|retail>
-- Checked: each row's demo exists and names the groups of its own preset; with no frame of the
-- group on screen a demo is blocked with its own line (Party & Raid is not: it has a party of its
-- own); the Party & Raid demo shows the mock party while the pointer is on it and hides it after;
-- stopping it hides it; no demo writes a saved key. Says PASS or FAIL per check; exit 1 on any FAIL.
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

local DEMOS = { "mouseoverPrd", "mouseoverParty", "mouseoverGamepad", "mouseoverBuffs" }
for _, key in ipairs(DEMOS) do
	Check(ns.ShowMeAvailable(key), key .. " is a demo here")
	Check(ns.DemoInfo(key) ~= nil, key .. " has a name and line for the notice")
end

-- Blocked: no frame of the group on screen (the stand-in has none managed), unless it's the mock party's.
ns.ProfileChosen = function() return true end
ns.AnyFramePageOn = function() return true end
for _, key in ipairs({ "mouseoverPrd", "mouseoverGamepad", "mouseoverBuffs" }) do
	Check(ns.ShowMeBlocked(key, true) ~= nil, key .. " is blocked with a line when none of it is on screen")
end
Check(ns.ShowMeBlocked("mouseoverParty", true) == nil, "mouseoverParty is not blocked with no party (it has its own)")
ns.AnyFramePageOn = function() return false end
Check(ns.ShowMeBlocked("mouseoverParty", true) ~= nil, "mouseoverParty is blocked on a level that fades nothing")
ns.AnyFramePageOn = function() return true end

-- The mock party: up in the demo's middle phase only.
local keys = {}
for k in pairs(ns.GetDB()) do keys[k] = true end
local window = CreateFrame("Frame", nil, UIParent)
-- (The demo's step captured as it is set, and the clock moved by hand.)
local steps, now = {}, 100
local realSet = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...) if fn then steps[#steps + 1] = fn end return realSet(frame, fn, ...) end
GetTime = function() return now end
local ok = pcall(ns.ShowMe, "mouseoverParty", window, true, nil, true)
Check(ok and ns.ShowMeRunning("mouseoverParty"), "the Party & Raid demo plays")
local phase, pointer = ns.MouseoverDemoState()
Check(phase == 1 and not pointer and not ns.MockPartyShown(), "it starts faded: no pointer, no mock party")
Check(ns.HealDemoState() == nil, "Heal Vision's own demo is not what runs")
local step = steps[#steps]
now = 103
step()
phase, pointer = ns.MouseoverDemoState()
Check(phase == 2 and pointer and ns.MockPartyShown(), "the middle phase: the pointer on the mock party, shown")
now = 107
step()
phase, pointer = ns.MouseoverDemoState()
Check(phase == 3 and not pointer and not ns.MockPartyShown(), "then faded again: the mock party gone")
now = 103
step()
Check(ns.MockPartyShown(), "(up again for the stop check)")
ns.StopShowMe()
Check(not ns.MockPartyShown(), "Stop hides the mock party")
Check(not ns.ShowMeRunning("mouseoverParty"), "Stop ends it")
local after = {}
for k in pairs(ns.GetDB()) do if not keys[k] then after[#after + 1] = k end end
Check(#after == 0, "playing and stopping it adds no saved key (" .. table.concat(after, ",") .. ")")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop

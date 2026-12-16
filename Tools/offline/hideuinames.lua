-- The Hide the UI key holds the game's own names off while the UI is hidden
-- (UI/HideUI.lua, NAMES_OFF). Offline, on the stand-in:
--   python -I Tools/offline/run.py Tools/offline/hideuinames.lua < /dev/null
-- Why: with CineMode off they stayed up over a hidden UI (kit runs q6ee0,
-- qeafd, q837c, 2026-12-16, Forever); the in-world call hid none, the settings
-- at 0 hid all. Every route is checked: yours (on, off, and ones kept on the
-- Game Settings page) taken as the key hides the UI and back however it shows:
-- our key, the game's own key, a fight, a stop.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
local NAMES = { "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameNPC",
	"UnitNameFriendlyPetName", "UnitNameFriendlyMinionName", "UnitNameFriendlyGuardianName",
	"UnitNameFriendlyTotemName", "UnitNameEnemyPetName", "UnitNameEnemyMinionName",
	"UnitNameEnemyGuardianName", "UnitNameEnemyTotemName", "UnitNameNonCombatCreatureName" }
local fight = false
InCombatLockdown = function() return fight end
local store = {}
GetCVar = function(name) return store[name] end
SetCVar = function(name, value) store[name] = tostring(value) return true end
C_CVar = C_CVar or {}
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
SetUIVisibility = function(on) UIParent:SetShown(on) end
local function Mine(a)
	-- (yours: players' and NPCs' on, pets' as given)
	for _, name in ipairs(NAMES) do store[name] = "1" end
	for name, value in pairs(a or {}) do store[name] = value end
end
local function Snapshot()
	local t = {}
	for _, name in ipairs(NAMES) do t[#t + 1] = name .. "=" .. tostring(store[name]) end
	return table.concat(t, " ")
end
local function AllAre(value)
	for _, name in ipairs(NAMES) do if store[name] ~= value then return false, name end end
	return true
end
-- The game's own key (or anything else) showing the UI: UIParent's OnShow runs
-- (the stand-in's Show() doesn't run scripts, so it's run here).
local function GameShows()
	UIParent:Show()
	local onShow = UIParent:GetScript("OnShow")
	if onShow then onShow(UIParent) end
end
local function Reset()
	fight = false
	if not UIParent:IsShown() then UIParent:Show() end
	ns.ApplyCVarSet(ns.HIDE_UI_NAMES_OFF, false)
	Mine()
end

local SET = ns.HIDE_UI_NAMES_OFF
Check("the set exists, with a label and why (the Held Game Settings page)", SET and SET.label and SET.why, SET and SET.label)

-- 1: our key hides the UI: every name at 0, yours put back as it shows
Reset()
local before = Snapshot()
ns.ToggleUI()
Check("1 key: UI hidden", not UIParent:IsShown())
Check("1 key: every name setting held at 0", AllAre("0"), select(2, AllAre("0")))
Check("1 key: the set is on", SET.active == true)
ns.ToggleUI()
Check("1 key again: UI back", UIParent:IsShown())
Check("1 key again: yours back, each as it was", Snapshot() == before, Snapshot())
Check("1 key again: the set let go", not SET.active)

-- 2: yours differ per setting (some on, some off): each back as it was
Reset()
Mine({ UnitNameFriendlyPetName = "0", UnitNameEnemyPlayerName = "0", UnitNameNPC = "0" })
before = Snapshot()
ns.ToggleUI()
Check("2 mixed: held at 0", AllAre("0"))
ns.ToggleUI()
Check("2 mixed: each back as it was", Snapshot() == before, Snapshot())

-- 3: the game's own key shows the UI (UIParent:Show, no key of ours)
Reset()
before = Snapshot()
ns.ToggleUI()
GameShows()
Check("3 game's key: yours back", Snapshot() == before and not SET.active, Snapshot())

-- 4: a fight: our key refuses (nothing held); the UI hidden before it and shown in it
Reset()
fight = true
ns.ToggleUI()
Check("4 fight: the key refuses, UI up, nothing held", UIParent:IsShown() and not SET.active and AllAre("1"))
fight = false
ns.ToggleUI()
Check("4b hidden out of the fight: held", AllAre("0") and SET.active)
fight = true
GameShows() -- (the game's key, in the fight: the settings can't be written)
Check("4b shown in the fight: still held (locked)", SET.active == true)
fight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("4b fight over: yours back", Snapshot() == before and not SET.active, Snapshot())

-- 5: a setting kept on the Game Settings page is never written
Reset()
ns.db.cvarsLeftAlone = { UnitNameNPC = true }
before = Snapshot()
ns.ToggleUI()
Check("5 left alone: the others held, that one untouched", store.UnitNameNPC == "1" and store.UnitNameEnemyPlayerName == "0",
	Snapshot())
ns.ToggleUI()
Check("5 left alone: back as it was", Snapshot() == before, Snapshot())
ns.db.cvarsLeftAlone = nil

-- 6: /cine panic (and logout): every set let go, yours back
Reset()
before = Snapshot()
ns.ToggleUI()
ns.HandleSlash("panic")
Check("6 /cine panic with the UI hidden: yours back", Snapshot() == before, Snapshot())
ns.HandleSlash("resume")
Reset()

-- 7: a setting the client has none of (retail's missing ones) is skipped, no error
Reset()
store.UnitNameFriendlyTotemName = nil
GetCVar = function(name) return store[name] end
C_CVar.GetCVar = GetCVar
local ok = pcall(ns.ToggleUI)
Check("7 a missing setting: no error, not created", ok and store.UnitNameFriendlyTotemName == nil)
ns.ToggleUI()
Reset()

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

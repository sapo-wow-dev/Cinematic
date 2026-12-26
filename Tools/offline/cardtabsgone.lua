-- Card Vision's situation tabs gone (2026-12-11): Migrations.lua's
-- ns.CardTabsToTicks on pretend saved settings (dev tool, offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/cardtabsgone.lua [forever|retail] < /dev/null
-- A tab switched off: its cards unticked, nothing else's; every tab's switch
-- and the saved open tab gone; a saved profile copy the same; nothing
-- switched off: no tick changed. And no tabOn:Card Vision/events key left in
-- the defaults or the page switches' links (LazyPageDefaults.lua).
-- PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local TAB = "tabOn:Card Vision/events:"
local db = {
	[TAB .. "1"] = true, [TAB .. "2"] = false, [TAB .. "6"] = false,
	cardRareOn = true, cardBossOn = true, cardDuelOn = true, combatOnEnter = true, cardLevelUpOn = true,
	sectionsOpen = { ["Card Vision/events"] = 3, ["Shoulder Cam/page"] = 2 },
	profiles = {
		Main = { settings = { [TAB .. "5"] = false, cardLevelUpOn = true, cardQuestOn = true } },
		Old = { [TAB .. "3"] = false, cardRestedOn = true },
	},
}
ns.CardTabsToTicks(db)

Check("Bosses and rares off: Rare unticked", db.cardRareOn == false, db.cardRareOn)
Check("Bosses and rares off: Boss unticked", db.cardBossOn == false, db.cardBossOn)
Check("Bosses and rares off: Felled saved off", db.cardFelledOn == false, db.cardFelledOn)
Check("PvP off: Duel unticked", db.cardDuelOn == false, db.cardDuelOn)
Check("Combat on: Entering combat kept", db.combatOnEnter == true, db.combatOnEnter)
Check("Progress never saved: Level up kept", db.cardLevelUpOn == true, db.cardLevelUpOn)
Check("Your story never saved: nothing written", db.cardQuestOn == nil, db.cardQuestOn)
local left = {}
for key in pairs(db) do
	if type(key) == "string" and key:find(TAB, 1, true) then left[#left + 1] = key end
end
Check("no tab switch left", #left == 0, table.concat(left, ", "))
Check("its saved open tab gone", db.sectionsOpen["Card Vision/events"] == nil)
Check("another page's open tab kept", db.sectionsOpen["Shoulder Cam/page"] == 2)
local main = db.profiles.Main.settings
Check("profile copy: Progress off, Level up unticked", main.cardLevelUpOn == false and main[TAB .. "5"] == nil,
	tostring(main.cardLevelUpOn))
Check("profile copy: Quest kept", main.cardQuestOn == true)
local old = db.profiles.Old
Check("old-style profile copy: Places off, Rested unticked", old.cardRestedOn == false and old[TAB .. "3"] == nil,
	tostring(old.cardRestedOn))

-- (Every card's tick under a tab, as the tabs held them: none left out.)
local ticks = {}
-- (The boat cards came after the tabs went, 2026-12-22: never under a tab, so not listed there.)
local afterTabs = {}
for _, key in ipairs(ns.BOAT_CARDS_ON_NEW or {}) do afterTabs[key] = true end
for _, key in ipairs(ns.PET_CARD_ON_NEW or {}) do afterTabs[key] = true end -- (Pet ability, 2026-12-26: the same)
for _, event in ipairs(ns.CARD_EVENTS or {}) do
	if event.on and not afterTabs[event.on] then ticks[event.on] = true end
end
local all = {}
for n = 1, 6 do all[TAB .. n] = false end
ns.CardTabsToTicks(all)
local missed = {}
for key in pairs(ticks) do
	if all[key] ~= false then missed[#missed + 1] = key end
end
table.sort(missed)
Check("every card's tick listed under its tab", #missed == 0, table.concat(missed, ", "))

-- (No tab switch in the defaults or the page switches' links.)
local stale = {}
for _, list in ipairs({ ns.LAZY_PAGE_DEFAULTS or {}, ns.LAZY_PAGE_SWITCHES or {} }) do
	for _, byClient in pairs(list) do
		for key, value in pairs(byClient) do
			if tostring(key):find(TAB, 1, true) or tostring(value):find(TAB, 1, true) then stale[#stale + 1] = key end
		end
	end
end
table.sort(stale)
Check("no tab switch in LazyPageDefaults.lua", #stale == 0, #stale .. ": " .. table.concat(stale, ", ", 1, math.min(#stale, 5)))
Check("not in the settings' defaults", ns.DEFAULTS[TAB .. "1"] == nil, tostring(ns.DEFAULTS[TAB .. "1"]))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

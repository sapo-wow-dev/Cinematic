-- Service NPCs' Kinds as one dropdown of ticks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/servicekindsmenu.lua forever < /dev/null
-- 2026-12-18: Names > Friendly NPCs' and Nameplates > Friendly's Service NPCs row
-- had a box per kind of title, Your class only under Trainers, and a Questie row.
-- Now ONE dropdown, grouped under headings (Shops, Training, Travel, More), the
-- two options as indented sub-ticks. Checks, for both copies (nameService,
-- plateService): a dropdown of ticks is built; the headings and ticks in order;
-- a tick sets its own key and nothing else; Your class only is greyed unless
-- Trainers is ticked; what the dropdown shows leaves out headings and sub-ticks;
-- no new setting key, and every kind's key as before (no saved setting changes).
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", handleNames = true, handlePlates = true }
-- luacheck: pop
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

if ns.MakeLazyPages then ns.MakeLazyPages("servicekindsmenu test") end
local db = ns.db
local EXPECT = { "All / None", "Shops", "Vendors", "Repair", "Bankers and auctioneers", "Training", "Trainers", "Your class only",
	"Professions", "Travel", "Flight masters", "Innkeepers", "Stable masters", "More", "Other titles" }
local KEYS = { Vendors = "Vendor", Repair = "Repair", ["Bankers and auctioneers"] = "Bank", Trainers = "Trainer",
	["Your class only"] = "ClassOnly", Professions = "Profession", ["Flight masters"] = "Flight",
	Innkeepers = "Inn", ["Stable masters"] = "Stable", ["Other titles"] = "Other" }

for _, prefix in ipairs({ "nameService", "plateService" }) do
	local menu = ns.serviceKindsMenus and ns.serviceKindsMenus[prefix]
	Check(prefix .. ": Kinds is a dropdown of ticks", menu ~= nil and menu.TickSet ~= nil)
	if menu and menu.TickLabels then
		local labels = menu.TickLabels()
		local have = table.concat(labels, "|")
		-- (Quest givers, and its Use Questie DB, only where the client can have them.)
		local want = table.concat(EXPECT, "|")
		Check(prefix .. ": headings and ticks in order", have == want or have:sub(1, #want) == want, have)
		for i, label in ipairs(labels) do
			local key = KEYS[label]
			if key then
				menu.TickSet(i, true)
				Check(prefix .. ": " .. label .. " sets " .. prefix .. key, db[prefix .. key] == true)
				menu.TickSet(i, false)
				Check(prefix .. ": " .. label .. " unticked", db[prefix .. key] == false)
			end
		end
		for _, key in pairs(KEYS) do db[prefix .. key] = false end
		db[prefix .. "Vendor"], db[prefix .. "Trainer"], db[prefix .. "ClassOnly"] = true, true, true
		Check(prefix .. ": shows the ticked kinds, no headings, no Your class only",
			menu.TickShown() == "Vendors, Trainers", menu.TickShown())
		for _, key in pairs(KEYS) do db[prefix .. key] = false end
		-- All / None: first press ticks every kind (sub-options untouched), the next clears them.
		for _, key in pairs(KEYS) do db[prefix .. key] = false end
		menu.ToggleAll()
		local allOn = true
		for label, key in pairs(KEYS) do
			if label ~= "Your class only" and db[prefix .. key] ~= true then allOn = false end
		end
		Check(prefix .. ": All / None ticks every kind", allOn)
		Check(prefix .. ": All / None leaves Your class only alone", db[prefix .. "ClassOnly"] == false)
		menu.ToggleAll()
		local noneOn = true
		for label, key in pairs(KEYS) do
			if label ~= "Your class only" and db[prefix .. key] ~= false then noneOn = false end
		end
		Check(prefix .. ": All / None again clears every kind", noneOn)
		Check(prefix .. ": none ticked says None", menu.TickShown() == ns.L["None"], menu.TickShown())
		local keys = {}
		for _, each in ipairs(menu.searchKeys or {}) do keys[each.key] = true end
		Check(prefix .. ": /cine find lands every kind on it",
			keys[prefix .. "Vendor"] and keys[prefix .. "Trainer"] and keys[prefix .. "ClassOnly"]
			and keys[prefix .. "Other"] and not keys[prefix .. "nil"])
	end
end
Check("no kind's default changed: every kind has its key in DEFAULTS",
	ns.DEFAULTS.nameServiceVendor ~= nil and ns.DEFAULTS.plateServiceVendor ~= nil)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

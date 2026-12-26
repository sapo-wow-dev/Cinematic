-- The micro menu, bags and XP bars in fights on retail: down for a new install and a Reset, as they were for a player from
-- before (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/barmenuskeep.lua [forever|retail] < /dev/null
-- 2026-12-26, the user, on a new install on retail: "it shows the bags and menus when it doesnt need to". Retail's bars
-- choice (standard) lost its "micro-off-in-fights" as the profiles were merged. Forever: nothing changes.
-- Says PASS or FAIL per check.

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "retail"
local retail = client == "retail"
local ns = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop
local db = ns.db
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local MENUS = { "micro", "bags", "xp", "rep" }
-- What shows now: "up", "down" or a mix, in fights then with an enemy targeted.
local function Shows()
	local out = {}
	for _, On in ipairs({ ns.IsCombatShowOn, ns.IsEnemyShowOn }) do
		local up = 0
		for _, row in ipairs(MENUS) do if On(row) then up = up + 1 end end
		out[#out + 1] = up == #MENUS and "up" or up == 0 and "down" or ("mix " .. up)
	end
	return table.concat(out, " ")
end
local function Switch(name)
	ns.SetProfile(name)
	return ns.ActiveProfile() == name
end
local NEW = retail and "down down" or "up up"

-- A new install: each welcome level, picked for the first time, and its Reset.
Check("a new install", ns.newInstall == true)
for _, name in ipairs({ "Balanced", "Auto-Hide UI", "Subtle" }) do
	Check(name .. ": picked", Switch(name))
	Check(name .. ": the menus in fights, enemy targeted", Shows() == NEW, Shows())
	Check(name .. ": the action bars still come up", ns.IsCombatShowOn("mainbar") and ns.IsEnemyShowOn("mainbar") and true or false)
	db.combatShow.micro, db.enemyShow.bags = true, true
	ns.ResetProfile()
	Check(name .. ": after a Reset", Shows() == NEW, Shows())
end
Switch("Cinema")
Check("Cinema: down on both, as before", Shows() == "down down", Shows())

-- Classic group picked: the menus up in fights, and still after a switch away and back.
Switch("Balanced")
ns.ApplyPart("bars", "grouped")
Check("Classic group: up", Shows() == "up up", Shows())
Switch("Cinema")
Switch("Balanced")
Check("Classic group: still up after a switch away and back", Shows() == "up up", Shows())

-- A player from before: what each saved copy put live, it still does.
if retail then
	local function Puts(name, saved)
		db.profiles[name] = saved
		Switch(name)
		return Shows()
	end
	for _, name in ipairs({ "Balanced", "Auto-Hide UI", "Subtle" }) do
		for label, case in pairs({
			untouched = { {}, "up up" },
			["other rows changed"] = { { combatShow = { buffs = false }, enemyShow = { buffs = false } }, "up up" },
			["hid them"] = { { combatShow = { micro = false, xp = false }, enemyShow = { micro = false, xp = false } }, "down down" },
			["one list"] = { { combatShow = { micro = false, xp = false } }, "down up" },
		}) do
			Switch("Cinema")
			local pretend = { profile = "Cinema", liveProfile = "Cinema", profiles = { [name] = case[1] } }
			ns.BarMenusKeep(pretend)
			local shows = Puts(name, pretend.profiles[name])
			Check(("from before, %s, %s"):format(name, label), shows == case[2], shows)
			Switch("Cinema")
			Switch(name)
			Check(("from before, %s, %s: again after a switch"):format(name, label), Shows() == case[2], Shows())
		end
	end
	-- (Live on it at the update, nothing touched: the live lists are empty, and a switch away saves them so.)
	Switch("Balanced")
	db.combatShow, db.enemyShow = {}, {}
	Check("live, untouched: up", Shows() == "up up", Shows())
	Switch("Cinema")
	Switch("Balanced")
	Check("live, untouched: up after a switch away and back", Shows() == "up up", Shows())
	local own = { profiles = { Mine = {}, Cinema = {} } }
	ns.BarMenusKeep(own)
	Check("a profile of your own, and Cinema: not touched", own.profiles.Mine.combatShow == nil and own.profiles.Cinema.combatShow == nil)
	Switch("Balanced")
	local point = { profileResetPoints = { Balanced = {} } }
	ns.BarMenusKeep(point)
	db.profileResetPoints = point.profileResetPoints
	ns.ResetProfile()
	Check("a reset point of theirs: a Reset keeps them up", Shows() == "up up", Shows())
	db.profileResetPoints = nil
	Check("broken saves don't stop it", pcall(ns.BarMenusKeep, { profiles = { Balanced = 3 }, profileResetPoints = "x" }))
end
Check("the step ran", db.barMenusKeepV1 == true)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

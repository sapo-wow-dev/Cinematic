-- Quest Vision's one page (2026-12-25, Migrations.lua's questPageV1): what a player from before sees after the update, by
-- the table in Tools/quest-vision-menu-plan.md. Every mix of the page, the mark, its three others, an icon of their own,
-- the three rows and the two tabs' switches (on, off, never saved); then where settings are kept, and a new install.
--   python -I Tools/offline/run.py Tools/offline/questpagematrix.lua [forever|retail|classic] < /dev/null
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fails, tried = 0, 0
local function Check(name, ok, detail)
	tried = tried + 1
	if ok then return end
	fails = fails + 1
	if fails <= 20 then print("FAIL " .. client .. ": " .. name .. " (" .. tostring(detail) .. ")") end
end
local function On() return { questVision = true, questItemSize = 70, questItemStyle = false } end
local function Off() return { questVision = false, questObjectGlow = false, questTalk = false, questTalkScale = 1.2 } end
CinematicDB = On()
CinematicDB.profile, CinematicDB.liveProfile, CinematicDB.profileChosen = "Live", "Live", true
CinematicDB.profiles = { Live = On(), Other = On(), Away = Off() }
CinematicDB.profileResetPoints = { Other = { settings = On() } }
CinematicDB.profileBackups = { Other = { { settings = On() } } }
CinematicDB.deletedProfiles = { Gone = { backups = { { settings = Off() } } } }
local steps = assert(io.open("Migrations.lua", "rb"))
for key in steps:read("*a"):gmatch("db%.([%a]+V%d+) = true") do
	if key ~= "questPageV1" then CinematicDB[key] = true end
end
steps:close()
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db, D = ns.db, ns.DEFAULTS
local function KeptOn(name, s)
	Check(name .. ": page on, as it was", s.questMarkLook == "diamond" and s.questTalk == false and s.questItemButton == false
		and s.questObjectGlow == false and s.targetQuestIcon == false and s.questSense == false and s.questMarkFills == false
		and s.questMarkBurst == false and s.questObjectLook == "flare" and s.questItemSize == 52 and s.questItemStyle == true, s.questMarkLook)
end
local function KeptOff(name, s)
	Check(name .. ": page off, as a new player but its looks", s.questMarkLook == nil and s.questTalk == nil
		and s.questObjectGlow == nil and s.questSense == nil and s.questTalkScale == 1.2, s.questTalk)
end
Check("the update ran", db.questPageV1 == true and not ns.newInstall)
KeptOn("live", db)
KeptOn("a saved profile", db.profiles.Other)
KeptOff("a saved profile", db.profiles.Away)
KeptOn("a reset point", db.profileResetPoints.Other.settings)
KeptOn("a backup", db.profileBackups.Other[1].settings)
KeptOff("a deleted profile's backup", db.deletedProfiles.Gone.backups[1].settings)
local share = assert(io.open("Profiles/Share.lua", "rb"))
local text = share:read("*a")
share:close()
local since, stamp = text:match("< (%d+) and ns%.QuestPageForImport"), text:match("defaultsSince = (%d+)")
Check("codes made now aren't taken for older ones", since and tonumber(stamp) >= tonumber(since), stamp)

do -- (The mark off and that row off too: nothing showed, the Marks switch stays off.)
	local s = { questVision = true, questMobsMark = false, plateAlwaysPartQuestIcon = false }
	ns.QuestPageForImport(s)
	Check("mark and the plates' icon off: Marks off", s.questMobsMark == false, s.questMarkLook)
	s = { questVision = true, questMobsMark = false, plateAlwaysPartQuestIcon = false, plateCombatPartQuestIcon = true }
	ns.QuestPageForImport(s)
	Check("...in fights only: Marks on, no mark", s.questMobsMark == true and s.questMarkLook == "none", s.questMarkLook)
end

-- Every mix. What showed before, by the old code's own rules, against what shows now.
local OWN = "Interface\\Icons\\INV_Misc_Bag_07"
local YES = { true, false, "unset" }
local function Pick(t, key, value) if value ~= "unset" then t[key] = value end end
for _, page in ipairs(YES) do
	for _, mark in ipairs(YES) do
		for _, plate in ipairs(YES) do
			for _, target in ipairs(YES) do
				for _, own in ipairs({ "none", "friend", "enemy" }) do
					for _, row in ipairs(YES) do
						for _, style in ipairs({ "on", "off", "all off" }) do
							local s = { questMobsName = plate == true, questTalkScale = 1.3 }
							Pick(s, "questVision", page)
							Pick(s, "questMobsMark", mark)
							Pick(s, "questMobsPlate", plate)
							Pick(s, "targetQuestIcon", target)
							Pick(s, "questObjectGlow", row)
							Pick(s, "questItemButton", row)
							Pick(s, "questTalk", row)
							if own == "friend" then s.questMarkStyle = OWN elseif own == "enemy" then s.questMarkStyleEnemy = OWN end
							if style == "off" then s.questTalkStyled = false elseif style == "all off" then s.styleGeneral = false end
							local name = ("page %s mark %s plate %s target %s own %s rows %s style %s"):format(tostring(page), tostring(mark),
								tostring(plate), tostring(target), own, tostring(row), style)
							ns.QuestPageForImport(s)
							local function V(key) if s[key] ~= nil then return s[key] end return D[key] end
							Check(name .. ": the page's switch", V("questVision") == (page == true))
							if page == true then
								-- Before: the mark on plates; plate, name; the target frame's; each row.
								local marks = V("questMobsMark")
								Check(name .. ": the mark", (marks and V("questMarkLook") ~= "none") == (mark ~= false), V("questMarkLook"))
								Check(name .. ": the plates' own icon, as it was", V("questMobsMark") and V("plateAlwaysPartQuestIcon") == true)
								Check(name .. ": their plates", (marks and V("questMobsPlate")) == (plate == true))
								Check(name .. ": the target frame's", (marks and V("targetQuestIcon")) == (target == true))
								Check(name .. ": the rows", V("questObjectGlow") == (row == true) and V("questItemButton") == (row == true)
									and V("questTalk") == (row == true))
								Check(name .. ": nothing new", not V("questSense") and not V("questMarkBurst") and not V("questMarkFills")
									and V("questObjectLook") == "flare")
								if mark ~= false then Check(name .. ": its icons", V("questMarkLook") == (own == "none" and "diamond" or "own")) end
							else
								Check(name .. ": turned on, its marks are", V("questMobsMark") and V("questSense") and V("targetQuestIcon"))
								-- (The three kept only for who had them on: a saved on stays, even with the page off.)
								Check(name .. ": its three rows as they had them", V("questObjectGlow") == (row == true)
									and V("questItemButton") == (row == true) and V("questTalk") == (row == true))
								ns.QuestObjectsOff(s)
								Check(name .. ": objects as they looked", V("questObjectGlow") == (row == true)
									and V("questObjectLook") == (row == true and "flare" or "light"), V("questObjectLook"))
								Check(name .. ": its look", V("questMarkLook") == (own == "none" and "medal" or "own"), V("questMarkLook"))
							end
							Check(name .. ": its own icons kept", V("questMarkStyle") == (own == "friend" and OWN or D.questMarkStyle))
							Check(name .. ": the dialogue's look", V("questTalkScale") == ((style == "on" or page ~= true and row ~= true) and 1.3 or 1)
								and V("questTalkStyled") == true, V("questTalkScale"))
						end
					end
				end
			end
		end
	end
end
-- The looks written for a tab that was off are what it drew: its settings' starts, General's left out.
do
	local s = { questVision = true, questTalkStyled = false, questItemStyle = false }
	for key, value in pairs(D) do
		if key:find("^questItem") or key:find("^questTalk") then
			if s[key] == nil and type(value) == "number" then s[key] = value + 1 end
		end
	end
	local was = {}
	for key, value in pairs(s) do was[key] = value end
	ns.QuestPageForImport(s)
	local wrote = 0
	for key, value in pairs(s) do if was[key] ~= value then wrote = wrote + 1 end end
	Check("a tab off: its look written", wrote > 12, wrote)
	for key in pairs(was) do if s[key] == was[key] then s[key] = nil end end
	s.questItemButton, s.questTalk = nil, nil -- (the rows, not looks)
	for _, switch in ipairs({ "questTalkStyled", "questItemStyle" }) do
		local off = ns.StyleLook(switch, true)
		for key, value in pairs(s) do
			if key ~= switch and key:find(switch == "questItemStyle" and "^questItem" or "^questTalk") and key ~= "questItemStyle"
				and key ~= "questTalkStyled" then
				Check("a tab off: " .. key, off[key] == value, tostring(off[key]) .. " now " .. tostring(value))
			end
		end
	end
	for _, key in ipairs({ "questTalkStyled", "questItemStyle" }) do
		Check(key .. ": no Style page's any more", ns.StyleOn(key, { styleGeneral = false, visionsAll = true, [key] = true }) == true)
	end
end
-- Quest objects' glow: kept where it was on before the page (its Flare), off again where the page itself turned it on.
do
	local s = { questVision = true, questObjectGlow = true }
	ns.QuestPageForImport(s)
	ns.QuestObjectsOff(s)
	Check("objects on before: kept, as it looked", s.questObjectGlow == true and s.questObjectLook == "flare")
	for _, look in ipairs({ false, "light", "ring" }) do
		s = { questObjectGlow = true, questObjectLook = look or nil }
		ns.QuestObjectsOff(s)
		Check("objects on by the new page: off", s.questObjectGlow == false)
	end
	Check("new: no objects' glow", D.questObjectGlow == false and D.hideObjectIcons == false)
end
-- A new player: off, its marks on inside, the three kept features off.
Check("new: the page off", D.questVision == false)
for _, key in ipairs({ "questMobsMark", "targetQuestIcon", "questMarkFills", "questMarkBurst", "questSense" }) do
	Check("new: on inside: " .. key, D[key] == true)
end
for _, key in ipairs({ "questItemButton", "questTalk", "questObjectGlow" }) do Check("new: off inside: " .. key, D[key] == false) end
Check("new: the medal", D.questMarkLook == "medal" and D.questObjectLook == "light" and D.questSenseOnly == false)
-- ...and as a real new install starts: Cinematic's own starting profile, not only the defaults.
CinematicDB = nil
local fresh = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
Check("a new install: the page off", fresh.newInstall and fresh.db.questVision == false)
for _, key in ipairs({ "questMobsMark", "targetQuestIcon", "questMarkFills", "questMarkBurst", "questSense",
	"questItemStyle", "questTalkStyled" }) do
	Check("a new install: on inside: " .. key, fresh.db[key] == true, fresh.db[key])
end
for _, key in ipairs({ "questItemButton", "questTalk", "questObjectGlow" }) do
	Check("a new install: off inside, no row: " .. key, fresh.db[key] == false and not fresh.QuestRowShown(key), fresh.db[key])
end
print(fails == 0 and ("PASS questpagematrix %s: %d checks"):format(client, tried) or ("FAIL questpagematrix %s: %d of %d"):format(client, fails, tried))
if fails > 0 then os.exit(1) end

-- Nameplates & Names as the user settled it on 2026-12-27 (Tools/plates-names-clearer-mock.src.html), offline:
--   python -I Tools/offline/many.py "platesclearer forever" "platesclearer retail"
-- 1. A folded section says who shows, never when; one spot never says on and off at once; the critters' off stays on their line.
-- 2. One section open at a time. Distance: a line of its own, Enemy has Any, the start; Any names the line and the heading.
-- 3. The picture: three people. Your target goes by the Target line alone, Mouseover only adds, a nameplate beats the name.
-- 4. An open line's kind stands in its section's place with its name; every line, both answers, in every mix of the buttons.
-- 5. Nothing but a setting's own click writes a setting.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local db, L, S = ns.db, ns.L, ns.ShowRow
local checks, fails = 0, 0
local function Check(ok, text, detail)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 40 then print("FAIL " .. client .. ": " .. text .. (detail ~= nil and (" [" .. tostring(detail) .. "]") or "")) end
end
local held = {} -- ("name|Self" = true: the game has it off)
ns.follow.RowOff = function(head, row) return held[head .. "|" .. row] or false end
db.handlePlates, db.handleNames = true, true
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Nameplates" then entry.Make("platesclearer") end end
local P = ns.showPages.Nameplates
local page = P.page
local function Paint() P.Layout() P.Paint() end
local heading = {}
for _, line in ipairs(page.headings) do heading[line.group.key] = line end
local function Head(key, side) return heading[key].said[side]:GetText() end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Row(id, side) return P.lineOf[id].rows[side] end
local function Fold() for _, card in ipairs(P.cards) do card.open = nil end P.Fold(page.groups[1], false) Paint() end
local function Settings()
	local out = {}
	local function Walk(t, path) for k, v in pairs(t) do if type(v) == "table" then Walk(v, path .. tostring(k) .. "|") else out[path .. tostring(k)] = v end end end
	for k, v in pairs(db) do if not ({ log = 1, sectionsOpen = 1, hubLastTab = 1, lastOptionsPage = 1, sectionState = 1 })[k] then Walk({ [k] = v }, "") end end
	return out
end
local function Diff(a, b)
	for k, v in pairs(a) do if b[k] ~= v then return k end end
	for k in pairs(b) do if a[k] == nil then return k end end
end

-- 1.
Fold()
-- (The start: every enemy kind has some moment it shows in, most of them fights or targeted.)
local START = { ["Enemy plates"] = "All", ["Enemy names"] = "Players", ["Friendly plates"] = "Group, players", ["Friendly names"] = ns.RECENT_ALLIES_ON and "Group, allies" or "Group",
	["NPCs plates"] = "Never", ["NPCs names"] = "Service" }
for _, line in ipairs(page.persons) do
	if line.group.key == "Enemy" and line.rows.plates then print("     " .. line.person .. ": " .. S.Read(line.rows.plates) .. ", " .. S.Says(line.rows.plates)) end
end
for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do
	for _, side in ipairs({ "plates", "names" }) do
		Check(Head(key, side) == START[key .. " " .. side], key .. " " .. side .. " to start", Head(key, side))
		Check(not Head(key, side):find(L["Always"]), key .. " says who, not when", Head(key, side))
	end
end
local start = {}
for _, line in ipairs(page.persons) do for _, row in pairs(line.rows) do start[#start + 1] = { row, S.Read(row) } end end
local function Only(side, key, ...) -- (just these on)
	for _, line in ipairs(page.persons) do
		if line.group.key == key and line.rows[side] then S.SetNever(line.rows[side]) end
	end
	for _, id in ipairs({ ... }) do S.SetAlways(Row(id, side)) end
	Paint()
	return Head(key, side)
end
local groups = {}
for _, group in ipairs(page.groups) do groups[group.key] = group end
Check(Only("plates", "Enemy") == "Never", "none on", Head("Enemy", "plates"))
Check(Only("plates", "Enemy", "enemies", "eminions") == "Players", "minions unsaid under their players", Head("Enemy", "plates"))
Check(Only("plates", "Enemy", "eminions") == "Minions", "minions alone", Head("Enemy", "plates"))
Check(Only("plates", "Enemy", "hostile", "neutral") == "Hostile, neutral", "two", Head("Enemy", "plates"))
Check(Only("plates", "Enemy", "near", "hostile") == "Hostile", "the same word once", Head("Enemy", "plates"))
Check(Only("plates", "Enemy", "enemies", "hostile", "neutral") == "Mixed", "three", Head("Enemy", "plates"))
local every = {}
for _, each in ipairs(groups.Enemy.people) do if each.rows.plates then every[#every + 1] = each.key end end
Check(Only("plates", "Enemy", unpack(every)) == "All", "all of them", Head("Enemy", "plates"))
db.plateNearYards = 20
Check(Only("plates", "Enemy", "near") == "Nearby", "near, with a distance", Head("Enemy", "plates"))
db.plateNearYards = 0
Check(Only("names", "Friendly", "group", "friends") == "Group, players", "names too", Head("Friendly", "names"))
-- (Off in the game's options.)
held["name|Self"], held["name|Critters"] = true, true
Paint()
Check(Head("Friendly", "names") == "Group, players", "off, but set to Never: nothing said", Head("Friendly", "names"))
Check(Only("names", "Friendly", "group", "self") == "My name: off in game", "set to show and off: that, in place of who", Head("Friendly", "names"))
Check(Only("names", "Friendly", "self") == "Off in game", "nothing else on", Head("Friendly", "names"))
Check(Only("names", "Enemy", "enemies", "critters") == "Players", "critters' off is not on the heading", Head("Enemy", "names"))
held["name|Friends"] = true
Check(Only("names", "Friendly", "group", "friends", "self") == "2 off in game", "two of them", Head("Friendly", "names"))
held["name|Friends"] = nil
for _, id in ipairs({ "self", "critters" }) do
	local line = P.lineOf[id]
	S.SetAlways(Row(id, "names"))
	P.Fold(line.group, true)
	Paint()
	Check(line.cells.names.full == "Off in game", id .. "'s line says off, and nothing else", line.cells.names.full)
	S.SetNever(Row(id, "names"))
	Paint()
	Check(line.cells.names.full == "Never", id .. "'s line at Never", line.cells.names.full)
end
held = {}
for _, each in ipairs(start) do if each[2] == "always" then S.SetAlways(each[1]) elseif each[2] == "never" then S.SetNever(each[1]) end end

-- 2.
Fold()
for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do
	Click(heading[key])
	local open = {}
	for _, line in ipairs(page.persons) do if line:IsShown() and line.group.key ~= "" then open[line.group.key] = true end end
	Check(open[key] and next(open, next(open)) == nil, key .. " opened alone")
	local shown = 0
	for _, line in ipairs(page.persons) do if line:IsShown() and line.group.key == key then shown = shown + 1 end end
	Check(shown == #groups[key].people, key .. ": every kind has its line", shown)
end
Fold()
Check(P.lineOf.render.value:GetText() == "Any", "Distance says Any to start", P.lineOf.render.value:GetText())
P.OpenLine("render")
Paint()
local chips = P.controls.plateNearYards.chips
Check(#chips == #ns.YARD_STEPS + 1 and chips[#chips].words:GetText() == "Any" and chips[#chips].how.on(), "Enemy's distances end in Any, lit")
Click(chips[3])
Check(db.plateNearYards == ns.YARD_STEPS[3] and P.lineOf.render.value:GetText() == "Enemy 15 yd", "15 yd clicked: said", P.lineOf.render.value:GetText())
Check(page.LabelOf("near") == "Nearby enemies" and Head("Enemy", "plates") == "Nearby", "15 yd: nearby ones", Head("Enemy", "plates"))
Click(chips[#chips])
Check(db.plateNearYards == 0 and page.LabelOf("near") == "Enemies, any distance", "Any clicked")
P.Open(P.lineOf.render, false)

-- (A line asked for by its id, as a search does: open, and its section with it.)
for id, line in pairs(P.lineOf) do
	if id ~= "all" and not id:find("^%a+:") then
		Fold()
		P.OpenLine(id)
		Check(line.list.open == line and line:IsShown(), id .. " asked for by its id: in sight")
	end
end
Fold()

-- 3.
local before
local function Over(want, text)
	P.Paint()
	local got = {}
	for i, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do got[i] = (page.Over(key) or "-") .. (page.crowd[key].ring:IsShown() and "*" or "") end
	got = table.concat(got, " ")
	Check(got == want, text, got .. ", not " .. want)
end
for _, id in ipairs({ "target", "mouse" }) do for _, side in ipairs({ "plates", "names" }) do S.SetNever(Row(id, side)) end end
S.SetAlways(Row("target", "plates"))
for _, id in ipairs({ "hostile", "enemies", "friends", "group", "npcs", "service" }) do S.SetNever(Row(id, "plates")) S.SetNever(Row(id, "names")) end
S.SetAlways(Row("near", "plates"))
S.SetAlways(Row("service", "names"))
P.SetMoment("combat")
Over("plates* - names", "your target the enemy")
page.click("Friendly")
Over("plates plates* names", "the friend clicked")
Check(P.pic.now[2] == 2, "the button says Friend targeted")
page.click("NPCs")
Over("plates - plates*", "the innkeeper clicked")
Check(P.pic.now[2] == 2, "the button says Friend targeted for an NPC")
Click(P.pic.choose[2])
Over("plates - names", "the button on to No target")
Click(P.pic.choose[2])
Over("plates* - names", "and round to the enemy")
S.SetNever(Row("target", "plates"))
Over("-* - names", "Target at Never: your target's goes, whatever its kind says")
S.SetAlways(Row("mouse", "plates"))
P.hot = "Friendly"
Over("-* plates* names", "Mouseover adds the friend's")
P.hot = "Enemy"
Over("plates* - names", "and your target's")
P.hot = nil
S.SetNever(Row("mouse", "plates"))
S.SetAlways(Row("target", "plates"))
P.SetMoment("world")
Over("plates - names", "nobody targeted")

-- 4.
before = Settings()
local BODY = { friend = true, npc = true, foe = true, animal = true, you = true }
local seen = 0
for _, line in ipairs(page.persons) do
	for side in pairs(line.rows) do
		if line.person ~= "all" then
			P.OpenSide(line, side, true)
			for _, moment in ipairs({ "combat", "world", "instance", "bg", "friendly", "infriend" }) do
				P.SetMoment(moment)
				P.Paint()
				for key, f in pairs(page.crowd) do
					seen = seen + 1
					local mine = line.group.key == key
					local over, who = page.Over(key)
					Check(f.label:IsShown() == mine and (not mine or f.label:GetText() == page.LabelOf(line.person) and who == line.person),
						("%s open, %s's place"):format(line.person, key), f.label:GetText())
					local bodies = 0
					for name, model in pairs(f.figures) do if model:IsShown() then bodies = bodies + 1 Check(BODY[name], name) end end
					Check(bodies == 1, line.person .. ": one body in " .. key, bodies)
					Check(not (over and f.bits.alone[1]:IsShown() and f.bits.Health.shown), "a bar and a lone name at once: " .. line.person)
					Check(over ~= "plates" or P.lineOf[who].rows.plates ~= nil, who .. " has no nameplate")
				end
			end
		end
	end
end
Check(seen > 300, "pictures looked at", seen)
Check(Diff(before, Settings()) == nil, "opening and the picture wrote", Diff(before, Settings()))
-- (The parts are in the picture while you set them.)
Fold()
P.SetMoment("combat")
P.Paint()
Check(not page.crowd.Enemy.bits.CastBar.shown and page.crowd.Enemy.bits.Health.shown, "a bar and a name, no more")
P.OpenLine("plateparts")
P.Paint()
Check(page.crowd.Enemy.bits.CastBar.shown, "Parts open: the cast bar too")
print(("platesclearer %s: %d checks, %d fail"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or "FAILED")
os.exit(fails == 0 and 0 or 1)

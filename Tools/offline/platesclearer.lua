-- Nameplates & Names as the user settled it on 2026-12-27 (Tools/plates-names-clearer-mock.src.html), offline:
--   python -I Tools/offline/many.py "platesclearer forever" "platesclearer retail"
-- 1. A folded section says who shows, never when; one spot never says on and off at once; the critters' off stays on their line.
-- 2. One section open at a time. Distance: a line of its own, Enemy has Any, the start; Any names the line and the heading.
-- 3. The picture: three people. Your target goes by the Target line and the lines for particular units, Mouseover only adds,
--    a nameplate beats the name.
-- 4. An open line's kind stands in its section's place with its name; every line, both answers, in every mix of the buttons.
-- 5. Nothing but a setting's own click writes a setting.
-- 6. Distance open: the picture's fourth button, how far off they stand (Any first), each kind gone past its own pick; not
--    your target, nor friendly ones in instances. A pick stands them there. Closed: gone, at Any. A distance nobody goes by is dimmed.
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
	-- (Nearby enemies: none at any distance, nearbymovematrix.lua.)
	Check(shown == #groups[key].people - (key == "Enemy" and 1 or 0), key .. ": every kind has its line", shown)
end
Fold()
Check(P.lineOf.render.value:GetText() == "Any", "Distance says Any to start", P.lineOf.render.value:GetText())
P.OpenLine("render")
Paint()
local chips = P.controls.plateNearYards.chips
Check(#chips == #ns.YARD_STEPS + 1 and chips[#chips].words:GetText() == "Any" and chips[#chips].how.on(), "Enemy's distances end in Any, lit")
Click(chips[3])
Check(db.plateNearYards == ns.YARD_STEPS[3] and P.lineOf.render.value:GetText() == "Enemy 15 yd", "15 yd clicked: said", P.lineOf.render.value:GetText())
Check(page.LabelOf("near") == "Enemies within 15 yd" and S.Read(Row("near", "plates")) == "always" and S.Read(Row("hostile", "plates")) == "never",
	"15 yd: the nearby line has it (hostile's own ticks were cleared above)", Head("Enemy", "plates"))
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
local function Leave() -- (the page left and back: who stands there as at first)
	local stage = page.crowd.Enemy:GetParent()
	stage:GetScript("OnHide")(stage)
	P.Paint()
end
Leave()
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
-- (Corrected 2026-12-29 by the game's own code, headstargetmatrix.lua: a line for particular units keeps one up on your target.)
Over("plates* - names", "Target at Never: your target keeps the one the nearby line gives it")
S.SetNever(Row("near", "plates"))
S.SetAlways(Row("hostile", "plates"))
Over("-* - names", "...and goes with only its kind's line on")
S.SetAlways(Row("mouse", "plates"))
P.hot = "Friendly"
Over("-* plates* names", "Mouseover adds the friend's")
P.hot = "Enemy"
Over("plates* - names", "and your target's")
P.hot = nil
S.SetNever(Row("mouse", "plates"))
S.SetAlways(Row("target", "plates"))
S.SetNever(Row("hostile", "plates"))
S.SetAlways(Row("near", "plates"))
P.SetMoment("world")
Over("plates - names", "nobody targeted")

-- 4.
before = Settings()
local BODY = { friend = true, npc = true, foe = true, animal = true, you = true, hordeFriend = true }
for _, who in pairs(ns.SHOW_CAST.Alliance) do BODY["npc" .. who[1]] = true end
local function Named(id) return id == "service" and "Innkeepers" or page.LabelOf(id) end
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
					-- (Each says who it is; gold: its line is open. The rest stay as last opened.)
					Check(f.label:IsShown() and f.label:GetText() == Named(who) and (not mine or who == line.person) and f.pick.lit == mine,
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
-- 6.
Fold()
for _, id in ipairs({ "target", "mouse" }) do for _, side in ipairs({ "plates", "names" }) do S.SetNever(Row(id, side)) end end
S.SetAlways(Row("target", "plates"))
for _, line in ipairs(page.persons) do
	if line.person ~= "all" and line.person ~= "target" and line.person ~= "mouse" then for _, row in pairs(line.rows) do S.SetNever(row) end end
end
S.SetAlways(Row("near", "plates"))
S.SetAlways(Row("friends", "names"))
S.SetAlways(Row("service", "names"))
P.SetMoment("world")
P.Paint()
Check(P.pic.stepper == nil or not P.pic.stepper:IsShown(), "Distance shut: three buttons")
P.OpenLine("render")
Paint()
local stepper = P.pic.stepper
local function Said() for i, text in ipairs(stepper.words) do if text:IsShown() then return text:GetText(), i end end end
Check(stepper:IsShown() and #stepper.words == #ns.YARD_STEPS + 1 and Said() == "Any", "Distance open: a fourth, at Any", Said())
local function Pick(key, yards)
	for _, chip in ipairs(P.controls[key].chips) do if chip.words:GetText() == (yards == 0 and "Any" or yards == 5 and "Melee" or yards .. " yd") then Click(chip) return end end
	Check(false, key .. " has no " .. yards)
end
local function Walk(want, text) -- (what shows at each step, from Any on)
	while Said() ~= "Any" do Click(stepper) end
	for i, each in ipairs(want) do
		Over(each, text .. ", " .. Said())
		Check(select(2, Said()) == i, text .. ": in the row's order", Said())
		Click(stepper)
	end
	if #want == #stepper.words then Check(Said() == "Any", text .. ": round to Any", Said()) end
end
local ALL, FAR_NPC, FAR_ALL = "plates names names", "plates names -", "- names -"
Walk({ ALL, ALL, ALL, ALL, ALL, ALL, ALL }, "all at Any")
-- (The stand-ins keep no height and no alpha: what's asked of them, noted.)
local foe, tallness, shape, faded = page.crowd.Enemy.figures.foe, {}, {}, {}
for _, f in pairs(page.crowd) do for _, model in pairs(f.figures) do model.SetSize = function(self, wide, high) tallness[self], shape[self] = high, wide / high end end end
for _, key in ipairs({ "plateNearYards", "plateWithinFriendly", "plateWithinNPCs" }) do P.controls[key].SetAlpha = function(_, alpha) faded[key] = alpha end end
Click(stepper) Click(stepper) Click(stepper)
while Said() ~= "Any" do Click(stepper) end
local tall = tallness[foe]
-- (A gnoll at rest stands up: room over it, by a taller frame, not a wider one. Run qe3bf.)
Check(tall == 106 and math.abs(shape[foe] - 77 / 106) < 0.001, "the gnoll's frame has room for it standing up", tall)
Check(tall ~= nil, "their size set as they come back")
Pick("plateWithinNPCs", 10)
Check(Said() == "10 yd", "a pick stands them there", Said())
Over(ALL, "at its pick: still there")
Check(tallness[foe] < tall, "farther: smaller")
Check(math.abs(shape[foe] - 77 / 106) < 0.001, "and the same shape: its height alone cut heads off (q596f)", shape[foe])
page.click("Enemy")
Pick("plateNearYards", 20)
Check(P.pic.now[2] == 3 and Said() == "20 yd", "an enemy distance picked: nobody targeted", P.pic.now[2])
Walk({ ALL, ALL, ALL, FAR_NPC, FAR_NPC, FAR_ALL, FAR_ALL }, "Enemy 20, NPCs 10")
Check(tallness[foe] == tall, "back at Any: as tall as before")
Pick("plateWithinFriendly", 5)
Walk({ ALL, ALL, "plates - names", "plates - -", "plates - -", "- - -", "- - -" }, "Friendly Melee too")
Pick("plateNearYards", 20)
Click(stepper)
page.click("Enemy")
Over("plates* - -", "your target stays, past its distance")
page.click(nil)
P.SetMoment("instance")
Over("- names names", "in an instance friendly ones are the game's")
P.SetMoment("world")
Check(faded.plateWithinFriendly == 1, "Friendly goes by its distance")
S.SetNever(Row("friends", "names"))
Paint()
Check(faded.plateWithinFriendly < 0.5, "nobody friendly shows: its distance dimmed", faded.plateWithinFriendly)
S.SetAlways(Row("group", "names"))
Paint()
Check(faded.plateWithinFriendly < 0.5, "only your group: they don't go by it")
S.SetNever(Row("near", "plates"))
Paint()
Check(faded.plateNearYards < 0.5 and faded.plateWithinNPCs == 1, "Enemy's dimmed as before, NPCs' not")
before = Settings()
for _ = 1, 9 do Click(stepper) end
Check(Diff(before, Settings()) == nil, "the button wrote", Diff(before, Settings()))
P.Open(P.lineOf.render, false)
Paint()
Check(not stepper:IsShown() and page.steps.now == 1, "shut: gone, at Any")
Check(tallness[foe] == tall, "shut: as tall as before")
-- 7. The list beside each person (2026-12-27, Tools/names-preview-pick-mock.src.html): every choice on both sides, who stands
--    there and what's over them; the last thing done wins, a line opened or a pick; as at first once the page is left.
do
	local real, horde, menu = ns.HordeHere, false, nil
	ns.HordeHere = function() return horde end
	ns.ContextMenu = function(_, generator)
		menu = {}
		generator(nil, { CreateRadio = function(_, text, on, click) menu[#menu + 1] = { text = text:gsub("^ +", ""), on = on, click = click } end })
	end
	local asked = {}
	local function Body(f) for name, model in pairs(f.figures) do if model:IsShown() then return name, model end end end
	local function Choose(key, text)
		Click(page.crowd[key].pick)
		for _, each in ipairs(menu) do if each.text == text then each.click() return true end end
		Check(false, key .. " has no " .. text)
	end
	local function Lit()
		local on
		for _, each in ipairs(menu) do if each.on() then Check(on == nil, "one lit, not two", each.text) on = each.text end end
		return on
	end
	Fold()
	Leave()
	P.SetMoment("world")
	P.Paint()
	local ENEMY = { "Hostile NPCs", "Neutral NPCs", "Enemy players", "Minions", "Critters and pets" }
	local FRIENDS = { "Group members", "Friendly players", "Your pet", "My name" }
	local NPCS = { "Friendly NPCs", "Vendors", "Repair", "Trainers", "Professions", "Flight masters", "Innkeepers", "Bankers and auctioneers", "Stable masters" }
	for key, want in pairs({ Enemy = ENEMY, Friendly = FRIENDS, NPCs = NPCS }) do
		Click(page.crowd[key].pick)
		local has = {}
		for _, each in ipairs(menu) do has[each.text] = true end
		for _, text in ipairs(want) do Check(has[text], key .. "'s list has " .. text) end
		Check(not has["Nearby enemies"] and not has["Enemies, any distance"] and not has["Other titles"] and not has["Service NPCs"], key .. ": no rows that are no one's kind")
	end
	Click(page.crowd.Enemy.pick)
	local flagged = false
	for _, each in ipairs(menu) do if each.text == "Not PvP flagged" then flagged = true end end
	Check(flagged == not ns.isRetail, "the one with no PvP flag: Forever's alone")
	before = Settings()
	for _, side in ipairs({ false, true, false }) do
		horde = side
		for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do
			Click(page.crowd[key].pick)
			local all = {}
			for i, each in ipairs(menu) do all[i] = each.text end
			for _, text in ipairs(all) do
				Choose(key, text)
				Click(page.crowd[key].pick)
				Check(Lit() == text, text .. ": lit in the list", Lit())
				local f = page.crowd[key]
				Check(f.label:GetText() == text and not f.pick.lit, text .. ": said beside them, not gold", f.label:GetText())
				local name = Body(f)
				Check(name ~= nil and ns.SHOW_BODIES[name] ~= nil, text .. ": a body", name)
				if key == "NPCs" then
					asked[tostring(side) .. name] = (asked[tostring(side) .. name] or 0) + 1
					Check((name == "npc" or name == "hordeNpc") == (text == "Innkeepers"), text .. ": a body of its own", name)
				elseif text == "Enemy players" or text == "Not PvP flagged" then
					Check(name == (side and "friend" or "hordeFriend"), text .. ": the other side's", name)
				end
			end
		end
	end
	Check(Diff(before, Settings()) == nil, "a pick wrote", Diff(before, Settings()))
	for name, times in pairs(asked) do Check(times == (name:find("^true") and 1 or 2), "each NPC once a side", name) end
	-- (One long word, run q5e38: 7 px a letter here, 70 px of room.)
	for _, each in ipairs({ { "Quest givers", 1, "Quest givers" }, { "Professions", 0.85, "Professions" }, { "Estalajadeiros", 0.65, "Estalajadeiros" },
		{ "Banquiers et commissaires-priseurs", 0.7, "Banquiers et commissaires-\npriseurs" },
		{ "\236\160\132\235\172\184 \234\184\176\236\136\160", 1, "\236\160\132\235\172\184 \234\184\176\236\136\160" } }) do
		local text = { sets = 0 }
		function text:SetText(words) self.words, self.sets = words, self.sets + 1 end
		function text:GetUnboundedStringWidth() return #self.words * 7 * (self.scale < 1 and self.scale + 0.03 or 1) end -- (not by just as much)
		function text:SetTextScale(scale) self.scale = scale end
		function text:SetWidth(width) self.width = width end
		ns.FitWords(text, each[1], 70)
		Check(math.abs(text.scale - each[2]) < 0.001 and text.words == each[3] and text.width == 70, "long words fit: " .. each[1], text.scale .. " " .. text.words)
		local sets = text.sets
		ns.FitWords(text, each[1], 70)
		Check(text.sets == sets, "fitted once", each[1])
	end
	-- (What's over them.)
	for _, line in ipairs(page.persons) do if line.person ~= "all" and line.rows then for _, row in pairs(line.rows) do S.SetNever(row) end end end
	S.SetAlways(Row("near", "plates")) S.SetAlways(Row("target", "plates")) S.SetAlways(Row("service", "names"))
	Choose("NPCs", "Innkeepers")
	db.nameServiceInn = true
	if flagged then
		Choose("Enemy", "Not PvP flagged")
		Over("- - names", "no PvP flag: no nameplate")
		page.click("Enemy")
		Over("-* - names", "nor as your target")
		page.click(nil)
		S.SetAlways(Row("enemies", "names"))
		Over("names - names", "their name by the Enemy players row")
		S.SetNever(Row("enemies", "names"))
	end
	Choose("Enemy", "Enemy players")
	Over("plates - names", "with one: a nameplate as before")
	db.nameServiceShow = "title"
	for kind, text in pairs({ Vendor = "Vendors", Flight = "Flight masters", Inn = "Innkeepers" }) do
		local was = db["nameService" .. kind]
		Choose("NPCs", text)
		db["nameService" .. kind] = true
		Over("plates - names", text .. " ticked")
		local title = kind == "Inn" and "Innkeeper" or ns.SHOW_CAST.Alliance[kind][3]
		Check(page.crowd.NPCs.bits.alone[1]:GetText() == "<" .. title .. ">", text .. ": the title", page.crowd.NPCs.bits.alone[1]:GetText())
		db["nameService" .. kind] = false
		Over("plates - -", text .. " not ticked: nothing")
		S.SetAlways(Row("npcs", "names"))
		Over("plates - names", text .. " not ticked: as any NPC")
		Check(page.crowd.NPCs.bits.alone[1]:GetText() ~= "<" .. title .. ">", text .. ": then its name")
		S.SetNever(Row("npcs", "names"))
		db["nameService" .. kind] = was
	end
	db.nameServiceFlight, db.plateServiceFlight = true, false
	Choose("NPCs", "Flight masters")
	S.SetAlways(Row("service", "plates"))
	Over("plates - names", "nameplates on, its kind not ticked there")
	db.plateServiceFlight = true
	Over("plates - plates", "ticked there")
	db.plateServiceFlight = false
	S.SetNever(Row("service", "plates"))
	-- (The last thing done.)
	Choose("Enemy", "Neutral NPCs")
	P.OpenSide(P.lineOf.critters, "names", true)
	Check(select(2, page.Over("Enemy")) == "critters", "a line opened after a pick")
	Choose("Enemy", "Hostile NPCs")
	Check(select(2, page.Over("Enemy")) == "hostile", "a pick with a line open")
	Check(not page.crowd.Enemy.pick.lit, "then not gold")
	Fold()
	Check(select(2, page.Over("Enemy")) == "hostile", "the line closed: the pick stays")
	P.OpenSide(P.lineOf.neutral, "plates", true)
	Fold()
	Check(select(2, page.Over("Enemy")) == "neutral", "a line closed: who it was stays")
	P.OpenSide(P.lineOf.near, "plates", true)
	Check(select(2, page.Over("Enemy")) == "near", "Nearby enemies open")
	Fold()
	Check(select(2, page.Over("Enemy")) == "hostile", "closed: a hostile NPC")
	Choose("Friendly", "Your pet")
	P.SetMoment("instance")
	P.Paint()
	Check(select(2, page.Over("Friendly")) == "pet", "your pick, in a dungeon too")
	Leave()
	Check(select(2, page.Over("Friendly")) == "group", "left: as at first")
	P.SetMoment("world")
	P.Paint()
	Check(select(2, page.Over("Enemy")) == "hostile" and select(2, page.Over("Friendly")) == "friends" and page.Chosen("NPCs") == "service:Inn", "left: all three")
	-- (A kind ticked in Kinds stands there.)
	page.Stand("NPCs", "npcs")
	P.OpenSide(P.lineOf.service, "names", true)
	P.MakeAll()
	local item
	local function Find(list) for _, field in ipairs(list or {}) do for _, each in ipairs(type(field.items) == "table" and field.items or {}) do if each.key == "nameServiceBank" then item = each end end end end
	Find(P.lineOf.service.rows.names.fields)
	if item then
		local was = db.nameServiceBank
		item.click(not was)
		Check(page.Chosen("NPCs") == "service:Bank" and db.nameServiceBank == not was, "Bankers clicked in Kinds: there")
		item.click(was)
		Check(db.nameServiceBank == was, "and back")
	else
		Check(false, "Kinds has Bankers")
	end
	-- 8. Your target's kind (2026-12-27: a rule naming kinds never matched here, so a targeted enemy had a name and no nameplate):
	--    each choice as your target, by each word a rule has for it, on the Target line; nothing else shows.
	do
		local MINE = "enemyplayer or hostilenpc or neutralplayer or neutralnpc"
		local WORDS = { "target", "enemy", "friendly", "hostile", "neutral", "player", "npc", "enemyplayer", "hostilenpc", "neutralplayer",
			"neutralnpc", "friendlyplayer", "friendlynpc" }
		local PLAYER, NPC, ENEMY = "friendlyplayer", "friendlynpc", "hostilenpc"
		local IS = { enemies = "enemyplayer", unflagged = "neutralplayer", hostile = ENEMY, eminions = ENEMY, neutral = "neutralnpc", critters = "neutralnpc",
			group = PLAYER, friends = PLAYER, fighting = PLAYER, allies = PLAYER, trp = PLAYER, gminions = NPC, fminions = NPC, pet = NPC, npcs = NPC, self = "" }
		local rules, was = db.frameRules, db.frameRules["plate:YourTarget"]
		Fold()
		P.SetMoment("world")
		for _, line in ipairs(page.persons) do if line.person ~= "all" and line.rows then for _, row in pairs(line.rows) do S.SetNever(row) end end end
		local function Rule(rule) rules["plate:YourTarget"] = rule ns.BumpSettings() end
		local seen = 0
		for _, key in ipairs({ "Enemy", "Friendly", "NPCs" }) do
			Click(page.crowd[key].pick)
			local all = menu
			for _, each in ipairs(all) do
				each.click()
				local chosen = page.Chosen(key)
				local is = IS[chosen] or chosen:find("^service:") and NPC
				Check(is ~= nil, "a kind known for " .. chosen)
				is = is or ""
				page.click(key)
				local foe = key == "Enemy"
				local side, who = is:match("^(%a-)(player)$")
				if not side then side, who = is:match("^(%a-)(npc)$") end
				if side == "enemy" then side = "hostile" end
				for _, word in ipairs(WORDS) do
					local want = word == "target" or word == is or word == side and side ~= "friendly" or word == who
						or word == (foe and "enemy" or "friendly")
					Check((P.facts[word] or false) == want, each.text .. " targeted: " .. word, tostring(P.facts[word]) .. ", wanted " .. tostring(want))
					Rule(word)
					local row = P.lineOf[page.stands[key] or "hostile"].rows.plates
					-- (No nameplate of its own: critters, you; the game gives one with no PvP flag none.)
					if row and chosen ~= "unflagged" then
						seen = seen + 1
						Check((page.Over(key) == "plates") == want, each.text .. " targeted, the Target line on " .. word, page.Over(key))
					end
				end
				Rule(MINE)
				if chosen ~= "unflagged" and P.lineOf[page.stands[key] or "hostile"].rows.plates then
					Check((page.Over(key) == "plates") == foe, each.text .. " targeted, the four enemy kinds", page.Over(key))
				end
				-- (Nobody targeted: none of them.)
				page.click(nil)
				for _, word in ipairs(WORDS) do Check(not P.facts[word], each.text .. ", nobody targeted: " .. word) end
				Check(page.Over(key) == nil, each.text .. ", nobody targeted: nothing", page.Over(key))
			end
			page.Stand(key, nil)
		end
		Check(seen > 150, "enough of them looked at", seen)
		Rule(was)
		-- (Every page's picture: the usual target, none in the open world.)
		for moment, want in pairs({ enemy = "hostilenpc", friendly = "friendlyplayer", world = false }) do
			ns.ShowTargetKind(P.facts, false)
			P.pic.Moment(moment)
			for _, word in ipairs({ "hostilenpc", "friendlyplayer", "enemyplayer" }) do
				Check((P.facts[word] or false) == (word == want), "the picture's own " .. moment .. ": " .. word)
			end
		end
	end
	ns.HordeHere = real
end
print(("platesclearer %s: %d checks, %d fail"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or "FAILED")
os.exit(fails == 0 and 0 or 1)

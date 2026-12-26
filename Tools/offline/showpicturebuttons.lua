-- The three buttons under an Interface page's picture (UI/ShowPicture.lua, 2026-12-26), both clients:
--   python -I Tools/offline/run.py Tools/offline/showpicturebuttons.lua [forever|retail]
-- 1. All 18 mixes on every page: what's true is what the buttons say, and each frame of the picture and each line's dot is
--    S.Up's answer to just that. No setting written.
-- 2. A line's own click (P.SetMoment) puts the three where it shows; what they can't say has a button beside them, gone at the
--    next click on one of the three.
-- 3. An event's line open: its button, and the mix from before back once it's closed.
-- 4. Cursor's camera mode: a button for good, on and off.
-- 5. Tooltips' Parts: their two sides in place of the three.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local db, L, S = ns.db, ns.L, ns.ShowRow
local checks, fails = 0, 0
local function Check(ok, text)
	checks = checks + 1
	if ok then return end
	fails = fails + 1
	if fails <= 40 then print("FAIL " .. text) end
end
for _, switch in ipairs({ "handleFrames", "handleChat", "handleMinimap", "handleQuests", "handleBuffs", "handleTimers", "handleErrors",
	"handleInfoBars", "handleSwing", "personalResources", "handleGroupReveal", "mouseover", "handleTooltips", "cursorHide", "handlePlates",
	"handleNames", "handlePlateIcons", "handleGamepad" }) do db[switch] = true end
ns.BumpSettings()
local MINE = { Gamepad = true, Nameplates = true, ["Mouseover groups"] = true, Tooltips = true, ["Cursor Hide"] = true }
for _, entry in ipairs(ns.lazySettingsPages) do
	if MINE[entry.name] or entry.name:find("^HUD:") then entry.Make("showpicturebuttons") end
end

-- (The stand-in's own Click does nothing.)
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local COMBAT, TARGET = { "In combat", "Out of combat" }, { "Enemy targeted", "Friend targeted", "No target" }
local PLACE = { "Open world", "Instances", "BGs & arenas" }
local FACTS = { ["In combat"] = { "combat" }, ["Out of combat"] = { "nocombat" }, ["Enemy targeted"] = { "enemy" }, ["Friend targeted"] = { "friendly" },
	["No target"] = {}, ["Open world"] = { "world", "outdoors" }, Instances = { "instance", "dungeon", "group" },
	["BGs & arenas"] = { "bg", "group" } }
-- What a button says: its one shown text, one gold dot at the same place.
local function Says(pill)
	local said, count = nil, 0
	for i, text in ipairs(pill.words) do
		if text:IsShown() then said, count = i, count + 1 end
	end
	return count == 1 and pill.words[said]:GetText() or ("%d texts"):format(count)
end
local function Three(P)
	local c = P.pic.choose
	return Says(c[1]) .. " | " .. Says(c[2]) .. " | " .. Says(c[3])
end
local function Set(list) local out = {} for _, k in ipairs(list) do out[k] = true end return out end
local function SameFacts(a, b)
	for k in pairs(a) do if not b[k] then return false end end
	for k in pairs(b) do if not a[k] then return false end end
	return true
end
local function Join(...) local out = {} for _, t in ipairs({ ... }) do for _, v in ipairs(t) do out[#out + 1] = v end end return out end
local function Settings()
	local out = {}
	local function Walk(t, path) for k, v in pairs(t) do if type(v) == "table" then Walk(v, path .. tostring(k) .. "|") else out[path .. tostring(k)] = v end end end
	for k, v in pairs(db) do if k ~= "log" and k ~= "hubLastTab" and k ~= "lastOptionsPage" and k ~= "sectionState" then Walk({ [k] = v }, "") end end
	return out
end

-- (The place behind: each one's own, the same in a fight and out of it.)
local scene, behind = nil, {}
local Preview = ns.PreviewScene
ns.PreviewScene = function(texture, name, ...) scene = name return Preview(texture, name, ...) end
local pages, before = 0, Settings()
for name, P in pairs(ns.showPages) do
	if P.pic then
		pages = pages + 1
		local c = P.pic.choose
		Check(#c == 3, name .. ": three buttons")
		P.SetMoment("combat")
		P.Paint()
		for _, combat in ipairs(COMBAT) do
			for _, target in ipairs(TARGET) do
				for _, place in ipairs(PLACE) do
					local want = L[combat] .. " | " .. L[target] .. " | " .. L[place]
					Check(Three(P) == want, ("%s: says %s, not %s"):format(name, Three(P), want))
					local facts = Set(Join(FACTS[combat], FACTS[target], FACTS[place]))
					Check(SameFacts(P.facts, facts), name .. ": what's true in " .. want)
					if scene then
						behind[place] = behind[place] or scene
						Check(behind[place] == scene, ("%s: the place behind in %s: %s, not %s"):format(name, want, scene, behind[place]))
					end
					Check(not P.pic.extra:IsShown(), name .. ": nothing beside the three in " .. want)
					for id, line in pairs(P.lineOf) do
						if line.row and line.dot and line:IsShown() and line.up then
							Check((line.up == 1) == (S.Up(line.row, facts) and true or false), ("%s: %s's dot in %s"):format(name, tostring(id), want))
						end
					end
					if not P.page.Up then
						for _, f in ipairs(P.pic.stage.frames) do
							local row = P.rowOf[f.id]
							if row then Check(f.up == (S.Up(row, facts) and true or false), ("%s: %s in the picture in %s"):format(name, f.id, want)) end
						end
					end
					Click(c[3])
				end
				Click(c[2])
			end
			Click(c[1])
		end
		Check(Three(P) == "In combat | Enemy targeted | Open world", name .. ": all the way around")
	end
end
Check(pages >= 14, "pages with a picture: " .. pages)
Check(behind["Open world"] and behind.Instances and behind["Open world"] ~= behind.Instances, "a place of its own behind each")
local after, wrote = Settings(), {}
for k, v in pairs(after) do if before[k] ~= v then wrote[#wrote + 1] = k end end
for k in pairs(before) do if after[k] == nil then wrote[#wrote + 1] = k end end
Check(#wrote == 0, "the buttons wrote " .. table.concat(wrote, ", "))

-- 2.
local P = ns.showPages["HUD:units"]
for moment, want in pairs({ combat = "In combat | Enemy targeted | Open world", nocombat = "Out of combat | No target | Open world",
	enemy = "Out of combat | Enemy targeted | Open world", friendly = "Out of combat | Friend targeted | Open world",
	instance = "Out of combat | No target | Instances", bg = "Out of combat | No target | BGs & arenas",
	infriend = "Out of combat | Friend targeted | Instances" }) do
	P.SetMoment(moment)
	P.Paint()
	Check(Three(P) == want and not P.pic.extra:IsShown(), ("a line's %s: %s"):format(moment, Three(P)))
end
for moment, says in pairs({ city = "Cities", low = "Low health", group = "Grouped", pvpfight = "In PvP combat", flagged = "PvP", res = false }) do
	P.resNow = "MANA"
	P.SetMoment(moment)
	P.Paint()
	local extra = P.pic.extra
	Check(extra:IsShown() and extra.lit and (not says or extra.text:GetText() == L[says]), ("%s has its button: %s"):format(moment, tostring(extra.text:GetText())))
	Check(moment ~= "res" or P.facts.res == "MANA" and (extra.text:GetText() or ""):find("Low ") ~= nil, "low mana: true, and said")
	local fact = ({ city = "city", low = "low", group = "group", pvpfight = "pvpfight", flagged = "flagged", res = "res" })[moment]
	Check(P.facts[fact], moment .. " is true while its button is there")
	local was = Says(P.pic.choose[2])
	Click(P.pic.choose[2]) -- (not the place: an instance is a group too)
	Check(not extra:IsShown() and not P.facts[fact] and Says(P.pic.choose[2]) ~= was, moment .. " gone at a click on the three: " .. Three(P))
end

-- 3.
local events = 0
for name, page in pairs(ns.showPages) do
	for id, line in pairs(page.pic and page.lineOf or {}) do
		if line.event and not line.event.quiet and line:IsShown() and events < 12 then
			events = events + 1
			page.SetMoment("instance")
			Click(page.pic.choose[1])
			local was = Three(page)
			page.OpenLine(id)
			page.Paint()
			Check(page.moment == "event" and page.pic.extra:IsShown() and page.pic.extra.lit, name .. ", " .. id .. ": its button, lit")
			Check(Three(page) == "Out of combat | No target | Open world", name .. ", " .. id .. ": the three say calm: " .. Three(page))
			Click(page.pic.extra)
			Check(Three(page) == was and page.pic.extra:IsShown() and not page.pic.extra.lit, name .. ", " .. id .. ": off, the mix from before")
			Click(page.pic.extra)
			Check(page.moment == "event", name .. ", " .. id .. ": on again")
			page.OpenLine(id)
			page.Paint()
			Check(Three(page) == was and not page.pic.extra:IsShown(), name .. ", " .. id .. ": closed, the mix from before: " .. Three(page))
		end
	end
end
Check(events > 0, "events tried: " .. events)

-- 4.
local cursor = ns.showPages["Cursor Hide"]
if cursor then
	local own = cursor.pic.own[1]
	cursor.SetMoment("camera")
	cursor.Paint()
	Check(own:IsShown() and own.lit and cursor.facts.camera and not cursor.pic.extra:IsShown(), "Cursor: its camera button, once")
	Click(own)
	Check(own:IsShown() and not own.lit and not cursor.facts.camera, "Cursor: off")
	Click(own)
	Check(own.lit and cursor.facts.camera, "Cursor: on again")
	Click(cursor.pic.choose[1])
	Check(own:IsShown() and not own.lit and cursor.facts.combat, "Cursor: a click on the three turns it off")
end

-- 5.
local tips = ns.showPages.Tooltips
if tips then
	local Phases = tips.page.Phases
	tips.page.Phases = function() return { { "First", "one" }, { "Later", "two" } } end
	tips.page.phase = "Later"
	tips.Paint()
	Check(not tips.pic.choose[1]:IsShown() and not tips.pic.extra:IsShown(), "Tooltips' Parts: not the three")
	tips.page.Phases = Phases
	tips.Paint()
	Check(tips.pic.choose[1]:IsShown(), "Tooltips: the three again")
end
print(("%s: %d pages, %d checks, %d fail"):format(client, pages, checks, fails))
print(fails == 0 and "ALL PASS" or "FAIL")
os.exit(fails == 0 and 0 or 1)

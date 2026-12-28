-- Darker in caves (Atmosphere/Caves.lua, Tint.lua) and Screen Effects' new Show in, offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/caves.lua <forever|retail> < /dev/null
-- The strength: yours outside, the caves' under a listed cave's roof, faded both ways, and nothing read with it off. The
-- page: each choice clicked as a player would, what it saves, and that nobody's saved choice changes by the page opening.
-- luacheck: ignore 111 112 113 121 122 212
local client = ... or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local db, fails, count = ns.db, 0, 0
local function Check(name, ok, detail)
	count = count + 1
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

local now, sub, roof, inst = 1000, "Goldshire", false, false
local reads = { sub = 0, roof = 0 }
GetTime = function() return now end
GetSubZoneText = function() reads.sub = reads.sub + 1 return sub end
IsIndoors = function() reads.roof = reads.roof + 1 return roof end
IsInInstance = function() return inst, inst and "party" or "none" end
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(id) return id == 351 and "Skulk Rock" or nil end
Check("a listed cave's name comes from the game, an id it doesn't have is skipped", ns.caves.Names()["Skulk Rock"] == true)
local seen, twice = {}, nil
for _, id in ipairs(ns.caves.IDS) do
	if seen[id] then twice = id end
	seen[id] = true
end
Check("no id twice", #ns.caves.IDS > 50 and twice == nil, #ns.caves.IDS)
ns.caves.Names()["Test Mine"] = true

for key, value in pairs({ visualEffects = true, screenEffectsPage = true, vignette = true, vignetteAlways = true, vignetteStrength = 0.1,
	vignetteCaves = 0.3, vignetteCavesOn = true, weatherTint = false }) do db[key] = value end
ns.BumpSettings()
local wanted = true
local function Run(secs)
	for _ = 1, math.floor(secs / 0.05 + 0.5) do
		now = now + 0.05
		ns.UpdateTint(false, 0.05, wanted, false)
	end
end
local function Drawn() return ns.tintDrawn and ns.tintDrawn.vignette or 0 end
local OUT, IN = ns.VignetteAlpha(0.1), ns.VignetteAlpha(0.3)

Run(5)
Check("outside: your strength", Near(Drawn(), OUT), Drawn())
sub = "Test Mine"
Run(3)
Check("the hill around the cave, no roof: your strength", Near(Drawn(), OUT), Drawn())
roof = true
Run(1.2)
local part = Drawn()
Check("in: on its way after a second", part > OUT + 0.02 and part < IN - 0.02, part)
Run(3)
Check("in: the caves' strength", Near(Drawn(), IN), Drawn())
db.vignetteCaves = 0.6
ns.RefreshTint()
Run(1)
Check("in: its slider moved, followed", Near(Drawn(), ns.VignetteAlpha(0.6)), Drawn())
db.vignetteCaves = 0.3
ns.RefreshTint()
roof = false
Run(4)
Check("back out: your strength", Near(Drawn(), OUT), Drawn())
sub, roof = "Lion's Pride Inn", true
Run(4)
Check("a building: your strength", Near(Drawn(), OUT), Drawn())
sub, inst = "Test Mine", true
Run(4)
Check("a dungeon with a cave's name: your strength", Near(Drawn(), OUT), Drawn())
inst = false
Run(4)
Check("in again", Near(Drawn(), IN), Drawn())
db.vignetteCavesOn = false
ns.RefreshTint()
Run(4)
Check("switched off in the cave: back to yours", Near(Drawn(), OUT), Drawn())
reads.sub, reads.roof = 0, 0
Run(10)
Check("switched off: the place is never asked", reads.sub == 0 and reads.roof == 0, reads.sub .. ", " .. reads.roof)
db.vignetteCavesOn = true
ns.RefreshTint()
wanted = false
Run(6)
Check("the Vignette not showing: gone in a cave too", Near(Drawn(), 0), Drawn())
reads.sub, reads.roof = 0, 0
Run(10)
Check("the Vignette not showing: the place is never asked", reads.sub == 0 and reads.roof == 0, reads.sub .. ", " .. reads.roof)
sub = "Goldshire"
wanted = true
Run(4)
wanted = false
Run(4)
sub = "Test Mine"
wanted = true
Run(0.05)
Check("it comes in in a cave at the caves' strength, no slide up from yours", ns.caves.level == 1, ns.caves.level)
Run(4)
sub = "Goldshire"
Run(4)
reads.sub, reads.roof = 0, 0
Run(10)
Check("at rest outside: at most 5 name reads a second, the roof never", reads.sub <= 51 and reads.roof == 0,
	reads.sub .. ", " .. reads.roof)
wanted = false
Run(5)
ns.PreviewEffect("vignette", nil, nil, true)
Run(0.2)
Check("its slider's preview, out of CineMode: the caves' strength at once", Near(Drawn(), IN), Drawn())
Run(12)
Check("the preview over: gone", Near(Drawn(), 0), Drawn())
ns.PreviewEffect("vignette")
Run(0.2)
Check("the Vignette's own preview: your strength", Near(Drawn(), OUT), Drawn())
Run(12)

-- The page ----------------------------------------------------------------------------
local function Snapshot()
	local out = {}
	for k, v in pairs(db) do
		if k == "log" then -- (the addon's own log)
		elseif type(v) == "table" then
			for k2, v2 in pairs(v) do if type(v2) ~= "table" then out[k .. "|" .. tostring(k2)] = v2 end end
		else
			out[k] = v
		end
	end
	return out
end
local before = Snapshot()
for _, Make in ipairs(ns.lazyControlSources) do Make() end
local P = ns.cardPages and ns.cardPages["Screen Effects"]
Check("the page is built", P ~= nil)
if not P then os.exit(1) end
P.Layout()
local after, changed = Snapshot(), {}
for k, v in pairs(before) do if after[k] ~= v then changed[#changed + 1] = k end end
for k in pairs(after) do if before[k] == nil then changed[#changed + 1] = k end end
Check("opening it changes nothing saved", #changed == 0, table.concat(changed, ", "))

local function Body(fx) return P.controls["row:effect:" .. fx].list.owner.body end
local function Pick(fx, value)
	for _, button in ipairs(Body(fx).answer.line.bar.buttons) do
		if button.value == value then button:GetScript("OnClick")(button) return true end
	end
end
local function Chip(fx, words)
	for _, part in ipairs({ "combat", "places" }) do
		for _, chip in ipairs(Body(fx).answer[part].chips) do
			if chip.searchLabel == words then chip:GetScript("OnClick")(chip) return true end
		end
	end
end
local key, L = "effect:vignette", ns.L
P.Open(P.controls["row:" .. key].list.owner, true)
Check("no Never and no Same as: two choices", #Body("vignette").answer.line.bar.buttons == 2)
Check("Always as saved", P.Kind[key]() == "always", P.Kind[key]())
Pick("vignette", "when")
Check("When... picked: its choices", P.Kind[key]() == "when" and db.vignetteAlways == false, P.Kind[key]())
Check("Out of combat: there, clicked", Chip("vignette", L["Out of combat"]))
Check("saved where the old table saved it, and on", db.quietShow[key] == true and db.vignette == true)
Check("still plain choices, not a rule", P.Kind[key]() == "when", P.Kind[key]())
Check("In a camera mode", Chip("vignette", L["In a camera mode"]) and db.camShow[key] == true and P.Kind[key]() == "when")
Check("Cities", Chip("vignette", L["Cities"]) and db.cityShow[key] == true)
Chip("vignette", L["Cities"])
Check("Cities off again", not db.cityShow[key])
Pick("vignette", "always")
Check("Always again: the choices kept under it", db.vignetteAlways == true and db.quietShow[key] == true)
Check("Glow opens on its rule", P.Kind["effect:inn"]() == "rule", P.Kind["effect:inn"]())
Check("Haze opens on its rule", P.Kind["effect:haze"]() == "rule", P.Kind["effect:haze"]())
local said = Body("inn").answer.said
said.off:GetScript("OnClick")(said.off)
Check("Glow's x: the choices, no rule", P.Kind["effect:inn"]() ~= "rule", P.Kind["effect:inn"]())
local first = P.controls["row:" .. key].list.owner.sub.lines[1]
Check("Caves is over Show in", first == P.controls.vignetteCavesOn:GetParent(), first.label)
Check("Caves' settings are found by name", P.controls.vignetteCavesOn ~= nil and P.controls.vignetteCaves ~= nil)
print(("%d checks, %d fail"):format(count, fails))
os.exit(fails == 0 and 0 or 1)

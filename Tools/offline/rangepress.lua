-- Range Vision's Press out and Press in (the user, 2026-12-12: a press of an
-- attack as a When; picked over rows of their own).
--   python -I Tools/offline/run.py Tools/offline/rangepress.lua [forever|retail]
-- The game's cast events stood in: UNIT_SPELLCAST_FAILED (a press that
-- failed) and UNIT_SPELLCAST_SENT (one that went out). Each press asked its
-- own range once; which presses count; the hold, pressed again, a new target,
-- a death; nothing heard or asked with no row on a press; the page's When
-- popup in two lines and its attack list.
-- luacheck: push ignore 111 112 113 121 122
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, RH, RL, Check, Run, Answer = env.ns, env.RH, env.RL, env.Check, env.Run, env.Answer
local wow = env.wow

-- (Atlases with a size, as the game's: March and the page's tiles draw them.)
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
-- A melee attack, a new rank, a heal and an attack the game gives no range for, beside the mage's three.
local MORE = { [1822] = { "Rake", 5 }, [205] = { "Frostbolt", 30 }, [774] = { "Rejuvenation", 40, true }, [1449] = { "Arcane Explosion", nil } }
local info, name = C_Spell.GetSpellInfo, C_Spell.GetSpellName
C_Spell.GetSpellInfo = function(id)
	if MORE[id] then return { name = MORE[id][1], maxRange = MORE[id][2], minRange = 0 } end
	return info(id)
end
C_Spell.GetSpellName = function(id) return MORE[id] and MORE[id][1] or name(id) end
C_Spell.IsSpellHarmful = function(id) return not (MORE[id] and MORE[id][3]) end
local bar = { [1] = 116, [2] = 133, [3] = 2136, [61] = 1822 }
GetActionInfo = function(slot) if bar[slot] then return "spell", bar[slot] end end
wow.Fire("ACTIONBAR_SLOT_CHANGED")
wow.Fire("SPELLS_CHANGED")

env.EventMode()
ns.IsCineModeOn = function() return false end
ns.db.handleRangeHint = true
local function Set(key, value) ns.db[key] = value ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Fail(id) wow.Fire("UNIT_SPELLCAST_FAILED", "player", "cast", id) end
local function Sent(id) wow.Fire("UNIT_SPELLCAST_SENT", "player", "Gnarlpine Warrior", "cast", id) end
local HOLD = RH.ARRIVE_HOLD
-- (Each press held its row's Show for at least, at its default here.)
for _, key in pairs(ns.RANGE_KEEP_KEY) do ns.db[key] = HOLD end
local P = RH.Places()
env.Only("rangeLookMarch", "rangeLookBrackets")
for _, id in ipairs({ 116, 133, 205, 1822 }) do Answer(id, false, true) end
Answer(2136, true, true)
env.Target(true)
Run(0.5)

-- Nothing on a press: not heard, a failed cast asks nothing.
Check(not RH.PressHeard(), "no row on a press: the cast events aren't heard")
Check(ns.DEFAULTS.rangePlacePressPlateMAGE == "any" and ns.DEFAULTS.rangePlaceWhenPlate == "out", "starts on every attack; When as before")

-- Press out.
Set("rangePlaceWhenPlate", "pressout")
Run(0.5)
Check(RH.PressHeard() and not P.Plate.show and P.You.show, "Nameplate on Press out: heard, nothing yet; Under you, While out, still up")
Check(P.Plate.spell == nil, "waiting: no spell of its own asked")
env.asked = 0
local beforeYou = P.You.show
Fail(116)
Check(P.Plate.show and P.Plate.pressed == 116 and P.Plate.want == 3, "Frostbolt pressed, too far: up at once, the whole look")
Check(P.You.show == beforeYou, "Under you untouched by it")
Run(0.3)
Check(RL.State().targetOf.Plate == 3 and RL.State().plateShown, "its look drawn on the plate")
Run(HOLD + 0.2)
Check(not P.Plate.show and RL.State().targetOf.Plate == 0, ("gone by itself after %.1f s"):format(HOLD))
Sent(116)
Check(not P.Plate.show, "Press out: a cast that went out shows nothing")
Fail(2136)
Check(not P.Plate.show, "in range but failed (cooldown, mana): nothing")
Fail(774)
Check(not P.Plate.show, "a heal: nothing")
Fail(1449)
Check(not P.Plate.show, "an attack the game gives no range answer for: nothing")
Fail(nil)
Check(not P.Plate.show, "no spell in the event: nothing")

-- Pressed again while up: held longer, not twice as many timers.
Run(0.2)
local timersWas = #env.timers
Fail(116)
for _ = 1, 10 do Run(0.1) Fail(116) end
Check(#env.timers <= timersWas + 2, ("mashed 11 times: at most one more timer waiting (%d, %d before)"):format(#env.timers, timersWas))
Run(HOLD - 0.2)
Check(P.Plate.show, "mashed: held from the last press")
Run(0.5)
Check(not P.Plate.show, "then gone")

-- One range question a press; none for one that doesn't count.
ns.db.rangeLookYou = "none"
ns.RangeLooksRefresh()
ns.RangeHintRefresh()
Run(0.5)
env.asked = 0
Run(5)
Check(env.asked == 0 and env.LiveTickers() == 0, ("only a press row, standing still 5 s: nothing asked, no ticker (%d, %d)"):format(
	env.asked, env.LiveTickers()))
Fail(116)
Check(env.asked == 1, ("a press: one range question (%d)"):format(env.asked))
Run(HOLD + 0.5)
Check(env.LiveTickers() == 0, "the hold over: no ticker left")

-- Which presses count.
Set("rangePlacePressPlateMAGE", "melee")
Fail(116)
Check(not P.Plate.show, "Melee attacks: Frostbolt doesn't count")
Fail(1822)
Check(P.Plate.show, "Melee attacks: Rake does, at its own range")
Run(HOLD + 0.2)
Set("rangePlacePressPlateMAGE", "ranged")
Fail(1822)
Check(not P.Plate.show, "Ranged attacks: Rake doesn't count")
Set("rangePlacePressPlateMAGE", "116")
Fail(133)
Check(not P.Plate.show, "Frostbolt picked: Fireball doesn't count")
Fail(205)
Check(P.Plate.show, "Frostbolt picked: its other rank counts")
Run(HOLD + 0.2)
Set("rangePlacePressPlateMAGE", "any")
ns.RangePressToggle("Plate", 1822)
ns.RangePressToggle("Plate", 133)
Check(ns.db.rangePlacePressPlateMAGE == "1822,133", "two attacks clicked: your own pick (" .. ns.db.rangePlacePressPlateMAGE .. ")")
ns.RangePressToggle("Plate", 1822)
ns.RangePressToggle("Plate", 133)
Check(ns.db.rangePlacePressPlateMAGE == "any", "both clicked off: every attack again")

-- A new target, a death, a friend.
Fail(116)
env.Target(true)
Check(not P.Plate.show, "a new target: the press at the last one gone")
Fail(116)
env.target.dead = true
wow.Fire("UNIT_HEALTH", "target")
Run(0.2)
Check(not P.Plate.show, "it dies mid-hold: gone")
env.Target(true, false, true)
Fail(116)
Check(not P.Plate.show, "a friend targeted: nothing")
env.Target(false)
Fail(116)
Check(not P.Plate.show, "no target: nothing")
env.Target(true)

-- Press in; two rows at once.
Set("rangeLookYou", "march")
Set("rangePlaceWhenYou", "pressin")
Run(0.3)
Sent(2136)
Check(P.You.show and not P.Plate.show and P.You.want == 1, "Press in under you: Fire Blast went off in range, up; Press out's isn't")
Run(HOLD + 0.2)
Fail(116)
Check(P.Plate.show and not P.You.show, "then Frostbolt too far: the plate, not under you")
Run(HOLD + 0.2)

-- A secret spell (a fight may hide it): nothing, no error.
local real = issecretvalue
issecretvalue = function(v) return v == 116 end
local ok = pcall(Fail, 116)
issecretvalue = real
Check(ok and not P.Plate.show, "a secret spell: nothing, no error")

-- Off again: not heard.
ns.db.handleRangeHint = false
ns.RangeHintRefresh()
Check(not RH.PressHeard(), "Range Vision off: the cast events dropped")
ns.db.handleRangeHint = true
ns.RangeHintRefresh()
Check(RH.PressHeard(), "on again: heard")
Set("rangePlaceWhenYou", "out")
Set("rangePlaceWhenPlate", "out")
Check(not RH.PressHeard(), "no row on a press any more: dropped")

-- The page.
GetBindingKey = function(command) return command == "ACTIONBUTTON1" and "2" or command == "MULTIACTIONBAR1BUTTON1" and "SHIFT-E" or nil end
GetBindingText = function(key) return (key:gsub("SHIFT%-", "s-")) end
if ns.MakeLazyPages and ns.SettingsPageCanvas then
	ns.MakeLazyPages("rangepress", { { canvas = ns.SettingsPageCanvas("Range Vision") } })
end
local rows = ns.rangePlaceRows
Check(rows ~= nil, "the page made")
local function Click(b) b:GetScript("OnClick")(b) end
ns.rangePlaceOpen("Plate", "when")
local values, out = {}, nil
for _, pill in ipairs(ns.rangePlaceWhens.Plate or {}) do
	values[#values + 1] = pill.whenValue
	if pill.whenValue == "pressout" then out = pill end
end
Check(table.concat(values, ",") == "out,in,arrive,leave,pressout,pressin", "Nameplate's When: four by distance, two on a press")
Click(out)
Check(ns.db.rangePlaceWhenPlate == "pressout" and not ns.rangePlacePopup:IsShown(), "Press out clicked: picked, closed")
rows.Plate.when:Refresh()
rows.Plate.range:Refresh()
Check(rows.Plate.when:GetText() == "Press out" and rows.Plate.range:GetText() == "Any attack",
	("its row: %s, %s"):format(tostring(rows.Plate.when:GetText()), tostring(rows.Plate.range:GetText())))
ns.rangePlaceOpen("Plate", "range")
local press = ns.rangePlacePresses.Plate
Check(press ~= nil and ns.rangePlaceSpells.Plate == nil, "its Range opens the attacks, not the spell strip")
press:Refresh()
local shown = {}
for _, b in ipairs(press.buttons) do if b:IsShown() then shown[#shown + 1] = b.entry.name .. ":" .. tostring(b.tag:GetText() or "") end end
Check(table.concat(shown, ", ") == "Fireball:, Frostbolt:2, Fire Blast:, Rake:s-E", "the bars' attacks, each with its key (" .. table.concat(shown, ", ") .. ")")
local function Button(text) for _, b in ipairs(press.buttons) do if b.entry.name == text then return b end end end
Click(Button("Rake"))
Click(Button("Fireball"))
rows.Plate.range:Refresh()
Check(ns.rangePlacePopup:IsShown() and ns.db.rangePlacePressPlateMAGE == "1822,133" and rows.Plate.range:GetText() == "Rake +1",
	"two attacks clicked: the list left open, the cell says " .. tostring(rows.Plate.range:GetText()))
Click(press.groups[2])
Check(ns.db.rangePlacePressPlateMAGE == "ranged" and not ns.rangePlacePopup:IsShown(), "Ranged attacks clicked: picked, closed")

-- Attacks inside macros (q41fd: a druid's Claw and Rake weren't listed): each
-- one its /cast lines name, with the macro's key; heals and items left out.
do
	local byName = { Claw = 1082, Moonfire = 8921, Rejuvenation = 774, Rake = 1822 }
	MORE[1082], MORE[8921] = { "Claw", 5 }, { "Moonfire", 30 }
	local infoById = C_Spell.GetSpellInfo
	C_Spell.GetSpellInfo = function(id)
		if type(id) == "string" then return byName[id] and { name = id, spellID = byName[id] } or nil end
		return infoById(id)
	end
	local bodies = { [3] = "#showtooltip [stance:3] Claw; Moonfire\n/cast [mod:shift, @player] Rejuvenation; [help] Rejuvenation; "
		.. "[stance:3, harm] Claw(Rank 2); [harm] Moonfire\n/use Linen Bandage\n/say Rake" }
	-- (Macro 5: another by that name, none of the button's spells in it; 6: its
	-- spell, another name: neither on a button.)
	bodies[5], bodies[6] = "/cast Frostbolt", "/cast [stance:3] Claw; Arcane Explosion"
	GetMacroInfo = function(id) if bodies[id] then return id == 6 and "Other" or " ", 1, bodies[id] end end
	GetActionText = function() return " " end
	local plain, sub = GetActionInfo, nil
	GetActionInfo = function(slot)
		if slot == 4 then return "macro", sub and 1082 or 3, sub end
		return plain(slot)
	end
	local keyWas = GetBindingKey
	GetBindingKey = function(command) return command == "ACTIONBUTTON4" and "E" or keyWas(command) end
	wow.Fire("SPELLS_CHANGED")
	local function Listed()
		ns.rangePlaceOpen("Plate", "range")
		press:Refresh()
		local said = {}
		for _, b in ipairs(press.buttons) do if b:IsShown() then said[#said + 1] = b.entry.name .. ":" .. tostring(b.tag:GetText() or "") end end
		ns.rangePlaceClose()
		return table.concat(said, ", ")
	end
	local got = Listed()
	Check(got == "Fireball:, Frostbolt:2, Fire Blast:, Moonfire:E, Rake:s-E, Claw:E", "a macro's attacks listed with its key (" .. got .. ")")
	sub = "spell" -- (a client giving the macro's spell, not its number)
	got = Listed()
	Check(got == "Fireball:, Frostbolt:2, Fire Blast:, Moonfire:E, Rake:s-E, Claw:E",
		"the game giving the form's spell (Forever, qdd10): its macro found, the other form's attack too, no other macro's (" .. got .. ")")
	GetActionInfo, GetBindingKey = plain, keyWas
end

-- The popup by the screen's right edge (q41fd's shot: past the window): the
-- game pushes it back on screen as it's placed, and answers that place.
do
	local p, anchor = ns.rangePlacePopup, rows.Plate.when
	local window = { GetLeft = function() return 1000 end, GetRight = function() return 1900 end, GetBottom = function() return 100 end,
		GetEffectiveScale = function() return 1 end }
	local windowOf, SCREEN = ns.OptionsWindowOf, 2000
	ns.OptionsWindowOf = function() return window end
	anchor.GetLeft, anchor.GetBottom = function() return 1700 end, function() return 600 end
	anchor.GetEffectiveScale, p.GetEffectiveScale = function() return 1 end, function() return 1 end
	local x = 0
	p.SetPoint = function(_, _, _, _, dx) x = dx end
	p.GetWidth, p.GetHeight = function() return 540 end, function() return 74 end
	p.GetRight = function() return math.min(SCREEN, 1700 + x + 540) end
	p.GetLeft = function(self) return self:GetRight() - 540 end
	p.GetBottom = function() return 524 end
	ns.rangePlaceOpen("Plate", "when")
	Check(1700 + x + 540 == 1896, ("at the screen's edge the popup ends inside the window (%s, its edge 1896)"):format(tostring(1700 + x + 540)))
	ns.rangePlaceClose()
	ns.OptionsWindowOf = windowOf
	for _, key in ipairs({ "GetLeft", "GetBottom", "GetEffectiveScale" }) do anchor[key] = nil end
	for _, key in ipairs({ "SetPoint", "GetWidth", "GetHeight", "GetRight", "GetLeft", "GetBottom", "GetEffectiveScale" }) do p[key] = nil end
end
ns.db.rangePlaceWhenPlate = "out"
rows.Plate.range:Refresh()
Check(rows.Plate.range:GetText() == "Frostbolt", "back on While out: the Range as it was (" .. tostring(rows.Plate.range:GetText()) .. ")")
ns.rangePlaceOpen("Plate", "range")
Check(ns.rangePlaceSpells.Plate ~= nil, "and its Range opens the spell strip again")
ns.rangePlaceClose()

-- The preview: pressed too far, then in, as the walk goes.
local preview = ns.MakeRangeVisionPreview(UIParent, function(key) return ns.db[key] end)
if preview then
	ns.db.rangePlaceWhenPlate, ns.db.rangePlaceWhenYou = "pressout", "pressin"
	if preview.Refresh then preview:Refresh() end
	preview:ReadLooks()
	preview:Seek(0.8)
	Check(preview.whenOf.Plate.show and not preview.whenOf.You.show, "the preview at 0.8 s: Press out up, Press in not")
	preview:Seek(3.5)
	Check(not preview.whenOf.Plate.show, "at 3.5 s: gone")
	preview:Seek(5.2)
	Check(preview.whenOf.You.show and not preview.whenOf.Plate.show, "at 5.2 s: Press in up, Press out not")
end
env.Done("rangepress")
-- luacheck: pop

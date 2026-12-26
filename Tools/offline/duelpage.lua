-- Duel Vision's page (Visions/DuelPage.lua, 2026-12-25) in the Menu Lab's window: three rows, every old setting still
-- here, each control changes only its own, the Nameplates page's line only while it's off, and the picture by the real
-- duel's rules (Effects.lua's ns.MakeDuelPlates), still and played, with nothing running once it's still.
--   python -I Tools/offline/many.py --clients duelpage
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/duelpage-" .. client .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more ~= nil and " (" .. tostring(more) .. ")" or "")) end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, kit, L = ns.GetDB(), ns.lowHealthKit, ns.L
	local warned = #wow.warnings
	local function Fresh()
		db.visionsAll, db.duelPlates, db.handlePlates = true, true, true
		db.duelCC, db.duelInstants, db.duelInstantNames, db.duelHideOthers = true, true, false, true
		kit.Refresh()
	end
	Fresh()
	ns.OpenOptions("Duel Vision")
	Flush(SettingsPanel, 0.6)
	local P = ns.cardPages and ns.cardPages["Duel Vision"]
	Check(P and P.pictureFrame:IsVisible(), "the page opens on its picture")
	if not P then return end
	local plates, rows = P.plates, {}
	for _, row in ipairs(P.cards[1].lines) do rows[row.label] = row end
	local function Shown()
		local n = 0
		for _, row in ipairs(P.cards[1].lines) do if row:IsShown() then n = n + 1 end end
		return n
	end
	Check(#P.cards == 1 and Shown() == 3, "one card, three rows", Shown())
	for _, key in ipairs({ "duelCC", "duelInstants", "duelHideOthers" }) do
		Check(P.controls[key] ~= nil and ns.DEFAULTS[key] ~= nil, "on the page: " .. key)
	end

	-- Each control changes its own setting, and only that.
	local KEYS = { "duelPlates", "handlePlates", "duelCC", "duelInstants", "duelInstantNames", "duelHideOthers" }
	local function Now()
		local said = {}
		for i, key in ipairs(KEYS) do said[i] = db[key] and "1" or "0" end
		return table.concat(said)
	end
	Fresh()
	Check(Now() == "111101", "as set", Now())
	P.controls.duelCC:Click()
	Check(Now() == "110101", "Crowd control: off alone", Now())
	Fresh()
	P.controls.duelHideOthers:Click()
	Check(Now() == "111100", "Hide other duels: off alone", Now())
	Fresh()
	local pick = {}
	for _, button in ipairs(P.controls.duelInstants.buttons) do pick[button.value] = button end
	pick.names:Click()
	Check(Now() == "111111", "Icons and names: both on", Now())
	pick.off:Click()
	Check(Now() == "111011", "Off: the names' choice kept", Now())
	pick.icons:Click()
	Check(Now() == "111101", "Icons: no names", Now())

	-- (A player's own old mix, instants off with names on: reads Off, and opening the page writes nothing.)
	db.duelInstants, db.duelInstantNames = false, true
	kit.Refresh()
	Check(Now() == "111011", "an old mix kept as it was", Now())
	Check(P.controls.duelInstants.settingKey == "duelInstants", "its id for /cine find")
	Fresh()

	-- The Nameplates page off: its line, and its switch puts it on.
	db.handlePlates = false
	kit.Refresh()
	Check(Shown() == 4 and rows[L["Nameplates page"]]:IsShown(), "Nameplates off: its line shows")
	Check(plates:IsShown(), "Nameplates off, as on a new install: the picture still shows what it does")
	P.controls.handlePlates:Click()
	Check(db.handlePlates == true and Shown() == 3 and plates:IsShown(), "its switch turns it on, and the line goes")

	-- The picture still: every part at once.
	Fresh()
	db.duelInstantNames = true
	kit.Refresh()
	local s1, _, cc1, n1, name1, a1 = plates:Plate(1)
	local s2, _, cc2, n2 = plates:Plate(2)
	local s3, t3 = plates:Plate(3)
	local s4, t4 = plates:Plate(4)
	Check(s1 == "class" and s2 == "class" and cc1 and math.abs(cc1 - 2) < 0.01 and not cc2, "still: one held, 2 sec left", cc1)
	Check(n1 == 2 and n2 == 2 and name1 and a1 == 1, "still: instants on both, named", n1 .. "/" .. n2)
	Check(s4 == "won" and t4 == L["Won"] and s3 == "lost" and t3 == L["Lost"], "still: the far duel won and lost")
	db.duelCC, db.duelInstants = false, false
	kit.Refresh()
	_, _, cc1, n1, name1 = plates:Plate(1)
	Check(not cc1 and n1 == 0 and not name1, "both off: neither on the picture")
	Fresh()
	_, _, _, n1, name1 = plates:Plate(1)
	Check(n1 == 2 and not name1, "Icons: no name")

	-- Played: the real one's rules.
	db.duelInstantNames = true
	plates.Draw(1, false)
	s1, _, cc1 = plates:Plate(1)
	Check(s1 == "class" and plates:Plate(4) == "class" and not cc1, "1 s: both duels going, no one held")
	plates.Draw(7.5, false)
	_, _, cc1, n1 = plates:Plate(1)
	_, _, _, n2 = plates:Plate(2)
	Check(not cc1 and n1 == 1 and n2 == 2, "7.5 s: let go; an instant gone after its 4.5 s", n1 .. "/" .. n2)
	plates.Draw(9, false)
	local t1, t2
	s1, t1, cc1, n1 = plates:Plate(1)
	s2, t2, _, n2 = plates:Plate(2)
	Check(s1 == "won" and t1 == L["Won"] and s2 == "lost" and t2 == L["Lost"] and not cc1 and n1 + n2 == 0,
		"over: Won and Lost, nothing else")
	plates.Draw(9, true)
	s2, t2 = plates:Plate(2)
	Check(s2 == "fled" and t2 == L["Fled"] and plates:Plate(3) == "lost", "fled: the near duel's loser alone")
	plates.Draw(11.5, false)
	Check(select(6, plates:Plate(1)) == 1 and select(6, plates:Plate(3)) < 1, "11.5 s: the far duel gone first")
	plates.Draw(plates.Seconds(), false)
	Check(select(6, plates:Plate(1)) == 0, "its end: faded out")
	local over = 0
	for t = 0, plates.Seconds(), 0.05 do
		plates.Draw(t)
		local left, right = plates.plates[1], plates.plates[2]
		for _, slot in ipairs(left.slots) do
			if slot:IsShown() and slot:GetRight() and right.badge:GetLeft() and slot:GetRight() > right.badge:GetLeft() then
				over = over + 1
			end
		end
	end
	Check(over == 0, "the left one's instants never reach the right one's badge", over)
	plates.Draw(nil)
	Check(select(3, plates:Plate(1)) and select(6, plates:Plate(1)) == 1, "still again after a play")

	-- The page off: the place alone, and no row does anything.
	db.duelPlates = false
	kit.Refresh()
	Check(not plates:IsShown(), "page off: no plates")
	local was = Now()
	for _, key in ipairs({ "duelCC", "duelHideOthers" }) do P.controls[key]:Click() end
	Check(Now() == was, "page off: its switches do nothing", Now())
	Check(not P.pictureFrame.Playing(), "nothing runs")
	Fresh()

	collectgarbage() collectgarbage("stop")
	local before, clock = collectgarbage("count"), os.clock()
	for i = 1, 600 do plates.Draw(i / 50) end
	print(("cost: %.3f ms and %.2f KB a frame while it plays (offline)"):format((os.clock() - clock) / 0.6,
		(collectgarbage("count") - before) / 600))
	collectgarbage("restart")
	for i = warned + 1, #wow.warnings do Check(false, "a warning", wow.warnings[i]) end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=duel vision")
os.remove(out)
print(fails == 0 and ("PASS duelpage: %d checks"):format(tried) or ("FAIL duelpage: %d of %d"):format(fails, tried))
if fails > 0 or tried == 0 then os.exit(1) end

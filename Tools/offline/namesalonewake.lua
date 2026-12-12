-- "Show names" pressed in CineMode, on the replay bench with the addon's real
-- tick: the plates are switched on soon after, with the settings window left
-- open and with it closed at once (run q4ea1, 2026-12-12: nothing taken hold
-- of in the 4 s between the press and CineMode going off):
--   python -I Tools/offline/run.py Tools/offline/namesalonewake.lua < /dev/null
local SCENARIO = "Tools/sim/scenarios/calibrate-still-forever.lua"
local Bench = dofile("Tools/sim/bench.lua")
local scenario = dofile(SCENARIO)
local bench = Bench.New({ client = "forever", fps = 30, frameMap = Bench.FrameMap(scenario, "forever"),
	plateMap = scenario.plateMap })
local ns = bench.ns
bench:Play(scenario)
local function Quiet(seconds) for _ = 1, seconds * 30 do bench:Step(1 / 30) end end
local P, fails = bench.state.player, 0
if P.combat then P.combat = false bench:Fire("PLAYER_REGEN_ENABLED") end
local function Check(name, ok, more)
	if not ok then fails = fails + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, more and (" (" .. more .. ")") or ""))
end
local db = ns.db
if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
Quiet(20)

for _, stays in ipairs({ true, false }) do
	local how = stays and "window left open" or "window closed at once"
	db.handlePlates, db.handleNames, db.namesAlone = false, true, false
	db.nameAlwaysAllNames, db.nameAlwaysYourTarget = true, true
	ns.BumpSettings()
	Quiet(20)
	Check(how .. ": CineMode on, held back", ns.lastCinematic and not ns.plates.alone,
		("cine %s alone %s"):format(tostring(ns.lastCinematic), tostring(ns.plates.alone)))
	local canvas = {}
	ns.shownSettingsCanvases[canvas] = true
	Quiet(5)
	if ns.namesHeldNote == nil and ns.MakeLazyPages then ns.MakeLazyPages("names alone wake") end
	local press = ns.namesHeldNote and ns.namesHeldNote.button:GetScript("OnClick")
	Check(how .. ": the button is there", press ~= nil)
	if press then press(ns.namesHeldNote.button) end
	if not stays then
		ns.shownSettingsCanvases[canvas] = nil
		ns.BumpSettings() -- (as the page's OnHide does)
	end
	local took
	for i = 1, 150 do
		bench:Step(1 / 30)
		if ns.plates.alone and db.savedCVars.nameplateShowAll ~= nil then took = i / 30 break end
	end
	Check(how .. ": plates on within 1.2 s", took ~= nil and took <= 1.2, took and ("%.2f s"):format(took) or "never in 5 s")
	ns.shownSettingsCanvases[canvas] = nil
end
print(fails == 0 and "ALL PASS" or fails .. " FAIL")

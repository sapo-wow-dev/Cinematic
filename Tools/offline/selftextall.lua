-- /cine debug selftextall check (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selftextall.lua < /dev/null
-- The combat text catalog (Dev/SelfTextCatalog.lua, a kit test since
-- 2026-11-29) on a stand-in of the game's CombatText: the kit starts it,
-- every "Text on Me" setting goes on and CineMode off, a message's kind, info
-- shape, color and hit are put together, a color with no event is "no
-- event", a kind not on the list is NEW, first ones get a screenshot, the box
-- counts and says what to try, Finish writes the summary and puts everything
-- back, a /reload mid-run writes it too and the kit puts the settings back at
-- the next login, and a second run keeps the first run's kinds.
-- luacheck: push ignore 111 112 113 121 122 212 213
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
GetTime = function() return now end
local timers, tickers = {}, {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local cvars = { enableFloatingCombatText = "1", floatingCombatTextAuras_v2 = "0", floatingCombatTextCombatState_v2 = "0",
	floatingCombatTextEnergyGains_v2 = "1" }
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
hooksecurefunc = function(obj, name, fn)
	if type(obj) == "string" then obj, name, fn = _G, obj, name end
	local old = obj[name]
	obj[name] = function(...)
		local a, b, c, d = old(...)
		fn(...)
		return a, b, c, d
	end
end
local shots = 0
Screenshot = function() shots = shots + 1 end
-- (Secret values: a table marked as such.)
local SECRET = {}
local function S(v) local t = { v = v } SECRET[t] = true return t end
issecretvalue = function(v) return SECRET[v] == true end
local info = {}
C_CombatText = { GetCurrentEventInfo = function() return unpack(info) end }
local cine = true
ns.IsCineModeOn = function() return cine end
_G.Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox = function() end
ns.PadTestBoxHide = function() end
UnitClass = function() return "Warrior", "WARRIOR" end

local ct = CreateFrame("Frame")
_G.CombatText = ct
local text = ct:CreateFontString()
text._color = { 1, 1, 1 }
text.SetTextColor = function(self, r, g, b) self._color = { r, g, b } end
text.GetTextColor = function(self) return unpack(self._color) end
-- luacheck: pop

local function Tick(seconds)
	for _ = 1, math.floor((seconds or 0.1) / 0.1 + 0.5) do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				t.fn(t)
			end
		end
	end
end
-- (A run that turns CineMode off waits 1.5 s before its first step, for your
-- game settings to come back, Dev/TestKit.lua since 48cec31c: passed here.)
do
	local Run = ns.TestKitRun
	ns.TestKitRun = function(...)
		local was, started = cine, Run(...)
		if was and not cine then Tick(1.6) end
		return started
	end
end
local function Has(want)
	for _, line in ipairs(CinematicDB.selfTextAllLog or {}) do if line:find(want, 1, true) then return line end end
end
-- The last box line (its counts, as they changed).
local function Box()
	local last = ""
	for _, line in ipairs(CinematicDB.selfTextAllLog or {}) do
		local box = line:match("box: (.*)$")
		if box then last = box end
	end
	return last
end
local function Click(label)
	local run = ns.TestKit.Running()
	local button = run and run.buttons and run.buttons[label]
	if button then button:GetScript("OnClick")(button, "LeftButton") end
	Tick(0.5)
	return button ~= nil
end
local function Start()
	ns.TestKitRun("selftextall")
	Tick(0.5)
end
-- A message as the game sends it: its event, its hit on you, its text
-- drawn in a color (none: not drawn), what else came in that instant.
local function Message(kind, values, action, color, power)
	info = values or {}
	if action then wow.Fire("UNIT_COMBAT", "player", action, "", S(12), 1) end
	if power then wow.Fire("UNIT_POWER_UPDATE", "player", power) end
	if kind then wow.Fire("COMBAT_TEXT_UPDATE", kind) end
	if color then
		text:SetTextColor(color[1], color[2], color[3])
		text:SetText(S("-12"))
	end
	Tick(0.5)
end

Check("a kit test, the old command gone", ns.TestKit.Has("selftextall") ~= nil and ns.SelfTextCatalog == nil)

-- (The first probe's log, as run 1 left it.)
CinematicDB.selfTextLog = { "15:02:40 3.3   COMBAT_TEXT_UPDATE ENERGIZE | info secret, secret, nil, nil, nil, nil, nil",
	"15:02:46 9.0   COMBAT_TEXT_UPDATE DAMAGE | info secret, nil, nil, nil, nil, nil, nil" }
Start()
Check("first probe's kinds taken in", Has("from the first probe's log: ENERGIZE DAMAGE") ~= nil)
Check("their shape", CinematicDB.selfTextCatalog.ENERGIZE.shapes["secret ?, secret ?"] == true)
Check("groups seen before logged", Has("groups seen before 2 of 12") ~= nil)
Check("box skips groups already had", Box():find("Try next: Spells on you", 1, true) ~= nil, Box())
Check("box: groups left", Box():find("still none: Missed you", 1, true) ~= nil, Box())
Check("a Finish button", Click("Finish"))
CinematicDB.selfTextCatalog.ENERGIZE, CinematicDB.selfTextCatalog.DAMAGE = nil, nil
CinematicDB.selfTextLog = nil
CinematicDB.selfTextCatalog = {}
shots = 0
Start()
Check("CineMode off", cine == false)
Check("Text on Me settings on", cvars.floatingCombatTextAuras_v2 == "1" and cvars.floatingCombatTextCombatState_v2 == "1")
Check("a missing setting left alone", cvars.floatingCombatTextHonorGains_v2 == nil)
Check("turned-on list logged", Has("turned on for the run: floatingCombatTextAuras_v2 floatingCombatTextCombatState_v2") ~= nil)
Check("box: first hint is hits", Box():find("Hits on you: let a mob hit you", 1, true) ~= nil, Box())
Message("DAMAGE", { S(12) }, "WOUND", { 1, 0.1, 0.1 })
Check("DAMAGE put together", Has("DAMAGE #1: info secret table | drawn yes, color 1.00 0.10 0.10 | your hit WOUND  | with nothing") ~= nil)
Tick(0.3)
Check("first one screenshot", shots == 1, shots)
Message("DAMAGE", { S(9) }, "WOUND", { 1, 0.1, 0.1 })
Check("second one: no new screenshot", shots == 1, shots)
Message("SPELL_AURA_START", { S("Ice Barrier"), nil, 5 }, nil, { 1, 1, 0 })
Check("aura shape, trailing nils trimmed", Has("SPELL_AURA_START #1: info secret table, nil, plain number 5.00 | drawn yes, color 1.00 1.00 0.00 | your hit none") ~= nil)
Message(nil, nil, nil, { 1, 0.1, 0.1 })
Check("color with no event", Has("no event #1: info - | drawn yes, color 1.00 0.10 0.10") ~= nil)
Message("SHINY_NEW_THING", {}, nil, nil)
Check("event with nothing drawn", Has("SHINY_NEW_THING #1: info nil | drawn NO, color -") ~= nil)
Message("ENERGIZE", { S(1), S("COMBO_POINTS") }, nil, { 1, 1, 0 }, "COMBO_POINTS")
Check("power type with it", Has("ENERGIZE #1: info secret table, secret table | drawn yes, color 1.00 1.00 0.00 | your hit none | with power COMBO_POINTS") ~= nil)
wow.Fire("PLAYER_REGEN_ENABLED")
text:SetTextColor(0.1, 1, 0.1)
text:SetText(S("-Combat"))
Tick(0.5)
Check("no-event text with fight end", Has("no event #2: info - | drawn yes, color 0.10 1.00 0.10 | your hit none | with fight end") ~= nil)
Check("new kind flagged", Has("NEW kind: SHINY_NEW_THING") ~= nil)
Check("box counts", Box():find("+1 new", 1, true) ~= nil, Box())
Message("DAMAGE_CRIT", { S(30) }, "WOUND", { 1, 0.1, 0.1 })
Message("SPLIT_DAMAGE", { S(3) })
Check("box moves on to the next group", Box():find("Try next: Spells on you", 1, true) ~= nil, Box())
Check("box counts groups", Box():find("4 of 12 groups", 1, true) ~= nil, Box())
Click("Finish")
Check("summary: missing listed", Has("Spells on you: missing SPELL_DAMAGE, SPELL_DAMAGE_CRIT, PERIODIC_DAMAGE, DAMAGE_SHIELD") ~= nil)
Check("summary: seen with its look", Has("DAMAGE x2 [info secret table | drawn 2 yes 0 no | color 1.00 0.10 0.10 | hit WOUND  | with none]") ~= nil)
Check("summary: group marks", Has("[done] Hits on you") ~= nil and Has("[NONE] Heals") ~= nil)
Check("summary: group total", Has("seen 4 of 12 groups, 6 of") ~= nil)
Check("summary: new", Has("NEW SHINY_NEW_THING x1") ~= nil)
local done = Has("DONE: ")
Check("DONE, the counts' PASS", done and done:find("1 pass, 0 fail", 1, true) ~= nil and Has("PASS collect: catalog: 4 of 12 groups, 6 of") ~= nil, done)
Check("settings put back", cvars.floatingCombatTextAuras_v2 == "0" and cvars.floatingCombatTextCombatState_v2 == "0"
	and cvars.floatingCombatTextEnergyGains_v2 == "1")
Check("CineMode put back", cine == true)
Check("nothing errored", not Has("error: ") and not Has("Lua error"))
Message("HEAL", { S(5) }, "HEAL", { 0.1, 1, 0.1 })
Check("nothing recorded after", CinematicDB.selfTextCatalog.HEAL == nil)
Check("the kit's undo cleared at the end", CinematicDB.selfTextAllUndo == nil)

-- Ended by a /reload: the summary written, the settings back at the next login.
Start()
Check("changes kept as it starts", CinematicDB.selfTextAllUndo and CinematicDB.selfTextAllUndo.extra
	and CinematicDB.selfTextAllUndo.extra["cvar:floatingCombatTextAuras_v2"] == "0")
wow.Fire("PLAYER_LOGOUT")
Check("logout: ended", Has("ended: a /reload or logout") ~= nil and Has("=== summary") ~= nil)
ns.TestKit.Running().stopped = true -- (the reload)
-- (The next login's put back for a run cut off: the kit's own, as its login
-- handler calls it. A whole second login sets off the rest of the addon's
-- stand-in timers.)
local said = ns.TestKit.PutBack("selftextall")
Check("login: settings put back", cvars.floatingCombatTextAuras_v2 == "0" and CinematicDB.selfTextAllUndo == nil
	and tostring(said):find("Text on Me settings put back", 1, true) ~= nil, said)

-- Stop mid-run: the summary, then everything back.
cine = true
Start()
Check("Stop button", Click("Stop"))
Check("stopped: summary and put back", Has("ended: the run stopped") ~= nil and Has("STOPPED: ") ~= nil
	and cvars.floatingCombatTextAuras_v2 == "0" and cine == true)

-- A second run keeps the first's kinds.
Start()
Check("second run starts with them", Has("kinds seen before 6 of") ~= nil)
Click("Finish")

for _, warning in ipairs(wow.warnings) do
	if warning:find("SelfText", 1, true) then Check("load: " .. warning, false) end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end

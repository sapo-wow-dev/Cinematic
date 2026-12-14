-- /cine debug petname hidden, through the kit on the stand-in (offline):
--   python -I Tools/offline/run.py Tools/offline/petnamehidden.lua < /dev/null
-- The seven ways read and shot, the UI hidden for six of them, and
-- everything put back: at its end, and stopped with the UI hidden.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
local now, timers, tickers = 100, {}, {}
GetTime = function() return now end
C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
C_Timer.NewTicker = function(every, fn)
	local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
	tickers[#tickers + 1] = t
	return t
end
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
	end
end
local cine = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine end
ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
SetUIVisibility = function(on) UIParent:SetShown(on) end
local inWorld = 0
SetInWorldUIVisibility = function() inWorld = inWorld + 1 end
C_NamePlate.GetNamePlates = function() return {} end
local shots, hidden = 0, 0
Screenshot = function()
	shots = shots + 1
	if not UIParent:IsShown() then hidden = hidden + 1 end
end
local NAMES = { "UnitNameFriendlyPetName", "UnitNameEnemyPetName", "UnitNameNonCombatCreatureName",
	"nameplateShowFriendlyPlayerPets", "nameplateShowEnemyPets" }
local store = {}
GetCVar = function(name) return store[name] or "0" end
SetCVar = function(name, value) store[name] = tostring(value) return true end
C_CVar = C_CVar or {}
C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar
local function Values()
	local list = {}
	for _, name in ipairs(NAMES) do list[#list + 1] = name .. "=" .. tostring(GetCVar(name)) end
	return table.concat(list, " ")
end
for _, name in ipairs(NAMES) do SetCVar(name, "1") end
SetCVar("UnitNameFriendlyPetName", "0")
local before = Values()
local function Has(pattern)
	for _, line in ipairs(CinematicDB.petNameLog or {}) do if line:find(pattern) then return line end end
end
local function Ready()
	local run = ns.TestKit.Running()
	if run and run.waiting then run.waiting.answer("button", "Ready") end
end

ns.HandleSlash("debug petname hidden")
Advance(3)
Check("it waits for Ready", ns.TestKit.Running() and ns.TestKit.Running().waiting ~= nil and shots == 0)
Ready()
Advance(80)
Check("DONE: 2 pass", Has("DONE: 2 pass, 0 fail, 0 skip") ~= nil, Has("DONE: ") or (CinematicDB.petNameLog or {})[#(CinematicDB.petNameLog or {})])
Check("7 shots, 6 with the UI hidden", shots == 7 and hidden == 6, shots .. "/" .. hidden)
Check("in-world UI turned off once", inWorld == 1, inWorld)
Check("way 4: pet plates off", (Has("^.-4 CineMode on.-: UI shown") or ""):find("nameplateShowFriendlyPlayerPets=0", 1, true) ~= nil)
Check("way 6: pet names on", (Has("^.-6 CineMode off.-: UI shown") or ""):find("UnitNameFriendlyPetName=1", 1, true) ~= nil)
Check("way 7: pet names off", (Has("^.-7 CineMode off.-: UI shown") or ""):find("UnitNameEnemyPetName=0", 1, true) ~= nil)
Check("the UI back", UIParent:IsShown() == true)
Check("game settings back", Values() == before, Values())
Check("CineMode back on", cine == true)

ns.HandleSlash("debug petname hidden")
Advance(3)
Ready()
Advance(24)
Check("stopped mid-way: the UI is hidden then", not UIParent:IsShown())
ns.HandleSlash("debug petname hidden")
Check("a stop: UI, settings, CineMode back", UIParent:IsShown() and Values() == before and cine == true, Values())
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

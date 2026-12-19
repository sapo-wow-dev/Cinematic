-- Name Style's "Class colors for friendly names" switch (the game's own Use Class Color for Names),
-- Names frame, Name tab (2026-12-18, Tools/names-rework-plan.md "Color by"):
--   python -I Tools/offline/run.py Tools/offline/namegameclass.lua [forever|retail] < /dev/null
-- Shown only where Color by can be The game's and is; changing it asks first (ns.AskGameSetting)
-- and sets the game's cvar only on Accept, never in a fight; Cancel changes nothing.

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local Studio = ns.Studio

local fails, passes = 0, 0
local function Check(name, ok, detail)
	if ok then passes = passes + 1 return end
	fails = fails + 1
	print(("FAIL %s%s"):format(name, detail and (": " .. tostring(detail)) or ""))
end

local f = Studio and Studio.frames and Studio.frames.names
Check("the Names frame exists", f ~= nil)
local prop
for _, part in ipairs(f and f.parts or {}) do
	for _, group in ipairs(part.groups or {}) do
		for _, p in ipairs(group.props or {}) do
			if p.label == "Class colors for friendly names" then prop = p end
		end
	end
end
Check("the switch is on the Name tab", prop ~= nil)
if not prop then print("namegameclass: stopped") os.exit(1) end

-- What it shows on: kinds whose Color by can be The game's, while it is.
local db = ns.db
local function Shown(row) return prop.shown(db, row) end
db.plateNameColour = "game"
Check("Default, Color by The game's: shown", Shown("all") == true)
db.plateNameColour = true
Check("Default, Color by How they see you: hidden", Shown("all") == false)
db.plateNameColour = "class"
Check("Default, Color by Class: hidden", Shown("all") == false)
db.plateNameColour = "game"
Check("Hostile NPCs: hidden", Shown("HostileNPCs") == false)
Check("Friendly players, Color by The game's: shown", Shown("Friends") == true)
db.plateNameColour = nil

-- The change: asked first, the cvar set on Accept only.
local asked, applied
ns.AskGameSetting = function(text, apply) asked, applied = text, apply end
local cvar = { nameplateUseClassColorForFriendlyPlayerUnitNames = "0" }
_G.GetCVar = function(name) return cvar[name] end
_G.SetCVar = function(name, value) cvar[name] = value end
local fight = false
_G.InCombatLockdown = function() return fight end
local field = prop.key
Check("it has a field", type(field) == "table" and field.set ~= nil)
local before = cvar.nameplateUseClassColorForFriendlyPlayerUnitNames
field.set(true)
Check("asks before changing", asked ~= nil and asked:find("on, in the game's own options", 1, true) ~= nil, asked)
Check("nothing set before Accept", cvar.nameplateUseClassColorForFriendlyPlayerUnitNames == before)
applied()
Check("set on Accept", cvar.nameplateUseClassColorForFriendlyPlayerUnitNames == "1", cvar.nameplateUseClassColorForFriendlyPlayerUnitNames)

-- Cancel: nothing applied (the dialog never calls apply).
asked, applied = nil, nil
cvar.nameplateUseClassColorForFriendlyPlayerUnitNames = "0"
ns.GameClassNames = function() return false end
field.set(true)
Check("asks again", asked ~= nil)
Check("Cancel leaves it", cvar.nameplateUseClassColorForFriendlyPlayerUnitNames == "0")

-- In a fight: Accept sets nothing.
fight = true
applied()
Check("in a fight nothing is set", cvar.nameplateUseClassColorForFriendlyPlayerUnitNames == "0")
fight = false

-- Already as asked: no dialog.
asked = nil
ns.GameClassNames = function() return true end
field.set(true)
Check("no question when it's already on", asked == nil)

print(("namegameclass %s: %d passed, %d failed"):format(client, passes, fails))
if fails == 0 then print("ALL PASSED") end -- (the release run's judge reads this end line)
os.exit(fails == 0 and 0 or 1)

-- The Scripts page's Macro button (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/scriptmacro.lua <forever|retail>
-- A camera script's macro (ns.CameraScriptMacro): made once with
-- "/cine script toggle <id>", found again by its name and words, the id as the
-- name when another macro has the name, none in a fight, a full list says so.
-- Picked up for a bar (ns.PickupCameraScriptMacro). And /cine script toggle:
-- starts the script, stops it when it's the one playing. PASS or FAIL.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(ns.CameraScriptMacro and ns.PickupCameraScriptMacro and ns.CameraScriptCommand and ns.AddCameraScript,
	"the macro functions and the command are there")
if not (ns.CameraScriptMacro and ns.AddCameraScript) then return print("1 FAILED") end

-- A fake macro list: name -> { icon, body }, by index.
local macros, order = {}, {}
GetMacroIndexByName = function(name) return macros[name] and macros[name].index or 0 end
GetMacroInfo = function(index)
	local m = order[index]
	return m and m.name, m and m.icon, m and m.body
end
local slots = 120
CreateMacro = function(name, icon, body)
	if #order >= slots then error("full") end
	local m = { name = name, icon = icon, body = body, index = #order + 1 }
	macros[name], order[#order + 1] = m, m
	return m.index
end
local held
PickupMacro = function(name) held = name end
local fight = false
InCombatLockdown = function() return fight end

local mine = ns.AddCameraScript(nil, "Stargazing")
Check(mine ~= nil and mine.id ~= nil, "a script of mine to use")
local name, why = ns.CameraScriptMacro(mine.id)
Check(name == "Cam Stargazing" and macros[name] ~= nil, "a macro is made, named for it", name or why)
Check(macros[name].body == "/cine script toggle " .. mine.id, "its words: toggle by id", macros[name].body)
Check(macros[name].icon == "INV_Misc_Spyglass_03", "its icon", macros[name].icon)
Check(#name <= 16, "its name fits 16 letters", name)

local again = ns.CameraScriptMacro(mine.id)
Check(again == name and #order == 1, "asked again: the same one, none more made", #order)

-- A long name is cut to 16 letters.
local long = ns.AddCameraScript(nil, "Stargazing over the sea at night")
local longName = ns.CameraScriptMacro(long.id)
Check(longName and #longName <= 16 and macros[longName] ~= nil, "a long name is cut to fit", longName)

-- Another macro with the name (not ours): the id is the name instead.
CreateMacro("Cam Mine", "X", "/dance")
local other = ns.AddCameraScript(nil, "Mine")
local otherName = ns.CameraScriptMacro(other.id)
Check(otherName == "Cam " .. other.id and macros[otherName].body == "/cine script toggle " .. other.id,
	"another macro has the name: the id is the name", otherName)
Check(macros["Cam Mine"].body == "/dance", "that other macro is left alone")

-- A built-in script has one too.
local builtIn = ns.CameraScriptMacro("cozy")
Check(builtIn == "Cam Cozy" or (builtIn and builtIn:find("^Cam ")), "a built-in camera's macro", builtIn)

-- Not in a fight, none for an unknown script, a full list says so.
fight = true
local count = #order
local made, whyNot = ns.CameraScriptMacro(ns.AddCameraScript(nil, "Fight one").id)
Check(made == false and #order == count, "none made in a fight", whyNot)
held = nil
local picked
picked, whyNot = ns.PickupCameraScriptMacro(mine.id)
Check(picked == false and held == nil, "none picked up in a fight", whyNot)
fight = false
made, whyNot = ns.CameraScriptMacro("nope")
Check(made == false and whyNot ~= nil, "an unknown script has none", whyNot)
slots = #order
made, whyNot = ns.CameraScriptMacro(ns.AddCameraScript(nil, "Full list").id)
Check(made == false and whyNot == "no free macro slot", "a full macro list says so", whyNot)
slots = 120

-- Picked up for a bar: made first (or found), then on the cursor.
held = nil
picked = ns.PickupCameraScriptMacro(mine.id)
Check(picked == true and held == name, "dragged: its macro is on the cursor", held)

-- /cine script toggle: starts it, then stops it.
local playing, plays, stops = nil, 0, 0
ns.PlayingCameraScript = function() return playing end
ns.PlayCameraScript = function(script) plays = plays + 1 playing = script return true end
ns.StopCameraScript = function() stops = stops + 1 playing = nil return true end
ns.Print = function() end
ns.CameraScriptCommand("toggle " .. mine.id)
Check(plays == 1 and playing and playing.id == mine.id, "toggle: starts it", plays)
ns.CameraScriptCommand("toggle " .. mine.id)
Check(stops == 1 and playing == nil, "toggle again: stops it", stops)
ns.CameraScriptCommand("toggle " .. mine.id)
ns.CameraScriptCommand("toggle " .. other.id)
Check(plays == 3 and stops == 1 and playing.id == other.id, "toggle another while one plays: that one starts", plays)
ns.CameraScriptCommand("play " .. other.id)
Check(plays == 4 and stops == 1, "play still starts it again, as before", plays)
ns.CameraScriptCommand("toggle stargazing")
Check(playing.id == mine.id, "toggle takes the name too, any case")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))

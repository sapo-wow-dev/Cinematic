-- Range Vision's key (audit 2026-12-12), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/rangenotes.lua [forever|retail]
-- It turns Range Vision on and off, and ships. (Why a look can't show, on its tile: Tools/offline/rangepage.lua.)
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check = env.ns, env.Check
local function Seen(file, words)
	local f = assert(io.open(file, "rb"))
	local text = f:read("*a")
	f:close()
	return text:find(words, 1, true)
end
ns.db.handleRangeHint = true
Cinematic_ToggleVision("range")
Check(ns.db.handleRangeHint == false, "its key: off")
Cinematic_ToggleVision("range")
Check(ns.db.handleRangeHint == true, "and on again")
Check(rawget(_G, "BINDING_NAME_CINEMATIC_VISION_RANGE") == "Toggle Range Vision", "its name in the game's Key Bindings")
Check(Seen("Bindings.xml", '"CINEMATIC_VISION_RANGE" category') and not Seen("Bindings.xml", "<!--@do-not-package@-->"),
	"Bindings.xml: its key ships")
env.Done("rangenotes")

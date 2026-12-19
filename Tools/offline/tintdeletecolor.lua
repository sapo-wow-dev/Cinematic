-- Deleting a tint of yours that is the Color tint puts the Color tint back to the built-in one, off
-- The audit of 2026-12-19: ns.DeleteMyTint reset tintPreset and the zone presets but not tintColor, so a
-- deleted tint left the Color tint on with a key that no longer exists (no tile lit, nothing drawn).
--   python -I Tools/offline/run.py Tools/offline/tintdeletecolor.lua [forever|retail] < /dev/null

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.ReportError = function() end

local failed = 0
local function Check(ok, text)
	if ok then print("PASS " .. text) else failed = failed + 1 print("FAIL " .. text) end
end

local db = ns.GetDB()
Check(type(db) == "table", "the settings table is there")
if type(db) ~= "table" then os.exit(1) end

db.myTints = { { key = "mine1", name = "Mine" }, { key = "mine2", name = "Other" } }
db.tintColor, db.tintColorOn, db.tintPreset = "mine1", true, "mine1"
ns.DeleteMyTint("mine1")
Check(#db.myTints == 1 and db.myTints[1].key == "mine2", "the tint is gone from the list, the other kept")
Check(db.tintColor == ns.DEFAULTS.tintColor, "the Color tint is the built-in one again (" .. tostring(db.tintColor) .. ")")
Check(db.tintColorOn == false, "the Color tint is off, as it starts")
Check(db.tintPreset ~= "mine1", "the main look is not the deleted tint")

-- Deleting a tint that is not the Color tint leaves the Color tint alone.
db.tintColor, db.tintColorOn = "mine2", true
db.myTints[#db.myTints + 1] = { key = "mine3", name = "Third" }
ns.DeleteMyTint("mine3")
Check(db.tintColor == "mine2" and db.tintColorOn == true, "another tint's delete leaves the Color tint on its own")

if failed > 0 then os.exit(1) end

-- Reset on a built-in profile the player saved over (B245): it asks which, their last save or the original. Original lets the
-- save go (the pages' Reset too), kept among the backups; Cancel and a fight change nothing; every other profile asks as before.
--   python -I Tools/offline/run.py Tools/offline/resetoriginal.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails, checks = 0, 0
local function Check(ok, what)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. what) end
end
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)
local asked
ns.ShowPopup = function(which, a, _, data) asked = which return nil, a, data end
local POPUPS = StaticPopupDialogs
local KEY = "hiddenAlpha"
local function Count(name) return #((ns.db.profileBackups or {})[name] or {}) end
for _, name in ipairs({ "Balanced", "Subtle", "Auto-Hide UI" }) do
	Check(ns.SetProfile(name), name .. ": switched to")
	local db = ns.db
	local base = ns.ProfileBase(name)[KEY]
	local saved, later = base == 0.4 and 0.45 or 0.4, base == 0.6 and 0.65 or 0.6
	-- Not saved over: the question it always had.
	ns.AskResetProfile()
	Check(asked == "CINEMATIC_PROFILE_RESET", name .. ": not saved over, asks " .. tostring(asked))
	-- Saved over, then changed again.
	db[KEY] = saved
	ns.SaveProfilePoint(name)
	db[KEY] = later
	ns.AskResetProfile()
	Check(asked == "CINEMATIC_PROFILE_RESET_ORIGINAL", name .. ": saved over, asks " .. tostring(asked))
	local ask = POPUPS[asked] or {}
	Check(ask.button1 and ask.button2 == CANCEL and ask.button3 and ask.OnAccept and ask.OnAlt and not ask.OnCancel,
		name .. ": two answers and a Cancel that does nothing")
	-- In a fight: nothing let go.
	local blocked, before = ns.ProfileSwitchBlocked, Count(name)
	ns.ProfileSwitchBlocked = function() return true end
	if ask.OnAlt then ask.OnAlt() end
	ns.ProfileSwitchBlocked = blocked
	Check(ns.HasResetPoint(name) and db[KEY] == later and Count(name) == before, name .. ": in a fight nothing changes")
	-- Last save.
	if ask.OnAccept then ask.OnAccept() end
	Check(db[KEY] == saved, ("%s: Last save gives %s, not %s"):format(name, tostring(db[KEY]), tostring(saved)))
	Check(ns.HasResetPoint(name), name .. ": Last save keeps the save")
	-- Original.
	db[KEY] = later
	if ask.OnAlt then ask.OnAlt() end
	Check(db[KEY] == base, ("%s: Original gives %s, not %s"):format(name, tostring(db[KEY]), tostring(base)))
	Check(not ns.HasResetPoint(name), name .. ": Original lets the save go")
	Check(ns.ResetBase(name)[KEY] == base, name .. ": the pages' Reset goes to the original too")
	Check(not ns.ProfileChanged(), name .. ": not (changed) any more")
	local kept, left = {}, (ns.db.profileBackups or {})[name] or {}
	for _, backup in ipairs(left) do kept[backup.settings[KEY] == nil and "default" or backup.settings[KEY]] = backup.why end
	Check(kept[saved] ~= nil, name .. ": the save is among the backups")
	Check(kept[later] ~= nil, name .. ": what it was just before is among the backups")
	ns.AskResetProfile()
	Check(asked == "CINEMATIC_PROFILE_RESET", name .. ": the old question again after")
end
-- One of your own: as before, saved or not.
Check(ns.NewProfile("Mine"), "a profile of your own")
ns.AskResetProfile()
Check(asked == "CINEMATIC_PROFILE_RESET", "yours, never saved: asks " .. tostring(asked))
ns.db[KEY] = 0.35
ns.SaveProfilePoint("Mine")
ns.AskResetProfile()
Check(asked == "CINEMATIC_PROFILE_RESET_POINT", "yours, saved: asks " .. tostring(asked))
ns.ResetProfile(true)
Check(ns.HasResetPoint("Mine") and ns.db[KEY] == 0.35, "yours: there's no original, its save stays")
print(("resetoriginal %s: %d checks, %s"):format(client, checks, fails == 0 and "all passed" or fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

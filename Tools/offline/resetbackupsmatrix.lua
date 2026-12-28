-- Reset on a built-in profile saved over, by how many backups are kept (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-28-reset-original-one-backup.md, B258):
--   python -I Tools/offline/run.py Tools/offline/resetbackupsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/resetbackupsmatrix.lua forever --base <ref>
-- Kept 1, 2 or 10; Reset to the last save or to the original; changed since that save or not; then nothing more, the next
-- login's trim, or another backup. Each cell: what's among the backups, newest first (save: the save let go; now: what was
-- on just before; new: the one after). The rule: Original leaves both behind however few are kept, till a newer one comes;
-- everything else keeps the number set.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local timers = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
end)
-- luacheck: pop
ns.SwitchProfileLayout = function() end
local KEY, NAME = "hiddenAlpha", "Balanced"
local SAVED, NOW, NEW = 0.45, 0.65, 0.85
local WORD = { [SAVED] = "save", [NOW] = "now", [NEW] = "new" }
assert(ns.SetProfile(NAME))
-- (The login's own trim: the backups' daily look, found by the frame that runs it.)
local function Login()
	timers = {}
	for _, handler in ipairs(ns.resetBackupsLogin) do handler() end
	for _, fn in ipairs(timers) do
		if debug.getinfo(fn, "S").source:find("Backups.lua", 1, true) then fn() end
	end
end
ns.resetBackupsLogin = {}
do
	local frame = EnumerateFrames and EnumerateFrames()
	local seen = {}
	local function Look(each)
		local fn = each and each.GetScript and each:GetScript("OnEvent")
		if fn and not seen[fn] and debug.getinfo(fn, "S").source:find("Backups.lua", 1, true) then
			seen[fn] = true
			ns.resetBackupsLogin[#ns.resetBackupsLogin + 1] = fn
		end
	end
	while frame do Look(frame) frame = EnumerateFrames(frame) end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "reset-backups",
	fixed = { client = client },
	dims = {
		{ "kept", { "1", "2", "10" } },
		{ "to", { "original", "last" } },
		{ "since", { "changed", "same" } },
		{ "then", { "nothing", "login", "another" } },
	},
	cell = function(c)
		local db = ns.db
		db.profileBackups, db.profileBackupsKeep = {}, tonumber(c.kept)
		ns.ForgetResetPoint(NAME)
		db[KEY] = SAVED
		ns.SaveResetPoint(NAME)
		db.profileBackups = {}
		if c.since == "changed" then db[KEY] = NOW end
		assert(ns.ResetProfile(c.to == "original"))
		db = ns.db
		if c["then"] == "login" then
			if #ns.resetBackupsLogin == 0 then return "no login frame found" end
			Login()
		elseif c["then"] == "another" then
			db[KEY] = NEW
			ns.BackupProfile(NAME, "reset")
		end
		local out = {}
		for i, backup in ipairs(db.profileBackups[NAME] or {}) do out[i] = WORD[backup.settings[KEY]] or tostring(backup.settings[KEY]) end
		return #out > 0 and table.concat(out, " ") or "none"
	end,
	pins = {
		{ "to=original since=changed", "now save" },
		{ "to=original since=same", "save" },
		{ "to=last since=changed", "now" },
		{ "to=last since=same", "save" },
		{ "to=original since=changed then=another", "new now save" },
		{ "to=original since=same then=another", "new save" },
		{ "to=last since=changed then=another", "new now" },
		{ "to=last since=same then=another", "new save" },
		{ "kept=2 to=original since=changed then=another", "new now" },
		{ "kept=1 then=another", "new" },
		{ "kept=1 to=original since=changed then=another", "new" },
		{ "kept=1 to=original since=same then=another", "new" },
	},
})

-- Shoulder Cam's row with Always ticked, an existing player updating (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-03-shoulder-always-keep.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderalwaysmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderalwaysmatrix.lua forever --base <ref>
-- The saved settings as an older version left them: the row's Always ticked
-- or not, its rule one of the row's defaults (old: before 2026-11-17, mid:
-- 2026-11-17 to 12-03, new: since), the player's own, or cleared. The
-- once-only updates run (ns.RunMigrations, every other one already done).
-- Seen: whether the row's Always counts (ns.AlwaysTickOn: the Shoulder Cam
-- everywhere) and the rule left.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local KEY = "shoulder:cam"
local RULES = {
	old = "not indoors and not instance and not mounted",
	mid = "(not indoors and not mounted) or instance",
	new = "not indoors or instance",
	own = "not city",
	cleared = "",
}
local NAMES = {}
for name, rule in pairs(RULES) do NAMES[rule] = name end
local db = ns.db
Matrix.Run({
	name = "shoulder-always",
	fixed = { client = client },
	dims = {
		{ "always", { "on", "off" } },
		{ "rule", { "old", "mid", "new", "own", "cleared" } },
	},
	cell = function(c)
		ns.newInstall = false
		db.shoulderAlwaysKeepV1 = nil
		db.shoulderCamAlways = c.always == "on"
		db.frameRules[KEY] = RULES[c.rule]
		ns.RunMigrations()
		local rule = db.frameRules[KEY]
		return ("always=%s rule=%s"):format(ns.AlwaysTickOn(KEY) and "counts" or "no",
			NAMES[rule] or tostring(rule))
	end,
	pins = {
		-- (Always ticked: it counts, the Shoulder Cam everywhere, as before the
		-- rule replaced it. A default rule is cleared; the player's own stays,
		-- and then replaces Always as on every row.)
		{ "always=on", "always=counts rule=cleared" },
		{ "always=on rule=own", "always=no rule=own" },
		-- (Not ticked: the rule decides, left as it is.)
		{ "always=off rule=old", "always=no rule=old" },
		{ "always=off rule=mid", "always=no rule=mid" },
		{ "always=off rule=new", "always=no rule=new" },
		{ "always=off rule=own", "always=no rule=own" },
		{ "always=off rule=cleared", "always=no rule=cleared" },
	},
})

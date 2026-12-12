-- HealKit's holder added by hand before its support came (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-12-healkit-anchor-carried.md):
--   python -I Tools/offline/run.py Tools/offline/healkitanchormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/healkitanchormatrix.lua forever --base <ref>
-- HealKitAnchor (/cine add) holds HealKit's party, raid, target and target's
-- target frames, so adding it faded them all. It holds the Party frames row's
-- frames since 418885cb, so it's dropped at login, and its target and target's
-- target came back up for good: their new rows start on Always.
-- Each cell, after a login: whether the target, target's target and focus rows
-- fade, and the target row's In combat tick.
-- added: the holder added, added and then kept up (Always), or not.
-- default: the Addons page's Default row on Always or not. seen: HealKit's rows
-- met at an earlier login or not, or no addon ever noted (first). tick: the
-- holder's own In combat. installed: HealKit there or not.
-- The rule: added and fading, its two rows fade on, with its ticks; once only,
-- and never over a row met before. Everything else as it was.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
ns.BuildManagedList = function() end
local installed = true
local Installed = ns.AddOnInstalled
ns.AddOnInstalled = function(addon) -- luacheck: ignore 122
	if addon == "HealKit" then return installed end
	return Installed(addon)
end
local KEYS = { "healkitTarget", "healkitTot", "healkitFocus" }
local OTHERS = {}
for _, known in ipairs(ns.ADDON_FRAMES) do OTHERS[known.key] = true end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "healkit-anchor",
	fixed = { client = client },
	dims = {
		{ "added", { "fading", "keptup", "no" } },
		{ "default", { "always", "fades" } },
		{ "seen", { "new", "before", "first" } },
		{ "tick", { "on", "off" } },
		{ "installed", { "yes", "no" } },
	},
	cell = function(c)
		installed = c.installed == "yes"
		db.extraFrames = c.added ~= "no" and { HealKitAnchor = true } or {}
		db.ignoredFrames = c.added == "keptup" and { HealKitAnchor = true } or {}
		db.addonDefaultAlways = c.default == "always"
		db.addonsSeen = nil
		if c.seen ~= "first" then
			db.addonsSeen = {}
			for key in pairs(OTHERS) do db.addonsSeen[key] = c.seen == "before" or not key:find("^healkit") or nil end
		end
		for _, key in ipairs(KEYS) do
			db.addonFrames[key] = nil
			if c.seen == "before" then db.addonFrames[key] = false end -- (on Always)
			for _, list in ipairs({ "combatShow", "calmShow", "enemyShow", "friendlyShow", "frameRules" }) do
				if db[list] then db[list]["addon:" .. key] = nil end
			end
		end
		db.combatShow["extradefault"] = false
		db.combatShow["extra:HealKitAnchor"] = c.tick == "on"
		ns.BumpSettings()
		-- (A login, twice: the second changes nothing.)
		for _ = 1, 2 do
			ns.PruneBuiltInExtras()
			ns.DefaultNewAddons()
		end
		ns.BumpSettings()
		local function Word(key) return ns.IsAddonFramesOn(key) and "fades" or "up" end
		return ("target=%s tot=%s focus=%s combat=%s"):format(Word("healkitTarget"), Word("healkitTot"),
			Word("healkitFocus"), ns.IsCombatShowOn("addon:healkitTarget") and "on" or "off")
	end,
	pins = {
		-- (Not there yet, or no addon ever noted: the row's own defaults.)
		{ "", "target=fades tot=fades focus=fades combat=on" },
		-- (Met before: left as they were.)
		{ "seen=before", "target=up tot=up focus=up combat=on" },
		-- (New: the Default row's settings, its In combat unticked here.)
		{ "seen=new installed=yes default=always", "target=up tot=up focus=up combat=off" },
		{ "seen=new installed=yes default=fades", "target=fades tot=fades focus=fades combat=off" },
		-- (The holder added: its two rows fade on, with its ticks. Focus isn't in it.)
		{ "added=fading seen=new installed=yes default=always tick=on", "target=fades tot=fades focus=up combat=on" },
		{ "added=fading seen=new installed=yes default=always tick=off", "target=fades tot=fades focus=up combat=off" },
		{ "added=fading seen=new installed=yes default=fades tick=on", "target=fades tot=fades focus=fades combat=on" },
		{ "added=fading seen=first installed=yes tick=off", "target=fades tot=fades focus=fades combat=off" },
	},
})

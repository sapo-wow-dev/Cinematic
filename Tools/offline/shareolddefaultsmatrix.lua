-- A shared profile code and 2026-12-09's new defaults (Smart Style's rows, the
-- Icons tab's rows, the Discovered and Zone cards), every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-share-old-defaults.md):
--   python -I Tools/offline/run.py Tools/offline/shareolddefaultsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shareolddefaultsmatrix.lua forever --base <ref>
-- A code made before (no defaultsSince) or now, holding one setting of each
-- group (its maker's pick, the other value than their default) or leaving it
-- out (equal to its maker's default then). Each cell: the imported profile's
-- value (the code's, else the defaults it's added on).
-- The rule (the checkup 2026-12-09): a code imports as its maker had it. Left
-- out of an old code = the old default (target arrow on, enemy class icons on,
-- Discovered card off); left out of a new one = the new default.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local KEYS = { smart = "targetArrowShow", icons = "plateIconAlwaysClassEnemy", cards = "cardDiscoverOn" }
-- (Their defaults before 2026-12-09 and now.)
local OLD = { smart = true, icons = true, cards = false }
local NEW = { smart = false, icons = false, cards = true }

Matrix.Run({
	name = "share-old-defaults",
	fixed = { client = client },
	dims = {
		{ "made", { "before", "now" } },
		{ "group", { "smart", "icons", "cards", "names" } },
		{ "code", { "out", "picked" } },
	},
	cell = function(c)
		if c.group == "names" then
			-- (A Normal NPC row's name: an old code's had none, "" kept so; a
			-- new one's left out goes by SMART_ROW_NAMES, Fade non elite.)
			local settings = { styleFont = "x" }
			if c.code == "picked" then settings.markNames = { npc = "Mine" } end
			local read = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M",
				npcWord = "target", defaultsSince = c.made == "now" and 20261209 or nil, settings = settings }))
			if not read then return "not read" end
			local names = read.settings.markNames
			local name = ns.MarkRowOwnName({ markNames = names }, "npc")
			local want = c.code == "picked" and "Mine" or c.made == "now" and "Fade non elite" or "none"
			return (name or "none") == want and "as made" or ("not as made: npc's name " .. tostring(name))
		end
		local key = KEYS[c.group]
		local settings = { styleFont = "x" } -- (one other setting: a code's never empty)
		local base = NEW[c.group]
		if c.made == "before" then base = OLD[c.group] end
		if c.code == "picked" then settings[key] = not base end
		local read, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M",
			npcWord = "target", defaultsSince = c.made == "now" and 20261209 or nil, settings = settings }))
		if not read then return "not read: " .. tostring(why) end
		local value = read.settings[key]
		if value == nil then value = ns.DEFAULTS[key] end
		-- (The maker's: their default left out, or their pick.)
		local want = base
		if c.code == "picked" then want = not base end
		return value == want and "as made" or ("not as made: " .. key .. "=" .. tostring(value))
	end,
	pins = {
		{ "", "as made" },
	},
})
-- luacheck: pop

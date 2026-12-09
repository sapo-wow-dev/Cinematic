-- Which choice of the bars slot shows as picked (gold) on the Profiles tab's
-- Customize (Profiles/Profiles.lua's ns.SlotPartMatches), every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-bars-match-groups.md):
--   python -I Tools/offline/run.py Tools/offline/barsmatchmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/barsmatchmatrix.lua forever --base <ref>
-- A choice is put on (ns.ApplyPart), its hover groups then left as they are,
-- set to a copy of the default groups, or edited (one member gone); then each
-- choice is asked whether it matches. Each cell: match or no.
-- The rule (the checkup 2026-12-09): the hover groups count, whole, as the
-- game shows them (nil = the default groups, ns.GetHoverGroups): a choice
-- matches only if its groups are the ones in use. Edited groups match none
-- (the card shows Custom).
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
ns.SwitchProfileLayout = nil -- (no Edit Mode layouts on the stand-in: as partvalues.lua)

local function Copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = Copy(v) end
	return out
end

local RETAIL = client == "retail" and "standard" or "split"
local NAMES = { always = "always", classic = "grouped", retail = RETAIL, cdm = "pure" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "bars-match",
	fixed = { client = client },
	dims = {
		{ "put", { "always", "classic", "retail", "cdm" } },
		{ "groups", { "as-put", "default-copy", "edited" } },
		{ "asked", { "always", "classic", "retail", "cdm" } },
	},
	cell = function(c)
		local ok, err = pcall(ns.ApplyPart, "bars", NAMES[c.put])
		if not ok then return "error " .. tostring(err) end
		if c.groups == "default-copy" then
			db.hoverGroups = Copy(ns.HOVER_GROUPS_DEFAULT)
		elseif c.groups == "edited" then
			local groups = Copy(ns.GetHoverGroups())
			local members = groups[1] and groups[1].members
			if members then table.remove(members) end
			db.hoverGroups = groups
		end
		local matches
		ok, matches = pcall(ns.SlotPartMatches, "bars", NAMES[c.asked])
		if not ok then return "error " .. tostring(matches) end
		return matches and "match" or "no"
	end,
	-- (The groups each choice puts on: Retail group the 17 of its own, and on
	-- retail Cooldown Manager too; the rest none, so the default groups.)
	pins = {
		{ "groups=as-put", "no" },
		{ "groups=default-copy", "no" },
		{ "groups=edited", "no" }, -- (edited: no choice's, the card says Custom)
		-- Put on and left: that choice.
		{ "groups=as-put put=always asked=always", "match" },
		{ "groups=as-put put=classic asked=classic", "match" },
		{ "groups=as-put put=retail asked=retail", "match" },
		{ "groups=as-put put=cdm asked=cdm", "match" },
		-- The default groups (a copy): the choices that put none on and are otherwise the same.
		{ "groups=default-copy put=always asked=always", "match" },
		{ "groups=default-copy put=classic asked=classic", "match" },
		{ "client=forever groups=default-copy put=cdm asked=cdm", "match" },
		-- (Retail: Retail group is Classic group's settings with its own groups.)
		{ "client=retail groups=default-copy put=retail asked=classic", "match" },
	},
})

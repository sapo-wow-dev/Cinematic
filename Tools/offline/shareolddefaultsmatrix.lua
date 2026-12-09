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
-- left: a part left out of the importer's copy (Visions: no Discovered or Zone
-- card setting; a stand-in, those two defaults taken away for the cell): a
-- setting it hasn't is "not here", and only the code's own settings it can't
-- take count as skipped (the import's "from a newer Cinematic" line), never
-- ones the update filled in (audit 2026-12-09,
-- Tools/audits/2026-12-09-share-left-out-part.md).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local Matrix = dofile("Tools/offline/matrix.lua")
local KEYS = { smart = "targetArrowShow", icons = "plateIconAlwaysClassEnemy", cards = "cardDiscoverOn",
	selftext = "selfTextSide" }
-- (Their defaults before 2026-12-09 and now. Text on You's Side: Free, now
-- Over you, 53e3ccfd; its maker's pick, Split. Fix card
-- Tools/audits/2026-12-09-self-text-old-defaults.md.)
local OLD = { smart = true, icons = true, cards = false, selftext = "free" }
local NEW = { smart = false, icons = false, cards = true, selftext = "over" }
local PICK = { selftext = "split" }
-- (What the part left out takes away from ns.DEFAULTS.)
local PART_KEYS = { visions = { "cardDiscoverOn", "storyZoneCard" },
	style = { "selfTextSide", "selfTextMotion", "selfTextMerge" } }

-- (How many of the code's settings the import says it skips.)
local function Skipped(read)
	return read.skipped > 0 and ("; " .. read.skipped .. " skipped") or ""
end

local function Read(c, settings)
	return ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M",
		npcWord = "target", defaultsSince = c.made == "now" and 20261209 or nil, settings = settings }))
end

local function Cell(c)
	if c.group == "names" then
		-- (A Normal NPC row's name: an old code's had none, "" kept so; a
		-- new one's left out goes by SMART_ROW_NAMES, Fade non elite.)
		local settings = { styleFont = "x" }
		if c.code == "picked" then settings.markNames = { npc = "Mine" } end
		local read = Read(c, settings)
		if not read then return "not read" end
		local names = read.settings.markNames
		local name = ns.MarkRowOwnName({ markNames = names }, "npc")
		local want = c.code == "picked" and "Mine" or c.made == "now" and "Fade non elite" or "none"
		return ((name or "none") == want and "as made" or ("not as made: npc's name " .. tostring(name)))
			.. Skipped(read)
	end
	local key = KEYS[c.group]
	local settings = { styleFont = "x" } -- (one other setting: a code's never empty)
	local base = NEW[c.group]
	if c.made == "before" then base = OLD[c.group] end
	local pick = PICK[c.group]
	if pick == nil then pick = not base end
	if c.code == "picked" then settings[key] = pick end
	local read, why = Read(c, settings)
	if not read then return "not read: " .. tostring(why) end
	if ns.DEFAULTS[key] == nil then
		return (read.settings[key] == nil and "not here" or ("taken: " .. key)) .. Skipped(read)
	end
	local value = read.settings[key]
	if value == nil then value = ns.DEFAULTS[key] end
	-- (The maker's: their default left out, or their pick.)
	local want = base
	if c.code == "picked" then want = pick end
	return (value == want and "as made" or ("not as made: " .. key .. "=" .. tostring(value))) .. Skipped(read)
end

Matrix.Run({
	name = "share-old-defaults",
	fixed = { client = client },
	dims = {
		{ "made", { "before", "now" } },
		{ "group", { "smart", "icons", "cards", "names", "selftext" } },
		{ "code", { "out", "picked" } },
		{ "left", { "none", "visions", "style" } },
	},
	cell = function(c)
		local gone = {}
		for _, key in ipairs(PART_KEYS[c.left] or {}) do
			gone[key], ns.DEFAULTS[key] = ns.DEFAULTS[key], nil
		end
		local ok, outcome = pcall(Cell, c)
		for key, value in pairs(gone) do ns.DEFAULTS[key] = value end
		if not ok then error(outcome, 0) end
		return outcome
	end,
	pins = {
		{ "", "as made" },
		-- (Visions left out: no Discovered card setting here; the maker's pick
		-- of it is the one setting skipped, the update fills in none.)
		{ "left=visions group=cards", "not here" },
		{ "left=visions group=cards code=picked", "not here; 1 skipped" },
		-- (Style left out: no Text on You setting here, the same.)
		{ "left=style group=selftext", "not here" },
		{ "left=style group=selftext code=picked", "not here; 1 skipped" },
	},
})
-- luacheck: pop

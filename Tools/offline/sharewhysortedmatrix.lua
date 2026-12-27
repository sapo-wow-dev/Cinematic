-- A shared profile code from v2.1.74 or before with the /cine why window's Sort by status in it, a setting gone since
-- (B220; the audit kit's matrix, fix card Tools/audits/2026-12-27-share-why-sorted.md):
--   python -I Tools/offline/run.py Tools/offline/sharewhysortedmatrix.lua [forever|retail] < /dev/null
-- sorted: what the code has of it. other: a setting this version knows, or one it doesn't (a newer version's) beside it.
-- Each cell: the settings it would import, and how many it says it skips.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "share-why-sorted",
	fixed = { client = client },
	dims = { { "sorted", { "out", "on", "off" } }, { "other", { "known", "newer" } }, { "since", { "old", "now" } } },
	cell = function(c)
		local settings = { styleFont = "x" }
		if c.sorted ~= "out" then settings.whySorted = c.sorted == "on" end
		if c.other == "newer" then settings.aSettingFromLater = true end
		local read, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
			defaultsSince = c.since == "old" and 20270110 or 20991231, settings = settings }))
		if not read then return "not read: " .. tostring(why) end
		return ("%s; %d skipped"):format(read.settings.whySorted == nil and "without it" or "with it", read.skipped)
	end,
	pins = { { "", "without it; 0 skipped" }, { "other=newer", "without it; 1 skipped" } },
})

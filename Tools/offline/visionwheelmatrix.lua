-- The Vision Wheel, gone since v2.1.79, in saves and shared codes from before (B285, B289; the audit kit's matrix, fix
-- card Tools/audits/2026-12-28-vision-wheel-left.md):
--   python -I Tools/offline/run.py Tools/offline/visionwheelmatrix.lua [forever|retail] < /dev/null
-- vision: its switch, as saved. other: another wheel's. place: the live settings brought over, a code from v2.1.78, or
-- one from today that still has it (as any switch this version doesn't know: skipped).
-- Each cell: whether Wheels reads on, and how many settings an import says it skips.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
local SAVED = { on = true, off = false }
Matrix.Run({
	name = "vision-wheel-left",
	fixed = { client = client },
	dims = { { "place", { "live", "oldcode", "newcode" } }, { "vision", { "on", "off", "unsaved" } }, { "other", { "on", "off", "unsaved" } } },
	cell = function(c)
		local store, skipped = { wheelVisionOn = SAVED[c.vision], wheelMarkerOn = SAVED[c.other] }, 0
		if c.place == "live" then
			ns.QolPageForOld(store)
		else
			local read, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M",
				npcWord = "target", defaultsSince = c.place == "oldcode" and 20270124 or 20991231, settings = store }))
			if not read then return "not read: " .. tostring(why) end
			store, skipped = read.settings, read.skipped
		end
		return ("Wheels %s; %d skipped"):format(store.wheelsOn and "on" or "off", skipped)
	end,
	pins = {
		{ "", "Wheels off; 0 skipped" },
		{ "place=live other=on", "Wheels on; 0 skipped" },
		{ "place=oldcode other=on", "Wheels on; 0 skipped" },
		{ "place=newcode vision=on", "Wheels off; 1 skipped" },
		{ "place=newcode vision=off", "Wheels off; 1 skipped" },
	},
})

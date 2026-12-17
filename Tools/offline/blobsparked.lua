-- The faded minimap's quest blob setters (B75; ledger Tools/tests/quest-area-reveal.md, runs q8438 to q821f):
--   python -I Tools/offline/run.py Tools/offline/blobsparked.lua [forever|retail] < /dev/null
-- Any write of SetQuestBlobOutsideAlpha takes the areas of quests you have not super tracked on WoW Forever
-- until a /reload, so UI/NodeSweep.lua's real ns.SetMinimapBlobsHidden(hidden, parked) writes the 12 setters
-- only where the map is not parked off screen (a protected map in a fight) and on retail (not tested there),
-- and puts the values back only if it wrote them. Each cell: the setter writes after the sequence.
-- luacheck: push ignore 111 112 113 121 122 212
local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local writes, last = 0, nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	for _, kind in ipairs({ "Quest", "Task", "Arch" }) do
		for _, part in ipairs({ "InsideAlpha", "OutsideAlpha", "RingAlpha", "RingScalar" }) do
			w.Methods["Set" .. kind .. "Blob" .. part] = function(_, value) writes, last = writes + 1, value end
		end
	end
end)
local function Reset()
	ns.SetMinimapBlobsHidden(false)
	writes, last = 0, nil
end
Matrix.Run({
	name = "blobs-parked",
	fixed = { client = client },
	dims = {
		{ "parked", { "yes", "no" } },
		{ "then", { "hidden", "shown", "hidden-shown-twice", "unparked-while-hidden" } },
	},
	cell = function(c)
		Reset()
		local parked = c.parked == "yes"
		ns.SetMinimapBlobsHidden(true, parked)
		if c["then"] ~= "hidden" then ns.SetMinimapBlobsHidden(false, parked) end
		if c["then"] == "hidden-shown-twice" then
			ns.SetMinimapBlobsHidden(true, parked)
			ns.SetMinimapBlobsHidden(false, parked)
		end
		if c["then"] == "unparked-while-hidden" then
			-- (Hidden parked, shown unparked: nothing was written to put back.)
			Reset()
			ns.SetMinimapBlobsHidden(true, true)
			ns.SetMinimapBlobsHidden(false, false)
		end
		return ("%d writes, last %s"):format(writes, tostring(last))
	end,
	pins = client == "retail" and {
		-- (Retail: always written, 12 to hide and 12 back.)
		{ "", "24 writes, last 1" }, { "then=hidden", "12 writes, last 0" },
		{ "then=hidden-shown-twice", "48 writes, last 1" },
	} or {
		-- (Forever: parked, none; not parked, 12 to hide and 12 back.)
		{ "", "0 writes, last nil" }, { "parked=no then=hidden", "12 writes, last 0" },
		{ "parked=no then=shown", "24 writes, last 1" }, { "parked=no then=hidden-shown-twice", "48 writes, last 1" },
	},
})
-- luacheck: pop

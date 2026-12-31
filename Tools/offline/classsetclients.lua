-- The Style page's sets (Style/Class/StyleBuilder.lua) by client: there on WoW Forever and Retail, not on the older Classic ones,
-- whose frames can't wear a class (the audit kit's cells; card Tools/audits/2026-12-31-class-card-older-clients.md):
--   python -I Tools/offline/run.py Tools/offline/classsetclients.lua < /dev/null
-- (The stand-in knows only forever and retail: the older clients are Forever's with their own number.)
-- luacheck: push ignore 111 112 113 121 122
local Kit = dofile("Tools/offline/checkkit.lua")
local ran = dofile("Tools/offline/matrix.lua").Run({
	name = "class-card-clients",
	dims = { { "client", { 16001, 120100, 11508, 11509, 20506, 38000, 40402, 50504 } } },
	cell = function(c)
		local clock = Kit.Clock()
		CinematicDB, CinematicCharDB = nil, nil
		local ns = dofile("Tools/offline/load.lua")(c.client == 120100 and "retail" or "forever", "Cinematic.toc", function(...)
			clock.Install(...)
			GetBuildInfo = function() return "0", "0", "", c.client end
		end)
		if not (ns.stylePage and ns.stylePage.kit) then return "no Style page" end
		return ns.stylePage.sets and "The game's, Class and Basic" or "the strip of themes"
	end,
	pins = { { "", "the strip of themes" }, { "client=16001", "The game's, Class and Basic" }, { "client=120100", "The game's, Class and Basic" } },
})
Kit.Is("nothing off", ran.fails or 0, 0)
Kit.Done()
-- luacheck: pop

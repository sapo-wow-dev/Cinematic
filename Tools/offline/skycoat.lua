-- Skycoat's support (Support/Skycoat.lua): with its player part on, the player frame never takes a secret
-- alpha, or Skycoat can't read it and draws no weather on it (a report, 2027-01-02).
--   python -I Tools/offline/run.py Tools/offline/skycoat.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122
local load = dofile("Tools/offline/load.lua")
local Kit = dofile("Tools/offline/checkkit.lua")
for _, case in ipairs({
	{ "not installed", nil, false, nil },
	{ "a fresh install, no saved table", nil, true, true },
	{ "on", { enabled = true, player = true }, true, true },
	{ "turned off", { enabled = false, player = true }, true, nil },
	{ "its player part off", { enabled = true, player = false }, true, nil },
}) do
	rawset(_G, "SkycoatDB", case[2])
	local ns, wow = load("forever", "Cinematic.toc")
	if case[3] then wow.Fire("ADDON_LOADED", "Skycoat") end
	Kit.Is(case[1] .. ": the player frame kept readable", ns.NO_SECRET_ALPHA.PlayerFrame, case[4])
	if case[4] then
		-- (the rule's own answer, for the entry the fade asks about)
		Kit.Is(case[1] .. ": no secret curve for it", ns.ThresholdSecret("portraitWhenNotFull", { name = "PlayerFrame", frame = PlayerFrame }), false)
		Kit.Is(case[1] .. ": listed as supported", ns.IsSupportedAddon("Skycoat") and true, true)
	end
end
Kit.Done()
-- luacheck: pop

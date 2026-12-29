-- The dot between two pieces of a line (ns.DOT): the game's Russian font has no "·" and draws a box (B310, 2026-12-29:
-- the Flight departure card), so Russian has a bullet, every other language the dot:
--   python -I Tools/offline/run.py Tools/offline/russiandot.lua [forever|retail] < /dev/null
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local CASES = {
	{ "Cinematic in Russian", "ruRU", "enUS", " • " },
	{ "a Russian game, Cinematic in English", "enUS", "ruRU", " • " },
	{ "a Russian game", nil, "ruRU", " • " },
	{ "English", "enUS", "enUS", " · " },
	{ "German", "deDE", "enUS", " · " },
	{ "a Chinese game, Cinematic in English", "enUS", "zhCN", " · " },
	{ "Chinese (its font has no bullet)", "zhCN", "enUS", " · " },
}
for _, case in ipairs(CASES) do
	local name, language, game, dot = unpack(case, 1, 4)
	local chinese = language == "zhCN" or game == "zhCN"
	local ns = dofile("Tools/offline/load.lua")(client, nil, function()
		rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true, language = language })
		rawset(_G, "GetLocale", function() return game end)
		C_Timer.After = function() end
	end)
	Kit.Is(name .. ": ns.DOT", ns.DOT, dot)
	local sub = ns.CardSample("departure").sub
	Kit.Is(name .. ": the Flight departure card has it", sub:find(dot, 1, true) ~= nil, true)
	Kit.Is(name .. ": the settings rows' too", ns.ShowRow == nil or ns.ShowRow.DOT == " " .. dot .. " ", true)
	Kit.Is(name .. ": a text with no translation", ns.L["No such text · here"], "No such text" .. dot .. "here")
	local go, into = "»", "›"
	if chinese then go, into = ">>", ">" end
	Kit.Is(name .. ": the arrows its font has", ns.GO .. ns.INTO, go .. into)
	Kit.Is(name .. ": a favorite's name has one", ns.FavoriteLabel({ page = "Style General", tabs = { { label = "Zz" } } })
		:find(" " .. into .. " Zz", 1, true) ~= nil, true)
	Kit.Is(name .. ": an arrow in a text with no translation", ns.L["No such text »"], "No such text " .. go)
	Kit.Is(name .. ": and in a translated one", ns.L["Theme: %s »"]:find(go, 1, true) ~= nil, true)
	if dot == " • " then
		local boxed = {}
		for _, key in ipairs({ "%ds · Stop", "%s · %s · Tint %d%%", "Watch the tour · 1½ min" }) do
			if ns.L[key]:find("·", 1, true) or language == "ruRU" and ns.L[key]:find("½", 1, true) then boxed[#boxed + 1] = key end
		end
		Kit.Is(name .. ": translated texts have no dot", table.concat(boxed, ", "), "")
	end
end
Kit.Done()

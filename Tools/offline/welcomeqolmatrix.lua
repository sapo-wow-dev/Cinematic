-- The old welcome window's shelf (Classic Era's) with Quality of Life switched, no reload (B286; the audit kit's matrix,
-- fix card Tools/audits/2026-12-28-welcome-qol-links.md):
--   python -I Tools/offline/run.py Tools/offline/welcomeqolmatrix.lua < /dev/null
-- login: with it left out or loaded. now: as it was then, or switched since, once or twice. words: searched on the shelf, or none.
-- Each cell: how many links of its own the shelf shows (Wheels, the Keyboard Map, Fishing and a class's), and another part's.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local function FindRow(frame, depth)
	if type(frame) == "table" and type(rawget(frame, "ShelfTiles")) == "function" then return frame end
	if depth > 12 then return nil end
	for _, child in ipairs({ frame:GetChildren() }) do
		local found = FindRow(child, depth + 1)
		if found then return found end
	end
end
local made = {}
local function Load(login)
	if made[login] then return made[login] end
	local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
		rawset(_G, "GetBuildInfo", function() return "1.15.7", "0", "", 11507 end)
		rawset(_G, "CinematicDB", { loadQoL = login == "in", resetKept = true })
	end)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.SetFrameStrata = function(self, strata) rawset(self, "_strata", strata) end
	wow.Methods.GetFrameStrata = function(self) return rawget(self, "_strata") or "MEDIUM" end
	InCombatLockdown = function() return false end
	made[login] = ns
	return ns
end
-- luacheck: pop
Matrix.Run({
	name = "welcome-qol-links",
	dims = { { "login", { "out", "in" } }, { "switched", { "0", "1", "2" } } },
	cell = function(c)
		local ns = Load(c.login)
		if ns.ModuleLoaded("qol") ~= (c.login == "in") then ns.FlipLoadPart("qol") end
		ns.ShowWelcome()
		local row = FindRow(_G.CinematicWelcome, 0)
		row.SetShelfOpen(true)
		for _ = 1, tonumber(c.switched) do
			ns.FlipLoadPart("qol")
			row:Update(nil, true)
		end
		local own, other = 0, 0
		for _, a in ipairs(row.ShelfLinks) do
			if a:IsShown() then
				if a.link.group == "qol" then own = own + 1 else other = other + 1 end
			end
		end
		return ("%s, %s"):format(own >= 3 and "its links" or own == 0 and "none of its" or own .. " of its", other > 0 and "others there" or "no others")
	end,
	pins = {
		{ "login=in", "its links, others there" },
		{ "login=out", "none of its, others there" },
		{ "login=in switched=1", "none of its, others there" },
		{ "login=out switched=1", "its links, others there" },
	},
})

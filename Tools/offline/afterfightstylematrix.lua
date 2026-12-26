-- What a fight holds back in Minimap Style and Personal Resources' style is done at its end (the audit kit's matrix;
-- card Tools/audits/2026-12-26-style-after-fight.md):
--   python -I Tools/audit.py diff "Tools/offline/afterfightstylematrix.lua forever" "Tools/offline/afterfightstylematrix.lua retail" --base <ref>
-- what: the zone name moved into a square minimap (in) or back out (out), the map's size, a druid's second mana bar.
-- fight: the change made in one or not. protected: the game keeps that frame from being moved in a fight. Each cell:
-- where it is right after the change / once the fight's over / the fight-end listeners left.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local fight = false
-- (Every frame's fight-end listening, noted as it's asked for.)
local listening = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	local make = CreateFrame
	local function Make(...)
		local frame = make(...)
		local reg, unreg = frame.RegisterEvent, frame.UnregisterEvent
		rawset(frame, "RegisterEvent", function(self, event, ...) if event == "PLAYER_REGEN_ENABLED" then listening[self] = true end return reg(self, event, ...) end)
		rawset(frame, "UnregisterEvent", function(self, event, ...) if event == "PLAYER_REGEN_ENABLED" then listening[self] = nil end return unreg(self, event, ...) end)
		return frame
	end
	CreateFrame, stub.CreateFrame = Make, Make
end)
InCombatLockdown = function() return fight end
local db = ns.db
-- (Only those a cell added: the addon has others of its own.)
local before = {}
local function New()
	local list = {}
	for frame in pairs(listening) do if not before[frame] then list[#list + 1] = frame end end
	return list
end
local function EndFight()
	fight = false
	for _, frame in ipairs(New()) do frame:GetScript("OnEvent")(frame, "PLAYER_REGEN_ENABLED") end
end
local function Left() return New()[1] and "listening" or "quiet" end
local function Up(fn, wanted, depth, seen)
	seen = seen or {}
	if seen[fn] then return end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value end
		if type(value) == "function" and (depth or 0) < 5 then
			local found = Up(value, wanted, (depth or 0) + 1, seen)
			if found then return found end
		end
	end
end
local map = _G.Minimap
map.SetMaskTexture = function() end
local locked = false
rawset(map, "IsProtected", function() return locked end)
local size = 1
rawset(map, "SetScale", function(_, v) if fight and locked then error("blocked") end size = v end)
rawset(map, "GetScale", function() return size end)
_G.MinimapCompassTexture = nil
local cluster = wow.CreateFrame("Frame", "MinimapCluster", UIParent)
local zone = wow.CreateFrame("Button", nil, cluster)
local point = { "TOP", cluster, "TOP", 0, 0 }
rawset(zone, "GetNumPoints", function() return 1 end)
rawset(zone, "GetPoint", function() return unpack(point) end)
rawset(zone, "ClearAllPoints", function() end)
rawset(zone, "SetPoint", function(_, ...) point = { ... } end)
cluster.ZoneTextButton = zone
local PlaceForm = Up(ns.RefreshPersonalStyle, "PlaceForm")
local formPlaced = false
local function Place(what)
	if what == "size" then return ("%g"):format(size) end
	if what == "mana" then return formPlaced and "placed" or "not" end
	return point[2] == map and "inside" or "outside"
end
dofile("Tools/offline/matrix.lua").Run({
	name = "style-after-fight",
	fixed = { client = client },
	dims = { { "what", { "in", "out", "size", "mana" } }, { "fight", { "yes", "no" } }, { "protected", { "yes", "no" } } },
	cell = function(c)
		fight, locked = false, c.protected == "yes"
		db.styleGeneral, db.minimapStyle, db.mmSquare, db.mmHeaderInside, db.mmScale = true, true, true, c.what == "out", 1
		ns.RefreshMinimapStyle()
		formPlaced = false
		before = {}
		for frame in pairs(listening) do before[frame] = true end
		fight = c.fight == "yes"
		if c.what == "mana" then
			-- (The after-fight refresh: the page's own, the bar placed by it.)
			local bar, refresh = wow.CreateFrame("StatusBar", nil, UIParent), ns.RefreshPersonalStyle
			rawset(bar, "IsProtected", function() return locked end)
			rawset(bar, "GetPoint", function() formPlaced = true end)
			ns.RefreshPersonalStyle = function() PlaceForm(bar, nil) end
			pcall(PlaceForm, bar, nil)
			local now = Place(c.what)
			EndFight()
			ns.RefreshPersonalStyle = refresh
			return now .. " / " .. Place(c.what) .. " / " .. Left()
		end
		if c.what == "size" then db.mmScale = 1.5 else db.mmHeaderInside = c.what == "in" end
		ns.RefreshMinimapStyle()
		local now = Place(c.what)
		EndFight()
		return now .. " / " .. Place(c.what) .. " / " .. Left()
	end,
	pins = {
		{ "what=in", client == "retail" and "outside / outside / quiet" or "inside / inside / quiet" },
		{ "what=out", "outside / outside / quiet" },
		{ "what=size", "1.5 / 1.5 / quiet" },
		{ "what=mana", "placed / placed / quiet" },
		{ "what=size fight=yes protected=yes", "1 / 1.5 / quiet" },
		{ "what=mana fight=yes protected=yes", "not / placed / quiet" },
		{ client == "retail" and "what=none" or "what=in fight=yes", "outside / inside / quiet" },
		{ client == "retail" and "what=none" or "what=out fight=yes", "inside / outside / quiet" },
	},
})

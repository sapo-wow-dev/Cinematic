-- /cine debug minimapareas: a player's report (Discord, 2026-12-16, Forever,
-- v2.1.59, with EnhanceQoL, Leatrix Plus and OpenMap): with Cinematic on, the
-- blue quest areas on the minimap are gone, and the ? of quests not followed
-- don't show. NodeSweep.lua hides the areas (ns.SetMinimapBlobsHidden) and
-- the icons (ns.SetMinimapIconsHidden) whenever the minimap is faded full
-- size (Frames.lua, alpha <= 0 and not shrunk). The report doesn't say if the
-- map was faded or up; this test reads both, in CineMode, hands off:
--   1 now      the three addons, the map's shape, the Reveal boxes, the areas
--              and icons state as you have it; a shot
--   2 up       the minimap forced up: the areas and icons must be on (FAIL if
--              Cinematic still holds them hidden); the blob alphas kept; a shot
--   3 faded    the minimap off in CineMode, the Reveal boxes off: the areas
--              and icons go with it (by design); a shot
--   4 back     the minimap up again: areas, icons and the blob alphas as they
--              were in step 2 (PASS/FAIL); a shot
--   5 reveal   Quest areas and Quest turn-ins ticked, the minimap off in
--              CineMode: does a quest on the map keep it up, and are the
--              areas and icons on while it is (FAIL if up and held hidden)
-- Every setting it touches and CineMode put back at the end (the kit's undo).
-- Into CinematicDB.minimapAreasTestLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local ADDONS = { "Leatrix_Plus", "EnhanceQoL", "OpenMap" }

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return entry end
	end
end
-- What's on screen of the minimap, against a UI at full.
local function Seen()
	if not ns.Flag(Minimap:IsVisible()) then return 0 end
	return (Plain(Minimap:GetEffectiveAlpha()) or 1) / math.max(Plain(UIParent:GetEffectiveAlpha()) or 1, 0.01)
end
local function Alphas()
	local names = {}
	for method in pairs(ns.BLOB_ALPHAS or {}) do names[#names + 1] = method end
	table.sort(names)
	local parts = {}
	for _, method in ipairs(names) do parts[#parts + 1] = ("%s=%s"):format(method:gsub("^Set", ""), tostring(ns.BLOB_ALPHAS[method])) end
	return table.concat(parts, " "), #names
end
local function QuestsHere()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not Plain(mapID) then return "no map" end
	local ok, list = pcall(C_QuestLog.GetQuestsOnMap, mapID)
	if not ok or type(list) ~= "table" then return "no list" end
	return tostring(#list) .. " on the map " .. mapID
end
local Steps = ns.TestSteps -- (CineMode on for the run: Steps.Cine; what it was is kept for putBack)
local MAP_ROWS = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
	"minimapaddons" }
local function MapShows(r, up)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	for _, key in ipairs(MAP_ROWS) do show[key] = up end
	r:Set("cineShow", show)
	r:Set("alwaysShowMinimap", up)
	ns.BumpSettings()
end
-- Waits up to `secs` for the minimap to be up (or gone).
local function WaitMap(r, up, secs)
	for _ = 1, secs * 2 do
		local seen = Seen()
		if up and seen > 0.95 or not up and seen < 0.02 then return true end
		r:Sleep(0.5)
	end
	return false
end
-- The state, logged; returns seen, areas hidden, icons hidden.
local function Look(r, label)
	local seen = Seen()
	local entry = Entry(Minimap)
	local alphas = Alphas()
	local state = ns.MinimapIconState and ns.MinimapIconState() or "no state"
	local iconsHidden = state:match("icons hidden (%a+)") == "true"
	local blobsHidden = ns.minimapBlobsHidden == true
	r:Log(("%s: minimap seen %.2f, shrunk %s, kept full size %s, areas hidden %s, icons hidden %s"):format(label, seen,
		tostring(entry and entry.shrunk), tostring(ns.KeepMinimapFullSize and ns.KeepMinimapFullSize()),
		tostring(blobsHidden), tostring(iconsHidden)))
	r:Log(("  %s | alphas %s | quests %s | shape %s | %s"):format(state, alphas, QuestsHere(),
		type(_G.GetMinimapShape) == "function" and tostring(_G.GetMinimapShape()) or "none",
		ns.IsCineModeOn and ("CineMode " .. tostring(ns.IsCineModeOn())) or ""))
	return seen, blobsHidden, iconsHidden, alphas
end

local upAlphas -- (step 2's, for step 4)

ns.TestKit.Define({
	name = "minimapareas",
	key = "minimapAreasTest",
	title = "Minimap quest areas and icons",
	about = "the blue quest areas and the ? icons with the minimap up, faded and back, with Leatrix Plus, EnhanceQoL and OpenMap; nothing to do",
	needs = "Forever, outside a fight, in a zone with quests on the map; Leatrix Plus, EnhanceQoL and OpenMap on",
	gamepad = false,
	addons = ADDONS,
	settings = { "cineShow", "alwaysShowMinimap", "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons",
		"minimapRevealNodes", "minimapRevealMapPin" },
	files = { "UI/NodeSweep.lua", "Frames.lua", "Dev/MinimapAreasTest.lua" },
	context = function()
		local db = ns.db
		local up = {}
		for _, name in ipairs(ADDONS) do up[#up + 1] = name .. " " .. tostring(ns.AddonUp(name)) end
		return ("addons: %s; Reveal: areas %s, turn-ins %s, icons %s, nodes %s, pin %s; sweep by cursor %s"):format(
			table.concat(up, ", "), tostring(db.minimapRevealAreas), tostring(db.minimapRevealTurnIns),
			tostring(db.minimapRevealIcons), tostring(db.minimapRevealNodes), tostring(db.minimapRevealMapPin),
			tostring(db.minimapNodesByCursor))
	end,
	putBack = function(extra)
		if extra.mapAreasCine == false and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			Cinematic_ToggleCineMode()
		end
		ns.BumpSettings()
		return "CineMode and the minimap rows"
	end,
	steps = {
		{ key = "now", title = "your setup as it is", run = function(r)
			if ns.isRetail then return r:Skip("retail: not the report's client") end
			for _, name in ipairs(ADDONS) do
				r:Verdict(ns.AddonUp(name), name .. " loaded (version "
					.. tostring(C_AddOns.GetAddOnMetadata(name, "Version")) .. ")")
			end
			local leatrix = rawget(_G, "LeaPlusDB")
			if type(leatrix) == "table" then
				r:Log(("Leatrix Plus: SquareMinimap %s, MinimapModder %s, HideMiniAddonButtons %s"):format(
					tostring(leatrix.SquareMinimap), tostring(leatrix.MinimapModder), tostring(leatrix.HideMiniAddonButtons)))
			end
			r:Log("CineMode: " .. tostring(Steps.Cine(r, true, { keep = "mapAreasCine" })))
			r:Sleep(3)
			Look(r, "as you have it, CineMode on")
			r:Shot("the minimap as you have it")
		end },
		{ key = "up", title = "the minimap forced up", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "the minimap is up")
			r:Sleep(1.5)
			local seen, blobs, icons, alphas = Look(r, "up")
			upAlphas = alphas
			r:Verdict(seen > 0.5, "the minimap is on screen (seen " .. ("%.2f"):format(seen) .. ")")
			r:Verdict(not blobs, "up: Cinematic isn't holding the quest areas hidden")
			r:Verdict(not icons, "up: Cinematic isn't holding the icons (the ?) hidden")
			r:Shot("minimap up: its quest areas and ? are drawn")
		end },
		{ key = "faded", title = "the minimap faded, Reveal boxes off", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			r:Set("minimapRevealAreas", false)
			r:Set("minimapRevealTurnIns", false)
			r:Set("minimapRevealIcons", false)
			r:Set("minimapRevealNodes", false)
			r:Set("minimapRevealMapPin", false)
			MapShows(r, false)
			-- (It passes through 0 on its way and comes back, q2776: 0 then 0.39. Gone = under 0.02 for 3 s in a row.)
			local gone = r:WaitStable(function() return Seen() < 0.02 end, 3, 28)
			r:Verdict(gone, "the minimap faded out and stayed out (seen " .. ("%.2f"):format(Seen()) .. ")")
			local _, blobs, icons = Look(r, "faded, no Reveal box")
			local shrunk = Entry(Minimap) and Entry(Minimap).shrunk
			r:Log(("by design: faded full size takes the areas and icons with it (areas hidden %s, icons hidden %s); shrunk %s")
				:format(tostring(blobs), tostring(icons), tostring(shrunk)))
			r:Shot("minimap faded, no Reveal box")
		end },
		{ key = "back", title = "the minimap up again", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			MapShows(r, true)
			r:Verdict(WaitMap(r, true, 20), "the minimap is up again")
			r:Sleep(1.5)
			local seen, blobs, icons, alphas = Look(r, "up again")
			r:Verdict(seen > 0.5, "the minimap is on screen again")
			r:Verdict(not blobs, "after the fade the quest areas are back")
			r:Verdict(not icons, "after the fade the icons (the ?) are back")
			r:Verdict(upAlphas == nil or alphas == upAlphas, "the blob alphas are as before the fade")
			r:Shot("minimap up again after a fade")
		end },
		{ key = "reveal", title = "Quest areas and turn-ins ticked, minimap off", run = function(r)
			if ns.isRetail then return r:Skip("retail") end
			r:Set("minimapRevealAreas", true)
			r:Set("minimapRevealTurnIns", true)
			MapShows(r, false)
			r:Sleep(12)
			local seen, blobs, icons = Look(r, "Reveal quest areas + turn-ins, the map's row off")
			r:Log(("the map %s while a quest is on it"):format(seen > 0.5 and "stays UP" or "is faded"))
			if seen > 0.5 then
				r:Verdict(not blobs, "kept up by a quest: its areas are drawn")
				r:Verdict(not icons, "kept up by a quest: its ? are drawn")
			end
			r:Shot("Reveal quest areas on, map row off")
		end },
	},
})

-- /cine debug minimapdrawn: what tells a place where the minimap shows a
-- drawn (cave-style) map from the plain world map, on WoW Forever.
-- Why: RedrawMinimapWhenShown (Frames.lua, ns.MinimapMayGoStale) redraws the
-- minimap everywhere on Forever, open world too (fbbbe40e), because Stormwind
-- draws a cave-style map while IsIndoors() says false (the user, 2026-11-18).
-- The user, 2026-12-09: it should only run where the map is drawn.
-- Candidates (Tools/tests/minimap-drawn.md):
--   A which zoom CVar the minimap writes: minimapInsideZoom ("indoor minimap
--     zoom level") or minimapZoom ("outdoor"). Found by a zoom step and back
--     (the redraw itself, one frame) and which CVar moved.
--   B C_Minimap.GetViewRadius (yards shown; may shrink on a drawn map)
--   C IsIndoors(), IsResting(), C_Minimap.GetUiMapID, C_Map's map and type,
--     C_Minimap.GetDrawGroundTextures / ShouldUseHybridMinimap
-- Steps:
--   1 walk  YOUR TURN: walk between the open world, Stormwind Trade District
--           and a building, in any order. Each change (zone, subzone, indoors,
--           resting, the game's MINIMAP_UPDATE_ZOOM, view radius) logs a row
--           and a minimap shot; Drawn map / World map buttons label the row
--           you're on. Done ends it. (Run 1, qdea7: Trade District and an
--           inn write the inside CVar; the open world was never reached.)
--           Each row also runs the real redraw (ns.RedrawMinimapNow) and checks
--           it took the same side as the probe: drawn map = redraw, world map
--           = zoom put back in the same frame. CineMode is left as you have it
--           (on: the minimap fades as you walk), and every real redraw a show
--           makes (ns.minimapRedrawStats) is logged with where it happened.
--   2 hidden YOUR TURN, as often as you like, anywhere (open world, Trade
--           District, a cave or another city): the test hides the minimap
--           (alpha 0) with Cinematic's redraw held (ns.devHoldMinimapRedraw),
--           you walk ~5 s, it shows it again and shoots it BEFORE any redraw
--           (stale or not?), then runs the real redraw (drawn or world, by the
--           zoom CVar) and shoots it AFTER. Logs the view radius each time
--           (150 drawn / 233 world in run 2: a tell without a zoom step?).
--           The user, 2026-12-09: "does it reveal the map?"
-- Gamepad left unset on purpose: the minimap's map doesn't depend on input
-- mode, and the context line logs the mode. Into
-- CinematicDB.minimapDrawnTestLog. Dev copy only.
local _, ns = ...

local function Read(fn, ...)
	if not fn then return "missing" end
	local ok, v = pcall(fn, ...)
	if not ok then return "error" end
	if issecretvalue and issecretvalue(v) then return "<secret>" end
	return v
end

local function MapInfo()
	local id = Read(C_Minimap and C_Minimap.GetUiMapID)
	local best = Read(C_Map and C_Map.GetBestMapForUnit, "player")
	local info = type(best) == "number" and C_Map.GetMapInfo and Read(C_Map.GetMapInfo, best)
	return id, best, type(info) == "table" and info.mapType or "?", type(info) == "table" and info.name or "?"
end

-- The signature a change is watched by (zone, subzone, indoors, resting,
-- view radius). Polled 5 times a second, test only.
local function Signature()
	return table.concat({ tostring(GetZoneText()), tostring(GetSubZoneText()), tostring(Read(IsIndoors)),
		tostring(Read(IsResting)), tostring(Read(C_Minimap and C_Minimap.GetViewRadius)) }, "|")
end

-- One row: every candidate, then which zoom CVar a zoom step moves.
local function Row(r, why, label)
	local uiMap, best, mapType, mapName = MapInfo()
	r:Log(("row (%s)%s: zone %q sub %q minimapZone %q"):format(why, label and (" [you: " .. label .. "]") or "",
		tostring(GetZoneText()), tostring(GetSubZoneText()), tostring(GetMinimapZoneText and GetMinimapZoneText())))
	r:Log(("  IsIndoors %s IsResting %s viewRadius %s uiMapID %s bestMap %s type %s (%s) groundTex %s hybrid %s"):format(
		tostring(Read(IsIndoors)), tostring(Read(IsResting)), tostring(Read(C_Minimap and C_Minimap.GetViewRadius)),
		tostring(uiMap), tostring(best), tostring(mapType), tostring(mapName),
		tostring(Read(C_Minimap and C_Minimap.GetDrawGroundTextures)),
		tostring(Read(C_Minimap and C_Minimap.ShouldUseHybridMinimap))))
	local zoom, levels = Minimap:GetZoom(), Minimap:GetZoomLevels()
	local out0, in0 = GetCVar("minimapZoom"), GetCVar("minimapInsideZoom")
	local other = zoom > 0 and zoom - 1 or zoom + 1
	if other > levels - 1 then
		r:Log(("  zoom %s of %s levels: no step to take, CVars out %s in %s"):format(zoom, levels, out0, in0))
		return
	end
	ns.devMinimapDrawnStepAt = GetTime() -- (its MINIMAP_UPDATE_ZOOM comes after: not a change, qdea7)
	Minimap:SetZoom(other)
	local out1, in1 = GetCVar("minimapZoom"), GetCVar("minimapInsideZoom")
	r:Sleep(0)
	local out2, in2 = GetCVar("minimapZoom"), GetCVar("minimapInsideZoom")
	if Minimap:GetZoom() == other then
		ns.devMinimapDrawnStepAt = GetTime()
		Minimap:SetZoom(zoom)
	end
	local moved = (out1 ~= out0 or out2 ~= out0) and "OUTDOOR minimapZoom"
		or (in1 ~= in0 or in2 ~= in0) and "INSIDE minimapInsideZoom" or "NEITHER"
	r:Log(("  zoom %s of %s, step to %s: out %s->%s->%s in %s->%s->%s => the minimap writes %s"):format(
		zoom, levels, other, out0, out1, out2, in0, in1, in2, moved))
	r:Log(("  after: zoom %s, CVars out %s in %s"):format(Minimap:GetZoom(), GetCVar("minimapZoom"),
		GetCVar("minimapInsideZoom")))
	-- The real redraw, here: did it take the probe's side?
	local stats = ns.minimapRedrawStats
	if not (stats and ns.RedrawMinimapNow) then
		return r:Fail("no ns.RedrawMinimapNow / ns.minimapRedrawStats (Frames.lua)")
	end
	local d0, w0 = stats.drawn, stats.world
	ns.devMinimapDrawnStepAt = GetTime()
	ns.RedrawMinimapNow()
	local sameFrame = Minimap:GetZoom()
	r:Sleep(0.2)
	local took = stats.drawn > d0 and "drawn" or stats.world > w0 and "world" or "none"
	local want = moved:find("INSIDE", 1, true) and "drawn" or moved:find("OUTDOOR", 1, true) and "world" or "?"
	r:Log(("  real redraw: took %s (zoom %s at once, %s after 0.2 s, was %s)"):format(took, sameFrame,
		Minimap:GetZoom(), zoom))
	r:Verdict(took == want and Minimap:GetZoom() == zoom and (took ~= "world" or sameFrame == zoom),
		("real redraw at %q: %s, the probe says %s; zoom back to %s"):format(tostring(GetSubZoneText() ~= ""
			and GetSubZoneText() or GetZoneText()), took, want, tostring(zoom)))
	return want
end

local MAX_SHOTS = 14

-- The view radius' side, as seen so far (run 2: 150 drawn, 233.3 world).
local function RadiusSays()
	local radius = Read(C_Minimap and C_Minimap.GetViewRadius)
	if type(radius) ~= "number" then return tostring(radius), "?" end
	return ("%.1f"):format(radius), radius < 200 and "drawn" or "world"
end

ns.TestKit.Define({
	name = "minimapdrawn",
	key = "minimapDrawnTest",
	title = "Minimap drawn map",
	about = "what tells a drawn (cave-style) minimap map from the world map, to keep the redraw out of the open world",
	needs = "Near Stormwind (open world outside the gates and Trade District, in any order; a cave or another city if handy); out of a fight",
	files = { "Dev/MinimapDrawnTest.lua", "Frames.lua" },
	cvars = { "minimapZoom", "minimapInsideZoom", "rotateMinimap" },
	context = function()
		local pad = C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
		return ("gamepad enabled %s; Minimap shown %s alpha %s"):format(tostring(pad),
			tostring(Minimap:IsVisible()), tostring(Minimap:GetEffectiveAlpha()))
	end,
	putBack = function()
		ns.devHoldMinimapRedraw = nil
		if Minimap:GetAlpha() < 1 then Minimap:SetAlpha(1) return "minimap shown again, redraw hold off" end
		return "redraw hold off"
	end,
	steps = {
		{ key = "walk", title = "walk between the open world, Trade District and a building",
			proven = "minimapdrawn run qcfde (2026-12-09): 16 pass, the redraw matched the zoom CVar at 6 drawn and 7 world rows",
			run = function(r)
			local zoomEvents = 0
			local counter = CreateFrame("Frame")
			pcall(counter.RegisterEvent, counter, "MINIMAP_UPDATE_ZOOM")
			-- (Run 1, qdea7: our own zoom step fired it, woke the wait and
			-- stepped again: 81 rows in one spot. Within 1 s of our step: ours.)
			local ours = 0
			counter:SetScript("OnEvent", function()
				if GetTime() - (ns.devMinimapDrawnStepAt or -10) < 1 then ours = ours + 1 return end
				zoomEvents = zoomEvents + 1
			end)
			local shots, seen, rows = 0, {}, 0
			local sides = {}
			local stats = ns.minimapRedrawStats or { drawn = 0, world = 0 }
			local lastDrawn, lastWorld
			local function Take(why, label)
				rows = rows + 1
				local side = Row(r, why, label)
				if side then sides[side] = (sides[side] or 0) + 1 end
				local sig = Signature()
				if shots < MAX_SHOTS and not seen[sig] then
					seen[sig] = true
					shots = shots + 1
					r:Shot(("minimap: %s"):format(GetSubZoneText() ~= "" and GetSubZoneText() or GetZoneText()),
						{ behind = Minimap })
				end
			end
			Take("start")
			local last, lastZoom = Signature(), zoomEvents
			lastDrawn, lastWorld = stats.drawn, stats.world
			while true do
				local woke, answer = r:WaitFor("Walk between the open world (outside the city gates), "
					.. "Stormwind Trade District and a building, in any order. Each change logs itself. Click Drawn map or World map to say "
					.. "which one the minimap shows where you stand; Done once you've been to all three.", {
					buttons = { "Drawn map", "World map", "Done" },
					check = function()
						if stats.drawn ~= lastDrawn or stats.world ~= lastWorld then
							return ("real redraw as the minimap showed: drawn +%d, world +%d"):format(
								stats.drawn - lastDrawn, stats.world - lastWorld)
						end
						if zoomEvents ~= lastZoom then return "MINIMAP_UPDATE_ZOOM" end
						local now = Signature()
						if now ~= last then return "changed" end
					end })
				if woke == "button" and answer == "Done" then break end
				if woke == "button" then
					Take("your label", answer)
				else
					Take(tostring(woke))
				end
				last, lastZoom = Signature(), zoomEvents
				lastDrawn, lastWorld = stats.drawn, stats.world
			end
			counter:UnregisterAllEvents()
			ns.devMinimapDrawnStepAt = nil
			r:Log(("rows %d, shots %d, MINIMAP_UPDATE_ZOOM %d (+%d from our own steps)"):format(rows, shots, zoomEvents, ours))
			r:Verdict(rows >= 3, ("logged %d rows (3+ wanted: one per place)"):format(rows))
			r:Verdict((sides.world or 0) > 0, ("the open world logged (world map rows: %d)"):format(sides.world or 0))
			r:Verdict((sides.drawn or 0) > 0, ("a drawn map logged (drawn rows: %d)"):format(sides.drawn or 0))
		end },
		{ key = "hidden", title = "hide, walk, show: the map before and after the redraw",
			proven = "minimapdrawn run q3b26 (2026-12-09): Elwynn back drawn with no redraw; Trade District redrawn",
			run = function(r)
			local trials, sides = 0, {}
			while true do
				local woke, answer = r:WaitFor(("Trial %d. Stand anywhere (open world, Trade District, a cave or "
					.. "another city), then click Hide. The minimap goes away; walk about 4 seconds, then stop."
					):format(trials + 1), { buttons = { "Hide", "Done" } })
				if woke == "button" and answer == "Done" then break end
				trials = trials + 1
				local place = GetSubZoneText() ~= "" and GetSubZoneText() or GetZoneText()
				local radiusBefore, radiusSide = RadiusSays()
				ns.devHoldMinimapRedraw = true
				Minimap:SetAlpha(0)
				r:Log(("trial %d at %q: hidden (alpha %s), view radius %s (says %s), IsIndoors %s"):format(trials,
					place, tostring(Minimap:GetEffectiveAlpha()), radiusBefore, radiusSide, tostring(Read(IsIndoors))))
				-- (Walking: IsPlayerMoving for 3 s in all, polled 5 times a second.)
				local moved = 0
				-- (3 s counted, not 4: the poll misses some of a 5 s walk; offline 3.4 of 5.)
				r:WaitFor("Walk now: about 5 seconds (any direction), then stop. The minimap stays hidden. "
					.. "If this box stays, walk a little more.", {
					check = function()
						if IsPlayerMoving() then moved = moved + 0.2 end
						if Minimap:GetAlpha() > 0.01 then return "shown by something else" end
						return moved >= 3 and IsPlayerMoving() == false and "walked"
					end })
				local alphaWalk = Minimap:GetAlpha()
				r:Verdict(alphaWalk <= 0.01, ("trial %d: the minimap stayed hidden while you walked (alpha %s)"):format(
					trials, tostring(alphaWalk)))
				local placeNow = GetSubZoneText() ~= "" and GetSubZoneText() or GetZoneText()
				Minimap:SetAlpha(1)
				r:Sleep(0.5)
				r:Shot(("trial %d BEFORE the redraw at %s"):format(trials, placeNow), { behind = Minimap })
				local stats = ns.minimapRedrawStats
				local d0, w0 = stats.drawn, stats.world
				ns.devHoldMinimapRedraw = nil
				ns.devMinimapDrawnStepAt = GetTime()
				ns.RedrawMinimapNow()
				r:Sleep(0.3)
				local took = stats.drawn > d0 and "drawn (redrawn)" or stats.world > w0 and "world (no redraw)" or "none"
				local radiusNow, radiusNowSide = RadiusSays()
				sides[took] = (sides[took] or 0) + 1
				r:Log(("trial %d at %q: redraw took %s; view radius %s says %s%s"):format(trials, placeNow, took,
					radiusNow, radiusNowSide, took:find(radiusNowSide, 1, true) and "" or "  <- the radius DISAGREES"))
				r:Shot(("trial %d AFTER the redraw (%s) at %s"):format(trials, took, placeNow), { behind = Minimap })
			end
			ns.devHoldMinimapRedraw = nil
			r:Log(("trials %d: drawn %d, world %d, none %d"):format(trials,
				sides["drawn (redrawn)"] or 0, sides["world (no redraw)"] or 0, sides.none or 0))
			r:Verdict((sides["world (no redraw)"] or 0) > 0, "a world-map trial (the open world, no redraw)")
			r:Verdict((sides["drawn (redrawn)"] or 0) > 0, "a drawn-map trial (Trade District or a building, redrawn)")
		end },
	},
})

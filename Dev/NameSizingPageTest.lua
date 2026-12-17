-- /cine debug sizingpage: the dev copy's Name Sizing page (Dev/NameSizingPage.lua) against the
-- names it explains, on WoW Forever, plus the one batched probe of the questions in
-- Tools/name-sizing-dev-page-plan.md (section 7). Plan and ledger: Tools/tests/name-sizing.md.
--   1 open     CineMode on, a name drawn, the page opened (a shot)
--   2 match    every plate up (10 at most): the page's solved size, raise and pixels equal what the
--              name was set to, and the pixels it really draws at are within 1 px (PASS/FAIL); every
--              stage row is logged (the probe's data)
--   3 zoom     Size by Fixed and Zoom, the camera at each of 0 2 4 8 12 16 20 30 40 (a name each):
--              the page and the name agree; the stage rows logged; a shot of the page at zoom 4 and 20
--   3b flat    Size by Flat pixels at 12, 16 and 24 px, two zooms: the page equals the name and the name draws
--              at the box's height (times its row's Size, inside Min and Max size)
--   4 ui       the UI scale at 0.64, 0.8 and 1.0: the same match and the stage rows logged
--   5 freeze   Freeze keeps its column when the zoom moves, Log adds one saved entry
--   6 closed   the page closed: its tick stops (no calls in 1.5 s)
-- Your zoom, Size by, the UI scale and CineMode are put back (the kit undoes them). Into
-- CinematicDB.sizingPageTestLog. Dev copy only.
local _, ns = ...

local Steps = ns.TestSteps
local ZOOMS = { 0, 2, 4, 8, 12, 16, 20, 30, 40 }
local PAGE = "Name Sizing"

local function ZoomTo(r, yards)
	local zoom = ns.GAME_ZOOM or {}
	local out, into = zoom.CameraZoomOut or CameraZoomOut, zoom.CameraZoomIn or CameraZoomIn
	into(50)
	if yards > 0 then out(yards) end
	r:Sleep(0.9) -- (the camera glides ~0.5 s: rule forever.zoom.getcamerazoom-is-end)
end

local function PageState() return ns.NameSizingState end

-- Every plate: the page's solved numbers against the name's. Logs a line per plate and its stage rows.
local function MatchAll(r, label)
	local state = PageState()
	if not state then r:Verdict(false, label .. ": the page was never built") return end
	local bad, checked = 0, 0
	state.Pick("list", 1) -- (the page lists the plates with a name of ours)
	for index = 1, math.min(10, #state.list) do
		state.Pick("list", index)
		state.Refresh()
		local rows, text = state.rows, state.rows.sourceText
		if text and text.drawn then
			local measured = state.Measured(text)
			checked = checked + 1
			local same = rows.size == text.size and rows.y == text.y and rows.px == text.px
			local drawn = measured and rows.px and math.abs(measured - rows.px) <= 1
			r:Log(("%s plate %d %s: solved %s px size %s raise %s; name size %s raise %s held %s px; measured %s px; row %s x%s; %s"):format(
				label, index, tostring(state.PlateName()), tostring(rows.px), tostring(rows.size), tostring(rows.y), tostring(text.size),
				tostring(text.y), tostring(text.px), measured and ("%.1f"):format(measured) or "?", tostring(text.nameRow),
				tostring(text.rowMul), (same and "page = name" or "PAGE DIFFERS") .. (drawn and ", drawn as solved" or ", DRAWN DIFFERENTLY")))
			for i = 1, rows.n or 0 do
				r:Log(("    %2d %-22s | %-34s | %-26s | %s"):format(i, rows[i].name, rows[i]["in"], rows[i].out, rows[i].why))
			end
			if not (same and drawn) then bad = bad + 1 end
		end
	end
	if checked == 0 then
		-- (Zoom 0 to 4 in q471e: first person or a close camera, no name of ours drawn: nothing to compare.)
		r:Log(label .. ": no name drawn, nothing to compare")
		return
	end
	r:Verdict(bad == 0, ("%s: the page equals the name on %d of %d plates"):format(label, checked - bad, checked))
end

ns.TestKit.Define({
	name = "sizingpage",
	key = "sizingPageTest",
	title = "Name Sizing page",
	about = "the dev page's numbers against the names over heads, at every zoom and UI scale: the sizing probe run",
	needs = "Any plate with a name up (a town is fine); hands off after that",
	gamepad = false,
	settings = { "plateNameSizeBy", "plateNameFlatPx" },
	cvars = { "uiScale", "useUiScale" },
	-- (q471e left Use UI Scale on at 100%: the kit's cvars list did not put them back. Put back by the test itself.)
	putBack = function()
		local was = CinematicDB.sizingPageTestUi
		if was then
			CinematicDB.sizingPageTestUi = nil
			SetCVar("useUiScale", was.use)
			SetCVar("uiScale", was.scale)
		end
	end,
	context = function()
		return ("Name Sizing page built %s; Size by %s; zoom %s; UI scale %s; screen %s"):format(tostring(PageState() ~= nil),
			tostring(ns.db and ns.db.plateNameSizeBy), tostring(GetCameraZoom and GetCameraZoom()), tostring(UIParent:GetEffectiveScale()),
			tostring(select(2, GetPhysicalScreenSize())))
	end,
	steps = {
		{ key = "open", title = "page open, a name drawn", run = function(r)
			if ns.isRetail then r:Skip("Forever only: retail's plates size themselves") return end
			if not Steps.Cine(r, true) then return end
			if not Steps.Need(r, "nameDrawn") then return end
			local ok, err = pcall(ns.OpenOptions, PAGE)
			r:Verdict(ok, "the page opens" .. (ok and "" or (": " .. tostring(err))))
			r:WaitFor(nil, { check = function() return PageState() and PageState().canvas:IsShown() and true or nil end })
			r:Sleep(0.5)
			r:Verdict(PageState() ~= nil and PageState().canvas:IsShown(), "the page is shown and built")
			r:Shot("page open", { behind = PageState().canvas })
		end },
		{ key = "match", title = "every plate: the page equals the name", run = function(r)
			MatchAll(r, "now")
		end },
		{ key = "zoom", title = "Size by and zoom, a match at each", run = function(r)
			local state = PageState()
			if not state then r:Skip("no page") return end
			local start = GetCameraZoom and GetCameraZoom() or 8
			for _, by in ipairs({ "fixed", "zoom" }) do
				r:Set("plateNameSizeBy", by)
				for _, z in ipairs(ZOOMS) do
					ZoomTo(r, z)
					r:Sleep(0.6) -- (the names' own pass sees the new zoom)
					MatchAll(r, ("%s zoom %d (camera at %s)"):format(by, z, tostring(GetCameraZoom and GetCameraZoom())))
					if z == 4 or z == 20 then r:Shot(("page, %s, zoom %d"):format(by, z), { behind = state.canvas }) end
				end
			end
			ZoomTo(r, start)
		end },
		{ key = "flat", title = "Flat pixels: the box is the height", run = function(r)
			local state = PageState()
			if not state then r:Skip("no page") return end
			r:Set("plateNameSizeBy", "flat")
			local min = tonumber((ns.NameLookValue("all", "MinPx"))) or 0
			local max = tonumber((ns.NameLookValue("all", "MaxPx"))) or 0
			for _, flat in ipairs({ 12, 16, 24 }) do
				r:Set("plateNameFlatPx", flat)
				local want = flat
				if max > 0 and want > max then want = max end
				if min > 0 and want < min then want = min end
				for _, z in ipairs({ 8, 15 }) do
					ZoomTo(r, z)
					r:Sleep(0.8)
					MatchAll(r, ("flat %d px, zoom %d"):format(flat, z))
					local text = state.rows.sourceText
					local measured = text and state.Measured(text)
					local mul = text and text.rowMul or 1
					r:Verdict(measured ~= nil and math.abs(measured - want * mul) <= 1,
						("flat %d px at zoom %d draws %s px (want %s x row %s)"):format(flat, z, tostring(measured and ("%.1f"):format(measured)),
							want, tostring(mul)))
				end
			end
			-- (Back to what it was: the kit undoes both settings; the page's shot with Flat on.)
			r:Shot("page, flat 24 px", { behind = state.canvas })
			r:Set("plateNameSizeBy", "zoom") -- (the UI scale step next is Zoom's, as q471e)
		end },
		{ key = "ui", title = "UI scale 0.64, 0.8, 1.0", run = function(r)
			if GetCVar("useUiScale") == nil then r:Skip("no UI scale setting here") return end
			CinematicDB.sizingPageTestUi = { use = GetCVar("useUiScale"), scale = GetCVar("uiScale") }
			for _, scale in ipairs({ 0.64, 0.8, 1.0 }) do
				SetCVar("useUiScale", "1")
				SetCVar("uiScale", tostring(scale))
				r:Sleep(2) -- (UI_SCALE_CHANGED; the names' scale watch settles)
				MatchAll(r, ("UI scale %.2f (effective %s)"):format(scale, tostring(UIParent:GetEffectiveScale())))
			end
			local was = CinematicDB.sizingPageTestUi
			CinematicDB.sizingPageTestUi = nil
			SetCVar("useUiScale", was.use)
			SetCVar("uiScale", was.scale)
			r:Sleep(1.5)
			r:Verdict(GetCVar("useUiScale") == was.use and GetCVar("uiScale") == was.scale, ("UI scale put back: useUiScale %s, uiScale %s (was %s, %s)")
				:format(tostring(GetCVar("useUiScale")), tostring(GetCVar("uiScale")), tostring(was.use), tostring(was.scale)))
		end },
		{ key = "freeze", title = "Freeze keeps its column, Log adds one entry", run = function(r)
			local state = PageState()
			if not state then r:Skip("no page") return end
			state.Pick("list", 1)
			state.Refresh()
			state.Freeze()
			local was = state.Frozen() and state.Frozen()[1]
			ZoomTo(r, 30)
			state.Refresh()
			r:Verdict(state.Frozen() and state.Frozen()[1] == was and was ~= nil, "the frozen column kept its first row: " .. tostring(was))
			local before = CinematicDB.nameSizingLog and #CinematicDB.nameSizingLog or 0
			state.Log()
			r:Verdict(#CinematicDB.nameSizingLog == before + 1 or (before >= 40 and #CinematicDB.nameSizingLog == 40), "Log added one saved entry")
			CinematicDB.nameSizingLog[#CinematicDB.nameSizingLog] = nil -- (the test's own, not kept)
		end },
		{ key = "closed", title = "closed: no tick", run = function(r)
			local state = PageState()
			if not state then r:Skip("no page") return end
			state.canvas:Hide()
			r:Sleep(0.3)
			local before = state.ticks
			r:Sleep(1.5)
			r:Verdict(state.ticks == before, ("the closed page did not tick (%d to %d)"):format(before, state.ticks))
		end },
	},
})

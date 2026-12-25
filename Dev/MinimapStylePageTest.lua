-- /cine debug minimapstylepage: Interface > Minimap > Style, the one-page tab (Style/MinimapPage.lua) in the game.
-- Offline (Tools/offline/minimappage.lua) every control changes a setting, and Undo puts it back; here what only the
-- game shows: real letters, the game's own art on the stage, your real minimap, its cost.
--   1 views      every view, round and square, with and without a theme: fits, names and controls apart, its art there (PASS/FAIL), shots
--   2 match      the drawn minimap's parts against the real one's: where they sit and how big (PASS/FAIL)
--   3 controls   every control used, then Undone (PASS/FAIL)
--   4 live       size, square, the zone bar and the zoom buttons: the real minimap follows; Undo, back (PASS/FAIL)
--   5 barfade    the zone bar in a theme: ours drawn in the game's place; in CineMode both at the button's fade, and with the zone bar hidden none (PASS/FAIL), shots
--   6 editmode   Size at 200% and the zone bar Under, written into your Edit Mode layout: the map clear of its row and on the
--                screen, the drawn one like it; Undo; a size from before; Hidden: the whole row (PASS/FAIL), shots
--   7 cost       ms each view's draw and one setting's change take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.minimapStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local KEYS = { "mmScale", "mmSquare", "mmSquareBorderSize", "mmBorderColor", "mmHeaderInside", "mmHideZoom", "mmHideZoneBar", "mmHideRow", "mmHideDial",
	"mmShade", "mmButtons", "mmZoneBar" }

local function Snap()
	local made = {}
	for _, key in ipairs(KEYS) do made[key] = tostring(ns.db[key]) end
	made.edit = ("%d%% %s"):format(ns.MinimapEdit.Size() * 100 + 0.5, tostring(ns.MinimapEdit.Under()))
	return made
end
local function Diff(a, b)
	local words = {}
	for key in pairs(a) do if a[key] ~= b[key] then words[#words + 1] = key .. ": " .. a[key] .. " > " .. b[key] end end
	return words
end
-- Edit Mode's own two, as they were kept to put back (first: before anything's written). False: your layout can't be written.
local function EditTo(r, size, under)
	local Edit = ns.MinimapEdit
	if Edit.Why() then return false end
	if not r.keptEdit then
		r.keptEdit = true
		r:Keep("edit", { size = Edit.Size(), under = Edit.Under() })
	end
	if math.abs(Edit.Size() - size) > 0.001 then Edit.SIZE.set(size) end
	if Edit.Under() ~= under then Edit.UNDER.set(under) end
	r:Sleep(0.6)
	return true
end
-- The page on, on a theme, its settings the defaults but these.
local function State(r, theme, extra)
	for _, key in ipairs({ "styleGeneral", "minimapStyle" }) do r:Set(key, true) end
	r:Set("styleTheme", theme)
	for _, key in ipairs(KEYS) do r:Set(key, ns.DEFAULTS[key]) end
	for key, value in pairs(extra or {}) do if key ~= "size" and key ~= "under" then r:Set(key, value) end end
	EditTo(r, extra and extra.size or 1, extra and extra.under or false)
	if ns.BumpSettings then ns.BumpSettings() end
	ns.RefreshMinimapStyle()
end
local function Open(r)
	local P = ns.minimapPage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, "the page is up") then return nil end
	return P
end
local function Views()
	return ns.db.mmSquare and { "home", "zone", "buttons", "border" } or { "home", "zone", "buttons" }
end
local STATES = { { "round", "game" }, { "round, Codex", "codex" }, { "round, 200%", "game", { size = 2 } }, { "round, under", "game", { under = true } }, { "square", "game", { mmSquare = true }, true },
	{ "square, Codex, inside", "codex", { mmSquare = true, mmHeaderInside = true }, true } }
local function Box(frame, over)
	local l, b, w, h = frame:GetRect()
	if not (Steps.Num(l) and Steps.Num(w)) then return nil end
	local s, x, y = frame:GetEffectiveScale(), over:GetCenter()
	local k = over:GetEffectiveScale()
	return { (l * s - x * k) / k, (b * s - y * k) / k, w * s / k, h * s / k }
end

ns.TestKit.Define({
	name = "minimapstylepage",
	key = "minimapStylePageTest",
	title = "Minimap > Style: the new page",
	about = "every view and control of the page, the drawn minimap against the real one, its cost",
	needs = "Out of a fight",
	gamepad = false,
	settings = { "styleGeneral", "minimapStyle", "styleTheme", unpack(KEYS) },
	files = { "Style/MinimapPage.lua", "Style/MinimapStyle.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		local Edit, was = ns.MinimapEdit, extra and extra.edit
		if was and not Edit.Why() then
			if math.abs(Edit.Size() - was.size) > 0.001 then Edit.SIZE.set(was.size) end
			if Edit.Under() ~= was.under then Edit.UNDER.set(was.under) end
		end
		if ns.BumpSettings then ns.BumpSettings() end
		ns.RefreshMinimapStyle()
		return "your minimap settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			for _, each in ipairs(STATES) do
				if not (each[4] and ns.isRetail) then
					State(r, each[2], each[3])
					local P = Open(r)
					if not P then return end
					local bad = 0
					local function Bad(words) bad = bad + 1 r:Fail(each[1] .. ", " .. words) end
					for _, view in ipairs(Views()) do
						P.Go(view)
						r:Sleep(0.1)
						local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
						if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(view, tostring(range))) end
						for _, frame in ipairs(P.pages[view].box.rows) do
							if frame:IsShown() and frame.row.t ~= "nav" then
								local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
								local gap = at and from and at - from - frame.name:GetStringWidth()
								if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(view, frame.row.l, tostring(gap))) end
							end
						end
						for name, piece in pairs(P.sample.row) do
							if not piece.art:IsShown() then Bad(("%s: no art for %s (%s)"):format(view, name, tostring(piece.atlas))) end
						end
						local S = P.sample
						if S.themed:IsShown() and S.dial:GetFrameLevel() >= S.themed:GetFrameLevel() then Bad(view .. ": the dial over the zone bar") end
						if S.row.tracking:GetFrameLevel() <= S.map:GetFrameLevel() then Bad(view .. ": the tracking button behind the map") end
						if not P.sample.land:GetTexture() then Bad(view .. ": no map picture") end
						r:Shot(each[1] .. " " .. view, { behind = _G.SettingsPanel })
					end
					r:Verdict(bad == 0, ("%s: %d views, %d wrong"):format(each[1], #Views(), bad))
				end
			end
		end },
		{ key = "match", title = "the drawn minimap against the real one", handsOff = true, run = function(r)
			for _, at in ipairs({ { "100%" }, { "200%", { size = 2 } }, { "under", { under = true } }, { "a size from before, 150%", { mmScale = 1.5 } } }) do
			State(r, "game", at[2])
			local P = Open(r)
			if not P then return end
			P.Go("home")
			r:Sleep(0.4)
			r:Log("-- " .. at[1])
			local S, cluster = P.sample, _G.MinimapCluster
			local tracking = cluster and cluster.Tracking
			local pairsOf = { { "map", S.map, _G.Minimap }, { "ring", S.ring, _G.MinimapCompassTexture },
				{ "zone bar", S.bar, cluster and cluster.ZoneTextButton and (cluster.ZoneTextButton.BorderTop or cluster.ZoneTextButton.StateTexture) },
				{ "tracking", S.row.tracking, tracking and (ns.isRetail and tracking.Background or tracking.Button and tracking.Button.StateTexture) },
				{ "calendar", S.row.calendar, _G.GameTimeFrame }, { "count", S.row.count, _G.AddonCompartmentFrame },
				{ "dial", S.dial, cluster and cluster.DielFrame }, { "zone name", S.zone, _G.MinimapZoneText },
				{ "clock", S.clock, _G.TimeManagerClockTicker } }
			for _, each in ipairs(pairsOf) do
				local ours, real = each[2], each[3]
				if type(real) ~= "table" or not real.GetRect or not real:IsVisible() then
					r:Log(each[1] .. ": the real one isn't up")
				else
					local a, b = Box(ours, S.map), Box(real, _G.Minimap)
					if a and b then
						local words = ("%s: drawn at %.0f %.0f, %.0f x %.0f; real %.0f %.0f, %.0f x %.0f"):format(each[1], a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4])
						-- (The words: where their line starts, not how long the box around it is; the time, written
						-- from its middle, by its middle: 1:07 is narrower than 2:23.)
						local off = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]))
						if each[1] == "clock" then off = math.max(math.abs(a[1] + a[3] / 2 - b[1] - b[3] / 2), math.abs(a[2] - b[2])) end
						if each[1] ~= "zone name" and each[1] ~= "clock" then off = math.max(off, math.abs(a[3] - b[3]), math.abs(a[4] - b[4])) end
						r:Verdict(off <= 2.5, words)
					else
						r:Log(each[1] .. ": no place to read")
					end
				end
			end
			end
			r:Log("ring atlas: " .. tostring(_G.MinimapCompassTexture and _G.MinimapCompassTexture.GetAtlas and _G.MinimapCompassTexture:GetAtlas()))
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			for _, each in ipairs(STATES) do
				if not (each[4] and ns.isRetail) then
					State(r, each[2], each[3])
					local P = Open(r)
					if not P then return end
					local used, bad = 0, 0
					local function Try(name, fn)
						used = used + 1
						local before = Snap()
						local ok, err = pcall(fn)
						local words = not ok and tostring(err) or #Diff(before, Snap()) == 0 and "changes nothing" or nil
						if not words then
							P.undo:Click()
							local left = Diff(before, Snap())
							words = #left > 0 and "Undo leaves " .. table.concat(left, " | ") or nil
						end
						if words then bad = bad + 1 r:Fail(each[1] .. ", " .. name .. ": " .. words) end
						r:Sleep(name:find("Size") and 0.4 or name:find("Place") and 0.4 or 0.02) -- (Edit Mode's: a write each)
					end
					for _, view in ipairs(Views()) do
						P.Go(view)
						for _, frame in ipairs(P.pages[view].box.rows) do
							local row, control = frame.row, frame.control
							local name = view .. " > " .. row.l
							if not frame:IsShown() then -- luacheck: ignore 542
							elseif row.t == "sw" then
								Try(name, function() control:Click() end)
							elseif row.t == "seg" or row.t == "col" then
								for _, b in ipairs(row.t == "seg" and control.buttons or control.dots) do
									if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) end
								end
							elseif row.t == "slide" then
								Try(name, function()
									local s = control.slider
									local low, high = s:GetMinMaxValues()
									s:SetValue(low + (high - low) * (math.abs(s:GetValue() - (low + high) / 2) < 0.1 and 0.75 or 0.5))
									s:GetScript("OnMouseUp")(s, "LeftButton")
								end)
							end
						end
					end
					r:Verdict(used > 5 and bad == 0, ("%s: %d controls used, %d wrong"):format(each[1], used, bad))
				end
			end
		end },
		{ key = "live", title = "your real minimap follows", handsOff = true, run = function(r)
			State(r, "game")
			local P = Open(r)
			if not P then return end
			local map = _G.Minimap
			local function Wide() return (Steps.Num(map:GetWidth()) or 0) * (Steps.Num(map:GetEffectiveScale()) or 0) end
			local at = Wide()
			P.Write("test", { { ns.MinimapEdit.SIZE, 1.3 } })
			r:Sleep(0.6)
			r:Verdict(at > 0 and math.abs(Wide() / at - 1.3) < 0.03, ("Size 130%%: the real map %.0f > %.0f"):format(at, Wide()))
			P.undo:Click()
			r:Sleep(0.6)
			r:Verdict(math.abs(Wide() - at) < 1, "Undo: its size back")
			local zone = _G.MinimapCluster and _G.MinimapCluster.ZoneTextButton
			if zone then
				P.Write("test", { { "mmHideZoneBar", true } })
				r:Sleep(0.3)
				r:Verdict(Steps.Num(zone:GetAlpha()) == 0, "Zone bar hidden: the real one's gone")
				P.undo:Click()
				r:Sleep(0.3)
				r:Verdict((Steps.Num(zone:GetAlpha()) or 0) > 0, "Undo: it's back")
			end
			if not ns.isRetail then
				State(r, "codex") -- (on a theme: the ring's color put back brought the ring back over the square, 2026-12-25)
				P.Draw()
				P.Write("test", { { "mmSquare", true } })
				r:Sleep(0.3)
				local ring = _G.MinimapCompassTexture
				r:Verdict(ring and Steps.Num(ring:GetAlpha()) == 0, "Square on a theme: the game's round ring is gone")
				r:Shot("square on a theme: no round ring", { behind = _G.SettingsPanel })
				r:Verdict(_G.GetMinimapShape and _G.GetMinimapShape() == "SQUARE", "Square: the real map's square")
				P.undo:Click()
				r:Sleep(0.3)
				r:Verdict(not _G.GetMinimapShape or _G.GetMinimapShape() ~= "SQUARE", "Undo: round again")
				r:Verdict(ring and (Steps.Num(ring:GetAlpha()) or 0) > 0, "...with its ring")
			end
		end },
		{ key = "barfade", title = "the theme's zone bar, faded with its button", handsOff = true, run = function(r)
			State(r, "codex")
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Sleep(0.5)
			local zone = _G.MinimapCluster and _G.MinimapCluster.ZoneTextButton
			local art, bar = zone and (zone.StateTexture or zone.BorderTop), ns.MinimapPartsState().bar
			if not (art and bar) then return r:Fail("no zone bar: the game's " .. tostring(art) .. ", ours " .. tostring(bar)) end
			local function Read(label)
				local ours, button = Steps.Num(bar:GetEffectiveAlpha()) or -1, Steps.Num(zone:GetEffectiveAlpha()) or -1
				r:Log(("%s: ours shown %s at %.2f, the game's art %s, the button %.2f, CineMode %s"):format(label, tostring(bar:IsVisible()), ours,
					tostring(Steps.Num(art:GetAlpha())), button, tostring(ns.lastCinematic)))
				return bar:IsVisible() and ours or 0, button
			end
			local ours = Read("CineMode off")
			r:Verdict(ours > 0.9 and Steps.Num(art:GetAlpha()) == 0, "ours drawn, the game's hidden")
			r:Shot("zone bar in Codex, CineMode off", { behind = _G.MinimapCluster })
			if not Steps.Cine(r, true) then return end
			r:Sleep(3)
			local faded, button = Read("CineMode on")
			if ns.isRetail then r:Verdict(math.abs(faded - button) < 0.05, "CineMode: ours fades as its button does") end
			r:Shot("zone bar in Codex, CineMode on", { behind = _G.MinimapCluster })
			r:Set("mmHideZoneBar", true)
			ns.RefreshMinimapStyle()
			r:Sleep(1)
			r:Verdict(Read("hidden") == 0, "Zone bar hidden: ours gone too")
			Steps.Cine(r, false)
		end },
		{ key = "editmode", title = "Size and Under in your Edit Mode layout; Hidden", handsOff = true, run = function(r)
			local Edit, P = ns.MinimapEdit, ns.minimapPage
			State(r, "game")
			local why = Edit.Why()
			if why then return r:Fail("your Edit Mode layout can't be written: " .. why) end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
			r:Sleep(0.5)
			local cluster, map = _G.MinimapCluster, _G.Minimap
			local zone, tracking = cluster.ZoneTextButton, cluster.Tracking
			local function Edge(frame, side) return (Steps.Num(frame["Get" .. side](frame)) or -1) * (Steps.Num(frame:GetEffectiveScale()) or 1) end
			local function Wide() return Edge(map, "Right") - Edge(map, "Left") end
			local screen = _G.UIParent
			local base = Wide()
			-- (The row clear of the map, on its side; the map on the screen.)
			local function Sits(name, under, times)
				local gap = under and Edge(map, "Bottom") - Edge(zone, "Top") or Edge(zone, "Bottom") - Edge(map, "Top")
				r:Verdict(gap > -1, ("%s: the zone bar clear of the map by %.1f"):format(name, gap))
				local over = math.max(Edge(map, "Right") - Edge(screen, "Right"), Edge(map, "Top") - Edge(screen, "Top"), Edge(screen, "Left") - Edge(map, "Left"), Edge(screen, "Bottom") - Edge(map, "Bottom"))
				r:Verdict(over < 1, ("%s: on the screen (%.1f from its edge)"):format(name, -over))
				r:Verdict(math.abs(Wide() / base - times) < 0.04, ("%s: %.2f times as wide"):format(name, Wide() / base))
				r:Shot(name, { behind = cluster })
			end
			local function Do(words, list)
				P.Write(words, list)
				r:Sleep(1)
			end
			Sits("100%", false, 1)
			Do("Size 200%", { { Edit.SIZE, 2 }, { "mmScale", 1 } })
			r:Verdict(Edit.Size() == 2, "Edit Mode's Size: " .. tostring(Edit.Size()))
			Sits("200%", false, 2)
			Do("Under", { { Edit.UNDER, true } })
			r:Verdict(Edit.Under(), "Edit Mode's Header Underneath: " .. tostring(Edit.Under()))
			Sits("200%, under", true, 2)
			ns.Studio.Undo()
			r:Sleep(1)
			ns.Studio.Undo()
			r:Sleep(1)
			r:Verdict(Edit.Size() == 1 and not Edit.Under(), "Undo twice: 100% and above again")
			Sits("100% again", false, 1)
			Do("Size 50%", { { Edit.SIZE, 0.5 } })
			Sits("50%", false, 0.5)
			EditTo(r, 1, false)
			-- (A size from before the page set the game's: ours over it.)
			r:Set("mmScale", 1.5)
			ns.RefreshMinimapStyle()
			r:Sleep(0.3)
			Sits("150% from before", false, 1.5)
			for _, row in ipairs(P.ROWS.zone) do if row.l == "Place" then Do("Under", row.writes("under")) end end
			r:Verdict(Edit.Size() == 1.5 and Edit.Under() and ns.db.mmScale == 1, "Under with a size from before: the game's size now")
			Sits("150% from before, then Under", true, 1.5)
			EditTo(r, 1, false)
			r:Set("mmScale", 1)
			ns.RefreshMinimapStyle()
			r:Sleep(0.3)
			Sits("no size of ours", false, 1)
			-- Hidden: every part of the row, by what's seen and by the mouse.
			local row = { ["zone's name"] = zone, clock = _G.TimeManagerClockButton, calendar = _G.GameTimeFrame, ["addon count"] = _G.AddonCompartmentFrame,
				tracking = tracking and tracking.Button or tracking }
			local function Row(want, name)
				for part, frame in pairs(row) do
					local alpha, mouse = Steps.Num(frame:GetEffectiveAlpha()) or -1, frame:IsMouseEnabled()
					if want then r:Verdict(alpha == 0 and not mouse, ("%s: %s gone (%.2f, mouse %s)"):format(name, part, alpha, tostring(mouse)))
					else r:Verdict(alpha > 0.9 and mouse, ("%s: %s there (%.2f, mouse %s)"):format(name, part, alpha, tostring(mouse))) end
				end
			end
			Row(false, "Above")
			Do("Hidden", { { "mmHideZoneBar", true }, { "mmHideRow", true } })
			Row(true, "Hidden")
			r:Shot("Hidden", { behind = cluster })
			ns.Studio.Undo()
			r:Sleep(0.5)
			Row(false, "Undo")
			r:Shot("Undo: the row back", { behind = cluster })
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			State(r, "codex", not ns.isRetail and { mmSquare = true } or nil)
			local P = Open(r)
			if not P then return end
			local function Time(fn)
				local at = debugprofilestop()
				fn()
				return debugprofilestop() - at
			end
			for _, view in ipairs(Views()) do
				P.Go(view)
				r:Sleep(0.05)
				local ms = Time(P.Draw)
				r:Verdict(ms < 25, ("%s drawn again: %.2f ms"):format(view, ms))
			end
			local ms = Time(function() P.Write("test", { { "mmButtons", false } }) end)
			P.undo:Click()
			r:Verdict(ms < 60, ("one setting changed: %.1f ms"):format(ms))
		end },
	},
})

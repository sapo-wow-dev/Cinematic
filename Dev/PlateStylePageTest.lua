-- /cine debug platestyle: Nameplates > Style's one page (Plates/PlatePage.lua, PlatePageMore.lua) in the game.
-- Offline (Tools/offline/platepage.lua) every control changes a setting and Undo puts it back; here what only
-- the game shows: real letters, the real plate, its keyboard, its cost.
--   1 views     every view opened: fits, names and controls apart (PASS/FAIL), a shot of each main one
--   2 controls  every control of All plates and of Enemies used, then Undone: nothing left changed (PASS/FAIL)
--   3 themes    their pictures; Cinematic picked, then yours back exactly (PASS/FAIL), shots
--   4 keys      an arrow moves the part 1, W goes on to the game, Escape goes back, the keyboard let go (PASS/FAIL)
--   5 live      your target's real plate: its kind's own height, width and cast bar height measured before,
--               on and after Undo; whether this client's plates take a width at all; Target's mark (shots)
--   6 cost      ms the page takes to be made, each view's first and later draws, one setting's change
-- Hands off but for step 5's target. Your settings are kept first and put back at the end.
-- Into CinematicDB.plateStylePageTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local PAGE = "Nameplate Style"
local GONE = "<nil>"

local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
-- A value as words; empty tables in it as none.
local function Ser(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, words = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do
		local each = Ser(value[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end

-- The page's settings: what's kept, and what's compared.
local function Keys()
	local found = ns.PageSettings({ { canvas = ns.SettingsPageCanvas(PAGE) } })[PAGE]
	local keys = { "plateTypes", "plateLayoutData", "plateThemeYours", "handlePlateStyle", "handlePlates", "handlePlateIcons" }
	for key in pairs(found and found.keys or {}) do keys[#keys + 1] = key end
	return keys
end
local function Snap(keys)
	local made = {}
	for _, key in ipairs(keys) do made[key] = Ser(ns.db[key]) end
	return made
end
local function Diff(keys, a, b)
	local words = {}
	for _, key in ipairs(keys) do
		if a[key] ~= b[key] and not (a[key] == "nil" and b[key] == "{}") and not (a[key] == "{}" and b[key] == "nil") then
			words[#words + 1] = key .. ": " .. a[key] .. " > " .. b[key]
		end
	end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	local f = ns.Studio and ns.Studio.frames.platequick
	if f and f.refresh then f.refresh() end
end

local function Open(r)
	local P = ns.platePage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(PAGE)
	if not r:Verdict(r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1), "the page is up") then return nil end
	return P
end
-- Yours kept, once a run, before the first change.
local kept
local function KeepYours(r)
	if kept == r then return end
	kept = r
	local was = {}
	for _, key in ipairs(Keys()) do
		local value = ns.db[key]
		if value == nil then was[key] = GONE else was[key] = Copy(value) end
	end
	r:Keep("was", was)
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end

local function Use(r, P, keys, where)
	local used, bad = 0, 0
	local function Try(name, fn)
		used = used + 1
		local before = Snap(keys)
		local ok, err = pcall(fn)
		if not ok then bad = bad + 1 return r:Fail(name .. ": " .. tostring(err)) end
		if #Diff(keys, before, Snap(keys)) == 0 then
			bad = bad + 1
			r:Fail(name .. ": changes nothing")
		else
			ns.Studio.Undo()
			local left = Diff(keys, before, Snap(keys))
			if #left > 0 then bad = bad + 1 r:Fail(name .. ": Undo leaves " .. table.concat(left, " | "):sub(1, 200)) end
		end
		r:Sleep(0.02) -- (a frame between: hands off, no long freeze)
	end
	for _, frame in ipairs(Shown(P).box and Shown(P).box.rows or {}) do
		local row, control = frame.row, frame.control
		local name = where .. " > " .. row.l
		if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) then
			if row.t == "sw" then
				Try(name, function() control:Click() end)
			elseif row.t == "seg" then
				for _, b in ipairs(control.buttons) do
					if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) break end
				end
			elseif row.t == "col" then
				local dot = control.dots[6]
				if dot and not dot.on and not dot.more then Try(name, function() dot:Click() end) end
			elseif row.t == "slide" then
				Try(name, function()
					local slider = control.slider
					local low, high = slider:GetMinMaxValues()
					slider:SetValue(low + (high - low) * (math.abs(slider:GetValue() - low) < (high - low) * 0.5 and 0.75 or 0.25))
					slider:GetScript("OnMouseUp")(slider, "LeftButton")
				end)
			end
		end
	end
	return used, bad
end

local VIEWS = { { "home", { t = "home" }, true }, { "theme", { t = "theme" }, true }, { "parts", { t = "parts" }, true } }
local PART_SHOTS = { name = true, cast = true, ["cast.more"] = true, debuffs = true, colors = true, plate = true }
local LINES = { "target", "mouseover", "focus", "aggro", "far", "tapped", "own" }
local function Views(P)
	local list = {}
	for _, each in ipairs(VIEWS) do list[#list + 1] = each end
	for part, pages in pairs(P.ROWS) do
		for page = 1, #pages do
			local name = part .. (page == 2 and ".more" or "")
			list[#list + 1] = { name, { t = "part", part = part, more = page == 2 or nil }, PART_SHOTS[name] }
		end
	end
	for _, line in ipairs(LINES) do list[#list + 1] = { "smart " .. line, { t = "smart", line = line }, line == "target" or line == "own" } end
	return list
end

-- Your target's plate as it's drawn: its bars' sizes on screen, and its name's.
local function PlateNow()
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local unitFrame = plate and plate.UnitFrame
	local holder = unitFrame and unitFrame.HealthBarsContainer
	local bar = holder and holder.healthBar or unitFrame and unitFrame.healthBar
	local cast = unitFrame and (unitFrame.CastBarsContainer or unitFrame.castBar)
	local function Size(frame, which)
		if not frame then return nil end
		local ok, value = pcall(frame[which], frame)
		return ok and Steps.Num(value) or nil
	end
	return { plate = plate, tall = Size(bar, "GetHeight"), wide = Size(bar, "GetWidth"), cast = Size(cast, "GetHeight"),
		castWide = Size(cast, "GetWidth"), holder = Size(holder, "GetWidth") }
end
local function Line(p)
	return ("health bar %s x %s (its holder %s wide), cast bar %s x %s"):format(tostring(p.wide), tostring(p.tall),
		tostring(p.holder), tostring(p.castWide), tostring(p.cast))
end

ns.TestKit.Define({
	name = "platestyle",
	key = "plateStylePageTest",
	title = "Nameplates > Style: the new page",
	about = "every view, every control and its Undo, themes, keys, your target's real plate, its cost",
	needs = "Any attackable mob with a nameplate to target for one step, out of a fight",
	gamepad = false,
	cvars = { "nameplateSize", "nameplateStyle", "nameplateShowEnemies" },
	settings = { "plateQuickTheme", "plateSmartCombine", "handlePlates", "handlePlateStyle", "plateLayout", "plateCastStyle" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = Copy(value) end
		end
		Redraw()
		return "your nameplate settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			ns.db.handlePlates, ns.db.handlePlateStyle = true, true
			Redraw()
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			for _, each in ipairs(Views(P)) do
				local name = each[1]
				local ok, err = pcall(P.Go, each[2])
				r:Sleep(0.05)
				local page = ok and Shown(P)
				count = count + 1
				if not page then
					bad = bad + 1
					r:Fail(name .. ": " .. tostring(err))
				else
					local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
					if not range or range >= 1 then
						bad = bad + 1
						r:Fail(("%s: scrolls by %s"):format(name, tostring(range)))
					end
					local floor, low = Steps.Num(P.canvas.scroll:GetBottom()), nil
					for _, box in ipairs({ page:GetChildren() }) do
						local b = box:IsShown() and Steps.Num(box:GetBottom())
						if b then low = math.min(low or b, b) end
					end
					if not (floor and low and low >= floor - 1) then
						bad = bad + 1
						r:Fail(("%s: %s past the page's bottom"):format(name, floor and low and ("%.0f"):format(floor - low) or "?"))
					end
					for _, frame in ipairs(page.box and page.box.rows or {}) do
						if frame:IsShown() and frame.row.t ~= "nav" and frame.control.GetLeft then
							local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
							local room = at and from and at - from - frame.name:GetStringWidth()
							if not room or room < 4 then
								bad = bad + 1
								r:Fail(("%s > %s: name and control %s apart"):format(name, frame.row.l, room and ("%.0f"):format(room) or "?"))
							end
						end
					end
					-- (The main page's and Parts' rows, 2026-12-25: a bigger name clear of its value and switch.)
					local lines = {}
					for key, row in pairs(page.lines or {}) do lines[key] = row end
					lines.themeRow, lines.sizeRow, lines.ownRow = page.theme, page.size, page.own
					for key, row in pairs(lines) do
						local from, stop = Steps.Num(row.name:GetLeft()), Steps.Num(row.arrow:GetLeft())
						if row.switch then stop = Steps.Num(row.switch:GetLeft()) end
						if (row.sum:GetText() or "") ~= "" then stop = Steps.Num(row.sum:GetLeft()) end
						for _, dot in pairs(row.dots) do
							local at = dot:IsShown() and Steps.Num(dot:GetLeft())
							if at and stop then stop = math.min(stop, at) end
						end
						local room = from and stop and stop - from - row.name:GetStringWidth()
						if row:IsVisible() and (not room or room < 4) then
							bad = bad + 1
							r:Fail(("%s > %s: name and value %s apart"):format(name, key, room and ("%.0f"):format(room) or "?"))
						end
					end
					if name == "home" then
						local font, size = page.theme.name:GetFont()
						local _, small = page.theme.sum:GetFont()
						r:Log(("  the rows' letters: %s, names %s, values %s"):format(tostring(font), tostring(size), tostring(small)))
						r:Verdict(size and small and math.floor(size + 0.5) == 16 and math.floor(small + 0.5) == 14, "names at 16, values at 14")
						r:Verdict(page.titles[1]:IsVisible() and page.titles[2]:IsShown() == (ns.db.plateMarks ~= false), "the headings show")
					end
					if each[3] then r:Shot(name, { behind = _G.SettingsPanel }) end
				end
			end
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
			ns.OpenOptions("Nameplate Marks")
			r:Sleep(0.5)
			local content = ns.SettingsPageCanvas("Nameplate Marks").content
			local back = content and content.rulesBack
			r:Verdict(back and back:IsVisible() and true or false, "the rules' grid has its Back")
			r:Shot("Edit rules' grid", { behind = _G.SettingsPanel })
			if back then back:Click() end
			r:Sleep(0.3)
			r:Verdict(P.under:IsVisible() and P.view.line == "own", "Back goes to Your own rules")
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			ns.db.handlePlates, ns.db.handlePlateStyle = true, true
			local P = Open(r)
			if not P then return end
			local keys = Keys()
			for _, scope in ipairs({ "all", "hostile" }) do
				local used, bad = 0, 0
				for part, pages in pairs(P.ROWS) do
					for page = 1, #pages do
						P.Home()
						P.OpenPart(part, page == 2 or nil)
						if scope == "all" or Shown(P).kind then
							P.scope = scope
							P.Draw()
							local u, b = Use(r, P, keys, scope .. " " .. part .. (page == 2 and ".more" or ""))
							used, bad = used + u, bad + b
						end
					end
				end
				r:Verdict(used > 10 and bad == 0, ("%s: %d controls used, %d wrong"):format(scope, used, bad))
			end
		end },
		{ key = "themes", title = "the themes' pictures; Cinematic, then yours back", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			P.Go({ t = "theme" })
			r:Sleep(1)
			-- (The big plate as you have it after the pictures were worked out on it: q2b46 left its name in the bar.)
			local copy = P.holder.gamePlate and P.holder.gamePlate.gameCopy
			if copy then
				local name, bar = copy.name, copy.HealthBarsContainer
				local low, top = Steps.Num(name:GetBottom()), Steps.Num(bar:GetTop())
				local places = {}
				for i = 1, name:GetNumPoints() do
					local point, rel, relPoint, x, y = name:GetPoint(i)
					places[i] = ("%s on %s %s %.1f %.1f"):format(point, rel == bar and "container" or rel == bar.healthBar and "bar" or "?",
						relPoint, x, y)
				end
				local t = ns.plateLayoutInner.track[name]
				local inBar = P.Now("all", "layout:name.inbar") and true or false
				r:Verdict(low and top and (low < top - 2) == inBar, ("the big plate's name is where yours is (in the bar: %s; %s; applied %s, game's %s, stretched %s)")
					:format(tostring(inBar), table.concat(places, ", "), tostring(t and t.applied),
						tostring(t and t.anchors and t.anchors[1] and t.anchors[1][1]), tostring(ns.plateLayoutInner.spanned[name] ~= nil)))
			end
			r:Shot("themes", { behind = _G.SettingsPanel })
			local keys = Keys()
			local steps = #ns.Studio.hist
			local before = Snap(keys)
			P.PickTheme("cinematic")
			r:Sleep(0.5)
			local now, edited = ns.PlateQuickThemeNow()
			r:Verdict(now == "cinematic" and not edited, "Cinematic picked reads as it (" .. tostring(now) .. ", edited " .. tostring(edited) .. ")")
			r:Shot("Cinematic picked", { behind = _G.SettingsPanel })
			while #ns.Studio.hist > steps do ns.Studio.Undo() end
			local left = Diff(keys, before, Snap(keys))
			r:Verdict(#left == 0, "Undo: yours back" .. (#left > 0 and ": " .. table.concat(left, " | "):sub(1, 300) or ""))
		end },
		{ key = "keys", title = "the arrow keys, and the keyboard let go", handsOff = true, run = function(r)
			if ns.isRetail then return r:Skip("parts don't move on retail") end
			KeepYours(r)
			ns.db.plateLayoutData, ns.db.plateLayout = nil, true
			Redraw()
			local P = Open(r)
			if not P then return end
			P.OpenPart("name")
			local press = P.keys:GetScript("OnKeyDown")
			if not r:Verdict(press ~= nil and P.keys:IsKeyboardEnabled(), "a part open: the keys are heard") then return end
			P.stage.IsMouseOver = function() return true end
			press(P.keys, "RIGHT")
			local kept1 = not P.keys:GetPropagateKeyboardInput()
			local x = ns.PlateLayoutFor("hostile")
			x = x and x.parts and x.parts.name and x.parts.name.x
			r:Sleep(0.1)
			r:Verdict(x == 1 and kept1, ("Right: the name 1 right (%s), that key kept (%s)"):format(tostring(x), tostring(kept1)))
			r:Verdict(P.keys:GetPropagateKeyboardInput(), "the next key goes on to the game")
			press(P.keys, "W")
			r:Verdict(P.keys:GetPropagateKeyboardInput(), "W goes on to the game")
			P.stage.IsMouseOver = nil
			ns.Studio.Undo()
			press(P.keys, "ESCAPE")
			r:Verdict(P.view.t == "home" and not P.keys:IsKeyboardEnabled(), "Escape: back to the rows, the keyboard let go")
		end },
		{ key = "live", title = "a kind's own sizes on your target's real plate", run = function(r)
			if not Steps.Need(r, "enemyTarget") then return end
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			ns.db.handlePlates, ns.db.handlePlateStyle = true, true
			Redraw()
			P.PickTheme("game")
			r:Sleep(1)
			local plate = C_NamePlate.GetNamePlateForUnit("target")
			if not plate then return r:Skip("your target has no nameplate") end
			local kind = ns.PlateLayoutKindOf and ns.PlateLayoutKindOf("target") or "hostile"
			local other = kind == "hostile" and "neutral" or "hostile"
			local was = PlateNow()
			r:Log("  the game's: " .. Line(was) .. ", a " .. tostring(kind) .. " plate")
			local function Change(id, value, scope)
				P.Write("test", { { P.At(scope, id), value } })
				r:Sleep(ns.PlateChangeTime() + 0.3) -- (a plate moves to its new size, a whole 100% in that time)
				local now = PlateNow()
				r:Log(("  %s %s = %s: %s"):format(scope, id, tostring(value), Line(now)))
				return now
			end
			local function Times(a, b) return a and b and b > 0 and a / b or nil end
			local function Near(a, want) return a ~= nil and math.abs(a - want) < 0.06 end
			local tall = Change("plateStyleHeight", 1.5, kind)
			r:Verdict(Near(Times(tall.tall, was.tall), 1.5), ("its kind's Height 150%%: x %s"):format(tostring(Times(tall.tall, was.tall))))
			r:Shot("your target's plate, Height 150%")
			ns.Studio.Undo()
			r:Sleep(ns.PlateChangeTime() + 0.3)
			local not_ours = Change("plateStyleHeight", 1.5, other)
			r:Verdict(Near(Times(not_ours.tall, was.tall), 1), "another kind's Height leaves it: x " .. tostring(Times(not_ours.tall, was.tall)))
			ns.Studio.Undo()
			r:Sleep(ns.PlateChangeTime() + 0.3)
			local wide = Change("plateStyleWidth", 1.3, kind)
			r:Verdict(Near(Times(wide.wide, was.wide), 1.3), ("its kind's Width 130%%: x %s"):format(tostring(Times(wide.wide, was.wide))))
			r:Shot("your target's plate, Width 130%")
			ns.Studio.Undo()
			r:Sleep(ns.PlateChangeTime() + 0.3)
			local cast = Change("cast:plateCastHeight", 1.6, kind)
			r:Log("  cast bar's height x " .. tostring(Times(cast.cast, was.cast)) .. " (its holder's: the bar itself in the shot, casting)")
			ns.Studio.Undo()
			r:Sleep(ns.PlateChangeTime() + 0.3)
			local back = PlateNow()
			r:Verdict(Near(Times(back.tall, was.tall), 1) and Near(Times(back.wide, was.wide), 1), "all Undone: " .. Line(back))
			if not P.LineOn("target") then P.TurnLine("target") end
			r:Sleep(0.8)
			r:Verdict(P.LineOn("target"), "Target turned on")
			r:Shot("your target's plate, Target on")
			P.Write("test", { { P.At("all", "look:LookTextSize"), 1.4 } })
			r:Sleep(0.6)
			r:Shot("your target's plate, name 140%, Target still on")
			-- (The game's aggro bar color: which clients have the setting, and what it reads.)
			local entry = ns.GamePlateSetting and ns.GamePlateSetting("plateGameThreatBar")
			r:Fields("the game's aggro display", {
				setting = function() return entry and entry.cvar or "none" end,
				now = function() return entry and GetCVar(entry.cvar) end,
				bar = function() return entry and P.TickNow("plateGameThreatBar") end,
			})
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local slow, total, views = 0, 0, 0
			for _, each in ipairs(Views(P)) do
				P.Go(each[2])
				r:Sleep(0.02)
				local at = debugprofilestop()
				P.Draw()
				local ms = debugprofilestop() - at
				views, total, slow = views + 1, total + ms, math.max(slow, ms)
			end
			r:Verdict(slow < 25, ("a view drawn again: %.2f ms on average, %.2f at most, %d views"):format(total / views, slow, views))
			P.Go({ t = "part", part = "health" })
			local at = debugprofilestop()
			P.Write("test", { { P.At("all", "plateStyleHeight"), 1.31 } })
			local ms = debugprofilestop() - at
			ns.Studio.Undo()
			local ok, plates = pcall(C_NamePlate.GetNamePlates)
			r:Verdict(ms < 60, ("one setting changed: %.1f ms with %d plates up"):format(ms, ok and #plates or 0))
		end },
	},
})

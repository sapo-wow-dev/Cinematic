-- /cine debug unitstylepage: Interface > Unit Frames > Style, its two one-page tabs (Style/UnitPage.lua) in the game.
-- Offline (Tools/offline/unitpage.lua) every control changes a setting, is what's drawn, and Undo puts it back; here
-- what only the game shows: real letters, the game's own art on the stage, your real frames, its cost.
--   1 views      every view of both tabs opened: fits, names and controls apart, frames inside the stage (PASS/FAIL), shots
--   2 controls   every control for all, Player and Target (yours, Target & focus) used, then Undone (PASS/FAIL)
--   3 live       the player frame's own name size: the real name grows, the target's setting doesn't; Undo, back (PASS/FAIL)
--   4 cost       ms each view's draw and one setting's change take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.unitStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"

local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
local function Ser(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, words = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Ser(value[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
-- The pages' settings: every unit frame and cast bar one there is.
local function Ours(key)
	return type(key) == "string" and (key:find("^uf%u") or key:find("^plateCast") or key:find("^playerCast") or key == "unitCastStyle")
end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) then made[key] = Ser(value) end end
	return made
end
local function Diff(a, b)
	local words = {}
	for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
	for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	for _, id in ipairs({ "unit", "cast" }) do
		local f = ns.Studio and ns.Studio.frames[id]
		if f and f.refresh then f.refresh() end
	end
end
-- Yours kept, once a run, before the first change; the pages on.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = {}
		for key, value in pairs(ns.db) do if Ours(key) then was[key] = Copy(value) end end
		for _, key in ipairs({ "ufStyle", "unitCastStyle", "playerCastStyle", "styleGeneral" }) do
			if ns.db[key] == nil then was[key] = GONE else was[key] = Copy(ns.db[key]) end
		end
		r:Keep("was", was)
	end
	for _, key in ipairs({ "ufStyle", "unitCastStyle", "playerCastStyle", "styleGeneral" }) do ns.db[key] = true end
	-- (Cast bars that go by the game's look have their controls off, as the player's did in run 1: by All's here.)
	for _, id in ipairs({ "PLAYER", "TARGET" }) do
		ns.db["plateCastOn_" .. id], ns.db["plateCastGameAs_" .. id], ns.db["plateCastFrame_" .. id] = true, false, false
	end
	Redraw()
end
local function Open(r, P)
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, P.PAGE .. ": the page is up") then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local SHOTS = { ["Unit Style"] = { ["home"] = true, ["one:PLAYER"] = true, ["bars:TARGET"] = true, ["portrait:all"] = true, ["name:FOCUS"] = true,
	["border:PET"] = true }, ["Unit Cast Style"] = { ["home"] = true, ["one:PLAYER"] = true, ["text:PLAYER"] = true, ["castColors:all"] = true,
	["icon:TARGET"] = true, ["bar:BOSS"] = true } }
local function Views(P)
	local spec, list = P.spec, { { "home" } }
	for _, t in ipairs(spec.views) do list[#list + 1] = { t, "all" } end
	for _, each in ipairs(spec.ids) do
		list[#list + 1] = { "one", each[1] }
		for _, t in ipairs(spec.views) do
			if not (spec.lacks and spec.lacks(each[1], t)) then list[#list + 1] = { t, each[1] } end
		end
	end
	return list
end
-- A name's line on the first pages: its value or dot and its words apart.
local function Room(line)
	local from, stop = Steps.Num(line.name:GetLeft()), Steps.Num((line.arrow or line.switch):GetLeft())
	if line.sum and (line.sum:GetText() or "") ~= "" then stop = Steps.Num(line.sum:GetLeft()) end
	return from and stop and stop - from - line.name:GetStringWidth()
end

local function Use(r, P, where)
	local used, bad = 0, 0
	local function Try(name, fn)
		used = used + 1
		local before = Snap()
		local ok, err = pcall(fn)
		if not ok then bad = bad + 1 return r:Fail(name .. ": " .. tostring(err)) end
		if #Diff(before, Snap()) == 0 then
			bad = bad + 1
			r:Fail(name .. ": changes nothing")
		else
			ns.Studio.Undo()
			local left = Diff(before, Snap())
			if #left > 0 then bad = bad + 1 r:Fail(name .. ": Undo leaves " .. table.concat(left, " | "):sub(1, 200)) end
		end
		r:Sleep(0.02) -- (a frame between: hands off, no long freeze)
	end
	for _, frame in ipairs(Shown(P).box and Shown(P).box.rows or {}) do
		local row, control = frame.row, frame.control
		local name = where .. " > " .. (row.label or row.l)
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


ns.TestKit.Define({
	name = "unitstylepage",
	key = "unitStylePageTest",
	title = "Unit Frames > Style: the new pages",
	about = "every view of Unit Frames and Cast Bars, every control and its Undo, your real frames, the pages' cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "Style/UnitPage.lua", "Style/UnitStyle.lua", "Style/PlateCastStyle.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = Copy(value) end
		end
		Redraw()
		return "your unit frame and cast bar settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			r:Verdict(ns.db.ownLooksV1 == true, "the update of old looks ran")
			for _, page in ipairs({ ns.unitPage or false, ns.castPage or false }) do
				local P = Open(r, page or nil)
				if not P then return end
				local count, bad = 0, 0
				local function Bad(words) bad = bad + 1 r:Fail(words) end
				for _, each in ipairs(Views(P)) do
					local name = each[1] .. (each[2] and ":" .. each[2] or "")
					local ok, err = pcall(P.Go, { t = each[1], r = each[2] })
					r:Sleep(0.05)
					local shown = ok and Shown(P)
					count = count + 1
					if not shown then
						Bad(name .. ": " .. tostring(err))
					else
						local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
						if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(name, tostring(range))) end
						for _, frame in ipairs(shown.box and shown.box.rows or {}) do
							if frame:IsShown() and frame.row.t ~= "nav" and frame.control.GetLeft then
								local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
								local gap = at and from and at - from - frame.name:GetStringWidth()
								if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(name, frame.row.l, gap and ("%.0f"):format(gap) or "?")) end
							end
						end
						for _, lines in pairs({ shown.looks or {}, shown.kinds or {} }) do
							for key, line in pairs(lines) do
								local gap = Room(line)
								if line:IsVisible() and (not gap or gap < 4) then
									Bad(("%s > %s: name and value %s apart"):format(name, tostring(key), gap and ("%.0f"):format(gap) or "?"))
								end
							end
						end
						for shape, tile in pairs(shown.tiles or {}) do
							if tile.words:GetStringWidth() > tile:GetWidth() and not tile.words:IsTruncated() then Bad(name .. " > " .. shape .. ": its word is wider than its tile") end
						end
						-- (The stage's frames or bars: inside it, none over another, each part with a place.)
						local boxes, k = {}, P.stage:GetEffectiveScale()
						for key, unit in pairs(P.units) do
							if unit:IsShown() then
								local l, b, w, h = unit:GetRect()
								local s = unit:GetEffectiveScale() / k
								if not l then
									Bad(name .. ": " .. key .. " has no place")
								else
									l, b, w, h = l * s, b * s, w * s, h * s
									if l < P.stage:GetLeft() - 0.5 or l + w > P.stage:GetRight() + 0.5 or b < P.stage:GetBottom() - 0.5 or b + h > P.stage:GetTop() + 0.5 then
										Bad(("%s: %s runs out of the stage (%.0f x %.0f)"):format(name, key, w, h))
									end
									for _, o in ipairs(boxes) do
										if l < o[1] + o[3] - 0.5 and o[1] < l + w - 0.5 and b < o[2] + o[4] - 0.5 and o[2] < b + h - 0.5 then
											Bad(("%s: %s over %s"):format(name, key, o[5]))
										end
									end
									boxes[#boxes + 1] = { l, b, w, h, key }
								end
								-- (Run 1: the Bars box left the mana bar out, the Spell name one ran over the bar.)
								local parts, bars, text = unit.holder and unit.holder.unit, unit.spots.bars, unit.spots.text
								if bars and parts and parts.power and parts.power:IsShown() then
									local a, b = Steps.Num(bars:GetBottom()), Steps.Num(parts.power:GetBottom())
									if a and b and math.abs(a - b) > 1 then Bad(("%s: %s's Bars box ends %.1f off the mana bar"):format(name, key, a - b)) end
								end
								local strip = unit.bar and unit.bar.TextBorder
								if text and strip and strip:IsShown() and (Steps.Num(strip:GetAlpha()) or 1) > 0 then
									local a, b = Steps.Num(text:GetTop()), Steps.Num(unit.bar:GetBottom())
									if a and b and a - b > 1 then Bad(("%s: %s's Spell name box is %.1f over the bar"):format(name, key, a - b)) end
								end
								for part, spot in pairs(unit.spots) do
									local w2, h2 = Steps.Num(spot:GetWidth()), Steps.Num(spot:GetHeight())
									if not (w2 and h2 and w2 > 1 and h2 > 1) then Bad(("%s: %s's %s can't be clicked"):format(name, key, part)) end
								end
							end
						end
						if SHOTS[P.PAGE][name] then r:Shot(P.PAGE .. " " .. name, { behind = _G.SettingsPanel }) end
					end
				end
				r:Verdict(bad == 0, ("%s: %d views, %d wrong"):format(P.PAGE, count, bad))
			end
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs({ ns.unitPage or false, ns.castPage or false }) do
				local P = Open(r, page or nil)
				if not P then return end
				for _, id in ipairs({ "all", "PLAYER", "TARGET" }) do
					local used, bad = 0, 0
					for _, view in ipairs(Views(P)) do
						if view[2] == id and view[1] ~= "one" then
							P.Go({ t = view[1], r = id })
							local u, b = Use(r, P, id .. " " .. view[1])
							used, bad = used + u, bad + b
						end
					end
					r:Verdict(used > 5 and bad == 0, ("%s, %s: %d controls used, %d wrong"):format(P.PAGE, id, used, bad))
				end
			end
		end },
		{ key = "live", title = "your real player frame follows its own setting", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r, ns.unitPage)
			if not P then return end
			local text = _G.PlayerName
			if not (text and text.GetFont) then return r:Fail("no PlayerName to read") end
			local function Size() return tonumber((select(2, text:GetFont()))) or 0 end
			P.Write("test", P.Changes("all", { { "ufNameSize", 1 } }))
			P.Write("test", P.Changes("PLAYER", { { "ufNameSize", 1 } }))
			r:Sleep(0.3)
			local at = Size()
			P.Write("test", P.Changes("PLAYER", { { "ufNameSize", 1.4 } }))
			r:Sleep(0.3)
			local big = Size()
			r:Verdict(at > 0 and math.abs(big / at - 1.4) < 0.08, ("Player's own size 140%%: the real name %.1f > %.1f"):format(at, big))
			r:Verdict(P.Value("TARGET", "ufNameSize") == 1 and not P.HasOwn("TARGET", { "ufNameSize" }), "Target's stays at 100%")
			P.Write("test", P.Changes("all", { { "ufNameSize", 0.8 } }))
			r:Sleep(0.3)
			r:Verdict(math.abs(Size() - big) < 0.1 and P.Value("TARGET", "ufNameSize") == 0.8, "all of them at 80%: Player keeps its own, Target follows")
			P.Write("test", P.Clear("PLAYER"))
			r:Sleep(0.3)
			r:Verdict(Size() < at, ("Player's cleared: it follows all (%.1f)"):format(Size()))
		end },
		{ key = "cost", title = "what the pages cost", handsOff = true, run = function(r)
			KeepYours(r)
			for _, page in ipairs({ ns.unitPage or false, ns.castPage or false }) do
				local P = Open(r, page or nil)
				if not P then return end
				local slow, total, views, which, home = 0, 0, 0, "", 0
				for _, each in ipairs(Views(P)) do
					P.Go({ t = each[1], r = each[2] })
					r:Sleep(0.02)
					local at = debugprofilestop()
					P.Draw()
					local ms = debugprofilestop() - at
					views, total = views + 1, total + ms
					if each[1] == "home" then home = ms elseif ms > slow then slow, which = ms, each[1] end
				end
				r:Verdict(slow < 25, ("%s: a view drawn again: %.2f ms on average, %.2f at most (%s), %d views"):format(P.PAGE, total / views, slow, which, views))
				r:Verdict(home < 60, ("%s: the first page, all of them drawn: %.1f ms, once a visit"):format(P.PAGE, home))
				P.Go({ t = P.spec.views[1], r = "all" })
				local at = debugprofilestop()
				P.Write("test", P.Changes("all", { { P == ns.castPage and "plateCastTextSize" or "ufNameSize", 1.25 } }))
				local ms = debugprofilestop() - at
				ns.Studio.Undo()
				r:Verdict(ms < 60, ("%s: one setting changed: %.1f ms"):format(P.PAGE, ms))
			end
		end },
	},
})

-- /cine debug tooltipstylepage: Interface > Mouseover > Tooltip Style, one page (Style/TooltipPage.lua) in the game.
-- Offline (Tools/offline/tooltippage.lua) every control changes a setting and Undo puts it back; here what only the
-- game shows: real letters, the game's own art on the stage, a real tooltip, its cost.
--   1 views      every view opened: fits, names and controls apart, the tooltips inside the stage (PASS/FAIL), shots
--   2 controls   every control used, then Undone (PASS/FAIL)
--   3 live       your own tooltip, really up: the back and the border meet in five looks, its bar and words follow the
--                page, then the game's again (PASS/FAIL), shots
--   4 cost       ms each view's draw, one setting's change and one tooltip dressed take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.tooltipStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"
local SWITCHES = { "tooltipStyle", "styleGeneral", "mouseover" }

local function Ours()
	local keys = {}
	local P = ns.tooltipPage
	for _, part in ipairs(P and P.PARTS or {}) do
		for _, key in ipairs(P.KEYS[part]) do
			keys[key] = true
			local stem = key:match("^(.*)R$")
			if stem and ns.DEFAULTS[stem .. "G"] ~= nil then keys[stem .. "G"], keys[stem .. "B"] = true, true end
		end
	end
	return keys
end
local function Snap()
	local made = {}
	for key in pairs(Ours()) do made[key] = ns.db[key] end
	return made
end
local function Diff(a, b)
	local words = {}
	for key in pairs(Ours()) do if a[key] ~= b[key] then words[#words + 1] = key .. ": " .. tostring(a[key]) .. " > " .. tostring(b[key]) end end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshTooltipStyle then ns.RefreshTooltipStyle() end
end
-- Yours kept, once a run, before the first change; the page on, from its defaults.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = {}
		for key in pairs(Ours()) do was[key] = ns.db[key] == nil and GONE or ns.db[key] end
		for _, key in ipairs(SWITCHES) do was[key] = ns.db[key] == nil and GONE or ns.db[key] end
		r:Keep("was", was)
	end
	for key in pairs(Ours()) do ns.db[key] = ns.DEFAULTS[key] end
	for _, key in ipairs(SWITCHES) do ns.db[key] = true end
	Redraw()
end
local function Open(r)
	local P = ns.tooltipPage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, "the page is up") then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local function Views(P) return { "home", unpack(P.VIEWS) } end
local FULL = { { "tooltipBack", "custom" }, { "tooltipAlpha", 0.6 }, { "tooltipEdge", "custom" }, { "tooltipEdgeSize", 2 }, { "tooltipEdgeR", 0.9 },
	{ "tooltipTextSize", 1.4 }, { "tooltipOutline", 1 }, { "tooltipBar", "top" }, { "tooltipBarHeight", 12 }, { "tooltipBarColor", "custom" },
	{ "tooltipNames", "class" }, { "tooltipGradient", "on" }, { "tooltipBarGround", 0.8 } }
-- How far in from a tooltip's left edge a picture of it starts.
local function In(tip, region)
	local a, b = Steps.Num(tip:GetLeft()), Steps.Num(region and region:GetLeft())
	return a and b and b - a
end
local function SkinOf(tip)
	for _, parent in ipairs({ tip.NineSlice, tip }) do
		for _, child in ipairs({ parent:GetChildren() }) do if child.back and child.border and child.edges then return child end end
	end
end

ns.TestKit.Define({
	name = "tooltipstylepage",
	key = "tooltipStylePageTest",
	title = "Tooltip Style: the new page",
	about = "every view and control with its Undo, your own tooltip in five looks, the page's cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "Style/TooltipPage.lua", "Style/TooltipStyle.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		if GameTooltip then GameTooltip:Hide() end
		if not (extra and extra.was) then return "nothing changed" end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = value end
		end
		Redraw()
		return "your tooltip settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			local function Bad(words) bad = bad + 1 r:Fail(words) end
			-- (Plain, then with every row there is.)
			for turn = 1, 2 do
				if turn == 2 then P.Write("test", FULL) end
				for _, view in ipairs(Views(P)) do
					local name = view .. (turn == 2 and " full" or "")
					local ok, err = pcall(P.Open, view)
					r:Sleep(0.05)
					local shown = ok and Shown(P)
					count = count + 1
					if not shown or P.view ~= view then
						Bad(name .. ": " .. tostring(err or P.view))
					else
						local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
						if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(name, tostring(range))) end
						for _, frame in ipairs(shown.box and shown.box.rows or {}) do
							if frame:IsShown() then
								local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
								local gap = at and from and at - from - frame.name:GetStringWidth()
								if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(name, frame.row.l, tostring(gap))) end
							end
						end
						for key, line in pairs(shown.parts or {}) do
							local from, stop = Steps.Num(line.name:GetLeft()), Steps.Num(line.sum:GetLeft())
							local gap = from and stop and stop - from - line.name:GetStringWidth()
							if (line.sum:GetText() or "") ~= "" and (not gap or gap < 4) then Bad(("%s > %s: name and value %s apart"):format(name, key, tostring(gap))) end
						end
						local scale, last = P.sample:GetEffectiveScale() / P.stage:GetEffectiveScale(), nil
						for i, tip in ipairs(P.sample.tips) do
							for part, frame in pairs({ tip = tip, bar = tip.bar and tip.bar:IsShown() and tip.bar or nil }) do
								local l, b, w, h = frame:GetRect()
								if not l then
									Bad(("%s: tooltip %d's %s has no place"):format(name, i, part))
								else
									l, b, w, h = l * scale, b * scale, w * scale, h * scale
									if l < P.stage:GetLeft() or l + w > P.stage:GetRight() or b < P.stage:GetBottom() or b + h > P.stage:GetTop() then
										Bad(("%s: tooltip %d's %s runs out of the stage (%.0f x %.0f)"):format(name, i, part, w, h))
									end
									if part == "tip" then
										if last and l < last + 4 then Bad(("%s: tooltip %d over the one before"):format(name, i)) end
										last = l + w
									end
								end
							end
						end
						for i, tip in ipairs(P.sample.tips) do
							local skin = tip.NineSlice and SkinOf(tip)
							local border = skin and skin.border:IsShown() and skin.border
							local px = border and ns.UnitsToPixels and ns.UnitsToPixels(border, border.lines[1]:GetHeight())
							if px and math.abs(px - math.floor(px + 0.5)) > 0.02 then Bad(("%s: tooltip %d's border %.2f pixels"):format(name, i, px)) end
						end
						r:Shot("Tooltip Style " .. name, { behind = _G.SettingsPanel })
					end
				end
			end
			ns.Studio.Undo()
			P.Home()
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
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
				P.Draw()
				r:Sleep(0.02) -- (a frame between: hands off, no long freeze)
			end
			-- (Plain, then with every row there is.)
			for turn = 1, 2 do
				if turn == 2 then P.Write("test", FULL) end
				for _, view in ipairs(P.VIEWS) do
					P.Open(view)
					for _, frame in ipairs(Shown(P).box.rows) do
						local row, control = frame.row, frame.control
						local name = view .. " > " .. row.l
						if frame:IsShown() and row.t == "seg" then
							for _, b in ipairs(control.buttons) do
								if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) break end
							end
						elseif frame:IsShown() and row.t == "col" then
							Try(name, function() control.dots[6]:Click() end)
						elseif frame:IsShown() and row.t == "slide" then
							Try(name, function()
								local slider = control.slider
								local low, high = slider:GetMinMaxValues()
								slider:SetValue(low + (high - low) * (math.abs(slider:GetValue() - low) < (high - low) * 0.5 and 0.75 or 0.25))
								slider:GetScript("OnMouseUp")(slider, "LeftButton")
							end)
						end
					end
				end
			end
			ns.Studio.Undo()
			r:Verdict(used > 20 and bad == 0, ("%d controls used, %d wrong"):format(used, bad))
		end },
		{ key = "live", title = "a real tooltip follows the page", handsOff = true, run = function(r)
			KeepYours(r)
			local P = ns.tooltipPage
			if not P then return r:Skip("no page: Style left out") end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then HideUIPanel(_G.SettingsPanel) end
			local tip = GameTooltip
			local bar = _G.GameTooltipStatusBar or tip.StatusBar
			local lines = 0
			local function Up()
				tip:SetOwner(UIParent, "ANCHOR_NONE")
				tip:ClearAllPoints()
				tip:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
				tip:SetUnit("player")
				tip:Show()
				r:Sleep(0.15)
			end
			-- (Kept up through the shot: in a crowd the game took it away again before 4 of 5 were taken, qb000 on Forever.)
			local function Shot(name)
				local again, on = 0, true
				local ticker = C_Timer.NewTicker(0.03, function()
					if not on then return end
					local owner = tip:GetOwner()
					if not tip:IsShown() or owner ~= UIParent or tip:NumLines() < lines then
						again = again + 1
						tip:SetOwner(UIParent, "ANCHOR_NONE")
						tip:ClearAllPoints()
						tip:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
						tip:SetUnit("player")
						tip:Show()
					end
				end)
				r:Shot(name)
				on = false
				ticker:Cancel()
				r:Log(("%s: up %s, %s lines, bar %s, put up again %d times"):format(name, tostring(tip:IsShown()), tostring(tip:NumLines()),
					tostring(bar and bar:IsShown()), again))
			end
			local function Set(back, edge)
				ns.db.tooltipBack, ns.db.tooltipEdge = back, edge
				Redraw()
				Up()
			end
			Up()
			if not r:Verdict(tip:IsShown() and tip.NineSlice and tip.NineSlice.Center, "your tooltip is up, with the game's back") then return end
			local center = tip.NineSlice.Center
			lines = tip:NumLines() or 0
			local usual = In(tip, center)
			local size = select(2, _G.GameTooltipText:GetFont())
			r:Log(("the game's back starts %s in; words %s high; bar %s high"):format(tostring(usual), tostring(size), tostring(bar and Steps.Num(bar:GetHeight()))))
			if not r:Verdict(usual, "its place can be read") then return end
			Shot("tooltip the game's")
			Set("dark", "game")
			local skin = SkinOf(tip)
			if not r:Verdict(skin ~= nil and skin:IsShown(), "our back is on it") then return end
			r:Verdict(math.abs((In(tip, skin.back) or 99) - usual) < 0.6, ("Dark in the game's border: %.1f in, the game's %.1f"):format(In(tip, skin.back) or -1, usual))
			Shot("tooltip dark, game's border")
			for _, edge in ipairs({ "thin", "colored" }) do
				Set("game", edge)
				local line, back = In(tip, skin.border.lines[3]), In(tip, center)
				r:Verdict(line and back and math.abs(line - back) < 0.6, ("the game's back meets the border (%s): %.1f, %.1f in"):format(edge, line or -1, back or -1))
				Shot("tooltip the game's back, border " .. edge)
			end
			Set("dark", "thin")
			r:Verdict(math.abs((In(tip, skin.border.lines[3]) or 0) - (In(tip, skin.back) or 99)) < 0.6, "Dark meets a thin border")
			ns.db.tooltipTextSize, ns.db.tooltipBar, ns.db.tooltipBarHeight = 1.3, "top", 12
			Redraw()
			Up()
			local now = select(2, _G.GameTooltipText:GetFont())
			r:Verdict(math.abs(now / size - 1.3) < 0.03, ("words at 130%%: %.1f > %.1f"):format(size, now))
			if bar then
				local low, top = Steps.Num(bar:GetBottom()), Steps.Num(tip:GetTop())
				r:Verdict(low and top and low >= top, "its health bar is above it")
				r:Verdict(math.abs((Steps.Num(bar:GetHeight()) or 0) - 12) < 0.6, "its health bar is 12 high")
			end
			Shot("tooltip dark, thin, big words, bar above")
			for key in pairs(Ours()) do ns.db[key] = ns.DEFAULTS[key] end
			Set("game", "game")
			r:Verdict(math.abs((In(tip, center) or 99) - usual) < 0.1 and not skin:IsShown(), "the game's look again: its back where it was, ours gone")
			r:Verdict(math.abs(select(2, _G.GameTooltipText:GetFont()) - size) < 0.1, "its words their size again")
			tip:Hide()
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local slow, total, views, which = 0, 0, 0, ""
			for _, view in ipairs(Views(P)) do
				P.Open(view)
				r:Sleep(0.02)
				local at = debugprofilestop()
				P.Draw()
				local ms = debugprofilestop() - at
				views, total = views + 1, total + ms
				if ms > slow then slow, which = ms, view end
			end
			r:Verdict(slow < 25, ("a view drawn again: %.2f ms on average, %.2f at most (%s), %d views"):format(total / views, slow, which, views))
			local at = debugprofilestop()
			P.Write("test", { { "tooltipEdge", "thin" } })
			local ms = debugprofilestop() - at
			r:Verdict(ms < 60, ("one setting changed: %.1f ms"):format(ms))
			at = debugprofilestop()
			for _ = 1, 100 do ns.RefreshTooltipStyle() end
			r:Log(("every tooltip dressed: %.3f ms"):format((debugprofilestop() - at) / 100))
			ns.Studio.Undo()
			P.Home()
		end },
	},
})

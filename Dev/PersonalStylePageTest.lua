-- /cine debug personalstylepage: Interface > Personal Resources > Style, one page (Style/PersonalPage.lua) in the game.
-- Offline (Tools/offline/personalpage.lua) every control changes a setting and Undo puts it back; here what only the
-- game shows: real letters, the game's own art on the stage, your real bars, its cost.
--   1 views      every view opened: fits, names and controls apart, the bars inside the stage (PASS/FAIL), shots
--   2 controls   every control used, then Undone (PASS/FAIL)
--   3 live       your real health and power bars: a height, a texture and a border of ours, then the game's (PASS/FAIL)
--   4 form       a druid on WoW Forever: the real second mana bar the same, and after the game hangs it anew; kept the
--                game's for who had the page on before (PASS/FAIL). Anyone else: skipped
--   5 cost       ms each view's draw and one setting's change take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.personalStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"

local function Ours(key) return type(key) == "string" and (key:find("^prd%u") or key == "styleGeneral") end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) then made[key] = value end end
	return made
end
local function Diff(a, b)
	local words = {}
	for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. tostring(value) .. " > " .. tostring(b[key]) end end
	for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. tostring(value) end end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshPersonalStyle then ns.RefreshPersonalStyle() end
end
-- Yours kept, once a run, before the first change; the page on, from its defaults.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = Snap()
		for _, key in ipairs({ "prdStyle", "styleGeneral" }) do if was[key] == nil then was[key] = GONE end end
		r:Keep("was", was)
		-- (qbbaf, 2026-12-25: the game's display off, its off card over the page: every check passed, no shot showed it.)
		if GetCVar("nameplateShowSelf") == "0" then
			r:Keep("showSelf", "0")
			SetCVar("nameplateShowSelf", "1")
			r:Log("the game's Personal Resource Display was off: on for the run")
			r:Sleep(0.5)
		end
	end
	-- (The page's own alone: not which bars are up, or when.)
	for key in pairs(Snap()) do
		local part = key:match("^prd(%u%l+)")
		if key:find("^prdMana[CRGBHW]%l*") and key ~= "prdManaRecent" or part and part ~= "Mana" and part ~= "Keep" and part ~= "Style" then
			ns.db[key] = ns.DEFAULTS[key]
		end
	end
	ns.db.prdStyle, ns.db.styleGeneral = true, true
	if ns.PERSONAL_MANA then ns.db.prdMana = true end
	Redraw()
end
local function Open(r)
	local P = ns.personalPage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	-- (Seen, not only shown: an off card fades the page under it, and ns.PageOffCardWanted doesn't count the game's own option.)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() and (Steps.Num(P.under:GetEffectiveAlpha()) or 0) > 0.9 end, 0.3, 6, 0.1)
	if not r:Verdict(up, ("the page is up (alpha %s, the game's display %s)"):format(
		P.under and Steps.Show(P.under:GetEffectiveAlpha()) or "none", tostring(GetCVar("nameplateShowSelf")))) then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local function Views(P)
	local list = { "home", "bars", "border" }
	for _, part in ipairs(P.PARTS) do list[#list + 1] = part end
	return list
end
-- A name's line on the first page: its words and its value apart.
local function Room(line)
	local from, stop = Steps.Num(line.name:GetLeft()), Steps.Num(line.arrow:GetLeft())
	if (line.sum:GetText() or "") ~= "" then stop = Steps.Num(line.sum:GetLeft()) end
	return from and stop and stop - from - line.name:GetStringWidth()
end
local function Fill(bar)
	local fill = bar:GetStatusBarTexture()
	return tostring(fill and (fill:GetAtlas() or fill:GetTexture()))
end
-- One real bar at a look of ours, then the game's again. stem: its settings' name; frame: whose height it takes.
local function Dressed(r, name, bar, frame, stem, P)
	local high, art = Steps.Num(frame:GetHeight()), Fill(bar)
	if not r:Verdict(high and high > 0, name .. ": its height can be read") then return end
	P.Write("test", { { stem .. "Height", 1.6 }, { "prdTexture", "smooth" }, { "prdBorder", "thin" } })
	r:Sleep(0.3)
	local now = Steps.Num(frame:GetHeight()) or 0
	r:Verdict(math.abs(now / high - 1.6) < 0.08, ("%s at 160%%: %.1f > %.1f high"):format(name, high, now))
	r:Verdict(Fill(bar) ~= art, name .. ": its fill is ours (" .. Fill(bar) .. ")")
	return function()
		r:Verdict(math.abs((Steps.Num(frame:GetHeight()) or 0) - high) < 0.6 and Fill(bar) == art,
			("%s after Undo: the game's again (%.1f high, %s)"):format(name, Steps.Num(frame:GetHeight()) or 0, Fill(bar)))
	end
end

ns.TestKit.Define({
	name = "personalstylepage",
	key = "personalStylePageTest",
	title = "Personal Resources > Style: the new page",
	about = "every view and control with its Undo, your real bars, a druid's second mana bar, the page's cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "Style/PersonalPage.lua", "Style/PersonalStyle.lua", "Style/PersonalMana.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		if extra.showSelf then SetCVar("nameplateShowSelf", extra.showSelf) end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = value end
		end
		Redraw()
		return "your personal resource settings back" .. (extra.showSelf and ", the game's display off again" or "")
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			r:Verdict(ns.db.personalFormV1 == true, "the update of old looks ran")
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			local function Bad(words) bad = bad + 1 r:Fail(words) end
			-- (Plain, then with every row there is.)
			for turn = 1, 2 do
				if turn == 2 then
					P.Write("test", { { "prdTexture", "smooth" }, { "prdGradient", "on" }, { "prdPowerGradient", "shade" }, { "prdBorder", "custom" },
						{ "prdBorderSize", 2 }, { "prdHealthColor", "class" }, { "prdPiecesScale", 1.2 } })
				end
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
						for _, lines in ipairs({ shown.looks or {}, shown.parts or {} }) do
							for key, line in pairs(lines) do
								local gap = Room(line)
								if not gap or gap < 4 then Bad(("%s > %s: name and value %s apart"):format(name, tostring(key), tostring(gap))) end
							end
						end
						local scale, last = P.sample:GetEffectiveScale() / P.stage:GetEffectiveScale(), nil
						for _, part in ipairs({ "health", "power", "form", "pieces", "mana" }) do
							local bar = P.sample[part]
							if bar:IsShown() then
								local l, b, w, h = bar:GetRect()
								if not l then
									Bad(name .. ": " .. part .. " has no place")
								else
									l, b, w, h = l * scale, b * scale, w * scale, h * scale
									if l < P.stage:GetLeft() or l + w > P.stage:GetRight() or b < P.stage:GetBottom() or b + h > P.stage:GetTop() then
										Bad(("%s: %s runs out of the stage (%.0f x %.0f)"):format(name, part, w, h))
									end
									if last and b + h > last + 0.5 then Bad(name .. ": " .. part .. " over the one above it") end
									last = b
								end
							end
						end
						if turn == 1 and view ~= "bars" and view ~= "border" or turn == 2 and (view == "home" or view == "bars" or view == "border") then
							r:Shot("Personal Style " .. name, { behind = _G.SettingsPanel })
						end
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
			for _, view in ipairs(Views(P)) do
				if view ~= "home" then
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
			r:Verdict(used > 10 and bad == 0, ("%d controls used, %d wrong"):format(used, bad))
		end },
		{ key = "live", title = "your real bars follow the page", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local root = _G.PersonalResourceDisplayFrame
			local holder = root and root.HealthBarsContainer
			if not (holder and holder.healthBar and root.PowerBar) then return r:Skip("no personal resource display here") end
			local health = Dressed(r, "health bar", holder.healthBar, holder, "prdHealth", P)
			if health then ns.Studio.Undo() r:Sleep(0.3) health() end
			local power = Dressed(r, "power bar", root.PowerBar, root.PowerBar, "prdPower", P)
			if power then ns.Studio.Undo() r:Sleep(0.3) power() end
		end },
		{ key = "form", title = "a druid's second mana bar", handsOff = true, run = function(r)
			if not ns.PersonalFormMana() then return r:Skip("a druid's on WoW Forever alone") end
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local root = _G.PersonalResourceDisplayFrame
			local bar = root and root.AlternatePowerBar
			if not r:Verdict(bar ~= nil and bar.GetStatusBarTexture ~= nil, "the game's second mana bar is there") then return end
			r:Log(("second mana bar: shown %s, protected %s"):format(tostring(ns.Flag(bar:IsShown())), tostring(ns.Flag(bar:IsProtected()))))
			local Back = Dressed(r, "second mana bar", bar, bar, "prdForm", P)
			if not Back then return end
			P.Write("test", { { "prdManaColor", "custom" }, { "prdManaR", 0.2 }, { "prdManaG", 0.9 }, { "prdManaB", 0.4 } })
			-- (As the game does on a form change: hung anew, colored again.)
			root:UpdateAdditionalBarAnchors()
			bar:SetStatusBarColor(0, 0, 1)
			local red, green = bar:GetStatusBarColor()
			r:Verdict(math.abs((Steps.Num(green) or 0) - 0.9) < 0.02 and math.abs((Steps.Num(red) or 0) - 0.2) < 0.02, "its color is ours after the game's own")
			local _, _, _, _, y = bar:GetPoint(1)
			if ns.Flag(bar:IsShown()) then
				r:Verdict(math.abs((Steps.Num(y) or 0) + 3) < 0.6, ("hung at the border's gap after the game's own (%s)"):format(tostring(y)))
				r:Shot("second mana bar, real", {})
			else
				r:Log("not in a form: its place not checked")
			end
			ns.Studio.Undo()
			ns.Studio.Undo()
			r:Sleep(0.3)
			Back()
			-- Who had the page on before: the game's, till the first change.
			ns.db.prdFormMana, ns.db.prdTexture = false, "smooth"
			Redraw()
			local art = Fill(bar)
			P.Write("test", { { "prdPowerHeight", 1.2 } })
			r:Verdict(ns.db.prdFormMana == true and Fill(bar) ~= art, ("kept the game's (%s) till the first change (%s)"):format(art, Fill(bar)))
			ns.Studio.Undo()
			r:Verdict(ns.db.prdFormMana == false and Fill(bar) == art, "Undo: the game's again")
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
			P.Write("test", { { "prdHealthHeight", 1.25 } })
			local ms = debugprofilestop() - at
			ns.Studio.Undo()
			r:Verdict(ms < 60, ("one setting changed: %.1f ms"):format(ms))
			P.Home()
		end },
	},
})

-- Nameplates > Style's one page (Plates/PlatePage.lua, PlatePageMore.lua), in the Menu Lab's window with the
-- game's plate parts: every view opens clean and fits, every control changes a saved setting, shows it, and
-- Undo puts all of it back; themes and Yours; the old pages' names; a part dragged.
--   python -I Tools/offline/many.py --all "platepage forever views" "platepage forever all" \
--     "platepage forever hostile" "platepage forever player" "platepage forever smart" "platepage retail all" ...
-- arg 3: a language (long: every text a third longer; deDE...), for views: names and controls still apart.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
-- arg 2: views, smart, all, hostile, neutral, friendly or player (the plates asked for). About 20 s each at most.
--   kit   /cine debug platestyle (Dev/PlateStylePageTest.lua) itself, in pretend time: its verdicts, nothing left changed.
--   cost  ms and garbage: the page made, a view drawn again, one setting changed.
local client, what, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3]
local out = "Tools/style-lab/out/platepage-" .. client .. "-" .. what .. (lang or "") .. ".json"
local real = dofile
dofile = function(p, ...)
	local r = real(p, ...)
	if p:find("offline/load.lua", 1, true) then
		return function(c, toc, on)
			return r(c, toc, function(...)
				if on then on(...) end
				local parts = real("Tools/offline/gameplate_parts.lua")(function() end)
				local old = parts.Parts
				-- the parts with the lab's true sizes, anchored as Blizzard_NamePlateUnitFrame.lua does (name above the bar)
				parts.Parts = function(copy)
					old(copy)
					local hb, cb = copy.HealthBarsContainer, copy.CastBarsContainer
					local bar, cast = hb.healthBar, cb.castBar
					for _, r2 in ipairs({ hb, bar, bar.bgTexture, bar.deselectedOverlay, bar.selectedBorder, cb }) do rawset(r2, "GetSize", nil) end
					for _, m in ipairs({"GetWidth","GetStatusBarTexture","SetStatusBarTexture","SetStatusBarColor","GetStatusBarColor"}) do rawset(bar, m, nil) end bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar") cast:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar") cast:SetStatusBarColor(1,.7,0) cast:SetMinMaxValues(0,1) cast:SetValue(.6) cast.Icon:SetColorTexture(.6,.3,.1,1) rawset(hb, "GetNumPoints", nil)
					rawset(cast, "GetHeight", nil) rawset(cast.Text, "GetTop", nil) rawset(cast.Text, "GetBottom", nil)
					copy.name:SetFontObject("GameFontHighlight") cast.Text:SetFontObject("GameFontHighlightSmall")
					copy.PlayerLevelDiffFrame.playerLevelDiffText:SetFontObject("GameFontHighlightSmall")
					copy.PlayerLevelDiffFrame.playerLevelDiffText:SetPoint("CENTER")
					copy.SoftTargetFrame:SetSize(24, 24) copy.SoftTargetFrame:SetPoint("BOTTOM", copy, "TOP", 0, -8)
					copy.RaidTargetFrame:SetSize(22, 22) copy.ClassificationFrame:SetSize(20, 20)
					copy.ClassificationFrame:SetPoint("RIGHT", copy.RaidTargetFrame, "LEFT")
					copy.AurasFrame:SetAllPoints(copy)
					local A = copy.AurasFrame
					A.DebuffListFrame:SetSize(1, 20) A.DebuffListFrame:SetPoint("LEFT", hb, "LEFT")
					A.BuffListFrame:SetSize(1, 20) A.BuffListFrame:SetPoint("RIGHT", copy.ClassificationFrame, "LEFT", -5, 0)
					A.CrowdControlListFrame:SetSize(1, 20)
					function copy:UpdateControlAnchors()
						local l = self.AurasFrame.CrowdControlListFrame l:ClearAllPoints()
						if self.PlayerLevelDiffFrame:IsShown() then l:SetPoint("LEFT", self.PlayerLevelDiffFrame, "RIGHT", 5, 0) else l:SetPoint("LEFT", hb, "RIGHT", 5, 0) end
					end
					function cast:ApplyStyleAndAnchoring()
						local s = NamePlateSetupOptions
						for _, x in ipairs({ self, self.Icon, self.Text, self.BorderShield }) do x:ClearAllPoints() end
						self.Icon:SetSize(s.castIconHeight, s.castIconHeight) self.BorderShield:SetSize(10, 12)
						self.Icon:SetPoint("BOTTOMLEFT", cb, "BOTTOMLEFT", 0, 0)
						self:SetPoint("BOTTOM", self.Icon, "TOP", 0, 0) self:SetPoint("LEFT", cb, "BOTTOMLEFT", 0, 0) self:SetPoint("RIGHT", cb, "BOTTOMRIGHT", 0, 0)
						self:SetHeight(s.castBarHeight) self.Text:SetPoint("LEFT", self.Icon, "RIGHT", 2, 0) self.BorderShield:SetPoint("RIGHT", self.Icon, "RIGHT", 0, 0)
					end
					function copy:UpdateAnchors()
						local s = NamePlateSetupOptions
						local lev = self.PlayerLevelDiffFrame
						lev:ClearAllPoints() lev:SetSize(s.playerLevelDiffWidth, s.playerLevelDiffHeight) lev:SetPoint("LEFT", bar, "RIGHT", 5, 0)
						cb:ClearAllPoints() cb:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", s.insetWidth, 0) cb:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -s.insetWidth, 0)
						cb:SetHeight(s.castBarHeight + s.castIconHeight) cast:ApplyStyleAndAnchoring()
						hb:ClearAllPoints() hb:SetPoint("BOTTOMLEFT", cb, "TOPLEFT", 0, s.castBarToHealthBarSpacing)
						hb:SetPoint("BOTTOMRIGHT", cb, "TOPRIGHT", -s.playerLevelDiffWidth - 5, s.castBarToHealthBarSpacing) hb:SetHeight(s.healthBarHeight)
						bar:ClearAllPoints() bar:SetAllPoints(hb)
						bar.bgTexture:ClearAllPoints() bar.bgTexture:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 3) bar.bgTexture:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
						bar.bgTexture:SetColorTexture(0, 0, 0, .6)
						self.name:ClearAllPoints() self.name:SetPoint("BOTTOMLEFT", hb, "TOPLEFT", 0, 2) self.name:SetPoint("BOTTOMRIGHT", hb, "TOPRIGHT", s.playerLevelDiffWidth + 5, 2)
						self.RaidTargetFrame:ClearAllPoints() self.RaidTargetFrame:SetPoint("RIGHT", hb, "LEFT", 0, 0)
						self.AurasFrame.DebuffListFrame:SetPoint("BOTTOM", self.name, "TOP", 0, 4)
						self:UpdateControlAnchors()
					end
					local apply = copy.ApplyFrameOptions
					copy.ApplyFrameOptions = function(self, ...) apply(self, ...) self:UpdateAnchors() end
				end
				parts.Install()
			end)
		end
	end
	return r
end
-- every control used once: it changes something, reads back, and Undo puts everything back

local fails, tried = 0, 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 end
	if not ok or what == "views" then print((ok and "PASS " or "FAIL ") .. text .. (not ok and more and " (" .. more .. ")" or "")) end
end
-- A value as words; empty tables in it as none (a layout begun and put back, the game's options' kept bits).
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do
		local each = Ser(v[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), ns.platePage
	-- (The game's ticks keep what's written, as the game's do: the harness always reads them on.)
	local bits = {}
	C_CVar.GetCVarBitfield = function(cvar, index)
		local value = bits[cvar .. index]
		if value == nil then return true end
		return value
	end
	C_CVar.SetCVarBitfield = function(cvar, index, on) bits[cvar .. index] = on end
	local warned = #wow.warnings
	ns.OpenOptions("Nameplate Style")
	Flush(SettingsPanel, 0.6)
	Check(P.under and P.under:IsVisible(), "the page opens")
	-- (Easier to read, 2026-12-24: names at 16, values at 14, two columns, a heading each, the off switch brighter.)
	if what == "views" then
		local home = P.pages.home
		local target = home.lines.target
		local function Points(text) return select(2, text:GetFont()) end
		Check(Points(home.theme.name) == 16 and Points(target.name) == 16, "the rows' names at 16", tostring(Points(target.name)))
		Check(Points(home.theme.sum) == 14, "the rows' values at 14", tostring(Points(home.theme.sum)))
		Check(target:GetWidth() == 299 and home.theme:GetWidth() == 299 and target:GetLeft() > home.theme:GetRight(),
			"two columns, apart", tostring(target:GetWidth()))
		-- (Each row's name clear of each value it can have, two dots too: as the page sets it, then its own again.)
		local dots = { { 1, 0, 0 }, { 0, 1, 0 } }
		local function Clear(key, row, words, colors)
			for _, word in ipairs(words) do
				row:SetSummary(word ~= "" and ns.L[word] or "", colors)
				local wide = math.min(row.sum:GetStringWidth(), row.sum:GetWidth() > 0 and row.sum:GetWidth() or math.huge)
				local stop = select(4, row.sum:GetPoint(1)) + row:GetWidth() - wide
				Check(stop - 14 - row.name:GetStringWidth() >= 4, "main page > " .. key .. " = " .. word .. ": name and value apart",
					("%.0f"):format(stop - 14 - row.name:GetStringWidth()))
			end
			row:SetSummary("")
		end
		Clear("Theme", home.theme, { "Default", "Yours" })
		Clear("Size and spacing", home.size, { "Small", "Medium", "Large", "Extra large", "Huge", "Default" })
		for key, row in pairs(home.lines) do Clear(key, row, { "The game's", "Arrow", "Chevron", "Glow", "" }, dots) end
		P.Draw()
		Check(home.theme.sumFont == nil and select(2, home.theme.sum:GetFont()) == 14, "a value that fits: its usual size again")
		Check(home.theme.sum:GetText() == ns.L["Default"] and home.size.sum:GetText() == ns.L["Default"], "nothing changed reads Default",
			tostring(home.theme.sum:GetText()))
		target.switch:SetValue(false)
		local off = target.switch.knob:GetVertexColor()
		target.switch:SetValue(true)
		local on = target.switch.knob:GetVertexColor()
		Check(math.abs(off - 0.78) < 0.01 and on > 0.9, "a switch: off brighter, on as everywhere", tostring(off) .. " " .. tostring(on))
		Check(home.titles[1]:IsShown() and home.titles[2]:IsShown(), "both headings show")
		local was = db.plateMarks
		db.plateMarks = false
		P.Draw()
		Check(home.smartOff:IsVisible() and not home.titles[2]:IsShown(), "Smart off: its one row, no heading over it")
		db.plateMarks = was
		P.Draw()
		Check(home.titles[2]:IsShown(), "Smart on again: the heading back")
	end
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			local words = key ~= "log" and Ser(value) or "{}"
			if words ~= "{}" then made[key] = words end
		end
		return made
	end
	local function Diff(a, b)
		local words = {}
		for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
		for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
		return words
	end
	local function Try(name, fn)
		local before = Snap()
		tried = tried + 1
		local ok, err = pcall(fn)
		if not ok then return Check(false, name, tostring(err)) end
		if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
		ns.Studio.Undo()
		local left = Diff(before, Snap())
		Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
	end
	local function Shown()
		for _, page in pairs(P.pages) do if page:IsShown() then return page end end
	end
	local function UseRows(where)
		for _, frame in ipairs(Shown().box and Shown().box.rows or {}) do
			local row, control = frame.row, frame.control
			local name = where .. " > " .. row.l
			if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) then
				if row.t == "sw" then
					Try(name, function() control:Click() end)
					-- (Both ways: a click turns it over, the next one back. "off" once wrote on, 2026-12-24.)
					Flush(SettingsPanel, 0.1)
					local was = P.RowNow(row, P.scope)
					control:Click()
					Flush(SettingsPanel, 0.1)
					local over, shows = P.RowNow(row, P.scope), control.value
					control:Click()
					Flush(SettingsPanel, 0.1)
					local back = P.RowNow(row, P.scope)
					Check((over == row.yes) ~= (was == row.yes) and (back == row.yes) == (was == row.yes), name .. ": two clicks, over and back",
						tostring(was) .. " > " .. tostring(over) .. " > " .. tostring(back))
					Check(shows == (over == row.yes), name .. ": shows what it's set to", tostring(shows))
					ns.Studio.Undo()
					ns.Studio.Undo()
					Flush(SettingsPanel, 0.1)
				elseif row.t == "seg" then
					local any = false
					for _, b in ipairs(control.buttons) do any = any or b:IsShown() and b.on end
					Check(any, name .. ": what it is now is picked")
					for _, b in ipairs(control.buttons) do
						if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) end
					end
				elseif row.t == "col" then
					for i, b in ipairs(control.dots) do
						if (i == 1 or i == 6) and not b.on and not b.more then Try(name .. " dot " .. i, function() b:Click() end) end
					end
				elseif row.t == "slide" then
					Try(name, function()
						local s = control.slider
						local lo, hi = s:GetMinMaxValues()
						s:SetValue(lo + (hi - lo) * 0.75)
						s:GetScript("OnMouseUp")(s, "LeftButton")
					end)
				elseif row.t == "sel" then
					local words = control.words:GetText() or ""
					Check(words ~= "" and not words:find("^%l"), name .. ": its value has a name", words)
					Try(name, function()
						local open, pick = ns.Studio.C.OpenList, nil
						ns.Studio.C.OpenList = function(_, list, now, onPick) pick = { list, now, onPick } end
						control:Click()
						ns.Studio.C.OpenList = open
						for _, option in ipairs(pick[1]) do
							if option.value ~= pick[2] and option.value ~= nil then return pick[3](option.value) end
						end
					end)
				end
			end
		end
	end
	if what == "smart" then
		for _, line in ipairs({ "target", "mouseover", "focus", "aggro", "far", "tapped", "own" }) do
			P.Go({ t = "smart", line = line })
			if line ~= "own" then
				Try(line .. " switch", function() Shown().head.switch:Click() end)
				if line == "aggro" then P.Go({ t = "smart", line = line }) UseRows("smart aggro, the game's") end
				if line == "aggro" and Shown().box.rows[1]:IsShown() then Shown().box.rows[1].control.buttons[1]:Click() end
				if not P.LineOn(line) then P.TurnLine(line) end
				Check(P.LineOn(line), line .. " on")
			end
			UseRows("smart " .. line)
		end
		-- (Target on: Out of range's mark is the target's own.)
		P.Write("test", { { "targetOutOfRangeMarkShow", true } })
		P.Go({ t = "smart", line = "target" })
		Shown().box.rows[1].control.buttons[4]:Click()
		Check(db.targetArrowStyle == "glow" and db.targetOutOfRangeMarkStyle == "glow", "out of range follows the target's mark")
		-- Far away's row: made in its place, over the plain rows, under the target's.
		local order = "," .. db.markOrder .. ","
		local far, target = order:find(",allPast30y,", 1, true), order:find(",target,", 1, true)
		Check(far and target and target < far, "Far away's row sits under the target's", db.markOrder)
	elseif what ~= "views" and what ~= "kit" and what ~= "cost" then
		-- (My own border: its size and color there only while it's picked, for All plates or this kind. B161.)
		for part, stem in pairs({ health = "look:LookBorder", cast = "cast:plateCastBorder" }) do
			P.OpenPart(part, true)
			P.scope = what
			local function Rows()
				P.Draw()
				local n = 0
				for _, frame in ipairs(Shown().box.rows) do
					if frame:IsShown() and (frame.row.l == "Border size" or frame.row.l == "Border color") then n = n + 1 end
				end
				return n
			end
			local field = P.At(what, stem)
			local was = field.get()
			field.set("thin")
			Check(Rows() == 0, what .. " " .. part .. ": a thin border has no size or color row")
			field.set("custom")
			Check(Rows() == 2, what .. " " .. part .. ": My own has its size and color", tostring(Rows()))
			UseRows(what .. " " .. part .. ".more, My own border")
			field.set(was)
			P.Home()
		end
		for part, pages in pairs(P.ROWS) do
			for page = 1, #pages do
				P.Home()
				P.OpenPart(part, page == 2 or nil)
				if Shown().kind or what == "all" then
					P.scope = what
					P.Draw()
					local where = what .. " " .. part .. (page == 2 and ".more" or "")
					UseRows(where)
					local head = Shown().head
					if page == 1 and head.switch:IsShown() and head.switch:IsEnabled() then
						Try(where .. " switch", function() head.switch:Click() end)
					end
				end
			end
		end
	else
		-- Every view: no error, nothing past the page's bottom or the row's right.
		local bottom = P.canvas:GetBottom()
		local function View(name, view)
			local ok, err = pcall(function() P.Go(view) Flush(SettingsPanel, 0.1) end)
			local page = ok and Shown()
			Check(ok, name .. " opens", tostring(err))
			if not page then return end
			local low
			for _, box in ipairs({ page:GetChildren() }) do
				if box:IsShown() and box:GetBottom() then low = math.min(low or 9e9, box:GetBottom()) end
			end
			Check(low and low >= P.canvas.scroll:GetBottom(), name .. " fits without scrolling", ("%.0f past"):format(bottom - (low or 0)))
			-- (The page's own height too: its rows fit, yet its tail showed a scroll bar in the game, q5557.)
			local range = P.canvas.scroll:GetVerticalScrollRange() or 0
			Check(range < 1, name .. ": no scroll bar", ("%.1f to scroll, content %.1f in %.1f"):format(range,
				P.content:GetHeight(), P.canvas.scroll:GetHeight()))
			for _, frame in ipairs(page.box and page.box.rows or {}) do
				if frame:IsShown() and frame.control.GetLeft and frame.row.t ~= "nav" then
					local room = frame.control:GetLeft() - (frame.name:GetLeft() + frame.name:GetStringWidth())
					Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
				end
			end
		end
		local unopened, steps = Snap(), #ns.Studio.hist
		View("home", { t = "home" })
		View("theme", { t = "theme" })
		View("parts", { t = "parts" })
		for part, pages in pairs(P.ROWS) do
			for page = 1, #pages do View(part .. (page == 2 and ".more" or ""), { t = "part", part = part, more = page == 2 or nil }) end
			if client == "forever" and pages[1][1].id ~= "plateGameSize" and P.PartOn and ns.Studio.frames.platelayout then
				for _, each in ipairs(ns.PLATE_LAYOUT_PARTS) do
					if each.key == part then View(part .. " position", { t = "part", part = part, place = true }) end
				end
			end
		end
		-- (The two longest: with My own border's rows.)
		for part, stem in pairs({ health = "look:LookBorder", cast = "cast:plateCastBorder" }) do
			local field = P.At("all", stem)
			local was = field.get()
			field.set("custom")
			View(part .. ".more, My own border", { t = "part", part = part, more = true })
			field.set(was)
		end
		for _, line in ipairs({ "target", "mouseover", "focus", "aggro", "far", "tapped", "own" }) do
			View("smart " .. line, { t = "smart", line = line })
		end
		-- (q20d7: the debuffs 2 left and an Undo up after the views were only opened; not the views' doing.)
		local opened = table.concat(Diff(unopened, Snap()), " | ")
		Check(opened == "" and #ns.Studio.hist == steps, "opening every view changes no setting", opened:sub(1, 300))
		-- Themes: each picked shows as the one you have; yours comes back whole.
		for _, key in ipairs({ "cinematic", "game", "cinematic" }) do
			P.Go({ t = "theme" })
			P.PickTheme(key)
			local now, edited = ns.PlateQuickThemeNow()
			Check(now == key and not edited, "theme " .. key .. " picked shows as it")
		end
		P.Write("test", { { P.At("hostile", "plateStyleHeight"), 1.5 }, { P.At("all", "cast:plateCastHeight"), 2 } })
		local mine = Snap()
		P.PickTheme("game")
		Check(P.ThemeName() ~= ns.L["Yours"] and db.plateTypes == nil, "a theme picked over yours replaces it")
		P.PickTheme("yours")
		local left = {}
		for _, line in ipairs(Diff(mine, Snap())) do if not line:find("^plateThemeYours") then left[#left + 1] = line end end
		Check(#left == 0, "Yours puts back exactly what you had", table.concat(left, " | "):sub(1, 300))
		-- The search: each setting of a view not made yet found by its id, opening its view at its row.
		local _, keyed = ns.BuildSearchIndex()
		for id, want in pairs({ othersMarkLookFont = "name", plateCastHeight_PLATE = "cast", plateGameThreatFlash = "smart",
			targetArrowStyle = "smart", plateSmartCombine = "smart" }) do
			local entry = keyed and keyed[id]
			local stand = entry and entry.edges and entry.edges.top
			Check(stand and stand.openSection, "search reaches " .. id)
			if stand and stand.openSection then
				P.Home()
				stand.openSection()
				local view = P.view
				Check((view.part or view.t) == want or view.t == want, id .. " opens its view", tostring(view.part or view.t))
			end
		end
		-- The old pages' names.
		for page, want in pairs({ ["Nameplate Quick"] = "theme", ["Nameplate Layout"] = "parts", ["Nameplate Auras"] = "parts",
			["Cast Bar Style"] = "part" }) do
			ns.OpenOptions(page)
			Flush(SettingsPanel, 0.1)
			Check(P.under:IsVisible() and P.view.t == want, page .. " opens the page at its place", tostring(P.view.t))
		end
		ns.OpenOptions("Nameplate Marks")
		Flush(SettingsPanel, 0.1)
		Check(not P.under:IsVisible(), "Edit rules' grid opens on its own page")
		local back = ns.SettingsPageCanvas("Nameplate Marks").content.rulesBack
		Check(back and back:IsVisible(), "the grid has its Back")
		back:Click()
		Flush(SettingsPanel, 0.2)
		Check(P.under:IsVisible() and P.view.line == "own", "Back from the grid: Your own rules", tostring(P.view.line or P.view.t))
	end
	if what == "cost" then
		debugprofilestop = function() return os.clock() * 1000 end
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			local ms = (os.clock() - at) * 1000 / times
			print(("COST %s: %.2f ms, %.1f KB"):format(name, ms, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		if os.getenv("KIDS") then
			for _ = 1, 12 do
				P.Home()
				local out = {}
				for _, name in ipairs({ "DebuffListFrame", "CrowdControlListFrame", "BuffListFrame" }) do
					local list = P.holder.gamePlate.UnitFrame.AurasFrame[name]
					local kids, up = { list:GetChildren() }, 0
					for _, kid in ipairs(kids) do if kid:IsShown() and kid.Icon then up = up + 1 end end
					out[#out + 1] = name .. " " .. #kids .. "/" .. up
				end
				print("COST KIDS " .. table.concat(out, ", "))
			end
			return
		end
		-- (PROFILE=1: where a redraw's time goes, by function and by the page's own caller.)
		if os.getenv("PROFILE") then
			local own, by = {}, {}
			debug.sethook(function()
				local at = debug.getinfo(2, "S")
				if not at then return end
				local key = at.short_src .. ":" .. at.linedefined
				own[key] = (own[key] or 0) + 1
				local seen = {}
				for level = 3, 40 do
					local up = debug.getinfo(level, "Sl")
					if not up then break end
					local line = up.short_src .. ":" .. (up.currentline or 0)
					if not seen[line] and not up.short_src:find("offline", 1, true) then seen[line] = true by[line] = (by[line] or 0) + 1 end
				end
			end, "", 20000)
			P.OpenPart("health")
			for i = 1, 2 do P.Write("test", { { P.At("all", "plateStyleHeight"), 1 + i / 20 } }) end
			debug.sethook()
			for name, list in pairs({ OWN = own, UNDER = by }) do
				local keys, total = {}, 0
				for key, n in pairs(list) do keys[#keys + 1] = key total = total + n end
				table.sort(keys, function(x, y) return list[x] > list[y] end)
				for i = 1, math.min(26, #keys) do print(("COST %s %d %s"):format(name, list[keys[i]], keys[i])) end
			end
			return
		end
		Cost("home drawn again", 50, function() P.Home() end)
		Cost("health bar drawn again", 50, function() P.OpenPart("health") end)
		P.OpenPart("health")
		Cost("one setting changed", 50, function(i) P.Write("test", { { P.At("all", "plateStyleHeight"), 1 + (i % 20) / 40 } }) end)
		Cost("the search's places", 5, function() ns.BuildSearchIndex() end)
		local stands = 0
		for _ in pairs(P.stands or {}) do stands = stands + 1 end
		print("COST search places: " .. stands)
	end
	-- Each theme's picture has its debuffs' numbers as that theme has them, whichever one is yours (q5557: the
	-- pictures were looked at again by your own settings just after they were drawn).
	if what == "all" and client == "forever" then
		local before = Snap()
		local function Pictures(yours)
			P.Go({ t = "theme" })
			-- (One a frame in the game, from the page's own update: all of them here.)
			local page = Shown()
			while page.queue[1] do
				local card = table.remove(page.queue, 1)
				page.Dress(card.holder, card.key)
			end
			ns.BumpSettings()
			Flush(SettingsPanel, 0.05)
			for _, card in ipairs(Shown().cards) do
				if card:IsShown() and card.key ~= "yours" then
					local list = card.holder.gamePlate.gameCopy.AurasFrame.DebuffListFrame
					local shown, hidden = 0, 0
					for _, kid in ipairs({ list:GetChildren() }) do
						if kid:IsShown() and kid.Cooldown then
							if ns.plateAuraWork.hidden[kid.Cooldown] ~= nil then hidden = hidden + 1 else shown = shown + 1 end
						end
					end
					local want = card.key ~= "cinematic"
					Check(shown + hidden > 0 and (want and hidden or shown) == 0, ("%s picked: %s's picture has %s"):format(yours,
						card.key, want and "its numbers" or "no numbers"), ("%d shown, %d hidden"):format(shown, hidden))
				end
			end
		end
		P.PickTheme("game")
		Pictures("the game's")
		P.PickTheme("cinematic")
		Pictures("Cinematic")
		P.PickTheme("game")
		Pictures("the game's again")
		ns.Studio.Undo() ns.Studio.Undo() ns.Studio.Undo()
		Check(#Diff(before, Snap()) == 0, "the pictures leave your settings", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
	end
	if what == "kit" then
		-- (From The game's, as q2b46 ran: the views above end on Cinematic's, its name in the bar either way.)
		P.PickTheme("game")
		Check(not P.Now("all", "layout:name.inbar"), "the kit run starts with the name over the bar")
		local before = Snap()
		local now, timers = 1000, {}
		GetTime = function() return now end
		IsShiftKeyDown = function() return false end
		local heard, passed = false, true
		P.keys.EnableKeyboard = function(_, on) heard = on end
		P.keys.IsKeyboardEnabled = function() return heard end
		P.keys.SetPropagateKeyboardInput = function(_, on) passed = on end
		P.keys.GetPropagateKeyboardInput = function() return passed end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		ns.IsCineModeOn = function() return false end
		ns.HandleSlash("debug platestyle")
		local log, done
		for _ = 1, 20000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.off then table.remove(timers, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			Flush(SettingsPanel, 0.05)
			log = CinematicDB.plateStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
			-- (No plate and no target here: the live step left out, as its button would.)
			local run = ns.TestKit.Running and ns.TestKit.Running()
			if run and run.waiting and run.step and run.step.key == "live" then run:SkipStep() end
		end
		for _, line in ipairs(log or {}) do
			if line:find("verdict", 1, true) or line:find("DONE", 1, true) or line:find("rror", 1, true) or line:find("put back", 1, true) then print("  | " .. line:sub(1, 260)) end
		end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do if not line:find("^plateStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end end
		Check(#left == 0, "the in-game test leaves your settings as they were", table.concat(left, " | "):sub(1, 400))
	end
	-- (The name in the bar, the debuffs' gap a little off since: one click still takes it out.)
	if what == "all" and client == "forever" then
		P.Write("test", { { P.At("all", "layout:name.inbar"), true },
			{ P.At("all", "layout:debuffs.gap"), 19 } })
		P.Home()
		P.OpenPart("name")
		for _, frame in ipairs(Shown().box.rows) do
			if frame.row.quick == "nameIn" then
				frame.control:Click()
				Check(not P.Now("all", "layout:name.inbar"), "In the bar off by one click with the debuffs' gap changed")
			end
		end
	end
	for i = warned + 1, #wow.warnings do Check(false, "no warnings", tostring(wow.warnings[i])) end
	print(("%s %s %s: %d controls, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, tried, fails))
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=nameplate style|nameplate marks,on=handlePlates,on=handlePlateStyle" .. (lang and ",lang=" .. lang or ""))
os.remove(out)

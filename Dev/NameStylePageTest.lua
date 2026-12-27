-- /cine debug namestylepage: Names > Style's one page (Plates/NamePage.lua) in the game.
-- Offline (Tools/offline/namepage.lua) every control changes a setting and Undo puts it back; here what only the
-- game shows: real letters, the names' true size, a real NPC's icon, its cost.
--   1 views      every view opened: fits, names and controls apart, the stage's names apart (PASS/FAIL), shots
--   2 size       a 20, 6 and 80 px name on the stage is that tall on screen (or the caption says drawn smaller)
--   3 controls   every control of All names, Friendly players and Hostile NPCs used, then Undone (PASS/FAIL)
--   4 themes     the cards; Cinematic picked, then yours back exactly (PASS/FAIL), shots
--   5 live       a service NPC's real name: Game, then Cinematic: its icon in front, its name not moved (shots)
--   6 icons      other players' real names with class (and role) icons in front: art, place, 150% (shots)
--   7 gameclass  the class-color switch's warning and Cancel (nothing of the game's changes)
--   8 cost       ms each view's draw and one setting's change take
--   9 migration  the login migration's result on the live profile
-- Hands off but for step 5's NPC and step 6's player. Your settings are kept first and put back at the end.
-- Into CinematicDB.nameStylePageTestLog. Dev copy only. The old page's steps (its stage, tabs, ruler, scrolling)
-- went with it, 2026-12-25: run q9396 has them.
local _, ns = ...
local Steps = ns.TestSteps
local PAGE = "Name Style"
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
-- The page's settings: every name setting there is, the kinds' own too.
local function Ours(key)
	return type(key) == "string" and (key:find("^plateName") or key:find("^nameLook") or key:find("^nameService") or key:find("^nameTheme"))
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
	local f = ns.Studio and ns.Studio.frames.names
	if f and f.refresh then f.refresh() end
end
-- Yours kept, once a run, before the first change; the page and names on.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = {}
		for key, value in pairs(ns.db) do if Ours(key) then was[key] = Copy(value) end end
		for _, key in ipairs({ "handleNames", "plateNameStyle" }) do
			if ns.db[key] == nil then was[key] = GONE else was[key] = Copy(ns.db[key]) end
		end
		r:Keep("was", was)
	end
	ns.db.handleNames, ns.db.plateNameStyle = true, true
	Redraw()
end
local function Open(r)
	local P = ns.namePage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(PAGE)
	local function Up() return P.under and P.under:IsVisible() end
	if not r:WaitStable(Up, 0.3, 4, 0.1) then
		-- (q506a, step 6: not up in 6 s, up at once in step 7, and nothing said why. Now it says.)
		local panel = _G.SettingsPanel
		r:Fail(("the page didn't open the first time: Settings shown %s, in a fight %s, the page's root shown %s, a popup %s"):format(
			tostring(panel and panel:IsShown()), tostring(InCombatLockdown()), tostring(P.root and P.root:IsShown()),
			tostring(StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_GAME_SETTING"))))
		ns.OpenOptions(PAGE)
		if ns.ShowHubPage then ns.ShowHubPage(PAGE) end -- (the Show tab picked last: its Style tab)
	end
	if not r:Verdict(r:WaitStable(Up, 0.3, 4, 0.1), "the page is up") then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local PLAYER_KINDS = { Friends = true, GroupMembers = true, RecentAllies = true, Enemies = true }
local function Views(P)
	local list = { { "home", { t = "home" }, true } }
	for _, t in ipairs({ "theme", "colors", "titles", "size", "sizeMore" }) do list[#list + 1] = { t, { t = t, r = "all" }, t ~= "sizeMore" } end
	list[#list + 1] = { "kinds", { t = "kinds", r = "ServiceNPCs" }, true }
	for _, r in ipairs({ "all", unpack(P.MAIN) }) do
		for _, t in ipairs({ "name", "nameMore", "line2", "line2More", "effects", "shadow", "glow", "band" }) do
			list[#list + 1] = { t .. " " .. r, { t = t, r = r },
				r == "all" and (t == "name" or t == "line2" or t == "effects") or r == "Enemies" and t == "name" }
		end
		if PLAYER_KINDS[r] then list[#list + 1] = { "icons " .. r, { t = "icons", r = r }, r == "GroupMembers" } end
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
		if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) and not row.pick then -- (pick: the game's own switch, its step below)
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

-- A service NPC's name of ours drawn now, its title or icon with it: the plate, its text and its second line.
-- (Of a kind with an icon: qffa1 took someone's companion, Other titles, and Cinematic had none to put up.)
local function ServiceName(want)
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and (not want or plate == want) and ns.ServiceKindIcon(ns.PlateServiceKind(plate, unit) or "", 20, true) then
			local text, line = ns.PlateNameText(plate), ns.PlateLine2Text(plate)
			if text and text.drawn and line then return plate, text, line, unit end
		end
	end
end
Steps.DefineNeed("serviceName", {
	ask = "Face a vendor, trainer or innkeeper close by, so their name shows, and stand still.",
	read = function(_, info)
		local plate, text = ServiceName()
		info.name = plate and text:GetText()
		return plate ~= nil
	end,
	-- (Each part counted, so a wait that never ends says which one's missing.)
	line = function()
		local plates, kinds, names, lines = 0, 0, 0, 0
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = Steps.UnitOf(plate)
			plates = plates + 1
			if unit and ns.PlateServiceKind(plate, unit) then
				kinds = kinds + 1
				local text = ns.PlateNameText(plate)
				if text and text.drawn then names = names + 1 end
				if ns.PlateLine2Text(plate) then lines = lines + 1 end
			end
		end
		return ("%d NPCs or players near, %d vendors or trainers, %d with our name, %d with a title"):format(plates, kinds, names, lines)
	end,
})

-- Players whose name of ours is drawn now: { plate, unit, text }.
local function PlayerNames()
	local list = {}
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		local text = unit and ns.Reachable(plate) and ns.Flag(UnitIsPlayer(unit)) and ns.PlateNameText(plate)
		if text and text.drawn then list[#list + 1] = { plate = plate, unit = unit, text = text } end
	end
	return list
end
Steps.DefineNeed("playerName", {
	ask = "Face another player close by (a city works; your group shows roles too), so their name shows, and stand still.",
	read = function(_, info) info.names = #PlayerNames() return info.names > 0 end,
	line = function(info)
		local plates, players = 0, 0
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = Steps.UnitOf(plate)
			plates = plates + 1
			if unit and ns.Flag(UnitIsPlayer(unit)) then players = players + 1 end
		end
		return ("%d nameplates, %d players, %d with our name"):format(plates, players, info.names or 0)
	end,
})

ns.TestKit.Define({
	name = "namestylepage",
	key = "nameStylePageTest",
	title = "Names > Style: the new page",
	about = "every view, names at their true size, every control and its Undo, themes, a real NPC's icon, the page's cost",
	needs = "A vendor, trainer or innkeeper close by for one step, another player for another, out of a fight",
	gamepad = false,
	cvars = { "nameplateShowEnemies", "nameplateShowFriendlyPlayers" }, -- (the plate keys pressed at step 5: put back)
	files = { "Plates/NamePage.lua", "Plates/NameSample.lua", "Style/RowKit.lua", "Style/Studio/Frames/Names.lua", "Plates/NameThemes.lua", "Plates/PlateGuild.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = Copy(value) end
		end
		Redraw()
		return "your name settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			local function Bad(words) bad = bad + 1 r:Fail(words) end
			for _, each in ipairs(Views(P)) do
				local name = each[1]
				local ok, err = pcall(P.Go, each[2])
				r:Sleep(0.05)
				local page = ok and Shown(P)
				count = count + 1
				if not page then
					Bad(name .. ": " .. tostring(err))
				else
					local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
					if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(name, tostring(range))) end
					local floor, low = Steps.Num(P.canvas.scroll:GetBottom()), nil
					for _, box in ipairs({ page:GetChildren() }) do
						local b = box:IsShown() and Steps.Num(box:GetBottom())
						if b then low = math.min(low or b, b) end
					end
					if not (floor and low and low >= floor - 1) then
						Bad(("%s: %s past the page's bottom"):format(name, floor and low and ("%.0f"):format(floor - low) or "?"))
					end
					for _, frame in ipairs(page.box and page.box.rows or {}) do
						if frame:IsShown() and frame.row.t ~= "nav" and frame.control.GetLeft then
							local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
							local room = at and from and at - from - frame.name:GetStringWidth()
							if not room or room < 4 then
								Bad(("%s > %s: name and control %s apart"):format(name, frame.row.label or frame.row.l, room and ("%.0f"):format(room) or "?"))
							end
						end
					end
					for _, lines in pairs({ page.looks or {}, page.kinds or {}, page.lines or {} }) do
						for key, line in pairs(lines) do
							local room = Room(line)
							if line:IsVisible() and (not room or room < 4) then
								Bad(("%s > %s: name and value %s apart"):format(name, tostring(key), room and ("%.0f"):format(room) or "?"))
							end
						end
					end
					-- (The stage's names: inside it, none over another.)
					local boxes = {}
					for _, unit in ipairs(P.stage.units) do
						if unit:IsShown() then
							local l, b, w, h = unit:GetRect()
							if not (l and l >= P.stage:GetLeft() - 0.5 and l + w <= P.stage:GetRight() + 0.5 and b >= P.stage:GetBottom() - 0.5
								and b + h <= P.stage:GetTop() + 0.5) then
								Bad(("%s: %s's name runs out of the stage"):format(name, tostring(unit.row)))
							end
							for _, o in ipairs(boxes) do
								if l and l < o[1] + o[3] - 0.5 and o[1] < l + w - 0.5 and b < o[2] + o[4] - 0.5 and o[2] < b + h - 0.5 then
									Bad(("%s: %s's name over %s's"):format(name, tostring(unit.row), tostring(o[5])))
								end
							end
							if l then boxes[#boxes + 1] = { l, b, w, h, unit.row } end
						end
					end
					if each[3] then r:Shot(name, { behind = _G.SettingsPanel }) end
				end
			end
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
		end },
		{ key = "size", title = "a name on the stage is as tall as it says", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			for _, px in ipairs({ 20, 6, 80 }) do
				ns.db.plateNameSizePx = px
				Redraw()
				P.Go({ t = "name", r = "all" })
				r:Sleep(0.3)
				local unit = P.stage.units[1]
				local _, h = unit.sample.text:GetFont()
				local onScreen = (tonumber(h) or 0) * unit.sample.text:GetEffectiveScale() * (tonumber((select(2, GetPhysicalScreenSize()))) or 768) / 768
				local says = P.small:IsShown()
				r:Log(("%d px: drawn %.1f px, the caption for smaller %s"):format(px, onScreen, says and "up" or "not up"))
				r:Verdict(math.abs(onScreen - px) <= 1.5 or onScreen < px and says,
					("a %d px name is %.0f px on screen, or its caption says smaller"):format(px, onScreen))
				if px == 80 then r:Shot("an 80 px name", { behind = _G.SettingsPanel }) end
			end
			ns.db.plateNameSizePx = nil
			Redraw()
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			for _, row in ipairs({ "all", "Friends", "GroupMembers", "HostileNPCs" }) do
				local used, bad = 0, 0
				for _, t in ipairs({ "name", "nameMore", "line2", "line2More", "shadow", "glow", "band", "icons", "colors", "titles", "size", "sizeMore" }) do
					local fits = row == "all" or t ~= "colors" and t ~= "titles" and not t:find("^size")
					if fits and (t ~= "icons" or PLAYER_KINDS[row]) then
						P.Go({ t = t, r = row })
						local u, b = Use(r, P, row .. " " .. t)
						used, bad = used + u, bad + b
					end
				end
				r:Verdict(used > 8 and bad == 0, ("%s: %d controls used, %d wrong"):format(row, used, bad))
			end
		end },
		{ key = "themes", title = "the themes; Cinematic, then yours back", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			P.Go({ t = "theme" })
			r:Sleep(0.5)
			r:Shot("themes", { behind = _G.SettingsPanel })
			ns.db.nameTheme, ns.db.nameServiceShow = "game", "title"
			Redraw()
			local steps, before = #ns.Studio.hist, Snap()
			Shown(P).cards[2]:Click()
			r:Sleep(0.5)
			r:Verdict(ns.db.nameTheme == "cinematic" and ns.db.nameServiceShow == "title", "Cinematic picked, service NPCs' names left hidden")
			P.Home()
			r:Sleep(0.3)
			r:Shot("Cinematic, the first page", { behind = _G.SettingsPanel })
			while #ns.Studio.hist > steps do ns.Studio.Undo() end
			local left = Diff(before, Snap())
			r:Verdict(#left == 0, "one Undo: all back" .. (#left > 0 and ": " .. table.concat(left, " | "):sub(1, 300) or ""))
		end },
		{ key = "live", title = "a service NPC's real name, Game then Cinematic", run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			if _G.HideUIPanel and _G.SettingsPanel then HideUIPanel(_G.SettingsPanel) end
			ns.db.nameTheme, ns.db.nameServiceShow, ns.db.nameServiceIcons, ns.db.nameServiceTextOwn = "game", "name", false, false
			-- (Our names in place of the game's plates, and what holds them back: Steps.ServiceNames.)
			if not Steps.ServiceNames(r, Redraw) then return end
			if not Steps.Need(r, "serviceName") then
				r.cineAllowed = nil
				return
			end
			r:Sleep(1)
			local plate, text, line, unit = ServiceName()
			if not plate then r.cineAllowed = nil return r:Skip("their name went away") end
			-- (WoW Forever may refuse to measure a text on a plate, engine rule forever.plate.region-restricted: judged by
			-- what we set (rise, iconFront), the shots, and by numbers only where the game gives them.)
			local ui = UIParent:GetEffectiveScale()
			local function Measure(region)
				local ok, l, right, low, scale = pcall(function()
					return region:GetLeft(), region:GetRight(), region:GetBottom(), region:GetEffectiveScale()
				end)
				l, right, low, scale = ok and Steps.Num(l), ok and Steps.Num(right), ok and Steps.Num(low), ok and Steps.Num(scale)
				if not (l and right and low and scale) then return nil end
				local k = scale / ui
				return { left = l * k, right = right * k, low = low * k, middle = (l + right) / 2 * k }
			end
			local function Words() return tostring(line:GetText()) end
			local was, rise = Measure(text), text.rise or 0
			r:Log(("Game: a %s, second line '%s', lifted %.1f, front %s, measured %s"):format(tostring(ns.PlateServiceKind(plate, unit)),
				Words(), rise, tostring(line.iconFront), tostring(was ~= nil)))
			r:Verdict(not Words():find("|[AT]") and not line.iconFront, "Game: the title's words, under the name")
			if not ns.isRetail then r:Verdict(rise > 1, ("Game: the name stands on its title, lifted %.1f"):format(rise)) end
			if not ns.isRetail then
				local db = ns.db
				local wanted = db.nameServiceBrackets or db.nameServiceBracketsWithName
				r:Verdict((Words():find("<", 1, true) ~= nil) == (wanted and true or false),
					("brackets as the page says (%s)"):format(ns.nameFields.BRACKETS.get()))
			end
			r:Shot("a service NPC, Game")
			P.PickTheme("cinematic")
			r:Sleep(0.6)
			-- (Walked away from: another one near does, its place not compared. q7a88 followed a trainer out of view.)
			local first = plate
			for _ = 1, 20 do
				plate, text, line = ServiceName(first)
				if not plate then plate, text, line = ServiceName() end
				if plate then break end
				r:Sleep(0.25)
			end
			if plate and plate ~= first then
				was = nil
				r:Log("the first one went out of view: another one's looked at")
			end
			if not plate then
				ns.Studio.Undo()
				r.cineAllowed = nil
				return r:Fail("Cinematic: their name or icon isn't up")
			end
			local now, icon = Measure(text), Measure(line)
			local iconWords = Words():gsub("|", "||")
			r:Log(("Cinematic: line '%s', lifted %.1f, front %s"):format(iconWords, text.rise or 0, tostring(line.iconFront)))
			r:Verdict(Words():find("|[AT]") ~= nil and line.iconFront == true, "Cinematic: an icon, in front of the name")
			if not ns.isRetail then r:Verdict((text.rise or 0) == 0, "Cinematic: nothing under the name, so it's not lifted") end
			if was and now and icon then
				-- (Forever: the lowest line stands on the plate's bottom edge, so with no title the name comes down by it.)
				local want = ns.isRetail and 0 or -rise
				r:Log(("moved %.1f sideways, %.1f up or down (meant %.1f); the icon ends %.1f before the name"):format(now.middle - was.middle,
					now.low - was.low, want * text:GetEffectiveScale() / ui, now.left - icon.right))
				r:Verdict(math.abs(now.middle - was.middle) < 2, "the name stays centered")
				r:Verdict(math.abs(now.low - was.low - want * text:GetEffectiveScale() / ui) < 3, "the name comes down by its title")
				r:Verdict(now.left - icon.right >= -1 and now.left - icon.right < 20, "the icon's close to the name, not over it")
			else
				r:Log("the game doesn't let the name's place be measured here: the two shots show it")
			end
			r:Shot("a service NPC, Cinematic")
			ns.Studio.Undo()
			Steps.Cine(r, false)
		end },
		{ key = "npcart", title = "service NPCs' icons: every one drawn, none on a square", handsOff = true, run = function(r)
			KeepYours(r)
			r:Set("handleNames", true)
			r:Set("tabOn:Nameplates:NamesService", true)
			r:Set("nameServiceIcons", true)
			r:Set("nameServiceClassOnly", false)
			for _, kind in ipairs(ns.SERVICE_KINDS) do r:Set("nameService" .. kind.key, true) end
			ns.ServiceKindsChanged()
			-- (By their words in this language: the titles PlateGuild.lua reads. The two last have only the old art.)
			local L, old = ns.L, { ["auctioneer"] = true, ["trainer,weapon master"] = true }
			local kinds = { "repair", "flight", "innkeeper", "banker", "stable", "vendor", "alchem", "blacksmith", "enchant", "engineer",
				"herbal", "inscription,scribe", "jewelcraft", "leatherwork", "mining,miner", "skinn", "tailor", "fish", "cook",
				"first aid", "archaeolog", "auctioneer", "trainer,weapon master" }
			local box = CreateFrame("Frame", nil, UIParent)
			box:SetSize(1010, 330)
			box:SetPoint("CENTER")
			box:SetFrameStrata("DIALOG")
			-- (One unit a screen pixel, so 26 is 26 as on names: q4ae1's dotted edge shows only at its true size.)
			local tall = tonumber((select(2, GetPhysicalScreenSize()))) or 768
			box:SetScale(768 / tall / UIParent:GetEffectiveScale())
			local missing, large = {}, {}
			for i, key in ipairs(kinds) do
				local word = (key == "banker" or key == "vendor") and key or L[key]:match("^[^,]+")
				if key == "flight" then word = L["flight,gryphon master,wind rider master,hippogryph master,bat handler,dragonhawk master"]:match("^[^,]+") end
				local icon = ns.ServiceTitleIcon("<" .. word .. ">")
				r:Log(("%s: %s"):format(word, icon and icon:gsub("|", "||") or "none"))
				if not icon or not old[key] and not icon:find("^|A") then missing[#missing + 1] = word end
				local x, y = (i - 1) % 12 * 84 + 6, -math.floor((i - 1) / 12) * 160 - 8
				if icon and icon:find("Crosshair_", 1, true) and not icon:find("_48:", 1, true) then large[#large + 1] = word end
				for n, px in ipairs({ 56, 26 }) do
					local text = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					text:SetPoint("TOPLEFT", x, y - (n - 1) * 64)
					text:SetText(icon and (px > 48 and icon:gsub("_48:", "_128:") or icon):gsub("^(|[AT].-):(%d+):(%d+)", ("%%1:%d:%d"):format(px, px), 1) or "none")
				end
				local label = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				label:SetPoint("TOPLEFT", x, y - 100)
				label:SetText(word)
			end
			r:Sleep(0.5)
			r:Verdict(#missing == 0, ("%d icons, without the new art: %s"):format(#kinds, #missing > 0 and table.concat(missing, ", ") or "none"))
			r:Verdict(#large == 0, "at name size, the 48 px drawing: all but " .. (#large > 0 and table.concat(large, ", ") or "none"))
			r:Shot("every service NPC icon, 56 and 26 px", { behind = box })
			box:Hide()
			ns.ServiceKindsChanged()
		end },
		{ key = "icons", title = "players' class and role icons", run = function(r)
			KeepYours(r)
			local db = ns.db
			db.nameTheme = "game"
			for _, kind in ipairs({ "Friends", "GroupMembers", "RecentAllies", "Enemies" }) do
				for _, s in ipairs({ "ClassIcon", "RoleIcon", "IconScale" }) do db[ns.NameLookKey(kind, s)] = nil end
			end
			if _G.HideUIPanel and _G.SettingsPanel then HideUIPanel(_G.SettingsPanel) end
			for _, key in ipairs({ "nameAlwaysFriends", "nameAlwaysAllNames", "namesAlone" }) do r:Set(key, true) end
			for _, key in ipairs({ "plateAlwaysFriends", "followFriendlyNames", "followFriends" }) do
				if db[key] ~= nil then r:Set(key, false) end
			end
			ns.follow.Changed()
			Redraw()
			if not Steps.Cine(r, true) then return end
			if not Steps.Need(r, "playerName") then
				r.cineAllowed = nil
				return
			end
			r:Sleep(1)
			local off = 0
			for _, each in ipairs(PlayerNames()) do if ns.PlateNameIconText(each.plate) then off = off + 1 end end
			r:Verdict(off == 0, ("off: no icons on %d names"):format(#PlayerNames()))
			r:Shot("players' names, icons off")
			db.nameLookFriendsClassIcon, db.nameLookEnemiesClassIcon, db.nameLookGroupMembersRoleIcon = true, true, "all"
			Redraw()
			r:Sleep(0.6)
			local function Count(label)
				local names, up, wrong = PlayerNames(), 0, 0
				for i, each in ipairs(names) do
					-- (What the game says of them, plain or hidden: the plan's Q1, Q2 and Q4.)
					local okClass, _, class = pcall(UnitClass, each.unit)
					local okRole, role = pcall(UnitGroupRolesAssigned, each.unit)
					local readable = okClass and ns.Flag(class ~= nil) and not (issecretvalue and issecretvalue(class))
					local icon = ns.PlateNameIconText(each.plate)
					local words = icon and icon:GetText()
					local art = type(words) == "string" and Steps.Show(words):gsub("|", "||") or "none"
					if icon then up = up + 1 end
					if readable and not (icon and art:find("Classes", 1, true)) or not readable and icon and art:find("Classes", 1, true) then
						wrong = wrong + 1
					end
					if i <= 8 then
						r:Log(("%s: %s row %s class %s role %s icons %s"):format(label, each.unit, tostring(ns.NameRowOf(each.plate.UnitFrame, each.unit)),
							okClass and Steps.Show(class) or "error", okRole and Steps.Show(role) or "error", art))
					end
				end
				return #names, up, wrong
			end
			local names, up, wrong = Count("on")
			if names == 0 then
				r.cineAllowed = nil
				return r:Skip("the players went away")
			end
			r:Verdict(up > 0 and wrong == 0, ("on: %d names, %d with icons, %d not as the game says their class"):format(names, up, wrong))
			r:Shot("players' names, class and role icons")
			db.nameLookFriendsIconScale, db.nameLookEnemiesIconScale = 1.5, 1.5
			db.nameLookFriendsBack, db.nameLookEnemiesBack = "band", "band"
			Redraw()
			r:Sleep(0.6)
			Count("150%, a band")
			-- (Each band against what's in it, by how big each is drawn: qc80e passed with bands a third short, seen only in its shot.)
			local bands, off2, worst = 0, 0, ""
			local function Drawn(region, size)
				local ok, scale = pcall(region.GetEffectiveScale, region)
				return ok and Steps.Num(scale) and Steps.Num(size) and size * scale or nil
			end
			for _, each in ipairs(PlayerNames()) do
				local icon, dress = ns.PlateNameIconText(each.plate), each.text.cineDress
				local wide = Drawn(each.text, each.text:GetStringWidth())
				local band = dress and dress.back:IsShown() and Drawn(each.plate.UnitFrame, dress.back:GetWidth())
				local icons = icon and Drawn(icon, icon.width + ns.NAME_ICON_GAP)
				local pad = Drawn(each.plate.UnitFrame, 14)
				if wide and band and icons and pad then
					bands = bands + 1
					local line = ns.PlateLine2Text(each.plate)
					local want = wide + icons + pad
					-- (A wider guild under it makes the band wider still.)
					if band < want - 1.5 or not line and band > want + 1.5 then
						off2 = off2 + 1
						worst = (" (%s: band %.1f, name and icons %.1f)"):format(each.unit, band, want)
					end
				end
			end
			r:Verdict(bands > 0 and off2 == 0, ("bands: %d measured, %d not round icons and name%s"):format(bands, off2, worst))
			r:Shot("icons at 150%, a band round icons and name")
			Steps.Cine(r, false)
		end },
		{ key = "gameclass", title = "class-color switch warning (Cancel)", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local prop
			ns.db.nameTheme, ns.db.plateNameColour = "game", "game"
			P.Go({ t = "nameMore", r = "all" })
			for _, frame in ipairs(Shown(P).box.rows) do
				if frame:IsShown() and frame.row.l == "Class colors for friendly names" then prop = frame.control end
			end
			if not prop then return r:Skip("switch not found") end
			local was = GetCVar("nameplateUseClassColorForFriendlyPlayerUnitNames")
			prop:Click()
			r:Sleep(0.8)
			local shown = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_GAME_SETTING")
			r:Verdict(shown ~= nil and shown ~= false, "the warning popup shows before anything changes")
			r:Shot("warning", { behind = SettingsPanel or UIParent })
			StaticPopup_Hide("CINEMATIC_GAME_SETTING")
			r:Sleep(0.5)
			local now = GetCVar("nameplateUseClassColorForFriendlyPlayerUnitNames")
			r:Verdict(now == was, ("Cancel left the game's setting at %s"):format(tostring(was)))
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
			P.Go({ t = "name", r = "all" })
			local at = debugprofilestop()
			P.Write("test", { { "plateNameSizePx", 31 } })
			local ms = debugprofilestop() - at
			ns.Studio.Undo()
			local ok, plates = pcall(C_NamePlate.GetNamePlates)
			r:Verdict(ms < 60, ("one setting changed: %.1f ms with %d plates up"):format(ms, ok and #plates or 0))
		end },
		{ key = "migration", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "migration on the live profile", handsOff = true, run = function(r)
			local db = ns.db
			r:Verdict(db.nameSizePxV1 == true, "nameSizePxV1 is set")
			local legacy = {}
			for key in pairs(db) do
				-- ("inherit" is the default written back at load: the key is only stale while it holds a number.)
				if type(key) == "string" and type(db[key]) == "number" and (key:find("^plateNameSize$") or key:find("^plateNameLine2Size$")
					or key:find("^nameLook.+Size$") and not key:find("Glow") and not key:find("BackBorder")) then
					legacy[#legacy + 1] = key
				end
			end
			r:Verdict(#legacy == 0, "no old percentage keys left: " .. table.concat(legacy, ","))
			local px = {}
			for key, value in pairs(db) do
				if type(key) == "string" and (key:find("SizePx$") or key:find("Line2Px$")) then px[#px + 1] = key .. "=" .. tostring(value) end
			end
			table.sort(px)
			r:Log("pixel keys held: " .. (#px > 0 and table.concat(px, ", ") or "none (everything at the defaults)"))
		end },
	},
})

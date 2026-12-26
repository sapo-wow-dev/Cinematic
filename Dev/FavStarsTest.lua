-- /cine debug favstars [words]: every settings page's top line and its
-- Favorites star, looked at as drawn. Since 2026-12-05 (the user's "clean
-- top row", Options.lua menu.MakePageBar): no hub icon row; a hub page's top
-- line has its path (Cinematic > Interface v > ... > the page), every page a
-- search icon and "..." (the page menu: Add to / Remove from Favorites,
-- Reset page); the star drawn only while the page is a favorite, after
-- the page's name in a hub's path, else left of the search icon. It opens
-- each page and hub icon in turn by itself (settings closed first, CineMode
-- off; pauses in a fight; words: only pages whose names have one), a page
-- that's off turned on first (its switch and every one above it) and put
-- back after, and for each says:
--   its top line there: the search icon and "..." shown, the box put away,
--   a hub's path ending at the page shown
--   its title line in it (2026-12-05): the page's title hidden, its "?",
--   switch and the rest after the page's name (or star) on the path's line
--   where it says you are (ns.FavoriteHere): that page, and its open tabs
--   the page menu's Add to Favorites: the star drawn where it goes, then
--   Remove (a page that's a favorite already left as it is)
--   everything drawn the icon, "...", the path and the star overlap (0 wanted)
-- Then, on the first hub page, the hub's list and the page menu opened for a
-- shot each (closed after).
-- PASS when all hold; FAIL otherwise, with a screenshot (paced: one a page).
-- Summary at the end. A kit test (Dev/TestKit.lua), hands off, one step:
--   1 sweep  every page (or the words' ones) as above, a verdict a page
--   hubcards the Cinematic page's hub tabs, every hub's General page and
--            every band's (2026-12-06): its pages as cards, one a row, a shot each
-- Into CinematicDB.favStarsTestLog. Run again to stop; a page's switches
-- put back after it, and at the end or the next login after a cut-off run
-- (the kit's putBack). Dev copy only.
local _, ns = ...

local run -- { r, pages, pass, fail, none, failed } while a run goes

local function Say(text)
	if run then run.r:Log(text) end
end

-- What a thing on the page is, in a few words.
local function Desc(object)
	if not object then return "nothing" end
	local kind = object.GetObjectType and object:GetObjectType() or "?"
	local text = object.GetText and select(2, pcall(object.GetText, object))
	if type(text) ~= "string" or text == "" then
		local label = object.text or object.Text or object.label
		text = type(label) == "table" and label.GetText and label:GetText() or nil
	end
	local name = object.GetDebugName and select(2, pcall(object.GetDebugName, object))
	name = type(name) == "string" and name:gsub("^.*%.", "") or nil
	return ("%s%s%s"):format(kind, text and text ~= "" and (" \"" .. text:sub(1, 30) .. "\"") or "",
		name and name ~= "" and (" (" .. name .. ")") or "")
end

-- A thing's box in frame's units (a scaled frame gives its place in its own
-- units: unconverted, a scaled preview's parts read as somewhere else).
local function Scale(object)
	local ok, scale = pcall(object.GetEffectiveScale, object)
	if ok and type(scale) == "number" and scale > 0 then return scale end
	local parent = object.GetParent and object:GetParent()
	return parent and Scale(parent) or 1
end
local function Box(object, frame)
	local l, r, t, b = object:GetLeft(), object:GetRight(), object:GetTop(), object:GetBottom()
	if not (l and r and t and b) then return nil end
	if object:IsObjectType("FontString") then
		local text = object:GetText()
		if not text or text == "" then return nil end
		r = math.min(r, l + (object:GetStringWidth() or 0) + 1)
	end
	local k = Scale(object) / Scale(frame)
	return l * k, r * k, t * k, b * k
end

-- Everything drawn on the star's frame that its box overlaps by more than
-- TOUCH pixels both ways (textures and text; not frames, which draw nothing
-- themselves, nor masks; not what holds the star's whole box, a background;
-- a text's box is taller than its letters, so up to TOUCH is said as
-- touching, not counted). And the star outside its frame: said first.
local TOUCH = 2
local function Overlaps(star)
	local frame = star:GetParent()
	local l, r, t, b = Box(star, frame)
	if not l then return { "the star has no place" }, {} end
	local found, touching = {}, {}
	local fl, fr, ft, fb = Box(frame, frame)
	if fl and (l < fl - 1 or r > fr + 1 or t > ft + 1 or b < fb - 1) then
		found[1] = ("OUT OF ITS FRAME (star %d,%d to %d,%d; frame %d,%d to %d,%d)"):format(l, t, r, b, fl, ft, fr, fb)
	end
	local function Look(object)
		if object == star or not object:IsVisible() or object:IsObjectType("MaskTexture") then return end
		local ol, or_, ot, ob = Box(object, frame)
		if not ol then return end
		if ol <= l and or_ >= r and ot >= t and ob <= b then return end
		local wide = math.min(r, or_) - math.max(l, ol)
		local tall = math.min(t, ot) - math.max(b, ob)
		if wide <= 0 or tall <= 0 then return end
		local line = ("%s (%.1f x %.1f px)"):format(Desc(object), wide, tall)
		if wide <= TOUCH or tall <= TOUCH then touching[#touching + 1] = line else found[#found + 1] = line end
	end
	local function Walk(each, depth)
		for _, region in ipairs({ each:GetRegions() }) do Look(region) end
		if depth >= 6 then return end
		for _, child in ipairs({ each:GetChildren() }) do
			if child ~= star and child:IsVisible() then Walk(child, depth + 1) end
		end
	end
	Walk(frame, 1)
	return found, touching
end
-- The top line of the page shown: its hub's (hub frame.pageBar) or its own
-- (canvas.pageBar), found up from the page's frame.
local function BarOf(name)
	local frame = ns.settingsCanvases and ns.settingsCanvases[name]
	while frame do
		if frame.pageBar then return frame.pageBar end
		frame = frame.GetParent and frame:GetParent()
	end
end
-- Each part of the top line shown, as { label, object } (the path's steps
-- and arrows' gaps, the icon, "...", the star while drawn).
local function BarParts(bar)
	local parts = { { "search icon", bar.find }, { "page menu", bar.more } }
	for i, crumb in ipairs(bar.crumbs) do
		if crumb:IsVisible() then
			parts[#parts + 1] = { "path step " .. i .. " \"" .. tostring(crumb.text:GetText()) .. "\"", crumb }
		end
	end
	local star = bar.box.favoriteStar
	if star and star.on then parts[#parts + 1] = { "star", star } end
	-- (the page's title line, taken in after its name: its "?", switch...)
	for object in pairs(bar.line and bar.line.members or {}) do
		if object:IsVisible() and not object:IsObjectType("FontString") and not object.titleLineOut then
			parts[#parts + 1] = { "title line's " .. Desc(object), object }
		end
	end
	return parts
end
-- The path's steps as shown, joined.
local function PathText(bar)
	local list = {}
	for _, crumb in ipairs(bar.crumbs) do
		if crumb:IsVisible() then list[#list + 1] = crumb.text:GetText() end
	end
	return table.concat(list, " > ")
end
-- Everything drawn each part overlaps (not its own bits), one line each.
local function BarOverlaps(bar)
	local found = {}
	for _, part in ipairs(BarParts(bar)) do
		local ok, over = pcall(Overlaps, part[2])
		if not ok then found[#found + 1] = part[1] .. ": " .. tostring(over)
		else
			for _, line in ipairs(over) do
				-- (its own regions (a crumb's text, a button's art) aren't overlaps;
				-- a title line's part outside its frame is as made: the "?" in
				-- PageIntro's 1 px anchor, Keybinds run q504e)
				if not (part[1]:find("^title line's") and line:find("^OUT OF ITS FRAME")) then
					found[#found + 1] = part[1] .. " over " .. line
				end
			end
		end
	end
	return found
end

-- The page's title line in its top line (2026-12-05, "get rid of the
-- header"): the title hidden, what sat right of it after the page's name (or
-- the star), level with it. Gives problems, and a few words.
local function LineCheck(bar)
	local problems, line = {}, bar.line
	local title = line and line.title
	if not line then
		local canvas = bar.opts and bar.opts.content and bar.opts.content()
		local own = canvas and canvas.pageTitle
		if own and own:IsVisible() and (own:GetText() or "") ~= "" and not own.dropped then
			problems[1] = ("its title %q still shown under the path"):format(own:GetText())
		end
		return problems, "no title line taken in"
	end
	if title:IsVisible() then problems[#problems + 1] = "its title still shown" end
	local name = bar.pageText
	local star = bar.box.favoriteStar
	local after = star and star.on and star:IsVisible() and star or name
	local _, nameY = name:GetCenter()
	local right = after:GetRight()
	local count = 0
	for object in pairs(line.members) do
		-- (titleLineOut: put elsewhere by its page for now, the HUD's "?" by a
		-- section's heading: menu.TitleLineLeave)
		if object:IsVisible() and object:GetLeft() and not object.titleLineOut then
			count = count + 1
			local _, y = object:GetCenter()
			if nameY and y and math.abs(y - nameY) > 6 then
				problems[#problems + 1] = ("%s %.0f px off the path's line"):format(Desc(object), y - nameY)
			end
			if right and object:GetLeft() < right - 1 then
				problems[#problems + 1] = ("%s starts %.0f px before the end of %s"):format(Desc(object),
					right - object:GetLeft(), after == star and "the star" or "the page's name")
			end
		end
	end
	return problems, ("title line: %d part(s) after the %s"):format(count, after == star and "star" or "name")
end

-- Why a page has no star: its search box (a hub's or its own), if any.
local function NoStarWhy(name)
	local canvas = ns.settingsCanvases and ns.settingsCanvases[name]
	if not canvas then return "no page frame of its own (shown by another page)" end
	local box = canvas.searchBox
	return box and ("its search box %s, star %s"):format(box:IsVisible() and "shown" or "hidden",
		box.favoriteStar and "made" or "never made") or "no search box of its own"
end

-- Every page by its English name: each hub's icons in order, then the
-- other pages with frames of their own.
local function Pages()
	local list, seen = {}, { Favorites = true }
	local function Add(name)
		if type(name) == "string" and not seen[name] then
			seen[name] = true
			list[#list + 1] = name
		end
	end
	for _, hub in ipairs(ns.HubNames()) do
		for _, icon in ipairs(ns.HubIcons(hub)) do Add(icon.name) end
	end
	local rest = {}
	for name in pairs(ns.settingsCanvases or {}) do rest[#rest + 1] = name end
	table.sort(rest)
	for _, name in ipairs(rest) do Add(name) end
	return list
end

-- A page turned on for its look: each switch it goes by (its own, or each
-- of its group's: ns.PageSwitchKeys) and every one above each
-- (ns.PageSwitchOf, the Style switch chain). Gives how to put it back.
-- (2026-11-20: a page off draws its off card, not its title row as in use.)
local function TurnOn(name)
	local undo = { keys = {} }
	local db = ns.GetDB and ns.GetDB()
	if not (db and ns.PageSwitchOff and ns.PageSwitchOff(name)) then return undo end
	local done = {}
	for _, own in ipairs(ns.PageSwitchKeys and ns.PageSwitchKeys(name) or {}) do
		local key = own
		for _ = 1, 12 do
			if not key or done[key] then break end
			done[key] = true
			if db[key] ~= true then
				undo.keys[#undo.keys + 1] = { key = key, was = db[key] }
				-- (For a cut-off run: put back at the next login.)
				if run then run.r:Keep("page:" .. key, db[key]) end
				db[key] = true
			end
			key = ns.PageSwitchOf and ns.PageSwitchOf(key)
		end
	end
	if #undo.keys > 0 and ns.RefreshOptions then ns.RefreshOptions() end
	undo.on = not ns.PageSwitchOff(name)
	return undo
end
local function PutBack(_, undo)
	if not undo then return end
	local db = ns.GetDB and ns.GetDB()
	for i = #undo.keys, 1, -1 do
		local each = undo.keys[i]
		if db then db[each.key] = each.was end
	end
	if #undo.keys > 0 and ns.RefreshOptions then ns.RefreshOptions() end
end
local function Turned(undo)
	if not (undo and #undo.keys > 0) then return "" end
	local keys = {}
	for _, each in ipairs(undo.keys) do keys[#keys + 1] = each.key end
	return (" [was off: turned on %s%s]"):format(table.concat(keys, ", "), undo.on and "" or ", STILL OFF")
end

-- The summary, and the settings window closed.
local function Summary(text)
	if not run then return end
	local this = run
	Say(("--- summary: %d pages, %d PASS, %d FAIL, %d with no top line ---"):format(#this.pages, this.pass, this.fail,
		#this.none))
	for _, line in ipairs(this.failed) do Say("  FAIL " .. line) end
	for _, line in ipairs(this.none) do Say("  no top line " .. line) end
	Say(text)
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then
		pcall(HideUIPanel, _G.SettingsPanel)
	end
end

-- One page: turned on if off, opened, its star looked at; a verdict, a
-- shot when it fails; its switches put back.
local function Page(r, name, i)
	if InCombatLockdown() then
		r:WaitFor("Favorites stars sweep: paused for the fight (hands off till it ends).",
			{ handsOff = true, check = function() return not InCombatLockdown() end })
	end
	r:Prompt(("Favorites stars sweep: %d of %d, %s. Just watch: hands off."):format(i, #run.pages, name), nil, nil, nil, true)
	local fine0, undo = pcall(TurnOn, name)
	if not fine0 then Say(("%s: turning it on: error %s"):format(name, tostring(undo))) undo = nil end
	run.name, run.undo = name, undo
	local ok, err = pcall(ns.OpenOptions, name)
	if not ok then Say(("%s: OpenOptions error %s"):format(name, tostring(err))) end
	r:Sleep(0.6)
	local page = ns.ShownOptionsPage and ns.ShownOptionsPage()
	local turned = Turned(undo)
	local function Done(seconds)
		PutBack(name, undo)
		run.undo = nil
		r:Sleep(seconds)
	end
	local bar = BarOf(page or name) or BarOf(name)
	if not bar then
		local why = ("%s (page shown %q): no top line (%s)%s"):format(name, tostring(page), NoStarWhy(page or name), turned)
		run.none[#run.none + 1] = why
		Say("no top line " .. why)
		return Done(0.2)
	end
	-- (A read that errors fails this page, not the sweep.)
	local okLook, problems, said = pcall(function()
		local problems = {}
		if not (bar.find:IsVisible() and bar.more:IsVisible()) then
			problems[#problems + 1] = ("search icon %s, page menu %s"):format(tostring(bar.find:IsVisible()),
				tostring(bar.more:IsVisible()))
		end
		if bar.box:IsVisible() then problems[#problems + 1] = "its search box open" end
		-- Where it says you are, and a hub's path ending there.
		local here = ns.FavoriteHere and ns.FavoriteHere()
		local at = here and here.page
		local canvas = ns.settingsCanvases and ns.settingsCanvases[name]
		local shownCanvas = ns.settingsCanvases and ns.settingsCanvases[page or false]
		local same = at == name or at == page
			or (canvas and ns.HubTileShowing and ns.HubTileShowing(canvas) == at)
			or (shownCanvas and ns.HubTileShowing and ns.HubTileShowing(shownCanvas) == at)
		if not same then problems[#problems + 1] = ("here %q, not this page"):format(tostring(at)) end
		local path = PathText(bar)
		local last = bar.pageText and bar.pageText:IsVisible()
		if #bar.crumbs > 0 and not last then problems[#problems + 1] = "its path has no page shown: " .. path end
		local lineProblems, lineNote = LineCheck(bar)
		for _, line in ipairs(lineProblems) do problems[#problems + 1] = line end
		-- Add to Favorites from the page menu: the star drawn where it goes,
		-- clear of all; then Remove. (One already a favorite: left so.)
		local star = bar.box.favoriteStar
		local was = here and ns.IsFavorite(here)
		local starNote = "a favorite already"
		if here and not was then
			local add = bar.MenuItems()[1]
			if add then add[2]() end
			local placed = star and star.on and (star.placedBy == bar.pageText or star.placedBy == bar.find)
			if not placed then
				problems[#problems + 1] = ("Add to Favorites: star on %s, placed by %s"):format(
					tostring(star and star.on), tostring(star and star.placedBy == bar.pageText and "the page's name"
					or star and star.placedBy == bar.find and "the search icon" or "something else"))
			end
			starNote = placed and (star.placedBy == bar.pageText and "star after the page's name" or "star left of the search icon")
				or "star not placed"
			for _, line in ipairs((LineCheck(bar))) do problems[#problems + 1] = "with the star: " .. line end
		end
		local over = BarOverlaps(bar)
		if here and not was then
			local remove = bar.MenuItems()[1]
			if remove then remove[2]() end
			if ns.IsFavorite(here) then problems[#problems + 1] = "Remove from Favorites left it a favorite" end
		end
		for _, line in ipairs(over) do problems[#problems + 1] = line end
		local tabs = {}
		for _, tab in ipairs(here and here.tabs or {}) do tabs[#tabs + 1] = tostring(tab.label) end
		return problems, ("%s; here %q%s; %s; %s"):format(path ~= "" and ("path " .. path) or "no path",
			tostring(at), #tabs > 0 and (" at " .. table.concat(tabs, " > ")) or "", starNote, lineNote)
	end)
	if not okLook then
		r:Fail(("%s: its top line couldn't be looked at: %s"):format(name, tostring(problems)))
		run.fail = run.fail + 1
		run.failed[#run.failed + 1] = name .. ": " .. tostring(problems)
		return Done(0.2)
	end
	local fine = #problems == 0
	Say(("%s %s: %s%s%s"):format(fine and "PASS" or "FAIL", name, said,
		fine and "" or ("; " .. table.concat(problems, "; ")), turned))
	r:Verdict(fine, name .. ": " .. (fine and said or table.concat(problems, "; ")))
	-- (A hub's page and a page in no hub, as drawn: one shot each, the first.)
	local kind = bar.opts and bar.opts.holder and "hub" or "plain"
	if not run.shot[kind] then
		run.shot[kind] = true
		-- (The kit's box out of the way for these: it covered the top line,
		-- q712b 2026-12-05. Back after.)
		local kitBox = ns.padTestBox
		if kitBox then kitBox:Hide() end
		r:Shot(name .. " top line", { behind = bar.more })
		-- (On the first hub page: its list and the page menu opened, a shot each.)
		if kind == "hub" and MenuUtil and MenuUtil.CreateContextMenu then
			local function Shut()
				local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
				if manager and manager.CloseMenus then manager:CloseMenus() end
			end
			local hubStep
			for _, crumb in ipairs(bar.crumbs) do
				if crumb:IsVisible() and crumb.step and crumb.step.list then hubStep = crumb end
			end
			if hubStep then
				hubStep:GetScript("OnClick")(hubStep)
				r:Sleep(1)
				r:Shot(name .. ": the hub's list open", { behind = bar.more })
				-- (Short since its bands fold into submenus, 2026-12-05: "dropdown
				-- too big". Was ~350 px with a scroll bar on Interface.)
				local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
				local open = manager and manager.GetOpenMenu and manager:GetOpenMenu()
				local tall = open and open:GetHeight()
				r:Log(("the hub's list %s px tall"):format(tall and ("%.0f"):format(tall) or "?"))
				if not tall or tall > 200 then
					fine = false
					problems[#problems + 1] = ("its hub's list %s px tall, not short"):format(tostring(tall and math.floor(tall)))
				end
				Shut()
				r:Sleep(1)
			end
			bar.more:GetScript("OnClick")(bar.more)
			r:Sleep(1)
			r:Shot(name .. ": the page menu open", { behind = bar.more })
			Shut()
			r:Sleep(1)
		end
		if kitBox then kitBox:Show() end
	end
	if fine then
		run.pass = run.pass + 1
		return Done(0.2)
	end
	run.fail = run.fail + 1
	run.failed[#run.failed + 1] = ("%s: %s"):format(name, table.concat(problems, "; "))
	r:Shot(name, { behind = bar.more })
	return Done(0.2)
end
-- The sweep: every page, or (words after the command, not step numbers)
-- only the pages whose English names have one of them, any case.
local function Sweep(r)
	if not (ns.FavoriteStars and ns.HubNames and ns.OpenOptions and ns.IsFavorite) then
		return r:Skip("the settings or Favorites aren't there")
	end
	local pages, wanted = Pages(), {}
	for word in tostring(r.arg or ""):gmatch("%S+") do
		if not word:match("^%d+$") and word ~= "full" then wanted[#wanted + 1] = word:lower() end
	end
	if #wanted > 0 then
		local kept = {}
		for _, name in ipairs(pages) do
			for _, word in ipairs(wanted) do
				if name:lower():find(word, 1, true) then kept[#kept + 1] = name break end
			end
		end
		pages = kept
	end
	run = { r = r, pages = pages, pass = 0, fail = 0, none = {}, failed = {}, shot = {} }
	Say(("start %s: %s (game %s), %d pages%s"):format(date("%H:%M:%S"), ns.isRetail and "retail" or "Forever",
		tostring((select(4, GetBuildInfo()))), #run.pages, #wanted > 0 and (" (words: " .. table.concat(wanted, " ") .. ")")
		or ""))
	r:Sleep(0.5)
	for i, name in ipairs(pages) do Page(r, name, i) end
	Summary("DONE")
end

-- Help & Community (2026-12-05, "combine community and help"): the two hubs
-- one line, lit for each of its pages (no lines under it since 2026-12-26).
-- The old name Community opens New Features; the hub's list flat, Help first.
local function HelpCommunity(r)
	if not (ns.OpenOptions and ns.TestHubMenuItems) then
		return r:Skip("the settings' test calls aren't there (reload?)")
	end
	local L = ns.L
	local function Lit()
		local panel = _G.SettingsPanel
		local category = panel and panel.GetCurrentCategory and panel:GetCurrentCategory()
		return category and category.GetName and category:GetName() or "?"
	end
	ns.OpenOptions("Community")
	r:Sleep(0.8)
	local page = ns.ShownOptionsPage and ns.ShownOptionsPage()
	local bar = BarOf("New features")
	local path = bar and PathText(bar) or "no top line"
	local want = ("%s > %s > %s"):format(L["Cinematic"], L["Help & Community"], L["New Features"])
	r:Verdict(path == want, ("Community opens New Features: page %s, path %s (want %s)"):format(tostring(page), path, want))
	r:Verdict(Lit() == L["Help & Community"], ("its area's line lit in the left list: %q"):format(Lit()))
	local over = bar and BarOverlaps(bar) or {}
	r:Verdict(#over == 0, "its top line overlaps nothing: " .. (#over == 0 and "none" or table.concat(over, "; ")))
	local list, groups = ns.TestHubMenuItems("Help") or {}, 0
	for _, item in ipairs(list) do if item.band or item.items then groups = groups + 1 end end
	r:Verdict(list[1] and list[1].page == "Help" and groups == 0 and #list == #ns.HubIcons("Help"),
		("the hub's list: %s first, %d pages, %d groups"):format(tostring(list[1] and list[1].page), #list, groups))
	local devHas
	for _, icon in ipairs(ns.HubIcons("Dev")) do if icon.name == "Module Editor" then devHas = true end end
	r:Verdict(not ns.isDev or devHas,
		("Module Editor in the Dev hub (%s), not Help & Community's"):format(tostring(devHas)))
	local kitBox = ns.padTestBox
	if kitBox then kitBox:Hide() end
	r:Shot("Help & Community at New Features, its line lit")
	local hubStep
	for _, crumb in ipairs(bar and bar.crumbs or {}) do
		if crumb:IsVisible() and crumb.step and crumb.step.list then hubStep = crumb end
	end
	if hubStep then
		hubStep:GetScript("OnClick")(hubStep)
		r:Sleep(1)
		r:Shot("Help & Community: its list open")
		local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
		if manager and manager.CloseMenus then manager:CloseMenus() end
		r:Sleep(0.5)
	else
		r:Fail("no hub step with a list in the path: " .. path)
	end
	if kitBox then kitBox:Show() end
	ns.OpenOptions("Thanks")
	r:Sleep(0.8)
	local thanks = BarOf("Thanks")
	local thanksPath = thanks and PathText(thanks) or "no top line"
	r:Verdict(Lit() == L["Help & Community"] and thanksPath:find(L["Help & Community"] .. " > " .. L["Thanks"], 1, true) ~= nil,
		("Thanks on its area's line (%q), path %s"):format(Lit(), thanksPath))
	-- (2026-12-09, the user: Addons out of the left list, the Interface hub's
	-- last band. Help's "Another addon's frames?" button opens it, as does the
	-- old name Addons; on its own line, lit, under Interface.)
	ns.OpenOptions("Help")
	r:Sleep(0.8)
	-- (The page's own canvas: ns.SettingsPageCanvas("Help") is the hub's line,
	-- named as its page, no frame to walk: q bf23's Lua error.)
	local helpCanvas, helpScroll = ns.settingsCanvases and ns.settingsCanvases["Help"], nil
	if ns.ShownOptionsPage then _, helpScroll = ns.ShownOptionsPage() end
	local addonsButton
	local function Find(frame)
		if addonsButton or not (frame and frame.GetChildren) then return end
		if frame.GetObjectType and frame:GetObjectType() == "Button" and frame.GetText and frame:GetText() == L["Open Addons"] then
			addonsButton = frame
			return
		end
		for _, child in ipairs({ frame:GetChildren() }) do Find(child) end
	end
	Find(helpCanvas)
	if helpScroll and helpScroll.GetVerticalScrollRange then helpScroll:SetVerticalScroll(helpScroll:GetVerticalScrollRange()) end
	r:Sleep(0.5)
	r:Verdict(addonsButton ~= nil and addonsButton:IsVisible(), ("Help: its Open Addons button shown (%s)"):format(tostring(
		addonsButton and addonsButton:IsVisible())))
	if kitBox then kitBox:Hide() end
	r:Shot("Help, scrolled to its end: Another addon's frames? and Open Addons")
	if kitBox then kitBox:Show() end
	local wantPath = ("%s > %s > %s"):format(L["Cinematic"], L["Interface"], L["Addons"])
	for _, way in ipairs({ "button", "Addons", "Addons General" }) do
		if way == "button" then
			if addonsButton then addonsButton:Click() end
		else
			ns.OpenOptions(way)
		end
		r:Sleep(0.8)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		local addonsBar = BarOf("UI Manager/Addons")
		local addonsPath = addonsBar and PathText(addonsBar) or "no top line"
		r:Verdict(shown == "UI Manager/Addons" and addonsPath == wantPath and Lit() == L["Addons"],
			("%s opens Interface > Addons: page %s, path %s, line lit %q (want %s)"):format(way, tostring(shown),
			addonsPath, Lit(), wantPath))
		if way == "button" then
			if kitBox then kitBox:Hide() end
			r:Shot("Interface > Addons from Help's button: its cards, its line lit under Interface")
			if kitBox then kitBox:Show() end
		end
	end
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then
		pcall(HideUIPanel, _G.SettingsPanel)
	end
end

-- Every page of cards, one look (2026-12-06, the user: "a lot of pages dont
-- have a general one like this", then "i want a unified style"; Options.lua's
-- ns.HubCards on StylePages.lua's ns.MakeCardList, one card a row): the
-- Cinematic page's hub tabs, every hub's General page (Interface's too) and
-- every band's General page (Visions > Combat). Each opened in the real menu:
-- its cards shown, a card a page, nothing on the page over them or under them
-- (r:Overlaps: the settings, Help's links, Style's preview), the room above
-- and below them, no holes between them and none stretched (as drawn), a
-- shot each. A band's page: its line opens it, its top line reads Cinematic >
-- Visions > Combat. Then a card clicked: its page opens.
-- ({ hub, its General page, its part (Modules.lua): left out, no page to look at })
-- (Proven marks dropped 2026-12-06: every page passed overlap, but the
-- shots, unread, had the user's "lot of formatting bugs": Camera's heading
-- against its tabs, Atmosphere's gap, Style's tab rows touching. Each is
-- looked at again, the gaps above and below its cards measured now too.)
-- (Camera's General: step cameratabs, its cards split over two tabs, 2026-12-06.)
local HUB_GENERALS = {
	{ "UI Manager", "HUD:hud" }, { "Atmosphere", "Effects", "atmosphere" },
	{ "Style", "Style General", "style" }, { "Visions", "Visions General", "visions" },
	{ "Quality of life", "General", "qol" }, { "Help", "Help" },
} -- (Addons: Interface > Addons since 2026-12-09, a band's page, no General)
-- The room between the cards and the nearest thing shown above them and below
-- them, in the page's units (nil: nothing there), and what that is. Only
-- things across the cards' width count.
local function CardGaps(holder, root)
	local s = holder:GetEffectiveScale()
	local left, right, top, bottom = holder:GetLeft(), holder:GetRight(), holder:GetTop(), holder:GetBottom()
	if not (left and top) then return end
	left, right, top, bottom = left * s, right * s, top * s, bottom * s
	local above, aboveWhat, below, belowWhat
	local mine = {}
	local function Mark(f)
		mine[f] = true
		if f.GetChildren then
			for _, region in ipairs({ f:GetRegions() }) do mine[region] = true end
			for _, child in ipairs({ f:GetChildren() }) do Mark(child) end
		end
	end
	Mark(holder)
	local function Name(f)
		local text = f.GetText and f:GetText()
		if type(text) == "string" and text ~= "" then return ("%q"):format(text:sub(1, 24)) end
		return f:GetName() or f:GetObjectType()
	end
	local function Look(f)
		if mine[f] or not f:IsVisible() then return end
		local fs = f:GetEffectiveScale()
		local l, rr, tp, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
		local text = f:GetObjectType() == "FontString" and (f:GetText() or "") ~= ""
		local control = f:GetObjectType() ~= "FontString" and f:GetObjectType() ~= "Texture" and f:GetObjectType() ~= "Frame"
		if (text or control) and l and tp and l * fs < right - 1 and rr * fs > left + 1 then
			if b * fs >= top - 1 and (not above or b * fs - top < above) then above, aboveWhat = b * fs - top, Name(f) end
			if tp * fs <= bottom + 1 and (not below or bottom - tp * fs < below) then
				below, belowWhat = bottom - tp * fs, Name(f)
			end
		end
	end
	local function Walk(f)
		for _, region in ipairs({ f:GetRegions() }) do Look(region) end
		for _, child in ipairs({ f:GetChildren() }) do
			if not mine[child] and child:IsVisible() then
				Look(child)
				Walk(child)
			end
		end
	end
	Walk(root)
	return above and above / s, aboveWhat, below and below / s, belowWhat
end
-- Unit Frames' card on the Cinematic page's Interface tab (2026-12-07, the
-- user: "cant off disable all these rules?"): Off and On of its own, over its
-- three tabs' switches (Unit frames, Cast bar, Highlight), the HUD's left.
-- Off: CineMode leaves the player frame alone (CineMode on, out of a fight);
-- On: Cinematic has it again, and Highlight (off before) stays off.
local function UnitCard(r)
	if not (ns.OpenOptions and ns.settingsCanvases and ns.ShowInSectionOn) then
		return r:Skip("the Cinematic page's code isn't there (reload?)")
	end
	local KEYS = { "showInUnits", "showInPlayerCast", "showInHighlight" }
	local db = ns.GetDB()
	r:Set("handleFrames", true)
	r:Set("showInUnits", true)
	r:Set("showInPlayerCast", true)
	r:Set("showInHighlight", false) -- (off before: On must leave it off)
	r:Set("groupKept", nil)
	local function Keys()
		local list = {}
		for _, key in ipairs(KEYS) do list[#list + 1] = key .. "=" .. tostring(db[key] ~= false) end
		return table.concat(list, " ")
	end
	local card, list
	local function Open()
		ns.OpenOptions("CineMode")
		r:Sleep(0.5)
		local main = ns.settingsCanvases.CineMode
		for i, section in ipairs(main and main.hubSections or {}) do
			if section[1] == "UI Manager" and main.PickTab then
				main.PickTab(i)
				list = main.hubLists[i]
			end
		end
		r:Sleep(0.5)
		card = nil
		for _, each in ipairs(list and list.cards or {}) do
			if each.entry.label == ns.L["Unit Frames"] then card = each end
		end
		if list then list.Refresh() end
		return card and card.control
	end
	local function Choices()
		local shown = {}
		for _, choice in ipairs(card.control.choices) do
			if choice:IsShown() then shown[#shown + 1] = choice.label:GetText() .. (choice:GetAlpha() < 0.9 and " (grey)" or "") end
		end
		return table.concat(shown, ", ")
	end
	if not Open() then return r:Fail("no Unit Frames card with buttons on the Cinematic page's Interface tab") end
	r:Verdict(card.control.choices[1]:IsShown() and card.control.choices[2]:IsShown() and card.control.choices[1]:GetAlpha() > 0.9,
		"Unit Frames' card has Off and On, both clickable: " .. Choices())
	if _G.GameTooltip then _G.GameTooltip:Hide() end
	r:Shot("Interface tab: Unit Frames' Off and On", { behind = _G.SettingsPanel })
	-- (Off, as a click on it.)
	local off = card.control.choices[1]
	off:GetScript("OnClick")(off, "LeftButton")
	r:Verdict(db.showInUnits == false and db.showInPlayerCast == false and db.showInHighlight == false
		and db.handleFrames == true, "Off: its three tabs' switches off, the HUD's on: " .. Keys())
	r:Verdict(not card.control.entry.on, "Off: the card painted Off: " .. Choices())
	r:Shot("Unit Frames' card Off", { behind = _G.SettingsPanel })
	ns.TestKit.CloseSettings()
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		r:Log("CineMode turned ON by the test")
	end
	r:Sleep(2)
	local alphaOff = _G.PlayerFrame and _G.PlayerFrame:GetEffectiveAlpha() or -1
	r:Verdict(not ns.ShowInSectionOn("player") and alphaOff > 0.9 and _G.PlayerFrame:IsVisible(),
		("Off, CineMode on: the player frame left alone (section %s, shown %s, alpha %.2f)"):format(
			tostring(ns.ShowInSectionOn("player")), tostring(_G.PlayerFrame and _G.PlayerFrame:IsVisible()), alphaOff))
	r:Shot("CineMode on, Unit Frames off: the player frame", { behind = _G.PlayerFrame })
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	-- (On: just the two that were on.)
	if not Open() then
		r.cineAllowed = nil
		return r:Fail("the Unit Frames card gone on opening the page again")
	end
	local on = card.control.choices[2]
	on:GetScript("OnClick")(on, "LeftButton")
	r:Verdict(db.showInUnits ~= false and db.showInPlayerCast ~= false and db.showInHighlight == false,
		"On: Unit frames and Cast bar back on, Highlight (off before) left off: " .. Keys())
	r:Verdict(card.control.entry.on, "On: the card painted On: " .. Choices())
	ns.TestKit.CloseSettings()
	if ns.IsCineModeOn and not ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r:Sleep(2)
	local alphaOn = _G.PlayerFrame and _G.PlayerFrame:GetEffectiveAlpha() or -1
	r:Verdict(ns.ShowInSectionOn("player"),
		("On, CineMode on: Cinematic has the player frame again (its row's rule decides: alpha %.2f, %.2f while off)"):format(
			alphaOn, alphaOff))
	r:Shot("CineMode on, Unit Frames on: the player frame", { behind = _G.PlayerFrame })
	if ns.IsCineModeOn and ns.IsCineModeOn() and _G.Cinematic_ToggleCineMode then _G.Cinematic_ToggleCineMode() end
	r.cineAllowed = nil
end
local function HubCards(r)
	if not (ns.OpenOptions and ns.HubCards and ns.settingsCanvases) then
		return r:Skip("the hub cards' code isn't there (reload?)")
	end
	local kitBox = ns.padTestBox
	-- (Checked in the page's scrolling content, not its canvas: Visions' cards
	-- go on below the fold, "past the edge" of the canvas, q262c/q8e8b.)
	local function Look(label, holder, root)
		local hits = r:Overlaps(holder, root)
		r:Verdict(#hits == 0, label .. ": the cards overlap nothing: " .. (#hits == 0 and "none" or table.concat(hits, "; ")))
		-- (Room around them: 6 to 40 above and below, what's there named. Camera's
		-- heading sat 2 under its tabs' line with nothing overlapping, 2026-12-06.)
		local above, aboveWhat, below, belowWhat = CardGaps(holder, root)
		local function Fits(gap) return gap == nil or (gap >= 6 and gap <= 40) end
		r:Verdict(Fits(above) and Fits(below), ("%s: room above the cards %s (%s), below %s (%s)"):format(label,
			above and ("%.0f"):format(above) or "none", tostring(aboveWhat), below and ("%.0f"):format(below) or "none",
			tostring(belowWhat)))
		-- (No holes between the cards and none stretched, as drawn: each
		-- heading and card the list's width, each card its own height, each the
		-- builder's room under the one before, the list ending at the last,
		-- 2026-12-06: the user on Visions General, "theres a lot of gaps on this
		-- page", and stretching turned down.)
		local bad, width, prev = {}, holder:GetWidth(), nil
		for i, p in ipairs(holder.placed or {}) do
			local f = p.frame
			local top, bottom = f:GetTop(), f:GetBottom()
			if not (top and bottom) then
				bad[#bad + 1] = ("#%d not laid out"):format(i)
				break
			end
			if math.abs(f:GetWidth() - width) > 1 then bad[#bad + 1] = ("#%d %.0f of %.0f wide"):format(i, f:GetWidth(), width) end
			if f.natural and math.abs(f:GetHeight() - f.natural) > 0.5 then
				bad[#bad + 1] = ("#%d stretched: %.0f high, its own %d"):format(i, f:GetHeight(), f.natural)
			end
			local gap = (prev or holder:GetTop()) - top
			local fits = false
			for _, allowed in ipairs(prev and holder.gaps or { 0 }) do fits = fits or math.abs(gap - allowed) < 1 end
			if not fits then bad[#bad + 1] = ("#%d %.0f of room over it"):format(i, gap) end
			prev = bottom
		end
		if prev and math.abs(prev - holder:GetBottom()) > 1 then
			bad[#bad + 1] = ("the list ends %.0f under its last card"):format(prev - holder:GetBottom())
		end
		r:Verdict(#(holder.placed or {}) > 0 and #bad == 0, ("%s: %d cards, one a row, no holes, none stretched: %s"):format(
			label, #holder.cards, #bad == 0 and "none" or table.concat(bad, "; ")))
		-- (One line a card, 2026-12-06, the user: "i feel like its
		-- overwhelming": the picture's height, no chips, the name whole on its
		-- one line left of the switch, not cut.)
		local tall, cut = {}, {}
		for _, card in ipairs(holder.cards or {}) do
			local own = 0 -- (chips only for own tabs: Loaded's, "Keep Loaded's chips")
			for _, tab in ipairs(card.entry.tabs or {}) do
				if tab.own then own = own + 1 end
			end
			if math.abs(card:GetHeight() - 44) > 0.5 or #(card.chips or {}) ~= own then
				tall[#tall + 1] = ("%s %.0f"):format(tostring(card.entry.open), card:GetHeight())
			end
			local name = card.name
			if name and (name:GetStringWidth() or 0) > (name:GetWidth() or 0) + 1 then
				cut[#cut + 1] = ("%s %.0f of %.0f"):format(tostring(card.entry.label), name:GetStringWidth(), name:GetWidth())
			end
		end
		r:Verdict(#tall == 0 and #cut == 0, ("%s: every card one line, its name whole: %s"):format(label,
			(#tall == 0 and #cut == 0) and "all" or ("not one line " .. table.concat(tall, ", ") .. "; cut " .. table.concat(cut, ", "))))
	end
	-- (The cards a list draws: a band's heading over its groups, cards =
	-- false, holds theirs for its right-click only.)
	local function Carded(holder)
		local n = 0
		for _, group in ipairs(holder and holder.groups or {}) do
			if group.cards ~= false then n = n + #group[2] end
		end
		return n
	end
	local function Want(hub, keep)
		local n = 0
		for _, state in ipairs(ns.HubCardPages(hub) or {}) do
			if not state.dev and keep(state) then n = n + 1 end
		end
		return n
	end
	-- One page: opened, its list there and shown with a card a page, looked
	-- at, shot. open(): opens it; holder(): its list once shown.
	local function Page(label, open, getHolder, root, want, offPage)
		open()
		r:Sleep(0.8)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		local holder = getHolder()
		local count = Carded(holder)
		local off = offPage and ns.PageOffCardWanted and ns.PageOffCardWanted(offPage)
		r:Verdict(holder ~= nil and (holder:IsVisible() or off) and count == want and count > 0,
			("%s (shown %s): cards %s, %d of %d pages%s"):format(label, tostring(shown),
				holder and (holder:IsVisible() and "shown" or "hidden") or "not made", count, want,
				off and ", its off card up" or ""))
		if holder and holder:IsVisible() then Look(label, holder, root or holder:GetParent()) end
		if kitBox then kitBox:Hide() end
		-- (A heading's tooltip, up from the still mouse over it, hid the first
		-- card of four of the Cinematic page's tabs in q3bc2's shots.)
		if _G.GameTooltip then _G.GameTooltip:Hide() end
		r:Shot(label, { behind = _G.SettingsPanel })
		if kitBox then kitBox:Show() end
		return holder, shown
	end
	-- The Cinematic page's hub tabs. (Its body is made on first open: qe792
	-- read hubSections before that, looked at no tab and said nothing.)
	ns.OpenOptions("CineMode")
	local main = ns.settingsCanvases.CineMode
	r:Verdict(main ~= nil and main.hubSections ~= nil and #main.hubSections > 0,
		"the Cinematic page's hub tabs made: " .. tostring(main and main.hubSections and #main.hubSections))
	for i, section in ipairs(main and main.hubSections or {}) do
		local hub = section[1]
		Page("Cinematic > " .. section[2] .. " tab", function()
			ns.OpenOptions("CineMode")
			if main.PickTab then main.PickTab(i) end
		end, function() return main.hubLists and main.hubLists[i] or nil end, main.content,
			Want(hub, function() return true end))
	end
	-- Every hub's General page.
	for _, each in ipairs(HUB_GENERALS) do
		local hub, page, part = each[1], each[2], each[3]
		-- (Left out, its General isn't made: q262c failed Style on it, 2026-12-06.
		-- Step hubcardsload loads them for the run.)
		if part and not ns.ModuleLoaded(part) then
			r:Fail(hub .. ": its part is left out (step hubcardsload's reload didn't happen): not looked at")
		elseif not (ns.settingsCanvases[page] or ns.IsHubPage(page)) then
			r:Log(hub .. ": no " .. page .. " page on this client or setup (part left out?)")
		else
			local canvas = ns.settingsCanvases[page]
			Page(hub .. " > General", function() ns.OpenOptions(page) end,
				function() return ns.hubCardsMade and ns.hubCardsMade[hub] end, canvas and canvas.content,
				Want(hub, function(state) return state.name ~= page end), page)
		end
	end
	-- A card's click opens its page (the Addons hub's, its General new).
	-- (Opened first: its cards are made as it's first opened, and a proven
	-- Addons above left it unopened, q8e8b "no Addons card to click".)
	-- (Proven 2026-12-06 on the Addons hub's General; moved to Interface > Addons
	-- 2026-12-09, so checked again: proven mark taken off.)
	ns.OpenOptions("HUD:hud")
	r:Sleep(0.5)
	local holder = ns.hubCardsMade and ns.hubCardsMade["UI Manager"]
	local first = holder and holder.groups[1] and holder.groups[1][2][1]
	if first then
		ns.OpenOptions(first.open) -- (what the card's OnClick does)
		r:Sleep(0.8)
		local shown = ns.ShownOptionsPage and ns.ShownOptionsPage()
		r:Verdict(shown == first.open, ("Interface's %s row opens it: %s shown"):format(first.open, tostring(shown)))
	else
		r:Fail("no Interface row to click")
	end
	if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then
		pcall(HideUIPanel, _G.SettingsPanel)
	end
end

local function CameraView(r)
	local canvas = ns.settingsCanvases and ns.settingsCanvases["Camera/Cameras"]
	if not (ns.OpenOptions and canvas) then return r:Skip("no Auto Cams page (Cameras left out?)") end
	local db = ns.GetDB()
	for _, key in ipairs({ "cameraModes", "cameraAuto", "cameraScenes", "cameraTriggers", "cameraScriptsPage" }) do r:Set(key, true) end
	local rows = {}
	for key, value in pairs(db.cameraRows) do rows[key] = value end
	r:Set("cameraRows", rows)
	ns.OpenOptions("Camera/Cameras")
	r:Sleep(0.8)
	local A = ns.autoCams
	if not A then return r:Fail("the Auto Cams page is open but wasn't made (reload?)") end
	local P = A.P
	local NAME = "Kit test camera"
	local function Clean()
		for _, script in ipairs(ns.OwnCameraScripts()) do
			if script.name == NAME then ns.DeleteCameraScript(script.id) end
		end
	end
	Clean() -- (one a stopped run left)
	local root = canvas.content or canvas
	local function Look(label)
		r:Sleep(0.6)
		local bad = {}
		for _, card in ipairs(P.cards) do
			if card.frame:IsVisible() then
				for _, hit in ipairs(r:Overlaps(card.frame, root)) do bad[#bad + 1] = hit end
			end
		end
		r:Verdict(#bad == 0, label .. ": nothing over anything: " .. (#bad == 0 and "none" or table.concat(bad, "; ")))
		local kitBox = ns.padTestBox
		if kitBox then kitBox:Hide() end
		r:Shot("Auto Cams: " .. label, { behind = _G.SettingsPanel })
		if kitBox then kitBox:Show() end
		r:Sleep(0.5)
	end
	local function Close()
		StaticPopup_Hide("CINEMATIC_CAMERA_DELETE")
		Clean()
		if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then
			pcall(HideUIPanel, _G.SettingsPanel)
		end
	end
	-- Home, its picture going.
	A.Show("home")
	local shown = 0
	for _, row in pairs(A.Rows) do if row:IsVisible() then shown = shown + 1 end end
	local _, t0, total = P.PictureNow()
	Look("the cameras")
	local _, t1 = P.PictureNow()
	r:Verdict(shown >= 9, ("%d camera rows"):format(shown))
	r:Verdict(total and t1 ~= t0, ("the picture moves: %.1f to %.1f of %.1f sec"):format(t0 or 0, t1 or 0, total or 0))
	if P.moreOpen then P.moreButton:Click() end
	P.moreButton:Click()
	r:Sleep(0.2)
	local below = canvas.scroll:GetBottom() - P.moreCard.frame:GetBottom()
	r:Verdict(below <= 0, ("+ More's card in view once clicked: %.0f below the edge"):format(math.max(0, below)))
	Look("+ More")
	canvas.scroll:SetVerticalScroll(0)
	-- The cozy camera, a trigger off and on again with real clicks.
	A.Rows.cozy.go:Click()
	r:Sleep(0.3)
	local view, cam = A.State()
	r:Verdict(view == "camera" and cam == "cozy", "a row's > opens its camera: " .. tostring(view) .. " " .. tostring(cam))
	A.Starts:Click()
	Look("Cozy, Starts when")
	local line = A.Lines.Dance
	local was = line.button.On()
	line.button:Click()
	r:Sleep(0.2)
	local off = line.button.On()
	line.button:Click()
	r:Sleep(0.2)
	r:Verdict(was ~= off and line.button.On() == was, ("/dance: %s, a click %s, another %s"):format(tostring(was),
		tostring(off), tostring(line.button.On())))
	A.Lines.Campfire:Click()
	Look("Cozy, Campfire open")
	A.Where:Click()
	Look("Cozy, Where")
	A.Moves.cozy:Click()
	Look("Cozy, Movement")
	A.Moves.cozy:Click()
	P.camMoreButton:Click()
	Look("Cozy, + More")
	P.camMoreButton:Click()
	A.Show("order")
	Look("Which goes first")
	A.Show("log")
	Look("What started lately")
	-- One of yours: Delete asks first.
	local made = ns.AddCameraScript(nil, NAME)
	if made then
		A.Show("camera", made.id)
		P.camMoreButton:Click()
		Look("a camera of yours, + More")
		for _, each in ipairs(A.More.lines) do if each.label == ns.L["Delete"] then each:Click() end end
		r:Sleep(0.5)
		local popup = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_CAMERA_DELETE")
		r:Verdict(popup and ns.MyCameraScript(made.id) ~= nil, "Delete asks first, the camera still there: " .. tostring(popup))
		P.camMoreButton:Click()
	else
		r:Log("  30 cameras already: none of yours tried")
	end
	A.Show("home")
	Close()
	r:Verdict(not (made and ns.MyCameraScript(made.id)), "the test camera is cleaned up")
end

-- Style in the Cinematic page (2026-12-09: no line of its own; hidden with
-- redirectCategory a line cost gamepad blocked lines, stylelinepad): its pages
-- opening by code under the page's Style tab with their path, the Cinematic
-- line lit, the path's Cinematic back to the tab's overview; Combat Text an
-- Interface > Info icon, Text on You its tab (Forever); the Cinematic page's
-- Theme button opening Themes.
local function StyleLine(r)
	if not (ns.OpenOptions and ns.TestLineCategory) then
		return r:Skip("the settings' test calls aren't there (reload?)")
	end
	local L = ns.L
	local panel = _G.SettingsPanel
	local function Current() return panel and panel.GetCurrentCategory and panel:GetCurrentCategory() end
	-- (Every line the game's list draws now: its element data's categories.)
	local function Listed(category)
		local list = panel and panel.GetCategoryList and panel:GetCategoryList()
		for _, element in ipairs(list and list.elementList or {}) do
			if element.data and element.data.category == category then return true end
		end
		return false
	end
	-- (No Style line since 2026-12-09, the user: "remove style from the left
	-- nav since we have it in this general tab". The Style hub shows in the
	-- Cinematic page under its Style tab; the Cinematic line lit.)
	ns.OpenOptions("Style Themes")
	r:Sleep(0.8)
	local bar = BarOf("Style Themes")
	local path = bar and PathText(bar) or "no top line"
	r:Verdict((ns.ShownOptionsPage and ns.ShownOptionsPage()) == "Style Themes" and
		path:find("^" .. L["Cinematic"] .. " > " .. L["Style"] .. " > ") ~= nil,
		("Style Themes opens by code: page %s, path %s"):format(tostring(ns.ShownOptionsPage and ns.ShownOptionsPage()), path))
	r:Verdict(ns.HubInPage and ns.HubInPage() == "Style", "in the Cinematic page's Style tab: "
		.. tostring(ns.HubInPage and ns.HubInPage()))
	r:Verdict(ns.settingsCategory ~= nil and Current() == ns.settingsCategory,
		"the Cinematic line lit (the settings' current category)")
	local styleLines = {}
	local list = panel and panel.GetCategoryList and panel:GetCategoryList()
	for _, element in ipairs(list and list.elementList or {}) do
		local category = element.data and element.data.category
		local name = category and category.GetName and category:GetName()
		if name == L["Style"] then styleLines[#styleLines + 1] = name end
	end
	r:Verdict(#styleLines == 0 and Listed(ns.settingsCategory), ("no Style line in the left list (%d), Cinematic's listed %s")
		:format(#styleLines, tostring(Listed(ns.settingsCategory))))
	-- (Placed under the page's tabs, the page's full height: no outer scroll.)
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	local holder = main and main.hubHolder
	local tabBottom = main and main:GetTop() and main:GetTop() - 20 -- (no tab row since 2026-12-25: under the page's title)
	local top, bottom = holder and holder:GetTop(), holder and holder:GetBottom()
	local viewBottom = main and main:GetBottom()
	local range = main and main.scroll and main.scroll:GetVerticalScrollRange()
	r:Verdict(top and tabBottom and top <= tabBottom + 0.5 and bottom and viewBottom and bottom >= viewBottom - 1
		and (range or 99) <= 20, ("the hub under the title (top %s, under %s), down to the page's bottom (%s, view %s), "
		.. "outer scroll %s"):format(tostring(top), tostring(tabBottom), tostring(bottom), tostring(viewBottom), tostring(range)))
	local hubOver = bar and BarOverlaps(bar) or {}
	r:Verdict(#hubOver == 0, "the hub's top line overlaps nothing: " .. (#hubOver == 0 and "none" or table.concat(hubOver, "; ")))
	if ns.padTestBox then ns.padTestBox:Hide() end
	r:Shot("Style Themes in the Cinematic page's Style tab, no Style line")
	if ns.padTestBox then ns.padTestBox:Show() end
	-- (The path's Cinematic: the Style tab's overview again.)
	local back
	for _, crumb in ipairs(bar and bar.crumbs or {}) do
		if crumb:IsShown() and crumb.step and crumb.step.back == "Style" then back = crumb end
	end
	if back then
		back:Click()
		r:Sleep(0.5)
	end
	-- (The Cinematic page reads as "CineMode", its searchPages key: q8a2c.)
	r:Verdict(back ~= nil and ns.HubInPage() == nil and (ns.ShownOptionsPage and ns.ShownOptionsPage()) == "CineMode",
		("the path's Cinematic clicked: the Style tab's overview (hub %s, page %q)"):format(
		tostring(ns.HubInPage()), tostring(ns.ShownOptionsPage and ns.ShownOptionsPage())))
	if ns.padTestBox then ns.padTestBox:Hide() end
	r:Shot("the path's Cinematic clicked: the Style tab's overview")
	if ns.padTestBox then ns.padTestBox:Show() end
	-- (An Open » on that overview: the Interface band's page, in the tab.)
	ns.OpenOptions("Unit Style")
	r:Sleep(0.8)
	-- (A look: its feature's page's Style tab, in its own hub, since 2026-12-11 (the user:
	-- "a style per page design but a master page that shows all the styles").)
	r:Verdict(ns.HubInPage() == nil and (ns.ShownOptionsPage and ns.ShownOptionsPage()) == "Unit Style",
		("Unit Frames' look asked for: on the Interface hub's line, not in the Style tab (hub %s, page %s)"):format(
		tostring(ns.HubInPage()), tostring(ns.ShownOptionsPage and ns.ShownOptionsPage())))
	ns.OpenOptions("Combat Text Style")
	r:Sleep(0.8)
	local ctBar = BarOf("Combat Text Style")
	local ctPath = ctBar and PathText(ctBar) or "no top line"
	-- (In the Style hub again since 2026-12-09, the user; Interface > Info's from 2026-12-05.)
	-- (An Interface icon in Combat since 2026-12-11, the user.)
	local want = ("%s > %s > %s > %s"):format(L["Cinematic"], L["Interface"], L["Combat"], L["Combat Text"])
	r:Verdict(ctPath == want and ns.HubInPage() == nil,
		("Combat Text in the Interface hub: %s (want %s, hub %s)"):format(ctPath, want, tostring(ns.HubInPage())))
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas("Combat Text Style")
	local tabs = canvas and canvas.content and canvas.content.pageTabs
	if ns.isRetail then
		r:Verdict(tabs == nil, "retail: no Text on You, no tabs")
	else
		r:Verdict(tabs ~= nil and #tabs.frames == 2, ("its tabs Combat Text and Text on You (%s)"):format(
			tostring(tabs and #tabs.frames)))
	end
	local over = ctBar and BarOverlaps(ctBar) or {}
	r:Verdict(#over == 0, "its top line overlaps nothing: " .. (#over == 0 and "none" or table.concat(over, "; ")))
	-- (The kit's box hidden for the shots: it sat over the top line and tabs, qb7ce.)
	local kitBox = ns.padTestBox
	if kitBox then kitBox:Hide() end
	r:Shot("Combat Text in the Style hub, its tabs")
	if tabs and tabs.frames[2] then
		tabs.frames[2]:GetScript("OnClick")(tabs.frames[2], "LeftButton")
		r:Sleep(0.8)
		r:Verdict((ns.ShownOptionsPage and ns.ShownOptionsPage()) == "Self Text Style",
			"its Text on You tab opens Text on You: " .. tostring(ns.ShownOptionsPage and ns.ShownOptionsPage()))
	end
	ns.OpenOptions("")
	r:Sleep(0.8)
	-- (No Theme button on the Cinematic page since 2026-12-06, the user.)
	local shownPage = ns.ShownOptionsPage and ns.ShownOptionsPage()
	-- (OpenOptions("") as /cine and the minimap button: the in-page Style hub
	-- put away, its overview, q9bac.)
	r:Verdict(ns.themeLinkButton == nil and shownPage == "CineMode" and ns.HubInPage() == nil,
		("the Cinematic page shown, no Theme button: %s (hub in page %s)"):format(tostring(shownPage),
		tostring(ns.HubInPage())))
	r:Shot("the Cinematic page's top line, no Theme button")
	if kitBox then kitBox:Show() end
	if panel and panel:IsShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, panel) end
end

-- Quality of Life (2026-12-05, "do the hunter page and wheels band"): Wheels
-- a band of it, no hub or line of its own; the old name Wheels opens the
-- Master Wheel there, the Quality of Life line lit, nothing under it. The
-- Hunter page only on a hunter.
local function QolBand(r)
	if not (ns.OpenOptions and ns.TestLineCategory and ns.HubIcons) then
		return r:Skip("the settings' test calls aren't there (reload?)")
	end
	local L = ns.L
	local panel = _G.SettingsPanel
	local qol = ns.TestLineCategory("Quality of life")
	ns.OpenOptions("Wheels")
	r:Sleep(0.8)
	local bar = BarOf("Master wheel")
	local path = bar and PathText(bar) or "no top line"
	local want = ("%s > %s > %s"):format(L["Cinematic"], L["Quality of Life"], L["Master Wheel"])
	r:Verdict(path == want, ("the old name Wheels opens the Master Wheel: %s (want %s)"):format(path, want))
	local current = panel and panel.GetCurrentCategory and panel:GetCurrentCategory()
	r:Verdict(qol ~= nil and current == qol, "the Quality of Life line lit")
	local list = panel and panel.GetCategoryList and panel:GetCategoryList()
	local listed, under = false, {}
	for _, element in ipairs(list and list.elementList or {}) do
		local category = element.data and element.data.category
		if category == qol then listed = true end
		if category and category.GetParentCategory and category:GetParentCategory() == qol then
			under[#under + 1] = category.GetName and category:GetName() or "?"
		end
	end
	r:Verdict(listed and #under == 0, ("Quality of Life one line (%s), none under it: %s"):format(tostring(listed),
		#under == 0 and "none" or table.concat(under, ", ")))
	local wheels, hunterIcon = 0, false
	for _, icon in ipairs(ns.HubIcons("Quality of life")) do
		if icon.band == L["Wheels"] then wheels = wheels + 1 end
		if icon.name == "Hunter" then hunterIcon = true end
	end
	r:Verdict(wheels >= 6, ("its Wheels band: %d wheels"):format(wheels))
	local _, class = UnitClass("player")
	local wantHunter = not ns.isRetail and class == "HUNTER"
	r:Verdict(hunterIcon == wantHunter, ("Hunter icon %s on a %s (%s wanted)"):format(tostring(hunterIcon),
		tostring(class), tostring(wantHunter)))
	local over = bar and BarOverlaps(bar) or {}
	r:Verdict(#over == 0, "its top line overlaps nothing: " .. (#over == 0 and "none" or table.concat(over, "; ")))
	if ns.padTestBox then ns.padTestBox:Hide() end
	r:Shot("Quality of Life at the Master Wheel, its Wheels band")
	if ns.padTestBox then ns.padTestBox:Show() end
	if panel and panel:IsShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, panel) end
end

-- Which page opens print "Interface action failed" (q836d: x4 in bandlist,
-- the gamepad UI off; q1a26: 0 with the same opens). Each way of opening a
-- page done 3 times, the lines it gave counted, each line's stack saved (our
-- frames). Known: settings-open-focus-line (OpenToCategory > FocusContainer
-- > EnterFocusGroup). 2026-12-06, the user: "yes, queue it".
local blockedStacks -- (a list while a step counts them; the hook stays, as hooks do)
local function BlockedWays(r)
	if not ns.ModuleLoaded("visions") then return r:Skip("Visions left out: no Heal Vision page") end
	if not ns.TestHubMenuItems then return r:Skip("the settings' test calls aren't there (reload?)") end
	if not ns.favStarsBlockedHook and hooksecurefunc and _G.DisplayInterfaceActionBlockedMessage then
		ns.favStarsBlockedHook = true
		hooksecurefunc("DisplayInterfaceActionBlockedMessage", function()
			if not blockedStacks then return end
			local stack, ours = debugstack(2, 30, 0) or "", {}
			for line in stack:gmatch("[^\n]+") do
				if line:find("Cinematic", 1, true) or line:find("OpenToCategory", 1, true)
					or line:find("FocusContainer", 1, true) or line:find("SelectCategory", 1, true) then
					ours[#ours + 1] = line:gsub("^%s+", ""):gsub("Interface/AddOns/", "")
				end
			end
			blockedStacks[#blockedStacks + 1] = table.concat(ours, " < ")
		end)
	end
	local panel = _G.SettingsPanel
	local function Close()
		if panel and panel:IsShown() and HideUIPanel and not InCombatLockdown() then pcall(HideUIPanel, panel) end
	end
	local function Pick(list, page)
		for _, item in ipairs(list) do if item.page == page then return item[2]() end end
		error("no " .. page .. " in the list")
	end
	local WAYS = {
		{ "open Settings at Heal Vision (closed first)", function() ns.OpenOptions("Heal Vision") end, before = Close },
		{ "path link / page asked by name, Settings open (Damage Vision)", function() ns.OpenOptions("Damage Vision") end },
		{ "Combat list: Damage Vision (in the hub)", function()
			Pick(ns.TestHubMenuItems("Visions", "Combat"), "Damage Vision")
		end, before = function() ns.OpenOptions("Heal Vision") end },
	}
	r:Log(("gamepad UI cvar GamePadEnable=%s, Settings shown %s"):format(tostring(GetCVar and GetCVar("GamePadEnable")),
		tostring(panel and panel:IsShown())))
	local total = 0
	for _, way in ipairs(WAYS) do
		local lines, stacks = 0, {}
		for try = 1, 3 do
			-- (Its setup first, out of the count; waits never in the pcall: a
			-- yield can't cross it, qf448 lost ways 1 and 5 to that.)
			if way.before then
				pcall(way.before)
				r:Sleep(0.8)
			end
			blockedStacks = {}
			local ok, err = pcall(way[2])
			if not ok then r:Log(("%s, try %d: error %s"):format(way[1], try, tostring(err))) end
			r:Sleep(0.8)
			lines = lines + #blockedStacks
			for _, stack in ipairs(blockedStacks) do stacks[#stacks + 1] = ("try %d: %s"):format(try, stack) end
		end
		blockedStacks = nil
		total = total + lines
		r:Log(("blocked lines: %s: %d in 3 tries"):format(way[1], lines))
		for _, stack in ipairs(stacks) do r:Log("  stack " .. stack) end
	end
	blockedStacks = nil
	Close()
	-- (A measurement: the counts are the answer; the kit lists the lines too.)
	r:Pass(("%d blocked line(s) in %d tries, per way above"):format(total, #WAYS * 3))
end

ns.TestKit.Define({
	name = "favstars",
	key = "favStarsTest",
	title = "Page top lines and stars",
	about = "every settings page's top line (path, search icon, page menu) and its Favorites star as drawn: here, " ..
		"overlapping nothing; the hub's list and page menu shot (words: those pages)",
	needs = "Out of a fight",
	gamepad = false, -- (the mouse's settings window: the page menu and the hub's list are clicked)
	files = { "UI/Favorites.lua", "Options.lua", "Camera/CameraManager.lua" },
	finish = function()
		-- (Quality of Life loaded for step 5 by step 4: left out again, as you had
		-- it, from your next reload on.)
		if CinematicDB and CinematicDB.favStarsQolWas ~= nil then
			CinematicDB.loadQoL = CinematicDB.favStarsQolWas
			CinematicDB.favStarsQolWas = nil
		end
		-- (Style too, loaded by step hubcardsload.)
		if CinematicDB and CinematicDB.favStarsStyleWas ~= nil then
			CinematicDB.loadStyle = CinematicDB.favStarsStyleWas
			CinematicDB.favStarsStyleWas = nil
		end
		if not run then return end
		PutBack(run.name, run.undo)
		if run.r.index and run.r.index <= #run.r.steps then Summary("stopped") end
		run = nil
	end,
	putBack = function(extra)
		local db = ns.GetDB and ns.GetDB()
		local n = 0
		for key, was in pairs(extra) do
			local own = type(key) == "string" and key:match("^page:(.+)$")
			if own and db then
				if was == "<nil>" then was = nil end
				db[own] = was
				n = n + 1
			end
		end
		if n > 0 and ns.RefreshOptions then ns.RefreshOptions() end
		return n .. " page switch(es) as they were"
	end,
	steps = {
		{ key = "sweep", title = "every page's top line and star", handsOff = true, run = Sweep },
		{ key = "helpcommunity", title = "Help & Community: Community opens New Features, Thanks on its line, Open Addons to Interface > Addons",
			handsOff = true, run = HelpCommunity },
		{ key = "blockedways", title = "which page opens print Interface action failed, 3 tries each",
			handsOff = true, run = BlockedWays },
		{ key = "styleline", title = "Style: in the Cinematic page's Style tab, no left-list line, Combat Text in the Style hub",
			handsOff = true, run = StyleLine },
		-- (Style and Quality of Life left out (q262c: loadparts runs left them so):
		-- their Generals not made. Loaded for the next step, one Reload; put back at
		-- the end, as qolload.)
		{ key = "hubcardsload", title = "Style and Quality of Life loaded (one Reload if either is left out)",
			run = function(r)
				if ns.ModuleLoaded("style") and ns.ModuleLoaded("qol") then
					return r:Pass("Style and Quality of Life loaded already")
				end
				if CinematicDB.favStarsQolWas == nil then CinematicDB.favStarsQolWas = CinematicDB.loadQoL end
				if CinematicDB.favStarsStyleWas == nil then CinematicDB.favStarsStyleWas = CinematicDB.loadStyle end
				CinematicDB.loadQoL, CinematicDB.loadStyle = true, true
				return r:WaitFor("Click Reload: Style and Quality of Life loaded for the next step, left out again at the end.",
					{ check = function() return false end, buttons = { { kind = "reload" } } })
			end },
		{ key = "hubcards", title = "the Cinematic page, every hub's General and every band's: cards one a row, no holes",
			handsOff = true, run = HubCards },
		{ key = "unitcard", title = "Unit Frames' card: Off and On flip its three tabs' switches, CineMode on",
			handsOff = true, run = UnitCard },
		{ key = "cameraview", title = "Auto Cams: every view of the page, a trigger's switch, Delete asks first",
			handsOff = true, run = CameraView },
		-- (Quality of Life left out (qea63: loadQoL false from loadparts runs): no
		-- line or band to look at. Loaded for the next step, one Reload; put back at
		-- the end. Its own step: a reload picks up at the step after the one asking.)
		{ key = "qolload", title = "Quality of Life loaded (one Reload if it's left out)", run = function(r)
			if ns.ModuleLoaded("qol") then return r:Pass("Quality of Life loaded already") end
			if CinematicDB.favStarsQolWas == nil then CinematicDB.favStarsQolWas = CinematicDB.loadQoL end
			CinematicDB.loadQoL = true
			return r:WaitFor("Click Reload: Quality of Life loaded for the next step, left out again at the end.",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "qolband", title = "Quality of Life: Wheels its band, the Hunter page on hunters only",
			handsOff = true, run = function(r)
				if not ns.ModuleLoaded("qol") then return r:Skip("Quality of Life left out: step 4's reload didn't happen") end
				return QolBand(r)
			end },
	},
})

-- /cine debug stylelinepad: page picks with the gamepad UI on give no blocked
-- lines. Hidden with redirectCategory, Style's line cost 10 in 4 picks against
-- 0 shown (q6e7e/qe0d3 2026-12-05: SettingsPanel FocusContainer > SmartNavigation
-- SelectButton), as the Favorites line's had (qb2ea). Style keeps a short line;
-- this keeps any hidden line from coming back. Dev copy only.
-- (Audio: Profiles till 2026-12-08, a tab of the Cinematic page's Settings since.)
local PAD_PICKS = { "Audio", "Nameplates", "Unit Style", "Combat Text Style" }
local function PadBlocked()
	return (ns.DevErrorCount("blocked (no event)")) + (ns.DevErrorCount("blocked (chat line only)"))
end
ns.TestKit.Define({
	name = "stylelinepad",
	key = "styleLinePadTest",
	title = "Settings page picks, gamepad UI on",
	about = "4 settings pages opened by our code with the gamepad UI on: no blocked lines (a hidden left-list line cost 10)",
	gamepad = true, -- (the gamepad UI's focus code is what a hidden line set off)
	files = { "Options.lua" },
	steps = {
		{ key = "picks", title = "4 picks, blocked +0", blockedOk = true, run = function(r)
			if not ns.DevErrorCount then return r:Skip("the dev error counts aren't there (reload?)") end
			local b0 = PadBlocked()
			for _, page in ipairs(PAD_PICKS) do
				pcall(ns.OpenOptions, page)
				r:Sleep(1)
			end
			local blocked = PadBlocked() - b0
			if blocked > 0 then
				local _, stack = ns.DevErrorCount("blocked (no event)")
				if stack then r:Log("newest blocked stack:\n" .. stack) end
			end
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() and HideUIPanel and not InCombatLockdown() then
				pcall(HideUIPanel, _G.SettingsPanel)
			end
			r:Verdict(blocked == 0, ("%d picks (%s): blocked +%d (0 wanted)"):format(#PAD_PICKS,
				table.concat(PAD_PICKS, ", "), blocked))
		end },
	},
})

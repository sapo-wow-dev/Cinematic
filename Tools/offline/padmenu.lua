-- The gamepad menu (Skin.lua ns.OpenPadMenu / ns.PadDropdown): with WoW
-- Forever's gamepad UI on, our menus open in our own window, never the game's
-- (offline, Lua 5.1 via Tools/offline/run.py, ~20 s: the Menu Lab's walk of
-- every settings page, gamepad state, then these checks):
--   python -I Tools/offline/run.py Tools/offline/padmenu.lua < /dev/null
-- 2026-12-10 the user clicked "Reset..." at the Cinematic page's top right with
-- the gamepad UI on: 3 "Interface action failed" lines (Menu.lua MenuProxy.OnShow
-- > FrameControlsManager > SmartNavigation HandlePanelOpen > SetActiveFrame,
-- EnsureIsSecure). Tools/errors/known.lua: gamepad-menu-in-settings-line.
-- Checks: clicks answer as the game's menus do (button closes, checkbox stays
-- and redraws, radio closes, an entry's entries open in place with Back, a
-- returned MenuResponse wins, disabled does nothing), long lists page, Escape
-- closes, the gamepad UI off still opens the game's menu; then every page's
-- "Reset..." / "..." and every dropdown the pages made open in our window with
-- no error and no method the stand-in doesn't know. PASS or FAIL per check.
-- luacheck: ignore 432

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function Shown(win)
	local list = {}
	for _, row in ipairs(win.rows) do
		if row:IsShown() then list[#list + 1] = row end
	end
	return list
end
local function RowText(row)
	return row.what == "up" and "^" or row.what == "down" and "v" or (row.text:GetText() or "")
end
local function Texts(win)
	local out = {}
	for _, row in ipairs(Shown(win)) do out[#out + 1] = RowText(row) end
	return table.concat(out, "|")
end
local function Find(win, text)
	for _, row in ipairs(Shown(win)) do
		if RowText(row) == text then return row end
	end
end
local function Click(win, text)
	local row = Find(win, text)
	if not row then return false end
	row:GetScript("OnClick")(row, "LeftButton")
	return true
end

local function Semantics(ns)
	ns.padMenuForce = true
	local got = {}
	local checked = false
	local function Generator(_, root)
		ns.MenuTitle(root, "Title")
		root:CreateButton("A", function(data) got.a = data end, "dataA")
		root:CreateCheckbox("C", function() return checked end, function() checked = not checked end)
		root:CreateRadio("R1", function() return got.radio == 1 end, function(data) got.radio = data end, 1)
		root:CreateRadio("R2", function() return got.radio == 2 end, function(data) got.radio = data end, 2)
		ns.MenuDivider(root)
		local sub = root:CreateButton("S")
		sub:CreateButton("S1", function() got.s1 = true end)
		local back = sub:CreateButton("S2", function() got.s2 = true end)
		back:SetResponse(3) -- (MenuResponse.Close)
		local off = root:CreateButton("D", function() got.d = true end)
		off:SetEnabled(false)
		root:CreateButton("K", function() got.k = true return 1 end) -- (MenuResponse.Open)
		ns.ScrollMenu(root)
	end
	local win = ns.ContextMenu(UIParent, Generator)
	Check("gamepad UI on: our window, not the game's", win ~= nil and win == ns.PadMenuWindow() and win:IsShown())
	Check("rows as made (title, divider, arrow rows drawn)", Texts(win) == "Title|A|C|R1|R2||S|D|K", Texts(win))
	Check("title and divider can't be clicked", not Find(win, "Title"):IsEnabled() and not Shown(win)[6]:IsEnabled())
	Click(win, "C")
	Check("checkbox: set, stays open, ticked on the redraw", checked and win:IsShown() and Find(win, "C").mark:IsShown())
	Click(win, "D")
	Check("disabled: nothing, stays open", got.d == nil and win:IsShown())
	Click(win, "K")
	Check("a returned MenuResponse.Open keeps it open", got.k and win:IsShown())
	Click(win, "R2")
	Check("radio: set with its data, closes", got.radio == 2 and not win:IsShown())
	ns.ContextMenu(UIParent, Generator)
	Check("radio ticked when opened again", Find(win, "R2").mark:IsShown() and not Find(win, "R1").mark:IsShown())
	Click(win, "S")
	Check("an entry's entries open in place, Back on top", Texts(win) == "< S|S1|S2" and win:IsShown(), Texts(win))
	Click(win, "S2")
	Check("MenuResponse.Close in a submenu: back to the menu", got.s2 and Texts(win):find("^Title") ~= nil, Texts(win))
	Click(win, "S")
	Click(win, "< S")
	Check("Back: the menu again", Texts(win):find("^Title") ~= nil)
	Click(win, "S")
	Click(win, "S1")
	Check("a button in a submenu: run, all closed", got.s1 and not win:IsShown())
	ns.ContextMenu(UIParent, Generator)
	Click(win, "A")
	Check("button: run with its data, closes", got.a == "dataA" and not win:IsShown())
	ns.ContextMenu(UIParent, Generator)
	win:GetScript("OnKeyDown")(win, "ESCAPE")
	Check("Escape closes it", not win:IsShown())

	-- A long list: 15 rows at most, arrow rows to page, every entry reachable.
	local picked
	local function Long(_, root)
		for i = 1, 40 do root:CreateButton("E" .. i, function() picked = i end) end
	end
	ns.ContextMenu(UIParent, Long)
	local first = Shown(win)
	Check("long list: 15 rows, a down arrow last", #first == 15 and RowText(first[1]) == "E1" and RowText(first[15]) == "v",
		Texts(win))
	local guard = 0
	while Find(win, "v") and guard < 20 do Click(win, "v") guard = guard + 1 end
	local rows = Shown(win)
	Check("long list: paged to the end, an up arrow first, E40 last", RowText(rows[1]) == "^" and RowText(rows[#rows]) == "E40"
		and #rows <= 15, Texts(win))
	Click(win, "E40")
	Check("long list: the last entry picked", picked == 40 and not win:IsShown())
	ns.ContextMenu(UIParent, Long)
	win:GetScript("OnMouseWheel")(win, -1)
	Check("long list: the wheel moves it", RowText(Shown(win)[1]) == "^", Texts(win))
	win:Hide()

	-- A dropdown of ours: its open goes to our window, the pick to its setter.
	local ok, drop = ns.MenuDropdown(UIParent)
	local value = 1
	if ok and drop then
		drop:SetupMenu(function(_, root)
			for i = 1, 3 do
				root:CreateRadio("V" .. i, function() return value == i end, function() value = i end)
			end
		end)
		drop:SetMenuOpen(true) -- (the game's own click: SetMenuOpen > OpenMenu)
		if not ns.PadMenuOwner() then drop:OpenMenu() end
		Check("dropdown: opens in our window", ns.PadMenuOwner() == drop and Texts(win) == "V1|V2|V3", Texts(win))
		Check("dropdown: IsMenuOpen while ours is", drop:IsMenuOpen())
		Click(win, "V3")
		Check("dropdown: the pick set, closed", value == 3 and not win:IsShown() and ns.PadMenuOwner() == nil)
		drop:OpenMenu()
		drop:CloseMenu()
		Check("dropdown: CloseMenu shuts ours", not win:IsShown())
	else
		Check("dropdown made", false, "ns.MenuDropdown gave none")
	end

	-- The gamepad UI off: the game's menu, our window never shown.
	ns.padMenuForce = false
	local called
	local keep = MenuUtil.CreateContextMenu
	rawset(MenuUtil, "CreateContextMenu", function() called = true return "game" end)
	local menu = ns.ContextMenu(UIParent, Generator)
	rawset(MenuUtil, "CreateContextMenu", keep)
	Check("gamepad UI off: the game's menu", called and menu == "game" and not win:IsShown())
	ns.padMenuForce = true
end

-- Every dropdown the pages made, and every page bar's menu, opened in our
-- window: no error, something in it, no method the stand-in doesn't know.
local function EveryMenu(ns, pages, Flush)
	ns.padMenuForce = true
	local win
	local total, opened, empty, errors, disabled = 0, 0, {}, {}, 0
	for drop in pairs(ns.padDropdowns) do
		if drop.padGenerator then
			total = total + 1
			if not drop:IsEnabled() then
				disabled = disabled + 1
			else
				local ok, err = pcall(drop.OpenMenu, drop)
				win = ns.PadMenuWindow()
				if not ok then
					errors[#errors + 1] = tostring(err)
				elseif ns.PadMenuOwner() == drop then
					opened = opened + 1
					-- (A list empty on a fresh install - scripts, triggers - is empty in the game's menu too.)
					local made = win.root and #win.root.elementDescriptions or 0
					if made > 0 and #Shown(win) == 0 then
						local items = {}
						local root = win.root
						for _, d in ipairs(root and root.elementDescriptions or {}) do items[#items + 1] = tostring(d.kind) end
						-- (Where its generator is: the one the dropdown helper wraps.)
						local fn, where = drop.padGenerator, "?"
						for i = 1, 5 do
							local name, value = debug.getupvalue(fn, i)
							if name == "generator" and type(value) == "function" then fn = value break end
						end
						local info = debug.getinfo(fn, "S")
						if info then where = info.short_src:match("[^/\\]+$") .. ":" .. info.linedefined end
						empty[#empty + 1] = ("%s [%s]"):format(where, table.concat(items, " "))
					end
				end
				if win then win:Hide() end
			end
		end
	end
	Check(("every dropdown opens in our window (%d made, %d disabled)"):format(total, disabled),
		total > 20 and opened == total - disabled and #errors == 0,
		#errors > 0 and errors[1] or (opened .. " opened"))
	Check("every dropdown with entries draws them", #empty == 0, table.concat(empty, ", "))
	local bars, barOk = 0, 0
	for _, page in ipairs(pages) do
		pcall(ns.OpenOptions, page.key)
		Flush()
		local bar = page.canvas and page.canvas.pageBar
		local more = bar and bar.more
		if more and more:GetScript("OnClick") then
			bars = bars + 1
			local ok, err = pcall(more:GetScript("OnClick"), more, "LeftButton")
			win = ns.PadMenuWindow()
			if ok and win and win:IsShown() and #Shown(win) > 0 then
				barOk = barOk + 1
			else
				errors[#errors + 1] = tostring(page.key) .. ": " .. tostring(err or "not shown")
			end
			if win then win:Hide() end
		end
	end
	local cine = pages[1] and pages[1].canvas and pages[1].canvas.pageBar
	Check(("every page bar's menu (\"Reset...\", \"...\") opens in our window (%d bars)"):format(bars),
		bars > 0 and barOk == bars and cine ~= nil, errors[1])
	local names = {}
	for name in pairs(ns.padMenuUnknown) do names[#names + 1] = name end
	table.sort(names)
	Check("no menu method the stand-in doesn't know", #names == 0, table.concat(names, ", "))
end

rawset(_G, "MENU_DUMP_AFTER", function(ns, _, pages, Flush)
	local ok, err = pcall(Semantics, ns)
	if not ok then Check("semantics ran", false, err) end
	ok, err = pcall(EveryMenu, ns, pages, Flush)
	if not ok then Check("every menu ran", false, err) end
end)
local dump = assert(loadfile("Tools/style-lab/menu_dump.lua"))
-- (The scratch folder isn't kept in git: made here when a clean checkout or a cleanup left it out.)
local OUT = "Tools/offline/_scratch/padmenu-menu.json"
local probe = io.open(OUT, "w")
if probe then
	probe:close()
else
	os.execute('mkdir "Tools\\offline\\_scratch" 2>nul || mkdir -p Tools/offline/_scratch')
end
dump("forever", OUT, "gamepad")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end

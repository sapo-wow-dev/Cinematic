-- /cine debug namestylepage: the reworked Name Style page in game (Tools/names-rework-plan.md).
-- Looks for what a player SEES, not only what exists (2026-12-18: run q7bf2 passed 13 checks while its
-- shots showed names touching and, at another scale, on top of one another):
--   1 stage    each name at its true pixel height, and every name clear of every other, of its cell's
--              edge and of the stage's edge, at 6, 20, 50 and 80 px (Name and Second line) and at two
--              stage scales (a stand-in for other UI scales and resolutions)
--   2 tabs     every tab of Default, Friendly players and Hostile NPCs: no text on text, no text on a
--              control, nothing cut short, nothing outside the page (Steps.Collisions), one shot each
--   3 colorbars the result bar on Color by: shown, colored, and clear of the dropdown beside it
--   4 size     the pixel Size on the stage and the plates' read of it
--   5 ruler    the Size tab: its bands, distance and its text clear of every control
--   6 sizemode  Names are: each choice clicked, what is live and greyed, the line under them, Never bigger than
--   7 gameclass the class-color switch's warning and Cancel (nothing of the game's changes)
--   8 migration the login migration's result on the live profile
-- Hands off. Into CinematicDB.nameStylePageTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Page(r)
	ns.OpenOptions("Name Style")
	r:Sleep(1.5)
	-- (The Names line opens the tab last picked: Show, in run q6369, so every scroll check read the Show page.)
	if ns.ShowHubPage then
		ns.ShowHubPage("Name Style")
		r:Sleep(0.8)
	end
	-- (The Look tab, always: the page opens on the tab last picked, the Size tab after the ruler step or a
	-- player's last visit, and the stage and editor are hidden there: run qeae7, 2026-12-18: tabs
	-- audited "0 things" ten times on the Size tab, and its shots showed it.)
	if ns.nameStylePickTab then
		ns.nameStylePickTab(1)
		r:Sleep(0.4)
	end
	return ns.nameStyleStage, ns.nameStyleEditor
end

-- (What the audit says goes in the log whole, so a failed shot can be matched to its line.)
local function Audit(r, label, root, opts)
	local lines, n = Steps.Collisions(root, opts)
	for i = 1, math.min(#lines, 8) do r:Log("  " .. label .. ": " .. lines[i]) end
	r:Verdict(n > 0 and #lines == 0, ("%s: %d things looked at, %d collide%s"):format(label, n, #lines,
		#lines > 0 and (" (first: " .. lines[1] .. ")") or ""))
end

local function Unit(stage, row)
	for _, unit in ipairs({ stage:GetChildren() }) do if unit.row == row then return unit end end
end

ns.TestKit.Define({
	name = "namestylepage",
	key = "nameStylePageTest",
	title = "Name Style page rework",
	about = "the new Name Style page: stage, tabs, color bars, ruler, pixel sizes, class-color warning, migration, and no text colliding",
	settings = { "plateNameSizePx", "plateNameLine2Px", "plateNameStyle", "plateNameSizeBy", "plateNameMinPx", "plateNameMaxPx", "plateNameFarStep", "nameLookTargetSizePx" },
	files = { "Options.lua", "Style/Studio/Frames/Names.lua", "Plates/NameRowLook.lua" },
	context = function() return "Name Style page; Forever" end,
	steps = {
		{ key = "stage", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "stage: true size, nothing touching", handsOff = true, run = function(r)
			local stage = Page(r)
			r:Verdict(stage ~= nil, "the page made its stage")
			if not stage then return end
			local width0 = stage:GetWidth()
			r:Verdict(math.abs(width0 - 590) < 1, "the stage is the settings card's 590 wide: " .. width0)
			-- (3 x 3 at every size: the grid's height is three cells and a margin, and the chip shows exactly while names are drawn smaller.)
			local function Grid(label)
				local want = 24 + 3 * (stage.cellH or 0)
				r:Verdict(math.abs(stage:GetHeight() - want) < 1, ("%s: the stage is 3 cells tall: %.0f of 24 + 3 x %s"):format(label, stage:GetHeight(), tostring(stage.cellH)))
				local cols = {}
				for _, unit in ipairs({ stage:GetChildren() }) do
					if unit.row and unit:GetLeft() then cols[math.floor(unit:GetLeft() + 0.5)] = true end
				end
				local n = 0
				for _ in pairs(cols) do n = n + 1 end
				r:Verdict(n == 3, ("%s: three columns of kinds: %d"):format(label, n))
				r:Verdict((stage.fit or 1) >= 0.999 == not stage.chip:IsShown(), ("%s: the chip shows only while names are shrunk (fit %.2f, chip %s)"):format(label, stage.fit or -1, tostring(stage.chip:IsShown())))
			end
			local units = 0
			for _, unit in ipairs({ stage:GetChildren() }) do if unit.row and unit.sample then units = units + 1 end end
			r:Verdict(units >= 8, "a unit for each kind of name: " .. units)
			local function Opts() return { minGap = 6, inside = stage } end
			local function Heights(label)
				local _, h = Unit(stage, "Friends").sample.text:GetFont()
				local perUnit = stage:GetEffectiveScale() * (select(2, GetPhysicalScreenSize())) / 768 -- (read now: the scale moves)
				r:Log(("%s: Friendly players' name %s UI units = %.1f px on screen, fit %.2f, stage scale %.2f; %s"):format(label,
					tostring(h), (tonumber(h) or 0) * perUnit, stage.fit or -1, stage:GetEffectiveScale(), tostring(stage.fitInfo)))
				return (tonumber(h) or 0) * perUnit
			end
			r:Verdict((stage.fit or 0) >= 0.999 or stage.chip:IsShown(), "at the default size the names are true size, or the chip says they are not")
			-- Each size: the name as many pixels as it says (while it fits), and nothing colliding.
			for _, px in ipairs({ 20, 6, 50, 80 }) do
				r:Set("plateNameSizePx", px)
				stage:Refresh()
				r:Sleep(0.3)
				local onScreen = Heights(px .. " px")
				if (stage.fit or 0) >= 0.999 then
					r:Verdict(math.abs(onScreen - px) <= 1.5, ("a %d px name is %d px on screen"):format(px, math.floor(onScreen + 0.5)))
				else
					r:Log(("a %d px name does not fit its cell: drawn at fit %.2f of that, the same for every kind"):format(px, stage.fit))
				end
				r:Verdict(math.abs(stage:GetWidth() - width0) < 1, ("the stage keeps its width at %d px: %.0f, was %.0f"):format(px, stage:GetWidth(), width0))
				Grid(px .. " px")
				Audit(r, "stage at " .. px .. " px", stage, Opts())
				-- (The stage grows with the names: the page under it must follow, not be run over.)
				r:Sleep(0.3)
				Audit(r, "the page under the stage at " .. px .. " px", stage:GetParent(), { minGap = 0 })
				if px == 50 or px == 80 then r:Shot("stage at " .. px .. " px", { behind = stage }) end
			end
			-- Second line large with the name at its default.
			r:Set("plateNameSizePx", 20)
			r:Set("plateNameLine2Px", 60)
			stage:Refresh()
			-- (Names at their size, only the line too big: the chip names the second line, not the name's 20 px.)
			local chipText = stage.chip and stage.chip:IsShown() and stage.chip:GetText() or ""
			r:Log("chip with the second line at 60 px: '" .. chipText .. "', fit " .. string.format("%.2f", stage.fit or 1))
			if stage.fit and stage.fit < 0.999 then
				r:Verdict(chipText:find("Second line", 1, true) ~= nil, "the chip says the second line is what is shown smaller")
			end
			Audit(r, "stage, second line 60 px", stage, Opts())
			r:Shot("stage, second line 60 px", { behind = stage })
			r:Set("plateNameLine2Px", 20)
			-- Other UI scales: the whole settings window scaled, as a player's UI scale does (scaling the stage alone
			-- is not what a player can do: the page's own fit read it as a resize and left it 480 wide, run qd582).
			-- (Restored at the end of this block; a stop in between leaves it for the next /reload.)
			local panel = SettingsPanel
			local was = panel and panel:GetScale() or 1
			if panel then
				for _, factor in ipairs({ 0.6, 1.5 }) do
					panel:SetScale(was * factor)
					r:Sleep(0.6)
					stage:Refresh()
					r:Sleep(0.3)
					local onScreen = Heights(("window scale x%.1f"):format(factor))
					if (stage.fit or 0) >= 0.999 then
						r:Verdict(math.abs(onScreen - 20) <= 1.5, ("at scale x%.1f a 20 px name is %d px on screen"):format(factor, math.floor(onScreen + 0.5)))
					end
					Grid(("window scale x%.1f"):format(factor))
					Audit(r, ("stage at window scale x%.1f"):format(factor), stage, Opts())
					r:Shot(("stage at window scale x%.1f"):format(factor), { behind = stage })
				end
				panel:SetScale(was)
				r:Sleep(0.6)
				stage:Refresh()
				r:Sleep(0.3)
			else
				r:Skip("no settings window to scale")
			end
			local function Geometry(label)
				local spot, parent = stage.stackSpot, stage:GetParent()
				r:Log(("%s: stage %.0f wide [%s-%s], its spot %s-%s, its parent %.0f wide [%s-%s], scale stage %.2f parent %.2f window %.2f"):format(
					label, stage:GetWidth(), Steps.Show(stage:GetLeft()), Steps.Show(stage:GetRight()),
					Steps.Show(spot and spot:GetLeft()), Steps.Show(spot and spot:GetRight()), parent:GetWidth(),
					Steps.Show(parent:GetLeft()), Steps.Show(parent:GetRight()), stage:GetEffectiveScale(), parent:GetEffectiveScale(),
					SettingsPanel and SettingsPanel:GetEffectiveScale() or -1))
			end
			Geometry("after the scales")
			r:Log(("the stage after the window was scaled and put back: %.0f wide, was %.0f (the page's own fit leaves it; see Geometry)"):format(stage:GetWidth(), width0))
			-- A player's way back: close the settings and open them again.
			if SettingsPanel then SettingsPanel:Hide() end
			r:Sleep(0.5)
			Page(r)
			Geometry("after closing and opening the page")
			r:Verdict(math.abs(ns.nameStyleStage:GetWidth() - width0) < 1, ("the stage is its width after the page is closed and opened again: %.0f, was %.0f"):format(ns.nameStyleStage:GetWidth(), width0))
		end },
		{ key = "tabs", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "every tab: nothing colliding", handsOff = true, run = function(r)
			local stage, editor = Page(r)
			if not editor then return r:Skip("no editor") end
			local content = stage:GetParent()
			for _, variant in ipairs({ "all", "Friends", "HostileNPCs" }) do
				editor:Pick("text", variant)
				r:Sleep(0.5)
				local ids = {}
				for _, p in ipairs(editor.body and editor.body.parts or {}) do ids[#ids + 1] = p.id end
				r:Verdict(#ids == (variant == "all" and 4 or 3), ("%s has %d tabs: %s"):format(variant, #ids, table.concat(ids, ",")))
				for _, id in ipairs(ids) do
					editor:Pick(id, variant)
					r:Sleep(0.5)
					Audit(r, ("%s / %s"):format(variant, id), content, { minGap = 0 })
					r:Shot(("%s / %s"):format(variant, id), { behind = SettingsPanel or UIParent })
				end
			end
			editor:Pick("text", "all")
		end },
		{ key = "colorbars", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "color bars", handsOff = true, run = function(r)
			local _, editor = Page(r)
			if not editor then return r:Skip("no editor") end
			editor:Pick("text", "Friends")
			r:Sleep(0.6)
			local found = 0
			local function Walk(frame, depth)
				if depth > 6 or not frame or not frame.GetChildren then return end
				if frame.resultBase and frame.prop and frame:IsShown() then
					found = found + 1
					local cr, cg, cb = frame.resultBase:GetVertexColor()
					r:Log(("color bar on '%s': %.2f %.2f %.2f"):format(tostring(frame.prop.label), cr, cg, cb))
					-- (Clear of the controls in its row.)
					local bl, br, bt, bb = frame.resultBase:GetLeft(), frame.resultBase:GetRight(), frame.resultBase:GetTop(), frame.resultBase:GetBottom()
					local hit = 0
					for _, sibling in ipairs({ frame:GetChildren() }) do
						local sl, sr = sibling:GetLeft(), sibling:GetRight()
						local st, sb = sibling:GetTop(), sibling:GetBottom()
						local kind = sibling:GetObjectType()
						if sibling:IsShown() and sl and bl and (kind == "Button" or kind == "EditBox" or kind == "Slider" or kind == "CheckButton") and math.min(br, sr) - math.max(bl, sl) > 1
							and math.min(bt, st) - math.max(bb, sb) > 1 then
							hit = hit + 1
							r:Log(("  the bar [%.0f-%.0f x %.0f-%.0f] sits on %s '%s' [%.0f-%.0f x %.0f-%.0f]"):format(bl, br, bb, bt, kind,
								tostring(sibling.GetText and sibling:GetText() or sibling:GetName()), sl, sr, sb, st))
						end
					end
					r:Verdict(hit == 0, "the color bar is clear of its row's controls")
				end
				for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
			end
			Walk(editor.body, 0)
			r:Verdict(found >= 1, "a color bar on Friendly players' Color by: " .. found)
			r:Shot("Friendly players, color bar", { behind = SettingsPanel or UIParent })
			editor:Pick("text", "all")
		end },
		{ key = "size", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "pixel Size on the stage", handsOff = true, run = function(r)
			local stage = Page(r)
			if not stage then return r:Skip("no stage") end
			r:Set("plateNameSizePx", 20)
			stage:Refresh()
			local before = select(2, Unit(stage, "Friends").sample.text:GetFont())
			r:Set("plateNameSizePx", 30)
			r:Sleep(0.5)
			stage:Refresh()
			local after = select(2, Unit(stage, "Friends").sample.text:GetFont())
			r:Log(("Friendly players' name: %s -> %s UI units high with Default at 30 px"):format(tostring(before), tostring(after)))
			-- (30 px is wider than a cell holds at this scale: then the name is drawn smaller, and the chip says 30 px.)
			local chipSays30 = stage.fit and stage.fit < 0.999 and stage.chip and stage.chip:IsShown()
				and (stage.chip:GetText() or ""):find("30", 1, true) ~= nil
			r:Verdict(before and after and (after > before * 1.3 or chipSays30), "the stage's name grew with the pixels, or the chip says 30 px")
			r:Verdict(math.abs((ns.NameLookValue("all", "Size") or 0) * 20 - 30) < 0.01, "the plates' Size reads 30 px / 20")
			r:Shot("Default at 30 px", { behind = stage })
		end },
		{ key = "ruler", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "Size tab ruler", handsOff = true, run = function(r)
			Page(r)
			if ns.nameStylePickTab then ns.nameStylePickTab(2) end
			r:Sleep(0.8)
			local ruler = ns.nameStyleRuler
			r:Verdict(ruler ~= nil and ruler.frame:IsVisible(), "the ruler shows on the Size tab")
			if ruler then
				local ok, edge = pcall(GetCVar, "nameplateMaxDistance")
				r:Log(("nameplateMaxDistance %s; bars %.0f, %.0f, %.0f wide"):format(tostring(edge), ruler.bars[1].bar:GetWidth(),
					ruler.bars[2].bar:GetWidth(), ruler.bars[3].bar:GetWidth()))
				r:Verdict(ok and tonumber(edge) ~= nil, "the game's Nameplate distance is readable")
				Audit(r, "Size tab", ruler.frame:GetParent(), { minGap = 0 })
				-- (The 0 and the 60 yd sit centered on the ends, half past them: up to 14 units is by design.)
				Audit(r, "the ruler", ruler.frame, { minGap = 2, inside = ruler.frame, slack = 24 })
				r:Shot("Size tab", { behind = ruler.frame })
			end
			if ns.nameStylePickTab then ns.nameStylePickTab(1) end
		end },
		-- (2026-12-18, the Size tab rework, the user: "Size by" changed nothing you could see. Each choice is CLICKED, as
		-- a player does, then what is live and what is greyed is read off the controls, and the line under them.)
		{ key = "sizemode", proven = "namestylepage run qdbdb (2026-12-18): 29 pass, 0 fail", title = "Names are: Follow zoom, One size, Exact pixels", handsOff = true, run = function(r)
			Page(r)
			if ns.nameStylePickTab then ns.nameStylePickTab(2) end
			r:Sleep(0.8)
			local size = ns.nameStyleSize
			r:Verdict(size ~= nil and size.host:IsVisible(), "the Size tab's controls are there")
			if not size then return end
			local function Boxes()
				local found = {}
				local function Walk(frame)
					for _, child in ipairs({ frame:GetChildren() }) do
						if child.searchLabel then found[child.searchLabel] = child end
						Walk(child)
					end
				end
				Walk(size.host)
				return found
			end
			local function Choice(value)
				for _, button in ipairs(ns.nameSizeChoices or {}) do
					if button.value == value then return button end
				end
			end
			r:Set("plateNameSizeBy", "fixed")
			r:Set("plateNameSizePx", 20)
			for _, mode in ipairs({ "zoom", "fixed", "flat", "fixed" }) do
				local button = Choice(mode)
				r:Verdict(button ~= nil, "the choice " .. mode .. " is on the page")
				if button then button:Click() end
				r:Sleep(0.8)
				local boxes = Boxes()
				local minBox, maxBox = boxes["Never smaller than"], boxes["Never bigger than"]
				r:Verdict(minBox ~= nil and maxBox ~= nil, mode .. ": Never smaller than and Never bigger than are on the Size tab")
				local relative = mode ~= "flat"
				local far = Choice(0.8)
				r:Verdict(ns.db.plateNameSizeBy == mode, mode .. ": the click saved it (" .. tostring(ns.db.plateNameSizeBy) .. ")")
				if minBox and maxBox and far then
					r:Verdict(minBox:IsEnabled() == relative and maxBox:IsEnabled() == relative and far:IsEnabled() == relative,
						("%s: Never smaller / bigger than and Far names are %s (min %s, max %s, far %s)"):format(mode, relative and "live" or "greyed",
							tostring(minBox:IsEnabled()), tostring(maxBox:IsEnabled()), tostring(far:IsEnabled())))
				end
				local line = size.live:GetText() or ""
				r:Log(mode .. ": the line says: " .. line)
				if mode == "flat" then
					local want = math.floor((ns.NameLookValue("all", "Size") or 0) * 20 + 0.5)
					r:Verdict(line:find(tostring(want) .. " px", 1, true) ~= nil, ("flat: the line says Default's %d px"):format(want))
				else
					r:Verdict(line ~= "", mode .. ": the line says something (sizes, or that no nameplate is up to measure)")
				end
				Audit(r, "Size tab, " .. mode, size.host, { minGap = 0 })
				r:Shot("Size tab, " .. mode, { behind = size.host })
			end
			-- (Never smaller / bigger than are Default's Min and Max size: the number typed is the saved one.)
			local boxes = Boxes()
			if boxes["Never bigger than"] then
				-- (The wheel, as a player scrolls over the box: a SetText is not "typed" to the box (run q56c2's one fail).)
				local before = (ns.NameLookValue("all", "MaxPx"))
				local box = boxes["Never bigger than"]
				local wheel = box:GetScript("OnMouseWheel")
				r:Verdict(wheel ~= nil, "the box takes the mouse wheel")
				if wheel then wheel(box, 1) end
				r:Sleep(0.4)
				r:Verdict((ns.NameLookValue("all", "MaxPx")) == before + 1, ("Never bigger than, one wheel step up, is Default's Max size (%s -> %s)"):format(tostring(before), tostring((ns.NameLookValue("all", "MaxPx")))))
			end
			-- (The line's near / far / held numbers, on a made-up measure when no nameplate is up: the same Solve the
			-- plates use. Run q56c2 had no plate in view, so only "says no plate" was read.)
			r:Set("plateNameSizeBy", "fixed")
			r:Set("plateNameSizePx", 20)
			r:Set("plateNameMaxPx", 80)
			r:Set("plateNameMinPx", 6)
			r:Set("plateNameFarStep", 0.8)
			if ns.NameSizeNow then
				local free = ns.NameSizeNow({ pxPer = 21, scaleRatio = 1 })
				r:Log(("measure: near %s, far %s, held %s, raw %s"):format(tostring(free and free.near), tostring(free and free.far),
					tostring(free and free.held), tostring(free and free.raw)))
				r:Verdict(free ~= nil and free.near ~= nil and free.far ~= nil and free.near > 0 and free.far < free.near,
					"the line measures near and far (far smaller by Far names' step)")
				local nearPx = free and free.near or 0
				r:Set("plateNameMaxPx", math.max(12, math.floor(nearPx / 2)))
				local held = ns.NameSizeNow({ pxPer = 21, scaleRatio = 1 })
				r:Verdict(held ~= nil and held.held == "max" and held.near == math.max(12, math.floor(nearPx / 2)) and held.raw ~= nil and held.raw >= nearPx - 1,
					("Max size under the name holds it and the line says what it would be (near %s, raw %s, held %s)"):format(tostring(held and held.near),
						tostring(held and held.raw), tostring(held and held.held)))
				r:Log("the line then says: " .. tostring(ns.NameSizeLine and ns.NameSizeLine({ pxPer = 21, scaleRatio = 1 })))
			else
				r:Verdict(false, "ns.NameSizeNow is there")
			end
			if ns.nameStylePickTab then ns.nameStylePickTab(1) end
		end },
		{ key = "kindtree", title = "Applies to: the kinds as a tree", handsOff = true, run = function(r)
			-- (2026-12-18, the user: "this doesnt show the tree structure". The list indents each kind under the one it
			-- goes by, draws its branch lines, and puts a gold dot and a count on a kind with settings of yours.)
			local host = select(2, Page(r))
			local row = host and host.body and host.body.pickRow
			r:Verdict(row ~= nil and row.variantDrop:IsShown(), "Applies to is on the page")
			if not (row and row.variantDrop:IsShown()) then return end
			local own = ns.NameLookKey and ns.NameLookKey("Target", "SizePx")
			if own then r:Set(own, 26) end
			local function Open()
				if not (_G.CinematicStudioList and _G.CinematicStudioList:IsShown()) then row.variantDrop:Click() end
				r:Sleep(0.5)
				return _G.CinematicStudioList
			end
			local list = Open()
			r:Verdict(list ~= nil and list:IsShown(), "the list opens")
			if not list then return end
			local shown = {}
			for _, each in ipairs(list.rows) do if each:IsShown() then shown[#shown + 1] = each end end
			local rows = ns.NAME_ROWS
			r:Verdict(#shown == #rows, ("one row a kind (%d rows, %d kinds)"):format(#shown, #rows))
			local function Guides(each)
				local n = 0
				for _, g in ipairs(each.guides or {}) do if g:IsShown() then n = n + 1 end end
				return n
			end
			local function Step(each) return (Steps.Num(each.text:GetLeft()) or 0) - (Steps.Num(each:GetLeft()) or 0) end
			local bad, byKey = {}, {}
			for i, k in ipairs(rows) do
				local each = shown[i]
				if each then
					byKey[k.key] = each
					local want = 8 + k.depth * 14
					if each.text:GetText() ~= k.label then bad[#bad + 1] = k.key .. " is out of order" end
					if math.abs(Step(each) - want) > 1.5 then bad[#bad + 1] = ("%s text %.1f in, wanted %d"):format(k.key, Step(each), want) end
					if (k.depth > 0) ~= (Guides(each) >= 2) then bad[#bad + 1] = ("%s has %d branch lines at depth %d"):format(k.key, Guides(each), k.depth) end
				end
			end
			r:Verdict(#bad == 0, #bad == 0 and "every kind sits one step in under the kind it goes by, with its branch" or table.concat(bad, "; "))
			local gm, gmm, fr = byKey.GroupMembers, byKey.GroupMinions, byKey.Friends
			if gm and gmm and fr then
				r:Verdict(Step(fr) < Step(gm) and Step(gm) < Step(gmm), "Group members' minions are under Group members, under Friendly players")
				r:Verdict(Guides(gm) >= 3, "Group members' branch goes on to the kind after it (" .. Guides(gm) .. " lines)")
				r:Verdict(Guides(gmm) >= 3, "a line runs down past Group members' minions to the kinds under Friendly players (" .. Guides(gmm) .. " lines)")
			end
			local tk, df = byKey.Target, byKey.all
			if tk and own then
				r:Verdict(tk.cnt ~= nil and tk.cnt:IsShown() and tonumber(tk.cnt:GetText()) ~= nil and tonumber(tk.cnt:GetText()) >= 1,
					"Your target has a dot and a count: " .. tostring(tk.cnt and tk.cnt:GetText()))
			end
			r:Verdict(df and not (df.cnt and df.cnt:IsShown()) and Guides(df) == 0, "Default has no branch and no dot")
			r:Shot("Applies to as a tree", { behind = list })
			-- (Typed words list the matches flat: a branch needs its neighbors.)
			list.find:SetText("friendly")
			r:Sleep(0.4)
			local first
			for _, each in ipairs(list.rows) do if each:IsShown() then first = each break end end
			r:Verdict(first ~= nil and Guides(first) == 0 and math.abs(Step(first) - 8) <= 1.5, "typed words list the matches flat, no branch")
			list.find:SetText("")
			r:Sleep(0.3)
			-- (A pick: Group members from the tree, then Default back.)
			local function Pick(key)
				local list2 = Open()
				for _, each in ipairs(list2.rows) do
					if each:IsShown() and each.value == key then each:Click() break end
				end
				r:Sleep(0.5)
			end
			Pick("GroupMembers")
			r:Verdict(host.variant == "GroupMembers", "picking Group members from the tree picks it (" .. tostring(host.variant) .. ")")
			Pick("all")
			r:Verdict(host.variant == "all", "and Default again (" .. tostring(host.variant) .. ")")
		end },
		{ key = "gameclass", proven = "namestylepage run q9396 (2026-12-18): 67 pass, 0 fail", title = "class-color switch warning (Cancel)", handsOff = true, run = function(r)
			local _, editor = Page(r)
			local f = ns.Studio and ns.Studio.frames and ns.Studio.frames.names
			local prop
			for _, part in ipairs(f and f.parts or {}) do
				for _, g in ipairs(part.groups or {}) do
					for _, p in ipairs(g.props or {}) do if p.label == "Class colors for friendly names" then prop = p end end
				end
			end
			if not prop then return r:Skip("switch not found") end
			local was = GetCVar("nameplateUseClassColorForFriendlyPlayerUnitNames")
			prop.key.set(was ~= "1")
			r:Sleep(0.8)
			local shown = StaticPopup_Visible and StaticPopup_Visible("CINEMATIC_GAME_SETTING")
			r:Verdict(shown ~= nil and shown ~= false, "the warning popup shows before anything changes")
			if shown and _G[shown] then Audit(r, "the warning popup", _G[shown], { minGap = 0 }) end
			r:Shot("warning", { behind = SettingsPanel or UIParent })
			StaticPopup_Hide("CINEMATIC_GAME_SETTING")
			r:Sleep(0.5)
			local now = GetCVar("nameplateUseClassColorForFriendlyPlayerUnitNames")
			r:Verdict(now == was, ("Cancel left the game's setting at %s"):format(tostring(was)))
			if editor then editor:Pick("text", "all") end
		end },
		-- Scrolling (2026-12-18, the user's shot: "scrolling breaks the border"): the stage held in the corner
		-- of the page's view (StylePages.lua's sticky preview) sat over the settings card's border. Numbers
		-- first: where the view, the held card and the settings card are at each scroll, and a shot of each.
		{ key = "scroll", proven = "namestylepage run qbb6b (2026-12-18): 55 pass, 0 fail", title = "scrolled: where the held stage sits against the card's border", handsOff = true, run = function(r)
			local stage, editor = Page(r)
			if not editor then return r:Skip("no editor") end
			local scroll = stage:GetParent()
			while scroll and not (scroll.GetObjectType and scroll:GetObjectType() == "ScrollFrame") do scroll = scroll:GetParent() end
			if not scroll then return r:Skip("no scroll frame above the stage") end
			local function Rect(frame)
				if not frame then return "none" end
				local l, t, rt, b = frame:GetLeft(), frame:GetTop(), frame:GetRight(), frame:GetBottom()
				if not (l and t and rt and b) then return "not placed" end
				return ("L %.1f T %.1f R %.1f B %.1f (%.0f x %.0f)"):format(l, t, rt, b, rt - l, t - b)
			end
			local box = editor.box
			local home
			local function Look(label)
				local pin = stage.pin
				r:Log(("scroll %s: %.0f of %.0f; view %s"):format(label, scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange(), Rect(scroll)))
				r:Log(("  held %s, t %s; band %s; stage %s, scale %.2f"):format(tostring(pin and pin.on), tostring(pin and pin.t),
					Rect(pin and pin.band), Rect(stage), stage:GetScale()))
				r:Log("  settings card " .. Rect(box and box.GetLeft and box or nil) .. "; its tabs row " .. Rect(editor.body))
				if pin and pin.on and pin.band then
					local bl, vl = pin.band:GetLeft(), scroll:GetLeft()
					local bt, vt = pin.band:GetTop(), scroll:GetTop()
					local br, vr = pin.band:GetRight(), scroll:GetRight()
					if bl and vl and bt and vt and br and vr then
						r:Verdict(bl >= vl - 0.5 and br <= vr + 0.5 and bt <= vt + 0.5,
							("%s: the held card is inside the page's view: left %+.1f, right %+.1f, top %+.1f"):format(label, bl - vl, vr - br, vt - bt))
					end
				end
				-- (The card as it is not held: its width and left stay the same while the stage is held, run q5a0d
				-- had it 28 wider and 14 further left.)
				local cl, cr = box and box:GetLeft(), box and box:GetRight()
				if cl and cr then
					if not home then home = { cl, cr } end
					r:Verdict(math.abs(cl - home[1]) < 1.5 and math.abs(cr - home[2]) < 1.5,
						("%s: the settings card keeps its sides: left %+.1f, right %+.1f from the top"):format(label, cl - home[1], cr - home[2]))
				end
				-- (What the player sees of the border: the card's four sides inside the page's view with room to
				-- spare, its rows inside it, and, unheld, its sides the stage's.)
				local vl, vr = scroll:GetLeft(), scroll:GetRight()
				if cl and cr and vl and vr then
					r:Verdict(cl >= vl + 6 and cr <= vr - 6, ("%s: the card's sides are 6+ inside the view: left %+.1f, right %+.1f"):format(label, cl - vl, vr - cr))
				end
				local bl2, br2 = editor.body and editor.body:GetLeft(), editor.body and editor.body:GetRight()
				if cl and cr and bl2 and br2 then
					r:Verdict(bl2 >= cl + 6 and br2 <= cr - 6, ("%s: the rows are 6+ inside the card: left %+.1f, right %+.1f"):format(label, bl2 - cl, cr - br2))
				end
				if cl and cr and not (pin and pin.on) and stage:IsVisible() and stage:GetLeft() then
					r:Verdict(math.abs(cl - stage:GetLeft()) < 1.5 and math.abs(cr - stage:GetRight()) < 1.5,
						("%s: the card's sides are the stage's: left %+.1f, right %+.1f"):format(label, cl - stage:GetLeft(), cr - stage:GetRight()))
				end
				r:Shot("scrolled " .. label, { behind = SettingsPanel or UIParent })
			end
			-- (Another kind and another tab: the card's height and rows differ, its sides must not.)
			local function Sweep(name, variant, part, ys)
				editor:Pick(part, variant)
				home = nil
				scroll:SetVerticalScroll(0)
				r:Sleep(0.8)
				Look(name .. ", at the top")
				for _, y in ipairs(ys) do
					scroll:SetVerticalScroll(math.min(y, scroll:GetVerticalScrollRange()))
					r:Sleep(0.8)
					Look(("%s, %d down"):format(name, y))
				end
				scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
				r:Sleep(0.8)
				Look(name .. ", at the bottom")
			end
			local function Where(label)
				local parent = stage:GetParent()
				local home = stage.pin and stage.pin.home
				local hosts = ns.nameStyleTabHosts or {}
				local function Who(f)
					return f == hosts[1] and "the Look tab's frame" or f == hosts[2] and "the Size tab's frame" or f == stage:GetParent():GetParent() and "the page" or "something else"
				end
				r:Log(("  %s: stage visible %s, shown %s, parent %s (shown %s), home %s (shown %s), held %s"):format(label,
					tostring(stage:IsVisible()), tostring(stage:IsShown()), tostring(parent and Who(parent)),
					tostring(parent and parent:IsShown()), tostring(home and Who(home)),
					tostring(home and home:IsShown()), tostring(stage.pin and stage.pin.on)))
				r:Verdict(not stage:IsVisible(), label .. ": the stage is not drawn over the Size tab")
			end
			-- (Before anything is scrolled: is the stage on the Size tab at all?)
			if ns.nameStylePickTab then
				ns.nameStylePickTab(2)
				r:Sleep(0.8)
				Where("Size tab, nothing scrolled yet")
				r:Shot("Size tab, nothing scrolled yet", { behind = SettingsPanel or UIParent })
				ns.nameStylePickTab(1)
				r:Sleep(0.8)
			end
			Sweep("Default", "all", "text", { 40, 160, 400 })
			local ids = {}
			for _, p in ipairs(editor.body and editor.body.parts or {}) do ids[#ids + 1] = p.id end
			if #ids > 1 then Sweep("Default " .. ids[#ids], "all", ids[#ids], { 160 }) end
			Sweep("Friendly players", "Friends", "text", { 160 })
			editor:Pick("text", "all")
			-- (The Size tab after the stage was held: the stage belongs to the Look tab and must not show over the
			-- Size rows, run q2af6's shot: the whole stage drawn over the ruler.)
			if ns.nameStylePickTab then
				scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
				r:Sleep(0.8)
				ns.nameStylePickTab(2)
				r:Sleep(0.8)
				Where("Size tab, picked while held")
				scroll:SetVerticalScroll(0)
				r:Sleep(0.8)
				Where("Size tab, at the top")
				scroll:SetVerticalScroll(math.min(120, scroll:GetVerticalScrollRange()))
				r:Sleep(0.8)
				Look("Size tab, 120 down")
				Where("Size tab, 120 down")
				ns.nameStylePickTab(1)
				r:Sleep(0.8)
				Look("Look tab again")
			end
			scroll:SetVerticalScroll(0)
			r:Sleep(0.6)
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

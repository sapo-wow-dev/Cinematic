-- The settings layout check's newer rules (Style/PageShots.lua's
-- ns.PageLayoutFindings, run by the Menu Lab and /cine debug pageshots),
-- offline on the lab's real layout (Tools/style-lab/frames.lua):
--   python -I Tools/offline/run.py Tools/offline/layoutrules.lua <forever|retail> < /dev/null
-- Each rule once firing and once quiet, on a page made here:
--   past its box: a row running past a folder tab row's framed box (the
--     Nameplates Style tab, 2026-12-06), named by its row's label; one in it,
--     none; a box that's only the line under the tabs (1 px), none;
--   a part scaled down (a grid shrunk to fit) measured where it's drawn;
--   textures count, not only text (the lab gives every region IsTruncated);
--   an empty box; a box with a row, not empty;
--   controls on controls by what they draw: two buttons crossing, found;
--     a row's hover button holding its ticks, a text button's click box under
--     the next one's, neither;
--   a grid column's cells off their heading, found; lined up, none;
--   the top line's Style button hidden for want of room, found; shown, none.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local F = dofile("Tools/style-lab/frames.lua")
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	-- (Only what's told to clips, as the Menu Lab has it: the stand-in's
	-- "stub" answer made every frame clip, and a rule button grown past its
	-- row was cut at the row's edge, never past the box.)
	w.Methods.DoesClipChildren = function(self) return rawget(self, "_clips") and true or false end
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

if not ns.PageLayoutFindings then
	Check("the layout check is there", false)
	os.exit(1)
end

-- A page: 700 x 600 at the screen's top left.
local function Page()
	local canvas = CreateFrame("Frame", nil, UIParent)
	canvas:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	canvas:SetSize(700, 600)
	canvas:Show()
	return canvas
end
-- A folder tab row's framed box at x, y (from the page's top left), w x h.
local function Box(canvas, x, y, w, h)
	local panel = ns.FolderTabs(canvas, { { "One" }, { "Two" } })
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
	panel:SetSize(w, h)
	panel:Show()
	return panel
end
local function Tex(frame, x, y, w, h)
	local tex = frame:CreateTexture(nil, "BACKGROUND")
	tex:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
	tex:SetSize(w, h)
	tex:SetColorTexture(1, 1, 1, 0.3)
	return tex
end
local function Words(frame, text, x, y)
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
	label:SetText(text)
	return label
end
-- A row: its label at its left, a band w wide.
local function Row(canvas, label, x, y, w)
	local row = CreateFrame("Frame", nil, canvas)
	row:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
	row:SetSize(w, 24)
	Tex(row, 0, 0, w, 24)
	Words(row, label, 4, 6)
	row:Show()
	return row
end
local function Find(canvas)
	local _, _, _, _, _, boxed, clash, empty, column = ns.PageLayoutFindings(canvas)
	return { boxed = boxed or {}, clash = clash or {}, empty = empty or {}, column = column or {} }
end
local function Has(list, words)
	for _, line in ipairs(list) do
		if line:find(words, 1, true) then return line end
	end
end

-- Past its box.
do
	local canvas = Page()
	Box(canvas, 10, 40, 400, 200)
	Row(canvas, "Inside row", 20, 60, 300)
	Row(canvas, "Long row", 20, 100, 460)
	local found = Find(canvas)
	local line = Has(found.boxed, "Long row")
	Check("a row past its box is found, by its label", line ~= nil, table.concat(found.boxed, "; "))
	Check("...by how far (+70 right)", line and line:find("+70 right", 1, true) ~= nil, line)
	Check("a row inside its box isn't", not Has(found.boxed, "Inside row"), table.concat(found.boxed, "; "))
	Check("a box with rows isn't empty", #found.empty == 0, table.concat(found.empty, "; "))
end

-- Only the line under the tabs (1 px): not a box.
do
	local canvas = Page()
	Box(canvas, 10, 40, 400, 1)
	Row(canvas, "Under a line", 20, 60, 460)
	local found = Find(canvas)
	Check("a 1 px tab line isn't a box", #found.boxed == 0 and #found.empty == 0,
		table.concat(found.boxed, "; ") .. table.concat(found.empty, "; "))
end

-- A part scaled down: where it's drawn, not its own units.
do
	local canvas = Page()
	Box(canvas, 10, 40, 400, 200)
	local holder = CreateFrame("Frame", nil, canvas)
	holder:SetScale(0.5)
	holder:SetPoint("TOPLEFT", canvas, "TOPLEFT", 40, -120) -- (in its own units: 20, 60 on the page)
	holder:SetSize(840, 60)
	holder:Show()
	Row(holder, "Scaled row", 0, 0, 840) -- (420 drawn: 20 to 440, 30 past)
	Row(holder, "Scaled short", 0, 30, 700) -- (350 drawn: inside)
	local found = Find(canvas)
	local line = Has(found.boxed, "Scaled row")
	Check("a scaled row past its box is found where it's drawn (+30)", line and line:find("+30 right", 1, true) ~= nil,
		table.concat(found.boxed, "; "))
	Check("a scaled row inside isn't (its own 700 > the box's 400)", not Has(found.boxed, "Scaled short"),
		table.concat(found.boxed, "; "))
end

-- An empty box.
do
	local canvas = Page()
	Box(canvas, 10, 40, 400, 200)
	local found = Find(canvas)
	Check("an empty box is found", #found.empty == 1, table.concat(found.empty, "; "))
end

-- Controls on controls.
do
	local canvas = Page()
	local function Button(x, y, w, h, text, drawn)
		local button = CreateFrame("Button", nil, canvas)
		button:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
		button:SetSize(w, h)
		if drawn then Tex(button, 0, 0, w, h) end
		if text then Words(button, text, 2, 2) end
		button:Show()
		return button
	end
	Button(20, 20, 100, 24, "Alpha", true)
	Button(100, 30, 100, 24, "Beta", true) -- (20 x 14 over Alpha)
	Button(20, 100, 400, 26, nil, true) -- (a row's hover button...)
	Button(30, 102, 20, 20, "Tick", true) -- (...holding a tick)
	Button(20, 200, 120, 30, "Gold", false) -- (text buttons: click boxes cross, words don't)
	Button(20, 215, 120, 30, "None", false)
	local found = Find(canvas)
	Check("two controls crossing are found", Has(found.clash, "Alpha") and Has(found.clash, "Beta") ~= nil,
		table.concat(found.clash, "; "))
	Check("a hover button holding its tick isn't", not Has(found.clash, "Tick"), table.concat(found.clash, "; "))
	Check("text buttons whose click boxes cross aren't", not Has(found.clash, "Gold"), table.concat(found.clash, "; "))
	Check("just the one clash", #found.clash == 1, table.concat(found.clash, "; "))
end

-- A grid column's cells against its heading.
do
	local canvas = Page()
	local function Head(col, text, x, y, w)
		local head = Words(canvas, text, x, y)
		head:SetWidth(w)
		head:SetJustifyH("CENTER")
		head.layoutHead = col
	end
	local function Cell(col, x, y, w)
		local cell = CreateFrame("Button", nil, canvas)
		cell:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, -y)
		cell:SetSize(w, 20)
		Tex(cell, 0, 0, w, 20)
		cell.layoutCell = col
		cell:Show()
	end
	Head("combat", "Combat", 100, 20, 100) -- (center 150)
	Cell("combat", 100, 50, 100) -- (lined up)
	Cell("combat", 100, 80, 100)
	Head("target", "Target", 220, 20, 100) -- (center 270)
	Cell("target", 240, 50, 100) -- (center 290: 20 off)
	Cell("target", 240, 80, 100)
	local found = Find(canvas)
	local line = Has(found.column, "Target")
	Check("cells off their heading are found", line and line:find("2 cells", 1, true) and line:find("+20", 1, true) ~= nil,
		table.concat(found.column, "; "))
	Check("cells under their heading aren't", not Has(found.column, "Combat"), table.concat(found.column, "; "))
end

-- The real grid (UI/GridRows.lua): its headings and cells carry their column,
-- lined up under them; a row laid out 20 px off its headings is found.
do
	local canvas = Page()
	local kit = { controls = {}, Tooltip = function() end, Refresh = function() end,
		FrameHeading = function(parent, text)
			local heading = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			heading:SetText(text)
			heading:SetSize(90, 24)
			heading:SetJustifyH("CENTER")
			return heading
		end }
	local top = CreateFrame("Frame", nil, canvas)
	top:SetPoint("TOPLEFT", canvas, "TOPLEFT", 10, -20)
	top:SetSize(1, 1)
	top:Show()
	local made = ns.GridHeadings(kit, canvas, top, 150, {})
	Check("the grid's headings carry their column", #made > 0 and made[1].layoutHead ~= nil,
		made[1] and tostring(made[1].layoutHead))
	local menus = { [1] = { { "In combat", function() return false end, function() end } },
		[2] = { { "Enemy", function() return false end, function() end } },
		[3] = { { "Cities", function() return false end, function() end } } }
	local spec = { always = { isOn = function() return false end, set = function() end }, menus = menus }
	local row = ns.GridRow(kit, canvas, 150, {}, spec)
	row:SetPoint("TOPLEFT", top, "TOPLEFT", 150, -40)
	row:Show()
	local found = Find(canvas)
	Check("a real grid row under its headings: lined up", #found.column == 0, table.concat(found.column, "; "))
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", top, "TOPLEFT", 170, -40)
	found = Find(canvas)
	Check("the same row 20 px off: every column found", #found.column >= 3, table.concat(found.column, "; "))
	-- (A dropdown showing long words keeps its column's width: German's
	-- "Außerhalb des Kampfes" grew the Letterbox Combat cell 32 px, 16 px
	-- off its heading, the Menu Lab 2026-12-06.)
	local longMenus = { [1] = { { "Außerhalb des Kampfes und noch viel mehr", function() return true end,
		function() end } }, [2] = menus[2], [3] = menus[3] }
	local longRow = ns.GridRow(kit, canvas, 150, {}, { always = spec.always, menus = longMenus })
	row:Hide()
	longRow:SetPoint("TOPLEFT", top, "TOPLEFT", 150, -40)
	longRow:Show()
	longRow:Refresh()
	found = Find(canvas)
	Check("a dropdown with long words stays under its heading", #found.column == 0,
		table.concat(found.column, "; "))
end

-- A real grid row with a long rule in its dropdowns' place stays its width
-- in a box just round it: the rule button grew to its words past the Edit
-- button and 6 px past the Nameplates Target tab's box (/cine debug sweep
-- boxes, run q8204).
do
	local canvas = Page()
	local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
	ns.GetDB().frameRules = ns.GetDB().frameRules or {}
	-- (Its words well past the box: the button draws no back here, only them.)
	ns.GetDB().frameRules.layoutRulesTest = "enemyplayer or hostilenpc or neutralplayer or neutralnpc or "
		.. "friendlyplayer or friendlynpc or combat or instance or cities or openworld or pvp or bgs"
	local spec = { always = { isOn = function() return false end, set = function() end },
		menus = { [1] = { { "In combat", function() return false end, function() end } } },
		rule = { key = function() return "layoutRulesTest" end, label = function() return "Test" end,
			words = function() return {} end } }
	local row = ns.GridRow(kit, canvas, 150, { edit = true }, spec)
	row:SetPoint("TOPLEFT", canvas, "TOPLEFT", 170, -60)
	row:Show()
	row:Refresh()
	local box = Box(canvas, 10, 40, 150 + ns.GridWidth({ edit = true }) + 24, 60)
	Words(box, "Rule row", 10, 26)
	local found = Find(canvas)
	Check("a row with a long rule stays in its box", #found.boxed == 0, table.concat(found.boxed, "; "))
	ns.GetDB().frameRules.layoutRulesTest = nil
end

-- The top line's Style button: a path too long hides it (Options.lua's PlaceStar), the check says so.
do
	ns.OpenOptions("Nameplates")
	local canvas = ns.PageCanvas("Nameplates")
	local link = canvas and canvas.content and canvas.content.lookLink
	local bar = link and link:GetParent().pageBar
	Check("Nameplates & Names has its Style button and top line", link ~= nil and bar ~= nil)
	if link and bar then
		-- (On screen, the settings window's width: with no place, nothing measures.)
		local window = link:GetParent()
		window:SetParent(UIParent)
		window:ClearAllPoints()
		window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		window:SetSize(660, 600)
		window:Show()
		local HIDDEN = "Style button is hidden"
		bar.PlaceStar()
		Check("the top line measures", link:GetLeft() ~= nil and bar.pageText:GetRight() ~= nil)
		Check("the Style button shows, nothing found", link:IsShown() and not Has((ns.PageLayoutFindings(canvas)), HIDDEN))
		local text = bar.pageText:GetText()
		bar.pageText:SetText(("Long "):rep(120))
		bar.PlaceStar()
		Check("a path too long hides it, and that's found", not link:IsShown()
			and Has((ns.PageLayoutFindings(canvas)), HIDDEN) ~= nil)
		bar.pageText:SetText(text)
		bar.PlaceStar()
		Check("room again: back, nothing found", link:IsShown() and not Has((ns.PageLayoutFindings(canvas)), HIDDEN))
	end
end

print(fails == 0 and ("layoutrules %s: all passed"):format(client) or ("layoutrules %s: %d failed"):format(client, fails))
if fails > 0 then os.exit(1) end

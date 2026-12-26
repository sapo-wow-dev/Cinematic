-- Style, one page (Style/StylePage.lua): each part's Theme, My own, Off, the themes, Undo, and what a theme leaves alone:
--   python -I Tools/offline/run.py Tools/offline/stylepage.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
-- luacheck: ignore 111 112 113 121 122 143 211 212 431
local out = "Tools/style-lab/out/stylepage-" .. client .. ".json"
local fails, count = 0, 0
local function Check(name, ok, why)
	count = count + 1
	if not ok then
		fails = fails + 1
		print(("FAIL %s%s"):format(name, why and ": " .. tostring(why) or ""))
	end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
local db, P = ns.GetDB(), ns.stylePage
local Studio = ns.Studio
local warned = #wow.warnings
local Open = ns.OpenOptions
local function OpenPage(page) Open(page) Flush(SettingsPanel, 0.6) end
OpenPage("Style General") -- (the Overview's line)
Check("the page opens on its line", ns.PageOnScreen("Style General"), db.hubLastTab and db.hubLastTab.Style)
Check("its body is made", P.root ~= nil and P.pages.home ~= nil)
Check("it opens on the first view", P.view == "home" and P.strip:IsShown() and not P.pages.parts)
if not P.root then return end
local parts = {}
for _, part in ipairs(P.PARTS) do parts[part.id] = part end
local function State(id) return P.State(parts[id]) end
local function Pick(id, value) P.Pick(parts[id], value) end
local function Is(name, id, want) Check(name, State(id) == want, tostring(State(id)) .. ", wanted " .. tostring(want)) end
local function Same(name, got, want) Check(name, got == want, tostring(got) .. ", wanted " .. tostring(want)) end

-- (The Menu Lab turns every look on: as a new player has them.)
for _, part in ipairs(P.PARTS) do
	for _, key in ipairs({ part.switch or false, part.switch2 or false }) do if key then db[key] = ns.DEFAULTS[key] end end
end
db.styleTheme = nil
ns.BumpSettings()
P.Draw()

-- A new player: the game's look, and a theme picked turns its parts on, as always.
Is("start: unit frames", "Unit Frames", "off")
Is("start: damage", "Damage Vision", "theme")
-- The choices are on the first view, one under each sample.
local names = ns.PageMade("Name Style")
Same("first view: a choice under each sample", #P.rows, names and 6 or 5)
for _, piece in ipairs(P.pieces) do
	Check("on it: " .. piece.id, piece.row == nil and piece.id == "name" and not names or piece.row and piece.row:IsVisible()
		and piece.row.pick.words:GetText() ~= "")
end
Check("Interface's switch there only while it's off", not P.turn:IsShown())
P.pages.home.more:Click()
Same("More opened", P.view, "more")
Check("the first view's choices gone", not P.caps:IsShown())
Check("no strip there", not P.strip:IsShown())
Same("start: every row here", #P.rows, ns.PageMade("Name Style") and 12 or 11)
Same("More: the parts with no sample", #P.pages.more.parts, 6)
Check("the plate and the names side by side", P.pieces[5].id == "plate" and P.pieces[6].id == "name")
local function Row(id) for _, row in ipairs(P.rows) do if row.part.id == id then return row end end end
P.PickTheme("codex")
Same("a theme: picked", db.styleTheme, "codex")
Is("a theme: unit frames on it", "Unit Frames", "theme")
Is("a theme: minimap on", "Minimap", "on")
local codexTexture = db.ufTexture

-- A row's word opens its choices, one picked is set, the word again shuts it.
local tips = Row("Tooltips")
tips.pick:Click()
Check("the choices open", P.menu:IsShown() and P.menu.anchor == tips.pick)
tips.pick:Click()
Check("the word again shuts them", not P.menu:IsShown())
tips.pick:Click()
for _, b in ipairs(P.menu.buttons) do if b:IsShown() and b.value == "own" then b:Click() break end end
Is("a choice picked", "Tooltips", "own")
Check("and shut", not P.menu:IsShown())
Same("its word", tips.pick.words:GetText(), ns.L["My own"])
Studio.Undo()
Is("undone", "Tooltips", "theme")

-- Cast Bars go with Unit Frames, their own switch never touched by its row.
for _, on in ipairs({ true, false }) do
	db.unitCastStyle = on
	for _, value in ipairs({ "off", "theme", "own", "theme" }) do
		Pick("Unit Frames", value)
		Same("cast bars left by Unit Frames " .. value, db.unitCastStyle, on)
	end
end
db.unitCastStyle = ns.DEFAULTS.unitCastStyle
-- Text on You goes with Combat Text, only as its row's changed.
if ns.PageMade("Self Text Style") and ns.PageMade("Combat Text Style") then
	db.combatTextStyle, db.selfTextStyle = true, false
	Is("combat text alone on", "Combat Text", "on")
	P.PickTheme("codex")
	Same("a theme leaves Text on You", db.selfTextStyle, false)
	Pick("Combat Text", "off")
	Pick("Combat Text", "on")
	Same("both on", db.selfTextStyle, true)
	Pick("Combat Text", "off")
	Same("both off", db.selfTextStyle, false)
	Pick("Combat Text", "on")
end

-- My own, then another theme: left alone.
Pick("Unit Frames", "own")
db.ufHealthColor = "class"
Is("own", "Unit Frames", "own")
Is("own: raid frames still the theme's", "Raid Frames", "theme")
Pick("Tooltips", "off")
P.PickTheme("reel")
Same("another theme: my own kept", db.ufHealthColor, "class")
Same("another theme: my own texture kept", db.ufTexture, codexTexture)
Is("another theme: still my own", "Unit Frames", "own")
Is("another theme: Off stays off", "Tooltips", "off")
Is("another theme: bubbles, once one with tooltips, on it", "Chat Bubbles", "theme")

-- Back on the theme, and My own again: mine come back.
Pick("Unit Frames", "theme")
Is("theme again", "Unit Frames", "theme")
Check("theme again: its color", db.ufHealthColor ~= "class", db.ufHealthColor)
Check("mine kept beside", db.styleOwnKeptUnit ~= "")
Pick("Unit Frames", "own")
Same("my own again: my color", db.ufHealthColor, "class")
Same("nothing kept beside now", db.styleOwnKeptUnit, "")
Studio.Undo()
Is("undo: the theme's", "Unit Frames", "theme")
Studio.Undo()
Same("undo twice: mine", db.ufHealthColor, "class")

-- A setting changed on its own page shows as My own, and a theme leaves it.
db.rfTexture = "zz-not-a-theme's"
Is("changed on its page", "Raid Frames", "own")
P.PickTheme("codex")
Same("a theme leaves it", db.rfTexture, "zz-not-a-theme's")
Studio.Undo()
Same("undo a theme: the one before", db.styleTheme, "reel")

-- All to Theme.
P.AllToTheme("Interface")
for _, id in ipairs({ "Unit Frames", "Raid Frames", "Tooltips", "Nameplates", "Action Bars" }) do Is("all to theme: " .. id, id, "theme") end
Studio.Undo()
Is("undo all to theme", "Tooltips", "off")

-- Interface off: only the game's frames.
db.styleGeneral = false
P.Go("home")
Check("interface off: its switch on the first view", P.turn:IsShown() and P.turn:IsVisible())
Check("interface off: its frames grey, names not", Row("Unit Frames").shield:IsShown() and not (names and Row("Names").shield:IsShown()))
P.turn.switch:Click()
Same("pressed there: on", db.styleGeneral, true)
Check("and gone", not P.turn:IsShown())
Check("not grey", not Row("Unit Frames").shield:IsShown())
db.styleGeneral = false
P.Go("more")
Is("interface off: its choice kept", "Raid Frames", "own")
Is("interface off: visions unchanged", "Damage Vision", "theme")
P.PickTheme("reel")
Same("a theme turns Interface on", db.styleGeneral, true)

-- A Vision's look off on its own page, names.
db.damageVisionLook = false
Is("a look off by hand", "Damage Vision", "own")
Pick("Damage Vision", "theme")
Same("on the theme: its look on", db.damageVisionLook, true)
-- The Visions' one row: My own with any of them on its own, and Theme puts only those back.
Is("visions: all on the theme", "Visions", "theme")
Pick("Range Vision", "own")
Is("visions: one on its own", "Visions", "own")
Is("visions: the others not", "Damage Vision", "theme")
Pick("Visions", "theme")
Is("visions: back", "Range Vision", "theme")
Pick("Visions", "own")
Is("visions: every one", "Damage Vision", "own")
Studio.Undo()
Is("visions: one Undo", "Damage Vision", "theme")
if ns.PageMade("Name Style") then
	db.plateNameStyle = false
	Is("names off: none picked", "Names", nil)
	Pick("Names", "cinematic")
	Same("names: picked", db.nameTheme, "cinematic")
	Same("names: turned on", db.plateNameStyle, true)
end

-- A theme only pointed at changes nothing.
local before = {}
for key, value in pairs(db) do before[key] = value end
for _, card in ipairs(P.cards) do
	card:GetScript("OnEnter")(card)
	card:GetScript("OnLeave")(card)
end
for key, value in pairs(before) do Check("pointed at: " .. tostring(key), db[key] == value) end
for key in pairs(db) do Check("pointed at, new: " .. tostring(key), before[key] ~= nil or db[key] == nil) end

-- A stranger's word in a share code: only that part's own settings.
db.styleOwnKeptUnit = "styleGeneral=b:false;ufHealthColor=s:class;handleFrames=b:false;ufTexture=n:5"
Pick("Unit Frames", "theme")
db.styleOwnKeptUnit = "styleGeneral=b:false;ufHealthColor=s:class;handleFrames=b:false;ufTexture=n:5"
Pick("Unit Frames", "own")
Same("a strange word: its own setting", db.ufHealthColor, "class")
Check("a strange word: others left", db.styleGeneral == true and type(db.ufTexture) ~= "number")

-- The old names, Fonts bars shapes, the links back.
OpenPage("Style Quick")
Same("Quick Settings opens More", P.view, "more")
local more = P.pages.more
Check("two columns, each word shown", #more.rows >= 9 and more.rows[1].pick.words:GetText() ~= "", #more.rows)
local outline
for _, frame in ipairs(more.rows) do if frame.row.l == "Outline" then outline = frame end end
db.styleOutline = ns.ThemeSetting("styleOutline") == 2 and 1 or 2
P.Draw()
Check("one changed: its own word", outline.pick.words:GetText() ~= ns.L["Theme"], outline.pick.words:GetText())
outline.pick:Click()
Check("its list open, the small one", P.menu:IsShown() and P.menu.anchor == outline.pick)
P.CloseMenu()
for _, row in ipairs(P.fine) do
	local odd
	if row.options then
		for _, option in ipairs(row.options()) do
			local text = option.text or option[3] or option[2]
			if option.value == "general" or tostring(text):find("false", 1, true) then odd = tostring(text) end
		end
	end
	Check("no choice that follows itself: " .. row.l, not odd, odd)
end
more.rows[1].pick:Click()
local point, rel, relPoint = CinematicStudioList:GetPoint(1)
Check("a font's list, with samples, in from the right", Studio.C.ListShown() == more.rows[1].pick and point == "TOPRIGHT"
	and rel == more.rows[1].pick and relPoint == "BOTTOMRIGHT")
Studio.C.CloseList()
more.head.back:Click()
Same("back to the first view", P.view, "home")
-- A border of your own: its size and color with the rest, each with the theme's to go back to.
P.Go("more")
local function Fine(name) for _, frame in ipairs(more.rows) do if frame.row.l == name then return frame end end end
db.styleBorder = "none"
P.Draw()
Check("no size without one", not Fine("Size"):IsShown() and not Fine("Color"):IsShown())
local low = more.box:GetHeight()
db.styleBorder = "custom"
P.Draw()
Check("its size and color", Fine("Size"):IsShown() and Fine("Color"):IsShown() and more.box:GetHeight() > low)
Fine("Size").pick:Click()
for _, b in ipairs(P.menu.buttons) do if b:IsShown() and b.value == 4 then b:Click() break end end
Same("a size picked", db.styleBorderSize, 4)
Same("its words", Fine("Size").pick.words:GetText(), "4 px")
Fine("Color").pick:Click()
Check("the colors open", P.colors:IsShown())
P.colors.dots.dots[2]:Click()
Check("a color picked, and shut", math.abs(db.styleBorderR - 196 / 255) < 0.01 and not P.colors:IsShown(), db.styleBorderR)
Fine("Color").pick:Click()
P.colors.dots.dots[1]:Click()
Check("the theme's color again", math.abs((db.styleBorderR or 0) - (ns.ThemeSetting("styleBorderR") or ns.DEFAULTS.styleBorderR)) < 0.01, db.styleBorderR)
Fine("Color").pick:Click()
P.Go("home")
Check("the colors shut with the page", not P.colors:IsShown())
-- A search match opens where its row is.
P.Show(parts["Tooltips"])
Same("found: tooltips on More", P.view, "more")
local cast = P.Show(parts["Unit Frame Cast Bars"])
Check("found: cast bars by Unit Frames' sample", P.view == "home" and cast == Row("Unit Frames"))
-- Another language, in place only after the files loaded (2026-12-26: Russian had no font rows, English choices).
if arg and arg[2] == nil and P.PARTS then
	Check("its choices in the language in use", Row("Unit Frames").pick.words:GetText() == ns.L["Theme"] or State("Unit Frames") ~= "theme")
end
-- The top line: Unload Style and the search in "...", here only.
local bar
for _, button in ipairs(ns.loadButtons or {}) do if button.part == "style" then bar = button end end
Check("Unload Style isn't on the line", bar and not bar:IsShown() and bar.inMenu)
Check("found for the tests all the same", ns.ShownLoadButton("style") == bar)
Check("its rows", #P.fine >= 10, #P.fine)
OpenPage("Style Themes")
Check("Your themes opens", ns.PageOnScreen("Style Themes"))
OpenPage("Style Pages")
Check("Pages opens the page", ns.PageOnScreen("Style General"))
for _, page in ipairs({ "Interface Recolor", "Style Overrides", "Visions Style" }) do
	OpenPage(page)
	Check(page .. " opens", ns.PageOnScreen(page))
end

-- Who had the theme kept off several parts by one setting.
local function Of(store) ns.StylePartsForImport(store) return store end
local old = Of({ styleThemeReachFrames = false, styleThemeReachVisions = false, styleThemeReachPanels = true })
for _, part in ipairs({ "Unit", "Personal", "Raid", "AllVisions", "Damage", "Range", "Quest", "Roll", "Emote", "Cards" }) do
	Same("before: " .. part .. " kept off", old["styleThemeReach" .. part], false)
end
Same("before: tooltips not", old.styleThemeReachTooltips, nil)
Same("before: the old one gone", old.styleThemeReachFrames, nil)
local demo = Of({ styleThemeReachFrames = false, styleDemoRestore = { __reach = { Frames = true, Panels = false, Bars = true } } })
Same("a demo cut short: yours", demo.styleDemoRestore.__reach.Unit, true)
Same("a demo cut short: yours off", demo.styleDemoRestore.__reach.Bubbles, false)
Check("a demo cut short: the old name gone", demo.styleDemoRestore.__reach.Frames == nil)
for i = warned + 1, #wow.warnings do Check("a warning", false, wow.warnings[i]) end
print(("%s stylepage %s: %d checks, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, count, fails))
end
-- (arg 2: a picture's state in place of the checks: home, more (a border of your own), or a theme's key; drawn into arg 3, a Menu Lab dump; arg 4: a language.)
local shot = arg and arg[2]
if shot then
	_G.MENU_DUMP_AFTER = nil
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local ns = all[1]
			local P, done = ns.stylePage, nil
			local draw = P.Draw
			function P.Draw(...)
				if not done and P.under and P.under:IsVisible() then
					done = true
					ns.GetDB().styleGeneral = true
					if shot ~= "home" then P.PickTheme(shot == "more" and "glade" or shot) end
					for _, part in ipairs(P.PARTS) do if part.id == "Raid Frames" then P.Pick(part, "own") end end
					if shot == "more" then P.view = shot ns.GetDB().styleBorder = "custom" end
				end
				return draw(...)
			end
			return unpack(all)
		end
	end
	assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, arg[3], "only=style general" .. (arg[4] and ",lang=" .. arg[4] or ""))
	os.exit(0)
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=style")
os.remove(out)
os.exit(fails == 0 and 0 or 1)

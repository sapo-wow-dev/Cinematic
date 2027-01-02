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
Check("it opens on the first view", P.view == "home" and (P.sets and P.sets.cards or P.strip):IsShown() and not P.pages.parts)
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
-- (Chat with them since Chat Style, 2026-12-28.)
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
-- (The top line's menu, Unload Style in it: pagebar.lua.)
Check("its rows", #P.fine >= 10, #P.fine)
OpenPage("Style Themes")
Check("Your themes opens", ns.PageOnScreen("Style Themes"))
OpenPage("Style Pages")
Check("Pages opens the page", ns.PageOnScreen("Style General"))
for _, page in ipairs({ "Interface Recolor", "Style Overrides", "Visions Style" }) do
	OpenPage(page)
	Check(page .. " opens", ns.PageOnScreen(page))
end

-- The sets (Style/Class/StyleBuilder.lua): The game's, Class, Basic, the builder's switches, and one Undo each back to the start.
if P.sets then
	local S, Class = P.sets, ns.ClassSet
	OpenPage("Style General")
	P.PickTheme("codex")
	P.AllToTheme() -- (the checks before left some their own)
	P.Pick(parts["Tooltips"], "own")
	local KEYS = { "styleTheme", "styleClassOn", "styleBasicTheme", "styleBasicPages", "ufStyle", "abStyle", "prdStyle", "rfStyle", "cdmStyle", "chatStyle", "tooltipStyle",
		"minimapStyle", "combatTextStyle", "styleThemeReachUnit", "styleThemeReachTooltips" }
	for key in pairs(Class.DEFAULTS) do KEYS[#KEYS + 1] = key end
	for _, each in ipairs(Class.PARTS) do KEYS[#KEYS + 1] = each.key end
	table.sort(KEYS)
	local function Now()
		local said = {}
		for i, key in ipairs(KEYS) do
			local value = db[key]
			if value == nil then value = ns.DEFAULTS[key] end
			said[i] = key .. "=" .. tostring(value)
		end
		return table.concat(said, " ")
	end
	local start = Now()
	local function Undone(name, before) Studio.Undo() Same(name .. ": one Undo", Now(), before) end
	-- (The dev copy has one more, Race after Class: Dev/RaceCard.lua, never the release.)
	local race = S.list.race
	Same("sets: its cards", table.concat(S.order, " "), race and "game class race basic" or "game class basic")
	Same("sets: a card each", #S.list, #S.order)
	if race then
		local before = Now()
		race:GetScript("OnEnter")(race)
		race:GetScript("OnLeave")(race)
		race:Click()
		Check("Race: on, the page as it was", ns.ThemesTwoSaved().theme == "orc" and P.view == "home")
		race:Click()
		Check("Race: off again", ns.ThemesTwoSaved().theme == nil)
		if Now() ~= before then Undone("Race", before) end
	end
	Check("sets: Basic is on", Class.Now() == "basic" and S.list.basic.theme_:GetText() ~= "")
	S.list.class:Click()
	Check("Class: its builder opens", P.view == "class" and S.stage:IsVisible() and S.strip:IsShown() and not S.cards:IsShown() and not P.strip:IsShown())
	Check("Class: on, the game's look under it, Basic's theme kept", Class.On() and db.styleTheme == "game" and db.styleBasicTheme == "codex")
	Is("Class: Unit Frames wears it", "Unit Frames", "theme")
	Is("Class: Tooltips has no class art, yours stays", "Tooltips", "own")
	Is("Class: Raid Frames the game's", "Raid Frames", "off")
	Check("Class: the path says so", (function() local words, back = P.canvas.innerStep() return words == ns.L["Class"] and back ~= nil end)())
	local on = Now()
	local rows = P.pages.class.rows
	Same("Class: a line a part", #rows, #Class.PARTS)
	for _, row in ipairs(rows) do Check("Class: on as the page opens, from Gilded Codex, " .. row.id, row.switch.value == true and row.mine:GetText() == "") end
	for i, row in ipairs(rows) do
		local key = Class.PARTS[i].key
		row:Click()
		Check("Class: off, " .. row.id, db[key] == false and row.switch.value == false)
		row.switch:Click()
		Check("Class: its switch, on again, " .. row.id, db[key] == true and row.switch.value == true)
		Studio.Undo()
		Studio.Undo()
		Same("Class: two Undos, " .. row.id, Now(), on)
	end
	-- (Your own cast bar, its width or its look: the class's switch still takes it, one Undo gives it back; card
	-- 2026-12-31-class-cast-width.md. The stand-in has no real cast bar: its page's answer alone.)
	do
		local ClassKit, cast = ns.ThemesTwoKit, nil
		local Taken, unit = ClassKit.CastTaken, db.ufStyle
		ClassKit.CastTaken = function() return ns.CastLookChanges("PLAYER") and "our cast bar page dresses it" or nil end
		for _, row in ipairs(rows) do if row.id == "cast" then cast = row end end
		local WIDTH = { game = { "pct", 1, 0 }, percent = { "pct", 1.5, 0 }, pixels = { "px", 1, 300 } }
		local ran = dofile("Tools/offline/matrix.lua").Run({
			name = "class-cast-width",
			dims = { { "width", { "game", "percent", "pixels" } }, { "look", { "game", "own" } } },
			cell = function(c)
				local wide = WIDTH[c.width]
				db.ufStyle = true
				db.plateCastPlayerWidthUnit, db.plateCastPlayerWidth, db.plateCastPlayerWidthPx = wide[1], wide[2], wide[3]
				db.plateCastGameAs_PLAYER = c.look == "own"
				ns.BumpSettings()
				P.Draw()
				local mine = cast.mine:GetText() ~= ""
				cast:Click()
				local out = ("%s, clicked %s, page %s, look %s"):format(mine and "yours" or "the class's", cast.switch.value and "the class's" or mine and "yours" or "off",
					db.playerCastStyle == false and "off" or "on", db.plateCastOn_PLAYER == false and "off" or "on")
				if db.plateCastPlayerWidth ~= wide[2] or db.plateCastPlayerWidthPx ~= wide[3] then out = out .. ", width lost" end
				Studio.Undo()
				if (cast.mine:GetText() ~= "") ~= mine or db.playerCastStyle == false or db.plateCastOn_PLAYER == false then out = out .. ", not undone" end
				return out
			end,
			pins = { { "", "yours, clicked the class's, page off, look on" }, { "width=game", "yours, clicked the class's, page on, look off" },
				{ "width=game look=game", "the class's, clicked off, page on, look on" } },
		})
		Check("Class: its cast bar switch takes yours, whatever its width", (ran.fails or 0) == 0)
		for _, key in ipairs({ "plateCastPlayerWidthUnit", "plateCastPlayerWidth", "plateCastPlayerWidthPx", "plateCastGameAs_PLAYER" }) do db[key] = ns.DEFAULTS[key] end
		db.ufStyle, ClassKit.CastTaken = unit, Taken
		ns.BumpSettings()
		P.Draw()
	end
	for _, each in ipairs(Class.PARTS) do db[each.key] = false end
	P.Draw()
	Is("Class: every frame off, Unit Frames off", "Unit Frames", "off")
	local page = P.pages.class
	Check("Class: rules with nothing to rule are grey", page.moves:GetAlpha() < 1 and page.others:GetAlpha() < 1 and page.rares:GetAlpha() < 1)
	for _, each in ipairs(Class.PARTS) do db[each.key] = true end
	P.Draw()
	Check("Class: and back", page.moves:GetAlpha() == 1 and page.others:GetAlpha() == 1 and page.rares:GetAlpha() == 1)
	for _, rule in ipairs({ { page.others, "styleClassOthers" }, { page.rares, "styleClassRares" } }) do
		rule[1].pick:Click()
		for _, b in ipairs(P.menu.buttons) do if b:IsShown() and b.value == "mine" then b:Click() break end end
		Same("Class: a rule picked, " .. rule[2], db[rule[2]], "mine")
		Undone("Class: " .. rule[2], on)
	end
	page.rares:GetScript("OnEnter")(page.rares)
	Same("Class: Rares & Elites pointed at", S.show, "elite")
	page.rares:GetScript("OnLeave")(page.rares)
	rows[1]:GetScript("OnEnter")(rows[1])
	Same("Class: another line after it, him gone", S.show, nil)
	page.moves:Click()
	Check("Class: Animation off", db.styleClassMoves == false)
	Undone("Class: Animation", on)
	-- Theme Look, by its own buttons: written, drawn at once in the picture, one Undo; grey for a class with no SD pictures.
	db.styleClassTheme = "shaman"
	P.Draw()
	local shaman, look = Now(), page.quality.pick
	Same("Class: Theme Look, three picks", #look.buttons, 3)
	Check("Class: Theme Look on Auto, not grey", look.buttons[1].on and not look.buttons[2].on and page.quality:GetAlpha() == 1)
	look.buttons[3]:Click()
	Check("Class: SD picked", db.styleClassLook == "SD" and look.buttons[3].on and not look.buttons[1].on and ns.ClassSD() == true)
	Undone("Class: Theme Look", shaman)
	Check("Class: and its pictures back", ns.ClassSD() == false and look.buttons[1].on)
	local none -- (a class with no SD pictures yet, while there is one)
	for _, key in ipairs(ns.ClassSet.CLASSES) do if not ns.ClassSet.HasSD(key) then none = key end end
	if none then
		db.styleClassTheme = none
		P.Draw()
		Check("Class: no SD pictures, Theme Look grey", page.quality:GetAlpha() < 1)
	end
	db.styleClassTheme = "auto"
	P.Draw()
	Same("Class: Auto first, then all 13", #S.tiles, 14)
	Check("Class: Auto is first", S.tiles[1].key == "auto" and S.tiles[1]:IsShown())
	S.tiles[3]:Click()
	Same("Class: a theme picked", db.styleClassTheme, S.tiles[3].key)
	Undone("Class: a theme", on)
	P.Pick(parts["Unit Frames"], "own")
	Is("Class: Unit Frames your own", "Unit Frames", "own")
	Check("Class: then no class frames", not Class.Pick().parts.player and Class.Pick().parts.bar)
	P.Pick(parts["Unit Frames"], "theme")
	Check("Class: back on the class", Class.Pick().parts.player == true)
	Studio.Undo()
	Studio.Undo()
	Same("Class: both undone", Now(), on)
	Check("mouse button 4 goes to the first view", ns.PageInnerBack() and P.view == "home" and S.cards:IsShown())
	Check("and from there it's not ours", ns.PageInnerBack() == false)
	-- (Looking a setting up never changes the set.)
	S.list.game:Click()
	Check("The game's: on, no builder", Class.Now() == "game" and P.view == "home" and not Class.On())
	local game = Now()
	for _, f in ipairs({ P.stands:GetChildren() }) do if f.settingKey == "styleClassMoves" then f.openSection() end end
	Check("found by search: the set stays", Now() == game and P.view == "home")
	S.list.basic:Click()
	Check("Basic: its builder, its own theme again", P.view == "basic" and db.styleTheme == "codex" and P.strip:IsShown() and not S.strip:IsShown())
	Is("Basic: yours still yours", "Tooltips", "own")
	local basic = Now()
	for _, row in ipairs(P.pages.basic.rows) do
		if row.switch then
			local was = State(row.id)
			row:Click()
			Check("Basic: off, " .. row.id, State(row.id) == (was ~= "off" and "off" or row.part.kind == 2 and "on" or "theme"), was .. " to " .. tostring(State(row.id)))
			Undone("Basic: " .. row.id, basic)
		else Same("Basic: Visions have a choice, no switch", row.id, "Visions") end
	end
	local order = {}
	for i, theme in ipairs(S.List()) do
		Check("Basic: not The game's in its strip", theme.key ~= "game")
		order[i], order[theme.key] = theme.key, i
	end
	Same("Basic: Moonlit Glade first", order[1], "glade")
	Same("Basic: Silver Screen right after Void Whisper", order.reel, order.void + 1)
	Check("Basic: every built-in there, once", #order >= #ns.StyleThemeList() - 1 and order.codex == 2)
	Studio.Undo() -- (Basic)
	Same("an Undo of the set: the first view", P.view, "home")
	Studio.Undo() -- (The game's)
	Studio.Undo() -- (Class)
	Same("every set undone: as it started", Now(), start)
	P.PickTheme("game")
	P.PickTheme("codex")
	-- (A theme put on somewhere else takes Class off.)
	S.Use("class")
	local kept = ns.StyleSnapshot()
	ns.ApplyStyleTheme("codex", true)
	Check("a theme from Your themes: Basic", Class.Now() == "basic" and not Class.On())
	ns.RestoreStyleSnapshot(kept)
	Check("put back: Class again", Class.Now() == "class" and Class.On())
	ns.ApplyStyleTheme("codex", true)
	P.Go("home")
	-- (Basic opened from its card: its strip at the theme it has, wherever it was left; card 2026-12-31-basic-strip-picked.)
	local list = S.List()
	local ran = dofile("Tools/offline/matrix.lua").Run({
		name = "basic-strip",
		dims = { { "theme", { "first", "last" } }, { "left", { "first", "last" } }, { "from", { "game", "basic" } } },
		cell = function(c)
			local want = list[c.theme == "first" and 1 or #list].key
			P.PickTheme(want)
			if c.from == "game" then S.Use("game") end
			P.from = c.left == "first" and 1 or #list
			S.Use("basic")
			local seen = false
			for _, card in ipairs(P.cards) do seen = seen or card:IsShown() and card.theme.key == want end
			local out = db.styleTheme == want and (seen and "in view" or "out of sight") or "another theme"
			P.Go("home")
			return out
		end,
		pins = { { "", "in view" } },
	})
	Check("Basic opens with its theme in view", (ran.fails or 0) == 0)
	P.PickTheme("codex")
	P.Go("home")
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
-- (arg 2: a picture's state in place of the checks: home, more (a border of your own), class, basic (the theme builder), or a theme's key; drawn into arg 3, a Menu Lab dump; arg 4: a language.)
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
					if shot ~= "home" then P.PickTheme((shot == "more" or shot == "class" or shot == "basic") and "glade" or shot) end
					for _, part in ipairs(P.PARTS) do if part.id == "Raid Frames" then P.Pick(part, "own") end end
					if shot == "more" then P.view = shot ns.GetDB().styleBorder = "custom" end
					if shot == "class" or shot == "basic" then P.sets.Use(shot) end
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

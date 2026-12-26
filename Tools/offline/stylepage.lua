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
Check("start: every row here", #P.rows >= 18, #P.rows)
P.PickTheme("codex")
Same("a theme: picked", db.styleTheme, "codex")
Is("a theme: unit frames on it", "Unit Frames", "theme")
Is("a theme: minimap on", "Minimap", "on")
local codexTexture = db.ufTexture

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
P.Draw()
Is("interface off: its choice kept", "Raid Frames", "own")
Is("interface off: visions unchanged", "Damage Vision", "theme")
P.PickTheme("reel")
Same("a theme turns Interface on", db.styleGeneral, true)

-- A Vision's look off on its own page, names.
db.damageVisionLook = false
Is("a look off by hand", "Damage Vision", "own")
Pick("Damage Vision", "theme")
Same("on the theme: its look on", db.damageVisionLook, true)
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
Same("Quick Settings opens Fonts, bars, shapes", P.view, "more")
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
-- (arg 2: a picture's state in place of the checks: more, or a theme's key; drawn into arg 3, a Menu Lab dump.)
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
					if shot == "more" then P.view = "more" else P.PickTheme(shot) end
				end
				return draw(...)
			end
			return unpack(all)
		end
	end
	assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, arg[3], "only=style general")
	os.exit(0)
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=style")
os.remove(out)
os.exit(fails == 0 and 0 or 1)

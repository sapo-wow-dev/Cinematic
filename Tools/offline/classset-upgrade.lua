-- The Style page's class themes (ClassSet.lua's styleClass... and styleBasic... settings) and players from before them:
--   python -I Tools/offline/run.py Tools/offline/classset-upgrade.lua [forever|retail] < /dev/null
-- An old save keeps its look and has Class off; a share code (both forms) and a backup carry the class picked; a code from before
-- them never turns it on; values that mean nothing are harmless; a profile switch, a reset and Style left out keep each choice.
-- Each part is a load of its own, on what the one before saved. The .toc: the player's once it has the class themes.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")

local function Has(toc)
	local file = assert(io.open(toc, "r"))
	local text = file:read("*a")
	file:close()
	return text:find("ClassSet%.lua") ~= nil
end
local toc = arg and arg[2] or Has("Cinematic.toc") and "Cinematic.toc" or "CinematicDev.toc"
print("on " .. toc)

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end
-- One login on these saved settings (nil: a new install).
local ns, wow, clock
local function Login(saved)
	clock = Kit.Clock()
	CinematicDB, CinematicCharDB = nil, nil
	ns, wow = dofile("Tools/offline/load.lua")(client, toc, function(...)
		clock.Install(...)
		CinematicDB = Copy(saved)
	end)
	assert(ns.db, "the settings didn't load")
	ns.SwitchProfileLayout = nil -- (Edit Mode's layouts: the stand-in has none)
	return ns.db
end
-- As the game writes them at logout.
local function Logout()
	ns.SaveProfile()
	return Copy(CinematicDB)
end
local function IsClassKey(key) return type(key) == "string" and (key:find("^styleClass") or key:find("^styleBasic")) and true or false end
local function Strip(t)
	for key, value in pairs(t) do
		if IsClassKey(key) then t[key] = nil elseif type(value) == "table" then Strip(value) end
	end
	return t
end
-- Every setting that isn't a class one, live, that differs.
local function Moved(before, after)
	local list = {}
	for key in pairs(ns.DEFAULTS) do
		local a, b = before[key], after[key]
		if not IsClassKey(key) and type(a) ~= "table" and type(b) ~= "table" and a ~= b then
			list[#list + 1] = ("%s %s -> %s"):format(key, tostring(a), tostring(b))
		end
	end
	table.sort(list)
	return table.concat(list, ", ")
end
local function AtStart(db)
	for key, value in pairs(ns.ClassSet.DEFAULTS) do
		if db[key] ~= value then return key .. "=" .. tostring(db[key]) end
	end
	return "all"
end

-- A player from before, on each look: saved by today's code, the class settings taken out.
local db = Login(nil)
db.profileChosen, db.offUntilPicked = true, nil
Kit.Check("the class settings are here", ns.ClassSet ~= nil and ns.DEFAULTS.styleClassOn == false, toc)
local keys = 0
for key in pairs(ns.ClassSet.DEFAULTS) do
	keys = keys + 1
	if not ns.IsProfileKey(key) or not ns.KnownProfileSetting(key, ns.DEFAULTS[key]) then Kit.Check("a profile's setting: " .. key, false) end
end
Kit.Is("how many", keys, 15)
Kit.Is("a new install: Class off", ns.ClassSet.Now(), "game")
Kit.Check("a new install: the profile isn't changed by them", not ns.ProfileChanged() or ns.db.styleClassOn == false)
ns.NewProfile("Mine")
db.styleGeneral = true
local mine = ns.AddMyStyleTheme("reel", "My look")
Kit.Check("a theme of yours", type(mine) == "string", mine)
local plain = Strip(Logout())

local old = {}
for _, theme in ipairs({ "game", "codex", mine }) do
	Login(plain)
	Kit.Check("put on: " .. theme, ns.ApplyStyleTheme(theme) == true)
	old[theme] = Strip(Logout())
end
for _, theme in ipairs({ "game", "codex", mine }) do
	db = Login(old[theme])
	local name = "a save from before on " .. theme
	Kit.Is(name .. ": its theme", db.styleTheme, theme)
	Kit.Is(name .. ": nothing else moved", Moved(old[theme], db), "")
	Kit.Is(name .. ": the set", ns.ClassSet.Now(), theme == "game" and "game" or "basic")
	Kit.Check(name .. ": no class look asked for", not ns.ClassSet.On() and ns.ClassSet.Pick().key == nil)
	Kit.Is(name .. ": every class setting at its start", AtStart(db), "all")
	Kit.Check(name .. ": nothing put on", not ns.ClassSet.dressed)
	local again = Login(Logout())
	Kit.Is(name .. ": the next login the same", again.styleTheme .. " " .. AtStart(again), theme .. " all")
end

-- Class picked, with a choice in each kind of setting.
db = Login(old.codex)
local writes = ns.ClassSet.Writes("class", nil, ns.StyleThemeWrites("game", {}))
for _, each in ipairs(writes) do db[each[1]] = each[2] end
db.styleClassTheme, db.styleClassLook, db.styleClassOthers, db.styleClassMoves, db.styleClassPet = "shaman", "SD", "mine", false, false
ns.BumpSettings()
Kit.Is("Class picked", ns.ClassSet.Now() .. " over " .. db.styleTheme .. ", back to " .. db.styleBasicTheme, "class over game, back to codex")
local function Choice(t)
	local said = {}
	for key, default in pairs(ns.ClassSet.DEFAULTS) do
		local value = t[key]
		if value == nil then value = default end
		said[#said + 1] = key .. "=" .. tostring(value)
	end
	table.sort(said)
	return table.concat(said, " ")
end
local picked = Choice(db)
ns.SaveProfile()
local shared = ns.ProfileForSharing("Mine")
Kit.Is("a code holds only what differs", tostring(shared.styleClassOn) .. " " .. tostring(shared.styleClassRares), "true nil")
local codes = { short = ns.ExportProfile("Mine"), long = ns.ExportProfile("Mine", true) }
local saved = Logout()

-- The same after a login, another profile and back, and its codes.
db = Login(saved)
Kit.Is("the next login keeps the choice", Choice(db), picked)
Kit.Check("another profile", ns.SetProfile("Cinema") ~= false and ns.ActiveProfile() == "Cinema", ns.ActiveProfile())
Kit.Is("another profile: Class off there", AtStart(db), "all")
ns.SetProfile("Mine")
Kit.Is("and back: the choice", Choice(db), picked)
for form, code in pairs(codes) do
	local info, why = ns.ReadSharedProfile(code)
	if Kit.Check(form .. " code: read", info ~= nil, why) then
		Kit.Is(form .. " code: nothing skipped", info.skipped, 0)
		Kit.Is(form .. " code: the choice", Choice(info.settings), picked)
		Kit.Check(form .. " code: added", ns.AddSharedProfile("From " .. form, info.settings, nil, info.icon))
		Kit.Is(form .. " code: live", Choice(db), picked)
	end
end

-- Codes made by hand: one from before, and one that means nothing.
local function Made(settings, since)
	local info, why = ns.ReadSharedProfile(ns.PackShared("CINE", 1, { format = 1, version = "v", name = "M", npcWord = "target",
		defaultsSince = since, settings = settings }))
	assert(info, why)
	return info
end
for _, theme in ipairs({ "codex", "game" }) do
	ns.SetProfile("Mine") -- (Class on as it comes in)
	local info = Made({ styleTheme = theme ~= "game" and theme or nil, styleFont = "x" }, 20270201)
	ns.AddSharedProfile("Before " .. theme, info.settings)
	Kit.Is("a code from before, " .. theme .. ": Class off, its look", ns.ClassSet.Now() .. " " .. db.styleTheme .. " " .. AtStart(db),
		(theme == "game" and "game game" or "basic codex") .. " all")
end
local bad = Made({ styleClassOn = "yes", styleClassMoves = 1, styleClassPlayer = {}, styleClassTheme = 5, styleClassNew = true, styleFont = "x" }, 20270201)
Kit.Is("values of the wrong kind: skipped", bad.skipped, 5)
for key in pairs(ns.ClassSet.DEFAULTS) do if bad.settings[key] ~= nil then Kit.Check("taken: " .. key, false) end end
local warned = #wow.warnings
local odd = Made({ styleClassOn = true, styleClassTheme = "nonsense", styleClassLook = "%s", styleClassOthers = "%d", styleClassRares = "",
	styleBasicTheme = "nowhere", styleBasicPages = "styleGeneral enabled %s ufStyle" }, 20270201)
local ran, err = pcall(function()
	ns.AddSharedProfile("Odd", odd.settings)
	clock.Advance(1)
	ns.ApplyClassSet(true)
	clock.Advance(1)
end)
Kit.Check("words that mean nothing: no error", ran, err)
Kit.Is("no warning either", table.concat(wow.warnings, "; ", warned + 1), "")
Kit.Is("they come to your own class", ns.ClassSet.Pick().key, ns.ClassSet.Yours())
local back = {}
for _, each in ipairs(ns.ClassSet.Writes("basic", "codex", {})) do back[each[1]] = each[2] end
Kit.Check("the pages kept by name turn on only pages of the list", back.styleGeneral == nil and back.enabled == nil and back.styleClassOn == false)

-- A theme of theirs Basic goes back to (u:<number>) is one of yours by the same number, or none: never taken from a code.
local theirs = Made({ styleClassOn = true, styleBasicTheme = mine, styleFont = "x" }, 20270201)
Kit.Check("their own theme isn't taken for yours of the same number", theirs.settings.styleBasicTheme ~= mine, theirs.settings.styleBasicTheme)

-- A theme put on elsewhere takes Class off, its Undo puts it back; a reset goes to the profile's start.
ns.SetProfile("Mine")
ns.ApplyStyleTheme("codex")
Kit.Is("a theme put on elsewhere: Class off", ns.ClassSet.Now(), "basic")
ns.UndoStyleTheme()
Kit.Is("undone: the choice", Choice(db), picked)
Kit.Check("the profile reset", ns.ResetProfile())
Kit.Is("reset: Class off, all at their start", ns.ClassSet.Now() .. " " .. AtStart(db), "game all")

-- Style left out: kept, not on, and there again with it.
Login(saved)
ns.SetModuleWanted("style", false) -- (keeps the part's defaults, for its settings to stay a profile's)
Login(Logout())
Kit.Check("Style left out", not ns.ModuleLoaded("style") and (not ns.ClassSet or not ns.ClassSet.On()))
ns.SetProfile("Cinema")
ns.SetProfile("Mine")
ns.SetModuleWanted("style", true)
db = Login(Logout())
Kit.Is("Style back: the choice as it was", Choice(db), picked)
Kit.Done()
-- luacheck: pop

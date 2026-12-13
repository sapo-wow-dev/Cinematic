-- The Cinematic layout's name in Edit Mode (it was Retail Inspired until
-- 2026-12-13), every kind of player:
--   python -I Tools/offline/run.py Tools/offline/layoutnamekit.lua < /dev/null
-- A stand-in Edit Mode kept over logins. What must hold: an existing player's
-- layout gets the new name in place, its frames and theirs untouched, and
-- their saved profile still finds it; a layout the player named Cinematic
-- themselves is never renamed, written over or deleted.
local OLD, NEW = "Retail Inspired", "Cinematic"
local PRD = 30
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail ~= nil) and (" (" .. tostring(detail) .. ")") or ""))
end

local edit -- Edit Mode's saved layouts (the server's: they outlive a login)
local saves = 0
local modern = { layoutName = "Modern", systems = {} }
-- (Every system our designs move, at the game's spots.)
for system = 0, 40 do
	modern.systems[#modern.systems + 1] = { system = system, isInDefaultPosition = true, settings = {}, anchorInfo = {} }
	for index = 1, 13 do
		modern.systems[#modern.systems + 1] = { system = system, systemIndex = index, isInDefaultPosition = true,
			settings = {}, anchorInfo = {} }
	end
end

-- One login: db and char the saved variables. Returns ns.
local function Login(client, db, char)
	local timers = {}
	-- luacheck: push ignore 111 112 113 121 122 212
	local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
		CinematicDB, CinematicCharDB = db, char
		Enum.EditModeSystem = { UnitFrame = 3, CastBar = 1, PersonalResourceDisplay = PRD }
		Enum.EditModeUnitFrameSystemIndices = { Player = 1, Target = 2, Party = 4, Raid = 5 }
		Enum.EditModeLayoutType = { Account = 1 }
		Enum.EditModeUnitFrameSetting = { UseRaidStylePartyFrames = 4 }
		C_EditMode = {
			GetLayouts = function() return Deep(edit) end,
			SaveLayouts = function(info) edit = Deep(info) saves = saves + 1 end,
			SetActiveLayout = function(i) edit.activeLayout = i end,
		}
		EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function()
			return { Deep(modern), { layoutName = "Classic", systems = {} } }
		end }
		Constants.EditModeConsts = { EditModeMaxLayoutsPerType = 5 }
		GetActionBarToggles = function() return false, false, false, false end
		SetActionBarToggles = function() end
		C_Timer.After = function(s, fn) if s == 1 then timers[#timers + 1] = fn end end
	end)
	-- luacheck: pop
	ns.db.profileChosen, ns.db.offUntilPicked = true, nil
	wow.Fire("PLAYER_ENTERING_WORLD", true, false)
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
	return ns
end
local function Names()
	local out = {}
	for _, l in ipairs(edit.layouts) do out[#out + 1] = l.layoutName end
	return table.concat(out, ", ")
end
local function On()
	return edit.activeLayout <= 2 and ({ "Modern", "Classic" })[edit.activeLayout]
		or edit.layouts[edit.activeLayout - 2].layoutName
end
local function Mine(name, x)
	return { layoutName = name, layoutType = 1, systems = { { system = 0, systemIndex = 1, isInDefaultPosition = false,
		settings = { { setting = 1, value = 7 } },
		anchorInfo = { point = "LEFT", relativeTo = "UIParent", relativePoint = "LEFT", offsetX = x or 10, offsetY = 0 } } } }
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
local function DB(layout) return { profileChosen = true, editModeLayout = layout } end

-- New: picked with none made.
edit = { activeLayout = 3, layouts = { Mine("Mine") } }
local ns = Login("forever", DB(OLD), {})
Check("new player: made as Cinematic, your own kept", Names() == "Mine, Cinematic", Names())
Check("new player: Edit Mode on it", On() == NEW, On())
Check("new player: the code's name for it unchanged", ns.ActiveLayoutName() == OLD, ns.ActiveLayoutName())
Check("new player: your own to go back to", ns.chardb.layoutOwn == "Mine", ns.chardb.layoutOwn)
local made = Deep(edit.layouts[2])
Check("Regenerate: the same one, no second", ns.RegenerateLayout(OLD) and Names() == "Mine, Cinematic", Names())
for name in pairs(ns.EDIT_MODE_LAYOUTS) do
	if name ~= OLD and name ~= "Follow HUD" then
		ns.MakeLayout(name)
	end
end
local others = Deep(edit.layouts)

-- Existing: the old name, frames moved by the player.
local old = Deep(made)
old.layoutName = OLD
old.systems[1].settings = { { setting = 5, value = 9 } }
edit = { activeLayout = 4, layouts = { Mine("Mine"), Deep(old), Mine("Other", 50) } }
local db, char = DB(OLD), { layoutOwn = "Mine" }
db.profiles = { ["My setup"] = { editModeLayout = OLD } }
ns = Login("forever", db, char)
Check("existing: renamed in place", Names() == "Mine, Cinematic, Other", Names())
Check("existing: still on it", edit.activeLayout == 4, edit.activeLayout)
Check("existing: its frames as they were", Same(edit.layouts[2].systems, old.systems))
Check("existing: your own layouts untouched", Same(edit.layouts[1], Mine("Mine")) and Same(edit.layouts[3], Mine("Other", 50)))
Check("existing: the profiles' layout setting unchanged",
	ns.db.editModeLayout == OLD and ns.db.profiles["My setup"].editModeLayout == OLD)
saves = 0
ns = Login("forever", ns.db, ns.chardb)
Check("next login: nothing saved again", saves == 0 and Names() == "Mine, Cinematic, Other" and On() == NEW, saves)
Check("gamepad dropdown: your layouts only", table.concat(ns.PadLayoutChoices(), ", ") == "Mine, Other",
	table.concat(ns.PadLayoutChoices(), ", "))
-- (The game's Edit Mode saving its older copy puts the old name back.)
edit.layouts[2].layoutName = OLD
Check("old name back from Edit Mode's own save: still found", ns.ActiveLayoutName() == OLD and not ns.LayoutWouldChange())
ns = Login("forever", ns.db, ns.chardb)
Check("... and renamed at the next login", Names() == "Mine, Cinematic, Other", Names())
ns.db.editModeLayout = ""
ns.ApplyProfileLayout()
Check("profile left: back on your own", On() == "Mine", On())
ns.db.editModeLayout = OLD
ns.ApplyProfileLayout()
Check("profile picked again: on it, no second made", On() == NEW and #edit.layouts == 3, Names())
ns.ResetLayouts()
Check("Reset Everything: ours deleted, yours kept", Names() == "Mine, Other", Names())
Check("Reset Everything: back on your own", On() == "Mine", On())

-- The oldest name.
edit = { activeLayout = 3, layouts = { Deep(old) } }
edit.layouts[1].layoutName = "CINE_FOREVER_RETAIL_LAYOUT"
Login("forever", DB("CINE_FOREVER_RETAIL_LAYOUT"), {})
Check("the oldest name: renamed, no second", Names() == NEW and On() == NEW, Names())

-- (The other one's oldest name, out of a share code: what its new name gives, ours made.)
for _, name in ipairs({ "Personal Resource Centered", "CINE_PURE_CINEMA_LAYOUT" }) do
	edit = { activeLayout = 3, layouts = { Mine("Mine") } }
	ns = Login("forever", DB(""), {})
	ns.db.editModeLayout = name
	ns.ApplyProfileLayout()
	Check(name .. " picked, not in Edit Mode: on Cinematic", Names() == "Mine, Cinematic" and On() == NEW, Names() .. "; on " .. On())
end

-- The player's own Cinematic, beside ours.
edit = { activeLayout = 4, layouts = { Mine(NEW), Deep(old) } }
ns = Login("forever", DB(OLD), {})
Check("your own Cinematic: both names left", Names() == "Cinematic, Retail Inspired", Names())
Check("your own Cinematic: on ours", On() == OLD, On())
ns.RegenerateLayout(OLD)
Check("your own Cinematic: Regenerate leaves it", Same(edit.layouts[1], Mine(NEW)) and #edit.layouts == 2, Names())
Check("your own Cinematic: the gamepad dropdown has it", ns.PadLayoutChoices()[1] == NEW)
ns.ResetLayouts()
Check("your own Cinematic: kept by Reset Everything", Names() == NEW and Same(edit.layouts[1], Mine(NEW)), Names())

-- The player's own Cinematic, none of ours made, then ours picked.
edit = { activeLayout = 3, layouts = { Mine(NEW) } }
ns = Login("forever", DB(""), {})
Check("only your own Cinematic: not touched", Names() == NEW and On() == NEW)
ns.db.editModeLayout = OLD
ns.ApplyProfileLayout()
Check("... ours picked: made beside it", Names() == "Cinematic, Retail Inspired" and Same(edit.layouts[1], Mine(NEW)), Names())
Check("... yours to go back to", ns.chardb.layoutOwn == NEW, ns.chardb.layoutOwn)
ns.db.editModeLayout = ""
ns.ApplyProfileLayout()
Check("... and back on yours", edit.activeLayout == 3, On())
-- (A profile that names the player's own.)
ns = Login("forever", DB(NEW), {})
Check("a profile on your own Cinematic: on it", edit.activeLayout == 3 and ns.ActiveLayoutName() == NEW, On())

-- Ours deleted by the player, then one of theirs given its name.
edit = { activeLayout = 3, layouts = { Deep(made) } }
ns = Login("forever", DB(""), {})
edit = { activeLayout = 1, layouts = {} }
ns = Login("forever", ns.db, ns.chardb)
edit = { activeLayout = 3, layouts = { Mine(NEW) } }
ns = Login("forever", ns.db, ns.chardb)
ns.ResetLayouts()
Check("ours deleted, then your own named Cinematic: kept by Reset Everything", Names() == NEW, Names())

-- Settings gone (a reinstall, a second PC): known by what's in it.
edit = { activeLayout = 3, layouts = { Deep(made) } }
edit.layouts[1].systems[1].settings = { { setting = 5, value = 9 } }
ns = Login("forever", DB(OLD), {})
Check("no settings: ours found, no second made", Names() == NEW and ns.ActiveLayoutName() == OLD, Names())
-- Made before 2026-12-13, with the cast bar, swing timers, Cooldown Manager rows and PRD in a centre stack:
-- still known as ours with the settings gone, and nothing in it moved.
local stacked = Deep(made)
for _, s in ipairs(stacked.systems) do
	local i = s.systemIndex
	if (s.system == 1 and not i) or (s.system == PRD and not i) or ((s.system == 20 or s.system == 29) and i and i <= 3) then
		s.isInDefaultPosition = false
		s.anchorInfo = { point = "BOTTOM", relativeTo = "MultiBarBottomLeft", relativePoint = "TOP", offsetX = 141, offsetY = 40 }
	end
end
edit = { activeLayout = 3, layouts = { Deep(stacked) } }
ns = Login("forever", DB(OLD), {})
Check("made with the centre stack, no settings: still ours, no second made", Names() == NEW and ns.ActiveLayoutName() == OLD, Names())
Check("... its frames as they were", Same(edit.layouts[1].systems, stacked.systems))
-- Made new: the cast bar, swing timers, Cooldown Manager rows and PRD where your own layout has them.
local yours = { layoutName = "Mine", layoutType = 1, systems = Deep(modern.systems) }
for n, s in ipairs(yours.systems) do
	s.isInDefaultPosition = false
	s.anchorInfo = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", offsetX = n, offsetY = -n }
end
edit = { activeLayout = 3, layouts = { Deep(yours) } }
Login("forever", DB(OLD), {})
local left, off, placed = 0, {}, 0
for n, s in ipairs(edit.layouts[2] and edit.layouts[2].systems or {}) do
	if s.system == 1 or s.system == 20 or s.system == 29 or s.system == PRD then
		left = left + 1
		if not Same(s, yours.systems[n]) then off[#off + 1] = s.system .. "/" .. tostring(s.systemIndex) end
	elseif not Same(s, yours.systems[n]) then
		placed = placed + 1
	end
end
Check("made on your own: cast bar, swing timers, Cooldown Manager and PRD as yours", left == 56 and #off == 0,
	left .. " " .. table.concat(off, ", "))
Check("made on your own: our 18 placed", placed == 18, placed)
-- (Our other layouts' frames under that name aren't it.)
for _, other in ipairs(others) do
	if other.layoutName ~= NEW and other.layoutName ~= "Mine" then
		edit = { activeLayout = 3, layouts = { Deep(other) } }
		edit.layouts[1].layoutName = NEW
		ns = Login("forever", DB(""), {})
		Check("no settings: a copy of " .. other.layoutName .. " named so isn't it", ns.ActiveLayoutName() == NEW)
	end
end

-- Retail has no such layout of ours.
edit = { activeLayout = 3, layouts = { Mine(NEW) } }
ns = Login("retail", DB(""), {})
ns.ResetLayouts()
Check("retail: your own Cinematic kept by Reset Everything", Names() == NEW, Names())

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

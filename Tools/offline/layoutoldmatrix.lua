-- Only one Edit Mode layout is ever made, Cinematic, and only on Forever (the
-- audit kit's matrix, Tools/offline/matrix.lua; the user, 2026-12-13):
--   python -I Tools/offline/run.py Tools/offline/layoutoldmatrix.lua [forever|retail] < /dev/null
-- A stand-in Edit Mode kept over logins, with a layout of the player's own
-- (Mine). Each cell: a saved profile on one of the four we made (or on the
-- player's own), there in Edit Mode or deleted. Logged in: the one Edit Mode
-- is on, the layouts there. Then made again on purpose (Regenerate), and every
-- built-in profile picked in turn: what's there after.
-- The rule (Profiles/Layouts.lua's Makeable, Available): an old one that's
-- there stays and is used; one that isn't is never made again: Cinematic on
-- Forever, the player's own on retail. The profile's setting is never rewritten
-- by a login. Then Reset Everything: all of ours go, the player's stays.
local client = arg and arg[1] or "forever"
local PRD = 30
local function Deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = Deep(x) end return o end

local edit -- Edit Mode's saved layouts (the server's: they outlive a login)
local modern = { layoutName = "Modern", systems = {} }
for system = 0, 40 do
	modern.systems[#modern.systems + 1] = { system = system, isInDefaultPosition = true, settings = {}, anchorInfo = {} }
	for index = 1, 13 do
		modern.systems[#modern.systems + 1] = { system = system, systemIndex = index, isInDefaultPosition = true,
			settings = {}, anchorInfo = {} }
	end
end
local function Login(db, char)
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
			SaveLayouts = function(info) edit = Deep(info) end,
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
	for _, fn in ipairs(timers) do pcall(fn) end
	return ns
end
local function Layout(name, x)
	return { layoutName = name, layoutType = 1, systems = { { system = 0, systemIndex = 1, isInDefaultPosition = false,
		settings = { { setting = 1, value = 7 } },
		anchorInfo = { point = "LEFT", relativeTo = "UIParent", relativePoint = "LEFT", offsetX = x, offsetY = 0 } } } }
end
local function Names()
	local out = {}
	for _, l in ipairs(edit.layouts) do out[#out + 1] = l.layoutName end
	return table.concat(out, "+")
end
local function On()
	return edit.activeLayout <= 2 and ({ "Modern", "Classic" })[edit.activeLayout]
		or edit.layouts[edit.activeLayout - 2].layoutName
end

local retail = client == "retail"
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "layout-old",
	fixed = { client = client },
	dims = {
		{ "layout", { "Retail Inspired", "Shoulder Cam", "Personal Resource Centered", "Follow HUD", "own" } },
		{ "there", { "yes", "no" } },
	},
	cell = function(c)
		local name = c.layout ~= "own" and c.layout or ""
		edit = { activeLayout = 3, layouts = { Layout("Mine", 10) } }
		if name ~= "" and c.there == "yes" then
			edit.layouts[2], edit.activeLayout = Layout(name, 20), 4
		end
		local ns = Login({ profileChosen = true, combatOnEnter = true, editModeLayout = name }, { layoutOwn = "Mine" })
		local out = { ("on %s of %s"):format(On(), Names()) }
		if ns.db.editModeLayout ~= name then out[1] = out[1] .. ", the profile's now " .. tostring(ns.db.editModeLayout) end
		if c.there == "yes" and name ~= "" and edit.layouts[2].systems[1].anchorInfo.offsetX ~= 20 then
			out[1] = out[1] .. ", its frames moved"
		end
		if name ~= "" and name ~= "Retail Inspired" then
			local before = Names()
			ns.RegenerateLayout(name)
			ns.MakeLayout(name)
			out[#out + 1] = Names() == before and "never made again" or "made again: " .. Names()
		end
		for _, profile in ipairs(ns.BUILTIN_PROFILES or {}) do
			ns.SetProfile(profile.name)
			if ns.layoutFadeUntil and ns.FinishLayoutFade then ns.FinishLayoutFade() end
		end
		out[#out + 1] = "every profile picked: " .. Names()
		ns.ResetLayouts()
		out[#out + 1] = "reset: " .. Names()
		return table.concat(out, "; ")
	end,
	pins = retail and {
		{ "layout=own", "on Mine of Mine; every profile picked: Mine; reset: Mine" },
		{ "there=no", "on Mine of Mine; never made again; every profile picked: Mine; reset: Mine" },
		{ "layout=own there=no", "on Mine of Mine; every profile picked: Mine; reset: Mine" },
		{ "layout=Retail Inspired there=no", "on Mine of Mine; every profile picked: Mine; reset: Mine" },
		{ "layout=Retail Inspired there=yes", "on Retail Inspired of Mine+Retail Inspired; every profile picked: Mine+Retail Inspired; reset: Mine" },
		{ "layout=Shoulder Cam there=yes", "on Shoulder Cam of Mine+Shoulder Cam; never made again; every profile picked: Mine+Shoulder Cam; reset: Mine" },
		{ "layout=Personal Resource Centered there=yes", "on Personal Resource Centered of Mine+Personal Resource Centered; never made again; every profile picked: Mine+Personal Resource Centered; reset: Mine" },
		{ "layout=Follow HUD there=yes", "on Follow HUD of Mine+Follow HUD; never made again; every profile picked: Mine+Follow HUD; reset: Mine" },
	} or {
		{ "there=no", "on Cinematic of Mine+Cinematic; never made again; every profile picked: Mine+Cinematic; reset: Mine" },
		{ "layout=own", "on Mine of Mine; every profile picked: Mine+Cinematic; reset: Mine" },
		{ "layout=Retail Inspired", "on Cinematic of Mine+Cinematic; every profile picked: Mine+Cinematic; reset: Mine" },
		{ "layout=Shoulder Cam there=yes", "on Shoulder Cam of Mine+Shoulder Cam; never made again; every profile picked: Mine+Shoulder Cam+Cinematic; reset: Mine" },
		{ "layout=Personal Resource Centered there=yes", "on Personal Resource Centered of Mine+Personal Resource Centered; never made again; every profile picked: Mine+Personal Resource Centered+Cinematic; reset: Mine" },
		{ "layout=Follow HUD there=yes", "on Follow HUD of Mine+Follow HUD; never made again; every profile picked: Mine+Follow HUD+Cinematic; reset: Mine" },
	},
})

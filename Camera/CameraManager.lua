-- Cinematic: what Auto Cams' page (AutoCamsPage.lua) needs of the cameras that play by themselves: their icons, which
-- camera a scene plays, a camera's switch, and the popups for a camera of yours. (The Camera page's own rows were here
-- till 2026-12-26: it's four lines now, ns.AreaList.)
local _, ns = ...
ns.Module("cameras", function() -- (the rest of this file: only with Cameras loaded, Modules.lua)
local L = ns.L

-- Each built-in camera's icon (by script id); yours have one you pick, or
-- the spyglass.
local ICONS = {
	afk = "Interface\\Icons\\Spell_Nature_Sleep",
	cozy = "Interface\\Icons\\Spell_Fire_Fire", vista = "Interface\\Icons\\Ability_EyeOfTheOwl",
	fish = "Interface\\Icons\\Trade_Fishing", tele = "Interface\\Icons\\INV_Misc_Rune_01",
	flight = "Interface\\Icons\\Ability_Mount_Wyvern_01", flyby = "Interface\\Icons\\Ability_Hunter_EagleEye",
	walk = "Interface\\Icons\\INV_Boots_01", run = "Interface\\Icons\\Ability_Rogue_Sprint",
	death = "Interface\\Icons\\Ability_Rogue_FeignDeath", quest = "Interface\\Icons\\INV_Misc_Note_01",
	indoor = "Interface\\Icons\\INV_Misc_Key_03",
	chat = 132305, -- (a file ID: the blue face in flames, picked in game)
}
local MINE_ICON = "Interface\\Icons\\INV_Misc_Spyglass_02"
local function IconOf(script) return script.icon or ICONS[script.id] or MINE_ICON end
ns.CameraIcon = IconOf -- (the minimap button's Cameras in use, Auto Cams)

-- A row's camera value and the script that is it (CameraRows.lua's values:
-- a built-in camera's, true for the Die row's, "script:<id>" for a script).
local VALUE_SCRIPT = { cozy = "cozy", vista = "vista", fish = "fish", afk = "afk", tele = "tele", flight = "flight",
	quest = "quest", walk = "walk", run = "run", [true] = "death", death = "death", chat = "chat",
	indoor = "indoor" }
-- The camera (a script's id) a scene's camera value is, or nil.
function ns.CameraOfValue(value)
	if ns.ShotBase then value = ns.ShotBase(value) end
	return ns.IsScriptCamera(value) and value:sub(8) or VALUE_SCRIPT[value]
end

-- Every Scenes row that plays each script: uses[id] = { { row } ... }. (Not the Die row with its own camera: Death
-- Vision's. Hearthstone's isn't in the order unless it's a scene of your own: Teleport Vision's.)
local function Uses()
	local uses = {}
	local function Add(id, row)
		uses[id] = uses[id] or {}
		table.insert(uses[id], { row = row })
	end
	for _, row in ipairs(ns.CameraRowOrder()) do
		local trigger = ns.CameraRowTrigger(row)
		local value = ns.CameraRowValue(row, "camera")
		if trigger and value ~= trigger.off then
			local id = ns.CameraOfValue(value)
			if id and not ns.VisionOwnsScene(row) then Add(id, row) end
		end
	end
	return uses
end

-- Whether a camera plays at all, not how (2026-12-06, the user: the scenes
-- and triggers on the page confused players): on with a scene of it on, off
-- with all its scenes off.
local function AnyOn(uses)
	for _, use in ipairs(uses) do
		if ns.CameraRowOn(use.row) then return true end
	end
	return false
end
-- A camera's switch on its tile (2026-12-12, the user: "a control on this page
-- to turn cams off easily"). Off: every scene that plays it ticked off, each
-- keeping its camera, the ones that were on kept (db.groupKept["camera:<id>"],
-- as ns.FlipPageSwitch's). On: just those back, or all of them with none kept
-- that still plays it. (Each through ns.EditScene: a group's members follow.)
local function KeptKey(id) return "camera:" .. id end
local function FlipCamera(id)
	local uses = Uses()[id]
	if not uses then return end
	local db = ns.GetDB()
	db.groupKept = db.groupKept or {}
	local key = KeptKey(id)
	local turnOn, kept = not AnyOn(uses), db.groupKept[key]
	local keep, any = {}, false
	if turnOn and kept then
		for _, use in ipairs(uses) do any = any or kept[use.row] == true end
	end
	for _, use in ipairs(uses) do
		local row = use.row
		local on = ns.CameraRowOn(row)
		if on then keep[row] = true end
		local want = turnOn and (not any or kept[row] == true)
		if on ~= want then ns.EditScene(row, function() ns.SetCameraRowOn(row, want) end) end
	end
	db.groupKept[key] = not turnOn and keep or nil
end
ns.FlipAutoCamera = FlipCamera -- (Auto Cams' page: AutoCamsPage.lua)
local active -- (the camera page last used, for the popups made once: ns.CameraPopups)
function ns.UseCameraPage(page) active = page end

-- The popups for a camera of yours, made once: they act on the page last used (ns.UseCameraPage).
function ns.CameraPopups()
	if not ns.NamePopup or StaticPopupDialogs.CINEMATIC_CAMERA_RENAME then return end
	StaticPopupDialogs.CINEMATIC_CAMERA_RENAME = ns.NamePopup(L["Rename the camera:"], function(text, id)
		local mine = ns.MyCameraScript(id)
		text = text and text:gsub("|", ""):match("^%s*(.-)%s*$")
		if not mine or not text or text == "" then return end
		mine.name = text
		if active then active.Changed() end
	end, { initial = function(id) local mine = ns.MyCameraScript(id) return mine and mine.name or "" end,
		maxLetters = 40 })
	StaticPopupDialogs.CINEMATIC_CAMERA_DESC = ns.NamePopup(L["Describe the camera:"], function(text, id)
		local mine = ns.MyCameraScript(id)
		if not mine then return end
		text = text and text:gsub("|", ""):match("^%s*(.-)%s*$")
		mine.desc = text ~= "" and text or nil
		if active then active.Changed() end
	end, { initial = function(id) local mine = ns.MyCameraScript(id) return mine and mine.desc or "" end,
		maxLetters = 200, width = 360 })
	StaticPopupDialogs.CINEMATIC_CAMERA_DELETE = {
		text = L["Delete the camera %s? Scenes set to it go back to no camera."],
		button1 = YES, button2 = NO,
		OnAccept = function(_, id)
			local state = ns.CameraScriptState and ns.CameraScriptState()
			if state and state.script.id == id then ns.StopCameraScript() end
			ns.DeleteCameraScript(id)
			local kept = ns.GetDB().groupKept
			if kept then kept[KeptKey(id)] = nil end
			if active then active.Deleted(id) end
		end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
end

end) -- (ns.Module "cameras")

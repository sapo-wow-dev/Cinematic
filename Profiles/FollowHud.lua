-- The Follow HUD: the frames that slide along with you while the camera is
-- over your shoulder, and which of your health and power comes up in fights
-- with them. Its own tab on the Shoulder Cam page (Camera/ShoulderCam.lua),
-- off to start with (2026-12-13, the user: an opt-in, on any layout).
--
-- On: shoulderCamFrames, and one of two picks written over the live settings:
--   "player" the player frame comes up in fights (it can't slide: the game
--            locks it there);
--   "prd"    the personal resource display does in its place, turned on in
--            the game if it's off (db.prdOn, ns.ApplyProfileSwitches).
-- What each changes is in its modules (ProfileModules.lua, PICKS below). What
-- was there is kept first (the profile's followHud: { picks = { root = },
-- undo = { { key, row, old, new }... } }), and put back as it's turned off:
-- each setting still as the Follow HUD left it, that is (one changed since
-- stays). On with no record (a player from before 2026-12-13): nothing was
-- changed, so there's nothing to put back.
--
-- A profile's choice, a module or the welcome window writes beneath it:
-- ns.PadValuesBegin takes the pick off (ns.FollowHudLift) and ns.PadValuesEnd
-- puts it on again over what was written (ns.FollowHudPut), all in one go.
-- Cost: only on a click there or a profile's change; nothing runs meanwhile.

local _, ns = ...

-- Each pick's modules, put on in this order.
local PICKS = {
	player = { "follow-player" },
	prd = { "follow-prd-on", "follow-fights", "follow-enemy", "follow-no-portrait", "follow-keep-up" },
}
ns.FOLLOW_HUD_PICKS = PICKS -- (Tools/offline/check.lua: the modules in use)

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end

local function Same(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	return ns.SerialValue(a) == ns.SerialValue(b)
end

-- A setting, or a list's row, as it is now.
local function Read(key, row)
	local value = ns.db[key]
	if row == nil then return value end
	if type(value) ~= "table" then return nil end
	return value[row] -- (not "and value[row] or nil": a row that's false must stay false)
end

local function Write(key, row, value)
	if row == nil then
		ns.db[key] = Copy(value)
	else
		if type(ns.db[key]) ~= "table" then ns.db[key] = {} end
		ns.db[key][row] = Copy(value)
	end
end

-- The profile's record (nil: none), and its undo list.
local function Record()
	local saved = ns.db and ns.db.followHud
	-- (An empty list: none, a profile's lists are all there.)
	if type(saved) ~= "table" then return nil end
	if saved.picks == nil and saved.undo == nil then return nil end
	return saved
end
local function UndoOf(record)
	return record and type(record.undo) == "table" and record.undo or {}
end

-- The dev copy's old Follow HUD changed these too: not part of a pick, so
-- only turning it off puts them back.
local function Older(key) return key == "editModeLayout" or key:find("^shoulderCam") ~= nil end

-- Puts back what an undo list kept, latest first, where the setting's still
-- as the Follow HUD left it. Returns how many went back, how many were left
-- as changed since, and the ones passed over (picksOnly: the older ones).
local function Restore(undo, picksOnly)
	local back, kept, passed = 0, 0, {}
	for i = #undo, 1, -1 do
		local entry = undo[i]
		-- (Not a profile setting's entry: an imported profile's can be anything.
		-- Skipped, never written. Audit 2026-11-22.)
		if not ns.FollowHudEntryOk(entry) then
			kept = kept + 1
		elseif picksOnly and Older(entry.key) then
			table.insert(passed, 1, entry)
		elseif Same(Read(entry.key, entry.row), entry.new) then
			Write(entry.key, entry.row, entry.old)
			back = back + 1
		else
			kept = kept + 1
		end
	end
	return back, kept, passed
end

-- Which comes up in fights with it: "player" or "prd". The pick, if one's
-- been made; on from before there was one, what the settings do now; off, the
-- one it starts with: the personal resource display for a player who has the
-- game's on themselves.
function ns.FollowHudRoot()
	local record = Record()
	if record then
		local root = type(record.picks) == "table" and record.picks.root
		return root == "player" and "player" or "prd"
	end
	if ns.db.shoulderCamFrames then
		return GetCVar("nameplateShowSelf") == "1" and ns.IsCombatShowOn("prd") and not ns.IsCombatShowOn("player")
			and "prd" or "player"
	end
	return ns.OwnPrdOn() and "prd" or "player"
end

-- The pick taken off the live settings for a moment: its root and what an
-- older record kept besides, for ns.FollowHudPut (nil: no pick on).
function ns.FollowHudLift()
	local record = Record()
	if not record then return nil end
	local lifted = { root = ns.FollowHudRoot() }
	local _
	_, _, lifted.passed = Restore(UndoOf(record), true)
	ns.db.followHud = nil
	return lifted
end

-- A pick written over the live settings, what was there kept.
function ns.FollowHudPut(lifted)
	if not lifted then return end
	local undo, seen = lifted.passed or {}, {}
	local function Set(key, row, value)
		local where = key .. "\0" .. tostring(row)
		-- (Written twice: what was there first kept, the last one as what it set.)
		if seen[where] then
			undo[seen[where]].new = Copy(value)
		else
			undo[#undo + 1] = { key = key, row = row, old = Copy(Read(key, row)), new = Copy(value) }
			seen[where] = #undo
		end
		Write(key, row, value)
	end
	for _, key in ipairs(PICKS[lifted.root]) do
		ns.GetModule(key).apply(function(setting, value)
			if type(value) == "table" then
				for row, rowValue in pairs(value) do Set(setting, row, rowValue) end
			else
				Set(setting, nil, value)
			end
		end, ns.CLIENT)
	end
	ns.db.followHud = { picks = { root = lifted.root }, undo = undo }
end

-- What a setting (or a list's row) is beneath the pick, for matching a
-- profile's choices: value, as it is now, unless the pick wrote it.
function ns.FollowHudBelow(key, row, value)
	local record = Record()
	if not record then return value end
	for _, entry in ipairs(UndoOf(record)) do
		if entry.key == key and entry.row == row then
			if Same(value, entry.new) then return entry.old end
			return value
		end
	end
	return value
end

-- The display picked in a fight with the game's off: the game turns it on only
-- once the fight's over, so till then it's your player frame that's up (both
-- were hidden: run q0e47). The profile it was picked on, nil: none waits.
local waitingOn, waitFrame
local function AfterFight(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	local profile = waitingOn
	waitingOn = nil
	if profile and ns.db.shoulderCamFrames and ns.ActiveProfile() == profile then ns.SetFollowHud(true, "prd") end
end
-- The pick as its menu shows it: the one that waits, too.
function ns.FollowHudPicked()
	return waitingOn and ns.db.shoulderCamFrames and ns.ActiveProfile() == waitingOn and "prd" or ns.FollowHudRoot()
end

-- Turned on or off; root: "player" or "prd" (nil: the one it has, or starts with).
function ns.SetFollowHud(on, root)
	local db = ns.db
	if not db then return end
	waitingOn = nil
	if on then
		local lifted = ns.FollowHudLift() or { root = ns.FollowHudRoot() }
		lifted.root = root or lifted.root
		if lifted.root == "prd" and InCombatLockdown() and GetCVar("nameplateShowSelf") ~= "1" then
			lifted.root, waitingOn = "player", ns.ActiveProfile()
			if not waitFrame then
				waitFrame = CreateFrame("Frame")
				waitFrame:SetScript("OnEvent", AfterFight)
			end
			waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
		end
		ns.FollowHudPut(lifted)
		db.shoulderCamFrames = true
		-- (Asked for now: on again, though the player had switched it off under a pick before.)
		if lifted.root == "prd" then ns.ProfileSwitchMarks().prdLeftAlone = nil end
		ns.Log("state", ("follow hud: on with the %s, %d settings kept"):format(lifted.root, #db.followHud.undo))
	else
		local back, kept = Restore(UndoOf(Record()))
		db.followHud = nil
		db.shoulderCamFrames = false -- (last: an older record has it as something to put back)
		ns.Log("state", ("follow hud: off, %d settings back, %d left as changed since"):format(back, kept))
	end
	ns.SaveProfile()
	if waitingOn then waitingOn = ns.ActiveProfile() end -- (saving may have made one of your own)
	ns.SettingsChanged(true)
	if ns.ShoulderUpdateFollow then ns.ShoulderUpdateFollow() end
end

-- Frames follow you off with a pick still on (the page reset, a profile's
-- copy without it): what the pick changed goes back. True: something did.
function ns.FollowHudSettle()
	local record = Record()
	if not record or ns.db.shoulderCamFrames then return false end
	Restore(UndoOf(record))
	ns.db.followHud = nil
	ns.db.shoulderCamFrames = false
	ns.Log("state", "follow hud: off with its frames, its settings back")
	return true
end

-- /cine debug followhud [player|prd|off]: its state, with what's around it
-- (the layout, the PRD and the settings it changed), or one of those done.
local function Say(text) ns.Print("follow hud: " .. text) end
function ns.FollowHudDebug(what)
	if what == "off" then
		ns.SetFollowHud(false)
	elseif PICKS[what or ""] then
		ns.SetFollowHud(true, what)
	end
	local db = ns.db
	Say(("profile %s: %s, %s up in fights%s; Shoulder Cam %s; in combat %s"):format(tostring(ns.ActiveProfile()),
		db.shoulderCamFrames and "on" or "off", ns.FollowHudRoot(), Record() and "" or " (no pick made)",
		tostring(db.shoulderCam), tostring(InCombatLockdown())))
	local prd = _G.PersonalResourceDisplayFrame
	Say(("layout: on %s, profile's %s; PRD: prdOn %s, nameplateShowSelf %s, shown %s"):format(
		tostring(ns.ActiveLayoutName()), tostring(db.editModeLayout), tostring(db.prdOn),
		tostring(GetCVar("nameplateShowSelf")), tostring(prd and prd:IsShown())))
	for _, entry in ipairs(UndoOf(Record())) do
		local now = Read(entry.key, entry.row)
		Say(("  %s%s: was %s, set %s, now %s"):format(tostring(entry.key),
			entry.row ~= nil and ("." .. tostring(entry.row)) or "", ns.SerialValue(entry.old), ns.SerialValue(entry.new),
			Same(now, entry.new) and "the same" or ns.SerialValue(now)))
	end
end

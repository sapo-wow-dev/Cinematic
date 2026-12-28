-- Cinematic: the frames that fade. The built-in fade list, fading and
-- nesting, the minimap shrink, scanning for frames created later, the Issue
-- Reporter, hover, and the Advanced Frames page's lists.
local ADDON_NAME, ns = ...
local L = ns.L

-- Frames to fade, grouped so hovering one member reveals the whole group.
-- Names differ between Classic Era, progression Classic and Retail; missing
-- ones are skipped.
local FRAME_GROUPS = {
	bars = {
		"MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
		"MultiBar5", "MultiBar6", "MultiBar7", "StanceBarFrame", "StanceBar",
		"PetActionBarFrame", "PetActionBar", "PossessBarFrame", "PossessActionBar",
		"MicroButtonAndBagsBar", "MicroMenuContainer", "BagsBar",
		-- (The game's XP and rep bars' two slots, each fading with the row
		-- of the bar it shows, by a stand-in of ours over it: StatusBars.lua.
		-- Not their parent, StatusTrackingBarManager, since 2026-12-06:
		-- faded, it took both; nor the slots' own alpha, which the game reads.)
		"CinematicStatusSlot1", "CinematicStatusSlot2",
		"ExtraActionBarFrame", "ZoneAbilityFrame",
		-- The leave vehicle / stop flight button: in the main bar, unless an
		-- action bar addon moves it out (EllesmereUI does).
		"MainMenuBarVehicleLeaveButton",
	},
	sidebars = { "MultiBarLeft", "MultiBarRight" },
	player = { "PlayerFrame", "PetFrame", "TotemFrame" },
	-- The personal resource bars (health, power and class resources under
	-- your character). Retail's is a frame placed in Edit Mode, which the
	-- game only shows or hides, never its alpha; Forever's is your own
	-- nameplate, so a stand-in fades for it (see below).
	prd = { "PersonalResourceDisplayFrame", "CinematicPersonalResource" },
	prdpower = { "CinematicPersonalPower" },
	-- Our mana bar under them (PersonalMana.lua), by its own stand-in.
	prdmana = { "CinematicPersonalMana" },
	totems = {
		"MultiCastActionBarFrame", "MultiCastSummonSpellButton", "MultiCastRecallSpellButton",
		"MultiCastFlyoutFrame", "MultiCastSlotButton1", "MultiCastSlotButton2",
		"MultiCastSlotButton3", "MultiCastSlotButton4",
		"MultiCastActionPage1", "MultiCastActionPage2", "MultiCastActionPage3",
	},
	target = { "TargetFrame", "TargetFrameToT", "FocusFrame", "FocusFrameToT" },
	-- The party frames when they aren't raid-style (portraits down the left,
	-- their pets' with them): Classic's by name; retail's are found in
	-- PartyFrame (see ScanPartyFrames).
	party = {
		"PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4",
		"PartyMemberBackground",
	},
	-- In a group, the tab at the left edge and the panel it opens. (The raid
	-- frames themselves, raidplayers and raidpets, are found by ScanRaidFrames.)
	raidmanager = { "CompactRaidFrameManager" },
	-- In battlegrounds, the flag carriers' frames (the arena enemy frames, reused).
	flags = { "ArenaEnemyFramesContainer" },
	-- (With the queue eyes for the dungeon finder and battlegrounds, which can
	-- sit outside the minimap: named differently by client.)
	minimap = {
		"MinimapCluster", "Minimap",
		"LFGMinimapFrame", "MiniMapLFGFrame", "QueueStatusMinimapButton", "MiniMapBattlefieldFrame",
	},
	-- (And the box of defensives others cast on you, by the buffs: retail's
	-- and Forever's ExternalDefensivesFrame, 2026-12-16.)
	buffs = { "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame", "ExternalDefensivesFrame" },
	-- Retail's arrow by the buffs that folds them away (BuffFrame.CollapseAndExpandButton,
	-- no name: found in BuildManagedList).
	buffcollapse = {},
	quests = { "QuestWatchFrame", "WatchFrame", "ObjectiveTrackerFrame" },
	-- Classic's quest timer box: its own group, so it can stay up without the tracker.
	questtimer = { "QuestTimerFrame" },
	-- The boxes the game puts under the minimap for a scenario's or quest's
	-- step ("Stay a while", a capture bar...): made as they come, inside this.
	belowminimap = { "UIWidgetBelowMinimapContainerFrame" },
	-- Their kin at the top of the screen: a zone event's timer bar and
	-- text ("Incoming Aqir monstrosity in:"), a scenario's progress.
	topcenter = { "UIWidgetTopCenterContainerFrame" },
	misc = { "DurabilityFrame" },
	swing = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" },
	-- (Range Hint's mark: a Vision since 2026-12-02, Range Vision; its own Show
	-- in row on its page, Visions/RangeHint.lua, not a HUD row.)
	-- Your cast bars: retail's, Classic's, the pet's (vehicles, mind control)
	-- and Forever's in gamepad mode. (Target and focus cast bars sit inside
	-- their unit frames and fade with them.)
	castbar = {
		"PlayerCastingBarFrame", "OverlayPlayerCastingBarFrame", "CastingBarFrame", "PetCastingBarFrame",
		"GamepadPlayerCastingBarFrame",
	},
	meters = { "DamageMeter" },
	-- The encounter bar: the extra power bar some bosses, quests and vehicles
	-- bring up. Retail's PlayerPowerBarAlt sits inside EncounterBar, which
	-- Edit Mode places (one of them, so it isn't faded twice).
	-- With it (2026-12-16, frames no row had): the boxes the game puts in the
	-- middle of the screen for a quest or fight (a channel bar, a counter),
	-- that bar's buff timers and archaeology's dig bar.
	encounter = { _G.EncounterBar and "EncounterBar" or "PlayerPowerBarAlt", "UIWidgetCenterScreenContainerFrame",
		"PlayerBuffTimerManager", "ArcheologyDigsiteProgressBar" },
	-- Raid warnings and boss emotes in the middle of the screen (RaidWarningFrame).
	raidwarning = { "RaidWarningFrame" },
	-- Voice chat's notices of who's talking (above the chat): the game makes
	-- them inside this frame.
	voice = { "VoiceActivityManager" },
	-- The Cooldown Manager (retail and Forever). Made when its addon loads,
	-- so a later scan picks it up.
	cooldowns = {
		"EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer",
	},
	-- Retail's quest waypoint: the marker in the world, with its distance,
	-- that shows where a tracked quest or map pin is.
	waypoint = { "SuperTrackedFrame" },
	-- WoW Forever's gamepad mode: its action bars, the button hints top left
	-- and the aiming dot in the middle of the screen.
	gamepadbars = { "GamepadMainActionBarFrame" },
	gamepadlegend = { "GamepadPersistentInputLegend" },
	gamepadreticle = { "GamepadReticle" },
	-- Its LB prompt under the raid-style party or raid frames, and the D-pad
	-- one while picking a member (no names: found by FindGroupTargeting).
	grouptargeting = {},
	-- Action bar art from addons (Bartender4's art bar); the game's own is
	-- found by FindBarArt.
	barart = {},
	-- The bar behind the zone's name above the minimap: found by FindMinimapHeader.
	minimapheader = {},
	-- What's on it: the zone's name and the tracking button (no names: found
	-- by FindMinimapHeader), the calendar and the clock.
	minimapzone = {},
	minimaptracking = {},
	minimapcalendar = { "GameTimeFrame" },
	minimapclock = { "TimeManagerClockButton" },
	-- WoW Forever's day and night dial by the minimap (MinimapCluster.DielFrame:
	-- found by FindMinimapHeader).
	minimapdial = {},
	-- Addons' buttons on the minimap's edge (ours, LibDBIcon's: found by
	-- FindMinimapHeader) and the coordinates under it (found by their text).
	minimapaddons = {},
	-- The game's addon compartment button by the minimap (retail and Forever).
	minimapcompartment = { "AddonCompartmentFrame" },
	minimapcoords = {},
	-- The unread mail icon on the minimap (MiniMapMailFrame, retail's
	-- MinimapCluster.IndicatorFrame.MailFrame: found by FindMinimapHeader).
	minimapmail = {},
	chat = {
		"GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
		"QuickJoinToastButton", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton",
		"FriendsMicroButton",
		-- (Its text to speech button, up only with text to speech on, 2026-12-16.)
		"TextToSpeechButtonFrame",
	},
}

-- Forever's personal resource bars are your own nameplate, which comes and
-- goes as the game likes: this stand-in fades with the row instead, and the
-- plate takes its alpha (ns.SetPersonalPlateAlpha, Effects). (Clients with
-- no personal resource display have no setting for it.)
-- Their resource bars (mana, rage, energy and the like, with class resources
-- such as combo points) have a row of their own, faded through a stand-in
-- too: while either row fades, those bars stop taking the health bar's fade
-- (their parent's) and take this one (see personalPower.Apply). (One table:
-- this file is near Lua's 200 locals.)
local personalPower = { level = 1, health = 1, mana = 1, held = {}, pass = 0 }
if not ns.isRetail and GetCVar("nameplateShowSelf") ~= nil then
	personalPower.healthStandIn = CreateFrame("Frame", "CinematicPersonalResource", UIParent)
end
if personalPower.healthStandIn or _G.PersonalResourceDisplayFrame then
	personalPower.standIn = CreateFrame("Frame", "CinematicPersonalPower", UIParent)
end
-- (Retail's mana bar of ours, when mana isn't your power, PersonalMana.lua:
-- a row of its own too.)
if ns.isRetail and _G.PersonalResourceDisplayFrame then
	CreateFrame("Frame", "CinematicPersonalMana", UIParent)
end
-- Whether the game's personal resource display is on at all (its setting,
-- nameplateShowSelf; a client without the setting: on). Off, its rows, its
-- power bars and its mana bar are left out of the frames' pass entirely.
-- Kept from the setting's own event, not asked every pass.
personalPower.displayOn = true
do
	local function Read()
		local value = GetCVar and GetCVar("nameplateShowSelf")
		personalPower.displayOn = value == nil or (issecretvalue and issecretvalue(value)) or value ~= "0"
	end
	local watch = ns.TimedFrame("Frames.lua")
	watch:RegisterEvent("PLAYER_LOGIN")
	watch:RegisterEvent("CVAR_UPDATE")
	watch:SetScript("OnEvent", function(_, event, name)
		if event == "PLAYER_LOGIN" or (type(name) == "string" and name:lower() == "nameplateshowself") then
			Read()
		end
	end)
	pcall(Read)
end
function ns.PersonalDisplayOn()
	return personalPower.displayOn
end
personalPower.GROUPS = { prd = true, prdpower = true, prdmana = true }
-- (Other addons' frames on those rows by their Support files, ns.FadeWithRow:
-- name -> true. They stand in for the display, so they fade whether the
-- game's own display is on or not.)
personalPower.addonNames = {}
-- The frames' pass entries: all, or with the game's display off, all but
-- the display's own rows' frames, which have nothing to fade then. Another
-- addon's bars on those rows still fade: EllesmereUI's resource bars, which
-- the Personal health and resource bar rows stopped hiding once the game's
-- display was off (addon kit run q0d2b, 2026-11-25).
function personalPower.PassEntries(managed, displayOn, out)
	if displayOn then return managed end
	wipe(out)
	for _, entry in ipairs(managed) do
		if not personalPower.GROUPS[entry.group] or personalPower.addonNames[entry.name] then
			out[#out + 1] = entry
		end
	end
	return out
end
ns.PersonalPassEntries = personalPower.PassEntries -- (for the offline check, Tools/offline/prdaddonbars.lua)
-- Whether a frame is another addon's bar on those rows (Why.lua).
function ns.PersonalAddonBar(name)
	return name ~= nil and personalPower.addonNames[name] == true
end

-- The queue eye (dungeon finder, battlegrounds): Forever pins it to the
-- minimap, retail puts it beside the micro menu, so it goes with either.
table.insert(FRAME_GROUPS[ns.isRetail and "bars" or "minimap"], "QueueStatusButton")

local function AddName(list, name)
	for _, existing in ipairs(list) do
		if existing == name then
			return
		end
	end
	list[#list + 1] = name
end

-- Top-level frames whose names contain any of these are faded too. This picks
-- up client features (and addons) whose exact frame names vary, like the
-- built-in damage meter and swing timer.
local AUTO_PATTERNS = { DamageMeter = "meters", SwingTimer = "swing" }
ns.SCAN_INTERVAL = 5

-- Other addons' frames: ns.ADDON_FRAMES (AddonSupport.lua), filled by Support/.

local function AddOnLoaded(name)
	local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	return isLoaded and isLoaded(name) and true or false
end

-- Installed, loaded or not (missing ones error or say "MISSING"). Kept per
-- name: the game reads its addon list once a session, and the call cost 1.2 ms
-- (12 worst) on Forever, ~40% of making the settings pages (profile 2026-11-18).
do
	local installed = {}
	function ns.AddOnInstalled(name)
		if name == nil then return false end
		local known = installed[name]
		if known ~= nil then return known end
		local getInfo = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
		if not getInfo then
			return false
		end
		local ok, _, _, _, _, reason = pcall(getInfo, name)
		known = (ok and reason ~= "MISSING") and true or false
		installed[name] = known
		return known
	end
end
ns.AddOnLoaded = AddOnLoaded

function ns.IsAddonFramesOn(key)
	local on = ns.db.addonFrames[key]
	-- (Never switched: a row following another (follows) has that row's
	-- Always; else faded, unless its row starts with Always on.)
	local leader = on == nil and ns.ROW_FALLBACK and ns.ROW_FALLBACK["addon:" .. key]
	if leader then return not ns.IsCineShowOn(leader) end
	if on == nil then return not ns.ADDON_SHOWN_BY_DEFAULT[key] end
	return on ~= false
end

-- Groups whose frames set their own alpha (see AddFrame).
-- (The party frames dim members out of range.)
local OWN_ALPHA = {
	chat = true, waypoint = true, cooldowns = true, raidplayers = true, raidpets = true, party = true,
}
-- Parts of the raid frames with rows of their own (role icons, names, group
-- titles, buffs, debuffs and the threat highlight). They sit inside the frames
-- they're part of but fade apart from them (not nested), and they don't take
-- the mouse: hovering the raid frames brings them up (their Mouseover group).
local PART_GROUPS = {
	raidroles = true, raidnames = true, raidpetnames = true, raidtitles = true, raidbuffs = true, raiddebuffs = true,
	raidthreat = true, raidtarget = true, raidready = true, partyroles = true, partynames = true, partystatus = true,
}
-- Parts that go only while a row's frames are up (part -> row): the "Party"
-- title sits in no faded frame (the party members fade one by one), so its
-- Always tick would leave it alone on screen.
local followsRow = {}

ns.managed = {}       -- { frame, name, group, alpha, baseAlpha }
-- Addons' frames in the game's own rows, by name or the frame itself, as their
-- Support files hand them over (ns.FadeWithRow, ns.AddFoundFrame): ns.HoverByRect.
ns.addonFrames = setmetatable({}, { __mode = "k" })
local seen = {}
seen.none = {} -- (an empty list, for a loop with nothing to go over: no new table each time)
-- A managed frame inside another managed frame already fades with its
-- parent; fading it too would multiply the two and make it lag (half way
-- through a fade-in it would show at 25%, not 50%). Nested frames still track
-- their own fade state (the minimap needs it to know when to shrink) but are
-- drawn at full alpha.
-- The minimap's map image breaks if the minimap sits at alpha 0 while full
-- size, so it's only ever at 0 while shrunk. When nested it follows its
-- parent's fade but runs its own fade MINIMAP_ALPHA_BOOST times faster: nearly
-- opaque straight away (no lag), yet never jumping from 0 to 1 at full size.
local MINIMAP_ALPHA_BOOST = 20

local function VisualAlpha(entry)
	if entry.shrunk then
		return 0
	end
	if not entry.nested then
		return entry.alpha
	end
	if entry.shrinkWhenFaded then
		return math.min(1, entry.alpha * MINIMAP_ALPHA_BOOST)
	end
	return 1
end

-- How far a frame's alpha can read back from what was set (it's stored with
-- less precision) before it counts as the frame setting its own.
local ALPHA_SLACK = 0.005

-- For frames that set their own alpha (see AddFrame): one now at something
-- other than what was last applied set it itself, so take that as its new
-- base alpha and fade relative to it. Checked before every change too, or
-- an alpha it set since would be written over unseen and its new base lost
-- (EllesmereUI's bars start at 0 and come up a moment after login).
-- An alpha set from a secret value reads back secret (EllesmereUI's
-- show-when-health-missing): it can't be compared, so ours just goes back.
-- /cine debug alpha: report frames setting their own alpha (at most twice a
-- second each), to track down one flashing up.
local alphaReportedAt = {}
local function ReportOwnAlpha(entry, alpha, how)
	if not ns.alphaWatch then
		return
	end
	local now = GetTime()
	if (alphaReportedAt[entry.frame] or 0) > now - 0.5 then
		return
	end
	alphaReportedAt[entry.frame] = now
	local shown = (issecretvalue and issecretvalue(alpha)) and "secret" or ("%.2f"):format(alpha)
	ns.Print(("%s [%s] set its alpha to %s (ours %.2f, %s)"):format(entry.name or entry.frame:GetDebugName(),
		entry.group, shown, entry.applied or -1, how))
end

-- Alpha sets an addon makes on a followed frame that are not the frame's own
-- alpha: ns.IgnoreOwnAlpha(frame, fn) (a support file's), frame -> fn(alpha),
-- true = ignore this one. For an addon that holds a frame at 0 under a window
-- of its own (Polestar Tracker Dock under EllesmereUI's quest tracker): that
-- 0 taken as the frame's own alpha made ours times 0 for good (the dock's
-- content stayed hidden once the row had hidden it, qc530, 2026-12-17). One
-- table read per own-alpha read; empty for everyone without such an addon.
-- (On ns: this file is at the 200 locals cap.)
ns.ownAlphaIgnored = {}
function ns.IgnoreOwnAlpha(frame, fn)
	ns.ownAlphaIgnored[frame] = fn or nil
end

-- (Second result: the alpha it set reads back secret; third: that alpha.)
local function TakeOwnAlpha(entry)
	local alpha = entry.frame:GetAlpha()
	if issecretvalue and issecretvalue(alpha) then
		-- (Not counted: a secret one reads secret each pass, not once per set.)
		ReportOwnAlpha(entry, alpha, "seen")
		return true, true, alpha
	elseif ns.ownAlphaIgnored[entry.frame] and ns.ownAlphaIgnored[entry.frame](alpha) then
		return false
	elseif math.abs(alpha - (entry.applied or -1)) > ALPHA_SLACK then
		ReportOwnAlpha(entry, alpha, "seen")
		entry.baseAlpha = alpha
		return true
	end
	return false
end

-- Parts of a raid frame that ignore its alpha (the outline round your
-- target's frame, which stays bright when out of range dims the rest): found
-- once per frame, a few levels down (a group's frame holds its members').
local LOOSE_PART_GROUPS = { raidplayers = true, raidpets = true }
local function LooseParts(frame, depth, found)
	found = found or {}
	for _, region in ipairs({ frame:GetRegions() }) do
		local ignoring = region.IsIgnoringParentAlpha and region:IsIgnoringParentAlpha()
		-- (A secret answer counts as no.)
		if not (issecretvalue and issecretvalue(ignoring)) and ignoring then
			found[#found + 1] = region
		end
	end
	if depth > 0 then
		for _, child in ipairs({ frame:GetChildren() }) do
			if ns.Reachable(child) then
				LooseParts(child, depth - 1, found)
			end
		end
	end
	return found
end

-- Those parts follow the fade too, back to their own alpha once it's over.
-- (Not ones with a row of their own, like the threat highlight: they fade as
-- that, and may have been found before they got it.)
-- Another addon's writes are caught too (the grey box over a hidden party
-- frame: BetterBlizzFrames' solid background, KeepRangeBackgroundSolid,
-- detached and set to 1 at each range update, two players 2026-12-11):
-- a part it sets while its tile is faded keeps that as its own alpha, with
-- the fade put back on top at once; one it detaches inside a faded tile after
-- the list was made (a member who joined while hidden) joins the list then,
-- by FadeDetached.lua's SetIgnoreParentAlpha hook (ns.LoosePartDetached).
-- Offline: Tools/offline/looseparttile.lua.
-- (In a do block: this file is at the 200 locals cap.)
local FadeLooseParts
do
	local fadedTiles = {} -- a faded raid tile -> its entry
	local partEntry = setmetatable({}, { __mode = "k" })
	local hooked = setmetatable({}, { __mode = "k" })
	local busy = false

	local function Fade(part, alpha)
		busy = true
		part:SetAlpha(alpha)
		busy = false
	end

	local function OnPartAlpha(part, alpha)
		if busy then return end
		local entry = partEntry[part]
		if not entry or not part.cinematicAlpha or fadedTiles[entry.frame] ~= entry then return end
		-- (SetAlphaFromBoolean, or a secret value: the last own alpha stands.)
		if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
			part.cinematicAlpha = alpha
		end
		Fade(part, entry.looseAlpha * part.cinematicAlpha)
	end
	local function OnPartBool(part)
		return OnPartAlpha(part, nil)
	end

	-- (Hooked once per part, the first time a fade takes it; idle while its
	-- tile is up: cinematicAlpha is nil then.)
	local function Hold(part, entry)
		partEntry[part] = entry
		if hooked[part] then return end
		hooked[part] = true
		hooksecurefunc(part, "SetAlpha", OnPartAlpha)
		if type(part.SetAlphaFromBoolean) == "function" then
			hooksecurefunc(part, "SetAlphaFromBoolean", OnPartBool)
		end
	end

	local function Own(part)
		local own = part:GetAlpha()
		return (issecretvalue and issecretvalue(own)) and 1 or own
	end

	function FadeLooseParts(entry, alpha)
		entry.looseParts = entry.looseParts or LooseParts(entry.frame, 2)
		entry.looseAlpha = alpha
		fadedTiles[entry.frame] = alpha < 1 and entry or nil
		for _, part in ipairs(entry.looseParts) do
			if seen[part] then
				part.cinematicAlpha = nil
			elseif alpha < 1 then
				if not part.cinematicAlpha then part.cinematicAlpha = Own(part) end
				Hold(part, entry)
				Fade(part, alpha * part.cinematicAlpha)
			elseif part.cinematicAlpha then
				local own = part.cinematicAlpha
				part.cinematicAlpha = nil
				Fade(part, own)
			end
		end
	end

	-- A part just set to ignore its parent's alpha: one inside a faded raid
	-- tile (its regions, its children's and theirs, as LooseParts looks) is
	-- taken into that tile's list and faded at once. True when it was.
	-- (Every widget's SetIgnoreParentAlpha calls this: with no tile faded, one
	-- next(); else up to three parents looked up.)
	function ns.LoosePartDetached(region)
		if not next(fadedTiles) or not ns.Reachable(region) then return false end
		local parent = region:GetParent()
		for _ = 1, 3 do
			if not parent then return false end
			local entry = fadedTiles[parent]
			if entry then
				if seen[region] then return false end
				if not region.cinematicAlpha then
					local list = entry.looseParts
					list[#list + 1] = region
					region.cinematicAlpha = Own(region)
				end
				Hold(region, entry)
				Fade(region, entry.looseAlpha * region.cinematicAlpha)
				return true
			end
			if not ns.Reachable(parent) then return false end
			parent = parent:GetParent()
		end
		return false
	end
end

-- A frame's alpha set by the game's own method when the frame's has been
-- swapped for one that does nothing (Kaliel's Tracker: its frame's SetAlpha
-- is a no-op, its own fades call the real one). Found once per frame, by the
-- alpha not taking; frames without a SetAlpha of their own go straight there.
-- (On ns, not a local: this file is at the 200 locals cap.)
-- A frame we hooked ourselves to hold it at 0 (the Minimap page's Hide rows,
-- an Addon Conflicts row) has a SetAlpha of its own too, and its alpha not
-- taking is the hold working: never written round. Those files list theirs
-- here, frame -> true while held, false once let go (the hook stays on). A
-- player's ticked "Day and night dial" came back most days, run q875b.
ns.alphaHolds = setmetatable({}, { __mode = "k" })
do
	local raw = setmetatable({}, { __mode = "k" }) -- frame -> the game's SetAlpha
	function ns.SetFrameAlpha(frame, alpha)
		local set = raw[frame]
		if set then
			set(frame, alpha)
			return
		end
		frame:SetAlpha(alpha)
		if set == nil and rawget(frame, "SetAlpha") ~= nil and ns.alphaHolds[frame] == nil then
			local now = frame:GetAlpha()
			local meta = getmetatable(frame)
			local methods = meta and meta.__index
			local real = type(methods) == "table" and methods.SetAlpha
			if not (issecretvalue and issecretvalue(now)) and math.abs(now - alpha) > ALPHA_SLACK
				and type(real) == "function" then
				raw[frame] = real
				real(frame, alpha)
			else
				raw[frame] = false
			end
		end
	end
end

-- A raid tile fully up again after our fade: the alpha last set on it by the
-- game or an addon goes back, once. It can be secret (out of range dimming),
-- so it's kept as it came (ownKind: "alpha", or "bool" with
-- SetAlphaFromBoolean's three). Left out, the last fade step stayed on it: a
-- party frame at 25% through a fight, B228, a player 2026-12-27.
-- (On ns: this file is at the 200 locals cap.)
function ns.RestoreTileAlpha(entry)
	local frame = entry.frame
	entry.settingAlpha = true
	if entry.ownKind == "bool" then
		frame:SetAlphaFromBoolean(entry.ownValue, entry.ownYes, entry.ownNo)
	else
		frame:SetAlpha(entry.ownValue)
	end
	entry.settingAlpha = false
	entry.applied = entry.baseAlpha or 1
	entry.secretOwn = nil
	entry.ourFade, entry.ownKind, entry.ownValue, entry.ownYes, entry.ownNo = nil, nil, nil, nil, nil
	if ns.AlphaTrace then ns.AlphaTrace(entry, "ours", entry.applied) end
	if ns.EntryDrawn then ns.EntryDrawn(entry) end
end

local function ApplyAlpha(entry)
	local secret, own, _
	if entry.ownAlpha then
		_, secret, own = TakeOwnAlpha(entry)
	end
	local visual = VisualAlpha(entry)
	-- (Opacity while hidden: from its floor up, ns.UpdateHiddenFloor. Not a
	-- nested frame's: it's at full, its parent's fade shows it.)
	if entry.hiddenFloor and not entry.nested and not entry.shrunk then
		visual = entry.hiddenFloor + (1 - entry.hiddenFloor) * visual
	end
	-- The raid frames dim members out of range with an alpha that reads back
	-- secret on retail: it can't be faded relative to, but while they're
	-- fully up it's left as it is (written over, every member looked in range).
	-- So is a hooked addon frame's secret alpha that the addon set itself
	-- since our last write (secretOwn: see ns.OnOwnBoolAlpha).
	-- (A raid tile's first step down: its own secret alpha is kept for then,
	-- ns.RestoreTileAlpha. ourFade: the alpha on it now is our fade's.)
	if LOOSE_PART_GROUPS[entry.group] and visual < 1 and not entry.ourFade then
		entry.ourFade = true
		if secret and not entry.ownKind then entry.ownKind, entry.ownValue = "alpha", own end
	end
	if visual == 1 and entry.ourFade and entry.ownKind then
		ns.RestoreTileAlpha(entry)
	elseif entry.ourFade or not (secret and visual == 1 and (LOOSE_PART_GROUPS[entry.group] or entry.secretOwn)) then
		entry.secretOwn = nil
		if visual == 1 then entry.ourFade = nil end
		entry.applied = visual * (entry.baseAlpha or 1)
		-- (The cast bar while it shows Fishing is kept hidden: hideFishingCastBar, Camera.)
		if entry.frame.cinematicFishingHidden then
			entry.applied = 0
		end
		entry.settingAlpha = true
		ns.SetFrameAlpha(entry.frame, entry.applied)
		-- (Faded out with the game's health or power curve drawing it (the
		-- Frames pass, curveDrawn): the curve again, not 0. Its alpha reads
		-- back secret, so an addon's frame followed every frame (EllesmereUI)
		-- was put to 0 here each frame and back by the next pass: the player
		-- frame flickered while hurt with nothing else keeping it up, 2026-11-16.)
		-- (Partway through our own fade the curve's eased alpha is on top too
		-- (ns.SetEntryAlpha): put back here as well, or those frames dropped to
		-- the plain alpha between its steps. Not in that step itself, easeStep:
		-- its detached parts read the plain one first.)
		if (entry.baseAlpha or 1) > 0 then
			if visual == 0 then
				if entry.curveDrawn then ns.DrawSecretCurve(entry) end
			elseif entry.ease and visual < 1 and not entry.easeStep and not entry.ease.bars then
				ns.DrawSecretEase(entry)
			end
		end
		entry.settingAlpha = false
		if ns.AlphaTrace then ns.AlphaTrace(entry, "ours", entry.applied) end
		if ns.profiling then
			ns.ProfileCount("SetAlpha on faded frames")
		end
		-- (Seen or not as the bottom bar rule reads it, ns.BAR_SEEN: crossing
		-- it, the windows that rule placed are placed again (AddonSupport.lua's
		-- ns.BarSeenChanged keeps only the bars and what holds them). A compare
		-- per write; the call once per crossing. Card
		-- Tools/audits/2026-12-10-bars-fade-replace.md.)
		if ns.BAR_SEEN and (entry.applied >= ns.BAR_SEEN) ~= (entry.barSeen ~= false) then
			entry.barSeen = entry.applied >= ns.BAR_SEEN
			ns.BarSeenChanged(entry.frame)
		end
		-- (Support/ActionBarAuras.lua, only with that addon on.)
		if ns.EntryDrawn then ns.EntryDrawn(entry) end
	end
	if LOOSE_PART_GROUPS[entry.group] then
		FadeLooseParts(entry, visual)
	end
end

-- A faded frame's alpha put back if something (Blizzard code, say) changed it.
-- (One found changed is watched after, ns.framesResetWatch: Frames.lua's
-- ns.FramesWatch looks at just those between passes, now the pass's timer is
-- long. Run q0083 found 7 put back at every timer pass, 2026-12-03.)
ns.framesResetWatch = setmetatable({}, { __mode = "k" })
local function ReapplyIfChanged(entry)
	-- (A stand-in whose real frame can drift from it unseen (StatusBars.lua's
	-- XP and rep slots, run q272b): its own check, put back there; watched
	-- while faded (the watch, every WATCH s: one read), as the pass can be
	-- 5 s off. Kept on the entry: the frame's own field went through its
	-- method table, 12.45 us a pass for 169 frames, run q0eb2.)
	local drifted = entry.drift
	if drifted == nil then
		drifted = entry.frame.CinematicDrift or false
		entry.drift = drifted
	end
	if drifted then
		ns.framesResetWatch[entry] = true
		drifted()
	end
	local alpha = entry.frame:GetAlpha()
	if (issecretvalue and issecretvalue(alpha)) or math.abs(alpha - (entry.applied or -1)) > ALPHA_SLACK then
		-- (Held at 0 by us, ns.alphaHolds: nobody to put back, and no fight to count.)
		if ns.alphaHolds[entry.frame] then return end
		if not (issecretvalue and issecretvalue(alpha)) then
			ns.framesResetWatch[entry] = true
			-- (Counted: put back CLASH_PUTBACKS times in CLASH_WINDOW s, the
			-- frame is fought over, Conflicts.lua finds who by. Two numbers on
			-- the entry, no garbage; ns.clashOff: the dev test's A/B.)
			local now = GetTime()
			if now - (entry.clashSince or -99) > ns.CLASH_WINDOW then
				entry.clashSince, entry.clashN = now, 0
			end
			entry.clashN = entry.clashN + 1
			if entry.clashN == ns.CLASH_PUTBACKS and ns.OnFrameFought and not ns.clashOff then
				ns.OnFrameFought(entry)
			end
			-- (The dev test's cost count, Conflicts.lua: put-backs counted, by frame.)
			local stats = ns.clashStats
			if stats then
				stats.counted = stats.counted + 1
				local key = entry.name or entry.group
				stats.byFrame[key] = (stats.byFrame[key] or 0) + 1
			end
		end
		-- (Profiling: a faded frame the game had put back, found by a pass that
		-- came by its timer alone: Core.lua's ns.framesPassWhy.)
		if ns.profiling and ns.framesPassWhy == "its timer" then
			ns.framesTimerReapplied = true
			ns.ProfileCount("frames pass timer: game alpha put back: " .. tostring(entry.name or entry.group))
		end
		ApplyAlpha(entry)
	end
end
-- (Not wrapped for the profiler since 2026-12-03: called for ~150 faded
-- frames a pass, its wrapper made "applying" read ~0.3 ms high; the pass's
-- "kept faded" part times it.)

-- Puts the values (a frame's children, say) into list, clearing what's past
-- them, and gives their count: one kept table, not a new one each time.
function ns.FillChildren(list, ...)
	local count = select("#", ...)
	for i = 1, count do
		list[i] = (select(i, ...))
	end
	for i = count + 1, list.count or 0 do
		list[i] = nil
	end
	list.count = count
	return count
end

-- A part of a frame (a chat window's background, its button column) faded
-- relative to its own alpha, which Blizzard may fade too, and put back to it
-- once alpha is 1 again.
-- (Profiling, with ns.fadeRelativeTag set by the caller: how many of its
-- parts the game had changed since, were set, or were already so. For the
-- quest tracker walk: whether going over it every pass ever changes a thing,
-- 2026-11-22, Tools/perf/ledger.md.)
-- (Inline, not a local: the main chunk is at Lua's 200 locals.)
function ns.FadeRelative(part, alpha)
	local tag = ns.profiling and ns.fadeRelativeTag
	if alpha < 1 then
		local own = part:GetAlpha()
		if issecretvalue and issecretvalue(own) then
			own = nil
		end
		if not part.cinematicOwnAlpha or (own and math.abs(own - part.cinematicSetAlpha) > ALPHA_SLACK) then
			-- (First time, or Blizzard set its own since.)
			if tag and part.cinematicOwnAlpha then ns.ProfileCount(tag .. ": the game changed it") end
			part.cinematicOwnAlpha = own or 1
		end
		part.cinematicSetAlpha = alpha * part.cinematicOwnAlpha
		if not own or math.abs(own - part.cinematicSetAlpha) > ALPHA_SLACK then
			if tag then ns.ProfileCount(tag .. ": set") end
			part:SetAlpha(part.cinematicSetAlpha)
		elseif tag then
			ns.ProfileCount(tag .. ": already so")
		end
	elseif part.cinematicOwnAlpha then
		part:SetAlpha(part.cinematicOwnAlpha)
		part.cinematicOwnAlpha, part.cinematicSetAlpha = nil, nil
	end
end

local function SyncOwnAlpha(entry)
	local taken, secret = TakeOwnAlpha(entry)
	if taken then
		-- (A hooked frame whose alpha reads secret: it reads secret every pass, so every pass
		-- counted as a change and put ours back, 3 party frames a frame with EllesmereUI,
		-- ownsync run q7a6e 2026-12-23. Its hooks follow the game's own writes at once, so
		-- the sync only comes back to it at the tick's pace. Fix card
		-- Tools/audits/2026-12-23-own-alpha-secret-poll.md.)
		if secret and entry.ownHooked then
			local now = GetTime()
			if now < (entry.secretPollAt or 0) then return end
			entry.secretPollAt = now + 0.2
		end
		-- (An addon row's frame the addon set itself, found here and not by the
		-- hook: counted, and followed at once once it keeps doing it,
		-- ns.NoteAddonFight, Conflicts.lua. Not a secret one: it reads secret each
		-- pass, not once per set. Counted here, not in TakeOwnAlpha: ApplyAlpha's
		-- own read of the same change would count it twice.)
		if entry.addonKey and not secret then ns.NoteAddonFight(entry, false) end
		-- (While recording: who the sync finds changed, by the per-frame check or by
		-- the addon's own callback, ns.syncFromFrame. Where the every-frame check
		-- earns its cost: /cine profiler, "own sync" lines.)
		if ns.profiling then
			ns.ProfileCount("own sync found a change (" .. (ns.syncFromFrame and "every-frame check" or "callback")
				.. "): " .. tostring(entry.name or entry.group))
		end
		ApplyAlpha(entry)
	end
end

-- The cast bars set themselves to full alpha as each cast starts, so while
-- faded they'd flash up until the next tick put ours back. Their own events
-- (and showing) are followed by ours straight away instead. Script hooks,
-- not method hooks (see AddFrame); one for a frame no longer faded does
-- nothing. Once fully shown they're left alone, so their own fade-out as a
-- cast ends still plays.
-- (One local for all of it: the file is near Lua's 200 locals.)
-- entries: frame -> its entry while managed (false once not); fades: frame -> its fade animations.
-- game: frame -> true for the game's own bars (by name, the castbar group's list before any addon's joined it).
local castBars = { entries = {}, fades = {}, none = {}, game = {}, GAME_NAMES = {
	PlayerCastingBarFrame = true, OverlayPlayerCastingBarFrame = true, CastingBarFrame = true, PetCastingBarFrame = true,
	GamepadPlayerCastingBarFrame = true } }
-- A fade animation can't be stopped as it starts (see onFadeAnim): one left
-- over would carry on once the bar shows again, and a cast started soon after
-- another was stopped flashed up. So they're stopped after the bar's own
-- events, as it shows and as it updates.
function castBars.StopFades(frame)
	for _, group in ipairs(castBars.fades[frame] or castBars.none) do
		if ns.Flag(group:IsPlaying()) then
			group:Stop()
		end
	end
end
-- A bar finishing while faded doesn't hide itself: it hides at the end of its
-- fade-out, which the game skips for a bar at alpha 0 (as at every login and
-- /reload, where it "finishes" the cast you aren't making). It then showed,
-- full, once the UI came back. So a faded bar with nothing being cast is
-- hidden, as that fade would have. (Not in Edit Mode, which shows the bar.)
-- Only the game's bars (castBars.game, set in Hook): an addon's bar has no
-- casting or channeling fields, so it always read as idle and was hidden as
-- it showed for a cast while its row faded in: FlareUI's stayed hidden for
-- the whole cast in CineMode (run qb4ff 2026-12-10). An addon hides its own.
function castBars.HideIfIdle(frame)
	if not castBars.game[frame] or frame.casting or frame.channeling or frame.reverseChanneling or frame.isInEditMode
		or not ns.Flag(frame:IsShown()) then
		return
	end
	frame:Hide()
end
function ns.ReapplyCastBar(frame)
	local entry = castBars.entries[frame]
	if entry and entry.alpha < 1 then
		castBars.StopFades(frame)
		ApplyAlpha(entry)
		castBars.HideIfIdle(frame)
	end
end
-- (Camera's Fishing cast bar hiding calls it too, after setting the bar's alpha itself.)
castBars.onScript = ns.Profiled("Cast bar fade hook", ns.ReapplyCastBar)
-- And after each of their updates while shown, before they're drawn: a bar
-- can be shown and set to full alpha by something other than its own events
-- (it flashed up as some casts started until the next tick).
castBars.onUpdate = ns.Profiled("Cast bar update hook", function(frame)
	local entry = castBars.entries[frame]
	if entry and entry.alpha < 1 then
		castBars.StopFades(frame)
		ReapplyIfChanged(entry)
		castBars.HideIfIdle(frame)
	end
end)

-- Their fade-out as a cast ends, or is interrupted (held a moment first), is
-- an alpha animation, which shows them whatever alpha they're set to: an
-- interrupted cast stayed up. While faded the bar is hidden instead, as at the
-- animation's end, and the animation stopped once its start is over (see
-- StopFades). (Not in Edit Mode, which shows the bar.)
castBars.onFadeAnim = ns.Profiled("Cast bar fade animation", function(group)
	local frame = group:GetParent()
	local entry = castBars.entries[frame]
	if not entry or entry.alpha >= 1 then
		return
	end
	local editMode = _G.EditModeManagerFrame
	if editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive()) then
		return
	end
	frame:Hide()
end)

-- Whether an animation group fades the bar itself (not its spark, glow and the like).
function castBars.FadesFrame(group, frame)
	for _, anim in ipairs({ group:GetAnimations() }) do
		if anim:GetObjectType() == "Alpha" and (anim:GetTarget() or group:GetParent()) == frame then
			return true
		end
	end
	return false
end

function castBars.Hook(entry)
	local frame = entry.frame
	if entry.name and castBars.GAME_NAMES[entry.name] then castBars.game[frame] = true end
	if castBars.entries[frame] == nil and frame.HookScript then
		frame:HookScript("OnEvent", castBars.onScript)
		frame:HookScript("OnShow", castBars.onScript)
		ns.HookOnUpdate(frame, castBars.onUpdate)
		if frame.GetAnimationGroups then
			for _, group in ipairs({ frame:GetAnimationGroups() }) do
				local ok, fades = pcall(castBars.FadesFrame, group, frame)
				if ok and fades then
					group:HookScript("OnPlay", castBars.onFadeAnim)
					castBars.fades[frame] = castBars.fades[frame] or {}
					table.insert(castBars.fades[frame], group)
				end
			end
		end
	end
	castBars.entries[frame] = entry
end

-- Some addons set their own frames' alpha all the time (EllesmereUI: target
-- changes, combat, mouseover), and a frame caught at that alpha even for a
-- moment flashes up. So their frames (only those: never the game's, whose own
-- calls a hook would get in the way of) have SetAlpha followed straight away by
-- ours, taking what it set as the new base. A hook can't be taken off: one
-- for a frame no longer faded does nothing.
local alphaHooked = {} -- frame -> its entry while managed (false once not)

local OnOwnSetAlpha = ns.Profiled("Own SetAlpha hook", function(frame, alpha)
	local entry = alphaHooked[frame]
	-- (entry.backoff: an addon row's frame set at more than 30 a second is let be
	-- for 5 s, the pass puts ours back after: ns.NoteAddonFight, Conflicts.lua.)
	if not entry or entry.settingAlpha or entry.backoff or entry.methodTick or (entry.gameTile and VisualAlpha(entry) >= 1) then
		return
	end
	if ns.AlphaTrace then ns.AlphaTrace(entry, "SetAlpha", alpha) end
	-- (An addon fading the frame smoothly (ElvUI's range fade) sets each step
	-- of it, and starts it again from the alpha it reads back, ours in it:
	-- while we fade the frame, where its fade ends is its alpha, or each
	-- restart knocks ours down again. Support files set cinematicFadeEnd.)
	-- (What it set stays what ApplyAlpha compares with, or it reads that
	-- back and takes it as the base after all.)
	local set = alpha
	local fadeEnd = rawget(frame, "cinematicFadeEnd")
	if type(fadeEnd) == "number" and VisualAlpha(entry) < 1 then
		alpha = fadeEnd
	end
	local ignore = ns.ownAlphaIgnored[frame]
	if ignore and not (issecretvalue and issecretvalue(alpha)) and ignore(alpha) then return end
	if (issecretvalue and issecretvalue(alpha)) or math.abs(alpha - (entry.applied or -1)) > ALPHA_SLACK then
		ReportOwnAlpha(entry, alpha, "hooked")
		-- (An addon row's frame: counted, ns.NoteAddonFight. A field read when not.)
		if entry.addonKey then ns.NoteAddonFight(entry, true) end
	end
	if not (issecretvalue and issecretvalue(alpha)) then
		entry.baseAlpha = alpha
		entry.secretOwn, entry.ownKind = nil, nil
	else
		entry.secretOwn = true
		entry.ownKind, entry.ownValue = "alpha", alpha
	end
	-- (A secret one isn't kept: every read of applied is a subtraction from a
	-- plain alpha, and ApplyAlpha leaves it be at full, so a secret kept here
	-- crashed the next plain SetAlpha, a player 2026-12-14. Nil reads as -1.)
	entry.applied = not (issecretvalue and issecretvalue(set)) and set or nil -- (so ApplyAlpha doesn't take it again)
	ApplyAlpha(entry)
end)

-- An addon dimming its frame by a secret answer (DaylightUI's range fade on
-- its party and raid tiles, 5 times a second on Forever): an alpha that reads
-- back secret. While we don't fade the frame it's left as the addon set it;
-- written over with full alpha, the tile blinked between dim and full at
-- every tick (out-of-range party members, a player's clip 2026-11-18). While
-- we fade it, ours goes straight back on. (On ns: this file is at the 200
-- locals cap.)
ns.OnOwnBoolAlpha = ns.Profiled("Own SetAlphaFromBoolean hook", function(frame, value, yes, no)
	local entry = alphaHooked[frame]
	if not entry or entry.settingAlpha or (entry.gameTile and VisualAlpha(entry) >= 1) then
		return
	end
	if ns.AlphaTrace then ns.AlphaTrace(entry, "SetAlphaFromBoolean", "secret") end
	entry.secretOwn = true
	entry.ownKind, entry.ownValue, entry.ownYes, entry.ownNo = "bool", value, yes, no
	ApplyAlpha(entry)
end)

local function HookOwnAlpha(entry)
	if alphaHooked[entry.frame] == nil then
		ns.TimedHook("Frames.lua", entry.frame, "SetAlpha", OnOwnSetAlpha)
		if type(entry.frame.SetAlphaFromBoolean) == "function" then
			ns.TimedHook("Frames.lua", entry.frame, "SetAlphaFromBoolean", ns.OnOwnBoolAlpha)
		end
	end
	alphaHooked[entry.frame] = entry
	entry.ownHooked = true -- (for the sync's secret-alpha pace, SyncOwnAlpha)
end
-- (For Conflicts.lua's fight meter: a frame seen fighting is followed at once
-- from then on. On ns: this file is at the 200 locals cap.)
ns.HookEntryAlpha = HookOwnAlpha
function ns.EntryHooked(entry) return alphaHooked[entry.frame] == entry end

-- The game's raid-style party and raid frames are the one exception to "never
-- the game's": it sets a member's alpha (1, or 0.5 out of range) each time
-- their state changes, a fight starting or ending say, and one CineMode hid
-- showed till the next frames pass, up to 5 s (a player, 2026-12-12; run
-- qbe9b: the hook holds, no error or blocked line). gameTile: fully up, it's
-- left to the game, the hook does nothing. (On ns: the 200 locals cap.)
function ns.HookGameTile(entry)
	if alphaHooked[entry.frame] == entry then return end -- (hooked as another addon's frame)
	entry.gameTile = true
	HookOwnAlpha(entry)
end

-- What supported addons' setups (Support/) ask for, filled only once the
-- addon has loaded. Frames that set their own alpha (by name, or the frame
-- itself for unnamed ones), those of them hooked as well, and game frames an
-- addon hides for good (fading them in again would bring them back).
local ownAlphaNames, ownAlphaFrames = {}, {}
local hookedNames, hookedFrames = {}, {}
local leftAlone = {}
-- Advanced Frames groups hooked (hookAlpha), from their rows.
local HOOKED_GROUPS = {}
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.hookAlpha then
		HOOKED_GROUPS["addon:" .. known.key] = true
	end
end

-- The options pages' master switches (handle<...>, all on to start with).
-- The Standard Frames page's: off, the frames in its groups aren't faded
-- (let go, their own alpha back). It covers every built-in group but the
-- gamepad ones, whose rows are on the Gamepad page, its switch doing the same
-- for them. The Advanced Frames page's covers other addons' and added frames.
-- The other pages' (Minimap, Quest tracker, Chat...) only turn that page's
-- extras on or off (see ns.PageOn): their frames still fade as their Standard
-- Frames rows say.
local GROUP_SWITCH = {
	minimap = "handleMinimap", minimapheader = "handleMinimap", minimaptracking = "handleMinimap",
	minimapcalendar = "handleMinimap", minimapzone = "handleMinimap", minimapclock = "handleMinimap",
	minimapdial = "handleMinimap", minimapaddons = "handleMinimap", minimapcompartment = "handleMinimap", minimapcoords = "handleMinimap", minimapmail = "handleMinimap", belowminimap = "handleMinimap", quests = "handleQuests", questtimer = "handleQuests", waypoint = "handleQuests",
	buffs = "handleBuffs", cooldowns = "handleCooldowns", chat = "handleChat", swing = "handleSwing",
	gamepadbars = "handleGamepad", gamepadlegend = "handleGamepad", gamepadreticle = "handleGamepad",
	grouptargeting = "handleGamepad",
}
local OWN_PAGE_GROUPS = { gamepadbars = true, gamepadlegend = true, gamepadreticle = true, grouptargeting = true }
ns.HANDLE_SWITCHES = {
	"handleFrames", "handleAddonFrames", "handleGamepad", "handleMinimap", "handleQuests", "handleBuffs",
	"handleCooldowns", "handleChat", "handleSwing",
}
-- Any page that fades frames is on (the frame scan has nothing to do otherwise).
function ns.AnyFramePageOn()
	local db = ns.db
	if not db then return false end
	if ns.frameForceOn then return true end -- (a frame hidden by its key: Keybinds page)
	-- (Each as its tree says: the HUD's off, its sections' pages are too.
	-- Audit 2026-11-25: they read on, and the scan kept going.)
	for _, key in ipairs(ns.HANDLE_SWITCHES) do
		if db[key] and ns.PageOn(key) then return true end
	end
	return false
end
-- The HUD's Show in sections, a switch each (its heading's On/Off, its icon's
-- dot), 2026-11-17: off, CineMode leaves that section's frames alone, as the
-- HUD's own switch (handleFrames, over them all) does for every section.
ns.SHOW_IN_SWITCH = {
	units = "showInUnits", prd = "showInPrd", playercast = "showInPlayerCast", highlight = "showInHighlight",
	party = "showInParty", rsparty = "showInParty", raid = "showInRaid", bars = "showInBars", chat = "showInChat",
	minimap = "showInMinimap", quests = "showInQuests", buffs = "showInBuffs", combat = "showInTimers",
	swingtimer = "showInSwing", cdm = "showInCooldowns", interface = "showInInterface", other = "showInOther",
}
ns.SHOW_IN_SWITCHES = {}
do
	local listed = {}
	for _, key in pairs(ns.SHOW_IN_SWITCH) do
		if not listed[key] then
			listed[key] = true
			ns.SHOW_IN_SWITCHES[#ns.SHOW_IN_SWITCHES + 1] = key
			ns.DEFAULTS[key] = true
		end
	end
	table.sort(ns.SHOW_IN_SWITCHES)
	ns.SetPageMaster(ns.SHOW_IN_SWITCHES, "handleFrames")
end
-- The tree, read off the settings' layout (2026-11-17, the user's rule):
-- each icon its own root switch (its first tab's: Show, Default, Hover
-- Groups), every other tab on that icon under it. Off, they're off and
-- greyed (ns.PageOn, ns.Setting, ns.StyleOn and the menus walk every level
-- up). Two icons, two roots: Names apart from Nameplates. (An icon whose
-- Show is several sections, Unit Frames' and Party & Raid's: siblings, its
-- other tabs under the first.) /cine debug sweep checks every icon's.
ns.SHOW_IN_CHILDREN = {
	-- (The Interface hub's.)
	showInUnits = { "personalResources" }, showInPrd = { "prdKeepUp" },
	-- (Keep Open under Show Advanced since 2026-11-30, a tab inside it: Show
	-- Advanced off stops it too. Fix card Tools/audits/2026-11-30-minimap-keep-open-tab.md.)
	showInMinimap = { "handleMinimap" }, handleMinimap = { "minimapKeepOpen" }, showInQuests = { "handleQuests" },
	-- (Menus & Info's Show Advanced: the XP and rep bars' N% reveal, 2026-12-06.
	-- Its Error Messages tab: UI/ErrorText.lua, 2026-12-11.)
	showInInterface = { "handleInfoBars", "handleErrors" },
	showInChat = { "handleChat" }, showInBuffs = { "handleBuffs" },
	showInCooldowns = { "handleCooldowns" }, showInSwing = { "handleSwing" },
	showInTimers = { "handleTimers" }, -- (Timers' Show Advanced: the stopwatch's reveal, GameTimers.lua, 2026-12-24)
	mouseover = { "handleTooltips", "cursorHide" }, handlePlates = { "handlePlateIcons" },
	-- (The Style hub's: under Enable Style as before, through their icon's.)
	-- (plateLayout: Nameplate Style's Layout tab, PlateLayout.lua, 2026-11-25.)
	handlePlateStyle = { "plateMarks", "plateCastStyle", "plateLayout", "plateAuras" }, ufStyle = { "unitCastStyle" },
	unitCastStyle = { "playerCastStyle" }, -- (yours on the Cast Bars tab since 2026-12-26)
}
-- (Party & Raid's Show Advanced: under both its Show tabs, off only with the two
-- off: Core.lua's LOOK_FEATURE, as Raid Style.)
ns.DEFAULTS.handleGroupReveal = true
ns.SetPageMaster({ "handleGroupReveal" }, "handleFrames")
for master, keys in pairs(ns.SHOW_IN_CHILDREN) do
	ns.SetPageMaster(keys, master)
	for _, key in ipairs(keys) do
		if ns.DEFAULTS[key] == nil then ns.DEFAULTS[key] = true end
	end
end
-- The tabs those pages had until 2026-12-26 (Tools/show-one-page-plan.md: each page one list now). A tab's
-- switch was made as its page was built; the switches a player turned off then are kept, so they're here, over
-- the same settings. (Names' and Nameplates' tabs: Effects.lua reads theirs too.)
do
	local function Tab(key, page, settings, prefix)
		ns.DEFAULTS[key] = true
		ns.SetPageMaster({ key }, page)
		for name in settings:gmatch("%S+") do ns.SetPageMaster({ (prefix or "") .. name }, key) end
	end
	local SERVICES = "Bank ClassOnly Flight Inn Other Profession Quest Repair Stable Trainer Vendor"
		.. (ns.isRetail and "" or " Questie")
	for page = 2, 5 do Tab("tabOn:Chat/page:" .. page, "handleChat", page == 5 and "updateNotice" or "") end
	if not ns.isRetail then
		Tab("tabOn:Gamepad/tab:1", "handleGamepad", "showInteractPrompt")
		Tab("tabOn:Gamepad/tab:2", "handleGamepad",
			"gamepadBarsFadeIn gamepadBarsFadeOut gamepadPressButtons gamepadPressHold gamepadPressReveal padEditModeLayout")
	end
	local P, plates, names = "tabOn:Nameplates:", "handlePlates", "handleNames"
	Tab(P .. "Enemy", plates, "followEnemyPlates plateNearYards plateOwnPartsEnemies plateOwnPartsEnemyMinions "
		.. "plateOwnPartsEnemyMinor plateOwnPartsEnemyNPCs plateOwnPartsNeutralMinor plateOwnPartsNeutralNPCs")
	Tab(P .. "Friendly", plates, "followFriendlyPlates plateOwnPartsFriendlyMinions plateOwnPartsFriends plateWithinFriendly")
	Tab(P .. "FriendlyNPCs", plates, "followFriendlyNPCs plateOwnPartsFriendlyNPCs plateWithinNPCs")
	Tab(P .. "FriendlyNPCs", plates, SERVICES, "plateService")
	Tab(P .. "Instances", plates, "plateInstanceFriendlyMinions plateInstanceFriendlyNPCs plateInstanceFriends")
	Tab(P .. "Settings", plates, "nameplateMaxDistance nameplatePlayerMaxDistance plateOffscreen")
	Tab(P .. "Parts", plates, "")
	Tab(P .. "Target", plates, "")
	Tab(P .. "Names", names, "followEnemyNames")
	Tab(P .. "NamesPlayers", names, "followFriendlyNames")
	Tab(P .. "NamesService", names, "followFriendlyNPCNames nameServiceFarDim nameServiceShow")
	Tab(P .. "NamesService", names, SERVICES, "nameService")
	Tab(P .. "NamesExtras", names, "")
	Tab(P .. "NamesTarget", names, "")
	ns.SetPageMaster({ "minimapIndoors", "minimapKeepOre", "minimapKeepQuest", "minimapKeepQuestFor",
		ns.isRetail and "minimapKeepPrey" or nil }, "minimapKeepOpen")
end
-- The fade groups that are no row's own, and the section of a frame in them
-- that no row names (the possess bar, the quest timer).
-- One a row names is in that row's section: "bars" holds frames of two, the
-- Action Bars' and Menus & Info's (micro menu, bags, XP and rep bars). Before
-- 2026-12-12 they were in no section, so no Show in switch let them go (fix
-- card 2026-12-12-section-gate-shared-groups.md).
ns.SHARED_GROUPS = { bars = "bars", sidebars = "bars", questtimer = "quests" }
-- Whether a fade group's section is on (its section: its row's, worked out
-- the first time it's asked); in a shared group, the frame's (by name; none:
-- the group's). (In a do: the file's main chunk is at Lua's 200 locals.)
do
	local sectionOfGroup, sectionOfName, padNames
	local function Sort()
		sectionOfGroup, sectionOfName, padNames = {}, {}, {}
		-- (Retail's queue eye, no row, sits by the micro menu: Menus & Info's,
		-- the user, 2026-12-12. Forever's is in the minimap's group.)
		sectionOfName.QueueStatusButton = "interface"
		for _, item in ipairs(ns.COMBAT_SHOW or {}) do
			if item.page == "gamepad" then
				-- (In gamepad mode these rows have the XP and rep bars.)
				if item.gamepadOnly and not (ns.isRetail and item.retail == false) then
					for _, name in ipairs(item.frames or {}) do padNames[name] = true end
				end
			elseif not item.key:find("^addon:") then
				for _, each in ipairs(item.groups or { item.key }) do
					sectionOfGroup[each] = sectionOfGroup[each] or item.page or "other"
				end
				for _, name in ipairs(item.frames or {}) do
					sectionOfName[name] = sectionOfName[name] or item.page or "other"
				end
			end
		end
	end
	function ns.ShowInSectionOn(group, name)
		if not sectionOfGroup then Sort() end
		local shared = ns.SHARED_GROUPS[group]
		local section = shared and (name and sectionOfName[name] or shared) or sectionOfGroup[group]
		local key = ns.SHOW_IN_SWITCH[section or false]
		if not key or ns.db[key] ~= false then return true end
		return shared and name and padNames[name] and ns.IsGamePadOn() or false
	end
	-- (A row given more frames: a supported addon's, ns.FadeWithRow.)
	function ns.ForgetSections() sectionOfGroup = nil end
end
-- (name: the frame's, when one is asked about: a shared group's frames go by
-- their own rows' sections, ns.SHARED_GROUPS.)
local function GroupHandled(group, name)
	local db = ns.db
	-- (Hidden by its row's key, Keybinds page: handled with its page off too.)
	if ns.frameForceOn and ns.FrameGroupForced(group, name) then
		return true
	end
	if group:find("^addon:") or group:find("^extra:") then
		return db.handleAddonFrames and true or false
	end
	if not OWN_PAGE_GROUPS[group] and not db.handleFrames then
		return false
	end
	if not OWN_PAGE_GROUPS[group] then
		return ns.ShowInSectionOn(group, name)
	end
	-- (And the Gamepad page's Show tab, where their rows are: off, let go.
	-- Audit 2026-11-25.)
	return db[GROUP_SWITCH[group]] and ns.PageOn("tabOn:Gamepad/tab:1") and true or false
end
ns.GroupHandled = GroupHandled

-- Game frames another addon fades itself right now, so CineMode leaves them
-- be (Support/ForeverImmersion.lua: two faders on one frame flickered, each
-- putting its alpha back every frame). fn(frame) returns the addon's name
-- while it fades that frame. A frame inside one it fades counts too (a
-- minimap part, a bar's buttons). Asked as a frame is picked up (rare) and,
-- for every managed frame, only when ns.frameYieldStamp changes: the support
-- file bumps it as the addon's state or its row's pick changes, and
-- SyncSwitches lets go of the frames yielded and picks the rest up again.
-- (ns.frameYieldOff: the dev test's A/B, the old fight back.)
ns.FRAME_YIELDS = {}
function ns.AddFrameYield(fn)
	table.insert(ns.FRAME_YIELDS, fn)
end
function ns.FrameYieldedTo(frame)
	local yields = ns.FRAME_YIELDS
	if not yields[1] or ns.frameYieldOff or type(frame) ~= "table" then return nil end
	local f, depth = frame, 0
	while f and f ~= UIParent and depth < 12 do
		for i = 1, #yields do
			local ok, who = pcall(yields[i], f)
			if ok and who then return who end
		end
		local ok, parent = pcall(f.GetParent, f)
		f = ok and parent or nil
		depth = depth + 1
	end
	return nil
end

-- Parts that fade apart from the frame they sit in (the action bar's art, the
-- cast bars, the minimap's header...) ignore its alpha, but only while
-- Cinematic is fading something and their page is on. The rest of the time
-- they follow it again, so another addon fading the frame takes them along.
-- (parts: region -> { group, on, when }; below: entries faded below 1 by us.)
do
	local parts, below, belowCount = {}, {}, 0
	local function Set(region, info, on)
		if info.on ~= on and ns.Reachable(region) then
			info.on = on
			region:SetIgnoreParentAlpha(on)
			return true
		end
	end
	function ns.RefreshDetached()
		local fading = belowCount > 0
		local changed = false
		for region, info in pairs(parts) do
			if Set(region, info, fading and GroupHandled(info.group) and (not info.when or info.when(region))) then
				changed = true
			end
		end
		-- A part that now ignores its parent's alpha (or follows it again) no
		-- longer fades with it (or does again): its nesting worked out again at
		-- once, or till the next scan it'd be drawn at its own full alpha while
		-- detached. (The pet frame and the minimap's header showed for a moment
		-- after a /reload: snapped to 0 with the rest, they were still nested.)
		if changed and ns.RecomputeNesting then ns.RecomputeNesting() end
	end
	-- (when(region): only while it says so too, asked again by each refresh.)
	function ns.DetachWhileFading(region, group, when)
		if type(region) ~= "table" or not region.SetIgnoreParentAlpha or parts[region] then return end
		local info = { group = group, on = false, when = when }
		parts[region] = info
		Set(region, info, belowCount > 0 and GroupHandled(group) and (not when or when(region)))
	end
	-- (Dev/LoosePartsSurvey.lua: our own detached parts, and frames with a row,
	-- aren't loose. Tools/loose-parts-plan.md.)
	function ns.IsOwnDetached(region) return parts[region] ~= nil end
	function ns.IsManagedFrame(frame) return seen[frame] == true end
	function ns.Reattach(region)
		local info = parts[region]
		if info then
			Set(region, info, false)
			parts[region] = nil
		end
	end
	-- (From ns.SetEntryAlpha and RemoveFrame: alpha nil once it's let go.)
	function ns.NoteEntryAlpha(entry, alpha)
		local now = alpha and alpha < 1 or nil
		if below[entry] == now then return end
		below[entry] = now
		belowCount = belowCount + (now and 1 or -1)
		if belowCount == 0 or (now and belowCount == 1) then ns.RefreshDetached() end
	end
	-- (How many managed frames are faded below full now: ns.HoverProbe asks
	-- it first, nothing faded, the mouse brings nothing up. Inert plan 2026-12-03.)
	function ns.FadedEntryCount() return belowCount end
end

-- Whether a page's switch is on, for its extras (Keep open, reveals, peeks...).
-- (Off with the switch it's under too: the Timers icon's, for its tabs; a
-- look's with its feature's too, Core.lua's LOOK_FEATURE: ns.MasterOff walks both.)
function ns.PageOn(switch)
	local db = ns.db
	if db[switch] == false or ns.LEFT_OUT_SWITCHES[switch] then return false end -- (Visions left out: Core.lua)
	return not ns.MasterOff(switch, db)
end

-- (Also true for one that refuses our code in a fight: ns.Reachable, Checks.lua.)
local function IsForbidden(frame)
	return not ns.Reachable(frame)
end

do
-- Whether the totem timers are in the player frame (the game's holder between
-- the two), or in another addon's frame; and whether what holds them fades.
local function TotemTimersPlace(frame)
	local parent = frame:GetParent()
	for _ = 1, 5 do
		if not parent or parent == UIParent then break end
		if parent == _G.PlayerFrame then return true, true end
		if seen[parent] then return false, true end
		parent = parent:GetParent()
	end
	return false, false
end
-- They fade apart from the player frame: their row says so, and they're in it.
function ns.TotemTimersDetach(frame)
	return ns.TotemTimersApart() and TotemTimersPlace(frame)
end
-- The row they follow to start with: the Player frame, or the Totem bar where
-- an addon puts them on a spot of their own (DaylightUI), as it was before they
-- had a row (2026-12-12). Asked as the frames are listed: a few GetParent.
function ns.StartTotemTimers()
	local frame = _G.TotemFrame
	if type(frame) ~= "table" or IsForbidden(frame) then return end
	local _, held = TotemTimersPlace(frame)
	local start = held and "player" or "totems"
	if ns.FOLLOW_DEFAULTS.totemtimers == start then return end
	ns.FOLLOW_DEFAULTS.totemtimers, ns.ROW_FALLBACK.totemtimers = start, start
	if ns.BumpSettings then ns.BumpSettings() end
end
end

local function AddFrame(frame, group)
	if not frame or seen[frame] or not frame.SetAlpha or frame == ns.letterbox then
		return false
	end
	if IsForbidden(frame) then
		return false
	end
	-- (A secret name: left as its addon drew it, ns.Name.)
	local name, hidden = ns.Name(frame)
	if hidden or (name and (ns.db.ignoredFrames[name] or leftAlone[name])) then
		return false
	end
	-- (Its page's master switch off: left alone.)
	if not GroupHandled(group, name) then
		return false
	end
	-- (Another addon fading it now: ns.FrameYieldedTo.)
	if ns.FrameYieldedTo(frame) then
		return false
	end
	seen[frame] = true
	local entry = {
		frame = frame, name = name, group = group, alpha = 1,
		shrinkWhenFaded = frame == Minimap,
	}
	ns.managed[#ns.managed + 1] = entry
	-- (An addon row's frame: its key, for the fight meter, Conflicts.lua.)
	if group:sub(1, 6) == "addon:" then entry.addonKey = group:sub(7) end
	ns.managedVersion = (ns.managedVersion or 0) + 1 -- (the hover probe's lists made again: ns.HoverProbe)
	-- (Cast bars too, so their row alone decides: see castBars. And what's on
	-- the minimap's header (minimapzone, minimapclock...), so it can go while
	-- the map stays.)
	if group == "questtimer" or group == "castbar" or group == "buffcollapse" or group:find("^minimap.") then
		ns.DetachWhileFading(frame, group)
	end
	if group == "castbar" then
		castBars.Hook(entry)
	end
	-- Classic clients' raid frames sit inside the Raid Frame Manager: they
	-- don't fade with it (their own rows fade them).
	local raidFrames = _G.CompactRaidFrameContainer
	if group == "raidmanager" and raidFrames and raidFrames:GetParent() == frame then
		ns.DetachWhileFading(raidFrames, group)
	end
	-- Classic clients' pet frame sits inside the player frame: it fades on its
	-- own, so an unhappy pet can stay up while the portrait goes.
	if name == "PetFrame" and frame:GetParent() == _G.PlayerFrame then
		ns.DetachWhileFading(frame, group)
	end
	if name == "TotemFrame" then
		ns.DetachWhileFading(frame, group, ns.TotemTimersDetach)
	end

	-- Chat frames manage their own alpha (the input bar sits faint until you
	-- press Enter), and so do the waypoint (it dims as you look past it), the
	-- Cooldown Manager (its opacity setting) and other addons' frames (their
	-- own fades). Track the alpha last asked for, fade relative to it, and
	-- return to it rather than to fully opaque. Watched each frame rather than
	-- by hooking SetAlpha: hooking a game frame's methods breaks the game's
	-- own calls to them ("attempt to call a nil value"). Some addons' own
	-- frames are hooked as well (see HookOwnAlpha).
	-- (Or a row seen fighting, its pick not Theirs: ns.AddonFightHooked.)
	local hooked = (name and hookedNames[name]) or hookedFrames[frame] or HOOKED_GROUPS[group]
		or (entry.addonKey and ns.AddonFightHooked(entry.addonKey))
	if hooked or OWN_ALPHA[group] or group:find("^addon:") or (name and ownAlphaNames[name])
		or ownAlphaFrames[frame] then
		local alpha = frame:GetAlpha()
		-- (Taken while an addon holds it at 0 for its own window: full.)
		local ignore = ns.ownAlphaIgnored[frame]
		if ignore and not (issecretvalue and issecretvalue(alpha)) and ignore(alpha) then alpha = 1 end
		entry.baseAlpha = (issecretvalue and issecretvalue(alpha)) and 1 or alpha
		entry.applied = entry.baseAlpha
		entry.ownAlpha = true
		if hooked then
			HookOwnAlpha(entry)
		end
	end
	return true
end

-- Frames that fade on their own even though they sit inside another faded
-- frame, so they can be shown separately (target of target during combat).
-- The quest timer can sit inside the quest tracker: it ignores the tracker's
-- fade (see AddFrame) so it can stay up while the tracker is faded.
-- The cast bars too (retail's can be locked to the player frame).
local NEVER_NESTED = { TargetFrameToT = true, FocusFrameToT = true, QuestTimerFrame = true }
for _, name in ipairs(FRAME_GROUPS.castbar) do
	NEVER_NESTED[name] = true
end
-- The chat buttons too (Classic clients put them inside the chat window):
-- a window peeking for a message doesn't bring them up, their row
-- ("Chat window", Mouseover groups) does.
for _, name in ipairs(FRAME_GROUPS.chat) do
	if name ~= "GeneralDockManager" then
		NEVER_NESTED[name] = true
	end
end

local function RecomputeNesting()
	for _, entry in ipairs(ns.managed) do
		local nested = false
		local frame = entry.frame
		local parent = frame:GetParent()
		while parent and parent ~= UIParent and not NEVER_NESTED[entry.name] and not PART_GROUPS[entry.group] do
			-- (A parent's fade doesn't reach through a frame ignoring it.)
			local ignoring = frame.IsIgnoringParentAlpha and frame:IsIgnoringParentAlpha()
			if not (issecretvalue and issecretvalue(ignoring)) and ignoring then
				break
			end
			if seen[parent] then
				nested = true
				break
			end
			frame, parent = parent, parent:GetParent()
		end
		if nested ~= (entry.nested or false) then
			entry.nested = nested
			ApplyAlpha(entry)
		end
	end
end
ns.RecomputeNesting = RecomputeNesting -- (for ns.RefreshDetached, above it)
-- A chat window docked or pulled out moves its tab in or out of the dock bar.
for _, fname in ipairs({ "FCF_DockFrame", "FCF_UnDockFrame" }) do
	if type(_G[fname]) == "function" then
		ns.TimedHook("Frames.lua", fname, function() ns.Guard(RecomputeNesting) end)
	end
end

-- The minimap's size can't change in combat if an addon put a secure button
-- on it (that makes it protected): the shrink waits for the fight to end.
function ns.ScaleBlocked(frame)
	return InCombatLockdown() and ns.Flag(frame:IsProtected())
end

-- The minimap's size and place are set past other addons' hooks on them, with
-- the frame type's own method (a hooksecurefunc replaces only the frame's own
-- copy). SexyMap's hook on Minimap:SetScale errors on every call (it calls
-- SetPoint with the scale), which also cut our shrink off halfway, and its
-- SetPoint hook puts the map back on its spot, so it couldn't be moved off the
-- screen while shrunk (GitHub issue 6). Other frames: their own method, as before.
function ns.FrameCall(frame, method, ...)
	if frame == Minimap then
		local mt = getmetatable(frame)
		local base = mt and type(mt.__index) == "table" and mt.__index[method]
		if base then return base(frame, ...) end
	end
	return frame[method](frame, ...)
end

-- Shrunk, the minimap still collapses into its anchor corner, where its
-- player arrow (which ignores alpha) shows as a single pixel. So while shrunk
-- it's also moved off the right edge of the screen, and its own anchors are
-- put back when it grows. (The offset is in its shrunk scale: 20000 is a few
-- hundred pixels.) A map clamped to the screen (WoW Forever's is) gets pulled
-- back into the top-right corner, so that's switched off while it's out there.
do -- (a block: this file is at Lua's 200-local cap)
local PARK_OFFSET = 20000

-- (Not x == PARK_OFFSET: the client can hand the offset back rounded, like
-- 19999.998. And not just any big offset: EllesmereUI anchors the shrunk map
-- far out too, see ParkShrunk.)
local function IsParkPoint(point, relativeTo, relativePoint, x)
	return point == "TOPLEFT" and relativeTo == UIParent and relativePoint == "TOPRIGHT" and type(x) == "number"
		and not (issecretvalue and issecretvalue(x)) and math.abs(x - PARK_OFFSET) < 1
end

-- EllesmereUI puts the map back on its saved spot divided by the map's own
-- scale, so the shrunk map lands right where it was (CENTER 130666 for 1306).
-- An offset past the screen's size that's on it once scaled is one of those:
-- taken back to what it is at full size, so the map grows back in place.
local function FullSizeOffsets(frame, entry, x, y)
	local ratio = frame:GetScale() / (entry.savedScale or 1)
	if ratio >= 1 or type(x) ~= "number" or type(y) ~= "number"
		or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then
		return x, y
	end
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	if (math.abs(x) > width or math.abs(y) > height)
		and math.abs(x * ratio) <= width and math.abs(y * ratio) <= height then
		return x * ratio, y * ratio
	end
	return x, y
end

-- A frame's anchor count, or nil when it can't be read (secret in a fight,
-- refused): ns.NumPoints gives 0 then, and a frame cleared on that and given
-- its "saved" anchors back had none, off the screen till a reload. Audit
-- 2026-11-22 (release review).
function ns.ReadNumPoints(frame)
	if type(frame) ~= "table" or type(frame.GetNumPoints) ~= "function" then return nil end
	local ok, count = pcall(frame.GetNumPoints, frame)
	if not ok or (issecretvalue and issecretvalue(count)) or type(count) ~= "number" then return nil end
	return count
end

function ns.ParkShrunk(entry)
	local frame = entry.frame
	-- (Its anchors unreadable, or none: left where it is, never cleared.)
	local count = ns.ReadNumPoints(frame)
	if not count or count == 0 then return end
	-- (The cursor sweep has the minimap under your pointer: put back first,
	-- or that spot is saved as its place and it comes up there, in the middle
	-- of the screen, seen 2026-11-10 when a quest area parked it mid-sweep.)
	if frame == Minimap and ns.EndCursorSweep then ns.EndCursorSweep("it was moved off the screen") end
	local points = {}
	for i = 1, count do
		local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, i)
		if not ok or type(point) ~= "string" then
			return -- (can't read them back: leave it where it is)
		end
		if IsParkPoint(point, relativeTo, relativePoint, x) then
			points = nil -- (already parked: keep the anchors saved before)
			break
		end
		x, y = FullSizeOffsets(frame, entry, x, y)
		points[i] = { point, relativeTo, relativePoint, x, y }
	end
	entry.savedPoints = points or entry.savedPoints
	ns.FrameCall(frame, "ClearAllPoints")
	ns.FrameCall(frame, "SetPoint", "TOPLEFT", UIParent, "TOPRIGHT", PARK_OFFSET, 0)
	if frame.IsClampedToScreen and ns.Flag(frame:IsClampedToScreen()) then
		entry.savedClamped = true
		frame:SetClampedToScreen(false)
	end
end

-- Something laid it out again while shrunk (it's back on its own anchors).
function ns.IsParked(entry)
	local ok, point, relativeTo, relativePoint, x = pcall(entry.frame.GetPoint, entry.frame, 1)
	return ok and IsParkPoint(point, relativeTo, relativePoint, x)
end

-- Shrunk and moved off, but back on the screen: laid out again on its own
-- anchors (EllesmereUI does), or clamped to the screen again.
function ns.ParkUndone(entry)
	local frame = entry.frame
	-- (None saved: its anchors couldn't be read as it was parked, so it was
	-- left where it is. Tried again till they read, or it stayed on the
	-- screen for the rest of the fade. Audit 2026-11-23.)
	if not entry.savedPoints then return not ns.IsParked(entry) end
	return entry.savedPoints and (not ns.IsParked(entry)
		or (frame.IsClampedToScreen and ns.Flag(frame:IsClampedToScreen())))
end

function ns.UnparkShrunk(entry)
	local points = entry.savedPoints
	entry.savedPoints = nil
	if entry.savedClamped then
		entry.savedClamped = nil
		entry.frame:SetClampedToScreen(true)
	end
	-- (None saved: nothing to put back, so not cleared either.)
	if not points or #points == 0 then
		return
	end
	-- (Its anchor refused: can't tell it's still off the screen. Kept, and
	-- tried again as the fight ends, or it stayed out there. Audit 2026-11-23.)
	if not pcall(entry.frame.GetPoint, entry.frame, 1) then
		entry.savedPoints = points
		local waiter = ns.TimedFrame("Frames.lua")
		waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
		waiter:SetScript("OnEvent", function(self)
			self:UnregisterAllEvents()
			if entry.savedPoints == points and (entry.removed or not (entry.shrunk or entry.parkedFullSize)) then
				ns.UnparkShrunk(entry)
			end
		end)
		return
	end
	if not ns.IsParked(entry) then
		return
	end
	local frame = entry.frame
	ns.FrameCall(frame, "ClearAllPoints")
	for _, p in ipairs(points) do
		ns.FrameCall(frame, "SetPoint", p[1], p[2], p[3], p[4], p[5])
	end
end

-- Kept full size while faded (a Reveal tick, Minimap page: NodeSweep.lua
-- sweeps it), the minimap is moved off the screen the same way, unshrunk:
-- its quest areas (the blue shapes) ignore its alpha, and on WoW Forever
-- nothing else hides them (tested). The sweep still reads it out there
-- (tested). Its rect is saved first, so hover still works over the empty spot.
function ns.ParkFullSize(entry)
	if not entry.parkedFullSize then
		entry.savedRect = { entry.frame:GetRect() }
		entry.savedEffectiveScale = entry.frame:GetEffectiveScale()
		entry.parkedFullSize = true
	elseif (entry.frame == Minimap and ns.MinimapSweepBusy and (ns.MinimapSweepBusy())) or not ns.ParkUndone(entry) then
		-- (The dot sweep has it under your pointer: it puts it back itself, NodeSweep.lua cursor.End.)
		return
	end
	-- (Again if laid out again or clamped again meanwhile.)
	ns.ParkShrunk(entry)
end

function ns.UnparkFullSize(entry)
	entry.parkedFullSize = nil
	ns.UnparkShrunk(entry)
end
end

-- keepAlpha: handed to another addon that fades it (ns.FrameYieldedTo): left
-- at the alpha it has, for that addon to fade on from. Put back to full, it
-- came up and faded out again once (run q9fc6, ForeverImmersion: Theirs).
local function RemoveFrame(frame, keepAlpha)
	for i, entry in ipairs(ns.managed) do
		if entry.frame == frame then
			if alphaHooked[frame] then
				alphaHooked[frame] = false
			end
			if castBars.entries[frame] then
				castBars.entries[frame] = false
			end
			if not keepAlpha then
				ns.SetFrameAlpha(frame, frame.cinematicFishingHidden and 0 or entry.baseAlpha or 1)
			end
			if entry.looseParts then FadeLooseParts(entry, 1) end
			-- (Let go mid-peek, Just the new one's faded buff pictures and its
			-- copies would stay till a reload: only the tick over a managed
			-- BuffFrame puts them back. Tested, 2026-11-16, WoW Forever.)
			if entry.name == "BuffFrame" and ns.ShowOnlyNewBuffs then ns.ShowOnlyNewBuffs(false) end
			ns.EntryClicksBack(entry)
			-- (Let go while faded full size, in a fight or kept up for the dots
			-- sweep: its icons and mask back too, or the map stays blank with
			-- only the arrow on it. Only SetEntryAlpha put them back before.)
			if frame == Minimap then
				ns.SetMinimapIconsHidden(false)
				ns.SetMinimapBlobsHidden(false)
			end
			if entry.shrunk and ns.ScaleBlocked(frame) then
				local scale = entry.savedScale or 1
				local waiter = ns.TimedFrame("Frames.lua")
				waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
				waiter:SetScript("OnEvent", function(self)
					self:UnregisterAllEvents()
					ns.FrameCall(frame, "SetScale", scale)
					ns.UnparkShrunk(entry)
				end)
			elseif entry.shrunk then
				ns.FrameCall(frame, "SetScale", entry.savedScale or 1)
				ns.UnparkShrunk(entry)
			elseif entry.parkedFullSize and ns.ScaleBlocked(frame) then
				-- (Parked off the screen full size, let go in a fight: back as
				-- it ends, as a shrunk one. It had no waiter, and its saved
				-- spot goes with the entry: off the screen till a reload.
				-- Audit 2026-11-22.)
				local waiter = ns.TimedFrame("Frames.lua")
				waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
				waiter:SetScript("OnEvent", function(self)
					self:UnregisterAllEvents()
					if entry.parkedFullSize then ns.UnparkFullSize(entry) end
				end)
			elseif entry.parkedFullSize then
				ns.UnparkFullSize(entry)
			end
			table.remove(ns.managed, i)
			ns.managedVersion = (ns.managedVersion or 0) + 1 -- (the hover probe's lists: ns.HoverProbe)
			entry.removed = true -- (for script hooks still holding it: see HookPartyScripts)
			-- (Its parts that ignored its alpha follow it again.)
			ns.NoteEntryAlpha(entry, nil)
			-- (Its parts a Hover group held hidden let go too: only the pass
			-- over managed frames let go of them, so a portrait held as the
			-- frame was let go stayed hidden till a reload. Audit 2026-11-22.)
			if entry.name and ns.HoldUnitParts then ns.HoldUnitParts(entry.name, false, false) end
			-- (The quest tracker's parts Just that quest had faded: only its tick put them back.)
			if entry.group == "quests" and ns.QuestFocusLetGo then ns.QuestFocusLetGo(entry) end
			ns.Reattach(frame)
			if entry.group == "raidmanager" then ns.Reattach(_G.CompactRaidFrameContainer) end
			seen[frame] = nil
			RecomputeNesting()
			if ns.EntryDrawn then ns.EntryDrawn(entry) end
			return true
		end
	end
	return false
end

-- The built-in group a frame name belongs to by pattern, if any.
local function AutoPatternGroup(name)
	-- (Not a frame a supported addon's row names: Naowh Forever's swing timer,
	-- NaowhForeverSwingTimer, has its own row, loaded and switched on or not.
	-- On ns: this file is near Lua's 200 locals.)
	local claimed = ns.addonRowNames
	if not claimed then
		claimed = {}
		for _, known in ipairs(ns.ADDON_FRAMES) do
			for _, rowName in ipairs(known.names or {}) do claimed[rowName] = true end
		end
		ns.addonRowNames = claimed
	end
	if claimed[name] then return nil end
	for pattern, group in pairs(AUTO_PATTERNS) do
		if name:find(pattern) then
			return group
		end
	end
end

-- Windows (settings, spellbook, popups) are never faded as extras: fading
-- one you're using leaves it invisible but still taking your clicks and keys.
-- Escape-closable and panel windows, ones the reveal lists know, and anything
-- drawn in the dialog strata or above (but an addon's frame in the dialog or
-- fullscreen strata needs more than that: FrameGuess.lua).
local WINDOW_STRATA = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }

local function IsWindow(frame, name)
	if ns.WINDOWS[name] or (UIPanelWindows and UIPanelWindows[name]) then
		return true
	end
	for _, special in ipairs(UISpecialFrames or {}) do
		if special == name then
			return true
		end
	end
	local strata = frame:GetFrameStrata()
	if (strata == "DIALOG" or strata == "FULLSCREEN") and name and ns.IsAddonDialogFrame(name) then
		return false
	end
	return WINDOW_STRATA[strata] or false
end
ns.IsWindow = IsWindow -- (the frame guesser: FrameGuess.lua)

-- The regular rescan (BuildManagedListStep, every few seconds) walks every child of UIParent
-- twice and the minimap's children and parts, and nearly every look finds a frame it already
-- has: 58% of the scan, one tick of up to 10 ms every 5 s (ownsync run qe33b, 2026-12-23).
-- A walk is made only when what it reads has moved since its last one: the count of children,
-- the frames we hold (ns.managedVersion), and the rows that decide what it adds (keys a and b
-- below), and every twelfth round (a minute) whatever. The whole scan (ns.BuildManagedList)
-- always walks. ns.perfOld.scanGate: every round, as before. Fix card
-- Tools/audits/2026-12-23-rescan-gate.md. (On ns: this file is at Lua's 200-local cap.)
ns.scanGate = { top = {}, addon = {}, minimap = {} }
function ns.ScanWalkDue(kind, a, b)
	if not ns.scanRound or (ns.perfOld and ns.perfOld.scanGate) then return true end
	local gate = ns.scanGate[kind]
	local version = ns.managedVersion or 0
	if gate.a == a and gate.b == b and gate.version == version and (gate.skips or 0) < 11 then
		gate.skips = (gate.skips or 0) + 1
		if ns.profiling then ns.ProfileCount("scan walk skipped: " .. kind) end
		return false
	end
	gate.a, gate.b, gate.version, gate.skips = a, b, version, 0
	if ns.profiling then ns.ProfileCount("scan walk made: " .. kind) end
	return true
end

local function ScanTopLevelFrames()
	-- (The look over every top-level frame is only for the game's damage
	-- meter and swing timer, found by name: neither page on, it's skipped.
	-- The added frames are found by their names below either way.)
	local anyAuto = false
	for _, group in pairs(AUTO_PATTERNS) do
		if GroupHandled(group) then anyAuto = true end
	end
	-- (UIParent's children into one kept list, no ~570-slot table a round: 8.2 KB, 0.87 ms in /cine debug
	-- perf partsplit q18bb, 2026-12-18. ns.perfOld.scanKids: a new table, as before. Fix card
	-- 2026-12-18-scan-top-list.md.)
	local kids, count = seen.none, 0
	if anyAuto and ns.ScanWalkDue("top", UIParent:GetNumChildren(), 1) then
		if ns.perfOld and ns.perfOld.scanKids then
			kids = { UIParent:GetChildren() }
			count = #kids
		else
			kids = ns.scanKidsTop
			if not kids then kids = {} ns.scanKidsTop = kids end
			count = ns.FillChildren(kids, UIParent:GetChildren())
		end
	end
	for i = 1, count do
		local frame = kids[i]
		if not seen[frame] and ns.Reachable(frame) then
			local name = ns.Name(frame)
			if name then
				local group = AutoPatternGroup(name)
				if group then
					AddFrame(frame, group)
				elseif ns.db.extraFrames[name] and not IsWindow(frame, name) then
					AddFrame(frame, "extra:" .. name)
				end
			end
		end
	end
	-- (On ns: this file is at Lua's 200-local cap. Name -> ns.managedVersion at its last held look.)
	local heldLookAt = ns.heldLookAt
	if not heldLookAt then heldLookAt = {} ns.heldLookAt = heldLookAt end
	for name in pairs(ns.db.extraFrames) do
		local frame = _G[name]
		if type(frame) == "table" and frame.GetFrameStrata and ns.Reachable(frame)
			and not IsWindow(frame, name) then
			-- (One holding a row's frames, found only once they're faded:
			-- EllesmereUI's full-screen EllesmereUIUnitFrames_Hider holds its
			-- unit frames, made after login's prune. Faded, it hid them
			-- whatever their rows said.)
			-- (Looked at again only when the managed list changed since its last
			-- look: the look walks every managed frame's parents, and it ran for
			-- every added frame on every scan round, 100 ms a round for a player
			-- with 386 managed frames, B79 2026-12-17.
			-- ns.perfOld.heldCheck: every round, as before.)
			local version = ns.managedVersion or 0
			if heldLookAt[name] == version and not (ns.perfOld and ns.perfOld.heldCheck) then
				AddFrame(frame, "extra:" .. name)
			elseif ns.HeldBuiltIn(frame) then
				-- (Said once: the frame's forgotten here, so this isn't met again.)
				ns.Print(ns.HeldRowMessage(name, ns.HeldBuiltIn(frame)))
				ns.ForgetExtraFrame(name)
				heldLookAt[name] = nil
				ns.Log("state", "dropped added frame " .. name .. ": it holds built-in frames")
			else
				AddFrame(frame, "extra:" .. name)
				heldLookAt[name] = ns.managedVersion or 0 -- (after its own add: the version it was found at)
			end
		end
	end
end

local function ScanAddonFrames()
	-- (UIParent's children, asked for once a call and walked by each row with a pattern or a match
	-- function in its own order: the first to claim a frame keeps it, as walking afresh for each did.
	-- Each fresh {...} was a ~570-slot table, ~9 KB, 4 of them 37.6 KB of the scan round's 57 KB
	-- (/cine debug perf partsplit qbb6f, 2026-12-18). Into one kept list, no table made.
	-- ns.perfOld.scanKids: a fresh table for each row, as before. Fix card 2026-12-18-scan-kids-list.md.)
	local kids, count
	local oldWay = ns.perfOld and ns.perfOld.scanKids
	-- (Which addons' walks are on, as one number: a row switched, an addon loaded, moves it.)
	-- (late: a row whose frame is there long before its match can tell, DBM's bars. The count of children
	-- says nothing then, so it is walked for every round until found once.)
	local sig, late = 0, false
	for i, known in ipairs(ns.ADDON_FRAMES) do
		if (known.match or known.patterns) and known.loaded and ns.IsAddonFramesOn(known.key) then
			sig = (sig * 31 + i) % 2147483647
			if known.late and not known.found then late = true end
		end
	end
	local walkDue = sig ~= 0 and (ns.ScanWalkDue("addon", UIParent:GetNumChildren(), sig) or late)
	if sig == 0 and ns.profiling then ns.ProfileCount("scan walk none: addon (no addon's walk is on)") end
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.loaded and ns.IsAddonFramesOn(known.key) then
			local group = "addon:" .. known.key
			for _, name in ipairs(known.names or {}) do
				AddFrame(_G[name], group)
			end
			if walkDue and (known.match or known.patterns) then
				if oldWay then
					kids = { UIParent:GetChildren() }
					count = #kids
				elseif not count then
					kids = ns.scanKidsAddon
					if not kids then kids = {} ns.scanKidsAddon = kids end
					count = ns.FillChildren(kids, UIParent:GetChildren())
				end
				for i = 1, count do
					local frame = kids[i]
					if not seen[frame] and ns.Reachable(frame) then
						local name, hidden = ns.Name(frame)
						if name then
							for _, pattern in ipairs(known.patterns or {}) do
								if name:find(pattern) then
									AddFrame(frame, group)
									break
								end
							end
						elseif not hidden and known.match and known.match(frame) then
							known.found = true
							AddFrame(frame, group)
						end
					end
				end
			end
		end
	end
end

-- Blizzard's PTR/beta Issue Reporter is built from unnamed frames, so it
-- can't be added by name. Find it through its global table, or failing that
-- by an unnamed top-level frame showing the text "Issue Reporter".
-- Forbidden frames error on almost any method call, so check this first.
local function IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and type(value.SetAlpha) == "function"
end

local function TopLevelAncestor(frame)
	while frame do
		local parent = frame:GetParent()
		if parent == UIParent then
			return frame
		elseif parent == nil then
			return nil
		end
		frame = parent
	end
end

-- The Issue Reporter's text is never in a frame this big. Unpacking a frame
-- with thousands of regions (EllesmereUI's unlock-mode tools) overflows the
-- Lua stack in the game's GetRegions: a client crash pcall can't catch.
local MAX_PARTS = 100
local COUNT_METHOD = { GetRegions = "GetNumRegions", GetChildren = "GetNumChildren" }

-- A frame's regions or children as a list, or nil when it's off limits:
-- a frame that isn't forbidden itself can still hold forbidden parts, and
-- then GetRegions/GetChildren error. Frames with too many parts are skipped.
local function ReadParts(frame, method)
	local countMethod = frame[COUNT_METHOD[method]]
	if type(countMethod) ~= "function" then
		return nil
	end
	local ok, count = pcall(countMethod, frame)
	if not ok or type(count) ~= "number" or count > MAX_PARTS then
		return nil
	end
	local parts = { pcall(frame[method], frame) }
	if not table.remove(parts, 1) then
		return nil
	end
	return parts
end

-- Hidden frames are skipped: a hidden reporter gets found by a later scan once
-- it shows, and addons build pages off-screen in hidden frames (EllesmereUI's
-- search index), which crash the client when read mid-build. IsShown and
-- GetText go through pcall: a frame can say it isn't forbidden and still
-- refuse tainted code (seen in a fight on WoW Forever: "calling 'IsShown' on
-- bad self (Attempt to access forbidden object from code tainted by an AddOn)").
local function HasIssueReporterText(frame, depth)
	if IsForbidden(frame) then
		return false
	end
	local okShown, shown = pcall(frame.IsShown, frame)
	if not okShown or not ns.Flag(shown) then
		return false
	end
	for _, region in ipairs(ReadParts(frame, "GetRegions") or {}) do
		if not IsForbidden(region) and region.GetText then
			local okText, text = pcall(region.GetText, region)
			if okText and type(text) == "string" and not (issecretvalue and issecretvalue(text))
				and text:find("Issue") and text:find("Reporter") then
				return true
			end
		end
	end
	if depth > 0 then
		for _, child in ipairs(ReadParts(frame, "GetChildren") or {}) do
			if HasIssueReporterText(child, depth - 1) then
				return true
			end
		end
	end
	return false
end

-- Whether the game's Issue Reporter can be here: it's Blizzard_PTRFeedback's,
-- which loads only on test clients (its .toc: OnlyBetaAndPTR). Not loaded:
-- nothing to find, so no walk of UIParent's children and their regions every
-- list round (~10 KB of garbage a round, every 5 s, 2026-12-04). Unknown (no
-- way to ask): looked for, as before. ns.perfOld.issueReporter: always.
function ns.IssueReporterPossible()
	if ns.perfOld and ns.perfOld.issueReporter then return true end
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
	if not IsLoaded then return true end
	local ok, loaded = pcall(IsLoaded, "Blizzard_PTRFeedback")
	return not ok or loaded ~= false and loaded ~= nil
end

local function FindIssueReporter()
	if not ns.IssueReporterPossible() then return end
	local reporter = _G.PTR_IssueReporter
	if type(reporter) == "table" then
		if IsFrame(reporter) then
			AddFrame(TopLevelAncestor(reporter), "issueReporter")
		end
		for _, value in pairs(reporter) do
			if IsFrame(value) and not IsForbidden(value) then
				AddFrame(TopLevelAncestor(value), "issueReporter")
			end
		end
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if not seen[frame] and not IsForbidden(frame) and not frame:GetName()
			and HasIssueReporterText(frame, 2) then
			AddFrame(frame, "issueReporter")
		end
	end
end

-- Action bar 1's art (the Standard Frames page's Action bar art row): the
-- end caps and the bar the buttons sit on, by name on older clients and by
-- parentKey on newer ones. The pieces are textures (which the fade's frame
-- code can't take), so a frame of ours over the bar stands in for them in
-- the fade, and its alpha is copied onto them. They ignore the bar's own
-- alpha, so they can stay up while its buttons fade, or the other way round.
local BAR_ART_NAMES = {
	"MainMenuBarLeftEndCap", "MainMenuBarRightEndCap", "MainMenuBarArtFrameBackground",
	"MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3",
}
local BAR_ART_KEYS = {
	MainMenuBarArtFrame = { "LeftEndCap", "RightEndCap" },
	MainMenuBar = { "EndCaps", "BorderArt" },
	MainActionBar = { "EndCaps", "BorderArt" },
}
local barArt, barArtSeen = {}, { off = false }
local artStandIn
-- (border: the band the buttons sit on, which round buttons take off: ns.SetBarBorderOff.)
local function AddBarArt(region, border)
	if type(region) ~= "table" or barArtSeen[region] or type(region.SetAlpha) ~= "function"
		or IsForbidden(region) then
		return
	end
	-- (A bar an addon took over is left alone, its art with it.)
	local bar = TopLevelAncestor(region)
	if bar and bar:GetName() and leftAlone[bar:GetName()] then
		return
	end
	barArtSeen[region] = true
	barArt[#barArt + 1] = { region = region, bar = bar and bar:GetName(), border = border }
	ns.DetachWhileFading(region, "barart")
	if not artStandIn then
		artStandIn = CreateFrame("Frame", nil, UIParent)
		artStandIn:SetAllPoints(bar or region)
		ns.TimedHook("Frames.lua", artStandIn, "SetAlpha", function(_, alpha)
			for _, art in ipairs(barArt) do
				art.region:SetAlpha(art.border and barArtSeen.off and 0 or alpha)
				-- (Its parts another addon detached follow it: the gryphons, FadeDetached.lua.)
				ns.SyncDetached(art.region, artStandIn)
			end
		end)
		ns.barArtStandIn = artStandIn -- (Tools/offline/gryphons.lua)
	end
	region:SetAlpha(border and barArtSeen.off and 0 or artStandIn:GetAlpha())
end

function ns.SetBarBorderOff(off)
	barArtSeen.off = off and true or false
	for _, art in ipairs(barArt) do
		if art.border then art.region:SetAlpha(off and 0 or artStandIn:GetAlpha()) end
	end
end

local function FindBarArt()
	-- (Its page off: the art left as the game has it.)
	if not GroupHandled("barart") then return end
	for _, name in ipairs(BAR_ART_NAMES) do
		AddBarArt(_G[name])
	end
	for barName, keys in pairs(BAR_ART_KEYS) do
		local bar = _G[barName]
		if type(bar) == "table" then
			for _, key in ipairs(keys) do
				AddBarArt(bar[key], key == "BorderArt")
			end
		end
	end
	if artStandIn then
		AddFrame(artStandIn, "barart")
	end
end

-- The minimap's header art (the Standard Frames page's Minimap header row):
-- the bar behind the zone's name above the minimap. WoW Forever's is the zone
-- button's StateTexture (and AddTexture, its hover glow); retail's BorderTop
-- and older clients' MinimapBorderTop are unverified. Textures, so a frame of
-- ours over the bar stands in for them in the fade, as for the action bar
-- art. They ignore the minimap's own fade, so the zone's name can float
-- without its bar, or the bar stay up while the map goes.
do
	local headerArt, headerSeen = {}, {}
	local headerStandIn

	-- Header art another addon sets the alpha of itself (Leatrix Plus's header
	-- opacity): left to it, never set back to full here.
	ns.headerArtLeftAlone = ns.headerArtLeftAlone or {}
	-- Header frames whose art goes with them, not with the header's row: an
	-- addon hides the whole button at rest (Leatrix Plus's Show header on
	-- hover), and art ignoring its alpha stayed on screen.
	ns.headerArtRides = ns.headerArtRides or {}
	local function AddHeaderArt(region, over)
		if type(region) ~= "table" or headerSeen[region] or type(region.SetAlpha) ~= "function"
			or IsForbidden(region) or ns.headerArtLeftAlone[region]
			or (next(ns.headerArtRides) and ns.headerArtRides[region:GetParent()]) then
			return
		end
		headerSeen[region] = true
		headerArt[#headerArt + 1] = region
		ns.DetachWhileFading(region, "minimapheader")
		if not headerStandIn then
			headerStandIn = CreateFrame("Frame", nil, UIParent)
			headerStandIn:SetAllPoints(over or region)
			ns.TimedHook("Frames.lua", headerStandIn, "SetAlpha", function(_, alpha)
				for _, art in ipairs(headerArt) do
					if not ns.headerArtLeftAlone[art] then art:SetAlpha(alpha) end
				end
			end)
		end
		region:SetAlpha(headerStandIn:GetAlpha())
	end

	-- The coordinates text among a frame's regions (passed as GetRegions'
	-- values), or nil: a FontString reading like "41.5, 39.3".
	local function RegionText(region)
		return region:GetObjectType() == "FontString" and region:GetText()
	end
	local function CoordsRegion(...)
		for i = 1, select("#", ...) do
			local region = select(i, ...)
			local okText, text = pcall(RegionText, region)
			if okText and type(text) == "string" and not (issecretvalue and issecretvalue(text))
				and text:find("^%s*%d+%.?%d*%s*,%s*%d+%.?%d*%s*$") then
				return region
			end
		end
	end

	-- LibDBIcon's buttons shown only while you hover the minimap (its
	-- ShowOnEnter, Leatrix Plus's Hide addon buttons among others) fade out
	-- 1 s after you leave by an alpha animation of their own (0.2 s). Drawn
	-- over the fade's alpha, it brought the icon back to full in the middle of
	-- the map's fade and ended it late (lag and flicker, 2026-11-12). It's
	-- stopped as it starts, and the button set to 0 at its end time instead:
	-- its own alpha, which the fade multiplies (the buttons are hooked).
	-- Hovering again (the animation's Stop, then alpha 1) cancels that.
	local iconFadeTurn = setmetatable({}, { __mode = "k" })
	local function TameIconFade(button)
		local anim = button.fadeOut
		if iconFadeTurn[button] or type(anim) ~= "table" or type(anim.Play) ~= "function" then return end
		iconFadeTurn[button] = 0
		ns.TimedHook("Frames.lua", anim, "Stop", function() iconFadeTurn[button] = iconFadeTurn[button] + 1 end)
		ns.TimedHook("Frames.lua", anim, "Play", function(self)
			self:Stop()
			local turn = iconFadeTurn[button]
			ns.TimedAfter("Frames.lua", 1.2, function()
				if iconFadeTurn[button] == turn and button.showOnMouseover then button:SetAlpha(0) end
			end)
		end)
	end

	-- An addon's button on the minimap's edge: LibDBIcon's (LibDBIcon10_<addon>)
	-- or one an addon made itself, as Journey Tracker, Panorama and MSBT do
	-- (missed till 2026-11-25: they stayed up with the Addon buttons row
	-- hidden). That's a named Button the game's taint record says an addon
	-- made, so never the game's own. Not ours (its own line, gathered or not),
	-- and not a pin: GatherMate's GatherMatePin<n> are named Buttons on the
	-- map too; unnamed buttons can't be told from pins at all. (Asked once per
	-- frame: the map's children include every pin an addon put on it.)
	-- (Audit 2026-11-25: nor a pooled pin, a name ending in its number, as
	-- Questie's QuestieFrame<n>: Questie's quest icons faded with the Addon
	-- buttons row. A name ending Button<n> still says it's a button. Nor a pin
	-- a HereBeDragons copy keeps on the minimap, by whatever name: IsMapPin.
	-- No real button's name ends in a number, the installed addons' read
	-- 2026-11-25. Only a "no" is kept: a button's pin record is asked again,
	-- it can be made a pin later.)
	local PIN_LIBS = { "HereBeDragons-Pins-2.0", "HereBeDragonsQuestie-Pins-2.0" }
	local function InPins(lib, frame)
		local pins = type(lib) == "table" and rawget(lib, "minimapPins")
		return type(pins) == "table" and rawget(pins, frame) ~= nil
	end
	local function IsMapPin(frame)
		local libStub = _G.LibStub
		if libStub then
			for _, major in ipairs(PIN_LIBS) do
				local ok, lib = pcall(libStub, major, true)
				if ok and InPins(lib, frame) then return true end
			end
		end
		-- (Newer Questie keeps its copy as its own module, no LibStub name:
		-- Support/QuestieMinimap.lua.)
		local loader = _G.QuestieLoader
		local modules = type(loader) == "table" and rawget(loader, "_modules")
		return type(modules) == "table" and InPins(rawget(modules, "HBDPins"), frame)
	end
	local addonButtonVerdict = setmetatable({}, { __mode = "k" })
	local function IsAddonMapButton(frame)
		local verdict = addonButtonVerdict[frame]
		if verdict ~= nil then return verdict end
		verdict = false
		local ok, name = pcall(frame.GetName, frame)
		if ok and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
			if name:find("^LibDBIcon10_") then
				verdict = true
			elseif name ~= "CinematicMinimapButton" and not name:find("Pins?%d*$")
				and not (name:find("%d$") and not name:find("Button%d+$"))
				and type(issecurevariable) == "function" and not IsForbidden(frame) then
				local okKind, kind = pcall(frame.GetObjectType, frame)
				local okSecure, secure = pcall(issecurevariable, name)
				verdict = okKind and kind == "Button" and okSecure and secure == false
				if verdict and IsMapPin(frame) then verdict = false end
			end
		end
		if not verdict then addonButtonVerdict[frame] = verdict end
		return verdict
	end
	ns.IsAddonMapButton = IsAddonMapButton

	local HEADER_GROUPS = { "minimapheader", "minimapzone", "minimaptracking", "minimapdial", "minimapaddons",
		"minimapcoords", "minimapmail" }
	local coordsFound -- (the coordinates' frame once found: not looked for again while it's faded)
	function ns.FindMinimapHeader()
		-- (None of the minimap's parts handled, its page off: nothing to find.)
		local any, bits = false, 0
		for i, group in ipairs(HEADER_GROUPS) do
			if GroupHandled(group) then any = true bits = bits + 2 ^ i end
		end
		if not any then return end
		local cluster = type(_G.MinimapCluster) == "table" and _G.MinimapCluster or nil
		-- An addon that hides the cluster for good (EllesmereUI's minimap
		-- keeps it at alpha 0): its parts are left in it, or ignoring its
		-- alpha would bring them back.
		if leftAlone.MinimapCluster then
			cluster = nil
		end
		-- (The whole look, children of the minimap and the cluster included, only when the count of
		-- either moved or a row that decides what it adds did: see ns.ScanWalkDue.)
		bits = bits + (leftAlone.MinimapCluster and 256 or 0) + (leftAlone.Minimap and 512 or 0)
		local mapKids = type(Minimap) == "table" and Minimap.GetNumChildren and Minimap:GetNumChildren() or 0
		local clusterKids = type(_G.MinimapCluster) == "table" and _G.MinimapCluster.GetNumChildren
			and _G.MinimapCluster:GetNumChildren() or 0
		if not ns.ScanWalkDue("minimap", mapKids * 65536 + clusterKids, bits) then return end
		local bar = (cluster and cluster.ZoneTextButton) or (not leftAlone.MinimapCluster and _G.MinimapZoneTextButton)
		if type(bar) == "table" then
			AddHeaderArt(bar.StateTexture, bar)
			AddHeaderArt(bar.AddTexture, bar)
		end
		AddHeaderArt(cluster and cluster.BorderTop)
		AddHeaderArt(_G.MinimapBorderTop)
		-- (The dark square behind the tracking button, Forever's atlas
		-- UI-HUD-Minimap-Button, and the one behind the calendar are not header
		-- art: they fade with their button's row. On the header's row, a hidden
		-- button left its empty square on screen, a player 2026-12-19.)
		local tracking = cluster and cluster.Tracking
		if type(tracking) == "table" then
			AddFrame(tracking, "minimaptracking")
		end
		-- The zone's name: its button, whose bar art ignores its fade (above).
		AddFrame(bar, "minimapzone")
		AddFrame(cluster and cluster.DielFrame, "minimapdial")
		-- The unread mail icon: retail's sits in the cluster's IndicatorFrame,
		-- older clients' is MiniMapMailFrame. (Left in the cluster when an
		-- addon hides it for good, as above.)
		if not leftAlone.MinimapCluster then
			local indicators = cluster and cluster.IndicatorFrame
			AddFrame(type(indicators) == "table" and indicators.MailFrame or nil, "minimapmail")
			AddFrame(cluster and cluster.MailFrame, "minimapmail")
			AddFrame(_G.MiniMapMailFrame, "minimapmail")
		end
		-- Our button, unless an addon gathering minimap buttons took it: then it
		-- shows in that addon's popout, so it's not faded with the map.
		local ours = _G.CinematicMinimapButton
		if ours and ns.MinimapButtonGathered() then
			RemoveFrame(ours)
		else
			AddFrame(ours, "minimapaddons")
		end
		-- Addons' buttons on the minimap (IsAddonMapButton: LibDBIcon's and
		-- hand-made ones). One an addon gathering minimap buttons took after we
		-- found it (no longer the map's child) is let go: it shows in that
		-- addon's bar, which must never fade a button of its own.
		local gathered
		for _, entry in ipairs(ns.managed) do
			local frame = entry.frame
			if entry.group == "minimapaddons" and frame ~= ours and IsAddonMapButton(frame)
				and type(Minimap) == "table" and frame:GetParent() ~= Minimap then
				gathered = gathered or {}
				gathered[#gathered + 1] = frame
			end
		end
		if gathered then
			for _, frame in ipairs(gathered) do RemoveFrame(frame) end
		end
		if type(Minimap) == "table" and Minimap.GetChildren and not leftAlone.Minimap and GroupHandled("minimapaddons") then
			for _, child in ipairs({ Minimap:GetChildren() }) do
				if not seen[child] and IsAddonMapButton(child) then
					-- (Its own alpha followed, hooked: shown only on hover, it's 0 or 1.)
					TameIconFade(child)
					ownAlphaFrames[child], hookedFrames[child] = true, true
					AddFrame(child, "minimapaddons")
				end
			end
		end
		-- The coordinates: a text reading like "41.5, 39.3" in the cluster or
		-- on the map (its frame, unless it sits on one of those directly).
		-- (No tables or closures per frame: the minimap's children include every
		-- pin an addon put on it, Questie's hundreds of quest icons among them,
		-- and this runs on every scan.)
		local function FindCoords(frame, depth)
			if type(frame) ~= "table" or not frame.GetRegions or IsForbidden(frame) then return end
			local region = CoordsRegion(frame:GetRegions())
			if region then
				coordsFound = (frame ~= cluster and frame ~= Minimap) and frame or region
				AddFrame(coordsFound, "minimapcoords")
				return
			end
			if depth > 0 then
				for _, child in ipairs({ frame:GetChildren() }) do
					-- (Not the map's addon buttons.)
					if not IsAddonMapButton(child) then
						FindCoords(child, depth - 1)
					end
				end
			end
		end
		-- (Found and still faded with it: not looked for again. The look goes
		-- over every pin an addon put on the map.)
		local lookForCoords = GroupHandled("minimapcoords") and not (coordsFound and seen[coordsFound])
		if cluster and lookForCoords then FindCoords(cluster, 2) end
		if type(Minimap) == "table" and not leftAlone.Minimap and lookForCoords then FindCoords(Minimap, 1) end
		if headerStandIn then
			AddFrame(headerStandIn, "minimapheader")
		end
	end
end

-- Saved extras that are really built-in frames (added before /cine add
-- checked for that) would show in the extras list, where Stop would break the
-- built-in fade. Drop them.
function ns.PruneBuiltInExtras()
	ns.RowsFromHolders() -- (first: what's dropped below may hold a new addon row's frames)
	for _, names in pairs(FRAME_GROUPS) do
		for _, name in ipairs(names) do
			ns.db.extraFrames[name] = nil
		end
	end
	-- And ones holding built-in frames (the game's PartyFrame, holding the
	-- party member frames): faded, they hid those whatever their rows said.
	for name in pairs(ns.db.extraFrames) do
		local frame = _G[name]
		local held = IsFrame(frame) and ns.HeldBuiltIn(frame)
		if held then
			-- (Once, at login: it says which row to use, B92. A Hover Group holding it
			-- keeps the stale member, as before; no setting is changed.)
			ns.Print(ns.HeldRowMessage(name, held))
			ns.ForgetExtraFrame(name)
			ns.Log("state", "dropped added frame " .. name .. ": it holds built-in frames")
		end
	end
end

-- A built-in frame (a HUD row's) inside holder, not holder itself:
-- its managed entry if faded now, else true; nil if none. Adding holder
-- would fade it too, whatever its row says. (Inside: within this function,
-- the file being near Lua's 200-local cap.)
function ns.HeldBuiltIn(holder)
	-- Whether frame is holder or inside it (its parents, up to the top).
	local function Inside(frame)
		local depth = 0
		while frame and depth < 30 do
			if frame == holder then return true end
			if IsForbidden(frame) then return false end
			frame = frame:GetParent()
			depth = depth + 1
		end
		return false
	end
	for _, entry in ipairs(ns.managed) do
		if entry.frame ~= holder and not entry.group:find("^extra:") and Inside(entry.frame) then
			return entry
		end
	end
	for _, names in pairs(FRAME_GROUPS) do
		for _, name in ipairs(names) do
			local frame = _G[name]
			if IsFrame(frame) and frame ~= holder and Inside(frame) then
				return true
			end
		end
	end
end

-- What to tell a player whose pick holds a row's frames (held: what
-- ns.HeldBuiltIn said), by /cine add and the Find frames tab's Load: the row
-- by name when it's known. (Load said only "a row": a player with
-- Chattynator, whose windows hold the game's chat buttons, couldn't tell
-- which, 2026-12-11.)
-- (The place it names: ns.RowWhere's, the row's own icon in the Interface hub and
-- the exact /cine find id. B45, 2026-12-16: it said "on the HUD page", and no icon
-- has that name since the HUD's sections became icons of their own, 2026-11-16.)
-- The row a frame's holder fades with (the Hover Groups picker adds it in the
-- frame's place), or nil when the frame holds no row's frames. Once per click.
function ns.HeldMemberRow(name)
	local frame = rawget(_G, name)
	local held = type(frame) == "table" and frame.GetObjectType and ns.HeldBuiltIn(frame)
	return type(held) == "table" and ns.HoverRowFor(held) or nil
end
function ns.HeldRowMessage(name, held)
	local key = type(held) == "table" and ns.HoverRowFor and ns.HoverRowFor(held)
	return ns.RowMessage(name, key)
end

-- (Only the entries that set their own alpha, kept as a short list: with
-- EllesmereUI this ran every frame over every managed entry, ~all of them
-- skipped. Made again when the managed list is another table, grew or shrank,
-- or ns.managedVersion moved. ownAlpha is set once, in AddFrame.)
local SyncAllOwnAlpha
do
local own = { list = {}, fast = {}, of = nil, count = -1, version = -1, filter = false }
function SyncAllOwnAlpha()
	local managed = ns.managed
	if not ns.alphaWatch then
		local list = own.list
		local filter = ns.syncFilter
		if own.of ~= managed or own.count ~= #managed or own.version ~= ns.managedVersion or own.filter ~= filter then
			wipe(list)
			wipe(own.fast)
			for _, entry in ipairs(managed) do
				if entry.ownAlpha then
					list[#list + 1] = entry
					if filter and filter(entry) then own.fast[#own.fast + 1] = entry end
				end
			end
			own.of, own.count, own.version, own.filter = managed, #managed, ns.managedVersion, filter
		end
		-- (The every-frame check, with an addon that names the frames it sets the alpha of
		-- (ns.syncFilter, Support/EllesmereUI.lua) and no other that wants them all
		-- (ns.syncAllFrames, FlareUI): just those. The rest are followed by their hooks, and by the
		-- frames pass at its pace as without the addon; its own callbacks still walk them all.
		-- ns.perfOld.syncAll: all of them every frame, as before. Fix card
		-- Tools/audits/2026-12-23-every-frame-own-alpha-subset.md.)
		if ns.syncFromFrame and filter and not ns.syncAllFrames and not (ns.perfOld and ns.perfOld.syncAll) then
			list = own.fast
		end
		if ns.profiling then
			ns.ProfileCount("own sync runs (" .. (ns.syncFromFrame and "every-frame check" or "callback") .. ")")
			ns.ProfileCount("own sync: frames on its list, per run", #list)
		end
		for i = 1, #list do
			local entry = list[i]
			if entry.ownAlpha then SyncOwnAlpha(entry) end
		end
		return
	end
	for _, entry in ipairs(managed) do
		if entry.ownAlpha then
			SyncOwnAlpha(entry)
		elseif ns.alphaWatch and entry.applied then
			-- (/cine debug alpha: the rest are only reported, to find a frame
			-- that should count as setting its own.)
			local alpha = entry.frame:GetAlpha()
			if (issecretvalue and issecretvalue(alpha)) or math.abs(alpha - entry.applied) > ALPHA_SLACK then
				ReportOwnAlpha(entry, alpha, "not followed")
			end
		end
	end
end
end

-- Every frame, not just on the update tick, when a supported addon asks
-- (ns.syncEveryFrame): a frame it sets the alpha of would otherwise show at
-- it for several frames until the next tick at a high frame rate. Otherwise
-- the tick does (see UpdateFrames).
ns.SyncOwnAlphas = SyncAllOwnAlpha

-- Supported addons' own searches for their frames (Support/), run with each scan.
local scanners = {}

-- Safe to call repeatedly: frames already managed are skipped, and frames
-- created after login get picked up on a later call.
function ns.BuildManagedList()
	ns.scanRound = nil -- (the whole scan: every walk, whatever ns.ScanWalkDue says)
	for group, names in pairs(FRAME_GROUPS) do
		for _, name in ipairs(names) do
			AddFrame(_G[name], group)
		end
	end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		-- The input box sits on UIParent, not in its chat frame, so it's
		-- faded on its own (it sets its own alpha too: see AddFrame).
		AddFrame(_G["ChatFrame" .. i], "chat")
		AddFrame(_G["ChatFrame" .. i .. "EditBox"], "chat")
		-- Its tab: docked, it's inside the dock bar and goes with it (nested);
		-- a window of its own has its tab on UIParent, faded with the chat.
		AddFrame(_G["ChatFrame" .. i .. "Tab"], "chat")
	end
	for _, scan in ipairs(scanners) do
		scan()
	end
	ScanTopLevelFrames()
	ScanAddonFrames()
	FindIssueReporter()
	FindBarArt()
	ns.FindMinimapHeader()
	AddFrame(type(_G.BuffFrame) == "table" and _G.BuffFrame.CollapseAndExpandButton or nil, "buffcollapse")
	ns.StartTotemTimers()
	RecomputeNesting()
	ns.RefreshDetached() -- (a page switched on or off)
end

-- The same scan a piece at a time, for the regular one every few seconds
-- (Core.lua): one piece each call, so no one frame takes the whole scan (it
-- took 2-4 ms in one go). Gives true once the round's done. The parents check
-- (RecomputeNesting, a walk up every frame's parents) runs at the end only
-- if the round found new frames, or every few rounds in case one was moved.
-- ns.BuildManagedList stays whole, for the times it's wanted at once.
do
	local step, countBefore, rounds = 0, 0, 0
	local NESTING_EVERY = 6 -- rounds
	local part -- (this step's part, for /cine debug cpu's counts below)
	local StepOnce
	-- (Profiling: a step over 5 ms is counted by its part, so a slow one's
	-- named; the profile only had the scan's worst, 61 ms, 2026-11-21.)
	-- (The part the last step ran: Dev/PerfTest.lua step 14 weighs each.)
	function ns.BuildManagedListPart() return part end
	-- (Profiling: the time each part takes in the game, by name, for the run 7 question
	-- "which part of the scan is the slow one": "scan part us: <part>" is its total in
	-- microseconds, "scan part runs: <part>" how many times it ran. Names cached.)
	local usName, runsName = {}, {}
	function ns.BuildManagedListStep()
		ns.scanRound = true -- (a stepped round: ns.ScanWalkDue may skip a walk)
		if not ns.profiling then
			local finished = StepOnce()
			ns.scanRound = nil
			return finished
		end
		local started = debugprofilestop()
		local done = StepOnce()
		ns.scanRound = nil
		local ms = debugprofilestop() - started
		if ns.ProfileCount then
			local key = part or "?"
			local us = usName[key]
			if not us then
				us, runsName[key] = "scan part us: " .. key, "scan part runs: " .. key
				usName[key] = us
			end
			ns.ProfileCount(us, math.floor(ms * 1000 + 0.5))
			ns.ProfileCount(runsName[key])
		end
		if ms > 5 and ns.ProfileCount then
			ns.ProfileCount(("scan step over 5 ms: %s (%d managed), worst %.0f ms"):format(part or "?", #ns.managed,
				math.floor(ms / 5) * 5))
		end
		return done
	end
	function StepOnce()
		step = step + 1
		part = "named frames"
		if step == 1 then
			countBefore = #ns.managed
			for group, names in pairs(FRAME_GROUPS) do
				for _, name in ipairs(names) do
					AddFrame(_G[name], group)
				end
			end
			for i = 1, (NUM_CHAT_WINDOWS or 10) do
				AddFrame(_G["ChatFrame" .. i], "chat")
				AddFrame(_G["ChatFrame" .. i .. "EditBox"], "chat")
				AddFrame(_G["ChatFrame" .. i .. "Tab"], "chat")
			end
			return false
		end
		local k = step - 1
		if k <= #scanners then
			part = "scanner " .. k
			scanners[k]()
			return false
		end
		k = k - #scanners
		if k == 1 then
			part = "top level frames"
			ScanTopLevelFrames()
		elseif k == 2 then
			part = "addon frames"
			ScanAddonFrames()
		elseif k == 3 then
			part = "issue reporter, bar art, detached"
			FindIssueReporter()
			FindBarArt()
			ns.StartTotemTimers()
			ns.RefreshDetached()
		elseif k == 4 then
			part = "minimap header"
			ns.FindMinimapHeader()
		else
			part = "buff collapse"
			AddFrame(type(_G.BuffFrame) == "table" and _G.BuffFrame.CollapseAndExpandButton or nil, "buffcollapse")
			rounds = rounds + 1
			if #ns.managed ~= countBefore or rounds >= NESTING_EVERY then
				part = "parents check (RecomputeNesting)"
				rounds = 0
				RecomputeNesting()
			end
			step = 0
			return true
		end
		return false
	end
end

-- Switching a supported addon off puts its frames back at once;
-- switching it on fades them from the next scan.
function ns.SetAddonFramesOn(key, on)
	ns.db.addonFrames[key] = on
	if on then
		ns.BuildManagedList()
		return
	end
	ns.RemoveGroupFrames("addon:" .. key)
end

-- Every frame faded in the group put back.
function ns.RemoveGroupFrames(group)
	for i = #ns.managed, 1, -1 do
		local entry = ns.managed[i]
		if entry.group == group then
			RemoveFrame(entry.frame)
		end
	end
end

-- The minimap's player arrow and icons ignore alpha, and hiding the minimap
-- leaves its map image blank once it's shown again. So once fully faded it's
-- shrunk to almost nothing instead (icons shrink with it), and its size is put
-- back as soon as it starts to fade in. Its on-screen rect is saved first so
-- hover still works over the empty spot.
local SHRUNK_SCALE = 0.01
ns.SHRUNK_SCALE = SHRUNK_SCALE
-- Once shrunk, stay shrunk (at alpha 0) for a minimum time, so fading out and
-- hovering straight back doesn't shrink and unshrink in quick succession.
local MIN_SHRUNK_TIME = 0.5

local function ShrinkEntry(entry)
	local frame = entry.frame
	entry.savedScale = frame:GetScale()
	-- (Shrunk again while still parked: it only had its size put back, so its
	-- saved place and rect still stand.)
	local parked = entry.savedPoints and ns.IsParked(entry)
	if not parked then
		entry.savedRect = { frame:GetRect() }
		entry.savedEffectiveScale = frame:GetEffectiveScale()
	end
	-- (/cine debug nodes park: kept full size off the screen instead, to see
	-- whether the game keeps adding tracking dots to it there.)
	ns.FrameCall(frame, "SetScale", ns.parkMinimapFullSize and frame == Minimap and entry.savedScale or SHRUNK_SCALE)
	if not parked then
		ns.ParkShrunk(entry)
	end
	entry.parkedFullSize = nil -- (parked full size before: now shrunk there)
	entry.shrunk = true
	entry.shrunkAt = GetTime()
end

-- Run once the minimap has its size back (see ns.OnMinimapRestored): an addon
-- laying it out while shrunk can leave its parts out of place.
local restoredHandlers = {}

-- Indoors (buildings, caves, Ironforge) the game stops updating the minimap's
-- indoor map while it's hidden (shrunk, or at any alpha below full), so after
-- walking around it comes back blank, black or half drawn. Outdoors it keeps
-- up. A zoom step and back on the next frame makes it draw the map again with
-- no visible flicker, but only once it's fully shown: so each time it grows
-- back indoors, that's done at the end of its fade-in. (Or the minimap can
-- stay up indoors: minimapIndoors, Minimap page.)
local minimapNeedsRedraw = false
-- (How many shows found a drawn map / the world map on Forever: for
-- /cine debug minimapdrawn.)
ns.minimapRedrawStats = { drawn = 0, world = 0 }

-- Where the map can come back stale: wherever the minimap shows a drawn map
-- (caves, buildings, and on WoW Forever cities like Stormwind, which it draws
-- like a cave though IsIndoors() says outdoors; user, 2026-11-18). No call
-- tells a drawn map from the plain world one, so on Forever every show is a
-- candidate, and RedrawMinimapWhenShown's zoom step itself tells which zoom
-- CVar moved: only a drawn map gets the redraw. Elsewhere indoors only.
function ns.MinimapMayGoStale()
	if not ns.isRetail and not ns.isClassicEra then return true end
	return IsIndoors and ns.Flag(IsIndoors()) or false
end

-- (Any time it's hidden or faded indoors counts, not just a shrink: after a
-- /reload in a city building it came back half drawn, 2026-11-11, faded from
-- the loading screen on without ever being shrunk.)
local function RedrawMinimapWhenShown()
	-- (/cine debug minimapdrawn's hide step: the map shot as it comes back,
	-- before any redraw.)
	if ns.devHoldMinimapRedraw then return end
	if not ns.Flag(Minimap:IsVisible()) or Minimap:GetEffectiveAlpha() < 0.99 then
		if not minimapNeedsRedraw and Minimap.GetZoomLevels and ns.MinimapMayGoStale() then
			minimapNeedsRedraw = true
		end
		return
	end
	if not minimapNeedsRedraw then
		return
	end
	minimapNeedsRedraw = false
	ns.RedrawMinimapNow()
end

-- The redraw itself (a zoom step and back), also for /cine debug
-- minimapdrawn, which runs it at each place it logs.
function ns.RedrawMinimapNow()
	local zoom = Minimap:GetZoom()
	local other = zoom > 0 and zoom - 1 or zoom + 1
	if other > Minimap:GetZoomLevels() - 1 then
		return
	end
	-- (Forever: where the map is drawn (Trade District outdoors, an inn) the
	-- zoom step writes minimapInsideZoom; on the world map, minimapZoom. The
	-- only sign the game gives, rule forever.minimap.inside-zoom-cvar. World
	-- map: the zoom goes back in this same frame, nothing drawn between, so
	-- no redraw.)
	local forever = not ns.isRetail and not ns.isClassicEra
	local outdoorBefore = forever and GetCVar("minimapZoom")
	Minimap:SetZoom(other)
	if forever then
		local stats = ns.minimapRedrawStats
		if GetCVar("minimapZoom") ~= outdoorBefore then
			Minimap:SetZoom(zoom)
			stats.world = stats.world + 1
			return
		end
		stats.drawn = stats.drawn + 1
	end
	ns.TimedAfter("Frames.lua", 0, function()
		if Minimap:GetZoom() == other then -- (unless you zoomed meanwhile)
			Minimap:SetZoom(zoom)
		end
	end)
end

local function UnshrinkEntry(entry)
	ns.FrameCall(entry.frame, "SetScale", entry.savedScale or 1)
	ns.UnparkShrunk(entry)
	entry.shrunk = false
	if entry.frame == Minimap and Minimap.GetZoomLevels and ns.MinimapMayGoStale() then
		minimapNeedsRedraw = true
	end
	for _, handler in ipairs(restoredHandlers) do
		pcall(handler)
	end
end

-- Every faded frame all the way out (for a layout change to wait for).
function ns.AllFaded()
	for _, entry in ipairs(ns.managed) do
		if (entry.alpha or 1) > 0 then return false end
	end
	return true
end

-- For the log: the frames not faded right out, with their alpha. (Not the
-- ones hidden anyway: a secret answer counts as shown.)
function ns.NotFadedList()
	local function Unseen(frame)
		local ok, unseen = pcall(function() return frame:IsVisible() == false end)
		return ok and unseen
	end
	local list = {}
	for _, entry in ipairs(ns.managed) do
		local alpha = entry.alpha or 1
		if alpha > 0 and not (entry.frame and Unseen(entry.frame)) then
			list[#list + 1] = ("%s %.2f"):format(entry.name or entry.group or "?", alpha)
		end
	end
	return #list > 0 and table.concat(list, ", ") or "none"
end

-- Every shrunk frame back at full size in its place (still faded), for a
-- moment: an Edit Mode layout switch then lays out the frames themselves,
-- not their parked, shrunk copies (whose old size and place would come back
-- when shown: an XP bar keeping its old width). The faded ones shrink again
-- a second later, from where the layout put them.
function ns.UnshrinkForLayout()
	ns.noShrinkUntil = GetTime() + 1
	for _, entry in ipairs(ns.managed) do
		if entry.shrunk and not ns.ScaleBlocked(entry.frame) then UnshrinkEntry(entry) end
	end
end

-- A hidden frame still took clicks, so the camera couldn't be turned over it,
-- and nothing showed why (an action bar, then the quest tracker with its
-- Mouseover group off). Its frames stop taking clicks while it's at 0 or
-- fading up, and only clicks: they still notice the mouse, and hovering is
-- worked out from where the cursor is anyway, so the mouse brings it up as
-- before (and a frame that has arrived takes its clicks again). Not in fights:
-- the buttons are protected, so they get their clicks back as one starts, or
-- they couldn't be clicked in it. Not in Edit Mode either, where bars are
-- dragged. (entry.clicksOff: the frames turned off, to put back.)
do -- (a block: this file is at Lua's 200-local cap)
-- (Every faded frame since 2026-12-17, not only the bars: hidden, or on its
-- way up, it takes no clicks, and the camera, the world and what's under it
-- get them. Left out: what has no clicks of its own (our stand-ins for the
-- personal resource display, the world marker, the aiming dot), the minimap
-- (hundreds of pins and nodes under it, its own sweep, NodeSweep.lua), and
-- the raid tiles, which fade by their parts, not their frame.)
local CLICK_SKIP = {
	prd = true, prdpower = true, prdmana = true, waypoint = true, gamepadreticle = true,
	minimap = true, minimapheader = true,
}
-- Each bar's frames that take clicks are found once (entry.clicksKnown, a
-- walk of the bar and all below it) and kept: a fight's start gives them
-- their clicks back, its end takes them off again from the kept list. It
-- walked every bar again at each fight's end: 5.8 ms and 270 KB in one
-- frame (18 bars, 180 frames, /cine debug perf clickswalk 2026-12-03).
-- Walked again after an Edit Mode layout change, or when the bar's own
-- child count changed (a button made later: GetNumChildren, nothing made;
-- not a time, which every fight longer than it outlasted, walking again at
-- its end); at most CLICKS_WALKS frames walked a frame, the rest on the next
-- passes (a bar keeping its clicks a moment longer, faded).
local CLICKS_WALKS = 6 -- (was 2 for the bars; every group now: 46 of 58 walked in 15 s, q5e10)
local clicksLayout = 0 -- (bumped by an Edit Mode layout change: every kept list walked again)
local walkFrame, walksThisFrame = -1, 0
local childLists = {} -- [depth] = a kept list of that depth's children (no table a frame)

local function FindClicks(frame, list, depth)
	if not ns.Reachable(frame) then return end
	if ns.Flag(frame:IsMouseClickEnabled()) then list[#list + 1] = frame end
	-- (2026-12-17, scrolling the main menu: "attempt to call a nil value" here,
	-- twice. Not yet known which call was nil, so a frame with no GetChildren
	-- is skipped and named once in the log, to find what it is.)
	if type(frame.GetChildren) ~= "function" then
		if not ns.clicksNoChildrenSeen then
			-- (Kept as the text, for the click-through test's log: type, name, parent's name.)
			local parent = frame.GetParent and frame:GetParent()
			ns.clicksNoChildrenSeen = ("%s %s (parent %s, depth %d)"):format(
				tostring(frame.GetObjectType and frame:GetObjectType()), tostring(frame.GetName and frame:GetName()),
				tostring(parent and parent.GetName and parent:GetName()), depth)
			ns.Log("clicks", "FindClicks: no GetChildren on " .. ns.clicksNoChildrenSeen)
		end
		return
	end
	local children = childLists[depth]
	if not children then
		children = {}
		childLists[depth] = children
	end
	for i = 1, ns.FillChildren(children, frame:GetChildren()) do
		FindClicks(children[i], list, depth + 1)
	end
end

function ns.EntryClicksBack(entry)
	local list = entry.clicksOff
	if not list then return end
	if InCombatLockdown() then
		-- (The fight's lockdown already on, the event came after it: a frame the
		-- game lets us change still gets its clicks back; a protected one can't be,
		-- and stays in the list to be given back after the fight, said once in the
		-- log. Only when locked: IsProtected costs nothing otherwise.)
		local stuck = 0
		for i = 1, #list do
			local frame = list[i]
			if ns.Reachable(frame) then
				if frame.IsProtected and frame:IsProtected() then
					stuck = stuck + 1
					list[stuck] = frame
				else
					frame:SetMouseClickEnabled(true)
				end
			end
		end
		for i = #list, stuck + 1, -1 do list[i] = nil end
		if stuck == 0 then
			entry.clicksOff = nil
		else
			-- (The ones given back above are off again after the fight: forget the
			-- child count so the next pass gives all back and walks again.)
			entry.clicksChildren = nil
		end
		if stuck > 0 and not ns.clicksStuckSeen then
			ns.clicksStuckSeen = ("%d frames of %s (%s) stay off for the fight"):format(stuck, tostring(entry.group), tostring(entry.name))
			ns.Log("clicks", "fight began with the lockdown already on: " .. ns.clicksStuckSeen)
		end
		return
	end
	entry.clicksOff = nil
	for i = 1, #list do
		local frame = list[i]
		if ns.Reachable(frame) then frame:SetMouseClickEnabled(true) end
	end
end

-- Whether a frame shown only as far as its alpha says takes clicks: up at its
-- target (or full), not on the way up to it, nor hidden. (target: the pass's
-- own, entry.dirtyTarget; none yet: full.) Hidden, fading in and fading out
-- to hidden all take none; clicks go through as if it weren't there.
local function ClicksWanted(entry, alpha)
	if alpha >= 1 then return true end
	if alpha <= 0 then return false end
	-- (The mouse is on it and it's coming up: clicks work while it fades in, or
	-- the first 1.5 s of clicks on a hovered bar went to the world, B93.)
	if entry.hoverUp then return true end
	-- (Opacity while hidden: its faint look still takes clicks.)
	if entry.hiddenFloor then return true end
	local target = entry.dirtyTarget or 1
	return target > 0 and alpha >= target - 0.001
end

-- A walk the cap put off is tried again a moment later by a timer of its
-- own, not at the frames pass's next visit: at rest those are seconds apart,
-- and 25 of 45 hidden frames (the action bars too) still took clicks 15 s
-- after CineMode came on (q4d24, 2026-12-17). Two kept tables swapped, one
-- function: nothing made a time, a timer only while something waits.
local queued, spare, drainArmed = {}, {}, false
local function DrainClicksWalks()
	drainArmed = false
	queued, spare = spare, queued
	for i = 1, #spare do
		local entry = spare[i]
		spare[i] = nil
		entry.clicksQueued = nil
		if not entry.removed then
			-- (As the callers draw it: Opacity while hidden counts its floor.)
			ns.UpdateEntryClicks(entry, entry.hiddenFloor and ns.DrawnAlpha(entry) or entry.alpha or 1)
		end
	end
end
function ns.QueueClicksWalk(entry)
	if not entry.clicksQueued then
		entry.clicksQueued = true
		queued[#queued + 1] = entry
	end
	if not drainArmed and C_Timer and C_Timer.After then
		drainArmed = true
		C_Timer.After(0.1, DrainClicksWalks)
	end
end
ns.DrainClicksWalks = DrainClicksWalks -- (the offline check, Tools/offline/clickthrough.lua)

function ns.UpdateEntryClicks(entry, alpha)
	-- (A texture or text some rows fade, a region: no clicks to take, and no
	-- GetChildren to walk: "attempt to call a nil value" here, q7b19 2026-12-17,
	-- CompactPartyFrameMember1AggroHighlight.)
	if CLICK_SKIP[entry.group] or LOOSE_PART_GROUPS[entry.group] or InCombatLockdown()
		or not entry.frame.SetMouseClickEnabled or not entry.frame.GetChildren then
		return
	end
	-- (Drawn from the game's secret curve while at 0: it's on the screen.)
	if entry.manaSecret or entry.standInSecret then return end
	local editMode = _G.EditModeManagerFrame
	if ClicksWanted(entry, alpha) or (editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive())) then
		ns.EntryClicksBack(entry)
		return
	end
	local known = entry.clicksKnown
	local okCount, children = pcall(entry.frame.GetNumChildren, entry.frame)
	children = okCount and children or -1
	if entry.clicksOff then
		-- (A frame hidden on already: one made under it since, a quest block
		-- say, is found by its child count changing: all given back, walked
		-- again, off again below.)
		if entry.clicksChildren == children and entry.clicksLayout == clicksLayout then return end
		ns.EntryClicksBack(entry)
		if entry.clicksOff then return end
	end
	if not known or entry.clicksLayout ~= clicksLayout or entry.clicksChildren ~= children then
		local now = GetTime()
		if walkFrame ~= now then walkFrame, walksThisFrame = now, 0 end
		if walksThisFrame >= CLICKS_WALKS then
			ns.QueueClicksWalk(entry) -- (a moment on: the passes at rest can be seconds apart)
			return
		end
		walksThisFrame = walksThisFrame + 1
		known = known and wipe(known) or {}
		entry.clicksKnown, entry.clicksLayout, entry.clicksChildren = known, clicksLayout, children
		FindClicks(entry.frame, known, 1)
	end
	-- (Only the ones taking clicks now are turned off, and so given back:
	-- one the game turned off itself stays as it set it, still kept.)
	local off = wipe(entry.clicksList or {})
	entry.clicksList = off
	for i = 1, #known do
		local frame = known[i]
		if ns.Reachable(frame) and ns.Flag(frame:IsMouseClickEnabled()) then
			frame:SetMouseClickEnabled(false)
			off[#off + 1] = frame
		end
	end
	entry.clicksOff = off
end

-- (A button or box of ours made under a managed frame after its clicks were
-- listed: listed again, so it takes no clicks while that frame is faded.)
function ns.ClicksChanged() clicksLayout = clicksLayout + 1 end

-- (PLAYER_REGEN_DISABLED comes just before the lockdown: still free to change.)
local fightWatch = ns.TimedFrame("Frames.lua")
fightWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(fightWatch.RegisterEvent, fightWatch, "EDIT_MODE_LAYOUTS_UPDATED")
fightWatch:SetScript("OnEvent", function(_, event)
	if event == "EDIT_MODE_LAYOUTS_UPDATED" then
		clicksLayout = clicksLayout + 1
		return
	end
	for _, entry in ipairs(ns.managed) do ns.EntryClicksBack(entry) end
end)
end

-- A faded-out frame's alpha from the game's secret health or power curve
-- (the Frames pass's manaSecret: Keep up's shares and Fade to).
function ns.DrawSecretCurve(entry)
	-- (An addon's frame that addon has hidden itself, its own alpha 0: stays so.)
	if entry.manaSecret and (entry.baseAlpha or 1) > 0 then
		-- (Faded over the fade times, PersonalResources.lua's ns.BeginSecretEase;
		-- the curve's own step only where the game refuses that.)
		if ns.BeginSecretEase(entry, entry.manaSecret) and ns.DrawSecretEase(entry) then return end
		ns.SetThresholdSecretAlpha(entry.frame, entry.manaSecret)
	end
end

function ns.SetEntryAlpha(entry, alpha)
	-- (The cursor sweep has the faded minimap under your mouse: put back
	-- before it shows, NodeSweep.lua.)
	if alpha > 0 and entry.frame == Minimap and ns.EndCursorSweep then ns.EndCursorSweep(alpha) end
	entry.alpha = alpha
	ns.NoteEntryAlpha(entry, alpha)
	-- (Faint, Opacity while hidden: still takes clicks.)
	ns.UpdateEntryClicks(entry, entry.hiddenFloor and ns.DrawnAlpha(entry, alpha) or alpha)
	if entry.shrinkWhenFaded then
		if alpha > 0 then
			-- (Blocked in combat: it stays shrunk, and grows back once the fight ends.)
			if entry.shrunk and GetTime() - entry.shrunkAt >= MIN_SHRUNK_TIME and not ns.ScaleBlocked(entry.frame) then
				UnshrinkEntry(entry)
			elseif entry.parkedFullSize and not ns.ScaleBlocked(entry.frame) then
				ns.UnparkFullSize(entry)
			end
		elseif ns.ScaleBlocked(entry.frame) or (entry.frame == Minimap and ns.KeepMinimapFullSize()) then
			-- Can't shrink in combat: it sits at alpha 0 full size until the
			-- fight ends (tried again each tick), and is redrawn once shown.
			-- (Nor while "Only while a herb or vein is on it" sweeps it: kept
			-- full size in its place, its icons hidden, NodeSweep.lua.)
			if entry.shrunk and not ns.ScaleBlocked(entry.frame) then
				UnshrinkEntry(entry)
			end
			if not entry.shrunk and entry.frame == Minimap and Minimap.GetZoomLevels
				and ns.MinimapMayGoStale() then
				minimapNeedsRedraw = true
			end
			-- (Kept full size for the sweep: in its place, where the game adds
			-- new dots to it; off the screen only while a quest's area (its
			-- blue outline shows through alpha 0) is on it, tested. Not for
			-- /cine debug nodes stay, which tests it in its place.)
			if not entry.shrunk and entry.frame == Minimap and not ns.ScaleBlocked(entry.frame) then
				-- (Parked at every fade on WoW Forever: an area of a quest you have not super tracked is
				-- not heard by the sweep, and hiding it with the blob setters loses it for good, B75.)
				if (ns.MinimapAreaShown() or not ns.isRetail) and not ns.minimapStayFullSize then
					ns.ParkFullSize(entry)
				elseif entry.parkedFullSize then
					ns.UnparkFullSize(entry)
				end
			end
		elseif not entry.shrunk then
			-- Shrink in the same step it reaches 0, so it's never at alpha 0
			-- while full size. (Not just after a layout switch: see above.)
			if GetTime() >= (ns.noShrinkUntil or 0) then ShrinkEntry(entry) end
		elseif not (ns.parkMinimapFullSize and entry.frame == Minimap)
			and math.abs(entry.frame:GetScale() - SHRUNK_SCALE) > SHRUNK_SCALE / 2 then
			-- Something put its size back (EllesmereUI does when it lays the
			-- minimap out again): take that as its size and shrink it again.
			ShrinkEntry(entry)
		elseif ns.ParkUndone(entry) then
			-- Laid out again at its shrunk size, or clamped again: back off the screen.
			ns.ParkShrunk(entry)
		end
	end
	if entry.frame == Minimap then
		-- (Its arrow and icons ignore alpha: hidden whenever it's faded. Shrunk,
		-- the arrow is still a pixel wherever the map is: an addon that lays the
		-- map out again can keep it on the screen. And in combat it's faded full size.)
		ns.SetMinimapIconsHidden(alpha <= 0)
		-- (Its blue quest areas too, whenever it's faded full size.)
		ns.SetMinimapBlobsHidden(alpha <= 0 and not entry.shrunk, entry.parkedFullSize)
	end
	entry.easeStep = entry.ease and true or nil
	ApplyAlpha(entry)
	entry.easeStep = nil
	-- (Its parts that ignore its alpha follow it while it's faded: FadeDetached.lua.
	-- Not a raid tile's: FadeLooseParts has them.)
	if not LOOSE_PART_GROUPS[entry.group] then ns.SyncDetached(entry.frame) end
	-- (Between up and the game's secret curve: whichever shows more, so a hurt
	-- frame doesn't dip to nothing on the way. After its detached parts, which
	-- go by the plain alpha: a secret one can't be read. Up: done with it.)
	if entry.ease and not entry.ease.bars and ns.SecretEased(entry) then
		if alpha >= 1 then
			ns.EndSecretEase(entry)
		elseif alpha > 0 then
			ns.DrawSecretEase(entry)
		end
	end
end
ns.SetEntryAlpha = ns.Profiled("SetEntryAlpha", ns.SetEntryAlpha)

local function IsCursorInSavedRect(entry)
	local left, bottom, width, height = unpack(entry.savedRect)
	if not left then
		return false
	end
	local x, y = ns.CursorPosition()
	x, y = x / entry.savedEffectiveScale, y / entry.savedEffectiveScale
	return x >= left and x <= left + width and y >= bottom and y <= bottom + height
end

-- The UI element the mouse is actually over (nil over the 3D world). Asked
-- for every faded frame each tick, so worked out once a frame (GetMouseFoci
-- makes a table each call).
local MouseFocus
do
	local focusAt, focus = -1, nil
	function MouseFocus()
		local now = GetTime()
		if focusAt ~= now then
			focusAt = now
			focus = ns.MouseFocus()
			if focus == WorldFrame then
				focus = nil
			end
		end
		return focus
	end
end

-- Our buttons laid over a game frame (the fake self-target's over your player
-- frame) count as that frame's for a hover: on the screen, not its children,
-- they kept a faded frame from coming up (user, 2026-11-20). [button] = frame.
ns.hoverStandIn = ns.hoverStandIn or setmetatable({}, { __mode = "k" })
local function IsInside(frame, ancestor)
	while frame do
		if frame == ancestor then
			return true
		end
		if IsForbidden(frame) then
			return false
		end
		frame = ns.hoverStandIn[frame] or frame:GetParent()
	end
	return false
end

-- The mouse on one of an action bar's own buttons (frame.actionButtons) that
-- an addon moved into a frame of its own (ClassicUI Forever's holders): it
-- isn't inside the bar any more, but it's still the bar's. (Each bar's
-- buttons as a set, made again when their count changes. A function on ns:
-- this file is at Lua's 200-local cap.)
do
	local sets = setmetatable({}, { __mode = "k" })
	function ns.FocusOnBarButton(frame, focus)
		local buttons = frame.actionButtons
		if not focus or type(buttons) ~= "table" or #buttons == 0 then return false end
		local set = sets[frame]
		if not set or set.n ~= #buttons then
			set = { n = #buttons, has = {} }
			for _, button in ipairs(buttons) do set.has[button] = true end
			sets[frame] = set
		end
		-- (The button, or a part of it: its cooldown, flyout arrow...)
		for _ = 1, 3 do
			if set.has[focus] then return true end
			if IsForbidden(focus) then return false end
			focus = focus:GetParent() -- dont-ok: region-refuses-tainted-code (asked just above)
			if not focus then return false end
		end
		return false
	end
end

-- An action bar's empty slots: the game hides a button with nothing on it, so
-- the mouse there is on the 3D world. Over one's rect counts as over the bar,
-- and so does the mouse within pad (UI units) of any of its buttons, shown or
-- not: the gaps between them are the 3D world too. (Retail's bars list their
-- buttons; Classic's go by name.)
ns.hoverReach = {} -- (row key -> its reach: its hover groups', set each tick)
-- (Asked of every bar on each hover check, each button's rect read: 0.3 ms
-- a check, 2026-11-11. So each bar keeps the box around all its buttons, in
-- screen pixels, measured again every 2 seconds: the mouse outside it, with
-- the reach, is on none of them, and no button's asked. ns.slotBoxes.)
ns.slotBoxes = setmetatable({}, { __mode = "k" })
function ns.IsOverEmptySlot(frame, pad)
	pad = pad or 0
	local buttons, name = frame.actionButtons, frame:GetName()
	local x, y = ns.CursorPosition()
	local box, now = ns.slotBoxes[frame], GetTime()
	if not box then
		box = { at = -math.huge }
		ns.slotBoxes[frame] = box
	end
	local measure = now - box.at >= 2
	if not measure then
		local reach = pad * (box.scale or 1)
		if not box.left or x < box.left - reach or x > box.right + reach or y < box.bottom - reach
			or y > box.top + reach then
			return false
		end
	else
		box.at, box.left, box.right, box.bottom, box.top, box.scale = now, nil, nil, nil, nil, nil
	end
	local over = false
	for i = 1, buttons and #buttons or 12 do
		local button = buttons and buttons[i]
			or _G[(name == "MainMenuBar" and "ActionButton" or (name or "") .. "Button") .. i]
		if button and not IsForbidden(button) and (measure or pad > 0 or not ns.Flag(button:IsShown())) then
			local left, bottom, width, height = button:GetRect()
			local scale = button:GetEffectiveScale()
			if left and scale and not (issecretvalue and (issecretvalue(left) or issecretvalue(scale))) and scale > 0 then
				if measure then
					box.left = math.min(box.left or math.huge, left * scale)
					box.right = math.max(box.right or -math.huge, (left + width) * scale)
					box.bottom = math.min(box.bottom or math.huge, bottom * scale)
					box.top = math.max(box.top or -math.huge, (bottom + height) * scale)
					box.scale = math.max(box.scale or 0, scale)
				end
				if (pad > 0 or not ns.Flag(button:IsShown())) and x / scale >= left - pad and x / scale <= left + width + pad
					and y / scale >= bottom - pad and y / scale <= bottom + height + pad then
					if not measure then return true end
					over = true
				end
			end
		end
	end
	return over
end

-- Buff icons are small, so they count as hovered from a little way off, and
-- across the gaps between them: the cursor within buffHoverPadX/Y (UI units)
-- of any shown icon. Icons are the mouse-enabled frames up to a few levels down
-- (BuffButtonN on Classic, the aura frames in each AuraContainer on retail).
local BUFF_HOVER_DEPTH = 3

local IsNearIcon
do
	local function IsIconNear(child, depth, padX, padY)
		-- (Any of these can come back secret on Forever: ns.Flag reads that as false.)
		if not IsForbidden(child) and ns.Flag(child:IsVisible()) then
			-- (Motion, not IsMouseEnabled: that reads false once the icon's clicks
			-- are off, as a hidden frame's are since 7d5d761e, and the buffs then
			-- never came up under the mouse though their tooltip did, 2026-12-17.)
			local takesMouse = (child.IsMouseMotionEnabled and ns.Flag(child:IsMouseMotionEnabled()))
				or ns.Flag(child:IsMouseEnabled())
			if takesMouse and ns.Flag(child:IsMouseOver(padY, -padY, -padX, padX)) then
				return true
			end
			if depth > 1 and IsNearIcon(depth - 1, padX, padY, child:GetChildren()) then
				return true
			end
		end
		return false
	end

	function IsNearIcon(depth, padX, padY, ...)
		for i = 1, select("#", ...) do
			-- Forever locks some aura icons after a fight without marking them
			-- forbidden ("Attempt to access forbidden object" on IsVisible), so
			-- an icon that errors just doesn't count.
			local ok, near = pcall(IsIconNear, select(i, ...), depth, padX, padY)
			if ok and near then
				return true
			end
		end
		return false
	end
end

ns.CHAT_SCROLL_PARTS = { "ScrollBar", "ScrollToBottomButton", "buttonFrame", "Background" }
-- A chat window's background: Blizzard's own list (the window's name plus
-- each), its button column's strip included.
ns.CHAT_BACKGROUND_TEXTURES = CHAT_FRAME_TEXTURES or { "Background", "TopLeftTexture", "BottomLeftTexture",
	"TopRightTexture", "BottomRightTexture", "LeftTexture", "RightTexture", "BottomTexture", "TopTexture" }
ns.CHAT_BUTTON_COLUMNS = {}
for i = 1, (NUM_CHAT_WINDOWS or 10) do
	ns.CHAT_BUTTON_COLUMNS[i] = "ChatFrame" .. i .. "ButtonFrame"
end
function ns.IsEntryHovered(entry)
	if PART_GROUPS[entry.group] then
		return false
	end
	-- (/cine debug offers and the cursor sweep move the minimap under your
	-- mouse: not a hover. Nor of its cluster, which holds it: that hover
	-- brought the whole minimap up after every sweep, and cut the sweep
	-- short, every 4 s, /cine debug minimappulse 2026-11-12.)
	if ns.minimapUnderTest and (entry.frame == Minimap or entry.group == "minimap") then
		return false
	end
	if entry.shrunk or entry.parkedFullSize then
		-- (Its spot is a bare rect test: a window dragged over it, like
		-- Settings, has the mouse instead.)
		local focus = MouseFocus()
		if focus then
			for name in pairs(ns.WINDOWS) do
				local window = _G[name]
				if window and IsInside(focus, window) then
					return false
				end
			end
		end
		return IsCursorInSavedRect(entry)
	end
	-- (An addon's buffs counted by their rect, ns.HOVER_BY_RECT below: FlareUI's,
	-- whose icons the game's own flow container draws, never found here as
	-- icons taking the mouse, run qd39c 2026-12-10.)
	if entry.group == "buffs" and not (entry.name and ns.HOVER_BY_RECT[entry.name]) then
		return ns.Flag(entry.frame:IsVisible()) and IsNearIcon(BUFF_HOVER_DEPTH,
			ns.db.buffHoverPadX or 20, ns.db.buffHoverPadY or 20, entry.frame:GetChildren())
	end
	-- The quest tracker (retail and WoW Forever) only takes the mouse on its
	-- headers and quest names, so the objective lines under them count by
	-- their rect: the mouse over any shown section (Campaign, Quests...),
	-- which is as tall as its quests, unlike the tracker itself. (NineSlice is
	-- the background, the whole tracker.) A frame of something else on top
	-- has the mouse instead. (Classic Era has no ObjectiveTrackerFrame.)
	if entry.group == "quests" and entry.frame == _G.ObjectiveTrackerFrame then
		local tracker, focus = entry.frame, MouseFocus()
		if not ns.Flag(tracker:IsVisible()) or (focus and not IsInside(focus, tracker)) then
			return false
		end
		for i = 1, select("#", tracker:GetChildren()) do
			local child = select(i, tracker:GetChildren())
			if child ~= tracker.NineSlice and not IsForbidden(child) and ns.Flag(child:IsVisible())
				and ns.Flag(child:IsMouseOver(4, -4, -4, 4)) then
				return true
			end
		end
		return false
	end
	-- Addon frames that let the mouse through (ns.HoverByRect): the mouse over
	-- their rect counts, unless something else on top has it.
	if ns.HoverByRect(entry) then
		local rectName = entry.name
		-- (On a part of it that sticks out of its rect: hovered, as any frame's. Not the listed ones, as before.)
		if not (rectName and ns.HOVER_BY_RECT[rectName]) and MouseFocus() and IsInside(MouseFocus(), entry.frame) then
			return ns.Flag(entry.frame:IsVisible())
		end
		local focus = MouseFocus()
		if not (ns.Flag(entry.frame:IsVisible()) and ns.Flag(entry.frame:IsMouseOver())
			and (not focus or focus == WorldFrame or IsInside(focus, entry.frame))) then
			return false
		end
		local near = rectName and ns.HOVER_ICONS[rectName] and ns.HOVER_ICONS[rectName](entry.frame)
		if near ~= nil then return near end
		return true
	end
	-- (The mouse over the 3D world, as it mostly is in CineMode: none of the
	-- rest can be hovered, so no need to ask each frame. Except an action
	-- bar's empty slots: see ns.IsOverEmptySlot.)
	if entry.group ~= "chat" and not MouseFocus() then
		return (entry.group == "bars" or entry.group == "sidebars") and ns.Flag(entry.frame:IsVisible())
			and ns.IsOverEmptySlot(entry.frame, entry.row and ns.hoverReach[entry.row])
	end
	-- A chat window's scroll bar and jump-to-bottom button sit outside its
	-- rect (Classic's button column too), and so does the dark background
	-- around them: hovering any of them counts.
	if entry.group == "chat" and ns.Flag(entry.frame:IsVisible()) then
		local name = entry.frame:GetName()
		for _, key in ipairs(ns.CHAT_SCROLL_PARTS) do
			local part = entry.frame[key] or (name and _G[name .. key])
			if part and part.IsMouseOver and ns.Flag(part:IsVisible()) and ns.Flag(part:IsMouseOver()) then
				return true
			end
		end
	end
	if (entry.group == "bars" or entry.group == "sidebars") and ns.FocusOnBarButton(entry.frame, MouseFocus()) then
		return true
	end
	if not ns.Flag(entry.frame:IsVisible()) then
		return false
	end
	-- (Outside its rect, the mouse can still be on one of its own children:
	-- some addons' frames are 1x1 with all they draw around it, Bartender4's
	-- bars and ClassicUI Forever's quest watch. Not chat windows, which go
	-- by their rect.)
	if not ns.Flag(entry.frame:IsMouseOver())
		and (entry.group == "chat" or not IsInside(MouseFocus(), entry.frame)) then
		return false
	end
	-- Container frames (the action bar holders, status bar managers, the
	-- quest tracker) can cover far more of the screen than their buttons, so
	-- the mouse resting in an empty corner would reveal them. Only count it
	-- when the mouse is on something that belongs to the frame. Chat windows
	-- don't always take the mouse, so they keep the plain rect test.
	if entry.group == "chat" then
		return true
	end
	local focus = MouseFocus()
	-- Classic clients' raid frames sit inside the Raid Frame Manager: the
	-- mouse on them isn't on the manager.
	local raidFrames = _G.CompactRaidFrameContainer
	if entry.group == "raidmanager" and raidFrames and IsInside(focus, raidFrames) then
		return false
	end
	return IsInside(focus, entry.frame)
end
ns.IsEntryHovered = ns.Profiled("IsEntryHovered", ns.IsEntryHovered)

-- Frames the player can choose to show while fighting when staying cinematic
-- in combat (db.combatShow[key], missing = the default here).
ns.COMBAT_SHOW = {
	{ key = "player", label = L["Player frame"], default = true, frames = { "PlayerFrame" } },
	-- Follows the player frame's ticks until set (see ROW_FALLBACK).
	{ key = "petframe", label = L["Pet frame"], default = true, frames = { "PetFrame" } },
	-- Split off the Totem bar's row 2026-12-12. Follows the Player frame to
	-- start with (ns.FOLLOW_DEFAULTS), drawn inside it as it always was; fades
	-- apart from it once it doesn't (ns.TotemTimersApart).
	{ key = "totemtimers", label = L["Totem timers"], default = true, frames = { "TotemFrame" },
		tip = L["The small icons under your portrait with the time left on your totems."] },
	{ key = "prd", label = L["Personal health bar"], default = true, morePage = "PRD Keep Up",
		frames = { "PersonalResourceDisplayFrame", "CinematicPersonalResource" } },
	-- Follows the health bar's ticks until set (see ROW_FALLBACK).
	{ key = "prdpower", label = L["Personal resource bar"], default = true, frames = { "CinematicPersonalPower" },
		morePage = "PRD Keep Up",
		tip = L["Your power under your character, plus class resources like combo points."] },
	-- Nothing ticked to start with: its own setting (a few seconds after you use mana) shows it.
	{ key = "prdmana", label = L["Cine Mana Bar"], default = false, frames = { "CinematicPersonalMana" },
		morePage = "PRD Keep Up",
		tip = L["Your mana under your character when it isn't your main power."] },
	{ key = "target", label = L["Target"], default = true, frames = { "TargetFrame" } },
	{ key = "tot", label = L["Target of target"], default = true, frames = { "TargetFrameToT" } },
	{ key = "focus", label = L["Focus"], default = true, frames = { "FocusFrame" } },
	-- Follows the focus's ticks until set (see ROW_FALLBACK), as it did inside
	-- the focus frame. (noHoverRow: hovering it is hovering the target's group.)
	-- On Classic Era, a box before its name turns the frame off altogether,
	-- CineMode or not (showKey; retail and WoW Forever show it as the game says,
	-- since their game has its own focus target setting).
	{ key = "focustot", label = L["Focus target of target"], default = true, frames = { "FocusFrameToT" },
		noHoverRow = true, showKey = ns.isClassicEra and "unitPartsFocusToT" or nil,
		showTip = L["Untick this and the focus's target frame never shows."],
		showChanged = function() if ns.ApplyUnitFrameParts then ns.ApplyUnitFrameParts() end end },
	-- The game's circle on the ground under your target: not a frame but a
	-- setting (Effects.lua, ns.RowOnNow). Always ticked to start with
	-- (CINE_SHOW_DEFAULT), as before it had a row.
	{ key = "targetcircle", label = L["Target circle"], default = false, noHoverRow = true,
		tip = L["The selection circle on the ground under your target."],
		-- (Your choice in the game's options shown after its name: On or Off.)
		value = function() if ns.TargetCircleChoice then return ns.TargetCircleChoice() end end },
	-- The game's Self Highlight (circle and/or outline on your own character),
	-- on the HUD page's Highlight tab: a setting too (Effects.lua). Always
	-- ticked to start with (CINE_SHOW_DEFAULT): left to the game until changed.
	{ key = "selfhighlight", label = L["Self highlight"], default = false, noHoverRow = true,
		tip = L["The circle or outline on your own character."],
		-- (Your choice in the game's options shown after its name: Off, Circle...)
		value = function() if ns.SelfHighlightChoice then return ns.SelfHighlightChoice() end end },
	-- The Standard Frames page's Party frames section (page = "party"); the
	-- raid-style ones are the Raid frames section's.
	{ key = "party", label = L["Party frames"], default = true, page = "party", groups = { "party" } },
	-- Their parts, Always ticked to start with (CINE_SHOW_DEFAULT), as the raid frames' are,
	-- and nothing else (so the greyed columns show no ticks).
	{ key = "partyroles", label = L["Role icons"], default = false, page = "party", groups = { "partyroles" }, part = true },
	{ key = "partynames", label = L["Names"], default = false, page = "party", groups = { "partynames" }, part = true },
	{ key = "partystatus", label = L["Status icons"], default = false, page = "party", groups = { "partystatus" }, part = true,
		tip = L["The summon or phased icon on a member's portrait."] },
	-- The raid frames (raid-style party frames too), members and pets apart,
	-- and the Raid Frame Manager (the tab at the left edge): the Standard
	-- Frames page's Raid frames section (page = "raid").
	{ key = "raidplayers", label = L["Raid frames"], default = true, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidplayers" } },
	{ key = "raidpets", label = L["Pets"], default = true, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidpets" } },
	-- Parts of them, Always ticked to start with (CINE_SHOW_DEFAULT): untick
	-- one to hide it in CineMode (names and role icons while you heal, say).
	-- (part: Always means whenever its frame shows, over its Mouseover groups.)
	{ key = "raidroles", label = L["Role icons"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidroles" }, part = true },
	-- The glow round a member with threat. (tip: the row name's tooltip.)
	{ key = "raidthreat", label = L["Threat highlight"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidthreat" }, part = true,
		tip = L["The glow around a member with threat."] },
	-- The white outline round your target's frame.
	{ key = "raidtarget", label = L["Target highlight"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidtarget" }, part = true,
		tip = L["The white outline around your target's raid frame."] },
	-- The ready check's tick, cross or question mark. (It ignores its frame's
	-- alpha, staying bright on dimmed frames: faded here, it goes with them.)
	{ key = "raidready", label = L["Ready check"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidready" }, part = true,
		tip = L["The ready check's tick, cross or question mark on each member's raid frame."] },
	{ key = "raidnames", label = L["Player names"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidnames" }, part = true },
	{ key = "raidpetnames", label = L["Pet names"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidpetnames" }, part = true },
	{ key = "raidtitles", label = L["Group titles"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidtitles" }, part = true },
	{ key = "raidbuffs", label = L["Buffs"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raidbuffs" }, part = true },
	{ key = "raiddebuffs", label = L["Debuffs"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", groups = { "raiddebuffs" }, part = true },
	{ key = "raidmanager", label = L["Raid Frame Manager"], default = false, addon = "Blizzard_CompactRaidFrames",
		page = "raid", frames = { "CompactRaidFrameManager" } },
	-- The battlegrounds' flag carriers, in the Info and menus section.
	-- Always shown to start with (CINE_SHOW_DEFAULT), as before it had a row.
	{ key = "flags", label = L["Flag carriers"], default = false, addon = "Blizzard_Deprecated_ArenaUI",
		page = "interface", frames = { "ArenaEnemyFramesContainer" } },
	-- morePage: the options page with more settings for it, which can keep it up besides
	-- (a » by its name on the HUD page opens it).
	{ key = "minimap", label = L["Minimap"], default = true, groups = { "minimap" }, morePage = "Minimap" },
	-- The bar behind the zone's name (not the name): follows the minimap's
	-- ticks until set (see ROW_FALLBACK).
	{ key = "minimapheader", label = L["Minimap header"], default = true, groups = { "minimapheader" },
		tip = L["The bar behind the zone name above the minimap."] },
	-- The buttons on the header: follow the minimap's ticks until set, too.
	{ key = "minimaptracking", label = L["Tracking button"], default = true, groups = { "minimaptracking" },
		tip = L["The tracking button on the minimap header."] },
	{ key = "minimapcalendar", label = L["Calendar"], default = true, groups = { "minimapcalendar" },
		tip = L["The calendar button on the minimap header."] },
	{ key = "minimapzone", label = L["Zone name"], default = true, groups = { "minimapzone" },
		tip = L["The zone's name on the minimap header."] },
	{ key = "minimapclock", label = L["Clock"], default = true, groups = { "minimapclock" },
		tip = L["The clock on the minimap header."] },
	{ key = "minimapdial", label = L["Day/night dial"], default = true, groups = { "minimapdial" }, retail = false,
		tip = L["The day and night dial by the minimap."] },
	{ key = "minimapaddons", label = L["Addon buttons"], default = true, groups = { "minimapaddons" },
		tip = L["Addon buttons around the minimap's edge."] },
	{ key = "minimapcompartment", label = L["Addon compartment"], default = true, groups = { "minimapcompartment" },
		tip = L["The button by the minimap that lists your addons."] },
	{ key = "minimapcoords", label = L["Coordinates"], default = true, groups = { "minimapcoords" },
		tip = L["The map coordinates by the minimap."] },
	{ key = "minimapmail", label = L["Mail"], default = true, groups = { "minimapmail" },
		tip = L["The unread mail icon on the minimap."] },
	-- The boxes under the minimap (a capture bar, a scenario's step): go with
	-- the minimap, following its ticks until set (see ROW_FALLBACK), and in its
	-- Mouseover group.
	{ key = "belowminimap", label = L["Objective boxes (below the minimap)"], default = true,
		frames = FRAME_GROUPS.belowminimap,
		tip = L["Boxes under the minimap for a quest or scenario step, like a capture bar."] },
	-- (groups too: an addon's unnamed tracker parts, found by its scanner.)
	{ key = "quests", label = L["Objective tracker"], default = false, frames = FRAME_GROUPS.quests, groups = { "quests" },
		morePage = "Quest tracker" },
	-- Retail's quest waypoint: its Always tick is the Minimap page's "Always
	-- show the quest waypoint" (CINE_SHOW_SETTING).
	-- (Retail only: WoW Forever draws no in-world waypoint marker and has no
	-- showInGameNavigation setting, rule forever.navigation.no-showingamenavigation-cvar.)
	{ key = "waypoint", label = L["Quest waypoint"], default = false, retail = true, groups = { "waypoint" },
		morePage = "Minimap" },
	-- Follows the quest tracker's ticks until set too.
	{ key = "topcenter", label = L["Event boxes (top of the screen)"], default = false,
		frames = FRAME_GROUPS.topcenter,
		tip = L["Bars and boxes at the top of the screen for zone events and scenarios."] },
	{ key = "buffs", label = L["Buffs and debuffs"], default = true, morePage = "Buffs/debuffs",
		frames = FRAME_GROUPS.buffs },
	-- Hidden even while the buffs are up: hovering the buffs brings it (it's in
	-- their Mouseover group), a buff peek doesn't (see the aura trigger).
	{ key = "buffcollapse", label = L["Collapse buffs button"], default = false, retail = true,
		groups = { "buffcollapse" },
		tip = L["The arrow by your buffs that folds them away."] },
	{ key = "swing", label = L["Swing timer"], default = true, retail = false, morePage = "Swing timer",
		tip = L["Your weapon swing timer bars."],
		frames ={ "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" },
		-- (And every other frame in its group: one found by its name having
		-- SwingTimer in it (AUTO_PATTERNS), like EllesmereUI's ERB_SwingTimerFrame
		-- with its support switched off, was faded with the group but in no
		-- row's list, so Always on this row never brought it up, 2026-11-16.)
		groups = { "swing" } },
	-- Always ticked to start with (CINE_SHOW_DEFAULT), as before it had a row,
	-- and nothing else: untick it and tick In combat to hide your cast bar
	-- in CineMode but for fights.
	{ key = "castbar", label = L["Cast bar"], default = false, frames = FRAME_GROUPS.castbar },
	-- The game's own damage meter (made when first opened).
	{ key = "meters", label = L["Damage meter (the game's)"], default = false, frames = FRAME_GROUPS.meters },
	-- The Cooldown Manager's two spell bars and its tracked buffs and bars, a
	-- row each. The others follow Essential's ticks until set (see
	-- ROW_FALLBACK), as they were one row before.
	{ key = "cooldowns", label = L["Essential Cooldowns"], default = false, addon = "Blizzard_CooldownViewer",
		frames = { "EssentialCooldownViewer" }, morePage = "Cooldown Manager" },
	{ key = "cooldownsutility", label = L["Utility Cooldowns"], default = false, addon = "Blizzard_CooldownViewer",
		frames = { "UtilityCooldownViewer" }, morePage = "Cooldown Manager" },
	{ key = "cooldownsbuffs", label = L["Tracked Buffs"], default = false, addon = "Blizzard_CooldownViewer",
		frames = { "BuffIconCooldownViewer" }, morePage = "Cooldown Manager" },
	{ key = "cooldownsbars", label = L["Tracked Bars"], default = false, addon = "Blizzard_CooldownViewer",
		frames = { "BuffBarCooldownViewer" }, morePage = "Cooldown Manager" },
	-- The game's breath, fatigue and Feign Death bars (Classic Era's numbered,
	-- retail's in their container). Always ticked to start with
	-- (CINE_SHOW_DEFAULT), as before it had a row. Their look, and hiding them
	-- always: under the Trackers tab's table (MirrorTimerStyle.lua).
	{ key = "mirror", label = L["Breath bar"], default = false,
		frames = { "MirrorTimerContainer", "MirrorTimer1", "MirrorTimer2", "MirrorTimer3" },
		tip = L["The breath bar underwater and similar bars like fatigue."] },
	-- The game's stopwatch window (/stopwatch) and its big pull-timer and battleground-start numbers
	-- (2026-12-24, Discord "Hide/Fade Blizzard StopwatchFrame"). Always ticked to start with
	-- (CINE_SHOW_DEFAULT), so nothing changes for anyone until they untick it. The stopwatch's
	-- window is made when the game loads Blizzard_TimeManager (a later scan picks it up). The
	-- numbers' holder fills the screen: no hover row (the mouse anywhere would count).
	{ key = "stopwatch", label = L["Stopwatch"], default = false, frames = { "StopwatchFrame" },
		tip = L["The game's stopwatch window, opened with /stopwatch."] },
	{ key = "countdown", label = L["Countdown"], default = false, frames = { "TimerTracker" }, noHoverRow = true,
		tip = L["The big countdown numbers for a pull timer or the start of a battleground."] },
	-- Always ticked to start with (CINE_SHOW_DEFAULT): a boss's or quest's bar to watch.
	{ key = "encounter", label = L["Encounter bar"], default = false, frames = FRAME_GROUPS.encounter,
		tip = L["The extra bar some bosses, quests and vehicles bring up, such as a boss's own power."] },
	-- Numbered as retail's Edit Mode numbers them; Classic doesn't number its
	-- bars, so there each also says where it sits.
	{ key = "mainbar", label = L["Action bar 1"], default = true,
		frames = { "MainMenuBar", "MainActionBar", "MainMenuBarVehicleLeaveButton" } },
	-- The game's art round action bar 1 (end caps, the bar behind the buttons),
	-- left up or faded apart from its buttons, which an action bar addon may
	-- have taken away. Follows Action bar 1's ticks until set (see ROW_FALLBACK).
	-- noHoverRow: hovering it is hovering action bar 1.
	{ key = "art", label = L["Action bar art"], default = true, groups = { "barart" }, noHoverRow = true },
	{ key = "bottomleft", label = ns.isRetail and L["Action bar 2"] or L["Action bar 2 (bottom left)"], default = true,
		frames = { "MultiBarBottomLeft" } },
	{ key = "bottomright", label = ns.isRetail and L["Action bar 3"] or L["Action bar 3 (bottom right)"], default = true,
		frames = { "MultiBarBottomRight" } },
	{ key = "right1", label = ns.isRetail and L["Action bar 4"] or L["Action bar 4 (right)"], default = false,
		frames = { "MultiBarRight" } },
	{ key = "right2", label = ns.isRetail and L["Action bar 5"] or L["Action bar 5 (right 2)"], default = false,
		frames = { "MultiBarLeft" } },
	-- Retail and WoW Forever only (the frames don't exist on Classic Era, so
	-- the rows are skipped).
	{ key = "bar6", label = L["Action bar 6"], default = false, frames = { "MultiBar5" } },
	{ key = "bar7", label = L["Action bar 7"], default = false, frames = { "MultiBar6" } },
	{ key = "bar8", label = L["Action bar 8"], default = false, frames = { "MultiBar7" } },
	{ key = "pet", label = L["Pet bar"], default = true, frames = { "PetActionBarFrame", "PetActionBar" } },
	{ key = "stance", label = L["Stance bar"], default = true, frames = { "StanceBarFrame", "StanceBar" } },
	{ key = "totems", label = L["Totem bar"], default = true, frames = {
		"MultiCastActionBarFrame", "MultiCastSummonSpellButton", "MultiCastRecallSpellButton",
		"MultiCastFlyoutFrame", "MultiCastSlotButton1", "MultiCastSlotButton2",
		"MultiCastSlotButton3", "MultiCastSlotButton4",
		"MultiCastActionPage1", "MultiCastActionPage2", "MultiCastActionPage3",
	} },
	-- Classic clients' micro menu and bags are one frame (MicroButtonAndBagsBar),
	-- so the Bags row is retail's only. Follows the micro menu's ticks until
	-- set (see ROW_FALLBACK).
	{ key = "micro", label = _G.BagsBar and L["Micro menu"] or L["Micro menu and bags"], default = true,
		frames = { "MicroButtonAndBagsBar", "MicroMenuContainer" } },
	{ key = "bags", label = L["Bags"], default = true, frames = { "BagsBar" } },
	-- The chat windows. A new message, typing or a whisper to read brings them
	-- up too (Chat page). Their tabs, buttons and background are parts with
	-- rows of their own, following this one's ticks until set (ROW_FALLBACK),
	-- and up only while a window is (ns.CHAT_PART_ROW, UpdateFrames).
	{ key = "chat", label = L["Chat window"], default = false, groups = { "chat" },
		morePage = "Chat",
		tip = L["The chat windows."] },
	{ key = "chattabs", label = L["Chat tabs"], default = false, part = true, frames = { "GeneralDockManager" },
		tip = L["The chat window's tabs."] },
	-- The buttons beside it, a row each (one a client lacks has none:
	-- ns.OptionAvailable). chatmenu was a Mouseover row before it had a row
	-- here, so saved groups already name it.
	{ key = "chatmenu", label = L["Chat menu button"], default = false, part = true, frames = { "ChatFrameMenuButton" },
		tip = L["The chat menu button beside the chat window."] },
	{ key = "chatchannels", label = L["Channels button"], default = false, part = true,
		frames = { "ChatFrameChannelButton" },
		tip = L["The channels button beside the chat window."] },
	{ key = "chatquickjoin", label = L["Quick Join button"], default = false, part = true,
		frames = { "QuickJoinToastButton" },
		tip = L["The Quick Join button beside the chat window."] },
	{ key = "chatfriends", label = L["Friends button"], default = false, part = true, frames = { "FriendsMicroButton" },
		tip = L["The friends button beside the chat window."] },
	{ key = "chatdeafen", label = L["Voice deafen button"], default = false, part = true,
		frames = { "ChatFrameToggleVoiceDeafenButton" },
		tip = L["The voice chat deafen button beside the chat window."] },
	{ key = "chatmute", label = L["Voice mute button"], default = false, part = true,
		frames = { "ChatFrameToggleVoiceMuteButton" },
		tip = L["The voice chat mute button beside the chat window."] },
	-- (2026-12-16. noHoverRow: no Mouseover row of its own; hovering the chat
	-- brings it, its fade group's row, so saved Mouseover groups need nothing.)
	{ key = "chattts", label = L["Text to speech button"], default = false, part = true, noHoverRow = true,
		frames = { "TextToSpeechButtonFrame" },
		tip = L["The text to speech button beside the chat window, there while text to speech is on."] },
	-- (Not a frame: the windows' own background textures, UpdateFrames.)
	{ key = "chatbackground", label = L["Chat background"], default = false, part = true,
		groups = { "chatbackground" }, noHoverRow = true,
		tip = L["The chat window's dark background."] },
	-- Always ticked to start with (CINE_SHOW_DEFAULT), as before it had a row.
	{ key = "voice", label = L["Voice chat speakers"], default = false, frames = FRAME_GROUPS.voice,
		tip = L["Names and portraits of who's talking in voice chat."] },
	-- (In gamepad mode the Gamepad page's rows have them instead: notGamepad.)
	-- The game's XP bar and its other bars (reputation, honor...), a row each
	-- since 2026-12-06 (one row before, "xp": rep took its ticks, Migrations).
	-- Their two slots move between these rows as the game swaps bars in them
	-- (StatusBars.lua): the lists here are only where they start.
	{ key = "xp", label = L["Experience bar"], default = true, notGamepad = true,
		frames = { "CinematicStatusSlot1" },
		tip = L["The game's experience bar."] },
	{ key = "rep", label = L["Reputation bar"], default = true, notGamepad = true,
		frames = { "CinematicStatusSlot2" },
		tip = L["The game's reputation bar, and its honor and other bars."] },
	-- The figure the game shows only while your gear needs repair (Forever's
	-- DurabilityFrame:SetAlerts, its numAlerts). A row since 2026-12-10, with
	-- its own rule to start from, "not camera" (Core.lua's RULE_DEFAULTS): up
	-- while it's there, but in camera modes, as the Damaged gear and Hide in
	-- camera modes switches had it (Migrations.lua's durabilityRowV1).
	-- (groups: its fade group misc, so Menus & Info's Show in switch lets it go,
	-- as the quests row; fix card 2026-12-10-durability-section-gate.md.)
	{ key = "durability", label = L["Damaged gear figure"], default = false, frames = FRAME_GROUPS.misc, groups = { "misc" },
		tip = L["The armor figure the game shows while your gear needs repair."] },
	-- The game's error text (UIErrorsFrame): not a faded frame but shown or
	-- hidden whole (UI/ErrorText.lua, ns.RowOnNow), as the target circle. Always
	-- ticked to start with (CINE_SHOW_DEFAULT), as before it had a row: Quality
	-- of Life's Hide error messages till 2026-12-11.
	{ key = "errors", label = L["Error messages"], default = false, noHoverRow = true,
		tip = L["The red error text at the top of the screen, and the yellow quest lines with it."] },
	-- The game's raid warnings and boss emotes. Always ticked to start with
	-- (CINE_SHOW_DEFAULT), as before it had a row (2026-12-16).
	{ key = "raidwarning", label = L["Raid warnings"], default = false, noHoverRow = true,
		frames = FRAME_GROUPS.raidwarning,
		tip = L["Raid warnings and boss emotes in the middle of the screen."] },
	-- Always ticked to start with (CINE_SHOW_DEFAULT): it's what a quest or fight asks you to press.
	{ key = "extra", label = L["Extra action and zone ability"], default = false, retail = true,
		frames = { "ExtraActionBarFrame", "ZoneAbilityFrame" } },
	-- WoW Forever's gamepad mode, on the Gamepad page (page = "gamepad") rather
	-- than the Standard Frames page.
	{ key = "gamepadbars", label = L["Gamepad action bars"], default = true, retail = false, page = "gamepad",
		frames = FRAME_GROUPS.gamepadbars },
	{ key = "gamepadlegend", label = L["Button hints (top left)"], default = false, retail = false, page = "gamepad",
		frames = FRAME_GROUPS.gamepadlegend },
	-- The LB prompt under the raid-style party or raid frames (and the D-pad
	-- one while picking a member), 2026-12-16: the game hangs it on their box,
	-- which isn't faded (its members are), so it stayed up. Follows the raid
	-- frames' Players row until set (ROW_FALLBACK); hovering them brings it
	-- (noHoverRow: its fade group's row is theirs, HOVER_ROW_BY_GROUP).
	{ key = "grouptargeting", label = L["Group targeting prompt (LB)"], default = true, retail = false,
		page = "gamepad", groups = { "grouptargeting" }, noHoverRow = true,
		tip = L["The LB prompt under your raid-style party or raid frames, to pick a member with the D-pad."] },
	{ key = "gamepadreticle", label = L["Reticle (center dot)"], default = true, retail = false, page = "gamepad",
		frames = FRAME_GROUPS.gamepadreticle },
	-- The game's XP and rep bars again, used only in gamepad mode (gamepadOnly).
	-- (Split as the Menus & Info rows are, 2026-12-06: StatusBars.lua.)
	{ key = "gamepadxp", label = L["Experience bar"], default = false, retail = false,
		page = "gamepad", gamepadOnly = true, frames = { "CinematicStatusSlot1" } },
	{ key = "gamepadrep", label = L["Reputation bar"], default = false, retail = false,
		page = "gamepad", gamepadOnly = true, frames = { "CinematicStatusSlot2" } },
}
-- (Audit 2026-11-25: a row of a dev copy feature, devOnly, is taken out of the
-- player copy, which hasn't its frame. None now: Range Hint's is gone.)
if not ns.isDev then
	for i = #ns.COMBAT_SHOW, 1, -1 do
		if ns.COMBAT_SHOW[i].devOnly then table.remove(ns.COMBAT_SHOW, i) end
	end
end
-- The Action bars tab's Show while the spellbook is open (barsWithSpellbook):
-- these rows come up in CineMode while one of these windows is open, so new
-- spells can be dragged onto the bars. (Not the bar art: buttons only.)
-- The totem bar's flyout counts too, so the bars are up while picking a
-- totem from it (with the mouse or an addon's keybind).
ns.SPELLBOOK_BARS = { mainbar = true, bottomleft = true, bottomright = true, right1 = true, right2 = true,
	bar6 = true, bar7 = true, bar8 = true, pet = true, stance = true, totems = true }
ns.SPELLBOOK_WINDOWS = { "SpellBookFrame", "PlayerSpellsFrame", "MacroFrame", "MultiCastFlyoutFrame" }
function ns.SpellbookOpen()
	if not ns.db.barsWithSpellbook then return false end
	for _, name in ipairs(ns.SPELLBOOK_WINDOWS) do
		local frame = _G[name]
		if frame and frame.IsShown and frame:IsShown() then return true end
	end
	return false
end
-- Whether a row is up now for that (false with the setting off or no window open).
function ns.SpellbookBarsUp(key)
	return ns.SPELLBOOK_BARS[key] and ns.SpellbookOpen() or false
end
-- Whether a Mouseover group comes up whole with them: one holding an action
-- bar row above (the Action bars group: the bar art, micro menu, bags and XP
-- bar with the buttons, as hovering the bars brings them). The frames' pass
-- brings these groups up; /cine why asks ns.SpellbookRowUp.
function ns.SpellbookGroup(group)
	local members = group.members
	if not members then return false end
	for i = 1, #members do
		if ns.SPELLBOOK_BARS[members[i]] then return true end
	end
	return false
end
-- A row up now for that: an action bar row, or one in such a group (none
-- with the Mouseover groups page off, as for the mouse).
function ns.SpellbookRowUp(key, fighting)
	if not ns.SpellbookOpen() then return false end
	if ns.SPELLBOOK_BARS[key] then return true end
	if not ns.PageOn("mouseover") then return false end
	-- (A group working now: not Off, and its Show in row says so, ns.HoverGroupWorks.)
	local fight = fighting and true or false
	for _, group in ipairs(ns.GetHoverGroups()) do
		if ns.SpellbookGroup(group) and ns.HoverGroupWorks(group, fight) then
			for _, member in ipairs(group.members) do
				if member == key then return true end
			end
		end
	end
	return false
end
-- The Standard Frames page's sections (page) for the rows not given one
-- above. (Kept in the order above within each.)
local ROW_SECTIONS = {
	player = "units", petframe = "units", totemtimers = "units", prd = "prd", prdpower = "prd", prdmana = "prd", target = "units", tot = "units", focus = "units", focustot = "units",
	targetcircle = "highlight", selfhighlight = "highlight", -- (the marks round you and your target, 2026-11-16)
	buffs = "buffs", buffcollapse = "buffs", -- (their own section: the Buffs & Debuffs icon's Show in, 2026-11-16)
	-- (The swing timer and the Cooldown Manager: sections of their own, their
	-- icons' Show in, 2026-11-17; the Trackers' (combat) till then.)
	swing = "swingtimer", castbar = "playercast", -- (your cast bar: Unit Frames' Show in)
	meters = "combat", cooldowns = "cdm",
	cooldownsutility = "cdm", cooldownsbuffs = "cdm", cooldownsbars = "cdm", encounter = "combat",
	mirror = "combat", stopwatch = "combat", countdown = "combat",
	mainbar = "bars", art = "bars", bottomleft = "bars", bottomright = "bars",
	pet = "bars", stance = "bars", totems = "bars", extra = "bars",
	right1 = "bars", right2 = "bars", bar6 = "bars", bar7 = "bars", bar8 = "bars",
	minimap = "minimap", minimapheader = "minimap", minimaptracking = "minimap", minimapcalendar = "minimap",
	minimapzone = "minimap", minimapclock = "minimap", minimapdial = "minimap", minimapaddons = "minimap",
	minimapcompartment = "minimap", minimapcoords = "minimap", minimapmail = "minimap", belowminimap = "minimap",
	-- (The quest tracker on its own, the waypoint with the minimap: each section is an icon
	-- in its frame's band on the Interface hub, 2026-11-16. The chat window's
	-- row, "chat": its own section, the Chat icon's Show in tab.)
	quests = "quests", waypoint = "minimap", topcenter = "interface", micro = "interface", bags = "interface", xp = "interface", rep = "interface",
	durability = "interface", errors = "interface", raidwarning = "interface",
	chat = "chat", voice = "interface",
}
-- The chat window's parts with frames: its tabs and each button beside it
-- (and its background, no frame), in the chat window's section.
ns.CHAT_PART_ROWS = { "chattabs", "chatmenu", "chatchannels", "chatquickjoin", "chatfriends", "chatdeafen", "chatmute",
	"chattts" }
-- Their frames -> their rows: only those rows count for them, not the chat
-- window's (its fade group's), and only while a chat window is up (UpdateFrames).
ns.CHAT_PART_ROW = {}
for _, key in ipairs(ns.CHAT_PART_ROWS) do
	ROW_SECTIONS[key] = ROW_SECTIONS.chat
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then
			for _, name in ipairs(item.frames) do ns.CHAT_PART_ROW[name] = key end
		end
	end
end
ROW_SECTIONS.chatbackground = ROW_SECTIONS.chat
for _, item in ipairs(ns.COMBAT_SHOW) do
	item.page = item.page or ROW_SECTIONS[item.key]
end

-- The raid-style party frames' own rows: the raid frames' rows again, for the
-- Standard Frames page's Party frames (raid-style) section (page = "rsparty").
-- They only count with its "Same as raid frames" unticked (raidStylePartySame):
-- ticked, the raid frames' rows decide for those frames too (see
-- UpdateFrames), and these follow theirs until set (ROW_FALLBACK). Not the
-- target highlight or the Raid Frame Manager: one for both.
ns.RAID_STYLE_PARTY = {
	raidplayers = "rspartyplayers", raidpets = "rspartypets", raidroles = "rspartyroles", raidthreat = "rspartythreat",
	raidnames = "rspartynames", raidpetnames = "rspartypetnames", raidtitles = "rspartytitles",
	raidbuffs = "rspartybuffs", raiddebuffs = "rspartydebuffs",
}
do
	-- (hoverLabel: their names on the Mouseover page, where the raid frames'
	-- rows go by the same ones. auraFrames: only where auras fade as frames,
	-- not WoW Forever's game setting, which is the raid frames' too.)
	local HOVER_LABELS = {
		rspartyplayers = L["Raid-style party players"], rspartypets = L["Raid-style party pets"],
		rspartyroles = L["Raid-style party role icons"], rspartythreat = L["Raid-style party threat highlight"],
		rspartynames = L["Raid-style party player names"], rspartypetnames = L["Raid-style party pet names"],
		rspartytitles = L["Raid-style party title"], rspartybuffs = L["Raid-style party buffs"],
		rspartydebuffs = L["Raid-style party debuffs"],
	}
	local copies = {}
	for _, item in ipairs(ns.COMBAT_SHOW) do
		local key = ns.RAID_STYLE_PARTY[item.key]
		if key then
			local copy = {}
			for field, value in pairs(item) do copy[field] = value end
			copy.key, copy.page, copy.groups, copy.hoverLabel = key, "rsparty", { key }, HOVER_LABELS[key]
			if key == "rspartytitles" then copy.label = L["Party title"] end
			copy.auraFrames = (key == "rspartybuffs" or key == "rspartydebuffs") or nil
			copies[#copies + 1] = copy
		end
	end
	for _, copy in ipairs(copies) do
		ns.COMBAT_SHOW[#ns.COMBAT_SHOW + 1] = copy
	end
end

-- Then the Other addons, by group (their frames may have no names).
for _, known in ipairs(ns.ADDON_FRAMES) do
	ns.COMBAT_SHOW[#ns.COMBAT_SHOW + 1] = {
		key = "addon:" .. known.key, label = known.short or known.label, default = true, addon = known.addon,
		groups = { "addon:" .. known.key }, bar = known.bar,
	}
end

-- Mouseover groups (Mouseover page): frames in the same group come up
-- together when the mouse is on any of them, and with the events ticked for
-- the group. A frame can be in several groups; one in none comes up alone.
-- Groups are lists of rows: the Standard Frames rows above (with the
-- supported addons; not the Gamepad page's copy of the XP bars), a few
-- frames that have no row there, and the Advanced Frames additions
-- ("extra:<name>"). These only decide what reveals together: the fade groups
-- (FRAME_GROUPS) still drive everything else.
local HOVER_EXTRA_ROWS = {
	-- (The totem timers: a Show in row of their own now, totemtimers, 2026-12-12.)
	-- (The durability figure: a Show in row of its own now, durability, 2026-12-10.)
	{ key = "questtimer", label = L["Quest timer"], frames = { "QuestTimerFrame" } },
	{ key = "waypoint", label = L["Quest waypoint"], frames = { "SuperTrackedFrame" } },
	-- (The chat menu button: a Show in row of its own now, chatmenu, on the Chat page.)
}
ns.HOVER_ROWS = {}
local HOVER_ROW_BY_NAME = {} -- frame name -> row key (the first row listing it)
for _, list in ipairs({ HOVER_EXTRA_ROWS, ns.COMBAT_SHOW }) do
	for _, item in ipairs(list) do
		if item.key ~= "gamepadxp" and item.key ~= "gamepadrep" and not item.noHoverRow then
			ns.HOVER_ROWS[#ns.HOVER_ROWS + 1] = item
			for _, name in ipairs(item.frames or {}) do
				HOVER_ROW_BY_NAME[name] = HOVER_ROW_BY_NAME[name] or item.key
			end
		end
	end
end
-- Frames no row lists by name go with their fade group's row (the possess
-- bar with action bar 1, the minimap's clock with the minimap...); an
-- addon's or added frame's row is its fade group ("addon:<key>", "extra:<name>").
local HOVER_ROW_BY_GROUP = {
	bars = "mainbar", sidebars = "right1", player = "player", prd = "prd", prdpower = "prdpower", prdmana = "prdmana", totems = "totems", target = "target",
	party = "party",
	raidplayers = "raidplayers", raidpets = "raidpets", raidmanager = "raidmanager", flags = "flags",
	raidroles = "raidroles", raidnames = "raidnames", raidpetnames = "raidpetnames", raidtitles = "raidtitles",
	partyroles = "partyroles", partynames = "partynames", partystatus = "partystatus",
	raidbuffs = "raidbuffs", raiddebuffs = "raiddebuffs", raidthreat = "raidthreat", raidtarget = "raidtarget",
	raidready = "raidready",
	minimap = "minimap", buffs = "buffs", buffcollapse = "buffcollapse", quests = "quests", questtimer = "questtimer", misc = "durability",
	swing = "swing", castbar = "castbar", meters = "meters", cooldowns = "cooldowns", waypoint = "waypoint",
	gamepadbars = "gamepadbars", gamepadlegend = "gamepadlegend", gamepadreticle = "gamepadreticle",
	chat = "chat", barart = "mainbar", voice = "voice", encounter = "encounter",
	grouptargeting = "raidplayers", raidwarning = "raidwarning",
}
function ns.HoverRowFor(entry)
	-- (The XP and rep bars' slots: the row of the bar each shows now, StatusBars.lua.)
	return (entry.name and (ns.statusSlotRow and ns.statusSlotRow[entry.name] or HOVER_ROW_BY_NAME[entry.name])) or HOVER_ROW_BY_GROUP[entry.group] or entry.group
end

-- Where a Show in row is in the menu, as a player reads it: "Interface > Chat", the hub and
-- the icon its section is (ns.HUD_ICONS: Options.lua's table the icons are built from, reached
-- by the row's page, ROW_SECTIONS), or nil for a key with no Show in row (Mouseover's two
-- extra rows have none). The Gamepad and addon rows are icons of their own pages. Kept per
-- key (false: none): asked when a message is printed, a click on Load or a first hover, never
-- in a frame. (B45, 2026-12-16: "the HUD page", which no icon is called.)
-- (On ns: this file is at Lua's 200-local cap.)
ns.rowWhereKept = {}
function ns.RowWhere(key)
	if type(key) ~= "string" then return nil end
	local kept = ns.rowWhereKept[key]
	if kept ~= nil then return kept or nil end
	local icon
	if key:find("^addon:") then
		icon = "Addon Frames"
	else
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if item.key == key then
				local page = item.page or ROW_SECTIONS[key] or "other"
				if page == "gamepad" then
					icon = "Gamepad Frames"
				else
					for _, each in ipairs(ns.HUD_ICONS or {}) do
						for _, section in ipairs(each.keys) do
							if section == page then icon = each.label end
						end
						if icon then break end
					end
				end
				break
			end
		end
	end
	local where = icon and (L["Interface"] .. " > " .. L[icon]) or false
	ns.rowWhereKept[key] = where
	return where or nil
end

-- What to tell a player about a row they must set: its name, its place and the exact
-- id to type (/cine find row:chat takes them to it). key: a row key, or nil when no row is
-- known (the Interface page's rows then).
function ns.RowMessage(name, key)
	local label
	for _, row in ipairs(ns.HOVER_ROWS or {}) do
		if row.key == key then label = row.label end
	end
	local where = ns.RowWhere(key)
	if label and where then
		return L["%s holds frames that fade with the %s row: set it in %s, or type /cine find row:%s."]
			:format(name, label, where, key)
	end
	return L["%s holds frames that fade with rows on the Interface page: set them there."]:format(name)
end

-- The add mode's line for a frame already faded as a row (an addon's unit frames
-- standing in for the game's): the same place and id.
function ns.FollowedRowMessage(row)
	local where = ns.RowWhere(row.key)
	if where then
		return L["This frame fades with the %s row: set it in %s, or type /cine find row:%s."]
			:format(row.label, where, row.key)
	end
	return L["This frame fades with the %s row of the Interface page: set it there."]:format(row.label)
end

-- The events that can bring a group up besides the mouse ("Also bring this
-- group up for"). Each still needs its own setting on: the Chat page's peek,
-- buff peeks on the Buffs/debuffs page, the Minimap and Quest tracker pages'
-- options, the gamepad's press reveal.
ns.HOVER_TRIGGERS = {
	{ key = "chat", label = L["Chat message"], tip = L["A chat window peeking for a new message (Chat page)."] },
	{ key = "whisper", label = L["Unread whisper"],
		tip = L["An unread whisper tab, when the Chat page keeps chat up for whispers."] },
	{ key = "typing", label = L["Typing"], tip = L["Typing in chat."] },
	{ key = "aura", label = L["New buff or debuff"], tip = L["A buff or debuff peek (Buffs/debuffs page)."] },
	{ key = "ping", label = L["Minimap ping"], tip = L["A group member pinging the minimap (Minimap page)."] },
	{ key = "tracking", label = L["Tracking"],
		tip = L["While the minimap stays up for herb, mineral or other tracking (Minimap page)."] },
	{ key = "quest", label = L["Quest progress"], tip = L["Accepting a quest or progress on one (Objective tracker page)."] },
	{ key = "gamepad", label = L["Gamepad input"], gamepad = true, tip = L["Pressing a gamepad button (Gamepad Frames page)."] },
	{ key = "roster", label = L["Group joins or leaves"],
		tip = L["Someone joining or leaving your party or raid, or you joining or leaving one (Party & Raid page)."] },
	{ key = "cooldown", label = L["Cooldown recharging"], tip = L["While a spell in the Cooldown Manager is still recharging."] },
}

-- What it's like before you change anything: today's groups that do
-- something (more than one frame, or brought up by more than the mouse).
-- (preset: which default group it is, kept in the player's copy; icon: its
-- picture on the Mouseover groups page, one of HOVER_GROUP_ICONS for groups
-- you make.)
ns.HOVER_GROUPS_DEFAULT = {
	-- (reach: how far around its action bar buttons the mouse counts as on
	-- them, UI units, so the gaps between them count; copies without one of
	-- their own take their default group's, see ns.HoverGroupReach.)
	{ preset = "bars", icon = "Interface\\Icons\\INV_Sword_04", name = L["Action bars"], reach = 8,
		members = { "mainbar", "bottomleft", "bottomright", "pet", "stance", "totems", "micro", "bags", "xp", "rep" } },
	{ preset = "side", icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance", name = L["Side bars"], reach = 8,
		members = { "right1", "right2" } },
	{ preset = "bars68", icon = "Interface\\Icons\\Ability_DualWield", name = L["Action bars 6-8"], reach = 8,
		members = { "bar6", "bar7", "bar8" } },
	{ preset = "player", icon = "Interface\\Icons\\INV_Misc_Head_Human_01", name = L["Player"],
		members = { "player", "petframe", "totemtimers", "castbar" } },
	{ preset = "prd", icon = "Interface\\Icons\\Spell_Nature_Rejuvenation", name = L["Personal resource bars"],
		members = { "prd", "prdpower", "prdmana" } },
	{ preset = "target", icon = "Interface\\Icons\\Ability_Hunter_SniperShot", name = L["Target and focus"],
		members = { "target", "tot", "focus" } },
	-- (Raid-style party frames are the raid frames. The Raid Frame Manager
	-- has its own group, below: hovering them doesn't bring it up.)
	{ preset = "raid", icon = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude", name = L["Raid frames"],
		members = { "raidplayers", "raidpets", "raidroles", "raidthreat", "raidtarget", "raidready", "raidnames", "raidpetnames",
		"raidtitles", "raidbuffs", "raiddebuffs" }, triggers = { roster = true } },
	-- (The raid-style ones' own rows too: they count once set apart from the raid frames.)
	{ preset = "party", icon = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02", name = L["Party frames"],
		members = { "party", "partyroles", "partynames", "partystatus", "rspartyplayers", "rspartypets", "rspartyroles",
		"rspartythreat", "rspartynames", "rspartypetnames", "rspartytitles", "rspartybuffs", "rspartydebuffs" },
		triggers = { roster = true } },
	-- (Only out of combat: its Show in row's rule, "not combat", ns.RULE_DEFAULTS below.)
	{ preset = "raidmanager", icon = "Interface\\Icons\\Ability_Warrior_RallyingCry", name = L["Raid Frame Manager"],
		members = { "raidmanager" }, triggers = { roster = true } },
	{ preset = "minimap", icon = "Interface\\Icons\\INV_Misc_Map_01", name = L["Minimap"],
		members = { "minimap", "minimapheader", "minimapzone", "minimaptracking", "minimapcalendar", "minimapclock",
			"minimapdial", "minimapaddons", "minimapcompartment", "minimapcoords", "minimapmail", "belowminimap" },
		triggers = { ping = true, tracking = true } },
	{ preset = "buffs", icon = "Interface\\Icons\\Spell_Holy_WordFortitude", name = L["Buffs"],
		members = { "buffs", "buffcollapse" }, triggers = { aura = true } },
	{ preset = "quests", icon = "Interface\\Icons\\INV_Misc_Note_01", name = L["Objective tracker"],
		members = { "quests" }, triggers = { quest = true } },
	{ preset = "gamepad", icon = "Interface\\Icons\\INV_Gizmo_01", name = L["Gamepad action bars"],
		members = { "gamepadbars" }, triggers = { gamepad = true } },
	{ preset = "chat", icon = "Interface\\Icons\\INV_Scroll_03", name = L["Chat"],
		members = { "chat", "chattabs", "chatmenu", "chatchannels", "chatquickjoin", "chatfriends", "chatdeafen",
			"chatmute", "addon:wmIcon" }, triggers = { whisper = true, typing = true } },
	{ preset = "cooldowns", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", name = L["Cooldowns"],
		members = { "cooldowns", "cooldownsutility", "cooldownsbuffs", "cooldownsbars", "addon:fecm", "addon:fecmAuras" },
		triggers = { cooldown = true } },
}

-- The icons a group you make can have (the Mouseover groups page's picker).
ns.HOVER_GROUP_ICONS = {
	"Interface\\Icons\\INV_Misc_QuestionMark", "Interface\\Icons\\INV_Misc_Gear_01",
	"Interface\\Icons\\INV_Misc_Bag_07", "Interface\\Icons\\INV_Misc_Coin_01",
	"Interface\\Icons\\INV_Misc_Key_03", "Interface\\Icons\\INV_Misc_Rune_01",
	"Interface\\Icons\\INV_Misc_Book_09", "Interface\\Icons\\INV_Misc_Book_11",
	"Interface\\Icons\\INV_Misc_Gift_01", "Interface\\Icons\\INV_Misc_Spyglass_03",
	"Interface\\Icons\\INV_Misc_Gem_Emerald_01", "Interface\\Icons\\INV_Potion_01",
	"Interface\\Icons\\INV_Ore_Copper_01", "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
	"Interface\\Icons\\INV_Weapon_Bow_07", "Interface\\Icons\\Spell_Holy_MindVision",
	"Interface\\Icons\\Spell_Holy_HolyBolt", "Interface\\Icons\\Spell_Holy_PowerWordShield",
	"Interface\\Icons\\Spell_Fire_FlameBolt", "Interface\\Icons\\Spell_Frost_FrostBolt02",
	"Interface\\Icons\\Spell_Shadow_ShadowBolt", "Interface\\Icons\\Spell_Nature_Lightning",
	"Interface\\Icons\\Spell_Nature_HealingTouch", "Interface\\Icons\\Spell_Nature_Regeneration",
	"Interface\\Icons\\Spell_Nature_Polymorph", "Interface\\Icons\\Spell_Arcane_Blink",
	"Interface\\Icons\\Ability_Warrior_BattleShout", "Interface\\Icons\\Ability_Rogue_Sprint",
	"Interface\\Icons\\Ability_Stealth", "Interface\\Icons\\Ability_Ambush",
	"Interface\\Icons\\Ability_Mount_RidingHorse", "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
	"Interface\\Icons\\Trade_Engineering", "Interface\\Icons\\Trade_Fishing",
	"Interface\\Icons\\Trade_Alchemy", "Interface\\Icons\\Trade_BlackSmithing",
	"Interface\\Icons\\Trade_Tailoring", "Interface\\Icons\\Trade_Herbalism",
	"Interface\\Icons\\Trade_Mining", "Interface\\Icons\\INV_BannerPVP_01",
	"Interface\\Icons\\Spell_Shadow_AntiShadow", "Interface\\Icons\\Spell_Holy_Renew",
	"Interface\\Icons\\Spell_Holy_FlashHeal", "Interface\\Icons\\Spell_Holy_GreaterHeal",
	"Interface\\Icons\\Spell_Holy_Resurrection", "Interface\\Icons\\Spell_Holy_SealOfMight",
	"Interface\\Icons\\Spell_Holy_DivineIntervention", "Interface\\Icons\\Spell_Holy_Heal",
	"Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_MagicalSentry",
	"Interface\\Icons\\Spell_Holy_SealOfSacrifice", "Interface\\Icons\\Spell_Fire_Fireball02",
	"Interface\\Icons\\Spell_Fire_FireArmor", "Interface\\Icons\\Spell_Fire_SelfDestruct",
	"Interface\\Icons\\Spell_Fire_Fire", "Interface\\Icons\\Spell_Fire_SoulBurn",
	"Interface\\Icons\\Spell_Fire_Immolation", "Interface\\Icons\\Spell_Fire_Volcano",
	"Interface\\Icons\\Spell_Frost_FrostNova", "Interface\\Icons\\Spell_Frost_IceStorm",
	"Interface\\Icons\\Spell_Frost_FrostArmor02", "Interface\\Icons\\Spell_Frost_SummonWaterElemental",
	"Interface\\Icons\\Spell_Frost_ChainsOfIce", "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
	"Interface\\Icons\\Spell_Shadow_DeathCoil", "Interface\\Icons\\Spell_Shadow_Teleport",
	"Interface\\Icons\\Spell_Shadow_Haunting", "Interface\\Icons\\Spell_Shadow_RaiseDead",
	"Interface\\Icons\\Spell_Shadow_SummonImp", "Interface\\Icons\\Spell_Shadow_Metamorphosis",
	"Interface\\Icons\\Spell_Shadow_Possession", "Interface\\Icons\\Spell_Shadow_Twilight",
	"Interface\\Icons\\Spell_Shadow_Charm", "Interface\\Icons\\Spell_Nature_StarFall",
	"Interface\\Icons\\Spell_Nature_Rejuvenation", "Interface\\Icons\\Spell_Nature_Thorns",
	"Interface\\Icons\\Spell_Nature_Cyclone", "Interface\\Icons\\Spell_Nature_Invisibilty",
	"Interface\\Icons\\Spell_Nature_TimeStop", "Interface\\Icons\\Spell_Nature_ResistNature",
	"Interface\\Icons\\Spell_Nature_WispSplode", "Interface\\Icons\\Spell_Nature_MoonKey",
	"Interface\\Icons\\Spell_Nature_Sleep", "Interface\\Icons\\Spell_Nature_SpiritWolf",
	"Interface\\Icons\\Spell_Nature_LightningShield", "Interface\\Icons\\Spell_Nature_Earthquake",
	"Interface\\Icons\\Spell_Arcane_PortalStormWind", "Interface\\Icons\\Spell_Arcane_PortalOrgrimmar",
	"Interface\\Icons\\Spell_Arcane_StarFire", "Interface\\Icons\\Spell_Arcane_MindMastery",
	"Interface\\Icons\\Spell_Magic_PolymorphChicken", "Interface\\Icons\\Spell_Magic_LesserInvisibilty",
	"Interface\\Icons\\Ability_Hunter_SniperShot", "Interface\\Icons\\Ability_Hunter_EagleEye",
	"Interface\\Icons\\Ability_Hunter_Pet_Bear", "Interface\\Icons\\Ability_Hunter_Pet_Cat",
	"Interface\\Icons\\Ability_Hunter_Pet_Owl", "Interface\\Icons\\Ability_Hunter_Pet_Raptor",
	"Interface\\Icons\\Ability_Druid_CatForm", "Interface\\Icons\\Ability_Racial_BearForm",
	"Interface\\Icons\\Ability_Druid_TravelForm", "Interface\\Icons\\Ability_Druid_AquaticForm",
	"Interface\\Icons\\Ability_Warrior_DefensiveStance", "Interface\\Icons\\Ability_Warrior_Charge",
	"Interface\\Icons\\Ability_Warrior_Sunder", "Interface\\Icons\\Ability_Rogue_Eviscerate",
	"Interface\\Icons\\Ability_Rogue_FeignDeath", "Interface\\Icons\\Ability_Rogue_Disguise",
	"Interface\\Icons\\Ability_Mount_WhiteTiger", "Interface\\Icons\\Ability_Mount_JungleTiger",
	"Interface\\Icons\\Ability_Mount_Raptor", "Interface\\Icons\\Ability_Mount_Kodo_01",
	"Interface\\Icons\\Ability_Mount_MountainRam", "Interface\\Icons\\Ability_Mount_Undeadhorse",
	"Interface\\Icons\\Ability_Mount_NightmareHorse", "Interface\\Icons\\Ability_Parry",
	"Interface\\Icons\\Ability_DualWield", "Interface\\Icons\\Ability_ThunderBolt",
	"Interface\\Icons\\Ability_Racial_Cannibalize", "Interface\\Icons\\Racial_Orc_BerserkerStrength",
	"Interface\\Icons\\Racial_Troll_Berserk", "Interface\\Icons\\INV_Misc_Head_Dragon_01",
	"Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", "Interface\\Icons\\INV_Misc_Fish_02",
	"Interface\\Icons\\INV_Drink_05", "Interface\\Icons\\INV_Misc_Map_01",
	"Interface\\Icons\\INV_Misc_Note_01", "Interface\\Icons\\INV_Misc_Lantern_01",
	"Interface\\Icons\\INV_Misc_Orb_01", "Interface\\Icons\\INV_Misc_Shovel_01",
	"Interface\\Icons\\INV_Misc_Flower_02", "Interface\\Icons\\INV_Misc_Dice_01",
	"Interface\\Icons\\INV_Misc_Drum_01", "Interface\\Icons\\INV_Misc_Horn_01",
	"Interface\\Icons\\INV_Misc_Bell_01", "Interface\\Icons\\INV_Misc_MonsterClaw_04",
	"Interface\\Icons\\INV_Misc_PocketWatch_01", "Interface\\Icons\\INV_Ammo_Arrow_01",
	"Interface\\Icons\\INV_Sword_39", "Interface\\Icons\\INV_Axe_09",
	"Interface\\Icons\\INV_Mace_01", "Interface\\Icons\\INV_Staff_13",
	"Interface\\Icons\\INV_Wand_07", "Interface\\Icons\\INV_Shield_06",
	"Interface\\Icons\\INV_Helmet_03", "Interface\\Icons\\INV_Chest_Plate06",
	"Interface\\Icons\\INV_Jewelry_Ring_03", "Interface\\Icons\\INV_Crown_01",
	"Interface\\Icons\\INV_Hammer_16", "Interface\\Icons\\INV_Mushroom_11",
	"Interface\\Icons\\INV_Fabric_Linen_01", "Interface\\Icons\\INV_Misc_Gem_Ruby_01",
	"Interface\\Icons\\INV_Enchant_EssenceMagicLarge", "Interface\\Icons\\INV_Torch_Lit",
	"Interface\\Icons\\INV_Scroll_03", "Interface\\Icons\\INV_Misc_Ribbon_01",
	"Interface\\Icons\\INV_Misc_Bomb_02", "Interface\\Icons\\INV_Gizmo_02",
	"Interface\\Icons\\INV_Box_01", "Interface\\Icons\\INV_Misc_Bag_10",
	"Interface\\Icons\\INV_Misc_Coin_02", "Interface\\Icons\\INV_BannerPVP_02",
	"Interface\\Icons\\Trade_BrewPoison", "Interface\\Icons\\Trade_Engraving",
	"Interface\\Icons\\Trade_LeatherWorking",
}

do
	-- The default group a group is (its preset; copies made before presets
	-- were kept are found by name), or nil for one you made.
	local byPreset, byName = {}, {}
	for _, group in ipairs(ns.HOVER_GROUPS_DEFAULT) do
		byPreset[group.preset], byName[group.name] = group, group
	end
	function ns.HoverGroupPreset(group)
		return (group.preset and byPreset[group.preset]) or (not group.preset and byName[group.name]) or nil
	end

	-- What a setting picking groups saves for one: a default group's preset
	-- (kept through renames), or the name of one you made.
	function ns.HoverGroupId(group)
		local preset = ns.HoverGroupPreset(group)
		return preset and preset.preset or group.name
	end

	-- A group's Show in row's key ("hover:" and its preset, or its name for
	-- one you made): its ticks and rule live under it, like any row's. Kept
	-- per group while its id stays the same (a new string each ask was garbage,
	-- asked every pass). A renamed group of yours moves its row's settings to
	-- the new key: ns.RenameHoverGroupRow.
	local rowKeys, rowKeyIds = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	function ns.HoverGroupRowKey(group)
		local id = ns.HoverGroupId(group) or ""
		if rowKeyIds[group] ~= id then
			rowKeyIds[group], rowKeys[group] = id, "hover:" .. id
		end
		return rowKeys[group]
	end

	-- A group's icon: the one picked for it, else a default group's own.
	function ns.HoverGroupIcon(group)
		local preset = ns.HoverGroupPreset(group)
		return group.icon or preset and preset.icon or ns.HOVER_GROUP_ICONS[1]
	end

	-- A group's hover reach around action bar buttons: its own, else a
	-- default group's, else none.
	function ns.HoverGroupReach(group)
		local preset = ns.HoverGroupPreset(group)
		return group.reach or preset and preset.reach or 0
	end

	-- How long a group stays after the mouse leaves it: its own (group.stay,
	-- seconds; 0 goes at once), else base, the page's Stays after mouseover.
	function ns.HoverGroupHold(group, base)
		return group.stay and ns.HoldTime("mouseoverHold", group.stay) or base
	end
	-- The same for a row, by the longest of the groups it's in (but the ones
	-- left out now: groupOn[group] false), else base. Asked only of a frame the mouse is on.
	function ns.HoverRowHold(row, groupOn, base)
		local longest
		for _, group in ipairs(ns.PageOn("mouseover") and ns.GetHoverGroups() or {}) do
			if groupOn[group] then
				for _, key in ipairs(group.members) do
					if key == row then
						longest = math.max(longest or 0, ns.HoverGroupHold(group, base))
						break
					end
				end
			end
		end
		return longest or base
	end

	-- An icon no group has yet (for a new one), else the first.
	function ns.UnusedHoverGroupIcon()
		local used = {}
		for _, group in ipairs(ns.GetHoverGroups()) do used[ns.HoverGroupIcon(group)] = true end
		for i = 2, #ns.HOVER_GROUP_ICONS do
			if not used[ns.HOVER_GROUP_ICONS[i]] then return ns.HOVER_GROUP_ICONS[i] end
		end
		return ns.HOVER_GROUP_ICONS[1]
	end
end

-- The groups in use: the player's (db.hoverGroups), or the defaults until
-- they change them.
function ns.GetHoverGroups()
	return ns.db.hoverGroups or ns.HOVER_GROUPS_DEFAULT
end

-- The Raid Frame Manager's group works only out of combat (it was "Only out
-- of combat", its when = "calm"): its Show in row's rule, where a row has none.
ns.RULE_DEFAULTS["hover:raidmanager"] = "not combat"

do
	-- Whether a group works now: not Off, and its Show in row (key "hover:..",
	-- the grids' ticks or its rule) says so: Always, In combat, the places,
	-- Out of combat. (fight: really in a fight, not the Calm Timer after one:
	-- the rule's "combat" is the fight alone, as the old "Only out of combat"
	-- was. No tick and no rule at all: Always, ns.IsCineShowOn.) One answer a
	-- pass: the rule's compiled test (ns.RuleTest) and the ticks' own tests, no
	-- strings made. The shared facts, handed out as the fight alone says.
	local tickTests
	local function TickTests()
		-- (Made on the first ask: the words and lists are all there by then.)
		tickTests = {
			{ ns.IsCombatShowOn, ns.RULE_WORDS.combat }, { ns.IsQuietShowOn, ns.RULE_WORDS.nocombat },
			{ ns.IsCamShowOn, ns.RULE_WORDS.camera }, { ns.IsEnemyShowOn, ns.RULE_WORDS.enemy },
			{ ns.IsFriendlyShowOn, ns.RULE_WORDS.friendly },
		}
		for _, place in ipairs(ns.PLACE_SHOW) do
			local field = ns.RULE_WORDS[place.list == "bgShow" and "bg" or place.list == "worldShow" and "world"
				or place.list == "cityShow" and "city" or place.list == "groupShow" and "group" or "instance"]
			tickTests[#tickTests + 1] = { function(key) return ns.IsPlaceShowOn(place.list, key) end, field }
		end
		return tickTests
	end
	-- The old When button's words as Show in rules: "Only out of combat" (when =
	-- "calm") was the fight flag alone, so "not combat" with the rule's combat
	-- the fight alone says (ns.RuleFactsFor); "Only in combat" "combat"; Any
	-- time none.
	function ns.HoverWhenRule(when)
		return when == "calm" and "not combat" or when == "combat" and "combat" or nil
	end
	-- A group of settings (the live ones, a saved profile's, a reset point's)
	-- with a when: its Show in row's rule written, the when dropped (Migrations.lua
	-- does every one once; a group that still has one, from an old shared
	-- profile string or a profile saved before, is carried the first time it's
	-- asked). The Raid Frame Manager's default rule is "not combat": a copy of
	-- the groups with no when there said Any time, so its row gets an empty rule
	-- (no rule, "" stays: Core.lua seeds only a nil one). A rule the player
	-- has made themselves is left.
	function ns.CarryHoverWhen(settings, group)
		local rule = ns.HoverWhenRule(group.when)
		local preset = ns.HoverGroupPreset(group)
		if rule or (preset and preset.preset == "raidmanager") then
			local key = ns.HoverGroupRowKey(group)
			settings.frameRules = settings.frameRules or {}
			local was = settings.frameRules[key]
			if was == nil or was == "" or was == ns.RULE_DEFAULTS[key] then
				settings.frameRules[key] = rule or ""
			end
		end
		group.when = nil
	end

	function ns.HoverGroupWorks(group, fight)
		if group.off then return false end
		if group.when ~= nil then
			ns.CarryHoverWhen(ns.db, group)
			if ns.BumpSettings then ns.BumpSettings() end
		end
		local key = ns.HoverGroupRowKey(group)
		local test = ns.RuleTest(key)
		if not test and ns.IsCineShowOn(key) then return true end
		-- (The facts only for a group that isn't just Always, handed out as the
		-- fight alone says each time: other callers set them as the Calm Timer
		-- does too, ns.RuleFacts's cheap path inside its hold.)
		local facts = ns.RuleFacts(fight, fight)
		if test then return test(facts) and true or false end
		for _, each in ipairs(tickTests or TickTests()) do
			if each[2] and facts[each[2]] and each[1](key) then return true end
		end
		return false
	end

	-- Whether the mouse brings nothing up for a row: it's in a group or more,
	-- and every one of them is turned Off. (In no group, a deleted one's: it
	-- comes up on its own, as it always did. Off and On: the On one's.) Asked
	-- only of a frame the mouse is on.
	function ns.HoverRowBlocked(row)
		local groups, grouped = ns.GetHoverGroups(), false
		for _, group in ipairs(groups) do
			local members = group.members
			for i = 1, members and #members or 0 do
				if members[i] == row then
					if not group.off then return false end
					grouped = true
					break
				end
			end
		end
		return grouped
	end

	-- A group of yours renamed: its Show in row's settings go with it, to the
	-- new key (the ticks' lists, the rule, what it follows and its opacity).
	local LISTS = { "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow", "worldShow",
		"cityShow", "groupShow", "instanceShow", "frameRules", "rowFollow", "rowHiddenAlpha", "rowWas" }
	function ns.RenameHoverGroupRow(settings, from, to)
		if from == to then return end
		for _, list in ipairs(LISTS) do
			local t = settings[list]
			if type(t) == "table" and t[from] ~= nil and t[to] == nil then
				t[to], t[from] = t[from], nil
			end
		end
	end
end
-- Whether any working group comes up for this event (a trigger's key): else
-- the page with that event's settings says so. (Asked as that page refreshes.)
function ns.HoverEventUsed(key)
	if not ns.PageOn("mouseover") then return false end
	for _, group in ipairs(ns.GetHoverGroups()) do
		if not group.off and group.triggers and group.triggers[key] and #(group.members or {}) > 0 then return true end
	end
	return false
end

-- A copy of the groups in use, to change (the Mouseover page's first edit).
function ns.CopyHoverGroups()
	local copy = {}
	for _, group in ipairs(ns.GetHoverGroups()) do
		local members, triggers = {}, {}
		for i, key in ipairs(group.members or {}) do members[i] = key end
		for key, on in pairs(group.triggers or {}) do triggers[key] = on end
		-- (Its frames' unticked parts, row key -> { part = true }: none, every part.)
		local parts
		for key, off in pairs(group.parts or {}) do
			parts = parts or {}
			parts[key] = {}
			for part in pairs(off) do parts[key][part] = true end
		end
		local preset = ns.HoverGroupPreset(group)
		copy[#copy + 1] = { name = group.name, members = members, triggers = triggers, parts = parts,
			off = group.off, preset = preset and preset.preset or nil, icon = group.icon, stay = group.stay, keyId = group.keyId,
			-- (A default group's own reach isn't copied: it follows the default.)
			reach = not (preset and group.reach == preset.reach) and group.reach or nil }
	end
	return copy
end

-- Whether an option belongs on this client, for the options pages to skip
-- the rest: retail = true or false limits it to retail or to Classic clients.
-- Otherwise an option about frames needs one of them to exist. (Frames made
-- later, like the swing timer, are marked by client instead, since the pages
-- are built as the addon loads.)
function ns.OptionAvailable(item)
	if item.retail ~= nil then
		return item.retail == ns.isRetail
	end
	-- (Frames from an addon that loads later don't exist yet.)
	if item.addon then
		return ns.AddOnInstalled(item.addon)
	end
	if item.frames then
		for _, name in ipairs(item.frames) do
			if _G[name] then
				return true
			end
		end
		return false
	end
	return true
end

-- When an enemy is targeted out of combat, a separate list applies
-- (db.targetShow); by default just the target and its target.
local TARGET_SHOW_DEFAULT = { target = true, tot = true }
-- Enemy targeted: also the action bars, buffs and the like.
local ENEMY_SHOW_DEFAULT = {
	player = true, prd = true, prdpower = true, target = true, tot = true, focus = true, buffs = true,
	mainbar = true,
	bottomleft = true, bottomright = true, pet = true, stance = true, totems = true, micro = true, bags = true, xp = true, rep = true,
	gamepadbars = true, gamepadreticle = true,
}
-- Other addons' frames too.
for _, known in ipairs(ns.ADDON_FRAMES) do
	ENEMY_SHOW_DEFAULT["addon:" .. known.key] = true
end

-- Gamepad mode on. On WoW Forever: its gamepad bars are showing (the game
-- shows and hides them; the fade only sets their alpha). GamePadEnable stays
-- on there with the gamepad UI off, so it can't tell. Retail has no gamepad
-- UI of its own: the setting it is.
function ns.IsGamePadOn()
	if not ns.isRetail then
		local bar = _G.GamepadMainActionBarFrame
		return bar ~= nil and ns.Flag(bar:IsShown())
	end
	return C_GamePad ~= nil and GetCVarBool("GamePadEnable")
end

-- WoW Forever's gamepad UI on (the game's own switch, as its Edit Mode reads it: its layouts go by it), not
-- whether its bar is showing (hidden in a vehicle, say). Retail: no gamepad UI of its own, false.
-- Cost: one call to the game, no garbage.
function ns.GamepadUIOn()
	if ns.isRetail then return false end
	local input = _G.InputUtil
	if not (input and input.IsGamepadUIEnabled) then return false end
	local ok, on = pcall(input.IsGamepadUIEnabled)
	return ok and on == true -- (the game's answer is a boolean; anything else isn't it)
end

-- The frame the controller is in (Forever's gamepad UI: view buffs, the quest tracker, a chat window), so the
-- frames' pass can bring it up as the mouse on it would: faded, you couldn't see what you were picking
-- (2026-12-19). nil with none, or the gamepad UI off. Cost: two calls to the game, no garbage.
function ns.PadFocusFrame()
	if not ns.GamepadUIOn() then return nil end
	local nav = _G.SmartNavigation
	if not (nav and nav.GetActiveFrame) then return nil end
	local ok, frame = pcall(nav.GetActiveFrame, nav)
	return ok and frame or nil
end

-- Frames added on the Advanced Frames page ("extra:<name>") start out with
-- nothing ticked: faded the whole time in CineMode until their row says.
local function IsExtraKey(key)
	return key:find("^extra:") ~= nil
end

-- Rows that take another row's tick in a column until given their own: the
-- bar art follows action bar 1, the pet portrait yours, the focus's target of target the focus, the bags the micro menu
-- and the minimap header and its buttons the minimap, so profiles and lists
-- from before it was a row (the Cooldown Manager profile's: no action bars) still hold.
local ROW_FALLBACK = {
	art = "mainbar", petframe = "player", totemtimers = "player", prdpower = "prd", focustot = "focus", minimapheader = "minimap", minimaptracking = "minimap", minimapcalendar = "minimap",
	minimapzone = "minimap", minimapclock = "minimap", minimapdial = "minimap", minimapaddons = "minimap",
	minimapcompartment = "minimap", minimapcoords = "minimap", minimapmail = "minimap", bags = "micro",
	belowminimap = "minimap", topcenter = "quests",
	chattabs = "chat", chatmenu = "chat", chatchannels = "chat", chatquickjoin = "chat", chatfriends = "chat",
	chatdeafen = "chat", chatmute = "chat", chatbackground = "chat", chattts = "chat",
	-- (The gamepad LB prompt under the raid frames goes with them, 2026-12-16.)
	grouptargeting = "raidplayers",
	cooldownsutility = "cooldowns", cooldownsbuffs = "cooldowns", cooldownsbars = "cooldowns",
	["addon:fecmAuras"] = "addon:fecm",
	-- (The XP and rep bars, one row till 2026-12-06: the Reputation bar row
	-- follows the Experience bar's until set, StatusBars.lua.)
	rep = "xp", gamepadrep = "gamepadxp",
}
-- (And the raid-style party frames' rows the raid frames'.)
for raidKey, key in pairs(ns.RAID_STYLE_PARTY) do
	ROW_FALLBACK[key] = raidKey
end
-- (And other addons' rows set to follow a row (follows, AddonSupport.lua):
-- RestedXP's guide, which stood in for the quest tracker on its row.)
for _, known in ipairs(ns.ADDON_FRAMES) do
	if known.follows then
		ROW_FALLBACK["addon:" .. known.key] = known.follows
	end
end
-- (For the settings: ticking a row gives those that follow it ticks of their own first, GridRows.lua.)
ns.ROW_FALLBACK = ROW_FALLBACK

-- Rows that follow one to start with: the totem timers the Player frame, which
-- they sit in (2026-12-12: today's look kept till the row's given settings of
-- its own; elsewhere, ns.StartTotemTimers). Nothing's saved for it; false in
-- db.rowFollow: its own settings.
ns.FOLLOW_DEFAULTS = { totemtimers = "player" }
-- The row it follows, or nil: the one way to read db.rowFollow.
function ns.RowLeader(key)
	local follow = ns.db.rowFollow
	local leader = follow and follow[key]
	if leader == nil then return ns.FOLLOW_DEFAULTS[key] end
	return leader or nil
end
-- Sets it (nil: none). A row that followed one to start with takes that row's
-- rule and opacity along the first time, as it takes its ticks (ROW_FALLBACK).
function ns.SetRowLeader(key, leader)
	local db, start = ns.db, ns.FOLLOW_DEFAULTS[key]
	if leader == nil and start then
		if db.rowFollow[key] == nil then
			local from = ns.FollowKey(key)
			for _, list in ipairs({ "frameRules", "rowHiddenAlpha" }) do
				if db[list][key] == nil then db[list][key] = db[list][from] end
			end
		end
		leader = false
	end
	db.rowFollow[key] = leader
end
-- Whether the totem timers fade apart from the player frame they sit in.
function ns.TotemTimersApart()
	return ns.RowLeader("totemtimers") ~= "player"
end

-- A row set to follow another (a grid's Follow column: db.rowFollow, key ->
-- the row it follows) shows when that one does: its ticks and rule are
-- that row's, through a chain of them; its own are kept for when it stops.
-- Gives the row whose settings decide (key itself when it follows none).
function ns.FollowKey(key)
	-- (ns.RowLeader's answer read here: asked of every row, many times a pass.)
	local follow = ns.db.rowFollow
	local leader = follow and follow[key]
	if leader == nil then leader = ns.FOLLOW_DEFAULTS[key] end
	if not leader then return key end
	for _ = 1, 10 do -- (a loop, which the menu doesn't offer, ends here)
		local after = ns.RowLeader(leader)
		if not after or after == key then return leader end
		leader = after
	end
	return leader
end

-- Rows shown or hidden by their key (Keybinds page, Frames tab):
-- db.frameForce, row key -> "hide" or "show", the account's (Profiles.lua's
-- GLOBAL_KEYS), cleared at a reload unless Reset frame keys after a reload
-- is unticked (Core.lua). The key flips what you see: up, it hides;
-- hidden (by its key or its row), it shows. Either wins over the row's ticks,
-- rules, hover and peeks, in CineMode and out, and takes the rows that go
-- with it (the minimap's clock, header and buttons with the minimap; a row
-- set to follow it). The Frames tab's button hands them all back to their rows.
-- One key button for them all: each row's binding clicks it with the row's
-- key as the mouse button ("CLICK CinematicFrameKey:minimap").
--
-- Key groups (the same tab, db.keyGroups, the account's): a name and a list
-- of rows, a key of their own ("CLICK CinematicFrameKey:g3", g and the
-- group's id). Its key shows or hides exactly those rows, not the ones that
-- go with them: a group of the Minimap alone leaves its zone name and clock
-- to their rows. Its state is db.frameForce["g3"]. A row both in a group and
-- with a key of its own, or in two groups, goes with the key pressed last
-- (db.frameForceAt, key -> press number, cleared with db.frameForce).
ns.FRAME_KEY_BUTTON = "CinematicFrameKey"
do
	-- (row/frame name/group -> "hide" or "show"; handledGroups: groups with a
	-- frame hidden, faded with their page off too; rowsBy, namesBy, groupsBy:
	-- the same keys -> the key group's name doing it, for Inspect)
	local forcedRows, forcedNames, forcedGroups, handledGroups, NONE = {}, {}, {}, {}, {}
	local rowsBy, namesBy, groupsBy = {}, {}, {}
	-- (key's state, or that of a row it goes with; and the key that has it)
	local function Forced(key)
		local force = ns.db.frameForce
		for _ = 1, 10 do
			if not key then return nil end
			if force[key] then return force[key], key end
			key = ns.RowLeader(key) or ROW_FALLBACK[key]
		end
		return nil
	end
	-- (A row: the Standard Frames rows, or the Mouseover groups' few more,
	-- as a key group can hold any row a Mouseover group can.)
	local function ItemOf(key)
		for _, each in ipairs(ns.COMBAT_SHOW) do
			if each.key == key then return each end
		end
		for _, each in ipairs(ns.HOVER_ROWS) do
			if each.key == key then return each end
		end
	end
	-- The key groups (db.keyGroups), and the one with id.
	function ns.KeyGroups()
		return ns.db and ns.db.keyGroups or NONE
	end
	local function GroupOf(id)
		for _, group in ipairs(ns.KeyGroups()) do
			if group.id == id then return group end
		end
	end
	-- A group key's id ("g3" -> 3), or nil for a row's key.
	local function GroupId(key)
		local id = type(key) == "string" and key:match("^g(%d+)$")
		return id and tonumber(id)
	end
	ns.KeyGroupId = GroupId
	-- A Hover Group's key ("h3": keyId 3, set when it first gets a key on the Mouseover
	-- page): the same press as a key group's, on the rows of that group. nil for others.
	local function HoverKeyId(key)
		local id = type(key) == "string" and key:match("^h(%d+)$")
		return id and tonumber(id)
	end
	local function HoverKeyGroup(id)
		for _, group in ipairs(ns.GetHoverGroups()) do
			if group.keyId == id then return group end
		end
	end
	-- Sets a row's frames and groups to state (by: a key group's name, or nil).
	local function Apply(item, state, by)
		ns.frameForceOn = true
		forcedRows[item.key], rowsBy[item.key] = state, by
		for _, name in ipairs(item.frames or NONE) do
			forcedNames[name], namesBy[name] = state, by
			-- (and its fade group, so it's handled with its page off: GroupHandled)
			if state == "hide" then
				for group, names in pairs(FRAME_GROUPS) do
					for _, each in ipairs(names) do
						if each == name then handledGroups[group] = true end
					end
				end
			end
		end
		for _, group in ipairs(item.groups or NONE) do
			forcedGroups[group], groupsBy[group] = state, by
			if state == "hide" then handledGroups[group] = true end
		end
	end
	-- The frames and groups of the rows forced now, worked out when a key is
	-- pressed (or the settings load): the frame pass only looks them up.
	function ns.RefreshFrameForce()
		wipe(forcedRows) wipe(forcedNames) wipe(forcedGroups) wipe(handledGroups)
		wipe(rowsBy) wipe(namesBy) wipe(groupsBy)
		ns.frameForceOn = nil
		ns.frameForceStamp = (ns.frameForceStamp or 0) + 1 -- (SyncSwitches: frames picked up or let go)
		-- (The frames pass at once, Core.lua: a key without a modifier waited for
		-- its timer, one with a modifier only came at once from the modifier
		-- held, which no longer counts. 2026-12-02.)
		ns.framesWake = "frame key"
		if ns.WakeTick then ns.WakeTick("frame key") end -- (the tick asleep, Core.lua: at once)
		local force = ns.db and ns.db.frameForce
		if not force or not next(force) then return end
		local at = ns.db.frameForceAt or NONE
		-- Rows' own keys (and the rows that go with them)...
		local rowAt = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do
			local state, from = Forced(item.key)
			if state then
				Apply(item, state)
				rowAt[item.key] = at[from] or 0
			end
		end
		-- ...then the key groups, oldest press first: each over the rows
		-- pressed before it.
		local pressed = {}
		for _, group in ipairs(ns.KeyGroups()) do
			local key = "g" .. tostring(group.id)
			if force[key] then pressed[#pressed + 1] = { group = group, state = force[key], at = at[key] or 0 } end
		end
		-- (The Hover Groups with a key: the same, by "h<keyId>".)
		for _, group in ipairs(ns.GetHoverGroups()) do
			local key = group.keyId and "h" .. tostring(group.keyId)
			if key and force[key] then pressed[#pressed + 1] = { group = group, state = force[key], at = at[key] or 0 } end
		end
		table.sort(pressed, function(a, b) return a.at < b.at end)
		for _, each in ipairs(pressed) do
			for _, member in ipairs(each.group.members or NONE) do
				local item = ItemOf(member)
				if item and not (rowAt[member] and rowAt[member] > each.at) then
					Apply(item, each.state, each.group.name or "")
					rowAt[member] = each.at
				end
			end
		end
		-- (The pin key on a frame with no row, a custom or an addon's: "n:<frame name>", or
		-- "G:<its group>" for one with no name. "p:<id>" is a frame that fades itself
		-- (ns.RegisterPin), which reads its own key.)
		for key, state in pairs(force) do
			local kind, rest = key:match("^([nG]):(.+)$")
			if kind == "n" then
				ns.frameForceOn = true
				forcedNames[rest], namesBy[rest] = state, nil
			elseif kind == "G" then
				ns.frameForceOn = true
				forcedGroups[rest], groupsBy[rest] = state, nil
			end
		end
	end
	-- The key group's name when a managed frame is shown or hidden by one,
	-- else nil (Inspect's Why.lua).
	function ns.FrameForcedBy(entry)
		if not ns.frameForceOn then return nil end
		if entry.name and forcedNames[entry.name] then return namesBy[entry.name] end
		if forcedGroups[entry.group] then return groupsBy[entry.group] end
		if entry.rspGroup and forcedGroups[entry.rspGroup] then return groupsBy[entry.rspGroup] end
		local row = followsRow[entry.frame]
		return row and rowsBy[row] or nil
	end
	-- "hide" or "show" when a managed frame is forced by a row's key, else
	-- false (Inspect's Why.lua, the recorder).
	function ns.FrameForced(entry)
		if not ns.frameForceOn then return false end
		return (entry.name and forcedNames[entry.name]) or forcedGroups[entry.group]
			or (entry.rspGroup and forcedGroups[entry.rspGroup])
			or (followsRow[entry.frame] and forcedRows[followsRow[entry.frame]]) or false
	end
	-- The frame pass: its target alpha as its key has it.
	function ns.FrameForcedTarget(entry, target)
		local state = ns.FrameForced(entry)
		if state == "hide" then return 0 end
		if state == "show" then return 1 end
		return target
	end
	-- (A group with a frame hidden by its key: GroupHandled, page off or not.)
	-- (In a shared group only the frame itself: the bags hidden by their key
	-- had the action bars fade with their own section, or the HUD, off.)
	function ns.FrameGroupForced(group, name)
		if name and ns.SHARED_GROUPS[group] then return forcedNames[name] == "hide" end
		return handledGroups[group] or false
	end
	-- "hide", "show" or nil: a row's own key's state (the Frames tab's labels).
	function ns.FrameKeyState(key)
		return ns.db and ns.db.frameForce and ns.db.frameForce[key] or nil
	end
	-- Whether a row's frames are up now: any of its managed frames at more
	-- than half. None managed (its page off, or not found yet): as the game
	-- has it, up.
	local function Has(list, value)
		for _, each in ipairs(list or NONE) do
			if each == value then return true end
		end
		return false
	end
	local function RowUp(item)
		local any = false
		for _, entry in ipairs(ns.managed) do
			local mine = (entry.name and Has(item.frames, entry.name)) or Has(item.groups, entry.group)
			if mine then
				any = true
				if (entry.alpha or 1) > 0.5 then return true end
			end
		end
		return not any
	end
	-- The next press number (db.frameForceAt: the key pressed last wins).
	local function Stamp(key)
		local at = ns.db.frameForceAt or {}
		ns.db.frameForceAt = at
		local top = 0
		for other, n in pairs(at) do
			if ns.db.frameForce[other] and n > top then top = n end
		end
		at[key] = top + 1
	end
	local function Changed()
		ns.RefreshFrameForce()
		ns.framesSettled = false -- (the frame pass runs next tick, in CineMode or out)
		ns.framesWake = "frame key"
		if ns.WakeTick then ns.WakeTick("frame key") end -- (the tick asleep, Core.lua: at once)
		if ns.RefreshKeybindsPage then ns.RefreshKeybindsPage() end
	end
	-- A key group's key pressed: any of its rows up now, they all hide; all
	-- hidden, they all show. (Pressed before: the other way from last time.)
	local function ToggleGroup(id, hover)
		local group = hover and HoverKeyGroup(id) or not hover and GroupOf(id)
		if not group or not ns.db then return end
		local key = (hover and "h" or "g") .. tostring(id)
		ns.db.frameForce = ns.db.frameForce or {}
		local state = ns.db.frameForce[key]
		local hide
		if state then
			hide = state == "show"
		else
			hide = false
			for _, member in ipairs(group.members or NONE) do
				local item = ItemOf(member)
				if item and RowUp(item) then hide = true break end
			end
		end
		ns.db.frameForce[key] = hide and "hide" or "show"
		Stamp(key)
		Changed()
		ns.Print((hide and L["%s hidden by its key"] or L["%s shown by its key"]):format(group.name or key))
	end
	-- A row's key pressed: up now, hidden; hidden now (by its key or its
	-- row), shown. (A key group's: ToggleGroup.)
	function ns.ToggleFrameKey(key)
		local id = GroupId(key)
		if id then return ToggleGroup(id) end
		id = HoverKeyId(key)
		if id then return ToggleGroup(id, true) end
		local item = ItemOf(key)
		if not item or not ns.db then return end
		ns.db.frameForce = ns.db.frameForce or {}
		local state = Forced(key)
		local hide
		if state then
			hide = state == "show"
		else
			hide = RowUp(item)
		end
		ns.db.frameForce[key] = hide and "hide" or "show"
		Stamp(key)
		Changed()
		ns.Print((hide and L["%s hidden by its key"] or L["%s shown by its key"]):format(item.label))
	end
	-- The Frames tab's button: every row back to its Show in row.
	function ns.ShowAllFrameKeys()
		if not (ns.db and ns.db.frameForce and next(ns.db.frameForce)) then return end
		wipe(ns.db.frameForce)
		if ns.db.frameForceAt then wipe(ns.db.frameForceAt) end
		Changed()
		ns.Print(L["every frame shown or hidden by its key is back to its Show in row"])
	end
	-- The pin key (CINEMATIC_PINFRAME, Keybinds page, Frames tab): the
	-- frame under the mouse and its group stay up, as if their keys were
	-- pressed. The group = the row the frame is, up to the row it follows
	-- (the clock: the minimap, with all that follows it), and the Mouseover
	-- groups holding the row (what shows when the mouse is on it). Pressed again, they go back to their rows. Its state is
	-- the frame keys' own (db.frameForce), so it resets with them. One ripple
	-- (an animation group: no Lua per frame) around each frame it keeps up.
	-- Once per press: the smallest managed frame holding the mouse is found
	-- (ns.managed walk), nothing is kept between presses.
	local function RootOf(key)
		for _ = 1, 10 do
			local up = ns.RowLeader(key) or ROW_FALLBACK[key]
			if not up or up == key then return key end
			key = up
		end
		return key
	end
	local function Area(frame)
		local ok, w, h = pcall(function() return frame:GetWidth(), frame:GetHeight() end)
		if not ok or type(w) ~= "number" or type(h) ~= "number" then return nil end
		if issecretvalue and (issecretvalue(w) or issecretvalue(h)) then return nil end
		return w * h
	end
	local function EntryHas(entry, item)
		return (entry.name and Has(item.frames, entry.name)) or (entry.group and Has(item.groups, entry.group)) or false
	end
	-- What a press at focus keeps up: the hovered rows (the smallest managed
	-- frame holding focus), the force keys to set (their roots, and the key
	-- groups holding them), and the managed entries to ripple. nil: nothing.
	-- Frames that fade themselves, not through a row (the camera wheel on the screen):
	-- id -> { label, frame = function: the frame, or nil }. Pinned, they read their own
	-- key, db.frameForce["p:<id>"] == "show".
	local pinnables = {}
	function ns.RegisterPin(id, label, getFrame) pinnables[id] = { label = label, frame = getFrame } end
	-- (The key built once per id: the camera wheel asks every frame it is up.)
	local pinKeys = setmetatable({}, { __index = function(t, id)
		local key = "p:" .. id
		t[id] = key
		return key
	end })
	function ns.PinIsOn(id)
		local force = ns.db and ns.db.frameForce
		return force and force[pinKeys[id]] == "show" or false
	end
	-- The smallest managed frame (or registered one) that inside(frame) says holds the mouse.
	local function Smallest(inside)
		local best, bestArea
		for _, entry in ipairs(ns.managed) do
			local frame = entry.frame
			if frame and inside(frame) then
				local area = Area(frame) or math.huge
				if not best or area < bestArea then best, bestArea = entry, area end
			end
		end
		for id, pin in pairs(pinnables) do
			local frame = pin.frame()
			if frame and inside(frame) then
				local area = Area(frame) or math.huge
				if not best or area < bestArea then
					best, bestArea = { frame = frame, name = pin.label, pinId = id }, area
				end
			end
		end
		return best
	end
	-- (The mouse over a frame's rectangle, shown. For the gaps the game gives no focus in: between
	-- quests, a chat window's empty part. Not a frame over most of the screen: it holds every spot.)
	local function Under(frame)
		if IsForbidden(frame) or not ns.Flag(frame:IsVisible()) then return false end
		-- (ns.pinOver: the in-game test stands in for the mouse's place.)
		if ns.pinOver then
			if not ns.pinOver(frame) then return false end
		elseif not ns.Flag(frame:IsMouseOver()) then
			return false
		end
		local area, screen = Area(frame), UIParent:GetWidth() * UIParent:GetHeight()
		return area ~= nil and area > 0 and area < screen * 0.4
	end
	function ns.PinPick(focus)
		if not ns.managed then return nil end
		local best = focus and Smallest(function(frame)
			return IsInside(focus, frame) or ns.FocusOnBarButton(frame, focus)
		end)
		best = best or Smallest(Under)
		if not best then return nil end
		if best.pinId then
			return { hovered = {}, targets = { "p:" .. best.pinId }, entries = { best }, label = best.name }
		end
		local hovered = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if EntryHas(best, item) then hovered[#hovered + 1] = item end
		end
		if #hovered == 0 then
			-- (No row holds it, a custom frame or an addon's: its own key, by its name.)
			local key = best.name and ("n:" .. best.name) or ("G:" .. tostring(best.group))
			return { hovered = hovered, targets = { key }, entries = { best }, label = best.name or best.group }
		end
		-- (The roots, then the rows that follow them: the rows to ripple.)
		local roots, targets, rows, seen = {}, {}, {}, {}
		for _, item in ipairs(hovered) do
			local root = RootOf(item.key)
			if not roots[root] then roots[root] = true targets[#targets + 1] = root end
			seen[item.key] = true
		end
		-- (The Mouseover groups holding the row, the ones that show when the mouse is on it:
		-- each member is kept up as its own row. Not the key groups: those can hold more.)
		for _, group in ipairs(ns.PageOn("mouseover") and ns.GetHoverGroups() or NONE) do
			local holds = false
			for _, member in ipairs(group.members or NONE) do
				if seen[member] or roots[member] then holds = true break end
			end
			if holds and not group.off then
				for _, member in ipairs(group.members) do
					if ItemOf(member) then
						local root = RootOf(member)
						if not roots[root] then roots[root] = true targets[#targets + 1] = root end
						rows[member] = true
					end
				end
			end
		end
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if roots[RootOf(item.key)] then rows[item.key] = true end
		end
		local entries, hasFrame = {}, {}
		for _, entry in ipairs(ns.managed) do
			if entry.frame and not hasFrame[entry.frame] then
				for _, item in ipairs(ns.COMBAT_SHOW) do
					if rows[item.key] and EntryHas(entry, item) then
						hasFrame[entry.frame] = true
						entries[#entries + 1] = entry
						break
					end
				end
			end
		end
		local top = ItemOf(targets[1])
		return { hovered = hovered, targets = targets, entries = entries, label = top and top.label or hovered[1].label }
	end
	-- The ripple frames, made as needed and reused (a few at most).
	local RIPPLE_MAX = 12
	local ripples = {}
	-- (A rounded ring, nine-sliced: Textures/PinRing.tga, Media/make_pin_ripple.py.
	-- 256 px for 64 units (4 pixels to a unit, so the line stays smooth), 24 unit
	-- corners, the ring's line 8 units in: the pieces hang 8 over the frame's edge,
	-- so the line sits on it.)
	local RING = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\PinRing"
	-- (Each: the texture's left, right, top, bottom, then its anchors {point, relative point, x, y}
	-- and its width and height; an edge has two anchors and one size, stretching between the corners.)
	local RING_PIECES = {
		{ 0, 0.375, 0, 0.375, { { "TOPLEFT", "TOPLEFT", -8, 8 } }, 24, 24 },
		{ 0.625, 1, 0, 0.375, { { "TOPRIGHT", "TOPRIGHT", 8, 8 } }, 24, 24 },
		{ 0, 0.375, 0.625, 1, { { "BOTTOMLEFT", "BOTTOMLEFT", -8, -8 } }, 24, 24 },
		{ 0.625, 1, 0.625, 1, { { "BOTTOMRIGHT", "BOTTOMRIGHT", 8, -8 } }, 24, 24 },
		{ 0.375, 0.625, 0, 0.375, { { "TOPLEFT", "TOPLEFT", 16, 8 }, { "TOPRIGHT", "TOPRIGHT", -16, 8 } }, nil, 24 },
		{ 0.375, 0.625, 0.625, 1, { { "BOTTOMLEFT", "BOTTOMLEFT", 16, -8 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -16, -8 } }, nil, 24 },
		{ 0, 0.375, 0.375, 0.625, { { "TOPLEFT", "TOPLEFT", -8, -16 }, { "BOTTOMLEFT", "BOTTOMLEFT", -8, 16 } }, 24, nil },
		{ 0.625, 1, 0.375, 0.625, { { "TOPRIGHT", "TOPRIGHT", 8, -16 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", 8, 16 } }, 24, nil },
	}
	-- One ripple: a box at the frame's place with three rings in it, 0, 6 and 12 px outside
	-- its edge, each its own animation group that lights up and fades, one after another
	-- (pinned: from the edge outward, gold; let go: from outside inward, silver-blue).
	-- The rings keep their size, so the line stays sharp; no code runs while it plays.
	local RING_OFFSETS = { 0, 6, 12 }
	local GOLD, SILVER = { 0.95, 0.82, 0.48 }, { 0.62, 0.77, 0.94 }
	local RISE, FALL, PEAK, STEP, WAVE = 0.06, 0.32, 0.9, 0.07, 0.09
	local function MakeRing(box, offset)
		local f = CreateFrame("Frame", nil, box)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:EnableMouse(false)
		f:SetPoint("TOPLEFT", box, "TOPLEFT", -offset, offset)
		f:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", offset, -offset)
		f:SetAlpha(0)
		f.pieces = {}
		for _, piece in ipairs(RING_PIECES) do
			local t = f:CreateTexture(nil, "OVERLAY")
			t:SetTexture(RING)
			t:SetBlendMode("ADD")
			t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
			t:SetTexCoord(piece[1], piece[2], piece[3], piece[4])
			for _, at in ipairs(piece[5]) do t:SetPoint(at[1], f, at[2], at[3], at[4]) end
			if piece[6] then t:SetWidth(piece[6]) end
			if piece[7] then t:SetHeight(piece[7]) end
			f.pieces[#f.pieces + 1] = t
		end
		local group = f:CreateAnimationGroup()
		local rise = group:CreateAnimation("Alpha")
		rise:SetOrder(1)
		local fall = group:CreateAnimation("Alpha")
		fall:SetOrder(2)
		if rise.SetFromAlpha then
			rise:SetFromAlpha(0) rise:SetToAlpha(PEAK)
			fall:SetFromAlpha(PEAK) fall:SetToAlpha(0)
		else
			rise:SetChange(PEAK) fall:SetChange(-PEAK)
		end
		group:SetScript("OnFinished", function()
			f:SetAlpha(0)
			for _, ring in ipairs(box.rings) do
				if ring.group:IsPlaying() then return end
			end
			box:Hide()
		end)
		f.group, f.rise, f.fall = group, rise, fall
		return f
	end
	local function MakeRipple()
		local box = CreateFrame("Frame", nil, UIParent)
		box:SetFrameStrata("FULLSCREEN_DIALOG")
		box:EnableMouse(false)
		box.rings = {}
		for i, offset in ipairs(RING_OFFSETS) do box.rings[i] = MakeRing(box, offset) end
		box:Hide()
		return box
	end
	-- A frame's place and size on the screen (UIParent's units), or nil: hidden, off the
	-- screen, no size, a secret rect.
	local function RippleRect(frame)
		if not ns.Flag(frame:IsVisible()) then return end
		local ok, left, bottom, w, h = pcall(frame.GetRect, frame)
		if not ok or type(w) ~= "number" or type(left) ~= "number" or type(bottom) ~= "number" or type(h) ~= "number" then return end
		if issecretvalue and (issecretvalue(w) or issecretvalue(h) or issecretvalue(left) or issecretvalue(bottom)) then return end
		if w < 12 or h < 12 then return end
		local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		w, h, left, bottom = w * scale, h * scale, left * scale, bottom * scale
		-- (Off the screen: a frame parked out of sight is no ripple.)
		if left + w < 0 or bottom + h < 0 or left > UIParent:GetWidth() or bottom > UIParent:GetHeight() then return end
		return left, bottom, w, h
	end
	-- Around frame (label: for the test's log; delay: seconds before it starts, for the
	-- wave across a group; release: let go, not pinned). false: not drawn (hidden, off the
	-- screen, no size, past the cap).
	function ns.PinRipple(frame, index, label, delay, release)
		if index > RIPPLE_MAX then return false end
		local left, bottom, w, h = RippleRect(frame)
		if not left then return false end
		local box = ripples[index]
		if not box then box = MakeRipple() ripples[index] = box end
		for _, ring in ipairs(box.rings) do
			ring.group:Stop()
			ring:SetAlpha(0)
		end
		delay = delay or 0
		box.label, box.startDelay, box.release = label, delay, release and true or false
		box:ClearAllPoints()
		box:SetSize(w, h)
		box:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
		local color = release and SILVER or GOLD
		-- (ns.pinRippleSlow: the in-game test slows it to catch it in a shot.)
		local slow = ns.pinRippleSlow or 1
		local count = #box.rings
		for i, ring in ipairs(box.rings) do
			for _, piece in ipairs(ring.pieces) do piece:SetVertexColor(color[1], color[2], color[3], 1) end
			local step = release and (count - i) or (i - 1)
			ring.rise:SetStartDelay((delay + step * STEP) * slow)
			ring.rise:SetDuration(RISE * slow)
			ring.fall:SetDuration(FALL * slow)
			ring.group:Play()
		end
		box:Show()
		return true
	end
	function ns.PinRippleFrames() return ripples end
	-- A ripple round each of the pick's frames, started left to right (a wave across a
	-- group, not all at once). A frame inside another that gets one is left out: the ring
	-- round the minimap's cluster, not one round its clock too; the parked Minimap itself
	-- sits elsewhere. release: let go.
	local function ByX(a, b) return a.x < b.x end
	local function PlayRipples(pick, release)
		local among = {}
		for _, entry in ipairs(pick.entries) do among[entry.frame] = true end
		local list = {}
		for _, entry in ipairs(pick.entries) do
			local inside, up = false, entry.frame
			for _ = 1, 8 do
				if IsForbidden(up) then break end
				up = up:GetParent() -- dont-ok: region-refuses-tainted-code (not forbidden, just asked above)
				if not up then break end
				if among[up] then inside = true break end
			end
			if not inside then
				local left, bottom, w, h = RippleRect(entry.frame)
				-- (Two frames on the same spot, like a bar and its art: one ring, not two stacked
				-- into a brighter one.)
				local twin = false
				if left then
					for _, other in ipairs(list) do
						if math.abs(other.left - left) < 2 and math.abs(other.bottom - bottom) < 2
							and math.abs(other.w - w) < 2 and math.abs(other.h - h) < 2 then twin = true break end
					end
				end
				if left and not twin then
					list[#list + 1] = { frame = entry.frame, x = left + w / 2, left = left, bottom = bottom, w = w, h = h,
						label = entry.name or entry.group }
				end
			end
		end
		table.sort(list, ByX)
		for i, item in ipairs(list) do
			ns.PinRipple(item.frame, i, item.label, (i - 1) * WAVE, release)
		end
	end
	-- The key: keeps the group under the mouse up; again, lets it go.
	-- (quiet: a click over the world with nothing under it says nothing; the key keeps its line.)
	function ns.PinFrameUnderMouse(quiet)
		if not ns.db then return end
		local pick = ns.PinPick(ns.MouseFocus())
		if not pick then
			if not quiet then ns.Print(L["nothing under the mouse to keep up"]) end
			return
		end
		ns.db.frameForce = ns.db.frameForce or {}
		local all = true
		for _, key in ipairs(pick.targets) do
			if ns.db.frameForce[key] ~= "show" then all = false end
		end
		local at = ns.db.frameForceAt
		for _, key in ipairs(pick.targets) do
			if all then
				ns.db.frameForce[key] = nil
				if at then at[key] = nil end
			else
				ns.db.frameForce[key] = "show"
				Stamp(key)
			end
		end
		Changed()
		if all then
			ns.Print((L["%s let go"]):format(pick.label))
		else
			ns.Print((L["%s kept up, press again to let go"]):format(pick.label))
		end
		PlayRipples(pick, all)
	end
	function Cinematic_PinFrame() ns.PinFrameUnderMouse() end
	-- The pin key as a mouse click (2026-12-23, a player asked for Ctrl+Left click; Tools/click-pin-plan.md). A
	-- binding never runs over a frame (probes qef49 q795b qa343 qc84a), but GLOBAL_MOUSE_DOWN does, with the
	-- button. ns.db.pinClick is the chord ("CTRL-BUTTON1", "BUTTON3", "ALT-BUTTON4"), false for none. Listens
	-- only while one is set: off costs nothing, on costs one compare per mouse press (no tables, no strings).
	-- Plain Left and Right are refused (they would pin on every click).
	-- (One local for the lot: this file is near Lua's 200 locals.)
	local click = { watcher = CreateFrame("Frame"), names = { BUTTON1 = "LeftButton", BUTTON2 = "RightButton", BUTTON3 = "MiddleButton" } }
	-- chord -> button name for the event, shift, ctrl, alt; nil for a chord we don't take.
	function ns.ParsePinClick(chord)
		if type(chord) ~= "string" then return nil end
		local shift, ctrl, alt = false, false, false
		local rest = chord
		while true do
			local mod, after = rest:match("^(%u+)%-(.+)$")
			if mod == "SHIFT" then shift = true
			elseif mod == "CTRL" then ctrl = true
			elseif mod == "ALT" then alt = true
			else break end
			rest = after
		end
		local number = rest:match("^BUTTON(%d+)$")
		number = number and tonumber(number)
		if not number then return nil end
		-- (Left and Right need a modifier.)
		if number <= 2 and not (shift or ctrl or alt) then return nil end
		return click.names[rest] or ("Button" .. number), shift, ctrl, alt
	end
	ns.pinClickFrame = click.watcher -- (the offline check and the in-game test read it)
	click.watcher:SetScript("OnEvent", function(_, _, button)
		if button ~= click.want then return end
		-- (and true or false: a key state may come as nil or 1.)
		if (IsShiftKeyDown() and true or false) ~= click.shift or (IsControlKeyDown() and true or false) ~= click.ctrl
			or (IsAltKeyDown() and true or false) ~= click.alt then return end
		-- (The Keybinds tab's own switch, as the key has: Bindings.xml asks Cinematic_KeyOn too.)
		if Cinematic_KeyOn and not Cinematic_KeyOn("CINEMATIC_PINFRAME") then return end
		ns.PinFrameUnderMouse(true)
	end)
	function ns.ApplyPinClick()
		click.want, click.shift, click.ctrl, click.alt = ns.ParsePinClick(ns.db and ns.db.pinClick)
		if click.want then
			click.watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
		else
			click.watcher:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		end
	end
	-- The Pin row's slot (Options.lua): the chord or false, and which slot (1 or 2) shows it.
	function ns.SetPinClick(chord, slot)
		if not ns.db then return end
		ns.db.pinClick = (chord and ns.ParsePinClick(chord)) and chord or false
		if slot then ns.db.pinClickSlot = slot end
		ns.ApplyPinClick()
	end
	-- The name the game's binding list and our "was bound to" line give a group's key.
	function ns.NameKeyGroupBinding(group)
		_G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id)] =
			(L["Hide/show: %s"]):format(group.name or "")
	end
	-- A Hover Group's key (its card on the Mouseover page): the group's keyId and the
	-- action the game binds. The id is made the first time a key is set, so the groups
	-- that never get one stay as they were; one past the highest in use, so a deleted
	-- group's key never lands on another.
	function ns.HoverKeyAction(group)
		return group and group.keyId and ("CLICK " .. ns.FRAME_KEY_BUTTON .. ":h" .. tostring(group.keyId)) or nil
	end
	function ns.NameHoverKeyBinding(group)
		if group and group.keyId then
			_G["BINDING_NAME_CLICK " .. ns.FRAME_KEY_BUTTON .. ":h" .. tostring(group.keyId)] =
				(L["Hide/show: %s"]):format(group.name or "")
		end
	end
	function ns.NewHoverKeyId(group)
		local top = ns.db.hoverKeyTop or 0
		for _, each in ipairs(ns.GetHoverGroups()) do
			if (each.keyId or 0) > top then top = each.keyId end
		end
		-- (The other profiles' groups too: the game's keys are one set for the character, so two
		-- profiles handing out the same id would share a key. Once per new key.)
		for _, saved in pairs(ns.db.profiles or {}) do
			local list = type(saved) == "table" and (type(saved.settings) == "table" and saved.settings.hoverGroups or saved.hoverGroups)
			if type(list) == "table" then
				for _, each in pairs(list) do
					if type(each) == "table" and type(each.keyId) == "number" and each.keyId > top then top = each.keyId end
				end
			end
		end
		ns.db.hoverKeyTop = top + 1
		group.keyId = top + 1
		ns.NameHoverKeyBinding(group)
		return group.keyId
	end
	-- A Hover Group deleted: its keys unbound (out of combat), its rows back to theirs.
	-- (In a fight the keys can't be changed: the id waits in pendingHoverUnbind and goes when it ends.)
	local pendingHoverUnbind
	local function UnbindHoverId(id)
		local keys = { GetBindingKey("CLICK " .. ns.FRAME_KEY_BUTTON .. ":h" .. tostring(id)) }
		for _, each in ipairs(keys) do SetBinding(each) end
		if #keys > 0 then SaveBindings(GetCurrentBindingSet()) end
	end
	function ns.ForgetHoverKey(group)
		if not (group and group.keyId) then return end
		local key = "h" .. tostring(group.keyId)
		if not InCombatLockdown() then
			UnbindHoverId(group.keyId)
		else
			if not pendingHoverUnbind then
				pendingHoverUnbind = {}
				local waiter = ns.TimedFrame("Frames.lua")
				waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
				waiter:SetScript("OnEvent", function()
					local ids = pendingHoverUnbind
					pendingHoverUnbind = {}
					for id in pairs(ids) do
						-- (A group made again with that id meanwhile keeps its key.)
						local used
						for _, each in ipairs(ns.GetHoverGroups()) do
							if each.keyId == id then used = true end
						end
						if not used then ns.Guard(UnbindHoverId, id) end
					end
				end)
			end
			pendingHoverUnbind[group.keyId] = true
		end
		if ns.db.frameForce then ns.db.frameForce[key] = nil end
		if ns.db.frameForceAt then ns.db.frameForceAt[key] = nil end
		Changed()
	end
	-- Groups gone by a reset (the Mouseover page's Reset puts the list back): those whose key id the
	-- new list doesn't have lose their keys, as a Delete does. (old: the list before.)
	function ns.ForgetLostHoverKeys(old)
		if type(old) ~= "table" then return end
		local have = {}
		for _, each in ipairs(ns.GetHoverGroups()) do
			if each.keyId then have[each.keyId] = true end
		end
		for _, group in ipairs(old) do
			if type(group) == "table" and group.keyId and not have[group.keyId] then ns.ForgetHoverKey(group) end
		end
	end
	-- A new key group (the Frames tab's New key group): its id one past the
	-- highest yet, so a deleted group's key never lands on another.
	-- (atTop: first in the list, as New key group puts it, under the button.)
	function ns.AddKeyGroup(name, members, icon, atTop)
		ns.db.keyGroups = ns.db.keyGroups or {}
		local top = ns.db.keyGroupTop or 0
		for _, group in ipairs(ns.db.keyGroups) do
			if (group.id or 0) > top then top = group.id end
		end
		ns.db.keyGroupTop = top + 1
		local group = { id = top + 1, name = name, members = members or {}, icon = icon }
		table.insert(ns.db.keyGroups, atTop and 1 or #ns.db.keyGroups + 1, group)
		ns.NameKeyGroupBinding(group)
		return group
	end
	-- The key groups to start with: a copy of the Mouseover groups (the
	-- player's, else the defaults), once (db.keyGroupsSeeded), each with its
	-- icon. Groups made before this stay, with these after them. (Core.lua's
	-- EnsureTables.)
	function ns.SeedKeyGroups()
		local db = ns.db
		if db.keyGroupsSeeded then return end
		db.keyGroupsSeeded = true
		-- (No copy for a new install since the Hover Groups got keys of their own,
		-- the Mouseover page. A player from before still gets it: no update changes
		-- what they have, Tools/upgrade-check.py.)
		if ns.newInstall then return end
		for _, hover in ipairs(ns.GetHoverGroups()) do
			local members = {}
			for _, key in ipairs(hover.members or NONE) do
				if ItemOf(key) then members[#members + 1] = key end
			end
			if #members > 0 then
				ns.AddKeyGroup(hover.name or "", members, ns.HoverGroupIcon(hover))
			end
		end
	end
	-- Keys set on a single frame (the Frames tab before key groups, v2.0.106):
	-- each moves to a key group of that frame alone, once, at login (the
	-- bindings are read by then), out of combat. The single frame's key still
	-- works till then.
	local function MoveRowKeys()
		local db = ns.db
		if not db or db.keyGroupsRowKeysMoved or InCombatLockdown() then return end
		db.keyGroupsRowKeysMoved = true
		local moved = false
		for _, item in ipairs(ns.COMBAT_SHOW) do
			local action = "CLICK " .. ns.FRAME_KEY_BUTTON .. ":" .. item.key
			local keys = {}
			for _, key in ipairs({ GetBindingKey(action) }) do
				if type(key) == "string" and key ~= "" then keys[#keys + 1] = key end
			end
			if #keys > 0 then
				local group = ns.AddKeyGroup(item.label, { item.key })
				local into = "CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id)
				for _, key in ipairs(keys) do
					SetBinding(key)
					SetBinding(key, into)
				end
				moved = true
			end
		end
		if moved then SaveBindings(GetCurrentBindingSet()) end
	end
	-- The copies of the Hover Groups the key groups started with (SeedKeyGroups)
	-- fold into the Hover Groups' own keys (the Mouseover page), once, at login, out
	-- of combat. An exact copy (same name, same frames) with no key goes; with a key,
	-- the key moves to its Hover Group, then it goes. A copy whose Hover Group has a
	-- key already, or one that was renamed or changed, or whose Hover Group is gone,
	-- stays: nothing the player set is dropped.
	local function SameFrames(group, hover)
		local want, count = {}, 0
		for _, key in ipairs(hover.members or NONE) do
			if ItemOf(key) and not want[key] then want[key] = true; count = count + 1 end
		end
		local seen = 0
		for _, key in ipairs(group.members or NONE) do
			if not want[key] then return false end
			want[key] = nil
			seen = seen + 1
		end
		return seen == count
	end
	local function BoundKeys(action)
		local keys = {}
		for _, key in ipairs({ GetBindingKey(action) }) do
			if type(key) == "string" and key ~= "" then keys[#keys + 1] = key end
		end
		return keys
	end
	function ns.FoldKeyGroups()
		local db = ns.db
		if not db or db.keyGroupsFolded or InCombatLockdown() then return end
		db.keyGroupsFolded = true
		if ns.newInstall or not db.keyGroups then return end
		local hovers = ns.GetHoverGroups()
		local used, moved = {}, false
		for index = #db.keyGroups, 1, -1 do
			local group = db.keyGroups[index]
			local match
			for at, hover in ipairs(hovers) do
				if not used[at] and hover.name == group.name and SameFrames(group, hover) then
					match = at
					break
				end
			end
			if match then
				used[match] = true
				local keys = BoundKeys("CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id))
				if #keys == 0 then
					ns.DeleteKeyGroup(index)
				else
					local hover = hovers[match]
					if not (hover.keyId and #BoundKeys(ns.HoverKeyAction(hover)) > 0) then
						if not db.hoverGroups then
							-- (Its keyId needs the player's own list: the same groups, copied.)
							db.hoverGroups = ns.CopyHoverGroups()
							hovers = db.hoverGroups
							hover = hovers[match]
						end
						if not hover.keyId then ns.NewHoverKeyId(hover) end
						local into = ns.HoverKeyAction(hover)
						for _, key in ipairs(keys) do
							SetBinding(key)
							SetBinding(key, into)
						end
						moved = true
						ns.DeleteKeyGroup(index)
					end
				end
			end
		end
		if moved then SaveBindings(GetCurrentBindingSet()) end
	end
	-- The Show hidden tooltips key (hold) is gone: the one tooltip key is Show or hide
	-- tooltips (CINEMATIC_TOGGLETOOLTIPS). Keys on the old one move to it, once, at
	-- login, out of combat: into the toggle's free slots (it holds two), else off.
	-- (The old action stays in Bindings.xml as the same toggle: the game won't take a key
	-- on an action it doesn't have, run 18 2026-12-22, so a saved one could be lost.)
	function ns.MoveTooltipKeys()
		local db = ns.db
		if not db or db.tooltipKeysMoved or InCombatLockdown() then return end
		db.tooltipKeysMoved = true
		local old = BoundKeys("CINEMATIC_SHOWTOOLTIPS")
		if #old == 0 then return end
		local have = #BoundKeys("CINEMATIC_TOGGLETOOLTIPS")
		for _, key in ipairs(old) do
			SetBinding(key)
			if have < 2 then
				SetBinding(key, "CINEMATIC_TOGGLETOOLTIPS")
				have = have + 1
			end
		end
		SaveBindings(GetCurrentBindingSet())
	end
	local login = ns.TimedFrame("Frames.lua")
	login:RegisterEvent("PLAYER_LOGIN")
	login:SetScript("OnEvent", function()
		ns.Guard(MoveRowKeys)
		ns.Guard(ns.FoldKeyGroups)
		ns.Guard(ns.MoveTooltipKeys)
	end)
	-- Deleting one: its keys unbound (out of combat), its frames back to their rows.
	function ns.DeleteKeyGroup(index)
		local groups = ns.db.keyGroups
		local group = groups and groups[index]
		if not group then return end
		if InCombatLockdown() then
			ns.Print(L["keybinds can't be changed in combat"])
			return
		end
		local keys = { GetBindingKey("CLICK " .. ns.FRAME_KEY_BUTTON .. ":g" .. tostring(group.id)) }
		for _, key in ipairs(keys) do SetBinding(key) end
		if #keys > 0 then SaveBindings(GetCurrentBindingSet()) end
		table.remove(groups, index)
		local key = "g" .. tostring(group.id)
		if ns.db.frameForce then ns.db.frameForce[key] = nil end
		if ns.db.frameForceAt then ns.db.frameForceAt[key] = nil end
		Changed()
	end
	-- A group's rows changed (the Frames tab): pressed already, it takes
	-- the new ones at once.
	ns.KeyGroupsChanged = Changed
	-- (No parent, like the wheels' key buttons: never drawn, clicked by its bindings only.)
	local button = CreateFrame("Button", ns.FRAME_KEY_BUTTON)
	button:RegisterForClicks("AnyDown")
	local lastAt, lastKey = 0, nil
	button:SetScript("OnClick", function(_, key, down)
		if down == false then return end
		-- (A client sending the press twice: once.)
		local now = GetTime()
		if key == lastKey and now - lastAt < 0.15 then return end
		lastAt, lastKey = now, key
		-- (Its Keybinds tab off: the key does nothing. Options.lua)
		if Cinematic_KeyOn and not Cinematic_KeyOn("CLICK " .. ns.FRAME_KEY_BUTTON .. ":" .. tostring(key)) then return end
		ns.ToggleFrameKey(key)
	end)
end

-- A row's unset tick goes to the row it stands in for (ROW_FALLBACK), which may
-- follow a row itself: the Player frame set to follow the Totem timers, with
-- nothing set for them, went round the two for good, the game frozen (checkup
-- 2026-12-12). turns: rows gone through so far; past FOLLOW_TURNS a follow is
-- passed over, so the fallbacks (no circle in them) end it, at the row's own
-- tick. Only such a circle gets there: Tools/offline/followloopmatrix.lua.
ns.FOLLOW_TURNS = 8
function ns.IsCombatShowOn(key, turns)
	if not turns or turns < ns.FOLLOW_TURNS then key = ns.FollowKey(key) end
	local on = ns.db.combatShow[key]
	if on == nil then
		if ROW_FALLBACK[key] then
			return ns.IsCombatShowOn(ROW_FALLBACK[key], (turns or 0) + 1)
		end
		if IsExtraKey(key) then
			return false
		end
		if ns.LIST_DEFAULTS.combatShow[key] ~= nil then
			return ns.LIST_DEFAULTS.combatShow[key]
		end
		-- (Each row's own default, by key: it walked every row for each key
		-- asked, two thirds of the combat list's work in a fight, 2026-11-21.
		-- Made again as rows are added: other files' and supported addons' rows.)
		local defaults = ns.combatDefaults -- (on ns: tickTables is made further down)
		if not defaults or defaults.n ~= #ns.COMBAT_SHOW then
			defaults = { n = #ns.COMBAT_SHOW, by = {} }
			for i = #ns.COMBAT_SHOW, 1, -1 do -- (the first row with a key wins, as before)
				local item = ns.COMBAT_SHOW[i]
				defaults.by[item.key] = item.default
			end
			ns.combatDefaults = defaults
		end
		return defaults.by[key]
	end
	return on
end

local function IsListOn(list, key, defaults, turns)
	if not turns or turns < ns.FOLLOW_TURNS then key = ns.FollowKey(key) end -- (turns: ns.IsCombatShowOn's)
	local on = ns.db[list][key]
	if on == nil then
		-- (A default of its own wins over the row it follows: NPCs chatting nearby's Cities.)
		local more = ns.LIST_DEFAULTS[list]
		if ROW_FALLBACK[key] and not (more and more[key] ~= nil) then
			return IsListOn(list, ROW_FALLBACK[key], defaults, (turns or 0) + 1)
		end
		if IsExtraKey(key) then
			return false
		end
		return defaults[key] or (more and more[key]) or false
	end
	return on
end

-- Standard Frames page's Always column (cineShow): ticked, a row's frames stay shown all through CineMode.
-- Some rows' Always tick is an option elsewhere too (the same setting).
ns.CINE_SHOW_SETTING = { minimap = "alwaysShowMinimap", waypoint = "alwaysShowWaypoint" }
-- Rows ticked there until changed (no profile lists them, so none hides them).
local CINE_SHOW_DEFAULT = {
	flags = true, castbar = true, partyroles = true, partynames = true, partystatus = true,
	raidroles = true, raidnames = true, raidpetnames = true, raidtitles = true, raidbuffs = true,
	raiddebuffs = true, raidthreat = true, raidtarget = true, raidready = true, extra = true, voice = true,
	encounter = true, targetcircle = true, selfhighlight = true, focustot = true, mirror = true,
	errors = true, raidwarning = true, stopwatch = true, countdown = true,
}
function ns.IsCineShowOn(key, turns)
	if not turns or turns < ns.FOLLOW_TURNS then key = ns.FollowKey(key) end -- (turns: ns.IsCombatShowOn's)
	local setting = ns.CINE_SHOW_SETTING[key]
	if setting then
		return ns.db[setting] or false
	end
	local on = ns.db.cineShow[key]
	-- (A default of its own wins over the row it follows: the focus's target of target.)
	if on == nil and CINE_SHOW_DEFAULT[key] then
		return true
	end
	-- (A Mouseover group's Show in row works everywhere to start: "hover:...".)
	if on == nil and type(key) == "string" and key:byte(1) == 104 and key:find("^hover:") then
		return true
	end
	if on == nil and ROW_FALLBACK[key] then
		return ns.IsCineShowOn(ROW_FALLBACK[key], (turns or 0) + 1)
	end
	if on == nil then
		return CINE_SHOW_DEFAULT[key] or false
	end
	return on
end
-- A row's Always tick as code outside the shared path reads it: on only
-- while the row has no rule, as on every row (a rule replaces the ticks,
-- Always too: ns.RowOnNow, GetCombatShownFrames). For the rows whose Always
-- is a setting of its own (ns.CINE_SHOW_SETTING) and whose code reads it
-- before the rule: the Minimap and Waypoint rows, Shoulder Cam, Skyriding
-- Cam, the nameplate icons and marks. (2026-12-01: the Minimap row with
-- "always and not camera" stayed up in the AFK camera, the rule saying
-- hidden; Action bar 1's faded.)
function ns.AlwaysTickOn(key)
	return ns.IsCineShowOn(key) and not (ns.RuleTest and ns.RuleTest(key)) or false
end
function ns.IsEnemyShowOn(key) return IsListOn("enemyShow", key, ENEMY_SHOW_DEFAULT) end
-- Whether a row's on for the Calm Timer after a fight. The Calm Timer is the
-- fight still (2026-11-10): CineMode comes back only once it runs out, so a
-- row shows then just as its In combat tick says. (The old Calm Timer ticks,
-- calmShow, are read no more.)
function ns.IsCalmShowOn(key)
	return ns.IsCombatShowOn(key) and true or false
end
function ns.IsFriendlyShowOn(key) return IsListOn("friendlyShow", key, TARGET_SHOW_DEFAULT) end

-- The frames pages' place columns, after the others: ticked, a row's frames
-- stay shown all through CineMode there, in fights and out, as the Always
-- column does everywhere. Grouped isn't a place: a party or raid, anywhere.
-- Places as the Nameplates page has them (bar its PvP flagged column, which
-- goes with the open world here). Their defaults are below.
ns.PLACE_SHOW = {
	{ list = "bgShow", label = L["BGs & arenas"], tip = L["Keep everything showing in CineMode in battlegrounds and arenas."] },
	{ list = "worldShow", label = L["Open world"],
		tip = L["Keep everything showing in CineMode out in the world, including inns (capital cities count as Cities)."] },
	{ list = "cityShow", label = L["Cities"], tip = L["Keep everything showing in CineMode in capital cities."] },
	{ list = "groupShow", label = L["Grouped"],
		tip = L["Keep everything showing in CineMode while you're in a party or raid, wherever you are."] },
	{ list = "instanceShow", label = L["Instances"],
		tip = L["Keep everything showing in CineMode in dungeons, scenarios and raids."] },
}
local NO_DEFAULTS = {}
-- Ticked to start with: the raid and party frames in battlegrounds and
-- arenas, where you're always in a group, and in dungeons, scenarios and
-- raids (nothing else: what you'd want hidden out of fights elsewhere you'd
-- want hidden there too), where the minimap's up too, in every profile
-- (finding your way indoors without it was a nuisance); and the party frames
-- and raid frames' players whenever you're grouped.
local PLACE_SHOW_DEFAULTS = {
	bgShow = { raidplayers = true, raidpets = true, party = true },
	groupShow = { raidplayers = true, party = true },
	instanceShow = { raidplayers = true, raidpets = true, party = true, minimap = true },
}
local function PlaceDefaults(list)
	return PLACE_SHOW_DEFAULTS[list] or NO_DEFAULTS
end
function ns.IsPlaceShowOn(list, key) return IsListOn(list, key, PlaceDefaults(list)) end
-- The Combat dropdown's Out of combat (quietShow: on out of fights, and with
-- the row's Calm Timer past it) and In a camera mode (camShow), for the grids
-- that offer them (Visual Effects, music, tooltips...).
function ns.IsQuietShowOn(key) return IsListOn("quietShow", key, NO_DEFAULTS) end
function ns.IsCamShowOn(key) return IsListOn("camShow", key, NO_DEFAULTS) end

-- Counts for the garbage leads still to settle (/perf, 2026-12-04; read by
-- /cine debug perf garbage2): range spell reads and the spells each asks
-- (C_Spell.GetSpellInfo, a new table each), full rule facts workings out,
-- Cooldown Manager info asks (in a fight apart), spell cooldown asks (and
-- how many came back secret). A number added to each time, nothing made.
ns.garbageCount = { rangeReads = 0, rangeSpells = 0, factsFull = 0, cdmInfo = 0, cdmInfoFight = 0,
	spellCooldown = 0, spellCooldownSecret = 0, spellCooldownSkipped = 0 }

-- The place columns that apply where you are now.
-- Tables UpdateFrames (and what it calls) fills afresh each tick, kept rather
-- than made anew: making them 33 times a second was a lot of garbage.
local tickTables = {
	-- (passProf: the frames pass's part stamps while profiling, when
	-- /cine debug framepass's table isn't in use: ns.UpdateFrames.)
	passProf = {},
	-- (fightTicksStore: the combat list's fight ticks, wiped for each fight:
	-- GetCombatShownFrames.)
	fightTicksStore = { cine = {}, kept = {}, on = {} },
	-- (fading: the frames still fading after a pass, for ns.UpdateFadingFrames;
	-- fadeOnly: whether every one of them can be faded on by that alone.)
	fading = {}, fadeOnly = false,
	-- (outStarts, outGroups: the fades out from full started this pass and
	-- their groups, tickTables.FadeOutHeld.)
	outStarts = 0, outGroups = {},
	-- (chatButtons: the chat buttons' frames this pass, for their columns'
	-- alpha in the passes in between too.)
	chatButtons = {},
	-- (prdRows: the personal resource rows' frames this pass, so the passes in
	-- between work out the rows' levels from all of them, not just the fading.)
	prdRows = {},
	hovered = {}, triggered = {}, pinged = {}, mouseRows = {}, mouseGroups = {}, events = {},
	combatShown = {}, placeLists = {}, auraOnly = {}, cooldownBarUp = {},
	partsHovered = {}, partsHeldUntil = {}, deathKept = {}, groupsUp = {}, groupOn = {},
	-- (The mouse's hold on each Hover group, group -> when it ends; and each
	-- hovered row's longest hold this pass. mouseRowsWas: the rows it was on last pass.)
	groupHeldUntil = setmetatable({}, { __mode = "k" }), rowHold = {}, mouseRowsWas = {},
	passEntries = {}, -- (the frames' pass's frames, when some are left out)
	-- ("extra:<name>", an added frame's row key, made once for each name.)
	extraKey = setmetatable({}, { __index = function(keys, name)
		local key = "extra:" .. name
		keys[name] = key
		return key
	end }),
}

-- Fades out from full, a batch a pass: past ns.FADE_OUT_BATCH frames started
-- in one pass, a frame whose group hasn't started yet is left at full for the
-- next step (the passes in between, or the next whole pass, which starts the
-- next batch), its group with it; a group started goes on whole. As the Calm
-- Timer ends every faded frame starts its fade out at once: one 9 ms frame,
-- the fades' first steps ~3.9 ms of it, /perf 2026-12-05. A frame starts a
-- step (~16-33 ms) later in a fade of a second or more. Fades in never wait.
-- ns.perfOld.fadeBatch: all in one pass, as before.
ns.FADE_OUT_BATCH = 40
function tickTables.FadeOutHeld(entry)
	if ns.perfOld and ns.perfOld.fadeBatch then return false end
	local group = entry.group or entry
	local started = tickTables.outGroups
	if not started[group] then
		if tickTables.outStarts >= ns.FADE_OUT_BATCH then return true end
		started[group] = true
	end
	tickTables.outStarts = tickTables.outStarts + 1
	return false
end

-- "group:<group>", a group's key in the shown lists, made once for each
-- group: built every tick for each faded frame's group, it was garbage.
local GROUP_KEY = setmetatable({}, { __index = function(keys, group)
	local key = "group:" .. group
	keys[group] = key
	return key
end })

local function PlaceListsHere()
	local place = ns.GetPlaceType()
	local lists = wipe(tickTables.placeLists)
	lists[1] = (place == "pvp" and "bgShow")
		or ((place == "dungeon" or place == "raid") and "instanceShow") or (place == "city" and "cityShow") or "worldShow"
	if ns.InGroup() then
		lists[2] = "groupShow"
	end
	return lists
end

-- Rules (a test): a boolean expression in place of a Standard Frames row's
-- ticks (db.frameRules: row -> text), like "combat and (world or bg) and not
-- dungeon". Words: the situations below; and, or, not (also &, |, !) and
-- brackets. ns.CompileRule(text) gives a test of a facts table, or nil and
-- what's wrong; compiled once per text. ns.RuleShows(key, facts) is the
-- row's rule's answer, or nil with no rule (or a broken one): the ticks decide then.
-- The situations a rule can name, each a field of the facts table (aliases too).
ns.RULE_WORDS = {
	always = "always", ["true"] = "always", never = "never", ["false"] = "never",
	combat = "combat", fighting = "combat", calm = "calm", nocombat = "nocombat", camera = "camera", cam = "camera",
	-- (Out of fights only, as the ticks have them: see SetTargetWords.)
	enemy = "enemy", friendly = "friendly", target = "target",
	-- (Your target by what it is, as Effects' TargetRow has it.)
	targetdead = "targetdead", deadtarget = "targetdead", -- (your target dead: you looting, say)
	targetself = "targetself", enemyplayer = "enemyplayer", hostilenpc = "hostilenpc", neutralplayer = "neutralplayer",
	neutralnpc = "neutralnpc", friendlyplayer = "friendlyplayer", friendlynpc = "friendlynpc",
	npc = "npc", anynpc = "npc", -- (any NPC targeted: hostile, neutral or friendly)
	noplate = "noplate", plateoff = "noplate", offscreen = "noplate", near = "near", close = "near", near28 = "near28",
	-- (The unit under the mouse, by what it is: ns.HoverWords below. mouseover...
	-- reads the same.)
	hover = "hover", mouseover = "hover", hoverself = "hoverself", mouseoverself = "hoverself",
	hoverdead = "hoverdead", mouseoverdead = "hoverdead", hovercorpse = "hoverdead",
	hoverenemy = "hoverenemy", mouseoverenemy = "hoverenemy", hoverfriendly = "hoverfriendly",
	mouseoverfriendly = "hoverfriendly", hoverenemyplayer = "hoverenemyplayer",
	mouseoverenemyplayer = "hoverenemyplayer", hoverhostilenpc = "hoverhostilenpc",
	mouseoverhostilenpc = "hoverhostilenpc", hoverneutralplayer = "hoverneutralplayer",
	mouseoverneutralplayer = "hoverneutralplayer", hoverneutralnpc = "hoverneutralnpc",
	mouseoverneutralnpc = "hoverneutralnpc", hoverfriendlyplayer = "hoverfriendlyplayer",
	mouseoverfriendlyplayer = "hoverfriendlyplayer", hoverfriendlynpc = "hoverfriendlynpc",
	mouseoverfriendlynpc = "hoverfriendlynpc", hoverframe = "hoverframe", mouseoverframe = "hoverframe",
	hoverunitframe = "hoverframe",
	-- (Spell range bands: see RANGE_BANDS. spellrange, from before the bands,
	-- and near40, its name before that, read as the nearest band.)
	range5to10 = "range5to10", range20to25 = "range20to25", range30to35 = "range30to35", range40plus = "range40plus",
	spellrange = "range30to35", range = "range30to35", near40 = "range40plus",
	elite11 = "elite11", elite = "elite28", elite28 = "elite28", elite40 = "elite40",
	bg = "bg", bgs = "bg", pvp = "bg", battleground = "battleground", arena = "arena", arenas = "arena",
	world = "world", group = "group", grouped = "group", instance = "instance",
	dungeon = "dungeon", raid = "raid", city = "city", inn = "inn",
	flagged = "flagged", mounted = "mounted", taxi = "taxi", flightpath = "taxi", ontaxi = "taxi",
	indoors = "indoors", inside = "indoors", -- (inside a building or cave: IsIndoors)
	-- (Moving at all, not on a flight path; auto-run, at a run or walking; RP
	-- walk, auto-run walking only: from the first step, where cam_run and
	-- cam_walk wait for their camera.)
	moving = "moving", autorun = "autorun", autorunning = "autorun", rpwalk = "rpwalk", walking = "rpwalk",
	afk = "afk", away = "afk", -- (flagged AFK, where cam_idle waits for the AFK camera)
	swimming = "swimming", swim = "swimming", flying = "flying", fly = "flying", outdoors = "outdoors", outside = "outdoors",
	-- (The game's stopwatch counting: GameTimers.lua.)
	stopwatch = "stopwatch", stopwatchrunning = "stopwatch",
	resting = "resting", stealthed = "stealthed", stealth = "stealthed", -- (the game's own: IsResting...)
	-- (Sitting or lying down, by an emote, the sit key or a seat, as Camera.lua
	-- follows it; gliding, retail's skyriding in the air; interacting, at an
	-- NPC's or a mailbox's window, or talking to one: npc till 2026-11-24.)
	sitting = "sitting", sit = "sitting", gliding = "gliding", skyriding = "gliding",
	interacting = "interacting", interact = "interacting",
	-- (2026-11-23, for the Atmosphere effects' rows: fully under water, not
	-- swimming on top (IsSubmerged); faster than a 60% mount, 12 yards a
	-- second (a glide's speed skyriding). The weather here, outdoors only:
	-- rain, snow, sandstorm, storm (rain at 60% or more), weather
	-- (any of them). The time of day by the tint's clock: dawn, day, dusk, night.)
	underwater = "underwater", submerged = "underwater", fast = "fast",
	rain = "rain", raining = "rain", snow = "snow", snowing = "snow", sandstorm = "sandstorm", sand = "sandstorm",
	storm = "storm", weather = "weather", dawn = "dawn", day = "day", daytime = "day", dusk = "dusk", night = "night",
	dead = "dead", ghost = "dead", casting = "casting", cast = "casting", channeling = "casting",
	-- (A fight starting or ending: only the Cards page's fight rows are read then.)
	entering = "entering", enter = "entering", leaving = "leaving", leave = "leaving",
	boss = "boss",
	-- (The tooltip being decided on, by kind: only the Tooltips row's rule reads them.)
	tipenemy = "tipenemy", tipfriendly = "tipfriendly", tipgather = "tipgather", tipquest = "tipquest",
	tipother = "tipother",
	tank = "tank", healer = "healer", heal = "healer", damage = "damage", dps = "damage",
	-- (Your class: its file name, lower case. All of them, so a rule reads on every client.)
	warrior = "warrior", paladin = "paladin", hunter = "hunter", rogue = "rogue", priest = "priest",
	deathknight = "deathknight", dk = "deathknight", shaman = "shaman", mage = "mage", warlock = "warlock",
	monk = "monk", druid = "druid", demonhunter = "demonhunter", dh = "demonhunter", evoker = "evoker",
}
-- The unit words, one list for every unit (2026-11-25, Tools/cql-words-plan.md):
-- one word, one fact, joined with and/or instead of a word for each mix
-- ("hostile and player", not enemyplayer). hostile: a red unit you can
-- attack; neutral: a yellow NPC, or an enemy player you can't attack yet;
-- player or npc: what it is (the kinds' rows, ns.TargetNameRow: a dead unit
-- counts as friendly). Your target's are bare words, targethostile... too;
-- the mouse's hover..., mouseover... too; your focus's focus..., with its
-- distance (focusnear, focusnear28). The old kind words (enemyplayer,
-- hoverhostilenpc...) stay, out of the rule editor.
ns.UNIT_ATOMS = { "hostile", "neutral", "player", "npc" }
for _, atom in ipairs(ns.UNIT_ATOMS) do
	ns.RULE_WORDS[atom], ns.RULE_WORDS["target" .. atom] = atom, atom
	ns.RULE_WORDS["hover" .. atom], ns.RULE_WORDS["mouseover" .. atom] = "hover" .. atom, "hover" .. atom
end
for _, prop in ipairs({ "", "self", "dead", "enemy", "friendly", "hostile", "neutral", "player", "npc", "near",
	"near28" }) do
	ns.RULE_WORDS["focus" .. prop] = "focus" .. prop
end
-- More about a unit, one list for all three (2026-11-25, phase 3): elite
-- (elite, rare elite or world boss), rare, boss (a world boss, the game's
-- boss mob, or in a dungeon or raid an elite at ?? or 2+ levels above you,
-- as the boss word tells it), quest (needed for one of your quests), tapped
-- (tagged by someone else), critter (a critter, totem or pet: the game's
-- creature type), targetingyou (its target is you). Words: targetelite...,
-- hoverelite..., focuselite...; targetingyou for your target, hover... and
-- focus... for the others. A secret answer reads false.
ns.UNIT_PROPS = { "elite", "rare", "boss", "quest", "tapped", "critter", "targetingyou" }
ns.UNIT_PROP_PREFIXES = { target = "target", hover = "hover", focus = "focus" }
function ns.UnitPropField(prefix, prop)
	if prefix == "target" and prop == "targetingyou" then return "targetingyou" end
	return prefix .. prop
end
for _, prefix in pairs(ns.UNIT_PROP_PREFIXES) do
	for _, prop in ipairs(ns.UNIT_PROPS) do
		local field = ns.UnitPropField(prefix, prop)
		ns.RULE_WORDS[field] = field
		if prefix == "hover" then ns.RULE_WORDS["mouseover" .. prop] = field end
	end
end
ns.CRITTER_TYPES = { [8] = true, [11] = true, [12] = true, [14] = true } -- (critter, totem, pet, wild pet)
-- Sets a unit's props on v (unit nil: none there, all false). want(field):
-- whether to work each out (the target's, by ns.RuleFacts' Want).
-- (Its helpers and StateWords': made once, fields of tickTables, not closures
-- made each call: each full rule facts working out made five, 2026-12-04.
-- Not locals: this main chunk is at its 200.)
function tickTables.PlainCall(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok or (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return nil end
	return a, b
end
function tickTables.UnitPropWanted(unit, want, prefix, prop)
	return unit ~= nil and (want == nil or want(ns.UnitPropField(prefix, prop)))
end
function tickTables.FrameShown(name)
	local frame = _G[name]
	return frame ~= nil and frame.IsShown ~= nil and ns.Flag(frame:IsShown()) and true or false
end
function tickTables.AskFlag(fn, ...) return type(fn) == "function" and ns.Flag(fn(...)) and true or false end
function tickTables.IsTrue(value) return value == true end
-- (An empty list never written to, for "or none"; the raid frames' holders.)
tickTables.NONE = {}
tickTables.RAID_HOLDERS = { "CompactRaidFrameContainer", "CompactPartyFrame" }
-- (ns.RuleFacts' Want: whether a word is worked out, all of them or only those
-- a rule names; its two inputs set by each full working out.)
function tickTables.FactsWant(field) return tickTables.factsAll or tickTables.factsUsed[field] == true end
-- (A unit's target's unit id, made once a unit: "target" -> "targettarget".)
tickTables.unitTarget = setmetatable({}, { __index = function(t, unit)
	local id = unit .. "target"
	t[unit] = id
	return id
end })
function ns.SetUnitProps(v, prefix, unit, want)
	local Plain, Want = tickTables.PlainCall, tickTables.UnitPropWanted
	local rank = (Want(unit, want, prefix, "elite") or Want(unit, want, prefix, "rare")
		or Want(unit, want, prefix, "boss")) and Plain(UnitClassification, unit) or nil
	v[prefix .. "elite"] = rank == "elite" or rank == "rareelite" or rank == "worldboss"
	v[prefix .. "rare"] = rank == "rare" or rank == "rareelite"
	local boss = false
	if Want(unit, want, prefix, "boss") then
		boss = rank == "worldboss" or Plain(UnitIsBossMob, unit) == true
		local level, mine = Plain(UnitLevel, unit), UnitLevel("player")
		if not boss and (rank == "elite" or rank == "rareelite") and type(level) == "number" then
			local _, kind = IsInInstance()
			boss = (kind == "party" or kind == "raid") and (level == -1 or (type(mine) == "number" and level >= mine + 2))
		end
	end
	v[prefix .. "boss"] = boss
	local quest = false
	if Want(unit, want, prefix, "quest") then
		quest = Plain(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true
			or Plain(UnitIsQuestBoss, unit) == true
	end
	v[prefix .. "quest"] = quest
	v[prefix .. "tapped"] = Want(unit, want, prefix, "tapped") and Plain(UnitIsTapDenied, unit) == true or false
	local critter = false
	if Want(unit, want, prefix, "critter") then
		local _, id = Plain(UnitCreatureType, unit)
		critter = ns.CRITTER_TYPES[id] == true
	end
	v[prefix .. "critter"] = critter
	v[ns.UnitPropField(prefix, "targetingyou")] = Want(unit, want, prefix, "targetingyou")
		and Plain(UnitIsUnit, tickTables.unitTarget[unit], "player") == true or false
end
-- The atoms from a unit's kind row (prefix "" for your target, "hover", "focus").
function ns.SetKindAtoms(v, prefix, row)
	v[prefix .. "hostile"] = row == "TargetEnemyPlayer" or row == "TargetEnemyNPC"
	v[prefix .. "neutral"] = row == "TargetNeutralPlayer" or row == "TargetNeutralNPC"
	v[prefix .. "player"] = row == "TargetEnemyPlayer" or row == "TargetNeutralPlayer" or row == "TargetFriendlyPlayer"
	v[prefix .. "npc"] = row == "TargetEnemyNPC" or row == "TargetNeutralNPC" or row == "TargetFriendlyNPC"
end
-- (One camera running, by its key in ns.activeCam: cam_flight, cam_idle...,
-- cam_chatcam; cam_script: a camera script playing. The rule editor's Camera
-- line picks them by name: ns.RULE_CAMERAS.)
ns.RULE_CAMERAS = {}
for _, cam in ipairs(ns.CAMERA_OFF_CAMS) do
	ns.RULE_CAMERAS[#ns.RULE_CAMERAS + 1] = { "cam_" .. cam[1], cam[1] }
end
ns.RULE_CAMERAS[#ns.RULE_CAMERAS + 1] = { "cam_chatcam", "chatcam" }
ns.RULE_CAMERAS[#ns.RULE_CAMERAS + 1] = { "cam_script" }
-- (cam_mouselook: the Shoulder Cam's Mouse Look on, Camera/MouseLook.lua; 2026-12-16,
-- the user: a rule word, so the Vignette and any row can go by it. Its third field: its name.)
ns.RULE_CAMERAS[#ns.RULE_CAMERAS + 1] = { "cam_mouselook", nil, "Mouse Look" }
for _, cam in ipairs(ns.RULE_CAMERAS) do
	ns.RULE_WORDS[cam[1]] = cam[1]
end

-- The unit under the mouse (2026-11-24, a player's wish: tooltips only on
-- corpses, or only over unit frames): the Target words again, for the
-- game's "mouseover" unit. Read as they are, not out of fights only as
-- target, enemy and friendly are: in a fight the game hides much of a
-- unit, and what it won't say reads false. hover: anything under the mouse;
-- hoverself: you; hoverdead: a dead one (a corpse to loot or skin);
-- hoverenemy: one you can attack (alive); hoverfriendly: the rest, the dead
-- too (as friendly is for your target); the kinds as enemyplayer and the
-- rest (ns.TargetNameRow); hoverframe: the mouse on a unit frame (yours,
-- your target's, party or raid frames), not out in the world. No near or
-- range words: a unit under the mouse can be anywhere in view.
-- ns.RuleFacts asks once a frame (and at once after the game's
-- UPDATE_MOUSEOVER_UNIT); worked out afresh only when the unit or the frame
-- under the mouse changed, or with force (its full working out, every
-- FACTS_HOLD: a mob dying under the mouse). true when a word changed.
-- (All on ns, no locals: this main chunk is at its 200.)
ns.hoverState = { fields = { "hover", "hoverself", "hoverdead", "hoverenemy", "hoverfriendly", "hoverenemyplayer",
	"hoverhostilenpc", "hoverneutralplayer", "hoverneutralnpc", "hoverfriendlyplayer", "hoverfriendlynpc",
	"hoverframe", "hoverhostile", "hoverneutral", "hoverplayer", "hovernpc" }, values = {} }
for _, prop in ipairs(ns.UNIT_PROPS) do -- (phase 3's: hoverelite and the rest)
	ns.hoverState.fields[#ns.hoverState.fields + 1] = ns.UnitPropField("hover", prop)
end
ns.hoverState.isField = {}
for _, field in ipairs(ns.hoverState.fields) do ns.hoverState.isField[field] = true end
ns.hoverState.watch = ns.TimedFrame("Frames.lua")
ns.hoverState.watch:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
ns.hoverState.watch:SetScript("OnEvent", function() ns.hoverState.at, ns.hoverState.read = nil, false end)
-- (Read only while a rule names a mouse word, ns.hoverState.used, set by
-- ns.CompileRule: kept till a /reload; or while the rule editor is up, for
-- its lit dots. Otherwise every mouse word reads false and nothing is read:
-- the 2026-11-24 release review, every player paying for it each frame, and
-- in instances, where the GUID is secret, the full working out every frame.)
-- Whether the mouse words are read now (a rule names one, or the editor's up): the frames pass wakes
-- for the mouse on a new unit only then (the wake frame below).
function ns.HoverWordsWanted()
	if ns.hoverState.used then return true end
	local editor = _G.CinematicRuleEditor
	return editor and editor:IsShown() and true or false
end
function ns.HoverWords(facts, now, force)
	local state = ns.hoverState
	if not ns.HoverWordsWanted() then
		state.read, state.at = false, nil
		-- (Already cleared: hover false means every mouse word is, as each
		-- needs a unit under the mouse. Called many times a frame.)
		if facts.hover == false then return false end
		local changed = false
		for _, field in ipairs(state.fields) do
			if facts[field] ~= false then facts[field], changed = false, true end
		end
		return changed
	end
	if not force and state.at == now then return false end
	state.at = now
	local exists = ns.Flag(UnitExists("mouseover")) and true or false
	local focus = exists and ns.MouseFocus() or nil
	-- (Secret first: in instances the GUID is secret even out of fights, and
	-- no test or compare may touch it. "exists and" only tests exists.)
	local guid = exists and UnitGUID("mouseover")
	local plain = not (issecretvalue and issecretvalue(guid))
	-- ("guid or nil": nothing under the mouse is false here, kept as nil.)
	if not force and plain and state.read and exists == state.exists and (guid or nil) == state.guid
		and focus == state.focus then
		return false
	end
	state.read, state.exists, state.guid, state.focus = true, exists, plain and guid or nil, focus
	local v = state.values
	local dead = exists and ns.Flag(UnitIsDeadOrGhost("mouseover")) and true or false
	local enemy = exists and not dead and ns.IsEnemyUnit("mouseover")
	local isSelf = exists and ns.Flag(UnitIsUnit("mouseover", "player")) and true or false
	local row = exists and not isSelf and ns.TargetNameRow and ns.TargetNameRow("mouseover") or nil
	-- (A unit frame: anything under the mouse but the world, WorldFrame and
	-- what's on it. A frame we can't read counts as the world.)
	local onFrame = false
	if exists and focus ~= nil then
		local f, world = focus, false
		for _ = 1, 8 do
			if f == nil then break end
			if f == WorldFrame then world = true break end
			local ok, parent = pcall(UIParent.GetParent, f)
			f = ok and not (issecretvalue and issecretvalue(parent)) and parent or nil
		end
		onFrame = not world
	end
	v.hover, v.hoverself, v.hoverdead = exists, isSelf, dead
	v.hoverenemy = enemy == true
	v.hoverfriendly = exists and (dead or enemy == false) or false
	v.hoverenemyplayer, v.hoverhostilenpc = row == "TargetEnemyPlayer", row == "TargetEnemyNPC"
	v.hoverneutralplayer, v.hoverneutralnpc = row == "TargetNeutralPlayer", row == "TargetNeutralNPC"
	v.hoverfriendlyplayer, v.hoverfriendlynpc = row == "TargetFriendlyPlayer", row == "TargetFriendlyNPC"
	v.hoverframe = onFrame
	ns.SetKindAtoms(v, "hover", row)
	ns.SetUnitProps(v, "hover", exists and not isSelf and "mouseover" or nil)
	local changed = false
	for _, field in ipairs(state.fields) do
		if facts[field] ~= v[field] then facts[field], changed = v[field], true end
	end
	return changed
end

-- Your focus (2026-11-25): the mouse's words for the game's "focus" unit,
-- read as they are (in fights too: what the game won't say reads false),
-- and focusnear/focusnear28 as near and near28 measure (false where the
-- game can't say: in a fight). Read in each full working out of
-- ns.RuleFacts, and only while a rule names a focus word (ns.focusState.used,
-- set by ns.CompileRule) or the rule editor is up, as the mouse words.
ns.focusState = { fields = {}, isField = {} }
for _, prop in ipairs({ "", "self", "dead", "enemy", "friendly", "hostile", "neutral", "player", "npc", "near",
	"near28" }) do
	ns.focusState.fields[#ns.focusState.fields + 1] = "focus" .. prop
	ns.focusState.isField["focus" .. prop] = true
end
for _, prop in ipairs(ns.UNIT_PROPS) do -- (phase 3's: focuselite and the rest)
	ns.focusState.fields[#ns.focusState.fields + 1] = "focus" .. prop
	ns.focusState.isField["focus" .. prop] = true
end
function ns.FocusWords(facts)
	local editor = _G.CinematicRuleEditor
	-- (ns.factsEvery: ns.RuleFactsAll asking for every word.)
	local exists = (ns.focusState.used or ns.factsEvery or editor and editor:IsShown())
		and ns.Flag(UnitExists("focus")) and true or false
	if not exists then
		for _, field in ipairs(ns.focusState.fields) do facts[field] = false end
		return
	end
	local dead = ns.Flag(UnitIsDeadOrGhost("focus")) and true or false
	local enemy = not dead and ns.IsEnemyUnit("focus")
	local isSelf = ns.Flag(UnitIsUnit("focus", "player")) and true or false
	local row = not isSelf and ns.TargetNameRow and ns.TargetNameRow("focus") or nil
	facts.focus, facts.focusself, facts.focusdead = true, isSelf, dead
	facts.focusenemy = enemy == true
	facts.focusfriendly = dead or enemy == false
	ns.SetKindAtoms(facts, "focus", row)
	ns.SetUnitProps(facts, "focus", not isSelf and "focus" or nil)
	local within = ns.UnitWithin
	facts.focusnear = not isSelf and within ~= nil and within("focus", 2) or false
	facts.focusnear28 = not isSelf and within ~= nil and within("focus", 4) or false
end

-- More of you and your screen (2026-11-25, Tools/cql-words-plan.md phase 2),
-- each read only while a rule names it (want: ns.RuleFacts' Want), else
-- false. A secret answer reads false. { word, aliases... }:
ns.STATE_WORDS = {
	{ "ghost" }, -- (a ghost after releasing; dead stays dead or a ghost)
	{ "dnd", "busy" }, -- (flagged busy)
	{ "vehicle", "invehicle" }, -- (in a vehicle or on a seat)
	{ "pet", "haspet" }, -- (a pet out)
	{ "leader", "groupleader" }, -- (your group's leader)
	{ "raidgroup", "inraid" }, -- (in a raid group, not a party; raid stays the place)
	{ "maxlevel" }, -- (at this client's level cap)
	{ "falling" }, -- (in the air, not flying: a jump or a fall)
	{ "controlled", "stunned", "cc" }, -- (stunned, feared, charmed...: not on a flight path)
	{ "talking", "dialog" }, -- (a conversation: gossip, quest text, a book, a talking head)
	{ "movie" }, -- (a game cinematic or movie playing)
	{ "mapopen", "map" }, -- (the world map up)
	{ "menuopen", "menu" }, -- (a game window up: bags aside, as the camera modes wait for one)
	{ "editmode" }, -- (Edit Mode open)
	{ "mouselook", "mouseturning" }, -- (turning with a mouse button held)
	{ "gamepad", "controller" }, -- (playing on a gamepad right now)
	{ "sanctuary" }, { "contested" }, -- (the zone's PvP: a sanctuary, a contested zone)
	{ "scenario" }, -- (in a scenario)
	-- (Phase 2's rest, 2026-11-25. No lowhealth: your health reads secret on
	-- Forever even out of fights, engine rule forever.unithealth.group-secret.)
	{ "pvpfight", "pvpcombat" }, -- (a fight against players: a BG, an arena, or an enemy player at it, as the Cards' PvP fight)
	{ "aggro", "threat" }, -- (a mob on you: the game's threat, where it says)
	{ "shapeshifted", "form", "inform" }, -- (a druid's, shaman's, priest's or warlock's form; not stances)
	{ "warmode" }, { "delve" }, { "mythicplus", "keystone" }, -- (retail's)
	{ "housing", "house" }, -- (in a house or on its plot: retail's housing)
}
for _, words in ipairs(ns.STATE_WORDS) do
	for _, word in ipairs(words) do ns.RULE_WORDS[word] = words[1] end
end
-- (The gamepad in use, as the game last said: GAME_PAD_ACTIVE_CHANGED. Till
-- it says, a gamepad switched on counts.)
ns.gamePadState = ns.TimedFrame("Frames.lua")
pcall(ns.gamePadState.RegisterEvent, ns.gamePadState, "GAME_PAD_ACTIVE_CHANGED")
ns.gamePadState:SetScript("OnEvent", function(self, _, active) self.active = active and true or false end)
-- (On ns, not a local: this main chunk is at its 200.)
ns.TALK_FRAMES = { "GossipFrame", "QuestFrame", "ItemTextFrame", "TalkingHeadFrame" }
function ns.StateWords(facts, want)
	local Shown, Ask = tickTables.FrameShown, tickTables.AskFlag
	-- (ghost, dnd, vehicle, pet, leader, raidgroup, maxlevel, aggro,
	-- shapeshifted, warmode, sanctuary, contested, scenario, delve and
	-- mythicplus: by event, ns.AddEventFact, 2026-12-06.)
	facts.falling = want("falling") and Ask(IsFalling)
	-- (A secret answer is false: not "no control".)
	local full = nil
	if want("controlled") and type(HasFullControl) == "function" then full = HasFullControl() end
	facts.controlled = full == false and not ns.Flag(ns.OnTaxi()) or false
	local talking = false
	if want("talking") then
		for _, name in ipairs(ns.TALK_FRAMES) do
			if Shown(name) then talking = true break end
		end
		-- (Talking with the game's windows hidden, as DialogueUI does.)
		local manager, types = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
		if not talking and manager and manager.IsInteractingWithNpcOfType and types then
			talking = Ask(manager.IsInteractingWithNpcOfType, types.Gossip)
				or Ask(manager.IsInteractingWithNpcOfType, types.QuestGiver)
		end
	end
	facts.talking = talking
	facts.movie = want("movie") and (Shown("CinematicFrame") or Shown("MovieFrame"))
	facts.mapopen = want("mapopen") and Shown("WorldMapFrame")
	facts.menuopen = want("menuopen") and ns.MenuWindowOpen ~= nil and ns.MenuWindowOpen() and true or false
	facts.editmode = want("editmode") and Shown("EditModeManagerFrame")
	facts.mouselook = want("mouselook") and Ask(IsMouselooking)
	if want("gamepad") then
		local active = ns.gamePadState.active
		if active == nil then active = ns.IsGamePadOn() and true or false end
		facts.gamepad = active
	else
		facts.gamepad = false
	end
	-- (A fight against players: as the Cards' Entering a PvP fight tells it,
	-- read out of fights, where it's plain, and held into the fight.)
	if want("pvpfight") and ns.CardPvpFight then
		local state = ns.pvpFightState or {}
		ns.pvpFightState = state
		local ok, how = pcall(ns.CardPvpFight)
		how = ok and how or nil
		if not facts.combat then state.held = how ~= nil end
		facts.pvpfight = facts.combat and (state.held or how ~= nil) or false
	else
		facts.pvpfight = false
	end
	facts.housing = want("housing") and C_Housing ~= nil and Ask(C_Housing.IsInsideHouseOrPlot) or false
end

-- The words some rule names (field -> true, set by ns.CompileRule, kept till
-- a /reload, 2026-11-25): ns.RuleFacts works out the rest only while the rule
-- editor is up (its dots) or ns.RuleFactsAll asks, and reads them false
-- otherwise. The words every row's ticks and other code read straight from
-- the facts (combat, calm, the camera, target and place words, group,
-- mounted, near: MARK_WHEN_WORDS) are always worked out. Rules come from
-- profiles, shared strings, migrations and triggers too, so the words are
-- taken as each rule is compiled, not as the settings close.
ns.factsUsed = {}
-- word[secs:n] (2026-12-19, a CQL word once it has been true that long without a break: autorun[secs:15]).
-- Named in the brackets, so another setting can join secs later. Each one a rule names, set by
-- ns.CompileRule and kept as factsUsed is; its answer a field of the facts ("autorun[secs:15]"), worked out in each full working out of ns.RuleFacts. heldDue: when the next one comes
-- true, so the facts are worked out afresh and the watch and the camera director look then: no event fires.
ns.heldWords, ns.heldByKey = {}, {}
tickTables.heldSince, tickTables.heldDue = {}, math.huge
function ns.HeldWordDue() return tickTables.heldDue end
-- (Every count from now: for a test run again in the same session, Dev/RuleWordsTest.lua.)
function ns.HeldWordsRestart() for field in pairs(tickTables.heldSince) do tickTables.heldSince[field] = nil end end
function tickTables.UpdateHeld(facts, now)
	local since, due = tickTables.heldSince, math.huge
	for _, held in ipairs(ns.heldWords) do
		local field, on = held.field
		-- (The fight and the Calm Timer together as combat, whoever asks: a caller that counts the fight
		-- alone must not start the count over in the calm.)
		if field == "combat" then
			on = tickTables.heldFight or facts.calm
		elseif field == "nocombat" then
			on = not (tickTables.heldFight or facts.calm)
		else
			on = facts[field]
		end
		local value = false
		if on then
			local from = since[field] or now
			since[field] = from
			local at = from + held.secs
			if now >= at then
				value = true
			elseif at < due then
				due = at
			end
		else
			since[field] = nil
		end
		-- (Come true or gone: the facts watch looks, whoever's working out found it.)
		if facts[held.key] ~= value then
			facts[held.key] = value
			tickTables.factsEvented = true
		end
	end
	tickTables.heldDue = due
end

do
	local OPERATORS = { ["and"] = "and", ["&"] = "and", ["&&"] = "and", ["or"] = "or", ["|"] = "or", ["||"] = "or",
		["not"] = "not", ["!"] = "not" }
	local compiled = {}
	-- (A value word's token shows as written, in messages.)
	local AXIS_TOKEN = { __tostring = function(t) return t.axis .. ":" .. table.concat(t.values, ",") end }
	-- (word[secs:n]: the word once it has held that long, tickTables.UpdateHeld.)
	local HELD_TOKEN = { __tostring = function(t) return ("%s[secs:%g]"):format(t.held, t.secs) end }
	-- (True for a moment only: nothing to hold.)
	local NO_HOLD = { entering = true, leaving = true, tipenemy = true, tipfriendly = true, tipgather = true,
		tipquest = true, tipother = true }

	local function Tokens(text)
		local tokens = {}
		local i = 1
		while i <= #text do
			local c = text:sub(i, i)
			if c:find("%s") then
				i = i + 1
			elseif c == "(" or c == ")" then
				tokens[#tokens + 1] = c
				i = i + 1
			elseif c == "&" or c == "|" or c == "!" then
				local run = text:match("^[&|]+", i) or c
				tokens[#tokens + 1] = OPERATORS[run] or run
				i = i + #run
			else
				local word = text:match("^[%w_]+", i)
				if not word then
					return nil, ("can't read \"%s\""):format(c)
				end
				i = i + #word
				word = word:lower()
				if text:sub(i, i) == ":" then
					-- (A value word, axis:value: RuleAxes.lua, 2026-11-25. A
					-- quoted value keeps its spaces; else commas list several.)
					local values = {}
					local quoted = text:match('^"([^"]*)"', i + 1)
					if quoted then
						values[1] = quoted:lower()
						i = i + 1 + #quoted + 2
					else
						local run = text:match("^[%w_,%.%-']+", i + 1) or ""
						for value in run:gmatch("[^,]+") do values[#values + 1] = value:lower() end
						i = i + 1 + #run
					end
					tokens[#tokens + 1] = setmetatable({ axis = word, values = values }, AXIS_TOKEN)
				elseif text:sub(i, i) == "[" then
					local number = text:match("^%[%s*[Ss][Ee][Cc][Ss]%s*:%s*(%d*%.?%d+)%s*%]", i)
					if not number then
						local name = text:match("^%[%s*([%a_]+)%s*:", i)
						if name and name:lower() ~= "secs" then
							return nil, ("\"%s\" isn't a [ ] setting: use secs, like %s[secs:15]"):format(name, word)
						end
						return nil, ("\"%s[ ]\" needs secs and a number, like %s[secs:15]"):format(word, word)
					end
					i = text:find("]", i, true) + 1
					tokens[#tokens + 1] = setmetatable({ held = word, secs = tonumber(number) }, HELD_TOKEN)
				else
					tokens[#tokens + 1] = OPERATORS[word] or word
				end
			end
		end
		return tokens
	end

	-- Recursive descent: or binds loosest, then and, then not.
	function ns.CompileRule(text)
		local cached = compiled[text]
		if cached then
			return cached[1], cached[2]
		end
		local tokens, err = Tokens(text)
		local pos = 1
		local usesHover = false -- (a mouse word in it: ns.HoverWords reads from then on)
		local usesFocus = false -- (a focus word: ns.FocusWords, the same)
		local words = {} -- (every word it names: ns.factsUsed)
		local holds = {} -- (its word[secs:n]: ns.heldByKey)
		local Or
		local function Unary()
			local token = tokens[pos]
			if token == "not" then
				pos = pos + 1
				local inner = Unary()
				return inner and function(f) return not inner(f) end
			elseif token == "(" then
				pos = pos + 1
				local inner = Or()
				if not inner then return nil end
				if tokens[pos] ~= ")" then
					err = err or "a ( has no )"
					return nil
				end
				pos = pos + 1
				return inner
			elseif token == nil then
				err = err or "it ends too soon"
			elseif token == "and" or token == "or" then
				err = err or ("%s needs a word before it"):format(token:upper())
			elseif token == ")" then
				err = err or (tokens[pos - 1] == "(" and "a ( ) has nothing in it" or "a word is missing before a )")
			elseif type(token) == "table" and token.held then
				local field = ns.RULE_WORDS[token.held]
				if not field then
					err = err or ("\"%s\" isn't a word it knows"):format(token.held)
					return nil
				elseif NO_HOLD[field] then
					err = err or ("\"%s\" is only true for a moment: it can't take [secs:n]"):format(token.held)
					return nil
				end
				pos = pos + 1
				if ns.hoverState.isField[field] then usesHover = true end
				if ns.focusState.isField[field] then usesFocus = true end
				words[field] = true
				local key = ("%s[secs:%g]"):format(field, token.secs)
				holds[key] = { key = key, field = field, secs = token.secs }
				-- (combat and nocombat go by who's asking, ns.RuleFactsFor: the word as asked now, and held.)
				if field == "combat" or field == "nocombat" then
					return function(f) return f[field] and f[key] end
				end
				return function(f) return f[key] end
			elseif type(token) == "table" then
				-- (axis:value: RuleAxes.lua's ns.AxisTest. Its axis read from now.)
				local test, why
				if ns.AxisTest then test, why = ns.AxisTest(token.axis, token.values) end
				if not test then
					err = err or why or ("\"%s\" isn't a word it knows"):format(tostring(token))
					return nil
				end
				pos = pos + 1
				words["axis:" .. token.axis] = true
				return test
			elseif ns.RULE_WORDS[token] then
				local field = ns.RULE_WORDS[token]
				pos = pos + 1
				if ns.hoverState.isField[field] then usesHover = true end
				if ns.focusState.isField[field] then usesFocus = true end
				words[field] = true
				return function(f) return f[field] end
			else
				err = err or ("\"%s\" isn't a word it knows"):format(token)
			end
		end
		local function And()
			local left = Unary()
			while left and tokens[pos] == "and" do
				pos = pos + 1
				local a, b = left, Unary()
				left = b and function(f) return a(f) and b(f) end
			end
			return left
		end
		function Or()
			local left = And()
			while left and tokens[pos] == "or" do
				pos = pos + 1
				local a, b = left, And()
				left = b and function(f) return a(f) or b(f) end
			end
			return left
		end
		local test
		if tokens then
			test = Or()
			if test and tokens[pos] ~= nil then
				test, err = nil, ("\"%s\" is out of place"):format(tostring(tokens[pos]))
			end
		end
		if test and usesHover then ns.hoverState.used = true end
		if test and usesFocus then ns.focusState.used = true end
		if test then
			local new = false
			for field in pairs(words) do
				if not ns.factsUsed[field] then ns.factsUsed[field], new = true, true end
			end
			for key, held in pairs(holds) do
				if not ns.heldByKey[key] then
					ns.heldByKey[key], new = held, true
					ns.heldWords[#ns.heldWords + 1] = held
				end
			end
			-- (A word no rule named before: the shared facts worked out again
			-- now, so the caller's test reads it right the first time.)
			if new and ns.RefreshRuleFacts then ns.RefreshRuleFacts() end
			-- (And the facts watch looks at its next run, whatever FactsLookDue's
			-- gates say: a word first named standing still has no last value
			-- to compare, so its first change would pass unseen. 2026-12-07.)
			if new then tickTables.factsEvented = true end
		end
		compiled[text] = { test, not test and err or nil, test and words or nil }
		return test, not test and err or nil
	end
	-- The words a rule names (its facts' fields, "axis:<name>" for zone: and the like), a kept set, or nil
	-- when it can't be read. For the camera director: which of them can change with no event (Director.lua).
	function ns.RuleWords(text)
		if type(text) ~= "string" then return nil end
		if not compiled[text] then ns.CompileRule(text) end
		return compiled[text] and compiled[text][3]
	end

	-- A row's ticks as a rule, for a row whose ticks are the shared lists
	-- (Always, the Combat dropdown's, the targets, the places): "always",
	-- "never" or the words joined by OR. Rows whose ticks are settings of their
	-- own (names, plates, marks) give theirs by ns.TICKS_RULE (key pattern ->
	-- function(key)).
	ns.TICKS_RULE = {}
	local PLACE_WORD = { bgShow = "bg", worldShow = "world", cityShow = "city", groupShow = "group",
		instanceShow = "instance" }
	function ns.RowTicksRule(key)
		for pattern, Rule in pairs(ns.TICKS_RULE) do
			if key:find(pattern) then return Rule(key) end
		end
		if ns.IsCineShowOn(key) then return "always" end
		local words = {}
		local function Add(on, word) if on then words[#words + 1] = word end end
		Add(ns.IsCombatShowOn(key), "combat")
		Add(ns.IsCalmShowOn(key), "calm")
		Add(ns.IsQuietShowOn(key), "nocombat")
		Add(ns.IsCamShowOn(key), "camera")
		Add(ns.IsEnemyShowOn(key), "enemy")
		Add(ns.IsFriendlyShowOn(key), "friendly")
		for _, place in ipairs(ns.PLACE_SHOW) do
			Add(PLACE_WORD[place.list] and ns.IsPlaceShowOn(place.list, key), PLACE_WORD[place.list])
		end
		return #words > 0 and table.concat(words, " or ") or "never"
	end

	-- The grids' Roles column is gone (2026-11-02): a row it kept hidden while
	-- you're a role (tankHide, healerHide, damageHide: key -> true) gets "and
	-- not <role>" on its rule, its ticks as one when it had none. (Heal Vision's,
	-- healers only to start with, is gone: it's for every role now.) The lists
	-- are emptied after: run on load and on each profile loaded.
	local OLD_ROLES = { { "tankHide", "tank" }, { "healerHide", "healer" }, { "damageHide", "damage" } }
	function ns.MigrateRoleHides()
		local db = ns.db
		local function Hidden(list, key)
			if type(db[list]) == "table" then return db[list][key] end
		end
		local keys = {}
		for _, role in ipairs(OLD_ROLES) do
			if type(db[role[1]]) == "table" then
				for key, hidden in pairs(db[role[1]]) do
					if hidden == true and key ~= "healVision" then keys[key] = true end
				end
			end
		end
		for key in pairs(keys) do
			local nots = {}
			for _, role in ipairs(OLD_ROLES) do
				if Hidden(role[1], key) then nots[#nots + 1] = "not " .. role[2] end
			end
			local rule = db.frameRules and db.frameRules[key]
			local text
			if type(rule) == "string" and rule:find("%S") then
				text = "(" .. rule .. ")"
			else
				text = ns.RowTicksRule(key)
				text = text ~= "always" and text ~= "never" and "(" .. text .. ")" or text
			end
			if text ~= "never" then
				db.frameRules = db.frameRules or {}
				db.frameRules[key] = (text == "always" and "" or text .. " and ") .. table.concat(nots, " and ")
			end
		end
		for _, role in ipairs(OLD_ROLES) do db[role[1]] = nil end
	end

	-- (Each row's answer kept while the shared facts' stamp stays the same:
	-- asked ~20 times a frame in CineMode, mostly the same rows again.)
	-- (Rule or ticks alike, mostly ticks: kept at most SHOWN_KEEP seconds, so a
	-- rule or tick changed on a page shows within that.)
	local SHOWN_KEEP = 0.5
	local shown, shownStamp, shownAt = {}, {}, {}
	local function Shows(key, facts)
		local test = ns.RuleTest(key)
		if test then
			return test(facts) and true or false
		end
	end
	function ns.RuleShows(key, facts)
		if facts ~= ns.sharedFacts or key == nil then return Shows(key, facts) end
		local stamp, now = ns.factsStamp, GetTime()
		local at = shownAt[key]
		if shownStamp[key] == stamp and at and now >= at and now - at < SHOWN_KEEP then return shown[key] end
		local answer = Shows(key, facts)
		shown[key], shownStamp[key], shownAt[key] = answer, stamp, now
		return answer
	end
	-- The row's rule, compiled, when it has one that reads. (Kept per row till
	-- its text changes: asked for each row on every tick.)
	local ruleText, ruleTest = {}, {}
	function ns.RuleTest(key)
		key = ns.FollowKey(key)
		local text = ns.db.frameRules and ns.db.frameRules[key]
		if text == ruleText[key] then
			return ruleTest[key]
		end
		local test
		if type(text) == "string" and text:find("%S") then
			test = (ns.CompileRule(text))
		end
		ruleText[key], ruleTest[key] = text, test
		return test
	end

	-- Whether you're casting and a rule names it: such a cast counts as a fight
	-- for the fades (ns.FadeInTime), or the Fade in time would use up a short
	-- cast. Worked out once a frame, the rules read only during a cast.
	-- (Whether a rule's text names a cast: kept per text, as it was lowered
	-- and searched for each rule every frame of a cast, 2026-12-06 CQL audit.
	-- ns.perfOld.castRule: searched each time, as before.)
	local castRuleAt, castRuleOn, castNamed = nil, nil, {}
	function ns.CastingRuleOn()
		local now = GetTime()
		if now == castRuleAt then
			return castRuleOn
		end
		castRuleAt, castRuleOn = now, false
		if ns.db.frameRules and (ns.Flag(UnitCastingInfo("player")) or ns.Flag(UnitChannelInfo("player"))) then
			local old = ns.perfOld and ns.perfOld.castRule
			for _, text in pairs(ns.db.frameRules) do
				if type(text) == "string" then
					local named = not old and castNamed[text]
					if named == nil or old then
						local lower = text:lower()
						named = (lower:find("%f[%w_]cast") or lower:find("%f[%w_]channeling")) and true or false
						if not old then castNamed[text] = named end
					end
					if named then
						castRuleOn = true
						break
					end
				end
			end
		end
		return castRuleOn
	end

	-- Whether a unit is within an interact distance (the rules' near: 2,
	-- about 11 yards; near28: 4, about 28). False when it can't say.
	-- Never asked in a fight: retail blocks it there and blames us, for
	-- nameplate units (dozens of times a second) and for "target" too, asked
	-- from the game's code or from a frame of our own alike (tested 2026-10-29).
	-- True or false; nil when nothing can say.
	local function InteractDistance(unit, index)
		if InCombatLockdown() then
			return nil
		end
		local ok, near = pcall(CheckInteractDistance, unit, index)
		if ok and near ~= nil and not (issecretvalue and issecretvalue(near)) then
			return near and true or false
		end
	end
	local function UnitWithin(unit, index)
		return InteractDistance(unit, index) or false
	end
	ns.UnitWithin = UnitWithin -- (the focus words' focusnear: ns.FocusWords)
	-- The rules' near and near28: in a fight, where nothing can say, as it
	-- was last measured for the same target (so not near doesn't turn true
	-- the moment a fight starts); a new target in one: false.
	local targetSerial = 0
	local targetWatch = ns.TimedFrame("Frames.lua")
	targetWatch:RegisterEvent("PLAYER_TARGET_CHANGED")
	targetWatch:SetScript("OnEvent", function() targetSerial = targetSerial + 1 end)
	local nearKept, nearKeptFor = {}, {}
	local function TargetWithin(index)
		local near = InteractDistance("target", index)
		if near ~= nil then
			nearKept[index], nearKeptFor[index] = near, targetSerial
			return near
		end
		return nearKeptFor[index] == targetSerial and nearKept[index] or false
	end

	-- The 40-yard bands (elite40, In40, Past40): no interact distance goes
	-- past 28, so a 40-yard spell's range from your action bars (harmful for
	-- enemies, helpful for friends; plain in retail fights, tested with
	-- Lightning Bolt). Looked for again every few seconds (bars and talents
	-- change). False with no such spell.
	-- The rules' Spell range bands, the same words on every class: your
	-- target within reach of your shortest spell in the band (a range up to
	-- the next band's start counts in it: 28 yards goes in 20-25). A class
	-- with none in it falls back to the next band down, never up, so a band
	-- never counts further than it says; with none below either, false.
	-- Attack spells for enemies, helpful ones for friends, each on its own.
	local RANGE_YARDS, RANGE_LOOK_EVERY = 40, 3
	local RANGE_BANDS = {
		{ field = "range5to10", from = 0, label = "5-10" },
		{ field = "range20to25", from = 20, label = "20-25" },
		{ field = "range30to35", from = 30, label = "30-35" },
		{ field = "range40plus", from = 40, label = "40" },
	}
	ns.RANGE_BANDS = RANGE_BANDS
	local rangeSpells, rangeLookAt = { SLOW = 60 }, -math.huge
	local RANGE_TESTS = {
		harmful = C_Spell and C_Spell.IsSpellHarmful or IsHarmfulSpell, -- dont-ok: lua-local-before-defined (the game's)
		helpful = C_Spell and C_Spell.IsSpellHelpful or IsHelpfulSpell,
	}
	-- (Each band's shortest spell: bandSpells[i].harmful = id, its yards
	-- in bandSpells[i].harmfulYards.)
	local bandSpells = {}
	for i = 1, #RANGE_BANDS do bandSpells[i] = {} end
	local function BandOf(yards)
		for i = #RANGE_BANDS, 1, -1 do
			if yards >= RANGE_BANDS[i].from then return i end
		end
	end
	-- (Every harmful and helpful spell on your bars, the longest range
	-- first, melee ones last: OutOfRange asks them in turn.)
	local farSpells = { harmful = {}, helpful = {} }
	local farYards = {}
	-- (Each bar spell's least and most range, for SpellReaches: Charge's 8-25.)
	local spellMin, spellMax = {}, {}
	local function ByRange(a, b)
		if farYards[a] ~= farYards[b] then return farYards[a] > farYards[b] end
		return a < b
	end
	local function FindRangeSpells()
		rangeSpells.harmful, rangeSpells.helpful, rangeSpells.secretSkipped = nil, nil, false
		for _, band in ipairs(bandSpells) do wipe(band) end
		wipe(farSpells.harmful)
		wipe(farSpells.helpful)
		wipe(farYards)
		wipe(spellMin)
		wipe(spellMax)
		local best = {}
		local count = ns.garbageCount
		count.rangeReads = count.rangeReads + 1
		for slot = 1, 180 do
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and issecretvalue and (issecretvalue(kind) or issecretvalue(id)) then
				rangeSpells.secretSkipped = true -- (read again on the 3 s pace: LookForRangeSpells)
			elseif ok and kind == "spell" and type(id) == "number" then
				local maxRange, minRange
				if C_Spell and C_Spell.GetSpellInfo then
					count.rangeSpells = count.rangeSpells + 1
					local okInfo, info = pcall(C_Spell.GetSpellInfo, id)
					if okInfo and type(info) == "table" then
						maxRange, minRange = info.maxRange, info.minRange
					end
				elseif GetSpellInfo then
					minRange, maxRange = select(5, GetSpellInfo(id))
				end
				if issecretvalue and (issecretvalue(minRange) or issecretvalue(maxRange)) then
					rangeSpells.secretSkipped = true
				end
				-- (Classic Era, game 11509, gives Auto Shot's the wrong way round,
				-- 35 as its least and 0 as its most (tested): the larger is the range.)
				if type(minRange) == "number" and not (issecretvalue and issecretvalue(minRange))
					and (type(maxRange) ~= "number" or (not (issecretvalue and issecretvalue(maxRange)) and minRange > maxRange)) then
					maxRange = minRange
				end
				local plainMin = type(minRange) == "number" and not (issecretvalue and issecretvalue(minRange))
				local plainMax = type(maxRange) == "number" and not (issecretvalue and issecretvalue(maxRange))
				if plainMin and plainMax and minRange > 0 and minRange < maxRange then
					spellMin[id], spellMax[id] = minRange, maxRange
				end
				-- (Melee spells say 0 or nothing: still asked last, for the reach of your weapon.)
				local yards = type(maxRange) == "number" and not (issecretvalue and issecretvalue(maxRange))
					and maxRange or 0
				if not farYards[id] then
					for key, test in pairs(RANGE_TESTS) do
						local okTest, is = pcall(test, id)
						-- (A helpful spell with no range is self-only, Demon Skin or
						-- Life Tap: it answers "not in range" on anyone else, your
						-- pet beside you too. Melee attacks do say 0 and stay.)
						if okTest and is == true and (key == "harmful" or yards > 0) then
							local list = farSpells[key]
							list[#list + 1] = id
							farYards[id] = yards
						end
					end
				end
				if type(maxRange) == "number" and not (issecretvalue and issecretvalue(maxRange))
					and maxRange > 0 then
					for key, test in pairs(RANGE_TESTS) do
						local okTest, is = pcall(test, id)
						if okTest and is == true then
							-- (The nearest range at or past 40, so the word means about 40.)
							if maxRange >= RANGE_YARDS and (not best[key] or maxRange < best[key]) then
								rangeSpells[key], best[key] = id, maxRange
							end
							local band = bandSpells[BandOf(maxRange)]
							local had = band[key .. "Yards"]
							if not had or maxRange < had then
								band[key], band[key .. "Yards"] = id, maxRange
							end
						end
					end
				end
			end
		end
		table.sort(farSpells.harmful, ByRange)
		table.sort(farSpells.helpful, ByRange)
	end
	-- Whether a unit is within a spell's most range: true, false, or nil when
	-- it can't say. A spell with a least range (Charge, 8-25) says "not in
	-- range" too close as well as too far: out of fights the ~11-yard
	-- interact distance tells them apart; in a fight (it can't be asked
	-- there) its "no" is nil, so the next spell answers (2026-11-24: a
	-- warrior's plates faded as far away within 8 yards).
	local function SpellReaches(id, unit)
		local inRange = C_Spell and C_Spell.IsSpellInRange or IsSpellInRange
		if not id or not inRange then return nil end
		-- (Old clients want the name and answer 1 or 0.)
		local spell = C_Spell and C_Spell.IsSpellInRange and id or (GetSpellInfo and GetSpellInfo(id))
		local ok, answer = pcall(inRange, spell, unit)
		if ok and answer ~= nil and not (issecretvalue and issecretvalue(answer)) then
			local reaches = answer == true or answer == 1
			if reaches or not spellMin[id] then return reaches end
			local near = InteractDistance(unit, 2)
			if near == nil then return nil end
			if near then return spellMax[id] >= 11 or nil end
			return false
		end
	end
	-- (Read again when your bars, spells, form or talents change (the rings'
	-- events, rings.watch below, put rangeLookAt back), else once a minute;
	-- every RANGE_LOOK_EVERY seconds only while the last read skipped a secret
	-- spell or range (a fight). Every 3 s, each read asked C_Spell.GetSpellInfo
	-- for every bar spell, a new table each: 18 spells, ~1.6 KB/s in a fight,
	-- run q1d09 2026-12-04. ns.perfOld.rangeLook: every 3 s.)
	local function LookForRangeSpells()
		local now = GetTime()
		local every = (rangeSpells.secretSkipped or (ns.perfOld and ns.perfOld.rangeLook)) and RANGE_LOOK_EVERY
			or rangeSpells.SLOW
		if now - rangeLookAt >= every then
			rangeLookAt = now
			FindRangeSpells()
		end
	end
	local function UnitWithin40(unit, enemyOnly)
		LookForRangeSpells()
		local answer = SpellReaches(rangeSpells.harmful, unit)
		if answer == nil and not enemyOnly then
			answer = SpellReaches(rangeSpells.helpful, unit)
		end
		return answer or false
	end
	-- A band's spell of a kind (harmful or helpful), falling back down:
	-- its id, its yards and the band it's from; nil with none at or below.
	local function BandSpell(index, key)
		for i = index, 1, -1 do
			local band = bandSpells[i]
			if band[key] then return band[key], band[key .. "Yards"], i end
		end
	end
	local function TargetInBand(index)
		local answer = SpellReaches((BandSpell(index, "harmful")), "target")
		if answer == nil then
			answer = SpellReaches((BandSpell(index, "helpful")), "target")
		end
		return answer or false
	end
	-- About how far your target is, from your harmful spells on your bars
	-- (asked shortest range first): between the longest range that doesn't
	-- reach it and the shortest that does; a melee one (0: your weapon's reach)
	-- counts as 5. Nil when none can say. Answers in a fight too. For the
	-- Shoulder Cam's turn follow (ShoulderCam.lua).
	function ns.TargetSpellYards()
		LookForRangeSpells()
		local short = 0
		for i = #farSpells.harmful, 1, -1 do
			local id = farSpells.harmful[i]
			local yards = farYards[id] == 0 and 5 or farYards[id]
			local reaches = SpellReaches(id, "target")
			if reaches then return (short + yards) / 2 end
			if reaches == false then short = math.max(short, yards) end
		end
	end
	-- What a band measures with on this character, for its button's tip.
	function ns.RangeBandInfo(field)
		LookForRangeSpells()
		local index
		for i, band in ipairs(RANGE_BANDS) do
			if band.field == field then index = i end
		end
		if not index then return "" end
		-- (Just the spell and its range: the attack one, then a helpful one.)
		local lines = {}
		for _, kind in ipairs({ "harmful", "helpful" }) do
			local id, yards = BandSpell(index, kind)
			if id then
				local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
					or GetSpellInfo and GetSpellInfo(id) or tostring(id)
				lines[#lines + 1] = (L["%s, %d yards"]):format(name, yards)
			end
		end
		return #lines > 0 and table.concat(lines, "\n") or L["No spell"]
	end
	-- /cine debug spellrange: what the finder sees on your bars.
	function ns.ReportSpellRange()
		local function Show(fn, ...)
			if not fn then return "no api" end
			local ok, value = pcall(fn, ...)
			if not ok then return "error" end
			if issecretvalue and issecretvalue(value) then return "secret" end
			return tostring(value)
		end
		ns.Print(("spellrange: game %s, in combat %s, target %s (%s)"):format(tostring((select(4, GetBuildInfo()))),
			tostring(InCombatLockdown()), Show(UnitName, "target"), ns.HasTarget() and "enemy " .. tostring(ns.IsEnemyUnit("target")) or "none"))
		local kinds, spells = {}, 0
		for slot = 1, 180 do
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and kind then
				kinds[kind] = (kinds[kind] or 0) + 1
				if kind == "spell" and spells < 20 then
					spells = spells + 1
					local name, maxRange, minRange = "?", "?", "?"
					if C_Spell and C_Spell.GetSpellInfo then
						local okInfo, info = pcall(C_Spell.GetSpellInfo, id)
						if okInfo and type(info) == "table" then
							name, maxRange, minRange = tostring(info.name), tostring(info.maxRange), tostring(info.minRange)
						end
					end
					local inRange = C_Spell and C_Spell.IsSpellInRange or IsSpellInRange
					ns.Print(("  slot %d: %s %s, range %s-%s, harmful %s, helpful %s, reaches target %s"):format(slot,
						tostring(id), name, minRange, maxRange, Show(RANGE_TESTS.harmful, id), Show(RANGE_TESTS.helpful, id),
						Show(inRange, id, "target")))
				end
			end
		end
		local list = {}
		for kind, count in pairs(kinds) do list[#list + 1] = kind .. " " .. count end
		ns.Print("  action kinds: " .. (#list > 0 and table.concat(list, ", ") or "none"))
		rangeLookAt = -math.huge
		LookForRangeSpells()
		for i, band in ipairs(RANGE_BANDS) do
			local harmful, harmfulYards, harmfulFrom = BandSpell(i, "harmful")
			local helpful, helpfulYards, helpfulFrom = BandSpell(i, "helpful")
			ns.Print(("  %s: harmful %s (%s yd, band %s), helpful %s (%s yd, band %s), target in it %s"):format(band.label,
				tostring(harmful), tostring(harmfulYards), tostring(harmfulFrom), tostring(helpful), tostring(helpfulYards),
				tostring(helpfulFrom), ns.HasTarget() and tostring(TargetInBand(i)) or "no target"))
		end
		ns.Print(("  40-yard (elite40, Distance rows): harmful %s, helpful %s"):format(
			tostring(rangeSpells.harmful), tostring(rangeSpells.helpful)))
		ns.Print(("  Out of range rows: %d harmful, %d helpful, longest %s (%s yd) / %s (%s yd); target out of range %s"):format(
			#farSpells.harmful, #farSpells.helpful, tostring(farSpells.harmful[1]),
			tostring(farYards[farSpells.harmful[1] or 0]), tostring(farSpells.helpful[1]),
			tostring(farYards[farSpells.helpful[1] or 0]),
			ns.HasTarget() and tostring(ns.UnitInBand("target", "OutOfRange")) or "no target"))
	end
	-- Whether a unit's that far from you, for the Nameplates page's rows with
	-- a Distance (Core's MARK_DISTANCES): In11, In28 and In40 within about 11,
	-- 28 or 40 yards, Past28 and Past40 further; OutOfRange past the reach
	-- of your spells (FindRangeSpells' farSpells). True or false; nil when
	-- nothing can say (40: no 40-yard spell on your bars that can). In a
	-- fight, as InteractDistance has it.
	local Within = InteractDistance
	local FAR_KINDS = { "harmful", "helpful" }
	local ENEMY_KINDS = { "harmful" }
	local FRIEND_KINDS = { "helpful" }
	local function Within40(unit)
		if Within(unit, 4) then
			return true
		end
		LookForRangeSpells()
		local answer = SpellReaches(rangeSpells.harmful, unit)
		if answer == nil then
			answer = SpellReaches(rangeSpells.helpful, unit)
		end
		return answer
	end
	function ns.UnitInBand(unit, band)
		if band == "NearAggro" then
			return ns.UnitNearAggro(unit)
		end
		-- (Any yards: "In20y", "Past20y". The fixed bands below as they were.)
		if band:sub(-1) == "y" then
			local side, yards = ns.MarkDistanceYards(band)
			if yards then return ns.UnitWithinYards(unit, yards, side == "Past") end
			return nil
		end
		if band == "OutOfRange" then
			-- (Out of reach of every attack on your bars, or every helpful
			-- spell for a friend: the longest that can say answers. A friend
			-- asks helpful ones only and an enemy attacks only: an attack can
			-- answer "not in range" on your own pet stood beside you.)
			LookForRangeSpells()
			local enemy = ns.IsEnemyUnit(unit)
			local kinds = enemy == true and ENEMY_KINDS or enemy == false and FRIEND_KINDS or FAR_KINDS
			for _, key in ipairs(kinds) do
				for _, id in ipairs(farSpells[key]) do
					local reaches = SpellReaches(id, unit)
					if reaches ~= nil then return not reaches end
				end
			end
			return nil
		end
		local within
		if band == "In11" then
			within = Within(unit, 2)
		elseif band == "In28" or band == "Past28" then
			within = Within(unit, 4)
		else
			within = Within40(unit)
		end
		if within == nil then
			return nil
		end
		if band == "Past28" or band == "Past40" then
			return not within
		end
		return within
	end

	-- Within / past some yards (the Nameplate Style Smart rows' In<N>y and
	-- Past<N>y, ~30 since 2026-11-25; Enemies in). Nothing reads
	-- yards to a plate; only yes/no "rings" do, so X goes by your spell
	-- nearest it (a tie: the shorter, fitting fewer plates), the interact
	-- distances only with no spell that can say. Rings, as tested on plates
	-- (rule forever.range.plates-in-combat, 2026-11-25):
	--   * the interact distances, ~11 (2) and ~28 (4): out of fights only,
	--     every client (blocked in fights: rules retail.checkinteractdistance.
	--     blocked-in-combat, forever.range.plates-in-combat);
	--   * your spells' ranges, from the spellbook and the bars: attacks for
	--     enemies, helpful ones for friends; none with a least range (they
	--     say "not in range" up close too);
	--   * items you don't own, of just X yards, ahead of the rest: the same
	--     for every class (ITEM_RINGS; rule forever.range.items-on-plates,
	--     2026-12-25). Enemies in fights too; friends out of fights only.
	-- A ring that can't say for a unit (an attack on a friend) hands over to
	-- the next nearest. Each answer kept for the pass (RING_KEEP s): ten rows
	-- on 40 plates ask each plate once per ring.
	do
		-- (RING_LOOK_EVERY: the spellbook read again at least this often; at once
		-- after rings.dirty, set by the events below. Every 3 s, it was ~11 KB/s
		-- of the game's spell tables with Nearby Enemies on: /perf 2026-11-30.)
		local RING_KEEP, RING_LOOK_EVERY, SHORT_YARDS, LONG_YARDS = 0.2, 60, 11, 28
		local rings = { harmful = {}, helpful = {} } -- { yards, id } each, by yards
		local ringsAt, kept, keptAt = -math.huge, {}, -math.huge
		-- (Our own probes' finds: q05f4 and q84a9 for enemies, q38a9 for
		-- friends. A client can give an item another range (1399: 35 yards on
		-- Forever, 30 on retail): one is only asked once its use's range
		-- reads as its yards, ItemReady.)
		local ITEM_RINGS = {
			harmful = { [5] = { 8149, 15826 }, [10] = { 9606, 9618 }, [15] = { 4559, 30651 }, [20] = { 1191, 4388 },
				[25] = { 13289, 24268 }, [30] = { 835, 1434 }, [35] = { 18904, 1402 }, [40] = { 4945, 33581 } },
			helpful = { [5] = { 22259 }, [10] = { 21267, 23164 }, [15] = { 20065, 20066 }, [20] = { 21519 },
				[30] = { 20908, 21038 } },
		}
		local ITEM_IN_RANGE = C_Item and C_Item.IsItemInRange or IsItemInRange
		local ITEM_SPELL = C_Item and C_Item.GetItemSpell or GetItemSpell
		-- (Its data comes a moment after it's asked for: looked for every second, ten times, then every
		-- half minute; asked for again every fifth look, as a reply can be lost.)
		local ITEM_TRIES, ITEM_EVERY, ITEM_LATER = 10, 1, 30
		-- (The spell list, its seen set and the taken yards: kept and wiped each
		-- read, not made anew; the plates' rings orders (Ordered) kept while a
		-- read finds the same rings. Each bar or form event read it all again
		-- and dropped every order: Enemies in yd fade ~13 KB/s in a fight;
		-- /perf garbage 2026-12-03. ns.perfOld.rings: orders dropped each read
		-- and answers' tables made anew, as before.)
		local spellIds, spellSeen = {}, {}
		local taken = { harmful = {}, helpful = {} }
		local ringsVersion = 0
		-- (Reads and the ones that changed the rings, for the bench. Not on
		-- rings: /cine debug plates range walks its keys.)
		local ringCount = { reads = 0, changes = 0 }
		ns.ringCount = ringCount
		local function AddSpell(id)
			if type(id) == "number" and not (issecretvalue and issecretvalue(id)) and not spellSeen[id] then
				spellSeen[id] = true
				spellIds[#spellIds + 1] = id
			end
		end
		local function ReadSpellBook()
			if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
				local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
				for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
					local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
					if info then
						for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
							local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
							if item and not item.isPassive then AddSpell(item.spellID or item.actionID) end
						end
					end
				end
			end
		end
		-- (Each bar slot's spell at the last read, slot -> id or false: a slot's
		-- event then asks that slot alone, SlotChangesRings.)
		local slotIds = {}
		local function SlotSpell(slot)
			local ok, kind, id = pcall(GetActionInfo, slot)
			if ok and kind == "spell" and type(id) == "number" and not (issecretvalue and issecretvalue(id)) then
				return id
			end
			return false
		end
		local function Spells()
			wipe(spellIds)
			wipe(spellSeen)
			pcall(ReadSpellBook)
			for slot = 1, 180 do
				local id = SlotSpell(slot)
				slotIds[slot] = id
				if id then AddSpell(id) end
			end
			return spellIds
		end
		-- (A spell's most range when it can be a ring: plain, more than 0, and
		-- no least range (those say "not in range" up close too); else nil.)
		local function RingRange(id)
			local minRange, maxRange
			if C_Spell and C_Spell.GetSpellInfo then
				local ok, info = pcall(C_Spell.GetSpellInfo, id)
				if ok and type(info) == "table" then minRange, maxRange = info.minRange, info.maxRange end
			elseif GetSpellInfo then
				minRange, maxRange = select(5, GetSpellInfo(id))
			end
			local plain = type(maxRange) == "number" and not (issecretvalue and issecretvalue(maxRange))
				and not (type(minRange) == "number" and (issecretvalue and issecretvalue(minRange) or minRange > 0))
			if plain and maxRange > 0 then return maxRange end
		end
		local function ByYards(a, b) return a.yards < b.yards end
		-- Whether an item's ring can be asked: its data here and its range its yards. Never given up on
		-- (run qc10b, 2026-12-25: within 20 answered as a 30 yd spell all along, no other item behind it).
		local function ItemReady(ring)
			if ring.ready ~= nil then return ring.ready end
			local now = GetTime()
			if now < (ring.lookAt or 0) then return false end
			ring.tries = (ring.tries or 0) + 1
			ring.lookAt = now + (ring.tries < ITEM_TRIES and ITEM_EVERY or ITEM_LATER)
			if (ring.tries % 5 == 1 or ring.tries > ITEM_TRIES) and C_Item and C_Item.RequestLoadItemDataByID then
				pcall(C_Item.RequestLoadItemDataByID, ring.item)
			end
			local ok, name, spell = pcall(ITEM_SPELL, ring.item)
			local range = ok and (spell or name) and RingRange(spell or name)
			if range then
				ring.ready = math.floor(range + 0.5) == ring.yards
				ring.range = range
			end
			return ring.ready or false
		end
		-- (A read's rings, as yards and spell ids in read order, before they're
		-- made into rings: made only when they differ from the kept ones.)
		local freshYards = { harmful = {}, helpful = {} }
		local freshIds = { harmful = {}, helpful = {} }
		local function SameRings(key)
			local was, yards, ids = rings[key], freshYards[key], freshIds[key]
			if #was ~= #yards then return false end
			-- (Kept rings are by yards; the read's listed in read order: each
			-- yards is taken once a key, so the yards alone pair them up.)
			for i = 1, #was do
				local found = false
				for j = 1, #yards do
					if yards[j] == was[i].yards then
						if ids[j] ~= was[i].id then return false end
						found = true
						break
					end
				end
				if not found then return false end
			end
			return true
		end
		local function FindRings()
			ringCount.reads = ringCount.reads + 1
			for key in pairs(freshYards) do
				wipe(freshYards[key])
				wipe(freshIds[key])
				wipe(taken[key])
			end
			for _, id in ipairs(Spells()) do
				local maxRange = RingRange(id)
				if maxRange then
					for key, test in pairs(RANGE_TESTS) do
						local ok, is = pcall(test, id)
						if ok and is == true and not taken[key][maxRange] then
							taken[key][maxRange] = true
							local yards, ids = freshYards[key], freshIds[key]
							yards[#yards + 1], ids[#ids + 1] = maxRange, id
						end
					end
				end
			end
			-- (The same rings as kept: kept, and the plates' orders with them.)
			if not (ns.perfOld and ns.perfOld.rings) and SameRings("harmful") and SameRings("helpful") then
				return
			end
			ringCount.changes = ringCount.changes + 1
			ringsVersion = ringsVersion + 1
			for key, yards in pairs(freshYards) do
				local list, ids = rings[key], freshIds[key]
				wipe(list)
				for i = 1, #yards do list[i] = { yards = yards[i], id = ids[i] } end
				table.sort(list, ByYards)
			end
		end
		-- (Your spells, bars, form or talents changed: read again at the next ask.
		-- pcall: an event a client hasn't got is left out.)
		rings.watch = ns.TimedFrame("Frames.lua")
		for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "ACTIONBAR_SLOT_CHANGED",
			"ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TALENT_UPDATE",
			"ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_ENTERING_WORLD" }) do
			pcall(rings.watch.RegisterEvent, rings.watch, event)
		end
		-- (The bar spells' ranges too, LookForRangeSpells: read at the next ask.)
		-- (A bar slot changed: that slot alone looked at, at the next ask
		-- (SlotChangesRings); the whole read only if it can change a ring.
		-- Every slot event read the spellbook and all 180 slots again, 1.37 ms
		-- on the bench; the Enemies in yd fade's worst runs 0.8 to 2.4 ms in
		-- the recordings of 2026-12-04/05, user audit 2026-12-05.
		-- ns.perfOld.ringSlot: the whole read, as before.)
		local pendingSlots = {}
		rings.watch:SetScript("OnEvent", function(_, event, slot)
			rangeLookAt = -math.huge
			if event == "ACTIONBAR_SLOT_CHANGED" and type(slot) == "number" and slot >= 1 and slot <= 180
				and not (ns.perfOld and ns.perfOld.ringSlot) then
				pendingSlots[slot] = true
				rings.slots = true
			else
				rings.dirty = true
			end
		end)
		-- (Whether a slot's change can change the rings: the spell that left
		-- it was a ring's, or the one now in it is new and takes yards no
		-- spell took. Else the slot's spell noted, nothing read.)
		local function IsRingSpell(id)
			for _, ring in ipairs(rings.harmful) do
				if ring.id == id then return true end
			end
			for _, ring in ipairs(rings.helpful) do
				if ring.id == id then return true end
			end
			return false
		end
		local function SlotChangesRings(slot)
			local was, id = slotIds[slot], SlotSpell(slot)
			if was == id then return false end
			if was and IsRingSpell(was) then return true end
			slotIds[slot] = id
			if not id or spellSeen[id] then return false end
			spellSeen[id] = true
			local maxRange = RingRange(id)
			if not maxRange then return false end
			for key, test in pairs(RANGE_TESTS) do
				local ok, is = pcall(test, id)
				if ok and is == true and not taken[key][maxRange] then return true end
			end
			return false
		end
		local function LookForRings()
			local now = GetTime()
			if rings.slots then
				rings.slots = nil
				-- (Never read yet: the whole read below anyway.)
				if not rings.dirty and ringsAt > -math.huge then
					for slot in pairs(pendingSlots) do
						if not rings.dirty and SlotChangesRings(slot) then rings.dirty = true end
					end
				end
				wipe(pendingSlots)
			end
			if rings.dirty or now - ringsAt >= RING_LOOK_EVERY then
				rings.dirty = nil
				ringsAt = now
				FindRings()
			end
		end
		-- (One ring an item, whatever list it's in: ready once is ready.)
		local itemRings = {}
		-- (The rings for a kind of unit, in a fight or not, nearest X first:
		-- { yards, index (interact), id (spell) or item }. A fresh list each call:
		-- asked per X by the page, and by the plates only through Ordered's
		-- cache below.)
		local function Candidates(yards, key, fight)
			local list = {}
			-- (Never in a fight, either client: Forever blocks it on some plate
			-- tokens too, 36 ADDON_ACTION_BLOCKED in one fight with a pet's
			-- plate up, 2026-11-25; rule forever.range.plates-in-combat.)
			if not fight then
				list[#list + 1] = { yards = SHORT_YARDS, index = 2 }
				list[#list + 1] = { yards = LONG_YARDS, index = 4 }
			end
			-- (Your spells first, the one nearest X leading: the same spell in
			-- fights and out, on every client, so a row means the same all
			-- the time (the user, 2026-11-25: "we get the closest spell we
			-- can"). The interact distances only after them: a unit no spell
			-- can say for, or a character with none.)
			local function Nearest(a, b)
				local da, db = math.abs(a.yards - yards), math.abs(b.yards - yards)
				if da ~= db then return da < db end
				return a.yards < b.yards
			end
			local spells = {}
			for _, ring in ipairs(rings[key]) do spells[#spells + 1] = ring end
			table.sort(spells, Nearest)
			table.sort(list, Nearest)
			for i, ring in ipairs(list) do spells[#spells + 1] = ring list[i] = nil end
			-- (Items of just these yards lead. Not friends' in a fight: the
			-- game may block the question there.)
			if ITEM_IN_RANGE and ITEM_SPELL and not (fight and key == "helpful") then
				for i, id in ipairs(ITEM_RINGS[key][yards] or {}) do
					itemRings[id] = itemRings[id] or { yards = yards, item = id, friend = key == "helpful" }
					table.insert(spells, i, itemRings[id])
				end
			end
			return spells
		end
		-- ([key][fight][yards] = Candidates: no strings made per plate.)
		local ordered, orderedAt = {}, -math.huge
		local function Ordered(yards, key, fight)
			if ringsVersion ~= orderedAt then wipe(ordered) orderedAt = ringsVersion end
			local byKey = ordered[key] or {}
			ordered[key] = byKey
			local byFight = byKey[fight] or {}
			byKey[fight] = byFight
			local list = byFight[yards]
			if not list then
				list = Candidates(yards, key, fight)
				byFight[yards] = list
			end
			return list
		end
		-- (Each unit's answers kept in its own table, wiped when stale rather
		-- than dropped: a new one per plate per pass before. keptFor[unit]: the
		-- keptAt its answers are from.)
		local keptFor = {}
		local function Ask(unit, ring)
			local now = GetTime()
			if now - keptAt > RING_KEEP then
				if ns.perfOld and ns.perfOld.rings then wipe(kept) end
				keptAt = now
			end
			local forUnit = kept[unit]
			if not forUnit then
				forUnit = {}
				kept[unit] = forUnit
			elseif keptFor[unit] ~= keptAt then
				wipe(forUnit)
			end
			keptFor[unit] = keptAt
			local answer = forUnit[ring]
			if answer == nil then
				if (ring.index or ring.friend) and InCombatLockdown() then
					answer = nil -- (a list made just before a fight began: never asked in one)
				elseif ring.item then
					if ItemReady(ring) then
						local ok, near = pcall(ITEM_IN_RANGE, ring.item, unit)
						if ok and not (issecretvalue and issecretvalue(near)) and near ~= nil then
							answer = near == true or near == 1
						end
					end
				elseif ring.index then
					local ok, near = pcall(CheckInteractDistance, unit, ring.index)
					if ok and type(near) == "boolean" and not (issecretvalue and issecretvalue(near)) then
						answer = near
					end
				else
					answer = SpellReaches(ring.id, unit)
				end
				if answer == nil then answer = "?" end
				forUnit[ring] = answer
			end
			if answer == "?" then return nil end
			return answer
		end
		-- True, false, or nil when no ring can say. past: past the yards.
		function ns.UnitWithinYards(unit, yards, past)
			if not unit then return nil end
			LookForRings()
			local fight = InCombatLockdown()
			local key = ns.IsEnemyUnit(unit) == false and "helpful" or "harmful"
			for _, ring in ipairs(Ordered(yards, key, fight)) do
				local within = Ask(unit, ring)
				if within ~= nil then
					if past then return not within end
					return within
				end
			end
			return nil
		end
		-- (What X is measured with on this character, for the page: out of
		-- fights and in one, enemies' rings: yards and a name each; no name for
		-- an item's, which is just the yards asked for.)
		function ns.YardsRingInfo(yards)
			LookForRings()
			local function Name(ring)
				if not ring then return nil end
				if ring.item then return ring.yards end
				if ring.index then return ring.yards, L["interact distance"] end
				local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(ring.id)
					or GetSpellInfo and GetSpellInfo(ring.id)
				return ring.yards, name or tostring(ring.id)
			end
			local function First(fight)
				for _, ring in ipairs(Candidates(yards, "harmful", fight)) do
					if not ring.item or ItemReady(ring) then return ring end
				end
			end
			local calm, fight = First(false), First(true)
			local calmYards, calmName = Name(calm)
			local fightYards, fightName = Name(fight)
			return calmYards, calmName, fightYards, fightName
		end
		-- (For the tests: each step's items for a kind of unit, looked for now: { yards, item, ready, range, tries }.)
		function ns.YardsItems(key)
			local list = {}
			for _, yards in ipairs(ns.YARD_STEPS) do
				for _, ring in ipairs(Candidates(yards, key, false)) do
					if ring.item then
						ItemReady(ring)
						list[#list + 1] = ring
					end
				end
			end
			return list
		end
		-- /cine debug range's ring lines, and the offline test's way in.
		function ns.YardsRings()
			LookForRings()
			return rings, SHORT_YARDS, LONG_YARDS, Candidates
		end
	end

	-- A unit's rank, for the rules' elite words and the Nameplates page's
	-- Normal NPC and Elite NPC rows: "elite" (elite, rare elite or world
	-- boss) or "normal" (the rest: normal, rare, minor) for a living NPC; nil
	-- for anything else (players and their pets, totems and guardians, the
	-- dead) or when the game won't say. (Plain in retail fights, tested.)
	local ELITE_RANKS = { elite = true, rareelite = true, worldboss = true }
	local function Plain(fn, ...)
		local ok, value = pcall(fn, ...)
		if ok and not (issecretvalue and issecretvalue(value)) then return value end
	end
	function ns.NPCRank(unit)
		if not unit or Plain(UnitIsDeadOrGhost, unit) ~= false
			or Plain(UnitIsPlayer, unit) ~= false or Plain(UnitPlayerControlled, unit) ~= false then
			return nil
		end
		-- (Forever: UnitIsPlayer can say no for players; their GUID still says
		-- Player. A hunter's or warlock's pet: Pet.)
		local guid = Plain(UnitGUID, unit)
		if type(guid) == "string" and (guid:find("^Player%-") or guid:find("^Pet%-")) then
			return nil
		end
		local rank = Plain(UnitClassification, unit)
		if type(rank) ~= "string" then
			return nil
		end
		return ELITE_RANKS[rank] and "elite" or "normal"
	end
	-- (The same for an NPC you can attack; nil for the rest.)
	function ns.EnemyNPCRank(unit)
		if not unit or Plain(UnitCanAttack, "player", unit) ~= true then
			return nil
		end
		return ns.NPCRank(unit)
	end

	-- Near aggro range (the Nameplates rows' NearAggro Distance): a living
	-- hostile (red) NPC not after you yet, about near enough to attack you.
	-- No game call gives a mob's aggro radius (looked for 2026-11-16), so it's
	-- the known rule of thumb: about 20 yards at your level, a yard more for
	-- each level it's above you and a yard less for each below, 5 to 45 (a
	-- skull: 45); plus AGGRO_WARN yards so it shows before the pull. Neutral
	-- (yellow) NPCs never attack on sight. Measured with the nearest check
	-- that reaches that far (the interact distances, 11 and 28, out of a fight
	-- only; or a harmful spell on your bars); with none that far, the
	-- furthest there is. A start to tune: it'll be off for some mobs.
	local AGGRO_BASE, AGGRO_MIN, AGGRO_MAX, AGGRO_WARN = 20, 5, 45, 5
	-- (A unit's guessed aggro radius in yards; nil for one that won't attack
	-- on sight, or when the game won't say.)
	function ns.AggroRadius(unit)
		if not unit or ns.EnemyNPCRank(unit) == nil then return nil end
		local reaction = Plain(UnitReaction, unit, "player")
		if type(reaction) ~= "number" or reaction > 3 then return nil end
		-- (Not one already after you: the Aggro rows have it. "In combat" alone
		-- won't do: Forever said true for a Skeletal Fiend near you while you
		-- were out of combat, 2026-11-18.)
		-- (Either one the game won't say (secret in fights, or an error):
		-- nil too, so a mob fighting you never gets the near look.)
		local okThreat, threat = pcall(UnitThreatSituation, "player", unit)
		local okOn, onYou = pcall(UnitIsUnit, unit .. "target", "player")
		local secret = issecretvalue and (issecretvalue(threat) or issecretvalue(onYou))
		if not okThreat or not okOn or secret or threat ~= nil or onYou == true then
			return nil
		end
		local level = Plain(UnitLevel, unit)
		local mine = Plain(UnitEffectiveLevel or UnitLevel, "player")
		if type(level) ~= "number" or type(mine) ~= "number" then return nil end
		if level <= 0 then return AGGRO_MAX end
		return math.max(AGGRO_MIN, math.min(AGGRO_MAX, AGGRO_BASE + level - mine))
	end
	-- (True or false; how it measured and how far, for /cine debug aggro.)
	function ns.UnitNearAggro(unit)
		local radius = ns.AggroRadius(unit)
		if not radius then return false, "no aggro" end
		local want = radius + AGGRO_WARN
		LookForRangeSpells()
		-- (The shortest attack on your bars that reaches want: the list is
		-- longest first.)
		local spellId, spellYards
		for i = #farSpells.harmful, 1, -1 do
			local id = farSpells.harmful[i]
			if farYards[id] >= want then
				spellId, spellYards = id, farYards[id]
				break
			end
		end
		local index = want <= 11 and 2 or want <= 28 and 4 or nil
		local indexYards = index == 2 and 11 or 28
		if index and (not spellYards or indexYards <= spellYards) then
			local near = InteractDistance(unit, index)
			if near ~= nil then return near, "interact", indexYards end
		end
		if spellId then
			local reaches = SpellReaches(spellId, unit)
			if reaches ~= nil then return reaches, "spell " .. spellId, spellYards end
		end
		if index then
			local near = InteractDistance(unit, index)
			if near ~= nil then return near, "interact", indexYards end
		end
		-- (Nothing that far: the furthest there is, so a mob further than it
		-- can say shows late, not wrongly.)
		local longest = farSpells.harmful[1]
		if longest and farYards[longest] > 28 then
			local reaches = SpellReaches(longest, unit)
			if reaches ~= nil then return reaches, "spell " .. longest .. " (short)", farYards[longest] end
		end
		local near = InteractDistance(unit, 4)
		if near ~= nil then return near, "interact (short)", 28 end
		return false, "nothing can say"
	end
	-- /cine debug aggro watch: for tuning the guess. Four times a second, each
	-- red NPC plate's near aggro range turning on or off, and the moment it
	-- comes after you (threat on you, or you its target), each with about how
	-- far it was (between the longest attack on your bars that doesn't reach
	-- and the shortest that does), into /cine log. Again, or 5 minutes: stops.
	local aggroWatch, aggroWatchUntil, aggroSeen
	local function AboutYards(unit)
		local short = 0
		for i = #farSpells.harmful, 1, -1 do
			local id = farSpells.harmful[i]
			local yards = farYards[id] == 0 and 5 or farYards[id]
			local reaches = SpellReaches(id, unit)
			if reaches then return short .. "-" .. yards end
			if reaches == false then short = math.max(short, yards) end
		end
		return "past " .. short
	end
	local function WatchAggroStep()
		if GetTime() > aggroWatchUntil then
			ns.SetOnUpdate(aggroWatch, nil)
			ns.TestPrompt("Aggro watch stopped (5 minutes). Type /cine log to copy it.", 6)
			return
		end
		LookForRangeSpells()
		local mine = Plain(UnitEffectiveLevel or UnitLevel, "player")
		for i = 1, 40 do
			local unit = "nameplate" .. i
			local reaction = Plain(UnitExists, unit) and Plain(UnitReaction, unit, "player")
			if type(reaction) == "number" and reaction <= 3 and ns.EnemyNPCRank(unit) then
				local guid = Plain(UnitGUID, unit)
				local key = type(guid) == "string" and guid or unit
				local seen = aggroSeen[key] or {}
				aggroSeen[key] = seen
				local name = Plain(UnitName, unit)
				local label = ("%s (level %s, you %s)"):format(type(name) == "string" and name or "?",
					tostring(Plain(UnitLevel, unit)), tostring(mine))
				local after = Plain(UnitThreatSituation, "player", unit) ~= nil
					or Plain(UnitIsUnit, unit .. "target", "player") == true
				if after and not seen.after then
					ns.Log("aggro", ("%s came after you at about %s yd; near aggro was %s, guessed radius %s"):format(
						label, AboutYards(unit), tostring(seen.near), tostring(seen.radius)))
				elseif not after then
					local near, how, yards = ns.UnitNearAggro(unit)
					if near ~= seen.near and seen.near ~= nil or near and seen.near == nil then
						ns.Log("aggro", ("%s near aggro %s at about %s yd (radius %s, by %s%s)"):format(label,
							near and "on" or "off", AboutYards(unit), tostring(ns.AggroRadius(unit)), tostring(how),
							yards and ", " .. yards .. " yd" or ""))
					end
					seen.near, seen.radius = near, ns.AggroRadius(unit)
				end
				seen.after = after
			end
		end
	end
	function ns.WatchAggroRange()
		if not aggroWatch then
			aggroWatch = ns.TimedFrame("Frames.lua")
		end
		if aggroWatch:GetScript("OnUpdate") then
			ns.SetOnUpdate(aggroWatch, nil)
			ns.TestPrompt("Aggro watch stopped. Type /cine log to copy it.", 6)
			return
		end
		aggroSeen, aggroWatchUntil = {}, GetTime() + 300
		local wait = 0
		ns.SetOnUpdate(aggroWatch, function(_, elapsed)
			wait = wait - elapsed
			if wait > 0 then return end
			wait = 0.25
			WatchAggroStep()
		end)
		ns.Log("aggro", ("watch started: game %s, you level %s, in combat %s, %d attacks on your bars"):format(
			tostring((select(4, GetBuildInfo()))), tostring(Plain(UnitLevel, "player")), tostring(InCombatLockdown()),
			#farSpells.harmful))
		ns.TestPrompt("Aggro watch on: walk slowly up to red mobs until they attack. /cine debug aggro watch again stops.", 8)
	end
	-- (For Dev/AggroTest.lua: the attacks on your bars, longest first, and
	-- each one's yards; whether one reaches a unit; the guess's numbers.)
	function ns.AggroRangeChecks()
		LookForRangeSpells()
		return farSpells.harmful, farYards
	end
	ns.SpellReachesUnit = SpellReaches
	ns.InteractDistanceOf = InteractDistance
	ns.AGGRO_GUESS = { base = AGGRO_BASE, min = AGGRO_MIN, max = AGGRO_MAX, warn = AGGRO_WARN }
	-- /cine debug aggro: your target's guess, and every enemy plate's.
	function ns.ReportAggroRange()
		local function Line(unit)
			local name = Plain(UnitName, unit)
			local near, how, yards = ns.UnitNearAggro(unit)
			local itsTarget = Plain(UnitName, unit .. "target")
			return ("%s: level %s, reaction %s, in combat %s, its target %s, threat on you %s, radius %s, near %s (%s%s)"):format(
				type(name) == "string" and name or "?", tostring(Plain(UnitLevel, unit)),
				tostring(Plain(UnitReaction, unit, "player")), tostring(Plain(UnitAffectingCombat, unit)),
				type(itsTarget) == "string" and itsTarget or "none", tostring(Plain(UnitThreatSituation, "player", unit)),
				tostring(ns.AggroRadius(unit)), tostring(near), tostring(how), yards and ", " .. yards .. " yd" or "")
		end
		ns.Print(("aggro: game %s, you level %s (effective %s), in combat %s, harmful spells %d"):format(
			tostring((select(4, GetBuildInfo()))), tostring(Plain(UnitLevel, "player")),
			tostring(UnitEffectiveLevel and Plain(UnitEffectiveLevel, "player")), tostring(InCombatLockdown()),
			#farSpells.harmful))
		ns.Print("  target " .. (Plain(UnitExists, "target") and Line("target") or "none"))
		local shown = 0
		for i = 1, 40 do
			local unit = "nameplate" .. i
			if shown < 15 and Plain(UnitExists, unit) and Plain(UnitCanAttack, "player", unit) then
				shown = shown + 1
				ns.Print("  " .. unit .. " " .. Line(unit))
			end
		end
	end

	-- elite11, elite28, elite40: a living elite enemy within about 11, 28 or
	-- 40 yards of you, measured as near, near28 and the 40-yard bands measure your
	-- target. Only units with a plate count (the game makes them for units in
	-- view, up to its plate distance). Looked at four times a second.
	local ELITE_EVERY = 0.25
	-- In a fight, where 11 and 28 can't be measured: as they were as it
	-- began, while an elite enemy still has a plate (40 still measured, and
	-- true with 28).
	local eliteAt, elitesNear, elitesKept = -math.huge, {}, {}
	-- (The units with a plate up: the plate marks' kept set, PlateParts.lua's
	-- ns.plateMarkCheck.units, from the game's plate events.
	-- C_NamePlate.GetNamePlates() made a new table each look, four a second
	-- while a rule named an elite word, 2026-12-06 CQL audit.
	-- ns.perfOld.elitePlates: the game's list each look, as before.)
	local oldUnits = {}
	local function EliteUnits()
		local kept = ns.plateMarkCheck and ns.plateMarkCheck.units
		if kept and not (ns.perfOld and ns.perfOld.elitePlates) then return kept end
		wipe(oldUnits)
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if token then oldUnits[token] = true end
		end
		return oldUnits
	end
	local function ElitesNear()
		local now = GetTime()
		if now - eliteAt < ELITE_EVERY then
			return elitesNear
		end
		eliteAt = now
		elitesNear[11], elitesNear[28], elitesNear[40] = false, false, false
		local units = EliteUnits()
		if InCombatLockdown() then
			local anyElite = false
			for unit in pairs(units) do
				if ns.EnemyNPCRank(unit) == "elite" then
					anyElite = true
					if UnitWithin40(unit, true) then
						elitesNear[40] = true
						break
					end
				end
			end
			elitesNear[11] = anyElite and elitesKept[11] or false
			elitesNear[28] = anyElite and elitesKept[28] or false
			elitesNear[40] = elitesNear[40] or elitesNear[28]
			return elitesNear
		end
		for unit in pairs(units) do
			if ns.EnemyNPCRank(unit) == "elite" then
				-- (Each band takes in the ones inside it.)
				if not elitesNear[11] and UnitWithin(unit, 2) then
					elitesNear[11], elitesNear[28], elitesNear[40] = true, true, true
				elseif not elitesNear[28] and UnitWithin(unit, 4) then
					elitesNear[28], elitesNear[40] = true, true
				elseif not elitesNear[40] and UnitWithin40(unit, true) then
					elitesNear[40] = true
				end
				if elitesNear[11] then break end
			end
		end
		elitesKept[11], elitesKept[28] = elitesNear[11], elitesNear[28]
		return elitesNear
	end
	-- (Whether the last count found an elite enemy near: a plate going wakes
	-- the plates pass for the elite words only then, Effects.lua's WakeForNow.)
	function ns.ElitesNearAny()
		return elitesNear[40] == true or elitesNear[28] == true or elitesNear[11] == true
	end

	-- The facts for where you are now (inCombat: as the In combat column has
	-- it). Worked out once a frame (the nameplates ask for each kind); only
	-- combat and nocombat go by inCombat, set again on each call (callers
	-- asking both ways in one frame had it all worked out again each time).
	-- Held FACTS_HOLD seconds across frames (a profile had them asked ~6
	-- times a frame, worked out afresh each frame), and worked out afresh at
	-- once when a fight starts or ends or the events below change them
	-- (target, casts, mount, place, group); the camera words each frame.
	local facts = {}
	local factsBefore = {} -- (its values as last stamped: see the end of ns.RuleFacts)
	local factsAt, factsFight, factsCameraAt -- (not in facts: Frames.lua walks its fields for changes)
	local FACTS_HOLD = 0.1
	-- (Held longer while the "in case" checks may slow, Core.lua's
	-- ns.SlowChecks: the events below still work them out at once. What has
	-- none, a distance, the room indoors, waits this long.)
	local FACTS_SLOW_HOLD = 0.5
	do
		local factsWatch = ns.TimedFrame("Frames.lua")
		for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED", "ZONE_CHANGED",
			"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
			"PLAYER_FLAGS_CHANGED", "UNIT_FACTION", "ENCOUNTER_START", "ENCOUNTER_END",
			"INSTANCE_ENCOUNTER_ENGAGE_UNIT", "PLAYER_ROLES_ASSIGNED", "PLAYER_SPECIALIZATION_CHANGED",
			"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "WEATHER_CHANGED", "PLAYER_FOCUS_CHANGED" }) do
			pcall(factsWatch.RegisterEvent, factsWatch, event)
		end
		for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
			"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
			pcall(factsWatch.RegisterUnitEvent, factsWatch, event, "player")
		end
		factsWatch:SetScript("OnEvent", function(_, event)
			factsAt = nil
			tickTables.factsEvented = true -- (the watch looks at the words next: tickTables.FactsLookDue)
			-- (And the camera director, when a camera row's or trigger's rule names a word this event can
			-- change: Director.lua. true: one of these, not an event fact's.)
			if ns.DirectorFactsEvent then ns.DirectorFactsEvent(event, true) end
		end)
	end
	-- Facts the game announces (the 2026-11-25 audit, fix cards
	-- Tools/audits/2026-11-25-event-fact-*.md): asked when one of their
	-- events comes, not on every working out. Each (ns.AddEventFact): name,
	-- fields (its rule words), events and unitEvents (the player's), read(f,
	-- entry) setting its fields, and always (other code reads its fields from
	-- the facts: worked out whether a rule names them or not). Asked on the
	-- next working out after its event, and again on each one for
	-- ns.eventFacts.settle seconds after (an answer the game sets a moment
	-- after its event); also when never asked, or last left out while no rule
	-- named it. A field no rule names: false, not asked (ns.factsUsed).
	-- PLAYER_ENTERING_WORLD for each (the game's answers at login and after a
	-- loading screen). (All on ns: this main chunk is at its 200 locals.)
	ns.eventFacts = { list = {}, byEvent = {}, watch = ns.TimedFrame("Frames.lua"), settle = 0.5 }
	function ns.AddEventFact(entry)
		local ef = ns.eventFacts
		entry.fresh, entry.settleTill = false, -math.huge
		ef.list[#ef.list + 1] = entry
		local function Listen(event, unit)
			if not ef.byEvent[event] then
				ef.byEvent[event] = {}
				if unit then
					pcall(ef.watch.RegisterUnitEvent, ef.watch, event, unit)
				else
					pcall(ef.watch.RegisterEvent, ef.watch, event)
				end
			end
			table.insert(ef.byEvent[event], entry)
		end
		Listen("PLAYER_ENTERING_WORLD")
		for _, event in ipairs(entry.events or {}) do Listen(event) end
		for _, event in ipairs(entry.unitEvents or {}) do Listen(event, "player") end
	end
	-- An entry's answer may have changed (its event; a debug command such as
	-- /cine debug group): asked again on the next working out. nil: every entry.
	-- (An entry asked again till till: when a rule names one of its words, the facts watch looks
	-- while it settles too, tickTables.FactsLookDue. A few lookups, nothing made.)
	function tickTables.FactsSettle(entry, till)
		if till > tickTables.factsSettleTill then
			local used = ns.factsUsed
			for _, field in ipairs(entry.fields) do
				if used[field] then tickTables.factsSettleTill = till break end
			end
		end
	end
	function ns.EventFactChanged(name)
		local till = GetTime() + ns.eventFacts.settle
		for _, entry in ipairs(ns.eventFacts.list) do
			if name == nil or entry.name == name then
				entry.fresh, entry.settleTill = false, till
				tickTables.FactsSettle(entry, till)
			end
		end
		factsAt = nil
		-- (And the watch looks at the words next, as after a game event: it didn't, so a debug
		-- command's or the kit test's change went unseen by it till the word's next event.)
		tickTables.factsEvented = true
	end
	ns.eventFacts.watch:SetScript("OnEvent", function(_, event)
		local till = GetTime() + ns.eventFacts.settle
		local now = false
		for _, entry in ipairs(ns.eventFacts.byEvent[event] or {}) do
			entry.fresh, entry.settleTill = false, till
			now = now or not entry.polledBefore
			tickTables.FactsSettle(entry, till)
		end
		tickTables.factsEvented = true -- (the watch looks at the words next: tickTables.FactsLookDue)
		if ns.DirectorFactsEvent then ns.DirectorFactsEvent(event, false) end -- (as above: its entries' words)
		-- (The words polled before 2026-12-06 (polledBefore) wait for the
		-- facts' hold, as they did polled: some of their events come many
		-- times a second (UPDATE_SHAPESHIFT_FORM, GROUP_ROSTER_UPDATE in a
		-- raid), registered whether a rule names them or not.)
		if now then factsAt = nil end
	end)
	-- In each full working out of ns.RuleFacts (Want: a rule names the field).
	function ns.ReadEventFacts(f, Want, now)
		for _, entry in ipairs(ns.eventFacts.list) do
			local wanted = entry.always
			if not wanted then
				for _, field in ipairs(entry.fields) do
					if Want(field) then wanted = true break end
				end
			end
			-- (key: an addon value that changes the answer with no game event,
			-- /cine debug group's ns.fakeGroup: compared, no game call.)
			if entry.key then
				local key = entry.key()
				if key ~= entry.lastKey then entry.fresh, entry.lastKey = false, key end
			end
			if not wanted then
				for _, field in ipairs(entry.fields) do f[field] = false end
				entry.fresh = false
			-- (ns.perfOld.eventWords: the words moved onto events 2026-12-06,
			-- polled each working out as before: Dev/PerfTest.lua weighs them.)
			elseif not entry.fresh or now <= entry.settleTill or (entry.polledBefore and ns.perfOld and ns.perfOld.eventWords) then
				entry.read(f, entry)
				entry.fresh = true
			end
		end
	end
	-- Your class: true for its word, false for the others. It never changes
	-- in a session: asked once (and after a loading screen).
	ns.AddEventFact({ name = "class", fields = { "warrior", "paladin", "hunter", "rogue", "priest", "deathknight",
		"shaman", "mage", "warlock", "monk", "druid", "demonhunter", "evoker" }, read = function(f, entry)
		local _, class = UnitClass("player")
		for _, field in ipairs(entry.fields) do f[field] = false end
		if type(class) == "string" then f[class:lower()] = true end
	end })
	-- Your role (ns.PlayerRole: your spec's, else the group finder's): after
	-- a spec, talent or role change, or the group's.
	ns.AddEventFact({ name = "role", fields = { "tank", "healer", "damage" }, events = {
		"PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
		"PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE" }, read = function(f)
		local role = ns.PlayerRole()
		f.tank, f.healer, f.damage = role == "TANK", role == "HEALER", role == "DAMAGER"
	end })
	-- In a party or raid (ns.InGroup, /cine debug group too): after the
	-- roster changes. Always (a plate row's When ticks read it).
	ns.AddEventFact({ name = "group", fields = { "group" }, always = true,
		events = { "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "GROUP_LEFT" },
		key = function() return ns.fakeGroup end, read = function(f)
		f.group = ns.InGroup() and true or false
	end })
	-- Flagged for PvP (ns.IsPvPFlagged) and AFK: after your flags change.
	-- (AFK may read secret where chat is locked down, a boss fight, so false
	-- then: asked again as the fight ends.)
	ns.AddEventFact({ name = "flagged", fields = { "flagged" },
		unitEvents = { "UNIT_FLAGS", "PLAYER_FLAGS_CHANGED", "UNIT_FACTION" }, read = function(f)
		f.flagged = ns.IsPvPFlagged() and true or false
	end })
	ns.AddEventFact({ name = "afk", fields = { "afk" }, unitEvents = { "PLAYER_FLAGS_CHANGED" },
		events = { "PLAYER_REGEN_ENABLED" }, read = function(f)
		f.afk = ns.Flag(UnitIsAFK("player")) and true or false
	end })
	-- Resting (an inn or a capital): after PLAYER_UPDATE_RESTING.
	ns.AddEventFact({ name = "resting", fields = { "resting" }, events = { "PLAYER_UPDATE_RESTING" },
		read = function(f)
		f.resting = IsResting and ns.Flag(IsResting()) and true or false
	end })
	-- You dead or a ghost (a secret answer counts as alive): after dying,
	-- releasing, coming back to life.
	ns.AddEventFact({ name = "dead", fields = { "dead" }, events = { "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
		read = function(f)
		f.dead = ns.Flag(UnitIsDeadOrGhost("player")) and true or false
	end })
	-- Mounted: after PLAYER_MOUNT_DISPLAY_CHANGED. Always (Shoulder Cam reads
	-- it from the facts).
	ns.AddEventFact({ name = "mounted", fields = { "mounted" }, always = true,
		events = { "PLAYER_MOUNT_DISPLAY_CHANGED" }, read = function(f)
		f.mounted = ns.Flag(IsMounted()) and true or false
	end })
	-- Casting or channeling (secret in a fight on some clients, so false
	-- there): after each of your casts starts, stops or is cut short.
	ns.AddEventFact({ name = "casting", fields = { "casting" }, unitEvents = { "UNIT_SPELLCAST_START",
		"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_SUCCEEDED",
		"UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP" }, read = function(f)
		f.casting = (ns.Flag(UnitCastingInfo("player")) or ns.Flag(UnitChannelInfo("player"))) and true or false
	end })
	-- The state words the game announces (2026-12-06, the CQL audit: card
	-- Tools/audits/2026-12-06-cql-event-words.md). Polled each full working
	-- out before (up to 10 a second while a rule named one); now asked after
	-- their event, and for ns.eventFacts.settle after it. Each reads as
	-- ns.StateWords did. polledBefore: ns.perfOld.eventWords polls them again.
	-- (Still polled, no event for them: talking, movie, mapopen, menuopen,
	-- editmode, mouselook, falling, controlled, pvpfight, housing, indoors.)
	do
		local Ask = tickTables.AskFlag
		local function Add(entry)
			entry.polledBefore = true
			ns.AddEventFact(entry)
		end
		-- (A ghost after releasing: PLAYER_ALIVE as you release, PLAYER_UNGHOST back.)
		Add({ name = "ghost", fields = { "ghost" }, events = { "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" },
			read = function(f) f.ghost = Ask(UnitIsGhost, "player") end })
		-- (Busy: your flags. Secret where chat is locked down, as afk: asked again as the fight ends.)
		Add({ name = "dnd", fields = { "dnd" }, unitEvents = { "PLAYER_FLAGS_CHANGED" },
			events = { "PLAYER_REGEN_ENABLED" }, read = function(f)
			f.dnd = Ask(UnitIsDND, "player")
		end })
		Add({ name = "vehicle", fields = { "vehicle" }, unitEvents = { "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
			events = { "VEHICLE_UPDATE" }, read = function(f)
			f.vehicle = Ask(UnitInVehicle, "player") or Ask(UnitHasVehicleUI, "player")
		end })
		-- (UNIT_PET: its unit is the owner, you.)
		Add({ name = "pet", fields = { "pet" }, unitEvents = { "UNIT_PET" },
			read = function(f) f.pet = Ask(UnitExists, "pet") end })
		-- (In a group as ns.InGroup has it, /cine debug group too: its key.)
		Add({ name = "leader", fields = { "leader" },
			events = { "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "GROUP_LEFT" },
			key = function() return ns.fakeGroup end, read = function(f)
			f.leader = ns.InGroup() and Ask(UnitIsGroupLeader, "player") or false
		end })
		Add({ name = "raidgroup", fields = { "raidgroup" }, events = { "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "GROUP_LEFT" },
			read = function(f) f.raidgroup = Ask(IsInRaid) end })
		-- (PLAYER_LEVEL_UP may come before UnitLevel says the new level: the
		-- settle after it asks again; PLAYER_LEVEL_CHANGED and UNIT_LEVEL too.)
		Add({ name = "maxlevel", fields = { "maxlevel" }, events = { "PLAYER_LEVEL_UP", "PLAYER_LEVEL_CHANGED" },
			unitEvents = { "UNIT_LEVEL" }, read = function(f)
			local cap = (GetMaxLevelForPlayerExpansion or GetMaxPlayerLevel or function() end)()
			local level = UnitLevel("player")
			f.maxlevel = type(cap) == "number" and type(level) == "number" and ns.Flag(level >= cap) and true or false
		end })
		-- (UnitThreatSituation("player"): plain in fights on Forever, engine rule
		-- forever.unit.fight-reads; its event for you as it changes, and a fight's edges.)
		Add({ name = "aggro", fields = { "aggro" }, unitEvents = { "UNIT_THREAT_SITUATION_UPDATE" },
			events = { "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }, read = function(f)
			local ok, status = false, nil
			if UnitThreatSituation then ok, status = pcall(UnitThreatSituation, "player") end
			f.aggro = ok and type(status) == "number" and not (issecretvalue and issecretvalue(status)) and status >= 2
				or false
		end })
		Add({ name = "shapeshifted", fields = { "shapeshifted" },
			events = { "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS" }, read = function(f)
			local _, class = UnitClass("player")
			local form = GetShapeshiftForm and (class == "DRUID" or class == "SHAMAN" or class == "PRIEST"
				or class == "WARLOCK") and GetShapeshiftForm()
			f.shapeshifted = type(form) == "number" and not (issecretvalue and issecretvalue(form)) and form > 0 or false
		end })
		-- (Stealth: UPDATE_STEALTH as it starts and ends, a druid's prowl too.)
		Add({ name = "stealthed", fields = { "stealthed" }, events = { "UPDATE_STEALTH", "UPDATE_SHAPESHIFT_FORM" },
			read = function(f) f.stealthed = IsStealthed ~= nil and Ask(IsStealthed) or false end })
		Add({ name = "warmode", fields = { "warmode" }, unitEvents = { "PLAYER_FLAGS_CHANGED" },
			events = { "WAR_MODE_STATUS_UPDATE" }, read = function(f)
			f.warmode = C_PvP ~= nil and Ask(C_PvP.IsWarModeActive) or false
		end })
		-- (The zone's PvP: a subzone can be a sanctuary, so ZONE_CHANGED too.)
		Add({ name = "zonepvp", fields = { "sanctuary", "contested" },
			events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }, read = function(f)
			local get = C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo
			local kind
			if get then
				local ok, value = pcall(get)
				kind = ok and type(value) == "string" and not (issecretvalue and issecretvalue(value)) and value or nil
			end
			f.sanctuary, f.contested = kind == "sanctuary", kind == "contested"
		end })
		-- (The instance's kind: on entering one, its difficulty or a key started.)
		local INSTANCE_EVENTS = { "ZONE_CHANGED_NEW_AREA", "PLAYER_DIFFICULTY_CHANGED", "SCENARIO_UPDATE",
			"CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET" }
		Add({ name = "scenario", fields = { "scenario" }, events = INSTANCE_EVENTS,
			read = function(f) f.scenario = select(2, IsInInstance()) == "scenario" or false end })
		-- (A delve: by its difficulty, 208. C_PartyInfo.IsDelveInProgress said
		-- true out in Elwynn Forest on Forever, run q4a77.)
		Add({ name = "delve", fields = { "delve" }, events = INSTANCE_EVENTS, read = function(f)
			local difficulty = select(3, GetInstanceInfo())
			f.delve = type(difficulty) == "number" and not (issecretvalue and issecretvalue(difficulty))
				and difficulty == 208 or false
		end })
		Add({ name = "mythicplus", fields = { "mythicplus" }, events = INSTANCE_EVENTS, read = function(f)
			f.mythicplus = C_ChallengeMode ~= nil and Ask(C_ChallengeMode.IsChallengeModeActive) or false
		end })
	end
	-- (target, enemy and friendly as worked out, before SetTargetWords.)
	local anyTarget, enemyTarget = false, false -- (enemyTarget nil: the game won't say)
	-- target, enemy and friendly mean what the grids' Enemy targeted and
	-- Friend targeted ticks do: only out of a real fight (the Calm Timer
	-- after one counts as out), as the In combat tick takes over in one. So a
	-- row's ticks read the same once it's a rule (the Edit box, the old Roles
	-- column's rules). At a fight's edge (the Cards page's and the combat
	-- sounds' rows) they count either way. Your target in a fight: the kind
	-- words (hostilenpc, enemyplayer...).
	-- (fight: in a real fight now, as ns.RuleFacts read it a moment before:
	-- asked again here, ~190 times a second each walking a city street, replay
	-- bench 2026-12-06.)
	local function SetTargetWords(fight)
		if ns.perfOld and ns.perfOld.fightRead then
			fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		end
		local counts = ns.combatEdge ~= nil or not fight
		facts.target = counts and anyTarget
		facts.enemy = counts and enemyTarget == true
		facts.friendly = counts and anyTarget and enemyTarget == false
		-- The stamp of the facts as handed out now (ns.factsStamp: not in facts,
		-- whose fields are walked for changes): the last full working out, and
		-- the words each call sets. ns.RuleShows keeps each row's answer till
		-- it changes. (ns.sharedFacts: the one table it holds for.)
		local sig = (facts.combat and 1 or 0) + (facts.nocombat and 2 or 0)
			+ (facts.entering and 8 or 0) + (facts.leaving and 16 or 0) + (facts.tipenemy and 32 or 0)
			+ (facts.tipfriendly and 64 or 0) + (facts.tipgather and 128 or 0) + (facts.tipquest and 256 or 0)
			+ (facts.tipother and 512 or 0) + (facts.target and 1024 or 0) + (facts.enemy and 2048 or 0)
			+ (facts.friendly and 4096 or 0)
		ns.factsStamp = ns.factsGen * 8192 + sig
	end
	ns.factsGen, ns.sharedFacts = 0, facts
	-- (fightRead: the caller's read of InCombatLockdown() or UnitAffectingCombat
	-- this moment, when it has one; else read here. ns.perfOld.fightRead: read here always.)
	function ns.RuleFacts(inCombat, fightRead)
		local now = GetTime()
		inCombat = inCombat and true or false
		-- (A fight starting or ending: only while the Cards page reads a fight
		-- row then, ns.combatEdge "enter" or "leave".)
		local edge = ns.combatEdge
		facts.entering, facts.leaving = edge == "enter", edge == "leave"
		-- (The tooltip's kinds, while Effects asks about one: ns.tooltipKinds.)
		local tip = ns.tooltipKinds
		facts.tipenemy, facts.tipfriendly = tip and tip.tipenemy or false, tip and tip.tipfriendly or false
		facts.tipgather, facts.tipquest = tip and tip.tipgather or false, tip and tip.tipquest or false
		facts.tipother = tip and tip.tipother or false
		local fight
		if fightRead ~= nil and not (ns.perfOld and ns.perfOld.fightRead) then
			fight = fightRead and true or false
		else
			fight = (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) and true or false
		end
		if factsAt and now >= factsAt and now - factsAt < (ns.SlowChecks() and FACTS_SLOW_HOLD or FACTS_HOLD)
			and fight == factsFight and now < tickTables.heldDue then
			facts.combat = inCombat
			facts.nocombat = not inCombat and not facts.calm
			-- (The camera words: as they are this frame.)
			if factsAt ~= now and factsCameraAt ~= now then
				factsCameraAt = now
				local script = ns.PlayingCameraScript ~= nil and ns.PlayingCameraScript() ~= nil
				local camera = ns.activeCam ~= nil or script
				local look = ns.MouseLookOn ~= nil and ns.MouseLookOn() or false
				local changed = facts.camera ~= camera or facts.cam_script ~= script or facts.cam_mouselook ~= look
				facts.camera, facts.cam_script, facts.cam_mouselook = camera, script, look
				local scripted = ns.PlayingCameraKey and ns.PlayingCameraKey()
				for _, cam in ipairs(ns.RULE_CAMERAS) do
					if cam[2] then
						local on = ns.activeCam == cam[2] or scripted == cam[2]
						if facts[cam[1]] ~= on then facts[cam[1]], changed = on, true end
					end
				end
				if changed then ns.factsGen = ns.factsGen + 1 end -- (a camera word changed: the rows' answers too)
			end
			-- (The mouse words: the unit under the mouse, checked once a frame.)
			if ns.HoverWords(facts, now) then ns.factsGen = ns.factsGen + 1 end
			SetTargetWords(fight)
			return facts
		end
		factsAt, factsFight = now, fight
		ns.garbageCount.factsFull = ns.garbageCount.factsFull + 1
		local place = ns.GetPlaceType()
		-- (The fake self-target's stand-in target frame up, ShoulderCam.lua: as
		-- yourself targeted, so your target frame's rules fade it too.)
		local selfStandIn = ns.ShoulderSelfTargetUp and ns.ShoulderSelfTargetUp() or false
		local hasTarget = ns.HasTarget() or selfStandIn
		-- (Dead: as a friend, as the ticks have it. nil: the game won't say, so
		-- neither enemy nor friendly.)
		local dead = hasTarget and ns.Flag(UnitIsDeadOrGhost("target"))
		local enemy = hasTarget and not dead and ns.IsEnemyUnit("target")
		facts.always, facts.never = true, false
		facts.combat = inCombat and true or false
		-- (A camera mode running: flights, AFK, cozy and the rest; or a camera script.)
		local script = ns.PlayingCameraScript ~= nil and ns.PlayingCameraScript() ~= nil
		facts.camera = ns.activeCam ~= nil or script
		-- (Which one: cam_<its key>, by its own code or as its built-in
		-- script; cam_script, any script.)
		local scripted = ns.PlayingCameraKey and ns.PlayingCameraKey()
		for _, cam in ipairs(ns.RULE_CAMERAS) do
			if cam[2] then facts[cam[1]] = ns.activeCam == cam[2] or scripted == cam[2] end
		end
		facts.cam_script = script
		facts.cam_mouselook = ns.MouseLookOn ~= nil and ns.MouseLookOn() or false
		facts.calm = ns.InCalm and ns.InCalm() or false -- (just after a fight, till the Calm Timer runs out)
		-- (Out of combat: no fight, and the Calm Timer after one run out.)
		facts.nocombat = not facts.combat and not facts.calm
		anyTarget = hasTarget and true or false
		if not hasTarget or dead then enemyTarget = false else enemyTarget = enemy end
		SetTargetWords(fight)
		-- Your target by what it is: yourself, else as Effects' TargetRow has it (Effects.lua: players and NPCs, enemy, neutral or friendly; the dead friendly).
		local targetSelf = selfStandIn or hasTarget and ns.Flag(UnitIsUnit("target", "player")) and true or false
		local row = hasTarget and not targetSelf and ns.TargetNameRow and ns.TargetNameRow("target")
		facts.targetself = targetSelf
		facts.targetdead = dead and true or false
		facts.enemyplayer, facts.hostilenpc = row == "TargetEnemyPlayer", row == "TargetEnemyNPC"
		facts.neutralplayer, facts.neutralnpc = row == "TargetNeutralPlayer", row == "TargetNeutralNPC"
		facts.friendlyplayer, facts.friendlynpc = row == "TargetFriendlyPlayer", row == "TargetFriendlyNPC"
		-- (hostile, neutral, player and npc: the unit words, ns.SetKindAtoms. npc,
		-- any NPC targeted, 2026-11-24: before, npc meant interacting, and
		-- Migrations.lua moved saved rules over.)
		ns.SetKindAtoms(facts, "", row)
		ns.FocusWords(facts) -- (your focus: focus and the rest)
		-- (The words below the target's: only those a rule names, or all while
		-- the rule editor is up or ns.RuleFactsAll asks; false otherwise.
		-- ns.factsUsed. near and near28 always: the plate rows' When ticks.)
		local editor = _G.CinematicRuleEditor
		local all = ns.factsEvery or editor and editor:IsShown() or false
		local used = ns.factsUsed
		-- (Want: made once, tickTables.FactsWant, reading the two set here: a
		-- closure each working out was garbage, 2026-12-04. A nested working
		-- out can't change them midway: factsAt is set above, so it takes the
		-- held path, which asks no Want; one forced (RefreshRuleFacts,
		-- RuleFactsAll) puts the outer one's back as it ends: wasAll, wasUsed.)
		local wasAll, wasUsed = tickTables.factsAll, tickTables.factsUsed
		tickTables.factsAll, tickTables.factsUsed = all, used
		local Want = tickTables.FactsWant
		-- (targetelite and the rest: phase 3, 2026-11-25.)
		ns.SetUnitProps(facts, "target", hasTarget and not targetSelf and "target" or nil, Want)
		-- (Your target with no nameplate: behind the camera, off the side or too
		-- far. The game only makes plates for units in view; a plate CineMode
		-- fades is still there. Nameplates turned off for its kind count too.
		-- Plates can't be measured (restricted), so one pinned at the top counts as shown.
		-- Where CineMode holds offscreen plates on, Effects.lua's OffscreenWhy,
		-- a target behind you keeps its plate: then it means too far only.)
		facts.noplate = Want("noplate") and hasTarget and not targetSelf and C_NamePlate ~= nil
			and C_NamePlate.GetNamePlateForUnit("target") == nil or false
		-- (Your target up close, where its plate goes to the top: see TargetWithin.)
		facts.near = hasTarget and not targetSelf and TargetWithin(2) or false
		facts.near28 = hasTarget and not targetSelf and TargetWithin(4) or false
		ns.HoverWords(facts, now, true) -- (the unit under the mouse: hover and the rest)
		local bands = all
		for _, band in ipairs(RANGE_BANDS) do bands = bands or used[band.field] == true end
		if bands then LookForRangeSpells() end
		for i, band in ipairs(RANGE_BANDS) do
			facts[band.field] = bands and hasTarget and not targetSelf and TargetInBand(i) or false
		end
		if Want("elite11") or Want("elite28") or Want("elite40") then
			local elites = ElitesNear()
			facts.elite11, facts.elite28, facts.elite40 = elites[11], elites[28], elites[40]
		else
			facts.elite11, facts.elite28, facts.elite40 = false, false, false
		end
		facts.bg = place == "pvp"
		-- (Apart, for rules: battlegrounds, and arenas.)
		facts.arena = facts.bg and select(2, IsInInstance()) == "arena"
		facts.battleground = facts.bg and not facts.arena
		facts.dungeon, facts.raid = place == "dungeon", place == "raid"
		facts.instance = facts.dungeon or facts.raid
		facts.city, facts.inn = place == "city", place == "inn"
		-- (The open world: not capital cities, as the grids' Cities is apart.)
		facts.world = not facts.bg and not facts.instance and not facts.city
		-- (group: by event, ns.AddEventFact.)
		-- (flagged: by event, ns.AddEventFact.)
		-- (mounted: by event, ns.AddEventFact.)
		-- (On a flight path, whatever camera plays: cam_flight is only our Flight camera.)
		facts.taxi = ns.Flag(ns.OnTaxi()) and true or false
		-- (You dead, or a ghost after releasing. A secret answer counts as alive.)
		-- (dead: by event, ns.AddEventFact.)
		facts.indoors = Want("indoors") and IsIndoors and ns.Flag(IsIndoors()) and true or false
		-- (Moving, auto-run and RP walk: as Core.lua follows them, the game has no API for them.)
		-- (Only when a rule goes by it (moving, auto-run, RP walk; Inspect and the
		-- editor ask for all): read anyway, each step or stop moved the stamp, so
		-- the combat list was worked out again (~1 ms) and the names rows asked
		-- again with no rule naming it, /perf 2026-12-06. ns.perfOld.movingFact:
		-- always, as before.)
		local moving = (Want("moving") or Want("rpwalk") or Want("autorun") or (ns.perfOld and ns.perfOld.movingFact))
			and ns.playerMoving and not facts.taxi and true or false
		local rpWalk = moving and (Want("rpwalk") or Want("autorun")) and ns.IsRPWalking ~= nil and ns.IsRPWalking()
			and true or false
		facts.moving, facts.rpwalk = moving, rpWalk
		facts.autorun = rpWalk or (moving and Want("autorun") and ns.IsAutoRunning ~= nil and ns.IsAutoRunning())
			and true or false
		-- (afk: by event, ns.AddEventFact.)
		facts.swimming = Want("swimming") and IsSwimming and ns.Flag(IsSwimming()) and true or false
		facts.flying = Want("flying") and IsFlying and ns.Flag(IsFlying()) and true or false
		facts.stopwatch = Want("stopwatch") and ns.StopwatchRunning ~= nil and ns.StopwatchRunning() or false
		facts.outdoors = Want("outdoors") and IsOutdoors and ns.Flag(IsOutdoors()) and true or false
		-- (resting: by event, ns.AddEventFact.)
		-- (stealthed: by event, ns.AddEventFact.)
		facts.sitting = Want("sitting") and ns.IsSitting ~= nil and ns.IsSitting() and true or false
		facts.gliding = Want("gliding") and ns.isRetail and ns.GlidingSpeed() ~= nil or false
		-- (An NPC's or a service window open, the mailbox and a trade too, or
		-- the game's "npc" unit there: talking to one with its window hidden,
		-- as DialogueUI does.)
		facts.interacting = Want("interacting") and (ns.NPCWindowOpen() or ns.Flag(UnitExists("npc"))) and true
			or false
		ns.StateWords(facts, Want) -- (ghost, talking, mapopen and the rest: phase 2, 2026-11-25)
		if ns.AxisWords then ns.AxisWords(facts, Want) end -- (zone:, aura: and the rest: RuleAxes.lua, phase 4)
		-- (Under water, speed, weather and the time of day: RULE_WORDS above.)
		facts.underwater = Want("underwater") and IsSubmerged and ns.Flag(IsSubmerged()) and true or false
		facts.fast = Want("fast") and not facts.taxi and ns.PlayerSpeedNow() >= 12 or false
		local weather, intensity
		if Want("rain") or Want("snow") or Want("sandstorm") or Want("weather") or Want("storm") then
			weather, intensity = ns.WeatherNow()
		end
		facts.rain, facts.snow, facts.sandstorm = weather == "rain", weather == "snow", weather == "sandstorm"
		facts.weather = weather ~= nil
		-- (Heavy rain only: the game reports light-looking snow near 1, and
		-- snow brought the Lightning row's thunder, 2026-11-24.)
		facts.storm = weather == "rain" and intensity >= 0.6 or false
		local time = (Want("dawn") or Want("day") or Want("dusk") or Want("night")) and ns.TimeOfDayWord() or nil
		facts.dawn, facts.day, facts.dusk, facts.night = time == "dawn", time == "day", time == "dusk", time == "night"
		-- (casting: by event, ns.AddEventFact.)
		-- (A boss fight: an encounter on, the game's boss frames up, or a boss
		-- targeted: a world boss, or in a dungeon or raid an elite at ?? or 2+
		-- levels above you (retail's dungeon bosses are +2, trash +0: tested).
		-- Not ?? alone: out in the world that's any mob far above you.)
		if Want("boss") then
			local rank, level
			if hasTarget and enemy then
				rank, level = UnitClassification("target"), UnitLevel("target")
				if issecretvalue and (issecretvalue(rank) or issecretvalue(level)) then rank, level = nil, nil end
			end
			local mine = UnitLevel("player")
			local encounter = _G.IsEncounterInProgress
			facts.boss = (encounter and ns.Flag(encounter())) or ns.Flag(UnitExists("boss1"))
				or rank == "worldboss" or (facts.instance and ELITE_RANKS[rank] and type(level) == "number"
					and (level == -1 or (type(mine) == "number" and level >= mine + 2))) or false
		else
			facts.boss = false
		end
		-- (tank, healer, damage: by event, ns.AddEventFact.)
		-- (Class and the rest the game announces by event: ns.AddEventFact.)
		ns.ReadEventFacts(facts, Want, now)
		if ns.heldWords[1] then
			tickTables.heldFight = fight
			tickTables.UpdateHeld(facts, now)
		end
		-- (The stamp moves only when a fact did: standing still, the rows'
		-- answers stay kept across workings out.)
		local changed = false
		for word, value in pairs(facts) do
			if factsBefore[word] ~= value then
				factsBefore[word], changed = value, true
			end
		end
		if changed then
			ns.factsGen = ns.factsGen + 1
			SetTargetWords(fight)
		end
		tickTables.factsAll, tickTables.factsUsed = wasAll, wasUsed
		return facts
	end
	-- The same, in a fight only while really in one (the nameplates and unit frame parts).
	function ns.RuleFactsNow()
		local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		return ns.RuleFacts(fight, fight and true or false)
	end
	-- Worked out again at once, as handed out last (ns.CompileRule, a rule
	-- naming a word none did: see ns.factsUsed). Only once they've been worked
	-- out at all: not while the addon loads.
	function ns.RefreshRuleFacts()
		if facts.always then
			factsAt = nil
			ns.RuleFacts(facts.combat)
		end
	end
	-- (The facts watch's look while an event's answer settles, tickTables.FactsLookDue: worked out
	-- afresh, not the facts held from before it, so each answer the settle asks for is read.)
	function tickTables.FactsUnhold() factsAt = nil end
	-- Every word worked out, whether a rule names it or not (debug commands
	-- and tests that read the words themselves). The next full working out
	-- goes back to the words in use.
	function ns.RuleFactsAll(inCombat)
		if inCombat == nil then inCombat = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) end
		ns.factsEvery, factsAt = true, nil
		local ok, out = pcall(ns.RuleFacts, inCombat)
		ns.factsEvery = nil
		if not ok then error(out, 0) end
		return out
	end
end

-- Frame names to show right now: only while staying cinematic and fighting
-- (in combat, or with an enemy targeted). Also returns whether the player is
-- actually in combat, since the fast fade-in only applies then.
-- Anything targeted (friend or foe).
local function HasAnyTarget()
	return ns.HasTarget()
end

-- When the player was last in combat (for "only after combat").
local lastCombatAt = -math.huge
ns.OnCalmEnd(function(cut) lastCombatAt = math.min(lastCombatAt, cut) end)
-- Whether it's just after a fight, till the Calm Timer runs out (the rules' calm).
function ns.InCalm()
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	return not fighting and GetTime() - lastCombatAt < (ns.db.calmTime or 0)
end
-- The Calm Timer's seconds left and its whole length, while it runs (else nil).
function ns.CalmLeft()
	if not ns.InCalm() then return nil end
	local total = ns.db.calmTime or 0
	return math.max(0, total - (GetTime() - lastCombatAt)), total
end
-- The facts a row's rule is read with where it's used, for the rule
-- editor's "Right now" and dots: the nameplates', names', plate parts' (<kind>When)
-- and Heal Vision's in a fight only while really in one (ns.RuleFactsNow); the
-- rest (frames, ns.RowOnNow) with the Calm Timer as combat: the fight still.
function ns.RuleFactsFor(key)
	-- (A Mouseover group's row too: "combat" the fight alone, as its old "Only
	-- out of combat" was, ns.HoverGroupWorks.)
	if type(key) == "string" and (key:find("^plate:") or key:find("^name:") or key == "healVision"
		or key == ns.HEAL_VISION_PLATE_ROW or key:find("When$") or key:find("^hover:")) then
		return ns.RuleFactsNow()
	end
	local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	return ns.RuleFacts(fight or ns.InCalm(), fight and true or false)
end

-- Casting at an enemy out of combat (Standard Frames page, "Cast fade into
-- combat"): the cast counts as the fight
-- starting, so the In combat rows fade in over the cast and are up as it
-- lands. ns.HostileCastLeft(now): seconds left of such a cast; 0 just after one
-- (or an instant one, or a channel), while it flies to the enemy and the fight
-- takes over; nil: none. (On ns: Frames.lua is at its 200 locals.)
do
	local CAST_HOLD = 1.5 -- seconds the rows stay after the cast, for it to reach the enemy
	local CAST_UNITS = { "target", "focus", "mouseover" }
	local endsAt, holdUntil = 0, 0
	local castID, cancelled
	local sentName, sentID -- (UNIT_SPELLCAST_SENT's: who the cast is aimed at)

	local function Plain(value, kind)
		return type(value) == kind and not (issecretvalue and issecretvalue(value))
	end

	-- Whether the spell is harmful; nil when the client can't say.
	local function IsHarmful(spellID)
		if not Plain(spellID, "number") then return nil end
		if C_Spell and C_Spell.IsSpellHarmful then
			local ok, harmful = pcall(C_Spell.IsSpellHarmful, spellID)
			if ok and Plain(harmful, "boolean") then return harmful end
		end
		local IsHarmfulSpell = _G.IsHarmfulSpell
		if IsHarmfulSpell and GetSpellInfo then
			local name = GetSpellInfo(spellID)
			local ok, harmful = pcall(IsHarmfulSpell, name)
			if ok and not (issecretvalue and issecretvalue(harmful)) then return harmful and true or false end
		end
		return nil
	end

	-- Whether this cast is at a living enemy: the unit SENT named (target,
	-- focus or mouseover), or with no name (aimed at the ground) the target.
	local function AtEnemy(spellID, castGUID)
		local harmful = IsHarmful(spellID)
		if harmful == false then return false end
		local name = castGUID == sentID and sentName or nil
		for _, unit in ipairs(CAST_UNITS) do
			if (name or unit == "target") and ns.IsEnemyUnit(unit) and not ns.Flag(UnitIsDeadOrGhost(unit)) then
				if not name then return true end
				local short, full = UnitName(unit), _G.GetUnitName and _G.GetUnitName(unit, true)
				-- (Forever: SENT may name a player "First Last", or "First-Last";
				-- UnitName's first return is "First" alone. By the whole name.)
				if (Plain(short, "string") and short == name) or (Plain(full, "string") and full == name)
					or (ns.SURNAMES and ns.UnitNameKey(unit) == ns.NameKey(name)) then
					return true
				end
			end
		end
		return false
	end

	local function Report(text)
		if ns.castDebug then ns.Print("hostile cast: " .. text) end
	end

	local watcher = ns.TimedFrame("Frames.lua")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_DELAYED", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
	watcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
	watcher:SetScript("OnEvent", function(_, event, _, a, b)
		if not (ns.db and ns.db.fadeInOnHostileCast) then return end
		if event == "UNIT_SPELLCAST_SENT" then
			-- (unit, target name, castGUID, spellID)
			sentName = Plain(a, "string") and a ~= "" and a or nil
			sentID = b
			return
		end
		-- (unit, castGUID, spellID)
		local castGUID, spellID = a, b
		local now = GetTime()
		if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
			if event == "UNIT_SPELLCAST_START" then
				castID, cancelled, endsAt = nil, false, 0
				if not AtEnemy(spellID, castGUID) then return end
				castID = castGUID
			elseif castGUID ~= castID then
				return
			end
			local ok, _, _, _, startMS, endMS = pcall(UnitCastingInfo, "player")
			if ok and Plain(endMS, "number") and Plain(startMS, "number") then
				endsAt = endMS / 1000
				Report(("%s, %.1f sec, fading in over %.1f sec"):format(tostring(spellID),
					(endMS - startMS) / 1000, math.max(0, endsAt - now)))
			end
		elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
			if AtEnemy(spellID, castGUID) then
				castID, endsAt, holdUntil = nil, 0, now + CAST_HOLD
				Report(tostring(spellID) .. ", channelled")
			end
		elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
			if castGUID == castID then
				cancelled, endsAt, holdUntil = true, 0, 0
				Report("stopped short")
			end
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_STOP" then
			if castGUID == castID then
				if not cancelled then
					endsAt, holdUntil = 0, now + CAST_HOLD
				end
				if event == "UNIT_SPELLCAST_SUCCEEDED" then castID = nil end
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" and AtEnemy(spellID, castGUID) then
				holdUntil = now + CAST_HOLD
				Report(tostring(spellID) .. ", instant")
			end
		end
	end)

	function ns.HostileCastLeft(now)
		if not ns.db.fadeInOnHostileCast then return nil end
		-- (Its ends: the frames' pass again then, Core.lua's ns.WakeFramesAt.)
		if ns.WakeFramesAt then
			ns.WakeFramesAt(holdUntil, "end: hostile cast")
			if endsAt > 0 then ns.WakeFramesAt(endsAt + 0.5, "end: hostile cast") end
		end
		if endsAt > now then return endsAt - now end
		-- (A moment past its end before the events come in counts as just after.)
		if holdUntil > now or (endsAt > 0 and now < endsAt + 0.5) then return 0 end
		return nil
	end
end

-- Frame names to show right now, from the Standard Frames page's column that
-- applies: In combat (while staying cinematic, and until the Calm Timer has run
-- out after the fight: the fight still), Tar enemy (out of combat
-- with a living enemy targeted) or Tar friendly (anything else targeted:
-- friends, NPCs, dead enemies).
-- Rows with Always ticked are always in it: they don't fade in CineMode at all.
local GetCombatShownFrames
do
	-- Whether a row is ticked in one of the place columns that apply here.
	-- (Kept out of GetCombatShownFrames: a closure made each tick was garbage.)
	local function KeptHere(placeLists, key)
		for _, list in ipairs(placeLists) do
			if IsListOn(list, key, PlaceDefaults(list)) then
				return true
			end
		end
		return false
	end
	-- (Casting at an enemy: the In combat rows and the target's column's.
	-- Not a closure for the same reason.)
	local targetIsOn
	local function CastIsOn(key)
		return ns.IsCombatShowOn(key) or (targetIsOn and targetIsOn(key))
	end
	-- (A row's ticks for the list being worked out: kept for the fight when
	-- tickNow.ticks is, see GetCombatShownFrames. Not closures, as above.)
	local tickNow = {}
	local function Ticked(key)
		local ticks, placeLists, isOn = tickNow.ticks, tickNow.places, tickNow.isOn
		if not ticks then
			return ns.IsCineShowOn(key) or KeptHere(placeLists, key) or (isOn and isOn(key)) or false
		end
		if ticks.on[key] == nil then
			ticks.cine[key] = ns.IsCineShowOn(key) or false
			ticks.kept[key] = KeptHere(placeLists, key) or false
			ticks.on[key] = ticks.cine[key] or ticks.kept[key] or (isOn(key) and true) or false
		end
		return ticks.on[key]
	end
	local function AlwaysOrKept(key)
		local ticks = tickNow.ticks
		if ticks and ticks.on[key] ~= nil then return ticks.cine[key] or ticks.kept[key] end
		return ns.IsCineShowOn(key) or KeptHere(tickNow.places, key)
	end
	function GetCombatShownFrames()
		-- (Profiling: its parts to the profiler, ns.ProfileAdd, as "combat
		-- list: ..." under the tick. Its 4-10 ms calls in fights weren't its
		-- rows' ticks, 2026-11-22: these say what they are.)
		local prof = ns.profiling and debugprofilestop
		local p0 = prof and prof()
		local ruleMs, tickMs, holdMs = 0, 0, 0
		local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		-- (The Calm Timer after a fight is the fight still, for the ticks and the rules.)
		local fighting = fight or GetTime() - lastCombatAt < (ns.db.calmTime or 0)
		local inCombat = fighting
		local isOn
		if fighting then
			if ns.StaysInCombat() then
				isOn = ns.IsCombatShowOn
			end
		elseif HasAnyTarget() then
			-- (Dead: as a friend. nil, the game won't say: neither.)
			local isEnemy = not ns.Flag(UnitIsDeadOrGhost("target")) and ns.IsEnemyUnit("target")
			if isEnemy then
				isOn = ns.IsEnemyShowOn
			elseif isEnemy == false then
				isOn = ns.IsFriendlyShowOn
			end
		end
		-- (Casting at an enemy: the In combat rows as well, see ns.HostileCastLeft.)
		if not fighting and ns.StaysInCombat() and ns.HostileCastLeft(GetTime()) then
			targetIsOn = isOn
			isOn = CastIsOn
		end
		-- (And the rows ticked for where you are.)
		local p1 = prof and prof()
		local placeLists = PlaceListsHere()
		local p2 = prof and prof()
		local shown = wipe(tickTables.combatShown)
		-- In a fight, each row's ticks (Always, the place columns, In combat)
		-- are worked out once and kept till it ends, or you move to another
		-- kind of place or group: only your settings decide them, and one
		-- changed mid-fight counts from its end. Rules and the fight's hold
		-- are still asked every time. (Two thirds of this list's work, asked
		-- again and again through each fight, 2026-11-21.) Through the Calm
		-- Timer after it too: the same In combat rows, made afresh once as the
		-- fight ends (PLAYER_REGEN_ENABLED, below). It was only while locked
		-- down: each Calm Timer pass, 8 a second, worked every row out again,
		-- 4-6 ms each, 10 of 12 slow calls in a fight run, 2026-11-22.
		local ticks = nil
		if fighting and isOn == ns.IsCombatShowOn then
			local where = (placeLists[1] or "") .. (placeLists[2] or "")
			ticks = tickTables.fightTicks
			if not ticks or ticks.where ~= where then
				-- (One kept set of three tables, wiped: a fresh set was
				-- ~63 KB of garbage twice a fight, the fight's start and its
				-- end, 265 rows, 2026-12-04. ns.perfOld.fightTicks: fresh.)
				if ns.perfOld and ns.perfOld.fightTicks then
					ticks = { where = where, cine = {}, kept = {}, on = {} }
				else
					ticks = tickTables.fightTicksStore
					wipe(ticks.cine) wipe(ticks.kept) wipe(ticks.on)
					ticks.where = where
				end
				tickTables.fightTicks = ticks
			end
		else
			tickTables.fightTicks = nil
		end
		tickNow.ticks, tickNow.places, tickNow.isOn = ticks, placeLists, isOn
		-- Rows for gamepad mode only, and the ones they stand in for then.
		local gamepad = ns.IsGamePadOn()
		local facts = ns.RuleFacts(inCombat)
		local p3 = prof and prof()
		for _, item in ipairs(ns.COMBAT_SHOW) do
			local applies = not (gamepad and item.notGamepad) and not (item.gamepadOnly and not gamepad)
			-- (A row's rule, when it has one that reads, decides instead of its ticks.)
			local r0 = prof and prof()
			local ticked = ns.RuleShows(item.key, facts)
			local r1 = prof and prof()
			if ticked == nil then
				ticked = Ticked(item.key)
			end
			local r2 = prof and prof()
			-- (Your bars held back at a fight's start, Personal Resources page:
			-- up only where Always or a place keeps them. The fight itself, not the
			-- Calm Timer after it.)
			if ticked and (fight or isOn == CastIsOn) and ns.FightHold(item.key)
				and not AlwaysOrKept(item.key) then
				ticked = false
			end
			if prof then
				local r3 = prof()
				ruleMs, tickMs, holdMs = ruleMs + r1 - r0, tickMs + r2 - r1, holdMs + r3 - r2
			end
			if applies and ticked then
				for _, name in ipairs(item.frames or NO_DEFAULTS) do
					shown[name] = true
				end
				for _, group in ipairs(item.groups or NO_DEFAULTS) do
					shown[GROUP_KEY[group]] = true
				end
			end
		end
		local p4 = prof and prof()
		-- (The action bars while the spellbook or macros are open: Action bars
		-- tab's Show while the spellbook is open, barsWithSpellbook.)
		if ns.SpellbookOpen() then
			for _, item in ipairs(ns.COMBAT_SHOW) do
				if ns.SpellbookBarsUp(item.key) then
					for _, name in ipairs(item.frames or NO_DEFAULTS) do
						shown[name] = true
					end
				end
			end
		end
		-- (The XP or rep bar for a moment as it crosses a step: StatusBars.lua.)
		if ns.StatusBarPeekShown then ns.StatusBarPeekShown(shown, GetTime()) end
		local p5 = prof and prof()
		-- Added frames, by their rows on the Advanced Frames page.
		for name in pairs(ns.db.extraFrames) do
			local key = tickTables.extraKey[name]
			local ticked = ns.RuleShows(key, facts)
			if ticked == nil then
				ticked = KeptHere(placeLists, key) or (isOn and isOn(key))
			end
			if ticked then
				shown[GROUP_KEY[key]] = true
			end
		end
		if prof then
			-- (Time only: the list's garbage is its own row's.)
			local p6 = prof()
			ns.ProfileAdd("combat list: fight target and cast", p1 - p0, nil, p0)
			ns.ProfileAdd("combat list: place lists", p2 - p1, nil, p1)
			ns.ProfileAdd("combat list: fight ticks and rule facts", p3 - p2, nil, p2)
			ns.ProfileAdd("combat list: rows' rules", ruleMs)
			ns.ProfileAdd("combat list: rows' ticks", tickMs)
			ns.ProfileAdd("combat list: rows' fight hold", holdMs)
			ns.ProfileAdd("combat list: rows other", (p4 - p3) - ruleMs - tickMs - holdMs)
			ns.ProfileAdd("combat list: spellbook bars", p5 - p4, nil, p4)
			ns.ProfileAdd("combat list: added frames", p6 - p5, nil, p5)
		end
		return shown
	end
	-- (Every row's rule and ticks were worked out every frame. Now at most
	-- every SHOWN_HOLD seconds, and at once when the fight, the Calm Timer,
	-- the target, a cast at an enemy or one a rule names changes: the rest of a rule's facts
	-- (moving, mounted...) count a moment later, well inside a fade.)
	-- (The renewal every SHOWN_HOLD is done in the tick's second half,
	-- ns.WarmCombatShown from Core.lua's tickRest, so it doesn't stack with
	-- the frames' pass: that one takes the kept list up to SHOWN_GRACE more,
	-- working it out itself only on a change or if the warming didn't run.)
	-- (0.2: the pass itself runs only every quarter second in CineMode with
	-- nothing changing, Core.lua; renewing it every 0.1 was work no pass used.)
	local SHOWN_HOLD, SHOWN_GRACE = 0.2, 0.1
	local Compute = GetCombatShownFrames
	local keptAt, keptShown, askedAt = -1, nil, -math.huge
	-- (Past its hold it's still kept while nothing it goes by changed: the
	-- rules' facts (their stamp: where you are, a group, mounted...), gamepad
	-- mode, and with the settings closed (a tick changed there counts at
	-- once), for up to SHOWN_STEADY seconds. Worked out every 0.2 s anyway,
	-- it was a tenth of a ms every frame, standing still. 2026-11-11.)
	local SHOWN_STEADY = 2
	-- (With the "in case" checks slowed, ns.SlowChecks: out of fights, the
	-- Calm Timer over, settings closed, no preview. Every input above is still
	-- compared, so only a setting changed by a command waits that long. It
	-- ran out on every other frames pass, ~0.8 of its 3.3 ms, 2026-11-22.)
	local SHOWN_STEADY_SLOW = 10
	local wasFighting, wasCalm, wasTarget, wasEnemy, wasCast, wasRuleCast, wasBook, wasStamp, wasPad
	local function Kept(now, hold)
		local k0 = ns.profiling and debugprofilestop()
		local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		local calm = not fighting and now - lastCombatAt < (ns.db.calmTime or 0)
		local target = HasAnyTarget() and true or false
		local enemy = target and ns.IsEnemyUnit("target") and not ns.Flag(UnitIsDeadOrGhost("target")) or false
		-- (The cast only counts out of fights and the Calm Timer (Compute's
		-- `not fighting`): in one, a cast changed nothing and the list was
		-- worked out afresh on each, ~0.4 ms, ~0.8 a second, /perf
		-- 2026-12-04. ns.perfOld.castKept: compared always, as before.)
		local cast = (not (fighting or calm) or (ns.perfOld and ns.perfOld.castKept)) and ns.HostileCastLeft(now) ~= nil
			or false
		local ruleCast = ns.CastingRuleOn()
		local book = ns.SpellbookOpen()
		ns.RuleFacts(fighting or calm, fighting and true or false) -- (its stamp brought up to date)
		local stamp, pad = ns.factsStamp, ns.IsGamePadOn() and true or false
		-- (The XP or rep bar's N% reveal up or over: StatusBars.lua. Kept on
		-- tickTables: the file's main chunk is at Lua's 200 locals.)
		local statusPeek = ns.StatusBarPeekState and ns.StatusBarPeekState(now) or 0
		-- (A setting changed with the settings closed (a /run, a profile, a
		-- test's r:Set, a key binding): its rows and rules at once, not up to
		-- 10 s later. q27a6: a row's rule set by the test still showed the old
		-- answer 2.5 s on. ns.BumpSettings moves it: Core.lua.)
		local settings = ns.settingsStamp
		if k0 then ns.ProfileAdd("combat list: change check", debugprofilestop() - k0, nil, k0) end
		if keptShown and now >= keptAt and fighting == wasFighting and statusPeek == tickTables.wasStatusPeek
			and settings == tickTables.wasSettings
			and calm == wasCalm and target == wasTarget and enemy == wasEnemy and cast == wasCast
			and ruleCast == wasRuleCast and book == wasBook
			and (now - keptAt < hold or (now - keptAt < (ns.SlowChecks() and SHOWN_STEADY_SLOW or SHOWN_STEADY)
				and stamp == wasStamp and pad == wasPad and not ns.SettingsPanelShown())) then
			return keptShown
		end
		wasFighting, wasCalm, wasTarget, wasEnemy, wasCast, wasRuleCast, wasBook = fighting, calm, target, enemy, cast,
			ruleCast, book
		wasStamp, wasPad = stamp, pad
		tickTables.wasStatusPeek, tickTables.wasSettings = statusPeek, settings
		keptAt, keptShown = now, Compute()
		return keptShown
	end
	function GetCombatShownFrames()
		local now = GetTime()
		askedAt = now
		return Kept(now, SHOWN_HOLD + SHOWN_GRACE)
	end
	-- (A profile picked, Profiles.lua: worked out afresh next time.)
	function ns.ForgetCombatShown()
		keptShown = nil
		tickTables.fightTicks = nil
	end
	-- (Only while the frames' pass is asking: in CineMode.)
	-- (Not while the "in case" checks are slowed, ns.SlowChecks: the pass
	-- runs once a second then, and works the list out itself if it must. Nor
	-- in a fight once every frame's settled: the pass runs every half second
	-- then (Core.lua's framesPass.fightSettledWait), and the same.)
	function ns.WarmCombatShown()
		local now = GetTime()
		if now - askedAt < 0.5 and not ns.SlowChecks()
			and not (ns.framesSettled and (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")))) then
			Kept(now, SHOWN_HOLD)
		end
	end

	-- Whether a grid row that isn't a frame (the Chat page's: a message type,
	-- a channel; Chat bubbles', tooltips', Visual Effects', music's, Camera
	-- Modes') is on now, as a Standard Frames row would show: its rule if it
	-- has one, else Always (always: its own setting, when it has one), a place
	-- that applies here, In a camera mode, In combat / Out of combat, or Tar
	-- Enemy / Tar friendly. anyFight: In combat counts in any fight (else only while
	-- CineMode stays on in them).
	function ns.RowOnNow(key, always, anyFight)
		-- (The Calm Timer after a fight is the fight still.)
		local fight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		local fighting = fight or GetTime() - lastCombatAt < (ns.db.calmTime or 0)
		local facts = ns.RuleFacts(fighting, fight and true or false)
		local ticked = ns.RuleShows(key, facts)
		if ticked ~= nil then
			return ticked
		end
		if always == nil then
			always = ns.IsCineShowOn(key)
		end
		if always or KeptHere(PlaceListsHere(), key) then
			return true
		end
		if ns.IsCamShowOn(key) and facts.camera then
			return true
		end
		-- (In combat counts while CineMode stays on in fights, for the rows of
		-- the UI; anyFight: any fight, for the rest.)
		local stays = anyFight or ns.StaysInCombat()
		-- (Two times: the fight with the Calm Timer after it, In combat; and the
		-- rest, Out of combat.)
		if fighting then
			return stays and ns.IsCombatShowOn(key) and true or false
		end
		if ns.IsQuietShowOn(key) then
			return true
		end
		if HasAnyTarget() then
			-- (Dead: as a friend. nil, the game won't say: neither.)
			local isEnemy = not ns.Flag(UnitIsDeadOrGhost("target")) and ns.IsEnemyUnit("target")
			if isEnemy then
				return ns.IsEnemyShowOn(key) and true or false
			elseif isEnemy == false then
				return ns.IsFriendlyShowOn(key) and true or false
			end
		end
		return false
	end
end
GetCombatShownFrames = ns.Profiled("GetCombatShownFrames", GetCombatShownFrames)
ns.CombatShownFrames = GetCombatShownFrames -- (tests: Tools/offline/combatshownhold.lua)

-- Power types that sit empty at rest (rage, runic power, Insanity, Maelstrom,
-- Astral Power, Fury, Pain) don't count: leftover rage draining after a fight
-- isn't recovering, so only health matters.
local EMPTY_AT_REST = { RAGE = true, RUNIC_POWER = true, INSANITY = true, MAELSTROM = true,
	LUNAR_POWER = true, FURY = true, PAIN = true }
ns.EMPTY_AT_REST = EMPTY_AT_REST -- (Personal Resources: drained after a fight)

local function IsSecretValue(value)
	return issecretvalue and issecretvalue(value) or false
end

-- Does the player's power count toward recovery? (Yes when unsure.)
-- eventKind: a UNIT_POWER_UPDATE's own power kind ("MANA", "ENERGY"): only
-- the power you're showing counts. A druid in Cat Form gets MANA events every
-- 2 s while its hidden mana comes back, long after its energy is full: they
-- held "recovering" 42 s after one shift where energy alone gave 15 (rule
-- forever.unitpower.update-kind-readable, run qfd23, support case 2026-12-07:
-- the UI up the whole Calm Timer after each fight). A secret kind counts, as before.
local function PowerCounts(eventKind)
	local _, powerToken = UnitPowerType("player")
	if IsSecretValue(powerToken) then return true end
	if EMPTY_AT_REST[powerToken] then return false end
	return eventKind == nil or IsSecretValue(eventKind) or eventKind == powerToken
end

-- Is the player's health or power not at its resting level? Where the values
-- can be read, compare them directly. This client hides current health and
-- power as secret values (even out of combat), so otherwise fall back on the
-- change events: they keep firing every couple of seconds while health or
-- power regenerates (or rage drains) and stop once it's back at rest. The
-- window covers mana's 5-second pause in regeneration after a cast; with no
-- cast that recent, ticks come every 2 seconds, so a shorter wait will do and
-- the portrait starts fading soon after you're full.
local RECOVERY_WINDOW = 6
local TICK_WINDOW = 3
local CAST_PAUSE = 5
local lastVitalsChange = 0
local lastCastAt = -math.huge

-- Fall damage brings the portrait up like a fight does. Health changing while
-- falling or just after landing (the damage arrives a moment later) counts.
-- So does any other health loss outside a fight: a spell that costs health
-- (Life Tap), and where health can be read, any drop. lastFallDamageAt holds
-- the last of all of these.
local FALL_LANDING_GRACE = 1
local lastFallingAt = -math.huge
local lastFallDamageAt = -math.huge
-- (Which of them it was, for the Why window: ns.lastFallDamageCause, "fall",
-- "lifetap" or "health". Not a local: the file is near Lua's local cap.)

-- Coming back to life does too, until health and power are full (however
-- long that takes). Only after a death seen: dead or a ghost at a login,
-- or PLAYER_DEAD since. (WoW Forever fires PLAYER_ALIVE at every fresh
-- login, alive, not at a /reload: the Calm Timer opened at each login and
-- kept the PRD up out of combat till your mana was full. Run q4a39,
-- 2026-12-11, rule forever.events.player-alive-at-login.)
local resurrectRecovering = false
do
	local died = false
	local resurrectWatcher = ns.TimedFrame("Frames.lua")
	resurrectWatcher:RegisterEvent("PLAYER_ALIVE") -- (also as you release to a ghost)
	resurrectWatcher:RegisterEvent("PLAYER_UNGHOST")
	resurrectWatcher:RegisterEvent("PLAYER_DEAD")
	resurrectWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	resurrectWatcher:SetScript("OnEvent", function(_, event)
		-- (PLAYER_DEAD is a death whatever the read says: a secret or lagging read
		-- left the Calm Timer shut after the resurrect. Checkup 2026-12-11, card
		-- Tools/audits/2026-12-11-resurrect-dead-event.md. One read fewer there.)
		if event == "PLAYER_DEAD" then
			died = true
			return
		end
		local dead = ns.Flag(UnitIsDeadOrGhost("player"))
		if event == "PLAYER_ENTERING_WORLD" then
			died = died or dead or false
		elseif not dead and died then
			died = false
			resurrectRecovering = true
		end
	end)
end

-- Buff peek: a new or refreshed buff/debuff briefly shows the buffs group.
-- UNIT_AURA says what changed (added, updated, removed) without needing the
-- aura details, which may be secret. Removals and the full refresh at login or
-- zoning don't count. Clients that don't say what changed count every change.
local buffPeekUntil = 0
-- A debuff peek: just the debuffs, and a fight starting doesn't clear it
-- (the hit that puts a debuff on you is often the one that starts the fight).
-- (In ns, not locals: Frames.lua is at the 200-local cap.)
ns.debuffPeekUntil = 0
-- How many debuffs you had at the last aura change (nil: unknown), to spot a
-- new one in a fight, when what changed is secret: ns.debuffCount.
-- A debuff brought them up with debuffPeekUntilGone: held until you have no
-- debuffs left (bar ignored ones).
local debuffHeld = false

local COMBAT_END_AURA_GRACE = 1 -- seconds after a fight its aura changes don't bring the buffs up

-- In combat the update details are secret: lists can't be looked into and the
-- flag can't be tested. A secret list is still present (so something was
-- added or refreshed); a secret flag counts as "not a full refresh".
local function HasEntries(list)
	if issecretvalue and issecretvalue(list) then
		return true
	end
	local ok, hasAny = pcall(function() return list ~= nil and next(list) ~= nil end)
	return ok and hasAny
end

local function IsFullUpdate(flag)
	if issecretvalue and issecretvalue(flag) then
		return false
	end
	return flag == true
end

-- Flights don't peek at buffs: nothing gained on the way matters, and landing
-- adds Honorless Target. So no peek on a flight or just after landing, and
-- Honorless Target never counts.
-- Buffs that never bring the buffs up: the player's list (buffPeekIgnore), spell
-- IDs or names (names match your game language), parsed when it changes.
local ignoredIDs, ignoredNames, ignoredFrom = {}, {}, nil
local function IgnoreLists()
	local text = ns.db.buffPeekIgnore or ""
	if text ~= ignoredFrom then
		ignoredIDs, ignoredNames, ignoredFrom = {}, {}, text
		for entry in text:gmatch("[^,]+") do
			entry = entry:match("^%s*(.-)%s*$")
			local id = tonumber(entry)
			if id then
				ignoredIDs[id] = true
			elseif entry ~= "" then
				ignoredNames[entry:lower()] = true
			end
		end
	end
	return ignoredIDs, ignoredNames
end
ns.BuffIgnoreLists = IgnoreLists
local LANDING_QUIET = 5 -- seconds after landing with no buff peek
local landedQuietUntil = 0

-- Called by the flight code on landing.
function ns.OnLandedForBuffs()
	landedQuietUntil = GetTime() + LANDING_QUIET
end

-- One aura's data: on the ignore list? (False when unsure, e.g. secret values.)
local function IsIgnoredAura(aura)
	if type(aura) ~= "table" then
		return false
	end
	local id, name = aura.spellId, aura.name
	if issecretvalue and (issecretvalue(id) or issecretvalue(name)) then
		return false
	end
	local ids, names = IgnoreLists()
	return ids[id] or (type(name) == "string" and names[name:lower()]) or false
end

-- One aura's data: lasting longer than buffPeekLongMinutes, with
-- buffPeekIgnoreLong? (Its full time, not what's left. False when unsure, or
-- for ones with no time at all. Only debuffs are passed over for it.)
function ns.IsLongAura(aura)
	if type(aura) ~= "table" or not ns.db.buffPeekIgnoreLong then
		return false
	end
	local duration = aura.duration
	if type(duration) ~= "number" or (issecretvalue and issecretvalue(duration)) then
		return false
	end
	return duration > (ns.db.buffPeekLongMinutes or 30) * 60
end

-- One buff's data: with buffPeekShortFull, its full time is under
-- buffPeekShortSeconds (a heal over time, say), so it stays up as long as it
-- lasts: the seconds it has left, or nil. (Nil when unsure: secret values, or
-- no time at all.)
function ns.ShortAuraLeft(aura)
	if type(aura) ~= "table" or not ns.db.buffPeekShortFull then
		return nil
	end
	local duration, ending = aura.duration, aura.expirationTime
	if type(duration) ~= "number" or type(ending) ~= "number"
		or (issecretvalue and (issecretvalue(duration) or issecretvalue(ending))) then
		return nil
	end
	if duration <= 0 or duration > (ns.db.buffPeekShortSeconds or 30) then
		return nil
	end
	local left = ending - GetTime()
	return left > 0 and left or nil
end

-- In a fight, where a buff's time is secret: your cast's buff (its spell's
-- picture) held for its full time as last read out of a fight
-- (ns.buffDurations), when that's under buffPeekShortSeconds and longer than
-- hold. Nil otherwise (not known yet, a long one, the setting off).
function ns.ShortCastHold(castIcon, hold)
	local lasts = castIcon and ns.db.buffPeekShortFull and ns.buffDurations[castIcon]
	if not lasts or lasts > (ns.db.buffPeekShortSeconds or 30) or lasts <= (hold or 0) then
		return nil
	end
	return lasts
end

-- One aura's data: no timer and no stacks, so an update to it refreshed
-- nothing. (Retail updates your mount's aura now and then as you ride: seen
-- going into Tranquil Repose, Eversong Woods. False when unsure: no data, or
-- secret values.)
function ns.IsBareAura(aura)
	if type(aura) ~= "table" then
		return false
	end
	local duration, ending, stacks = aura.duration, aura.expirationTime, aura.applications
	if issecretvalue and (issecretvalue(duration) or issecretvalue(ending) or issecretvalue(stacks)) then
		return false
	end
	return duration == 0 and ending == 0 and (stacks or 0) <= 1
end

-- Each aura's stacks when last seen, by instance ID (ns.IsUnrefreshedAura),
-- and how many are noted. (On ns: this file is at its cap of locals.)
ns.auraStacks, ns.auraStacksCount = {}, 0

-- Note an aura's stacks: a later update is told a stack change by them.
function ns.NoteAuraStacks(aura)
	if type(aura) ~= "table" then
		return
	end
	local id, stacks = aura.auraInstanceID, aura.applications
	if id == nil or (issecretvalue and (issecretvalue(id) or issecretvalue(stacks))) then
		return
	end
	if ns.auraStacks[id] == nil then
		ns.auraStacksCount = ns.auraStacksCount + 1
		if ns.auraStacksCount > 300 then -- (gone auras' IDs never come back)
			wipe(ns.auraStacks)
			ns.auraStacksCount = 1
		end
	end
	ns.auraStacks[id] = stacks or 0
end

-- An updated aura that wasn't refreshed: its time wasn't set back to full
-- (it has run a while: the game also sends updates when only a buff's numbers
-- change, as a shapeshift changing your attack power) and its stacks didn't
-- change. False when unsure (secret values, or stacks never seen and above 1).
function ns.IsUnrefreshedAura(aura)
	if type(aura) ~= "table" then
		return false
	end
	local duration, ending, stacks = aura.duration, aura.expirationTime, aura.applications
	if duration == nil or ending == nil
		or (issecretvalue and (issecretvalue(duration) or issecretvalue(ending) or issecretvalue(stacks))) then
		return false
	end
	local id = aura.auraInstanceID
	local before = id ~= nil and not (issecretvalue and issecretvalue(id)) and ns.auraStacks[id] or nil
	ns.NoteAuraStacks(aura)
	stacks = stacks or 0
	if (before and before ~= stacks) or (not before and stacks > 1) then
		return false
	end
	-- (Full time left, give or take a moment: a recast.)
	if duration > 0 and ending - GetTime() >= duration - 1.5 then
		return false
	end
	return true
end

-- A buff you cast on yourself (buffPeekIgnoreSelf passes these over): its
-- caster is you or your pet. (False when unsure: no data, or a secret caster.)
local function IsSelfCast(aura)
	if type(aura) ~= "table" then
		return false
	end
	local source = aura.sourceUnit
	if source == nil or (issecretvalue and issecretvalue(source)) then
		return false
	end
	for _, unit in ipairs({ "player", "pet" }) do
		local ok, mine = pcall(UnitIsUnit, source, unit)
		if ok and mine == true then
			return true
		end
	end
	return false
end

-- Buffs and debuffs each bring the buffs up on their own switch (buffPeek,
-- debuffPeek), each with its own "Only after combat" (within the Calm Timer).
local function PeekAllowed(harmful)
	local prefix = harmful and "debuffPeek" or "buffPeek"
	-- (The Buffs page off, or its Show section or the HUD: no peeks, and no
	-- work for them on each aura change. Audit 2026-11-25.)
	if not ns.db[prefix] or not ns.PageOn("handleBuffs") then
		return false
	end
	return not (ns.db[prefix .. "AfterCombat"] and GetTime() - lastCombatAt > ns.db.calmTime)
end

-- How long a peek of this kind holds the buffs up (buffPeekTime,
-- debuffPeekTime), or nil when its kind doesn't bring them up.
local function PeekHold(harmful)
	if PeekAllowed(harmful) then
		return ns.HoldTime(harmful and "debuffPeekTime" or "buffPeekTime")
	end
end

-- The longer of the two kinds' holds, for when it's unclear which kind it was.
local function EitherHold()
	local buff, debuff = PeekHold(false), PeekHold(true)
	if buff and debuff then
		return math.max(buff, debuff)
	end
	return buff or debuff
end

-- A debuff peek for this long (debuffPeekTime by default), and held until
-- your debuffs are gone with debuffPeekUntilGone.
function ns.StartDebuffPeek(hold)
	ns.debuffPeekUntil = math.max(ns.debuffPeekUntil, GetTime() + (hold or ns.HoldTime("debuffPeekTime")))
	ns.framesWake = "debuff peek" -- (the frames' pass at once: Core.lua)
	if ns.WakeTick then ns.WakeTick("debuff peek") end
	if ns.db.debuffPeekUntilGone then
		debuffHeld = true
	end
end

-- One aura gained or refreshed: how long it brings the buffs up, or nil. Not
-- at all if it's on the ignore list, or a buff you cast on yourself with
-- buffPeekIgnoreSelf; otherwise as its kind allows. When unsure (no data,
-- secret values), either kind will do.
local function AuraHold(aura)
	if IsIgnoredAura(aura) then
		return nil
	end
	local harmful = type(aura) == "table" and aura.isHarmful
	if harmful == nil or (issecretvalue and issecretvalue(harmful)) then
		return EitherHold()
	end
	-- (A long buff still does: the setting is the debuffs'.)
	if harmful and ns.IsLongAura(aura) then
		return nil
	end
	if not harmful and ns.db.buffPeekIgnoreSelf and IsSelfCast(aura) then
		return nil
	end
	if not harmful and ns.db.buffPeekNotSkyriding and ns.OnSkyridingMount() then
		return nil
	end
	local hold = PeekHold(harmful and true or false)
	-- (A debuff's is a peek of its own, at just the debuffs.)
	if hold and harmful then
		ns.StartDebuffPeek(hold)
		return nil
	end
	-- (A short buff: up for all it has left, if that's longer.)
	local left = hold and ns.ShortAuraLeft(aura)
	if left and left > hold then
		return left
	end
	return hold
end

-- Any debuff on you that isn't on the ignore list? (Yes when unsure: secret
-- values. The fight's end checks again: ns.RecheckDebuffHold.)
-- (ns.debuffHoldTestHas: the peekdebuffs test's stand-in answer, nil otherwise.)
local function HasDebuff()
	if ns.debuffHoldTestHas ~= nil then
		return ns.debuffHoldTestHas
	end
	for i = 1, 40 do
		local aura
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			-- (Errors rather than returning nil while auras are secret.)
			local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
			if not ok or (issecretvalue and issecretvalue(data)) then
				-- (Secret, as in a fight: whether the game's debuff frame shows any.)
				local icons = ns.DebuffIconCount()
				return icons == nil or icons > 0
			end
			aura = data
		elseif UnitDebuff then
			local values = { UnitDebuff("player", i) }
			aura = values[1] and { name = values[1], duration = values[5], spellId = values[10] }
		end
		if not aura then
			return false
		end
		if (issecretvalue and issecretvalue(aura.name)) or not (IsIgnoredAura(aura) or ns.IsLongAura(aura)) then
			return true
		end
	end
	return false
end

-- The hold lets go once no debuff that counts is left (or the setting is off).
-- On every aura change, and after a fight: in one, every debuff icon counts
-- (what they are is secret), so an ignored or long one left on you kept the
-- hold past the fight until some aura next changed.
function ns.RecheckDebuffHold()
	if debuffHeld and not (ns.db and ns.db.debuffPeekUntilGone and HasDebuff()) then
		debuffHeld = false
	end
end

-- Whether a debuff holds them up now (the peekdebuffs test reads it).
function ns.DebuffHeld()
	return debuffHeld
end

-- How many debuffs are on you, or nil when that can't be told. (The count
-- isn't secret in fights, even where the debuffs are.)
function ns.DebuffCount()
	if C_UnitAuras and C_UnitAuras.GetAuraSlots then
		local ok, count = pcall(function()
			-- (The first value is the continuation token, not a slot.)
			return select("#", C_UnitAuras.GetAuraSlots("player", "HARMFUL")) - 1
		end)
		return ok and count or nil
	elseif UnitDebuff then
		local count = 0
		while UnitDebuff("player", count + 1) do
			count = count + 1
		end
		return count
	end
end

-- Where that count can't be had (retail in a fight), the game's own debuff
-- frame is asked instead: the list of auras it draws (DebuffFrame.auraInfo),
-- else its shown icons that hold an aura (buttonInfo), or DebuffButton1... on
-- older clients. Nil when there's none of these.
function ns.DebuffIconCount()
	local count = 0
	local function Shown(frame)
		local ok, shown = pcall(function() return not IsForbidden(frame) and ns.Flag(frame:IsShown()) end)
		return ok and shown
	end
	local function Look(depth, ...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			if Shown(child) then
				if child.buttonInfo then
					count = count + 1
				elseif depth > 1 then
					Look(depth - 1, child:GetChildren())
				end
			end
		end
	end
	local frame = _G.DebuffFrame
	local ok, listed = pcall(function() return type(frame.auraInfo) == "table" and #frame.auraInfo end)
	if ok and type(listed) == "number" then
		return listed
	elseif frame and frame.GetChildren then
		Look(3, frame:GetChildren())
		return count
	elseif _G.DebuffButton1 then
		for i = 1, 40 do
			local button = _G["DebuffButton" .. i]
			if not button then break end
			if Shown(button) then count = count + 1 end
		end
		return count
	end
end

-- Counts the debuff icons a frame from now (once the game has drawn the
-- change), noting the count; with peek, one more than before starts a
-- fight's debuff peek.
function ns.CheckDebuffIcons(peek)
	ns.TimedAfter("Frames.lua", 0, function()
		local icons = ns.DebuffIconCount()
		if peek and icons and ns.debuffIcons and icons > ns.debuffIcons then
			ns.StartDebuffPeek()
		end
		-- (The last one gone: the hold lets go. The game's frame has caught up
		-- by now, which it may not have at the aura change itself.)
		if icons == 0 and ns.debuffHoldTestHas == nil then
			debuffHeld = false
		end
		if ns.auraDebug then
			ns.AuraSay(("debuff icons %s -> %s%s"):format(tostring(ns.debuffIcons), tostring(icons),
				peek and "" or " (not peeking)"))
		end
		ns.debuffIcons = icons
	end)
end

-- /cine debug peeks lines: to chat, or with /cine debug peeks log
-- (ns.auraDebug "log", kept over /reloads in peeksLog) only to the log, for
-- a miss that's hard to reproduce. That also logs your casts in fights, to
-- line a proc's buff up with the spell that gave it.
function ns.AuraSay(text)
	if ns.auraDebug == "log" then
		ns.Log("peeks", text)
	else
		ns.Print(text)
	end
end
do
	local castLogger = ns.TimedFrame("Frames.lua")
	castLogger:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	castLogger:RegisterEvent("PLAYER_ENTERING_WORLD")
	castLogger:SetScript("OnEvent", function(_, event, _, _, spellID)
		if event == "PLAYER_ENTERING_WORLD" then
			if ns.db and ns.db.peeksLog and not ns.auraDebug then
				ns.auraDebug = "log"
			end
			return
		end
		-- (Your latest cast's picture and when: a buff refreshed in a fight is
		-- told by it, ns.CheckNewBuffIcons.)
		ns.ownCastIcon, ns.ownCastAt, ns.ownCastSpell = nil, GetTime(), nil
		if spellID and not (issecretvalue and issecretvalue(spellID)) then
			ns.ownCastSpell = spellID
			local ok, texture = pcall(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, spellID)
			if ok and texture and not (issecretvalue and issecretvalue(texture)) then
				ns.ownCastIcon = texture
			end
		end
		if ns.auraDebug ~= "log" or not (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) then
			return
		end
		local secret = issecretvalue and issecretvalue(spellID)
		local name = not secret and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
		ns.Log("peeks", ("cast %s %s"):format(secret and "secret" or tostring(spellID), tostring(name or "")))
	end)
end

-- Just the new ones (buffPeekOnlyNew): the icons (texture file IDs) of the
-- buffs this peek is for, each with when its own time is up, and whether one of them couldn't be told (then
-- all show).
ns.newBuffIcons, ns.newBuffUnknown = {}, false
-- (Buff running out, UI/BuffEnding.lua: icons, picture -> when it's over; up:
-- one shows now; enchant: a weapon's among them.)
ns.buffEnding = { icons = {}, up = false, enchant = false }
ns.foundBuffIcons = {} -- (one aura change's, filled by AnyAuraHold)
ns.foundBuffHolds = {} -- (...and each icon's own hold: a short buff's is longer)

-- The longest hold of any aura gained or refreshed, or nil. Updates (a stack
-- ticking up, say) only give instance IDs, so each is looked up. Either kind
-- when unsure. Each one that holds them up has its icon noted in found.
local function AnyAuraHold(updateInfo, found)
	local ok, hold = pcall(function()
		local longest
		local function Consider(aura)
			local seconds = AuraHold(aura)
			if seconds and (not longest or seconds > longest) then
				longest = seconds
			end
			local icon = seconds and type(aura) == "table" and aura.icon
			if icon and not (issecretvalue and issecretvalue(icon)) then
				found[#found + 1] = icon
				ns.foundBuffHolds[icon] = math.max(ns.foundBuffHolds[icon] or 0, seconds)
			end
			-- (/cine debug peeks: each aura, and why it didn't count.)
			if ns.auraDebug and type(aura) == "table" then
				local okDebug, problem = pcall(function()
					local function Say(value)
						if issecretvalue and issecretvalue(value) then return "secret" end
						return tostring(value)
					end
					local harmful = aura.isHarmful
					harmful = not (issecretvalue and issecretvalue(harmful)) and harmful
					ns.AuraSay(("aura %s (icon %s, %s): %s"):format(Say(aura.name), Say(aura.icon),
						harmful and "debuff" or "buff?", seconds and ("peeks %.1fs"):format(seconds)
						or IsIgnoredAura(aura) and "on the ignore list" or harmful and ns.IsLongAura(aura) and "lasts too long"
						or aura.isHarmful and "debuff peek" or ns.db.buffPeekIgnoreSelf and IsSelfCast(aura)
						and "cast by you" or ns.db.buffPeekNotSkyriding and ns.OnSkyridingMount()
						and "skyriding" or "buff peeks off now"))
				end)
				if not okDebug then ns.AuraSay("aura (unreadable): " .. tostring(problem)) end
			end
		end
		local added, updated = updateInfo.addedAuras, updateInfo.updatedAuraInstanceIDs
		if HasEntries(added) then
			if issecretvalue and issecretvalue(added) then
				return AuraHold(nil)
			end
			for _, aura in pairs(added) do
				ns.NoteAuraStacks(aura)
				if ns.FightBuffLearn and type(aura) == "table" then ns.FightBuffLearn(aura) end
				Consider(aura)
			end
		end
		if HasEntries(updated) then
			if (issecretvalue and issecretvalue(updated))
				or not (C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID) then
				return AuraHold(nil)
			end
			for _, instanceID in pairs(updated) do
				local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", instanceID)
				if ns.IsBareAura(aura) or ns.IsUnrefreshedAura(aura) then
					if ns.auraDebug then
						ns.AuraSay(("aura %s: updated, but not refreshed (time not back to full, same stacks)"):format(
							issecretvalue and issecretvalue(aura.name) and "secret" or tostring(aura.name)))
					end
				else
					Consider(aura)
				end
			end
		end
		return longest
	end)
	if not ok then
		return EitherHold()
	end
	return hold
end

do
	local auraWatcher = ns.TimedFrame("Frames.lua")
	auraWatcher:RegisterUnitEvent("UNIT_AURA", "player")
	auraWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	auraWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	auraWatcher:SetScript("OnEvent", ns.Profiled("UNIT_AURA (peeks)", function(_, event, isLogin, updateInfo)
		-- A fight over: the debuffs readable again, the hold checked (twice:
		-- the auras may still be secret in the first moment after it).
		if event == "PLAYER_REGEN_ENABLED" then
			if debuffHeld then
				ns.TimedAfter("Frames.lua", 0.5, ns.RecheckDebuffHold)
				ns.TimedAfter("Frames.lua", 2, ns.RecheckDebuffHold)
			end
			return
		end
		-- Logging in or a /reload with a debuff already on you (a zone's, say):
		-- with debuffPeekUntilGone the hold picks up where it was, since nothing
		-- will be gained to start it. (updateInfo here: PLAYER_ENTERING_WORLD's
		-- isReloadingUi.)
		if event == "PLAYER_ENTERING_WORLD" then
			if isLogin or updateInfo then
				ns.TimedAfter("Frames.lua", 0, function()
					if ns.db and ns.db.debuffPeekUntilGone and PeekAllowed(true) and HasDebuff() then
						debuffHeld = true
					end
				end)
			end
			return
		end
		-- (Removals count here: the last debuff going lets them fade.)
		ns.RecheckDebuffHold()
		if not (ns.db and (PeekAllowed(false) or PeekAllowed(true))) then
			return
		end
		local count = PeekAllowed(true) and ns.DebuffCount() or nil
		local gainedDebuff = count and ns.debuffCount and count > ns.debuffCount
		if ns.auraDebug then
			-- (Each value on its own: one secret one makes the whole line secret.)
			local function Say(value)
				if issecretvalue and issecretvalue(value) then return "secret" end
				return tostring(value)
			end
			local function Size(list)
				if issecretvalue and issecretvalue(list) then return "secret" end
				local ok, n = pcall(function()
					local size = 0
					for _ in pairs(list or {}) do size = size + 1 end
					return size
				end)
				return ok and Say(n) or "?"
			end
			local info = type(updateInfo) == "table" and updateInfo or {}
			ns.AuraSay(("aura change: in combat %s/%s, debuffs %s -> %s, added %s updated %s removed %s, " ..
				"full %s, taxi %s/%s, landing quiet %s"):format(
				Say(InCombatLockdown()), Say(UnitAffectingCombat("player")), Say(ns.debuffCount), Say(count),
				Size(info.addedAuras), Size(info.updatedAuraInstanceIDs), Size(info.removedAuraInstanceIDs),
				Say(info.isFullUpdate), Say(ns.OnTaxi()), Say(ns.wasOnTaxi), Say(GetTime() < landedQuietUntil)))
		end
		ns.debuffCount = count
		-- In a fight buffs don't peek: they'd hold the buffs up past its end
		-- (leaving combat, they fade with the rest of the UI at the usual fade
		-- out time). Nor auras the fight's end itself changes, in the moment
		-- after it. A new debuff in a fight still does (the fight's own frames
		-- may not show the buffs, as in Pure Cinema): what it is is secret then,
		-- so one more debuff than before counts, ignore list and all (not with
		-- "Only after combat").
		local inFight = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
			or GetTime() - lastCombatAt < COMBAT_END_AURA_GRACE
		local fightPeeks = inFight and not ns.db.debuffPeekAfterCombat and not ns.OnTaxi()
		-- (No count, as on retail in a fight: the game's debuff icons, kept
		-- counted out of fights too, to compare with.)
		if PeekAllowed(true) then
			ns.CheckDebuffIcons(count == nil and fightPeeks)
		end
		-- (A new buff in a fight peeks too, but only as just the new one: the
		-- whole bar would cover the fight for every proc. Not with "Only after
		-- combat", nor in the moment after the fight.)
		local fightBuffPeeks = inFight and PeekAllowed(false) and ns.db.buffPeekOnlyNew
			and not ns.db.buffPeekAfterCombat and not ns.OnTaxi()
			and not (ns.db.buffPeekNotSkyriding and ns.OnSkyridingMount())
			and (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")))
		-- (A cast of yours in the same moment: its picture, and whether this
		-- change updated an aura, which is what a refresh does. In a fight the
		-- list of updated ones is secret: there at all is all that's asked.)
		local castIcon = ns.ownCastIcon and GetTime() - (ns.ownCastAt or 0) < 0.3 and ns.ownCastIcon or nil -- (seconds)
		local function Has(list)
			return (issecretvalue and issecretvalue(list)) or (type(list) == "table" and next(list) ~= nil) or false
		end
		local info = type(updateInfo) == "table" and updateInfo or nil
		local updated = info and Has(info.updatedAuraInstanceIDs) or false
		-- (Auras both added and removed in one change, as one form for another.)
		local swapped = info and Has(info.addedAuras) and Has(info.removedAuraInstanceIDs) or false
		ns.CheckNewBuffIcons(fightBuffPeeks, castIcon, updated, swapped, info and Has(info.addedAuras) or false)
		-- (/cine debug peeks: all that can be asked about this change, and
		-- half a second on what the copies drew: ns.BuffProbe.)
		if ns.auraDebug then
			local okProbe, problem = pcall(ns.BuffProbe, "aura change", updateInfo)
			if not okProbe then
				ns.AuraSay("probe stopped: " .. ((issecretvalue and issecretvalue(problem)) and "secret error" or tostring(problem)))
			end
			if InCombatLockdown() or ns.Flag(UnitAffectingCombat("player")) then
				ns.TimedAfter("Frames.lua", 0.5, ns.BuffProbeLater)
			end
		end
		if inFight then
			if gainedDebuff and fightPeeks then
				ns.StartDebuffPeek()
			end
			return
		end
		-- (wasOnTaxi: landed this instant, before the flight code has noticed.)
		if ns.OnTaxi() or ns.wasOnTaxi or GetTime() < landedQuietUntil then
			return
		end
		local hold
		local found = wipe(ns.foundBuffIcons)
		wipe(ns.foundBuffHolds)
		local unnamed = type(updateInfo) ~= "table" or IsFullUpdate(updateInfo.isFullUpdate)
		if not unnamed then
			hold = AnyAuraHold(updateInfo, found)
		else
			hold = type(updateInfo) ~= "table" and EitherHold()
		end
		-- A debuff this change didn't name (a full refresh, or no update info:
		-- a buff peek alone, the debuffs left faded): the count went up, so a
		-- debuff peek too, if one that counts is on you. Out of fights only the
		-- named ones peeked; Hunter's Mark on a druid never came up, 2026-12-03.
		-- (Only unnamed changes: a named one went through the ignore list and
		-- the long-debuff check already. Card 2026-12-04-debuff-peek-unnamed.md.)
		if unnamed and gainedDebuff and HasDebuff() then
			if ns.auraDebug then
				ns.AuraSay(("  debuffs up to %s with none named: debuff peek"):format(tostring(count)))
			end
			ns.StartDebuffPeek()
		end
		if ns.auraDebug then
			ns.AuraSay(("  peek for %s, icons noted %d"):format(tostring(hold), #found))
		end
		if hold then
			ns.StartBuffPeek(hold, found, nil, nil, ns.foundBuffHolds)
		end
	end))
end

-- A buff peek for hold seconds, for the buffs with these icons (none: can't
-- be told, all show), for a weapon enchant (enchant), or for a fight's new
-- ones told by their place (byPlace: ns.CheckNewBuffIcons notes them).
-- holds: icon -> its own seconds, where one differs (a short buff, up until
-- it runs out); the rest hold.
function ns.StartBuffPeek(hold, found, enchant, byPlace, holds)
	-- (A new peek starts its own list; one while it's up adds to it.)
	if buffPeekUntil <= GetTime() then
		wipe(ns.newBuffIcons)
		wipe(ns.fightNewBuffs)
		ns.newBuffUnknown, ns.newBuffEnchant = false, false
	end
	-- (Out of fights again: the fight's own, UI/FightBuffs.lua, by picture.)
	if not byPlace and ns.FightBuffsBack then ns.FightBuffsBack() end
	if #found == 0 and not enchant and not byPlace then
		ns.newBuffUnknown = true
	end
	-- (Each its own time: the first ones fade as later ones come up.)
	for _, icon in ipairs(found) do
		ns.newBuffIcons[icon] = math.max(ns.newBuffIcons[icon] or 0, GetTime() + (holds and holds[icon] or hold))
	end
	ns.newBuffEnchant = ns.newBuffEnchant or enchant or false
	-- (a short buff peek doesn't cut a longer debuff one short)
	buffPeekUntil = math.max(buffPeekUntil, GetTime() + hold)
	ns.framesWake = "buff peek" -- (the frames' pass at once: Core.lua)
	if ns.WakeTick then ns.WakeTick("buff peek") end
	ns.buffPeekStartedAt = GetTime()
end

-- Weapon enchants (Flametongue Weapon, a poison, an oil...) aren't auras: a
-- new or refreshed one is spotted by its time left going up, and peeks like a
-- buff you cast on yourself. Its icon is the weapon's (as the game's buff
-- frame draws it).
do
	local lastLeft = {} -- slot -> ms left at the last look (nil: none)
	local enchantWatcher = ns.TimedFrame("Frames.lua")
	enchantWatcher:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	pcall(enchantWatcher.RegisterEvent, enchantWatcher, "WEAPON_ENCHANT_CHANGED")
	enchantWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	enchantWatcher:SetScript("OnEvent", ns.Profiled("Weapon enchant peeks", function(_, event)
		if not GetWeaponEnchantInfo then return end
		local ok, hasMain, mainLeft, _, _, hasOff, offLeft = pcall(GetWeaponEnchantInfo)
		if not ok then return end
		local now = {}
		now[16] = ns.Flag(hasMain) and type(mainLeft) == "number" and not (issecretvalue and issecretvalue(mainLeft))
			and mainLeft or nil
		now[17] = ns.Flag(hasOff) and type(offLeft) == "number" and not (issecretvalue and issecretvalue(offLeft))
			and offLeft or nil
		local found, gained = wipe(ns.foundBuffIcons), false
		for slot = 16, 17 do
			-- (Gained, or its time gone up by more than a second: refreshed.)
			if event ~= "PLAYER_ENTERING_WORLD" and now[slot] and (not lastLeft[slot] or now[slot] > lastLeft[slot] + 1000) then
				gained = true
				local icon = GetInventoryItemTexture("player", slot)
				if icon then found[#found + 1] = icon end
			end
			lastLeft[slot] = now[slot]
		end
		if ns.auraDebug and gained then
			ns.AuraSay("weapon enchant gained or refreshed, icons: " .. table.concat(found, " "))
		end
		if not (gained and ns.db and PeekAllowed(false)) or ns.db.buffPeekIgnoreSelf
			or (ns.db.buffPeekNotSkyriding and ns.OnSkyridingMount()) or InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
			or ns.OnTaxi() or ns.wasOnTaxi or GetTime() < landedQuietUntil then
			return
		end
		ns.StartBuffPeek(ns.HoldTime("buffPeekTime"), found, true)
	end))
end

-- Just the new ones: with only, the game's buff icons other than the peek's
-- fade; without, the ones faded come back. Not the icon's own alpha: retail
-- sets that back to 1 every frame on timed buffs (as it counts them down), so
-- its parts fade instead (picture, timer, border...), each put back as it was.
-- Retail-style buttons (BuffFrame.auraFrames) say their icon in buttonInfo,
-- older clients' BuffButtonN in their Icon texture. A new one whose own time
-- is up fades out on its own (over the fade out time) while later ones stay.
ns.newBuffFaded = {} -- button -> { part -> its alpha before }

-- A buff icon's picture (texture file ID): retail-style buttons' buttonInfo,
-- else its Icon texture. (Can error or be secret: callers pcall and check.)
function ns.BuffIconOf(button)
	local info = button.buttonInfo
	if type(info) == "table" and info.texture then
		return info.texture
	end
	local name = button.GetName and button:GetName()
	local icon = button.Icon or (name and _G[name .. "Icon"])
	return icon and icon.GetTexture and icon:GetTexture()
end

-- fn(button) for each of the game's buff icons: retail's list of them
-- (auraFrames, plain Frames with an Icon, hidden spares too), else
-- BuffFrame's children with an icon a few levels down, as for hovering:
-- BuffButtonN on Classic. (arg goes to fn too. Called every frame of a buff
-- peek, so nothing here makes a table or function.)
do
	local function IsBuffButton(child)
		return child.buttonInfo ~= nil or ns.BuffIconOf(child) ~= nil
	end
	-- (extra, not "arg": a Lua 5.1 built with its old vararg compatibility, as
	-- the offline stand-in's, makes its own arg in a function with ... and
	-- hid this one: the replay bench's buff peeks errored. The game's Lua ran it.)
	local function Walk(fn, extra, depth, ...)
		for i = 1, select("#", ...) do
			local child = select(i, ...)
			local ok, isButton = pcall(IsBuffButton, child)
			if ok and isButton then
				fn(child, extra)
			elseif depth > 1 and child.GetChildren then
				Walk(fn, extra, depth - 1, child:GetChildren())
			end
		end
	end
	function ns.ForEachBuffIcon(fn, arg)
		local frame = _G.BuffFrame
		if frame and type(frame.auraFrames) == "table" then
			local list = frame.auraFrames
			for i = 1, #list do
				local child = list[i]
				local ok, isButton = pcall(IsBuffButton, child)
				if ok and isButton then
					fn(child, arg)
				end
			end
		elseif frame and frame.GetChildren then
			Walk(fn, arg, BUFF_HOVER_DEPTH, frame:GetChildren())
		end
	end
end

-- In a fight what an aura change added is secret, so a new buff is spotted
-- on the game's buff icons instead, a frame after each change (once the game
-- has drawn it). Pictures that can be read: any shown more times than at the
-- last look is new (bar the ignore list's, by its spells' pictures). Retail
-- keeps most pictures secret in a fight, even of buffs from before it, but
-- each icon's aura index is plain, and buffs are numbered in the order you
-- got them (tested: a new one is the highest, the rest move down as one
-- ends). So more buffs than at the last look: the top ones are new, each
-- noted by its place from the top (ns.fightNewBuffs). Buffs from before the
-- fight often stay readable, end time included (tested: Skyfury): one whose
-- end time moved on by more than a second was refreshed. Other refreshes and
-- stacks can't be told.
ns.shownBuffIcons = nil -- picture -> how many shown at the last look (nil: unknown)
ns.shownBuffEnds = {} -- readable picture -> its latest end time then
ns.shownBuffTotal = nil -- how many buffs then (the highest aura index)
ns.shownBuffPictures = nil -- aura index -> its picture then (nil: secret or none)
ns.fightNewBuffs = {} -- place from the top -> when its time is up (0: not one of these)
-- A refresh in a fight on WoW Forever, where every picture and end time is
-- secret then: the aura change says an aura was updated (updated) in the
-- moment of a cast of yours (castIcon, the spell's picture), and the buff
-- with that picture is found by its place, kept from the last look that could
-- read them (ns.buffPlaceIcons: places move up as a fight's new buffs come in
-- under other casters'). Every way of asking the game about your auras
-- errors in a fight (tested, 2026-11-11: by index, instance ID, spell, slot),
-- so a buff that ends in one is told apart by what stays readable: whether
-- each icon shows a timer (a form's doesn't), and when each was due to end
-- (ns.WhichBuffEnded). One that can't be told empties the places, and
-- refreshes go unseen until the buffs can be read again.
ns.buffPlaceIcons = {} -- aura index -> its picture, as last known
ns.buffPlaceEnds = {} -- aura index -> when it's due to end (0: no timer; nil: not known)
ns.buffTimerFlags = {} -- aura index -> its icon showed a timer at the last look
ns.buffDurations = {} -- picture -> how long that buff lasts, as last read
-- Which of count buffs ended, by the timers shown before and after: the one
-- place whose leaving gives the new row. More than one fits: the one due
-- to end now, else the only one whose end isn't known (gained in the fight).
function ns.WhichBuffEnded(before, after, count, ends)
	local now, fits, only, due, dueCount, unknown, unknownCount = GetTime(), 0, nil, nil, 0, nil, 0
	for place = 1, count do
		local fit = true
		for index = 1, count do
			if before[index] == nil then return nil end
			if index < place then
				fit = fit and before[index] == after[index]
			elseif index > place then
				fit = fit and before[index] == after[index - 1]
			end
		end
		if fit then
			fits, only = fits + 1, place
			local ending = ends[place]
			if ending == nil then
				unknown, unknownCount = place, unknownCount + 1
			elseif ending > 0 and math.abs(ending - now) < 2 then -- (seconds)
				due, dueCount = place, dueCount + 1
			end
		end
	end
	if fits == 1 then return only end
	if dueCount == 1 then return due end
	if dueCount == 0 and unknownCount == 1 then return unknown end
	return nil
end
-- Where one new buff could have come in among count buffs, by the timers
-- shown before and after: every place whose adding gives the new row (nil
-- when a timer isn't known). Tested 2026-11-12 (Forever, a fight): a new buff
-- taken as one of yours, under the 5 other casters' ones, didn't fit the
-- timers, and Blessing of Might (the first of theirs) showed instead.
function ns.WhichBuffAdded(before, after, count)
	local fits = {}
	for place = 1, count do
		local fit = true
		for index = 1, count do
			if after[index] == nil or (index < count and before[index] == nil) then return nil end
			if index < place then
				fit = fit and after[index] == before[index]
			elseif index > place then
				fit = fit and after[index] == before[index - 1]
			end
		end
		if fit then fits[#fits + 1] = place end
	end
	return fits
end
-- One new buff in a fight that the timers fit in more than one place (fits):
-- the game pulses each icon whose buff has under BUFF_WARNING_TIME left, and
-- its alpha stays readable. For a second each icon's lowest alpha is watched;
-- the place where the pulsing matches what's known of the old buffs' ends
-- (oldEnds, by their places before) is the new one's. Seen 2026-11-13
-- (Forever): Rejuvenation came in under a 65-minute buff, guessed on top,
-- and that buff showed instead. Not told apart: the guess (taken) after all.
-- Its mark (ns.fightNewBuffs) goes up, for its hold (holdLeft), once settled.
function ns.SettleAddedBuff(fits, oldEnds, total, taken, holdLeft, castIcon)
	local warn = tonumber(_G.BUFF_WARNING_TIME) or 31
	local settle = ns.buffSettle
	if not settle then
		settle = { frame = ns.TimedFrame("Frames.lua") }
		ns.buffSettle = settle
	end
	-- (One still being watched: dropped, its buff left unmarked. The new
	-- buff has shifted the places it was watching, so its guess may be on the
	-- wrong icon now: no mark beats a wrong one.)
	if settle.pending and ns.auraDebug then
		ns.AuraSay("fight buff settle: another buff came in while watching, the first left unshown")
	end
	settle.pending = true
	local started = GetTime()
	settle.lowest = {}
	local lowest = settle.lowest
	local function Watch(button)
		local info = button.buttonInfo
		local index = type(info) == "table" and info.auraType == "Buff" and info.index
		if type(index) ~= "number" or (issecretvalue and issecretvalue(index)) then return end
		local okShown, isShown = pcall(button.IsShown, button)
		if not (okShown and ns.Flag(isShown)) then return end
		local ok, alpha = pcall(button.GetAlpha, button)
		if ok and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
			lowest[index] = math.min(lowest[index] or 1, alpha)
		end
	end
	local function Finish()
		ns.SetOnUpdate(settle.frame, nil)
		settle.pending = nil
		if ns.shownBuffTotal ~= total then
			if ns.auraDebug then
				ns.AuraSay(("fight buff settle: buffs went %d -> %s while watching, left unshown"):format(
					total, tostring(ns.shownBuffTotal)))
			end
			return
		end
		local now = GetTime()
		local newPulses -- (nil: not known)
		local lasts = castIcon and ns.buffDurations[castIcon]
		if lasts then newPulses = lasts < warn end
		local pulsing = {}
		for index = 1, total do
			pulsing[index] = (lowest[index] or 1) < 0.97
		end
		local function Matches(newOne)
			local found = {}
			for _, place in ipairs(fits) do
				local fit = newOne == nil or pulsing[place] == newOne
				for index = 1, total do
					if index ~= place then
						local ending = oldEnds[index < place and index or index - 1]
						if ending ~= nil then
							local pulses = ending > 0 and ending - now < warn
							fit = fit and pulsing[index] == pulses
						end
					end
				end
				if fit then found[#found + 1] = place end
			end
			return found
		end
		local matches = Matches(newPulses)
		-- (How long it lasts not known, nor the old ones' ends (a /reload in
		-- the fight): one place of those that fit pulsing is taken as the new
		-- one, a short buff just cast. Seen 2026-11-13: Rejuvenation pulsing at
		-- 4 of 5, nothing else known, and the guess put it on top.)
		if #matches ~= 1 and newPulses == nil then
			local short = Matches(true)
			if #short == 1 then
				matches = short
				newPulses = "assumed"
			end
		end
		local chosen = #matches == 1 and matches[1] or taken
		if ns.auraDebug then
			local marks = {}
			for index = 1, total do marks[#marks + 1] = index .. (pulsing[index] and ":P" or ":-") end
			ns.AuraSay(("fight buff settle: pulsing %s, new one pulses %s, fits %s, match %s, taken %d -> %d"):format(
				table.concat(marks, " "), tostring(newPulses), table.concat(fits, " "),
				#matches > 0 and table.concat(matches, " ") or "none", taken, chosen))
		end
		if chosen ~= taken then
			-- (The new one's picture and end move to its place, the old ones
			-- between back by one.)
			local known, knownEnds = ns.buffPlaceIcons, ns.buffPlaceEnds
			local icon, ending = known[taken], knownEnds[taken]
			local step = chosen < taken and -1 or 1
			for index = taken, chosen - step, step do
				known[index], knownEnds[index] = known[index + step], knownEnds[index + step]
			end
			known[chosen], knownEnds[chosen] = icon, ending
			ns.buffOthersTail = total - chosen
		end
		local marks = ns.fightNewBuffs
		local wasPlace, place = total - taken + 1, total - chosen + 1
		if marks[wasPlace] == 0 then table.remove(marks, wasPlace) end
		for at = #marks + 1, place - 1 do marks[at] = 0 end
		table.insert(marks, place, now + math.max(holdLeft - (now - started), 1))
	end
	ns.ForEachBuffIcon(Watch)
	ns.SetOnUpdate(settle.frame, function()
		ns.ForEachBuffIcon(Watch)
		if GetTime() - started >= 1 then
			Finish()
		end
	end)
end
function ns.CheckNewBuffIcons(peek, castIcon, updated, swapped, gained)
	ns.TimedAfter("Frames.lua", 0, function()
		local addedTail -- (one new buff: how many sit above it, when the timers placed it)
		local castAdded = false -- (one new buff, taken as your cast's: castIcon)
		local addFits, addTaken, oldEnds -- (one new buff the timers fit in more than one place)
		local shown, total, secretAt, ends, pictureAt = {}, 0, {}, {}, {}
		local flagAt, endAt = {}, {}
		ns.ForEachBuffIcon(function(button)
			local okShown, isShown = pcall(button.IsShown, button)
			if okShown and ns.Flag(isShown) then
				local ok, icon = pcall(ns.BuffIconOf, button)
				local secret = not ok or (issecretvalue and issecretvalue(icon))
				local info = button.buttonInfo
				if not secret and icon then
					shown[icon] = (shown[icon] or 0) + 1
					local ending = type(info) == "table" and info.expirationTime
					if type(ending) == "number" and not (issecretvalue and issecretvalue(ending)) and ending > 0 then
						ends[icon] = math.max(ends[icon] or 0, ending)
					end
				end
				local index = type(info) == "table" and info.auraType == "Buff" and info.index
				if type(index) == "number" and not (issecretvalue and issecretvalue(index)) then
					total = math.max(total, index)
					secretAt[index] = secret
					pictureAt[index] = not secret and icon or nil
					local timer = button.Duration
					if timer then
						local okTimer, timerShown = pcall(timer.IsShown, timer)
						if okTimer and not (issecretvalue and issecretvalue(timerShown)) then
							flagAt[index] = timerShown and true or false
						end
					end
					if not secret and icon then
						local ending, lasts = info.expirationTime, info.duration
						if type(ending) == "number" and not (issecretvalue and issecretvalue(ending)) then
							endAt[index] = ending
						end
						if type(lasts) == "number" and not (issecretvalue and issecretvalue(lasts)) and lasts > 0 then
							ns.buffDurations[icon] = lasts
						end
					end
				end
			end
		end)
		local before, totalBefore, endsBefore = ns.shownBuffIcons, ns.shownBuffTotal, ns.shownBuffEnds
		local picturesBefore = ns.shownBuffPictures
		ns.shownBuffIcons, ns.shownBuffTotal, ns.shownBuffEnds = shown, total, ends
		ns.shownBuffPictures = pictureAt
		-- WoW Forever lists the buffs you cast yourself first, in the order you
		-- got them, and other casters' after (seen: Might of Stormwind staying
		-- the highest while Regrowth and Bear Form came in under it). So a
		-- fight's new buff, nearly always your own, lands under those: how many
		-- sit on top is counted whenever the buffs can be read, and kept for
		-- the fight. (Retail untested with another's buff on: left as it was.)
		if not ns.isRetail and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local okTail, tail = pcall(function()
				local count = 0
				for index = total, 1, -1 do
					local aura = C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
					if type(aura) ~= "table" or (issecretvalue and (issecretvalue(aura)
						or issecretvalue(aura.sourceUnit) or issecretvalue(aura.icon))) then
						return nil
					end
					-- (The game's icons and this list out of step: not counted.)
					if pictureAt[index] and aura.icon ~= pictureAt[index] then
						return nil
					end
					if IsSelfCast(aura) then break end
					count = count + 1
				end
				return count
			end)
			if okTail and tail then
				ns.buffOthersTail = tail
			end
		end
		-- Each place's picture, kept while they're secret.
		local known, knownEnds = ns.buffPlaceIcons, ns.buffPlaceEnds
		local flagsBefore = ns.buffTimerFlags
		ns.buffTimerFlags = flagAt
		local allPlain = true
		for index = 1, total do
			if secretAt[index] ~= false then allPlain = false end
		end
		local endedIndex
		if allPlain or not totalBefore then
			wipe(known)
			wipe(knownEnds)
		elseif total < totalBefore then
			endedIndex = totalBefore - total == 1 and ns.WhichBuffEnded(flagsBefore, flagAt, totalBefore, knownEnds) or nil
			if endedIndex then
				for index = endedIndex, totalBefore do
					known[index], knownEnds[index] = known[index + 1], knownEnds[index + 1]
				end
			else
				wipe(known)
				wipe(knownEnds)
			end
			if ns.auraDebug then
				ns.AuraSay(("fight buff ended: index %s"):format(tostring(endedIndex or "can't tell")))
			end
		elseif total > totalBefore then
			local grew = total - totalBefore
			local tail = math.min(ns.buffOthersTail or 0, totalBefore)
			-- (One new buff where the timers say it can't be: put at the highest
			-- place they allow. Above the guess, it's another caster's: one more
			-- of theirs on top for the rest of the fight.)
			if grew == 1 then
				local fits = ns.WhichBuffAdded(flagsBefore, flagAt, total)
				local guess, fitsGuess = total - tail, false
				for _, index in ipairs(fits or {}) do
					if index == guess then fitsGuess = true end
				end
				if fits and #fits > 0 and not fitsGuess then
					local addedAt = fits[#fits]
					if addedAt > total - tail then
						ns.buffOthersTail = (ns.buffOthersTail or 0) + 1
					end
					tail = total - addedAt
					addedTail = tail
				end
				if ns.auraDebug then
					ns.AuraSay(("fight buff added: timers fit %s, guess %d, taken %d"):format(
						fits and table.concat(fits, " ") or "unknown", guess, total - tail))
				end
				-- (Several places fit: settled by which icons pulse as they run
				-- out, ns.SettleAddedBuff. Each old buff's end as known before.)
				if fits and #fits > 1 then
					addFits, addTaken, oldEnds = fits, total - tail, {}
					for index = 1, totalBefore do
						oldEnds[index] = knownEnds[index]
					end
				end
			end
			for index = totalBefore, totalBefore - tail + 1, -1 do
				known[index + grew], knownEnds[index + grew] = known[index], knownEnds[index]
			end
			for index = totalBefore - tail + 1, total - tail do
				known[index], knownEnds[index] = nil, nil
			end
			-- (One new buff in the moment of a cast: taken as that spell's.)
			if grew == 1 and castIcon then
				local already = false
				for _, icon in pairs(known) do
					if icon == castIcon then already = true end
				end
				if not already then
					castAdded = true
					known[total - tail] = castIcon
					knownEnds[total - tail] = ns.buffDurations[castIcon] and GetTime() + ns.buffDurations[castIcon] or nil
				end
			end
		elseif swapped then
			-- (One gone and one come in the same change: which went can't be told.)
			wipe(known)
			wipe(knownEnds)
		end
		for index, icon in pairs(pictureAt) do
			known[index], knownEnds[index] = icon, endAt[index]
		end
		-- (Every fight change, the count the same too: one buff ending as
		-- another comes leaves it unchanged.)
		-- (/cine debug peeks: every look, out of fights too: what each icon's
		-- buttonInfo says and which of it is secret, to learn how a client
		-- numbers its buffs.)
		if ns.auraDebug then
			ns.ForEachBuffIcon(function(button)
				local info = button.buttonInfo
				local okShown, isShown = pcall(button.IsShown, button)
				if type(info) ~= "table" or not (okShown and ns.Flag(isShown)) then return end
				local parts = {}
				for key, value in pairs(info) do
					local kind = type(value)
					if issecretvalue and issecretvalue(value) then
						parts[#parts + 1] = tostring(key) .. "=secret"
					elseif kind == "number" or kind == "string" or kind == "boolean" then
						parts[#parts + 1] = tostring(key) .. "=" .. tostring(value)
					else
						parts[#parts + 1] = tostring(key) .. "=" .. kind
					end
				end
				table.sort(parts)
				ns.AuraSay(("  buff icon (now %.1f): %s"):format(GetTime(), table.concat(parts, " ")))
			end)
		end
		if ns.auraDebug and peek then
			local places = {}
			for index = total, 1, -1 do
				places[#places + 1] = index .. (secretAt[index] and ":S" or (":" .. tostring(pictureAt[index])))
			end
			ns.AuraSay(("buffs %s -> %d, highest first: %s"):format(tostring(totalBefore), total, table.concat(places, " ")))
		end
		-- Fewer buffs than before: the new ones' places from the top move with
		-- the ones that ended. Readable ones that went (their picture shown
		-- fewer times) are known by their old places, and their marks go with
		-- them. A secret one can't be told apart: the marks are dropped then
		-- (the new ones fade early), else one slides onto an older buff and
		-- that shows instead (seen: a proc ending, then Prayer of Fortitude
		-- shown for a Lightning Shield). (Only when the count drops: pictures
		-- turning secret as a fight starts look like ended ones too.)
		if totalBefore and total < totalBefore and #ns.fightNewBuffs > 0 then
			local gone = {}
			for icon, times in pairs(before or {}) do
				local left = times - (shown[icon] or 0)
				for index = totalBefore, 1, -1 do
					if left <= 0 then break end
					if picturesBefore and picturesBefore[index] == icon then
						gone[#gone + 1] = totalBefore - index + 1
						left = left - 1
					end
				end
			end
			if #gone == totalBefore - total then
				table.sort(gone, function(a, b) return a > b end)
				for _, place in ipairs(gone) do
					if place <= #ns.fightNewBuffs then
						table.remove(ns.fightNewBuffs, place)
					end
				end
			elseif endedIndex then
				-- (Told by the timers shown: ns.WhichBuffEnded.)
				local place = totalBefore - endedIndex + 1
				if place <= #ns.fightNewBuffs then
					table.remove(ns.fightNewBuffs, place)
				end
			else
				if ns.auraDebug then
					ns.AuraSay("fight buff ended, can't tell which: new ones' places dropped")
				end
				wipe(ns.fightNewBuffs)
			end
		end
		-- (WoW Forever: the game's own display shows them, UI/FightBuffs.lua. The
		-- rest of this is for a client without it, and for when it fails.)
		if peek and ns.FightBuffChange
			and ns.FightBuffChange(totalBefore and total - totalBefore, gained, updated) then
			return
		end
		if not (peek and before) then
			return
		end
		local ignored = {}
		local ids, names = IgnoreLists()
		local function IgnoreSpell(spell)
			local ok, texture = pcall(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, spell)
			if ok and texture then ignored[texture] = true end
		end
		for id in pairs(ids) do IgnoreSpell(id) end
		for name in pairs(names) do IgnoreSpell(name) end
		local found = wipe(ns.foundBuffIcons)
		for icon, times in pairs(shown) do
			local refreshed = ends[icon] and endsBefore[icon] and ends[icon] > endsBefore[icon] + 1
			if (times > (before[icon] or 0) or refreshed) and not ignored[icon] then
				found[#found + 1] = icon
			end
		end
		local added = totalBefore and math.max(0, total - totalBefore) or 0
		if ns.auraDebug and (#found > 0 or added > 0) then
			ns.AuraSay(("fight buff new: pictures %s, from the top %d"):format(
				#found > 0 and table.concat(found, " ") or "none", added))
		end
		-- (A refresh by a cast of yours: the place of the buff with its picture.
		-- Not with "Not ones you cast on yourself".)
		local refreshedPlace
		if updated and castIcon and added == 0 and not ignored[castIcon] and not ns.db.buffPeekIgnoreSelf then
			for index, icon in pairs(known) do
				if icon == castIcon then
					refreshedPlace = total - index + 1
					-- (Due to end its full time from now.)
					if ns.buffDurations[castIcon] then
						knownEnds[index] = GetTime() + ns.buffDurations[castIcon]
					end
				end
			end
			if ns.auraDebug then
				ns.AuraSay(("fight buff refreshed: cast picture %s, place from the top %s"):format(
					tostring(castIcon), tostring(refreshedPlace or "not known")))
			end
		end
		if #found > 0 or added > 0 or refreshedPlace then
			local hold = ns.HoldTime("buffPeekTime")
			-- (Your cast's buff, new or refreshed, when it's a short one: up for
			-- its full time, as last read out of a fight: buffPeekShortFull.)
			local castHold = (castAdded and added == 1 or refreshedPlace) and ns.ShortCastHold(castIcon, hold)
			if ns.auraDebug and castIcon and (castAdded or refreshedPlace) then
				ns.AuraSay(("fight short buff: cast picture %s, lasts %s, held %s"):format(tostring(castIcon),
					tostring(ns.buffDurations[castIcon] or "not known"), tostring(castHold or "no")))
			end
			local foundHolds
			if castHold then
				foundHolds = {}
				for _, icon in ipairs(found) do
					foundHolds[icon] = icon == castIcon and castHold or hold
				end
			end
			ns.StartBuffPeek(castHold or hold, found, nil, added > 0 or refreshedPlace ~= nil, foundHolds)
			-- (The new ones go on top, older ones' places moving down; on
			-- Forever under other casters' buffs, which stay on top. A
			-- readable one is by its picture already.)
			local tail = addedTail or math.min(ns.buffOthersTail or 0, totalBefore or 0)
			for place = #ns.fightNewBuffs + 1, tail do
				ns.fightNewBuffs[place] = 0
			end
			for place = added, 1, -1 do
				-- (The cast's own: one new buff, at tail + 1.)
				local placeHold = castAdded and castHold or hold
				table.insert(ns.fightNewBuffs, tail + 1, secretAt[total - tail - place + 1] and GetTime() + placeHold or 0)
			end
			-- (Its place only a guess among several: held back, not shown on
			-- whichever buff sits there, until the icons' pulsing tells.)
			if added == 1 and addFits and total - addTaken == tail then
				local untilAt = ns.fightNewBuffs[tail + 1]
				if untilAt and untilAt > 0 then
					ns.fightNewBuffs[tail + 1] = 0
					ns.SettleAddedBuff(addFits, oldEnds, total, addTaken, untilAt - GetTime(),
						castAdded and castIcon or nil)
				end
			end
			if refreshedPlace then
				for place = #ns.fightNewBuffs + 1, refreshedPlace - 1 do
					ns.fightNewBuffs[place] = 0
				end
				ns.fightNewBuffs[refreshedPlace] = GetTime() + (castHold or hold)
			end
		end
	end)
end
ns.newBuffFadeLevel = {} -- button -> how far up its parts were last set (0-1)

-- Close the gaps (buffPeekCollapse): copies of the new buffs' icons in the
-- first places of the row (slots: the shown icons in the game's order, the
-- row's start first), so they don't sit among empty spaces. Copies, not the
-- game's icons moved: those are laid out by the game (moving them could
-- taint it). Each copies its icon's picture, timer and stacks every frames
-- pass (secret ones too, which the game lets us show), their look and place on
-- the icon, at its own fade level, and the timer every frame between. Their holder follows the buff frame's
-- alpha and scale. With no slots, the copies go.
ns.buffMirrors = {}
ns.buffIconLayout = {} -- part -> where it sat on a buff icon when last measured
-- (Every frame of a peek, so no tables or functions made here: the pcalls
-- call these named ones.)
do
	local layout = ns.buffIconLayout
	local MIRROR_PARTS = { "Icon", "Duration", "Count" }
	local function FollowBuffFrame(holder)
		holder:SetAlpha(_G.BuffFrame:GetEffectiveAlpha() / UIParent:GetEffectiveAlpha())
	end
	local function FollowSourceAlpha(mirror)
		mirror.Inner:SetAlpha(mirror.source:GetAlpha())
	end
	local function PlaceHolder(holder, frame)
		holder:SetFrameStrata(frame:GetFrameStrata())
		holder:SetFrameLevel(frame:GetFrameLevel() + 20)
		holder:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
	end
	local function ScaleBetween(button, mirror)
		return button:GetEffectiveScale() / mirror:GetEffectiveScale()
	end
	-- (Into the layout's own table, kept: all worked out first, so a secret
	-- one errors before any of it changes.)
	local function MeasurePart(key, source, button)
		local left, bottom, width, height = source:GetRect()
		local bLeft, bBottom = button:GetRect()
		local x, y = left - bLeft, bottom - bBottom
		local spot = layout[key]
		if not spot then
			spot = {}
			layout[key] = spot
		end
		spot.x, spot.y, spot.width, spot.height = x, y, width, height
	end
	local function MeasureButton(button)
		local width, height = button:GetSize()
		width, height = width + 0, height + 0
		local size = layout.button
		if not size then
			size = {}
			layout.button = size
		end
		size.width, size.height = width, height
	end
	-- (Always a size: a copy with none draws nothing. The first peek after
	-- logging in or a /reload can be a fight's, with nothing measured yet and
	-- the icon's scale unreadable: the usual size then, at the buff frame's
	-- scale, which the holder has already. Its width is kept as a plain
	-- number: asked back, it can be secret, anchored to the game's icon.)
	local function SizeMirror(mirror, button)
		local okScale, scale = pcall(ScaleBetween, button, mirror)
		if not okScale or type(scale) ~= "number" or (issecretvalue and issecretvalue(scale)) then
			scale = 1
		end
		local size = layout.button
		mirror.plainWidth = (size and size.width or 30) * scale
		mirror:SetSize(mirror.plainWidth, (size and size.height or 40) * scale)
	end
	local function CopyFont(source, copy, scale)
		local font, size, flags = source:GetFont()
		copy:SetFont(font, size * scale, flags)
	end
	local function CopyTextColor(source, copy)
		local r, g, b = source:GetTextColor()
		copy:SetTextColor(r, g, b, 1)
	end
	local function CopyVertexColor(source, copy)
		local r, g, b = source:GetVertexColor()
		copy:SetVertexColor(r, g, b, 1)
	end
	local function CopyText(source, copy)
		copy:SetText(source:GetText())
	end
	local function IsSecret(value) return issecretvalue and issecretvalue(value) or false end
	-- The timer straight from the buff's end time, as the game works it out
	-- (BuffFrame.lua: AuraButtonMixin's CalculateTimeLeft and UpdateDuration).
	-- For the moment a buff comes to an icon: the game sets its picture and
	-- end time then, but its text only on the icon's next OnUpdate, so till
	-- that it still says the time of the buff the icon had before (the user,
	-- 2026-12-14: Rejuvenation with another buff's 82 minutes). true: done;
	-- false where the end time is secret or there's none.
	local function TimeFromEnd(info, copy)
		if type(info) ~= "table" then return false end
		local ends, rate = info.expirationTime, info.timeMod
		if IsSecret(ends) or IsSecret(rate) or type(ends) ~= "number" or ends <= 0 then return false end
		local left = math.max(0, ends - GetTime())
		if type(rate) == "number" and rate > 0 then left = left / rate end
		copy:SetFormattedText(SecondsToTimeAbbrev(left))
		local color = left < (_G.BUFF_DURATION_WARNING_TIME or 90) and HIGHLIGHT_FONT_COLOR or NORMAL_FONT_COLOR
		copy:SetVertexColor(color.r, color.g, color.b, 1)
		return true
	end
	-- The same buff on the icon still? Its picture, where it can be read.
	local function SamePicture(info, was)
		if type(info) ~= "table" or type(was) ~= "table" then return false end
		local picture, before = info.texture, was.texture
		return not IsSecret(picture) and not IsSecret(before) and picture ~= nil and picture == before
	end
	-- Every frame a copy is up: its timer as its icon's is now (the frames
	-- pass copies the rest, seconds apart with nothing going on). The game
	-- gives an icon a new buttonInfo each time it fills it: another buff's, and
	-- the timer waits for the pass that brings its picture too, so the two are
	-- always one buff's. The game's own text, not ours: an addon may write it
	-- its own way. Plain text is set only as it changes, about once a second.
	local function FollowTimer(mirror)
		local button = mirror.source
		local info, source, copy = button.buttonInfo, mirror.timerSource, mirror.Duration
		if not source then return end
		if info ~= mirror.info then
			if not SamePicture(info, mirror.info) then
				-- (An aura change brings the pass by itself; a weapon enchant's doesn't.)
				if mirror.wokeFor ~= info and not InCombatLockdown() then
					mirror.wokeFor = info
					ns.framesWake = ns.framesWake or "a buff icon changed"
					if ns.WakeTick then ns.WakeTick("a buff icon changed") end
				end
				return
			end
			mirror.info, mirror.timerText = info, nil
			copy:SetShown(source:IsShown())
			if TimeFromEnd(info, copy) then mirror.timedAt = GetTime() return end
		end
		-- (Timed from its end just now: the icon may not have had its OnUpdate yet.)
		if mirror.timedAt then
			if GetTime() - mirror.timedAt < 0.05 then return end
			mirror.timedAt = nil
		end
		local text = source:GetText()
		if IsSecret(text) then
			mirror.timerText = nil
		elseif text == mirror.timerText then
			return
		else
			mirror.timerText = text
		end
		copy:SetText(text)
		CopyVertexColor(source, copy)
	end
	local function CopyTexture(source, copy)
		copy:SetTexture(source:GetTexture())
	end
	local function CopyTexCoord(source, copy)
		copy:SetTexCoord(source:GetTexCoord())
	end
	-- (A part of the game's icon: by key, else by its name plus the key on
	-- older clients.)
	local function Part(button, key)
		local name = button.GetName and button:GetName()
		return button[key] or (name and _G[name .. key])
	end
	-- (Where it sits on the icon, measured in the icon's own scale (the
	-- icons can be scaled apart from the buff frame; textures and text have
	-- no scale of their own to ask), its look and what it shows. In a fight
	-- the sizes are secret: the last measured layout then (layout), else
	-- the usual one: a square picture at the top, the timer under it, the
	-- stacks in its corner.)
	local function Copy(key, source, copy, button, mirror, isText)
		copy:ClearAllPoints()
		local scale = 1
		local okScale, measured = pcall(ScaleBetween, button, mirror)
		if okScale then scale = measured end
		pcall(MeasurePart, key, source, button)
		local spot, iconSpot = layout[key], layout.Icon
		if spot and key == "Duration" and iconSpot and mirror.Icon:IsShown() then
			-- (The timer by its top under the picture, as the game anchors it:
			-- by its middle it came out a few pixels up, over the picture.)
			copy:SetPoint("TOP", mirror.Icon, "BOTTOM",
				(spot.x + spot.width / 2 - iconSpot.x - iconSpot.width / 2) * scale,
				(spot.y + spot.height - iconSpot.y) * scale)
		elseif spot and isText then
			-- (Text by its middle, no size: a size measured on a shorter
			-- time would cut a longer one short.)
			copy:SetPoint("CENTER", mirror, "BOTTOMLEFT", (spot.x + spot.width / 2) * scale,
				(spot.y + spot.height / 2) * scale)
		elseif spot then
			copy:SetPoint("BOTTOMLEFT", mirror, "BOTTOMLEFT", spot.x * scale, spot.y * scale)
			copy:SetSize(spot.width * scale, spot.height * scale)
		elseif key == "Icon" then
			copy:SetPoint("TOP", mirror, "TOP")
			copy:SetSize(mirror.plainWidth or 30, mirror.plainWidth or 30)
		elseif key == "Duration" then
			copy:SetPoint("TOP", mirror.Icon, "BOTTOM", 0, -1)
		else
			copy:SetPoint("BOTTOMRIGHT", mirror.Icon, "BOTTOMRIGHT", -1, 1)
		end
		-- (Each on its own: one failing doesn't stop the rest.)
		if isText then
			pcall(CopyFont, source, copy, scale)
			-- (Not its alpha: on text that's one with SetAlpha, and the game's
			-- own is faded under the copy.)
			pcall(CopyTextColor, source, copy)
			-- (And its vertex color: retail's timers are gold by that, their text
			-- color white. On Forever the two are one, so it's the same color.)
			pcall(CopyVertexColor, source, copy)
			-- (A buff new to the icon: its timer from its end time, the game's
			-- text may still be the last buff's. FollowTimer goes on from there.)
			local timed = false
			if key == "Duration" then
				mirror.timerText, mirror.timerSource = nil, source
				local info, now = button.buttonInfo, GetTime()
				if info ~= mirror.info or (mirror.timedAt and now - mirror.timedAt < 0.05) then
					local ok, done = pcall(TimeFromEnd, info, copy)
					timed = ok and done
					mirror.timedAt = timed and (info ~= mirror.info and now or mirror.timedAt) or nil
					mirror.info = info
				end
			end
			local okText, problem = true, nil
			if not timed then okText, problem = pcall(CopyText, source, copy) end
			if ns.auraDebug and not okText and not ns.buffMirrorTextDebugDone then
				ns.buffMirrorTextDebugDone = true
				ns.AuraSay("close the gaps: copying " .. key .. " text fails: " .. tostring(problem))
			end
		else
			pcall(CopyTexture, source, copy)
			pcall(CopyTexCoord, source, copy)
		end
		local okShown, shown = pcall(source.IsShown, source)
		copy:SetShown(not okShown or shown == nil or (issecretvalue and issecretvalue(shown)) or shown == true)
	end
	-- (Every frame, as the buff frame fades out after the peek too; and
	-- each copy's inside as its icon's own alpha, which the game pulses
	-- as a buff runs out; and its timer.)
	local function HolderOnUpdate(self)
		pcall(FollowBuffFrame, self)
		for _, mirror in ipairs(ns.buffMirrors) do
			if mirror.source and mirror:IsShown() then
				pcall(FollowSourceAlpha, mirror)
				pcall(FollowTimer, mirror)
			end
		end
	end
	function ns.MirrorBuffs(slots, shownNew)
		local holder = ns.buffMirrorHolder
		if not slots then
			if holder then holder:Hide() end
			ns.buffMirrorDebugDone = nil
			return
		end
		local frame = _G.BuffFrame
		if not holder then
			holder = CreateFrame("Frame", nil, UIParent)
			holder:SetAllPoints(UIParent)
			ns.SetOnUpdate(holder, HolderOnUpdate)
			ns.buffMirrorHolder = holder
		end
		holder:Show()
		pcall(PlaceHolder, holder, frame)
		for i, entry in ipairs(shownNew) do
			local mirror = ns.buffMirrors[i]
			if not mirror then
				mirror = CreateFrame("Frame", nil, holder)
				mirror.Inner = CreateFrame("Frame", nil, mirror)
				mirror.Inner:SetAllPoints(mirror)
				mirror.Icon = mirror.Inner:CreateTexture(nil, "ARTWORK")
				mirror.Duration = mirror.Inner:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				mirror.Count = mirror.Inner:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
				ns.buffMirrors[i] = mirror
			end
			local button = entry.button
			mirror.source = button
			mirror:ClearAllPoints()
			mirror:SetPoint("CENTER", slots[i], "CENTER")
			-- (Its size, or the last measured one in a fight, where it's secret.)
			pcall(MeasureButton, button)
			SizeMirror(mirror, button)
			mirror:SetAlpha(entry.level)
			for _, key in ipairs(MIRROR_PARTS) do
				local source = Part(button, key)
				if source then
					Copy(key, source, mirror[key], button, mirror, key ~= "Icon")
				else
					mirror[key]:Hide()
				end
			end
			mirror:Show()
		end
		for i = #shownNew + 1, #ns.buffMirrors do
			ns.buffMirrors[i]:Hide()
		end
		-- (/cine debug peeks, once per peek: what the copies had to go on.)
		if ns.auraDebug and not ns.buffMirrorDebugDone then
			ns.buffMirrorDebugDone = true
			local function Say(value)
				if issecretvalue and issecretvalue(value) then return "secret" end
				return tostring(value)
			end
			ns.AuraSay(("close the gaps: %d places, %d new"):format(#slots, #shownNew))
			for i, entry in ipairs(shownNew) do
				local button, parts = entry.button, {}
				for key, value in pairs(button) do
					local ok, kind = pcall(function()
						return type(value) == "table" and value.GetObjectType and value:GetObjectType()
					end)
					if ok and (kind == "FontString" or kind == "Texture") then
						local okInfo, info = pcall(function()
							local _, _, width, height = value:GetRect()
							return ("%s %s %sx%s shown %s%s"):format(key, kind, Say(width), Say(height),
								Say(value:IsShown()), kind == "FontString" and (" text " .. Say(value:GetText())) or "")
						end)
						parts[#parts + 1] = okInfo and info or (key .. " " .. kind .. " (errors)")
					end
				end
				table.sort(parts)
				ns.AuraSay(("  new %d (level %.2f): %s"):format(i, entry.level, table.concat(parts, "; ")))
				local copy = ns.buffMirrors[i] and ns.buffMirrors[i].Duration
				if copy then
					local okCopy, state = pcall(function()
						return ("shown %s, text %s, font %s, copy width %s, measured %s"):format(Say(copy:IsShown()),
							Say(copy:GetText()), Say(select(2, copy:GetFont())), Say(ns.buffMirrors[i].plainWidth),
							layout.Icon and "yes" or "no")
					end)
					ns.AuraSay("  its timer copy: " .. (okCopy and state or "errors"))
				end
			end
		end
	end
end

-- /cine debug peeks: one fight's worth of answers in the log. On every aura
-- change in a fight: what the change says and which of it is secret, what
-- each way of asking about your buffs gives back then (by index, by the
-- instance IDs and spells noted before the fight, by slot, by the spell just
-- cast), what the game's icons say, and what the copies are drawing. Out of
-- fights it only notes the buffs' instance IDs, spells and pictures, to ask
-- by in the next one. The functions the client has are listed once.
ns.probeBuffs = {} -- before the fight: { id, spell, icon, index } each
do
	local function S(value)
		if issecretvalue and issecretvalue(value) then return "SECRET" end
		return tostring(value)
	end
	local function Each(get)
		local ok, text = pcall(get)
		return ok and text or ("ERR(" .. S(text) .. ")")
	end
	local FIELDS = { "name", "spellId", "icon", "auraInstanceID", "duration", "expirationTime", "sourceUnit",
		"isFromPlayerOrPlayerPet", "applications" }
	local function Aura(ok, aura)
		if not ok then return "ERR(" .. S(aura) .. ")" end
		if issecretvalue and issecretvalue(aura) then return "SECRET" end
		if type(aura) ~= "table" then return tostring(aura) end
		local parts = {}
		for _, field in ipairs(FIELDS) do
			parts[#parts + 1] = field .. "=" .. Each(function() return S(aura[field]) end)
		end
		return table.concat(parts, " ")
	end
	local function Ask(name, ...)
		local fn = C_UnitAuras and C_UnitAuras[name]
		if type(fn) ~= "function" then return false, "no " .. name end
		return pcall(fn, ...)
	end
	local function List(label, list)
		if issecretvalue and issecretvalue(list) then
			ns.AuraSay(("  probe %s: SECRET (the list itself)"):format(label))
			return
		end
		if type(list) ~= "table" then
			ns.AuraSay(("  probe %s: %s"):format(label, tostring(list)))
			return
		end
		local parts = {}
		local ok, problem = pcall(function()
			for key, value in pairs(list) do
				local text = S(key) .. "=" .. (type(value) == "table" and "{" .. Aura(true, value) .. "}" or S(value))
				-- (An instance ID: can it be asked by, and used as a table's key?)
				if type(value) ~= "table" then
					text = text .. " byID{" .. Aura(Ask("GetAuraDataByAuraInstanceID", "player", value)) .. "}"
						.. " asKey " .. Each(function() local t = {} t[value] = true return t[value] and "ok" end)
				end
				parts[#parts + 1] = text
			end
		end)
		ns.AuraSay(("  probe %s: %d entries%s: %s"):format(label, #parts, ok and "" or " (walking it errors: " .. S(problem) .. ")",
			table.concat(parts, "; ")))
	end
	local function Names(label, api)
		if type(api) ~= "table" then
			ns.AuraSay(("  probe %s: none"):format(label))
			return
		end
		local names = {}
		for name in pairs(api) do names[#names + 1] = tostring(name) end
		table.sort(names)
		ns.AuraSay(("  probe %s: %s"):format(label, table.concat(names, " ")))
	end
	local listed
	function ns.BuffProbe(reason, updateInfo)
		local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		if not fighting then
			-- (Noted only when every icon can be read.)
			local noted, plain = {}, true
			ns.ForEachBuffIcon(function(button)
				local okShown, isShown = pcall(button.IsShown, button)
				local info = button.buttonInfo
				if okShown and ns.Flag(isShown) and type(info) == "table" and info.auraType == "Buff" then
					local id, icon, index = info.auraInstanceID, info.texture, info.index
					if issecretvalue and (issecretvalue(id) or issecretvalue(icon) or issecretvalue(index)) then
						plain = false
					elseif id then
						local ok, aura = Ask("GetAuraDataByAuraInstanceID", "player", id)
						local spell = ok and type(aura) == "table" and aura.spellId or nil
						if issecretvalue and issecretvalue(spell) then spell = nil end
						noted[#noted + 1] = { id = id, spell = spell, icon = icon, index = index }
					end
				end
			end)
			if plain then ns.probeBuffs = noted end
			return
		end
		if not listed then
			listed = true
			Names("C_UnitAuras has", C_UnitAuras)
			Names("C_Secrets has", _G.C_Secrets)
			Names("C_RestrictedActions has", _G.C_RestrictedActions)
		end
		local known, marks = {}, {}
		for index, icon in pairs(ns.buffPlaceIcons) do known[#known + 1] = index .. ":" .. tostring(icon) end
		table.sort(known)
		for place, untilAt in ipairs(ns.fightNewBuffs) do
			marks[#marks + 1] = place .. ":" .. (untilAt > 0 and ("%.1f"):format(untilAt - GetTime()) or "0")
		end
		ns.AuraSay(("probe (%s, now %.2f): cast spell %s picture %s %.2f s ago; buffs %s, others on top %s; " ..
			"places known [%s]; marks from the top [%s]"):format(reason, GetTime(), tostring(ns.ownCastSpell),
			tostring(ns.ownCastIcon), GetTime() - (ns.ownCastAt or 0), tostring(ns.shownBuffTotal),
			tostring(ns.buffOthersTail), table.concat(known, " "), table.concat(marks, " ")))
		if updateInfo ~= nil then
			if type(updateInfo) == "table" then
				List("added", updateInfo.addedAuras)
				List("updated", updateInfo.updatedAuraInstanceIDs)
				List("removed", updateInfo.removedAuraInstanceIDs)
			end
			-- By index, one past the last.
			for index = 1, 40 do
				local ok, aura = Ask("GetAuraDataByIndex", "player", index, "HELPFUL")
				ns.AuraSay(("  probe by index %d: %s"):format(index, Aura(ok, aura)))
				local secret = issecretvalue and issecretvalue(aura)
				if not ok or (not secret and aura == nil) or (secret and index > (ns.shownBuffTotal or 0)) then break end
			end
			-- By what was noted before the fight: its instance ID, its spell.
			for _, buff in ipairs(ns.probeBuffs) do
				ns.AuraSay(("  probe noted before (index %s, id %s, spell %s, picture %s): by id {%s}; by spell {%s}"):format(
					tostring(buff.index), tostring(buff.id), tostring(buff.spell), tostring(buff.icon),
					Aura(Ask("GetAuraDataByAuraInstanceID", "player", buff.id)),
					buff.spell and Aura(Ask("GetPlayerAuraBySpellID", buff.spell)) or "no spell noted"))
			end
			if ns.ownCastSpell then
				ns.AuraSay(("  probe by the cast's spell %s: {%s}"):format(tostring(ns.ownCastSpell),
					Aura(Ask("GetPlayerAuraBySpellID", ns.ownCastSpell))))
			end
			-- The lists of IDs and slots.
			local ids = { Ask("GetUnitAuraInstanceIDs", "player", "HELPFUL") }
			if ids[1] then List("GetUnitAuraInstanceIDs", ids[2]) else ns.AuraSay("  probe GetUnitAuraInstanceIDs: " .. S(ids[2])) end
			local slots = { Ask("GetAuraSlots", "player", "HELPFUL") }
			if slots[1] then
				local parts = {}
				for i = 3, #slots do
					parts[#parts + 1] = S(slots[i]) .. " {" .. Aura(Ask("GetAuraDataBySlot", "player", slots[i])) .. "}"
				end
				ns.AuraSay(("  probe slots (%d): %s"):format(#slots - 2, table.concat(parts, "; ")))
			else
				ns.AuraSay("  probe slots: " .. S(slots[2]))
			end
		end
		-- The game's icons.
		ns.ForEachBuffIcon(function(button)
			local okShown, isShown = pcall(button.IsShown, button)
			if not (okShown and ns.Flag(isShown)) then return end
			local info = type(button.buttonInfo) == "table" and button.buttonInfo or {}
			local timer = button.Duration
			ns.AuraSay(("  probe icon index %s: id field %s, button.auraInstanceID %s, alpha %s, scale %s, size %s, " ..
				"timer shown %s text %s, faded level %s"):format(S(info.index), S(info.auraInstanceID),
				S(button.auraInstanceID), Each(function() return S(button:GetAlpha()) end),
				Each(function() return S(button:GetEffectiveScale()) end),
				Each(function() local w, h = button:GetSize() return S(w) .. "x" .. S(h) end),
				Each(function() return S(timer and timer:IsShown()) end),
				Each(function() return S(timer and timer:GetText()) end), tostring(ns.newBuffFadeLevel[button])))
		end)
		-- What the copies draw.
		local holder, frame = ns.buffMirrorHolder, _G.BuffFrame
		ns.AuraSay(("  probe buff frame: visible %s, alpha %s, effective %s; holder: %s"):format(
			Each(function() return S(frame:IsVisible()) end), Each(function() return S(frame:GetAlpha()) end),
			Each(function() return S(frame:GetEffectiveAlpha()) end),
			holder and Each(function()
				return ("shown %s, alpha %s, effective %s, scale %s"):format(S(holder:IsShown()), S(holder:GetAlpha()),
					S(holder:GetEffectiveAlpha()), S(holder:GetScale()))
			end) or "not made"))
		for i, mirror in ipairs(ns.buffMirrors) do
			if mirror:IsShown() then
				ns.AuraSay(("  probe copy %d: visible %s, width set %s, size %s, effective alpha %s, inside alpha %s, " ..
					"picture visible %s file %s size %s, timer shown %s"):format(i,
					Each(function() return S(mirror:IsVisible()) end), tostring(mirror.plainWidth),
					Each(function() local w, h = mirror:GetSize() return S(w) .. "x" .. S(h) end),
					Each(function() return S(mirror:GetEffectiveAlpha()) end),
					Each(function() return S(mirror.Inner:GetAlpha()) end),
					Each(function() return S(mirror.Icon:IsVisible()) end),
					Each(function() return S(mirror.Icon:GetTexture()) end),
					Each(function() local w, h = mirror.Icon:GetSize() return S(w) .. "x" .. S(h) end),
					Each(function() return S(mirror.Duration:IsShown()) end)))
			end
		end
	end
	function ns.BuffProbeLater()
		if ns.auraDebug then
			local ok, problem = pcall(ns.BuffProbe, "half a second on")
			if not ok then
				ns.AuraSay("probe stopped: " .. ((issecretvalue and issecretvalue(problem)) and "secret error" or tostring(problem)))
			end
		end
	end
end

function ns.UnfadeBuffIcon(button)
	for part, alpha in pairs(ns.newBuffFaded[button]) do
		pcall(part.SetAlpha, part, alpha)
	end
	ns.newBuffFaded[button], ns.newBuffFadeLevel[button] = nil, nil
end
-- (Every frame of a peek: its lists and their entries are kept and reused,
-- and its helpers made once, so it makes no garbage as it goes.)
do
	local faded = ns.newBuffFaded
	local slots, shownNew, entries = {}, {}, {}
	local collapse, now, fightDisplay = false, 0, false
	local function Note(parts, ...)
		for i = 1, select("#", ...) do
			local part = select(i, ...)
			local ok, alpha = pcall(part.GetAlpha, part)
			parts[part] = ok and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha))
				and alpha or 1
		end
	end
	-- (level: how far up its parts are, 0 gone to 1 as they were.)
	local function FadeParts(button, level)
		local parts = faded[button]
		if not parts then
			parts = {}
			Note(parts, button:GetRegions())
			Note(parts, button:GetChildren())
			faded[button] = parts
		end
		if ns.newBuffFadeLevel[button] ~= level then
			ns.newBuffFadeLevel[button] = level
			for part, alpha in pairs(parts) do
				pcall(part.SetAlpha, part, alpha * level)
			end
		end
	end
	local function Apply(button, counter)
		counter.count = counter.count + 1
		local ok, icon = pcall(ns.BuffIconOf, button)
		-- (Unsure, as when it errors: it shows. A secret picture: new only by
		-- its place from the top, a fight's, else faded.)
		local isSecret = ok and issecretvalue and issecretvalue(icon)
		local unsure = not ok or icon == nil
		local untilAt = not unsure and not isSecret and ns.newBuffIcons[icon] or nil
		local ending = ns.buffEnding.up and not unsure and not isSecret and ns.buffEnding.icons[icon]
		if ending and (not untilAt or ending > untilAt) then untilAt = ending end
		local info = button.buttonInfo
		local index = type(info) == "table" and info.auraType == "Buff" and info.index
		if ns.shownBuffTotal and type(index) == "number" and not (issecretvalue and issecretvalue(index)) then
			local byPlace = ns.fightNewBuffs[ns.shownBuffTotal - index + 1]
			if byPlace and byPlace > 0 and (not untilAt or byPlace > untilAt) then
				untilAt = byPlace
			end
		end
		-- (A new one whose time is up fades out; the rest are gone at once.)
		local level = 1
		if fightDisplay and type(info) == "table" and info.auraType == "Buff" then
			level = 0 -- (the game's own display has the new ones: UI/FightBuffs.lua)
		elseif not (unsure or (untilAt and untilAt > now)) then
			local fadeTime = ns.db.fadeOutTime or 0
			level = untilAt and fadeTime > 0 and math.max(0, 1 - (now - untilAt) / fadeTime) or 0
		end
		local okShown, isShown = pcall(button.IsShown, button)
		if collapse and okShown and ns.Flag(isShown) then
			slots[#slots + 1] = button
			if level > 0 then
				local n = #shownNew + 1
				local entry = entries[n]
				if not entry then
					entry = {}
					entries[n] = entry
				end
				entry.button, entry.level = button, level
				shownNew[n] = entry
			end
			FadeParts(button, 0)
		elseif level == 1 then
			if faded[button] then
				ns.UnfadeBuffIcon(button)
			end
		else
			FadeParts(button, level)
		end
	end
	local counter = { count = 0 }
	function ns.ShowOnlyNewBuffs(only)
		if ns.FightBuffsShow then ns.FightBuffsShow(only) end
		if not only then
			ns.newBuffDebugDone = nil
			for button in pairs(faded) do
				ns.UnfadeBuffIcon(button)
			end
			ns.MirrorBuffs(nil)
			return
		end
		-- (Close the gaps: every icon fades, and copies of the new ones show in
		-- the row's first places, ns.MirrorBuffs.)
		collapse, now = ns.db.buffPeekCollapse, GetTime()
		fightDisplay = ns.FightBuffsOn ~= nil and ns.FightBuffsOn()
		wipe(slots)
		wipe(shownNew)
		counter.count = 0
		ns.ForEachBuffIcon(Apply, counter)
		local count = counter.count
		ns.MirrorBuffs(collapse and slots, shownNew)
		-- (/cine debug peeks: what it found, once per peek.)
		if ns.auraDebug and not ns.newBuffDebugDone then
			ns.newBuffDebugDone = true
			local icons, fadedCount = {}, 0
			for icon in pairs(ns.newBuffIcons) do icons[#icons + 1] = tostring(icon) end
			for _ in pairs(faded) do fadedCount = fadedCount + 1 end
			ns.AuraSay(("just the new one: %d icons found, %d faded, new: %s"):format(count, fadedCount,
				#icons > 0 and table.concat(icons, " ") or "none"))
		end
	end
end

do
	local vitalsWatcher = ns.TimedFrame("Frames.lua")
	vitalsWatcher:RegisterUnitEvent("UNIT_HEALTH", "player")
	vitalsWatcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	vitalsWatcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	-- (Your max health at the last UNIT_HEALTH: a change of it isn't a fall.
	-- Read once as you load in too, or the first hit after a /reload had
	-- nothing to compare with and a fall's didn't count: the user, 2026-12-13.
	-- A login's is read 5 s in, after its own change of it, q4a39 below.)
	local lastMaxHealth
	local function FirstMaxHealth()
		if lastMaxHealth then return end
		local most = UnitHealthMax("player")
		if not IsSecretValue(most) then lastMaxHealth = most end
	end
	vitalsWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	-- Spells of yours that cost health (any rank, by name): Life Tap, Health
	-- Funnel. Casting one counts like fall damage, as where health is secret
	-- the loss itself can't be seen. (In ns: Frames.lua is at the 200-local cap.)
	ns.HEALTH_COST_SPELLS = { 1454, 755 }
	function ns.CostsHealth(spellID)
		if spellID == nil or IsSecretValue(spellID) then
			return false
		end
		local ok, costs = pcall(function()
			local function Name(id)
				if C_Spell and C_Spell.GetSpellName then
					return C_Spell.GetSpellName(id)
				end
				return GetSpellInfo and (GetSpellInfo(id))
			end
			local name = Name(spellID)
			for _, id in ipairs(ns.HEALTH_COST_SPELLS) do
				if spellID == id or name ~= nil and name == Name(id) then
					return true
				end
			end
			return false
		end)
		return ok and costs or false
	end
	-- (kind: UNIT_POWER_UPDATE's power kind; for UNIT_SPELLCAST_SUCCEEDED, its castGUID, unread.)
	vitalsWatcher:SetScript("OnEvent", ns.Profiled("Health/power events", function(_, event, login, kind, spellID)
		if event == "PLAYER_ENTERING_WORLD" then
			-- (login: the event's isInitialLogin; the unit in the others.)
			if login then C_Timer.After(5, FirstMaxHealth) else FirstMaxHealth() end
			return
		end
		local now = GetTime()
		if event == "UNIT_SPELLCAST_SUCCEEDED" then
			lastCastAt = now
			if ns.CostsHealth(spellID) then
				lastFallDamageAt, ns.lastFallDamageCause = now, "lifetap"
			end
			return
		end
		if event == "UNIT_POWER_UPDATE" and not PowerCounts(kind) then
			return
		end
		if event == "UNIT_HEALTH" then
			-- (Not when your max health changed: the login's own health
			-- update (648 to 828 max, 1.5 s in) came while the game still
			-- had you falling, and opened the Calm Timer. Run q4a39.)
			-- (Before FirstMaxHealth, a login's first 5 s, it counts as a change.)
			local maxNow = UnitHealthMax("player")
			local maxChanged = not IsSecretValue(maxNow) and maxNow ~= lastMaxHealth
			if not IsSecretValue(maxNow) then lastMaxHealth = maxNow end
			if not maxChanged and (ns.Flag(IsFalling()) or now - lastFallingAt <= FALL_LANDING_GRACE) then
				lastFallDamageAt, ns.lastFallDamageCause = now, "fall"
			end
			-- Where health can be read, any loss outside a fight counts too
			-- (lava, drowning, a spell that costs health). Not dying. Goes
			-- by health dropping AND more of it missing, so a change of max
			-- (a Stamina buff fading or landing, a gear swap) isn't a loss.
			-- (ns.lastOwnVitals: { health, missing }.)
			local health, most = UnitHealth("player"), UnitHealthMax("player")
			if IsSecretValue(health) or IsSecretValue(most) then
				ns.lastOwnVitals = nil
			else
				local missing, last = most - health, ns.lastOwnVitals
				if last and health < last[1] and missing > last[2] and health > 0
					and not ns.Flag(UnitIsDeadOrGhost("player")) then
					lastFallDamageAt, ns.lastFallDamageCause = now, "health"
				end
				last = last or {}
				last[1], last[2] = health, missing
				ns.lastOwnVitals = last
			end
		end
		lastVitalsChange = now
	end))
end

-- What has the after-fight window open now (the Frames pass's
-- portraitAllowed), for the Why window: "resurrect" (till health and power
-- are full), or "fight", "fall", "lifetap" or "health" and the seconds since.
-- nil: it's shut.
function ns.AfterFightCause()
	if resurrectRecovering then return "resurrect" end
	local now, calmTime = GetTime(), ns.db.calmTime or 0
	if lastFallDamageAt > lastCombatAt and ns.lastFallDamageCause then
		if now - lastFallDamageAt < calmTime then return ns.lastFallDamageCause, now - lastFallDamageAt end
	elseif now - lastCombatAt < calmTime then
		return "fight", now - lastCombatAt
	end
	return nil
end

local function IsPlayerRecovering()
	local health, maxHealth = UnitHealth("player"), UnitHealthMax("player")
	local countPower = PowerCounts()
	local power, maxPower = UnitPower("player"), UnitPowerMax("player")
	if IsSecretValue(health) or IsSecretValue(maxHealth)
		or (countPower and (IsSecretValue(power) or IsSecretValue(maxPower))) then
		local now = GetTime()
		local window = now - lastCastAt < CAST_PAUSE + TICK_WINDOW and RECOVERY_WINDOW or TICK_WINDOW
		if ns.WakeFramesAt then ns.WakeFramesAt(lastVitalsChange + window, "end: recovering") end -- (its end: the frames' pass again)
		return now - lastVitalsChange < window
	end
	if maxHealth > 0 and health < maxHealth then
		return true
	end
	return countPower and maxPower > 0 and power < maxPower
end

ns.IsPlayerRecovering = IsPlayerRecovering

-- Is your pet's health not back to full? (No pet, or a dead one: no.) Secret
-- health falls back on its health events, as for the player.
do
	local lastPetHealthChange = -math.huge
	local petWatcher = ns.TimedFrame("Frames.lua")
	petWatcher:RegisterUnitEvent("UNIT_HEALTH", "pet")
	petWatcher:SetScript("OnEvent", function() lastPetHealthChange = GetTime() end)
	function ns.IsPetRecovering()
		if not ns.Flag(UnitExists("pet")) or ns.Flag(UnitIsDeadOrGhost("pet")) then
			return false
		end
		local health, maxHealth = UnitHealth("pet"), UnitHealthMax("pet")
		if IsSecretValue(health) or IsSecretValue(maxHealth) then
			if ns.WakeFramesAt then ns.WakeFramesAt(lastPetHealthChange + TICK_WINDOW, "end: pet recovering") end
			return GetTime() - lastPetHealthChange < TICK_WINDOW
		end
		return maxHealth > 0 and health < maxHealth
	end
end

-- For the log (Exit Calm Timer when healthy): which of your health, power and
-- pet's health could be read, and which were secret (judged by their events).
function ns.VitalsReadout()
	local function Read(value, maxValue)
		return (IsSecretValue(value) or IsSecretValue(maxValue)) and "secret" or "readable"
	end
	local _, powerToken = UnitPowerType("player")
	local power = PowerCounts() and Read(UnitPower("player"), UnitPowerMax("player")) or "not counted"
	local pet = "none"
	if ns.Flag(UnitExists("pet")) then
		pet = ns.Flag(UnitIsDeadOrGhost("pet")) and "dead" or Read(UnitHealth("pet"), UnitHealthMax("pet"))
	end
	return ("health %s, power %s (%s), pet health %s"):format(Read(UnitHealth("player"), UnitHealthMax("player")),
		power, IsSecretValue(powerToken) and "secret" or tostring(powerToken), pet)
end
ns.GetSecondsSinceVitalsChange = function() return GetTime() - lastVitalsChange end

local hoverHeldUntil = {} -- [row key] = when the mouse's hold on it ends (Mouseover groups)

-- Accepting a quest, or progress on one's objectives, brings the quest
-- tracker up as a mouseover would: it fades in, then is gone the quest
-- tracker's mouseover time later (or the Calm Timer, if longer, with that
-- reveal's Calm setting ticked).
local questRevealUntil = 0
do
	local QUEST_REVEAL_EVENTS = { QUEST_ACCEPTED = "questRevealOnAccept", QUEST_WATCH_UPDATE = "questRevealOnProgress" }
	local QUEST_REVEAL_CALM = { questRevealOnAccept = "questAcceptCalm", questRevealOnProgress = "questProgressCalm",
		questRevealOnScenario = "questScenarioCalm" }
	local questWatcher = ns.TimedFrame("Frames.lua")
	for event in pairs(QUEST_REVEAL_EVENTS) do
		pcall(questWatcher.RegisterEvent, questWatcher, event)
	end
	-- "Show just that quest" (Quest tracker page): a reveal (a quest accepted
	-- or its objectives moving on) that brings the tracker up from hidden shows
	-- just that quest (more join while it's up); the rest of the tracker's
	-- quests, every header (the tracker's own and its sections') and its
	-- background stay faded. They keep their place, so there can be a gap
	-- above. Hovering the tracker or a fight bringing it up shows the lot for
	-- the rest of that reveal. (Retail-style tracker: sections with
	-- usedBlocks, keyed by quest ID.) Scenario progress focuses the scenario
	-- section the same way, key SCENARIO: its header, stage and objectives.
	-- (search: the Quest Log's search box has text and Search the quest log
	-- is on, UI/QuestSearch.lua: the quests that match are the focus until
	-- the box empties, whatever else shows the tracker or hovers it.)
	-- (listed: UI/QuestSearch.lua draws its own list of the matches, so every
	-- quest of the game's is faded, at once: no fade, no gaps, no stand-ins.)
	-- (boxHold: the search box on the tracker's header is open: the tracker
	-- stays up and its header stays, ns.QuestSearchBoxHold.)
	local focus = { on = false, quests = {}, since = 0, othersAlpha = 1, search = false, held = false, boxHold = false, listed = false, snapped = false,
		-- (The game's tracker walked only while something can change it, see
		-- QuestFocusTick: walkUntil after a tracker change, walkedAt the last
		-- walk, walkAlpha the tracker's alpha then, lastFound / lastSaw its
		-- answers for the passes in between. Fields, not locals: the main
		-- chunk is at Lua's 200 locals.)
		walkUntil = 0, walkedAt = -math.huge, walkAlpha = nil, lastFound = false, lastSaw = false,
		WALK_AFTER = 2, WALK_EVERY = 1 }
	-- (Quest log and watch changes redraw the tracker's blocks: walk it again
	-- for a moment after one.)
	focus.watch = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_WATCH_UPDATE", "QUEST_REMOVED",
		"QUEST_TURNED_IN", "QUEST_ACCEPTED", "SUPER_TRACKING_CHANGED", "ZONE_CHANGED_NEW_AREA", "SCENARIO_UPDATE",
		"SCENARIO_CRITERIA_UPDATE" }) do
		pcall(focus.watch.RegisterEvent, focus.watch, event)
	end
	focus.watch:SetScript("OnEvent", function() focus.walkUntil = GetTime() + focus.WALK_AFTER end)
	-- (What Show just that quest draws now, as text: Tools/offline/fadecheap.lua
	-- compares it pass by pass with the old code's.)
	function ns.QuestFocusDrawn()
		local keys = {}
		for key in pairs(focus.quests) do keys[#keys + 1] = tostring(key) end
		table.sort(keys)
		return ("on=%s others=%.2f timers=%s quests=%s"):format(tostring(focus.on), focus.othersAlpha or -1,
			tostring(focus.timers ~= nil), table.concat(keys, ","))
	end
	local SCENARIO = "scenario"
	ns.questScenarioViews = {} -- (another tracker's scenario sections: Support/EnhanceQoLTracker.lua)
	local function IsScenarioSection(section)
		return section == _G.ScenarioObjectiveTracker or type(section.StageBlock) == "table"
			or ns.questScenarioViews[section]
	end
	local FOCUS_FIND_TIME = 0.5 -- none of its quests found in the tracker by then: show the lot
	-- (Kept lists of children, refilled each tick, not made anew: the
	-- sections, and a section's or holder's children looked through inside.)
	local sectionList, childList = {}, {}
	local function TrackerSections(tracker)
		if type(tracker.modules) == "table" then
			return tracker.modules
		end
		ns.FillChildren(sectionList, tracker:GetChildren())
		return sectionList
	end
	-- Close the gaps (questRevealCollapse): the shown quests drawn at the
	-- top of the tracker instead of in their own places under the faded
	-- ones. Copies, as the buffs' (ns.MirrorBuffs): the game lays out its
	-- blocks, and moving one (its item button is secure) could taint it.
	-- Each tick Plan works out how far up each shown quest's block goes
	-- (shift, screen pixels); ApplyFocus fades those blocks, their bars and
	-- buttons right out and hands them to Add; Draw copies their pictures
	-- and text, moved up that far, and hides the copies left over. Not
	-- with a scenario shown (it keeps its own place). In a function of its
	-- own, so its locals don't count towards the file's (200 at most).
	local function MakeQuestGaps()
		local api = { shift = {}, up = false }
		local shift, tops, planned = api.shift, {}, {}
		local jobFrames, jobUps, jobCount, added = {}, {}, 0, {}
		local holder, holderScale
		local textures, texts, usedTextures, usedTexts = {}, {}, 0, 0
		local QUEST_GAP = 10 -- between the quests stacked at the top (tracker units)
		local MAX_DEPTH = 6
		local lastProblem
		local function ScreenTop(frame)
			return frame:GetTop() * frame:GetEffectiveScale()
		end
		local function ScreenHeight(frame)
			return frame:GetHeight() * frame:GetEffectiveScale()
		end
		-- (Its top on the screen, if it's up and that's plain; else nil.)
		local function Top(frame)
			if type(frame) ~= "table" or not frame.GetTop or IsForbidden(frame) then
				return nil
			end
			local okShown, shown = pcall(frame.IsVisible, frame)
			if not okShown or not ns.Flag(shown) then
				return nil
			end
			local ok, top = pcall(ScreenTop, frame)
			if ok and type(top) == "number" and not IsSecretValue(top) then
				return top
			end
		end
		local function Higher(a, b)
			return tops[a] > tops[b]
		end
		function api.Plan(tracker, timers, active)
			wipe(shift)
			wipe(tops)
			wipe(planned)
			wipe(added)
			jobCount = 0
			if not (active and not focus.listed and (focus.search or (ns.db.questRevealOnlyThat and ns.db.questRevealCollapse)))
				or focus.quests[SCENARIO] or (timers and timers[SCENARIO]) then
				return
			end
			-- (The top of the first thing in the tracker: its header, a
			-- section's, the scenario, a quest.)
			local startTop = Top(tracker.Header)
			for _, section in ipairs(TrackerSections(tracker)) do
				if type(section) == "table" and type(section.usedBlocks) == "table" and not IsForbidden(section) then
					local scenarioSection = IsScenarioSection(section)
					local top = scenarioSection and Top(section) or Top(section.Header)
					if top and (not startTop or top > startTop) then
						startTop = top
					end
					for _, blocks in pairs(section.usedBlocks) do
						if type(blocks) == "table" then
							for id, block in pairs(blocks) do
								local blockTop = Top(block)
								if blockTop then
									if not startTop or blockTop > startTop then
										startTop = blockTop
									end
									if not scenarioSection and not tops[block]
										and (focus.quests[id] or (timers and timers[id])) then
										tops[block] = blockTop
										planned[#planned + 1] = block
									end
								end
							end
						end
					end
				end
			end
			if not startTop or #planned == 0 then
				return
			end
			-- (The header stays with our search box open: the quests stack under it.)
			if focus.boxHold then
				local top = Top(tracker.Header)
				local okHeight, height = pcall(ScreenHeight, tracker.Header)
				if top and okHeight and type(height) == "number" and not IsSecretValue(height) then
					startTop = top - height - QUEST_GAP * tracker:GetEffectiveScale()
				end
			end
			-- (Stacked from the top in the order they're in.)
			table.sort(planned, Higher)
			local y = startTop
			for _, block in ipairs(planned) do
				local okHeight, height = pcall(ScreenHeight, block)
				if not okHeight or type(height) ~= "number" or IsSecretValue(height) then
					wipe(shift) -- (unsure: all in their own places)
					return
				end
				local up = y - tops[block]
				if up > 1 then
					shift[block] = up
				end
				y = y - height - QUEST_GAP * block:GetEffectiveScale()
			end
		end
		-- A block, or one of its bars or buttons, to copy (up: how far). (Once:
		-- a bar can turn up as a button anchored to the block too.)
		function api.Add(frame, up)
			if added[frame] then
				return
			end
			added[frame] = true
			jobCount = jobCount + 1
			jobFrames[jobCount], jobUps[jobCount] = frame, up
		end
		local function FollowTracker(tracker)
			holder:SetFrameStrata(tracker:GetFrameStrata())
			holder:SetFrameLevel(math.min(9000, tracker:GetFrameLevel() + 50))
			holderScale = tracker:GetEffectiveScale()
			holder:SetScale(holderScale / UIParent:GetEffectiveScale())
			local parentAlpha = UIParent:GetEffectiveAlpha()
			holder:SetAlpha(parentAlpha > 0 and math.min(1, tracker:GetEffectiveAlpha() / parentAlpha) or 0)
		end
		-- (The holder fills the screen at the tracker's scale, so a part's
		-- screen place over holderScale is its place on the holder.)
		local function Place(copy, region, scale, up)
			local left, bottom, width, height = region:GetRect()
			copy:ClearAllPoints()
			copy:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", left * scale / holderScale,
				(bottom * scale + up) / holderScale)
			copy:SetSize(width * scale / holderScale, height * scale / holderScale)
		end
		local function CopyTexture(copy, region, scale, up, alpha)
			Place(copy, region, scale, up)
			local atlas = region.GetAtlas and region:GetAtlas()
			if atlas then
				copy:SetAtlas(atlas)
			else
				local file = region:GetTexture()
				if file then
					copy:SetTexture(file)
				else
					copy:SetColorTexture(1, 1, 1, 1)
				end
			end
			copy:SetTexCoord(region:GetTexCoord())
			copy:SetVertexColor(region:GetVertexColor())
			if region.IsDesaturated then
				copy:SetDesaturated(region:IsDesaturated())
			end
			copy:SetBlendMode(region:GetBlendMode())
			copy:SetDrawLayer(region:GetDrawLayer())
			copy:SetAlpha(region:GetAlpha() * alpha)
		end
		local function SameFont(copy, font, size, flags)
			local copyFont, copySize, copyFlags = copy:GetFont()
			return copyFont == font and copySize and math.abs(copySize - size) < 0.05 and copyFlags == flags
		end
		-- (Its font only when it changes, the text cleared first: a font
		-- set over text can draw boxes for Russian.)
		local function CopyText(copy, region, scale, up, alpha)
			Place(copy, region, scale, up)
			local font, size, flags = region:GetFont()
			size = size * scale / holderScale
			if not SameFont(copy, font, size, flags) then
				copy:SetText("")
				local object = region:GetFontObject()
				if object then
					copy:SetFontObject(object)
				end
				if not SameFont(copy, font, size, flags) then
					copy:SetFont(font, size, flags)
				end
			end
			copy:SetJustifyH(region:GetJustifyH())
			copy:SetJustifyV(region:GetJustifyV())
			copy:SetWordWrap(region:CanWordWrap())
			if region.GetSpacing then
				copy:SetSpacing(region:GetSpacing())
			end
			copy:SetShadowColor(region:GetShadowColor())
			copy:SetShadowOffset(region:GetShadowOffset())
			copy:SetDrawLayer(region:GetDrawLayer())
			copy:SetTextColor(region:GetTextColor())
			if region.GetVertexColor then
				copy:SetVertexColor(region:GetVertexColor())
			end
			copy:SetText(region:GetText())
			copy:SetAlpha(region:GetAlpha() * alpha)
		end
		local function CopyRegion(region, scale, up, alpha)
			if type(region) ~= "table" or IsForbidden(region) then
				return
			end
			local okShown, shown = pcall(region.IsVisible, region)
			if not okShown or not ns.Flag(shown) then
				return
			end
			local kind = region:GetObjectType()
			local copy, ok, problem
			if kind == "Texture" then
				usedTextures = usedTextures + 1
				copy = textures[usedTextures]
				if not copy then
					copy = holder:CreateTexture(nil, "ARTWORK")
					textures[usedTextures] = copy
				end
				ok, problem = pcall(CopyTexture, copy, region, scale, up, alpha)
			elseif kind == "FontString" then
				usedTexts = usedTexts + 1
				copy = texts[usedTexts]
				if not copy then
					copy = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
					texts[usedTexts] = copy
				end
				ok, problem = pcall(CopyText, copy, region, scale, up, alpha)
			end
			if copy then
				copy:SetShown(ok)
				if not ok then
					lastProblem = kind .. ": " .. tostring(problem)
				end
			end
		end
		local function CopyRegions(scale, up, alpha, ...)
			for i = 1, select("#", ...) do
				CopyRegion((select(i, ...)), scale, up, alpha)
			end
		end
		local CopyFrame
		local function CopyChildren(depth, up, alpha, ...)
			for i = 1, select("#", ...) do
				CopyFrame((select(i, ...)), up, alpha, depth)
			end
		end
		-- (The frame's own alpha only below the top: the top one is the
		-- block or bar we faded out.)
		CopyFrame = function(frame, up, alpha, depth)
			if depth > MAX_DEPTH or type(frame) ~= "table" or not frame.GetRegions or IsForbidden(frame) then
				return
			end
			local okShown, shown = pcall(frame.IsVisible, frame)
			if not okShown or not ns.Flag(shown) then
				return
			end
			local okScale, scale = pcall(frame.GetEffectiveScale, frame)
			if not okScale or type(scale) ~= "number" or IsSecretValue(scale) then
				return
			end
			if depth > 0 then
				local okAlpha, own = pcall(frame.GetAlpha, frame)
				if okAlpha and type(own) == "number" and not IsSecretValue(own) then
					alpha = alpha * own
				end
			end
			if alpha <= 0 then
				return
			end
			CopyRegions(scale, up, alpha, frame:GetRegions())
			CopyChildren(depth + 1, up, alpha, frame:GetChildren())
		end
		function api.Draw(tracker)
			usedTextures, usedTexts = 0, 0
			if jobCount > 0 then
				if not holder then
					holder = CreateFrame("Frame", nil, UIParent)
					holder:SetAllPoints(UIParent)
				end
				if pcall(FollowTracker, tracker) then
					holder:Show()
					for i = 1, jobCount do
						CopyFrame(jobFrames[i], jobUps[i], 1, 0)
					end
				else
					holder:Hide()
				end
			elseif holder then
				holder:Hide()
			end
			for i = usedTextures + 1, #textures do
				textures[i]:Hide()
			end
			for i = usedTexts + 1, #texts do
				texts[i]:Hide()
			end
			-- (/cine debug questgaps: what it did, once each time it starts.)
			local up = usedTextures + usedTexts > 0
			if ns.questGapsDebug and up and not api.up then
				local moved = 0
				for _ in pairs(shift) do
					moved = moved + 1
				end
				ns.Print(("close the gaps: %d quests shown, %d moved up, %d parts copied (%d pictures, %d texts)%s")
					:format(#planned, moved, jobCount, usedTextures, usedTexts,
						lastProblem and (", last problem: " .. lastProblem) or ""))
				lastProblem = nil
			elseif ns.questGapsDebug and not up and api.up then
				ns.Print("close the gaps: copies gone")
			end
			api.up = up
			jobCount = 0
			wipe(added)
		end
		return api
	end
	local questGaps = MakeQuestGaps()
	-- Fades every quest not in focus.quests, the headers and the background
	-- to alpha; true if any focused quest has a block in the tracker. (Relative
	-- to their own alpha: the background's is Edit Mode's opacity.)
	local blockAlphas = {} -- [block] = the alpha it's faded to, for its bars and buttons
	local BAR_KINDS = { "usedProgressBars", "usedTimerBars" }
	-- The block a quest's item or group finder button belongs to: those sit
	-- at the block's right edge, anchored to it (or to the button before),
	-- but aren't its children. Nil for anything else.
	local function AnchorBlock(frame)
		for _ = 1, 4 do
			if not (frame.GetPoint and ns.NumPoints(frame) > 0) then
				return nil
			end
			local ok, _, relativeTo = pcall(frame.GetPoint, frame, 1)
			if not ok or type(relativeTo) ~= "table" or IsForbidden(relativeTo) then
				return nil
			end
			if blockAlphas[relativeTo] then
				return relativeTo
			end
			local parent = relativeTo.GetParent and relativeTo:GetParent()
			if parent and blockAlphas[parent] then
				return parent
			end
			frame = relativeTo
		end
	end
	local function FadeEdgeButtons(holder)
		if type(holder) ~= "table" or not holder.GetChildren or IsForbidden(holder) then
			return
		end
		for i = 1, ns.FillChildren(childList, holder:GetChildren()) do
			local child = childList[i]
			if not blockAlphas[child] and child.SetAlpha and not IsForbidden(child) then
				local block = AnchorBlock(child)
				if block then
					ns.FadeRelative(child, blockAlphas[block])
					if questGaps.shift[block] then
						questGaps.Add(child, questGaps.shift[block])
					end
				end
			end
		end
	end
	local drawnFocus = {} -- [quest ID] = its block, the shown quests the tracker drew (for their stand-ins)
	local missingFocus = {} -- (kept, refilled each pass: the shown quests it didn't draw)
	-- (A drawn shown quest's bottom on the screen, moved up as Close the gaps
	-- draws it, for its stand-ins to go under. Under pcall each pass: made
	-- once, it was a new closure per quest per pass. In focus: the file's
	-- main chunk is at Lua's 200 locals.)
	function focus.BlockBottom(block)
		return block:GetBottom() * block:GetEffectiveScale() + (questGaps.shift[block] or 0)
	end
	local function Watched(questID)
		local watchType = C_QuestLog and C_QuestLog.GetQuestWatchType
		return not watchType or watchType(questID) ~= nil
	end
	local function ApplyFocus(tracker, alpha, timers, active)
		local found, sawQuests = false, false
		wipe(blockAlphas)
		wipe(drawnFocus)
		questGaps.Plan(tracker, timers, active)
		for _, section in ipairs(TrackerSections(tracker)) do
			if type(section) == "table" and type(section.usedBlocks) == "table" and not IsForbidden(section) then
				local sectionHas = false
				local scenarioSection = IsScenarioSection(section)
				local sectionAlpha = alpha
				if scenarioSection then
					-- (Its stage and other blocks aren't all in usedBlocks.)
					sectionHas = (focus.quests[SCENARIO] or timers and timers[SCENARIO]) and true or false
					sectionAlpha = sectionHas and 1 or alpha
					for i = 1, ns.FillChildren(childList, section:GetChildren()) do
						local child = childList[i]
						if child.SetAlpha and not IsForbidden(child) then
							ns.FadeRelative(child, sectionAlpha)
						end
					end
				end
				for _, blocks in pairs(section.usedBlocks) do
					if type(blocks) == "table" then
						for id, block in pairs(blocks) do
							if type(block) == "table" and block.SetAlpha and not IsForbidden(block) then
								local blockAlpha = alpha
								if scenarioSection then
									blockAlpha = sectionAlpha
								elseif not focus.listed and (focus.quests[id] or timers and timers[id]) then
									sectionHas = true
									drawnFocus[id] = block
									-- (Drawn up top instead: Close the gaps.)
									blockAlpha = questGaps.shift[block] and 0 or 1
									if blockAlpha == 0 then
										questGaps.Add(block, questGaps.shift[block])
									end
								end
								blockAlphas[block] = blockAlpha
								sawQuests = sawQuests or not scenarioSection
								ns.FadeRelative(block, blockAlpha)
							end
						end
					end
				end
				-- A quest's progress and timer bars aren't its block's children
				-- (the section's): keyed by their objective line, whose parent is
				-- the block.
				for _, kind in ipairs(BAR_KINDS) do
					local bars = section[kind]
					if type(bars) == "table" then
						for line, bar in pairs(bars) do
							if type(bar) == "table" and bar.SetAlpha and not IsForbidden(bar) then
								local owner = type(line) == "table" and line.GetParent and not IsForbidden(line)
									and line:GetParent()
								ns.FadeRelative(bar, owner and blockAlphas[owner] or sectionAlpha)
								if owner and questGaps.shift[owner] then
									questGaps.Add(bar, questGaps.shift[owner])
								end
							end
						end
					end
				end
				if not scenarioSection then
					FadeEdgeButtons(section)
					FadeEdgeButtons(section.ContentsFrame)
				end
				found = found or sectionHas
				local header = section.Header
				if type(header) == "table" and header.SetAlpha and not IsForbidden(header) then
					ns.FadeRelative(header, sectionAlpha)
				end
			end
		end
		FadeEdgeButtons(tracker) -- (in case the game parents them to the tracker)
		for i = 1, 2 do
			local part = i == 1 and tracker.Header or tracker.NineSlice
			if type(part) == "table" and part.SetAlpha and not IsForbidden(part) then
				ns.FadeRelative(part, (i == 1 and (focus.boxHold or focus.listed)) and 1 or alpha)
			end
		end
		questGaps.Draw(tracker)
		return found, sawQuests
	end
	-- The same walk for another addon's tracker built as the game's (modules
	-- with usedBlocks), with its own Close the gaps copies, so neither takes
	-- the other's down. walk(container, othersAlpha, timers, active) returns
	-- whether a shown quest is in it, and the alpha it faded the others to
	-- (1 with a search list up: the list is drawn on the game's tracker, so
	-- another's is left as it is).
	function ns.QuestFocusWalker()
		local gaps, drawn = MakeQuestGaps(), {}
		return function(container, othersAlpha, timers, active)
			local mineGaps, mineDrawn = questGaps, drawnFocus
			questGaps, drawnFocus = gaps, drawn
			if focus.listed then othersAlpha = 1 end
			local ok, found = pcall(ApplyFocus, container, othersAlpha, timers, active)
			questGaps, drawnFocus = mineGaps, mineDrawn
			if not ok then
				geterrorhandler()(found)
				return false, othersAlpha
			end
			return found, othersAlpha
		end
	end
	local function Focus(questID)
		if focus.search or focus.boxHold then return end -- (the search holds the tracker: UI/QuestSearch.lua)
		if not (ns.db and ns.db.questRevealOnlyThat and (type(questID) == "number" or questID == SCENARIO)) then
			focus.on = false
			return
		end
		local entry = focus.entry
		if focus.on and (questRevealUntil > GetTime() or (entry and entry.alpha > 0)) then
			focus.quests[questID] = true
		elseif entry and (entry.alpha == 0 or focus.timers) then -- (up for just a timer: still focus)
			focus.on, focus.since = true, GetTime()
			focus.walkUntil = GetTime() + focus.WALK_AFTER
			wipe(focus.quests)
			focus.quests[questID] = true
		else
			focus.on = false -- (up already for something else: all of it stays)
		end
	end
	-- A timer counting down in a retail-style tracker (Show the quest timer
	-- while one is running): the scenario's (a header timer like an assault's
	-- "Deploy Defenses 01:14", a dungeon's or Proving Grounds' clock, a timed
	-- objective's bar), keyed SCENARIO, or a quest's timer bar, keyed by its
	-- quest. Nil with none. Looked at twice a second.
	local timerKeys, timerCheckedAt, timerAny = {}, -math.huge, false
	local TIMER_CHECK = 0.5
	local function HeaderTimerUp(section)
		local widgets = C_UIWidgetManager
		local timerType = Enum and Enum.UIWidgetVisualizationType and Enum.UIWidgetVisualizationType.ScenarioHeaderTimer
		if not (timerType and widgets) then
			return false
		end
		local container = type(section.StageBlock) == "table" and section.StageBlock.WidgetContainer
		if type(container) == "table" and type(container.widgetFrames) == "table" then
			for _, widget in pairs(container.widgetFrames) do
				if type(widget) == "table" and widget.widgetType == timerType and widget.IsShown
					and not IsForbidden(widget) and ns.Flag(widget:IsShown()) then
					return true
				end
			end
		end
		local step = C_ScenarioInfo and C_ScenarioInfo.GetScenarioStepInfo and C_ScenarioInfo.GetScenarioStepInfo()
		local setID = step and step.widgetSetID
		if type(setID) ~= "number" or IsSecretValue(setID) or setID == 0
			or not (widgets.GetAllWidgetsBySetID and widgets.GetScenarioHeaderTimerWidgetVisualizationInfo) then
			return false
		end
		for _, widget in ipairs(widgets.GetAllWidgetsBySetID(setID) or {}) do
			if widget.widgetType == timerType then
				local info = widgets.GetScenarioHeaderTimerWidgetVisualizationInfo(widget.widgetID)
				local shown = info and info.shownState
				if type(shown) == "number" and not IsSecretValue(shown) and shown ~= 0 then
					return true
				end
			end
		end
		return false
	end
	local function ClockUp()
		if not (GetWorldElapsedTimers and GetWorldElapsedTime) then
			return false
		end
		for _, id in ipairs({ GetWorldElapsedTimers() }) do
			local _, _, kind = GetWorldElapsedTime(id)
			if type(kind) == "number" and not IsSecretValue(kind) and kind ~= 0 then
				return true
			end
		end
		return false
	end
	local function TrackerTimers(tracker)
		local now = GetTime()
		if now - timerCheckedAt < TIMER_CHECK then
			return timerAny and timerKeys or nil
		end
		timerCheckedAt = now
		wipe(timerKeys)
		timerAny = false
		if not ns.isRetail or type(tracker) ~= "table" or IsForbidden(tracker) then
			return nil
		end
		for _, section in ipairs(TrackerSections(tracker)) do
			if type(section) == "table" and not IsForbidden(section) then
				local scenarioSection = IsScenarioSection(section)
				if scenarioSection and (HeaderTimerUp(section) or ClockUp()) then
					timerKeys[SCENARIO], timerAny = true, true
				end
				local bars = section.usedTimerBars
				if type(bars) == "table" and next(bars) then
					for line, bar in pairs(bars) do
						local owner = type(bar) == "table" and bar.IsShown and not IsForbidden(bar) and ns.Flag(bar:IsShown())
							and type(line) == "table" and line.GetParent and not IsForbidden(line) and line:GetParent()
						if owner and scenarioSection then
							timerKeys[SCENARIO], timerAny = true, true
						elseif owner and type(section.usedBlocks) == "table" then
							for _, blocks in pairs(section.usedBlocks) do
								if type(blocks) == "table" then
									for id, block in pairs(blocks) do
										if block == owner then
											timerKeys[id], timerAny = true, true
										end
									end
								end
							end
						end
					end
				end
			end
		end
		return timerAny and timerKeys or nil
	end
	function ns.TrackerTimerKeys()
		return TrackerTimers(_G.ObjectiveTrackerFrame)
	end
	function ns.HasTrackerTimer()
		return TrackerTimers(_G.ObjectiveTrackerFrame) ~= nil
	end
	-- Each tick, with the tracker's entry: showAll when something besides the
	-- reveal has it up (hovered, a fight, out of CineMode); timerOnly when
	-- nothing but a running timer has it up: just the timer's quest or the
	-- scenario shows (with any quest a reveal focuses).
	function ns.QuestFocusTick(entry, showAll, elapsed, timerOnly)
		local now = GetTime()
		focus.entry = entry
		local started = ns.framePassTimes and debugprofilestop() -- (/cine debug framepass)
		local timers = timerOnly and TrackerTimers(entry.frame) or nil
		ns.NoteSlowCall("quest tracker timers", started)
		if timers and not focus.timers and not focus.on then
			wipe(focus.quests) -- (a reveal's quests gone: just the timer's)
		end
		focus.timers = timers
		if focus.on and not focus.search and (showAll or (questRevealUntil <= now and entry.alpha == 0)) then
			focus.on = false
			if ns.questFocusRec then
				ns.questFocusRec("off", showAll and "focus off: shown for something else (hover, fight row, " ..
					"preview, not CineMode, or Just that quest off)" or "focus off: reveal over")
			end
		end
		local want = (focus.on or timers) and 0 or 1
		if want == 1 and focus.othersAlpha == 1 and not questGaps.up and not ns.questFocusOthersUp then
			return
		end
		-- (Profiling: why the tracker's walked this pass, and its parts timed.
		-- 60% of the frames pass's targets in a fight run, 2026-11-22.)
		local prof = ns.profiling and debugprofilestop
		if prof then
			ns.ProfileCount("quest focus walks: " .. (focus.on and "a quest shown alone" or timers and "a tracker timer"
				or questGaps.up and "close the gaps" or ns.questFocusOthersUp and "others held up" or "fading back"))
			ns.ProfileCount("quest focus walks: " .. (focus.othersAlpha == want and "settled" or "fading"))
		end
		-- (Hidden with the tracker: no fade to see.)
		local fading = focus.othersAlpha ~= want
		focus.othersAlpha = entry.alpha == 0 and want
			or ns.Approach(focus.othersAlpha, want, elapsed, want > 0 and ns.FadeInTime() or ns.FadeOutTime())
		-- (Still fading: the pass isn't settled (ns.UpdateFrames clears this at
		-- its start), so the tick keeps it at full pace. It counted as settled
		-- and the others stepped at the pass's quiet 0.25 s. Audit 2026-12-03, F5.)
		if focus.othersAlpha ~= want then ns.questFocusFading = true end
		-- The game's tracker walked only while something can change it: the
		-- others' fade, the tracker's own, a moment after the tracker changes
		-- (a quest's progress, a reveal: the watch above, Focus), a timer up
		-- (its countdown: every pass, as before), and once a second else.
		-- Settled walks changed nothing: 413 parts in 23 walks, the game
		-- putting none back, /cine debug perf 2026-11-22; ~0.8 ms a pass.
		-- Close the gaps' copies (questGaps) stay as drawn between walks: the
		-- quests' text changes with the quest log events above, and the
		-- focus ending is a fade (walked: its copies taken down). It walked
		-- every pass with it on, the user's setting, a second perf run.
		local walk = fading or timers or ns.questFocusOthersUp or now < focus.walkUntil
			or now - focus.walkedAt >= focus.WALK_EVERY or entry.alpha ~= focus.walkAlpha
		if prof then
			ns.ProfileCount(walk and "quest focus: walked" or "quest focus: walk skipped")
			if walk then
				ns.ProfileCount("quest focus: walked for " .. (fading and "a fade" or timers and "a timer"
					or ns.questFocusOthersUp and "others held up" or now < focus.walkUntil and "a tracker change"
					or entry.alpha ~= focus.walkAlpha and "the tracker's alpha" or "the once a second walk"))
			end
		end
		local found, sawQuests
		if walk then
			started = (ns.framePassTimes or prof) and debugprofilestop()
			if prof then ns.fadeRelativeTag = "quest tracker walk" end
			found, sawQuests = ApplyFocus(entry.frame, focus.othersAlpha, timers, want == 0)
			ns.fadeRelativeTag = nil
			if prof then ns.ProfileAdd("quest focus: game's tracker", debugprofilestop() - started, nil, started) end
			ns.NoteSlowCall("quest tracker focus (game's tracker)", started)
			focus.walkedAt, focus.walkAlpha, focus.lastFound, focus.lastSaw = now, entry.alpha, found, sawQuests
		else
			found, sawQuests = focus.lastFound, focus.lastSaw
		end
		-- (A shown quest the tracker had no room to draw: its stand-in,
		-- QuestStandIn.lua, under the shown ones it did draw.)
		if ns.QuestStandIn then
			local missing = wipe(missingFocus)
			local below
			if focus.on and want == 0 and sawQuests and not timers and not focus.listed then
				for questID in pairs(focus.quests) do
					if type(questID) == "number" and not drawnFocus[questID] and Watched(questID) then
						missing[#missing + 1] = questID
					end
				end
				table.sort(missing)
				if #missing > 0 then
					for _, block in pairs(drawnFocus) do
						local ok, bottom = pcall(focus.BlockBottom, block)
						if ok and type(bottom) == "number" and not IsSecretValue(bottom) then
							below = math.min(below or bottom, bottom)
						end
					end
					if below then below = below - 10 * entry.frame:GetEffectiveScale() end
				end
			end
			local drew = ns.QuestStandIn(entry.frame, missing, below)
			if drew then
				found = true
			end
			if ns.questFocusRec and #missing > 0 then
				ns.questFocusRec("standin", ("quests %s: %s"):format(table.concat(missing, ","),
					drew and "drawn" or ("not drawn, " .. tostring(ns.questStandInProblem))))
			end
		end
		local q0 = prof and prof()
		-- (Other addons' trackers in its place: AddonSupport.lua.)
		for _, apply in ipairs(ns.QUEST_FOCUS_TRACKERS) do
			started = ns.framePassTimes and debugprofilestop()
			if apply(focus.othersAlpha, focus.quests, timers, want == 0) then found = true end
			if started then
				ns.NoteSlowCall("quest tracker focus (" .. (ns.questFocusTrackerNames[apply] or "an addon's tracker") .. ")",
					started)
			end
		end
		if q0 then ns.ProfileAdd("quest focus: addons' trackers", prof() - q0, nil, q0) end
		-- (None of its quests in the tracker by then. A tracked quest the
		-- tracker has no room for (a full one lists only the first 16 or so)
		-- isn't drawn: with the game's tracker readable (it has quests), the
		-- reveal ends, the tracker fading back out with the rest still faded,
		-- instead of the whole tracker coming up for a quest not on it (seen
		-- 2026-11-18, Forever, 20 tracked). Else, an unknown shape: the lot.)
		if not found and focus.on and not focus.search and now - focus.since > FOCUS_FIND_TIME then
			if sawQuests and not timers then
				if questRevealUntil > now then
					questRevealUntil = now
					if ns.questFocusRec then
						ns.questFocusRec("off", "reveal ended: quests " .. ns.questFocusRecKeys(focus.quests)
							.. " not drawn in the tracker (no room?)")
					end
				end
			else
				focus.on = false
				if ns.questFocusRec then
					ns.questFocusRec("off", "focus off: none of quests " .. ns.questFocusRecKeys(focus.quests)
						.. " found in any tracker")
				end
			end
		end
		if ns.questFocusRec then
			ns.questFocusRec("tick", ("showAll %s, timers %s, focus %s, want %s, others %.2f, found %s, alpha %.2f"):format(
				tostring(showAll), tostring(timers ~= nil), tostring(focus.on), tostring(want),
				focus.othersAlpha or -1, tostring(found), entry.alpha or -1))
		end
	end
	-- The tracker let go (RemoveFrame) with the rest of it still faded: all of
	-- it back now, copies and stand-in gone, as no tick comes to do it. The
	-- boss list kept its place and tooltips but stayed at 0 (B190, run q2687
	-- 2026-12-26; fix card Tools/audits/2026-12-26-quest-tracker-letgo.md).
	-- Not under the search's own list: its end puts them back (ns.QuestSearchSet).
	function ns.QuestFocusLetGo(entry)
		if focus.entry ~= entry or focus.listed
			or (focus.othersAlpha == 1 and not questGaps.up and not ns.questFocusOthersUp) then
			return
		end
		focus.othersAlpha, focus.timers, ns.questFocusFading = 1, nil, nil
		ApplyFocus(entry.frame, 1, nil, false)
		focus.walkedAt, focus.walkAlpha = GetTime(), nil
		if ns.QuestStandInHide then ns.QuestStandInHide() end
		for _, apply in ipairs(ns.QUEST_FOCUS_TRACKERS) do apply(1, focus.quests, nil, false) end
	end
	local function Reveal(setting, questID)
		-- (A search not holding the tracker: a reveal still brings it up, filtered.)
		if focus.boxHold or (focus.search and focus.held) then return end
		if ns.db and ns.db[setting] then
			local alphaBefore = focus.entry and focus.entry.alpha
			Focus(questID)
			if ns.questFocusRec then -- (/cine debug questfocus, Dev/QuestFocusTest.lua)
				ns.questFocusRec("reveal", ("%s quest %s: tracker alpha %s, focus on %s (quests %s)"):format(setting,
					tostring(questID), tostring(alphaBefore), tostring(focus.on), ns.questFocusRecKeys(focus.quests)))
			end
			local hold = ns.HoldTime("mouseoverHold") - ns.FadeOutTime()
			-- (Override default reveal time, Quest tracker page: up this long instead.)
			local override = tonumber(ns.HoldTime("questRevealTime")) or 0 -- (0 in camera modes)
			if override > 0 then
				hold = override
			end
			if ns.db[QUEST_REVEAL_CALM[setting]] then
				hold = math.max(hold, ns.db.calmTime or 0)
			end
			questRevealUntil = GetTime() + ns.FadeInTime() + math.max(0, hold)
			ns.framesWake = "quest reveal" -- (the frames' pass at once: Core.lua)
			if ns.WakeTick then ns.WakeTick("quest reveal") end
		end
	end
	-- (Dev perf test, Dev/PerfTest.lua: the tracker's first drawn quest
	-- revealed as its progress would, so the quest walk can be timed and
	-- probed without a kill. Its ID, or nil with none drawn.)
	function ns.PerfQuestReveal()
		local tracker = _G.ObjectiveTrackerFrame
		if not tracker or IsForbidden(tracker) then return nil end
		for _, section in ipairs(TrackerSections(tracker)) do
			if type(section) == "table" and type(section.usedBlocks) == "table" and not IsForbidden(section)
				and not IsScenarioSection(section) then
				for _, blocks in pairs(section.usedBlocks) do
					if type(blocks) == "table" then
						for id in pairs(blocks) do
							if type(id) == "number" then
								Reveal("questRevealOnProgress", id)
								return id
							end
						end
					end
				end
			end
		end
		return nil
	end
	-- (Dev support tests, Dev/OneMoreQuestSupportTest.lua: that quest revealed
	-- as its progress would, for another addon's tracker in the game's place.)
	function ns.TestQuestReveal(questID) Reveal("questRevealOnProgress", questID) end
	-- Search the quest log (UI/QuestSearch.lua): the quests whose questIDs are
	-- keys of `set` are the only ones the tracker shows, held up until this is
	-- called with nil (the box emptied or the switch went off). The set is
	-- copied, so the caller can refill its own.
	local SEARCH_HOLD = 3600 -- (seconds: ended by the box emptying, not the clock)
	-- (The game's tracker put at alpha now, not by the pass: it can idle for
	-- seconds between steps of a fade, run q1690 2026-12-19.)
	local function Snap(alpha)
		local entry = focus.entry
		if not (entry and entry.frame) then return end
		focus.othersAlpha, focus.snapped = alpha, alpha == 0
		ApplyFocus(entry.frame, alpha, nil, alpha == 0)
		focus.walkedAt, focus.walkAlpha = GetTime(), entry.alpha
	end
	-- list: the caller draws the matches itself; returns true if the game's
	-- quests are now all faded for it.
	-- held: false lets the tracker fade as usual with the search still on.
	function ns.QuestSearchSet(set, list, held)
		local now = GetTime()
		focus.walkUntil = now + focus.WALK_AFTER
		if not set then
			if focus.search then
				local snapped = focus.snapped
				focus.search, ns.questSearchOn, focus.on, focus.listed = false, false, false, false
				focus.held = false
				wipe(focus.quests)
				if snapped then Snap(1) end
				questRevealUntil = focus.boxHold and now + SEARCH_HOLD or now
				ns.framesWake = "quest search"
				if ns.WakeTick then ns.WakeTick("quest search") end
			end
			return
		end
		if not focus.search then focus.since = now end
		focus.search, ns.questSearchOn, focus.on = true, true, true
		wipe(focus.quests)
		for questID in pairs(set) do focus.quests[questID] = true end
		if held ~= false then
			questRevealUntil = now + SEARCH_HOLD
		elseif focus.held then
			questRevealUntil = now
		end
		focus.held = held ~= false
		focus.listed = (list and focus.entry and focus.entry.frame) and true or false
		if focus.listed then
			Snap(0)
			if ns.QuestStandInHide then ns.QuestStandInHide() end
		end
		ns.framesWake = "quest search"
		if ns.WakeTick then ns.WakeTick("quest search") end
		return focus.listed
	end
	-- The search box on the tracker's header opened or closed: while it's
	-- open the tracker is up, searching or not, so it can be typed in.
	function ns.QuestSearchBoxHold(open)
		local now = GetTime()
		focus.boxHold = open and true or false
		focus.walkUntil = now + focus.WALK_AFTER
		if not focus.search then
			focus.on = false
			wipe(focus.quests)
			questRevealUntil = open and now + SEARCH_HOLD or now
		end
		ns.framesWake = "quest search"
		if ns.WakeTick then ns.WakeTick("quest search") end
	end
	-- (The same test: whether the quest focus is on now, and how far the
	-- others have faded.)
	function ns.PerfQuestFocusState() return focus.on, focus.othersAlpha end
	-- (Dev/QuestFocusTest.lua's search step: whether the shown quests are drawn as copies at
	-- the tracker's top, their own blocks then at alpha 0: Close the gaps.)
	function ns.QuestGapsUp() return questGaps.up end
	-- When a quest was last picked up, or a tracked one moved on (Keep open's
	-- "Only after progress", Minimap page). QUEST_WATCH_UPDATE gives a quest
	-- ID on retail and a quest log index on the older clients.
	ns.questActivityAt = 0
	local function IsTracked(quest)
		if ns.isRetail then
			local watchType = C_QuestLog and C_QuestLog.GetQuestWatchType and C_QuestLog.GetQuestWatchType(quest)
			return watchType ~= nil
		end
		return not IsQuestWatched or ns.Flag(IsQuestWatched(quest))
	end
	-- QUEST_ACCEPTED's quest ID: its only argument on retail, the second
	-- (after a quest log index) on the older clients.
	local function AcceptedQuestID(first, second)
		if type(second) == "number" and second > 0 then
			return second
		end
		local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID
		if type(first) == "number" and (ns.isRetail or (inLog and inLog(first))) then
			return first
		end
	end
	-- Whether an accepted quest made it into the tracker. The classic clients
	-- don't always track a quest as it's picked up: revealing then would show
	-- only the older tracked quests. Nil when there's no telling.
	local function AcceptedTracked(questID)
		local watchType = C_QuestLog and C_QuestLog.GetQuestWatchType
		if watchType then
			return watchType(questID) ~= nil
		end
		local index = GetQuestLogIndexByID and GetQuestLogIndexByID(questID)
		if type(index) == "number" and not IsSecretValue(index) and index > 0 and IsQuestWatched then
			return ns.Flag(IsQuestWatched(index)) and true or false
		end
	end
	local ACCEPT_TRACK_WAIT = 0.3 -- (the game tracks it a moment after accepting)
	questWatcher:SetScript("OnEvent", function(_, event, quest, second)
		if ns.questFocusRec then
			ns.questFocusRec("event", ("%s %s %s"):format(event, tostring(quest), tostring(second)))
		end
		-- (Older clients give a quest log index: with "Show just that quest",
		-- the quest log scan below reveals instead, knowing the quest.)
		local scanReveals = event == "QUEST_WATCH_UPDATE" and not ns.isRetail and ns.db and ns.db.questRevealOnlyThat
			and C_QuestLog and C_QuestLog.GetQuestObjectives
		local acceptedID = event == "QUEST_ACCEPTED" and AcceptedQuestID(quest, second)
		if acceptedID and ns.db and ns.db.questRevealOnAccept then
			ns.TimedAfter("Frames.lua", ACCEPT_TRACK_WAIT, function()
				if AcceptedTracked(acceptedID) ~= false then
					Reveal("questRevealOnAccept", acceptedID)
				end
			end)
		elseif not scanReveals then
			Reveal(QUEST_REVEAL_EVENTS[event], event == "QUEST_WATCH_UPDATE" and quest or AcceptedQuestID(quest, second))
		end
		if event == "QUEST_ACCEPTED" or type(quest) ~= "number" or IsTracked(quest) then
			ns.questActivityAt = GetTime()
		end
	end)

	-- QUEST_WATCH_UPDATE misses progress-bar objectives (a percentage going
	-- up) and some counted ones, so each quest's progress (its counts plus its
	-- bar's percent) is summed after a quest log update, and a quest whose sum
	-- went up reveals. A quest seen for the first time doesn't, nor one that
	-- isn't in the tracker (untracked: "Show just that quest" can't find it
	-- there and so showed the whole tracker), unless another addon's tracker
	-- is up in the game's place (it keeps its own list). Any client with
	-- retail's quest log API (retail and Forever).
	local questLog = C_QuestLog
	local function IsTrackedID(questID)
		if questLog.GetQuestWatchType then
			return questLog.GetQuestWatchType(questID) ~= nil
		end
		return true
	end
	local function InTracker(questID)
		return IsTrackedID(questID) or (ns.QuestTrackerOfAddonUp and ns.QuestTrackerOfAddonUp())
	end
	if questLog and questLog.GetNumQuestLogEntries and questLog.GetInfo and questLog.GetQuestObjectives then
		local progress, seen, advancedQuests = {}, {}, {}
		local pending = false
		local function Progress(questID)
			local sum = 0
			local objectives = questLog.GetQuestObjectives(questID)
			if objectives then
				for i = 1, #objectives do
					local count = objectives[i].numFulfilled
					if type(count) == "number" and not IsSecretValue(count) then
						sum = sum + count
					end
				end
			end
			if GetQuestProgressBarPercent then
				local percent = GetQuestProgressBarPercent(questID)
				if type(percent) == "number" and not IsSecretValue(percent) then
					sum = sum + percent
				end
			end
			return sum
		end
		local function Scan()
			pending = false
			local advanced = wipe(advancedQuests)
			for questID in pairs(seen) do
				seen[questID] = nil
			end
			for i = 1, questLog.GetNumQuestLogEntries() do
				-- (No table an entry: Checks.lua ns.LogQuestID, /perf 2026-12-05.)
				local questID = ns.LogQuestID(i)
				if questID then
					local sum = Progress(questID)
					local before = progress[questID]
					if before and sum > before then
						advanced[#advanced + 1] = questID
						if IsTrackedID(questID) then
							ns.questActivityAt = GetTime()
						end
					end
					progress[questID] = sum
					seen[questID] = true
				end
			end
			for questID in pairs(progress) do
				if not seen[questID] then
					progress[questID] = nil
				end
			end
			for _, questID in ipairs(advanced) do
				if ns.questFocusRec then
					ns.questFocusRec("scan", ("quest %d moved on: tracked %s, addon tracker up %s"):format(questID,
						tostring(IsTrackedID(questID)), tostring(ns.QuestTrackerOfAddonUp and ns.QuestTrackerOfAddonUp())))
				end
				if InTracker(questID) then
					Reveal("questRevealOnProgress", questID)
				end
			end
		end
		local logWatcher = ns.TimedFrame("Frames.lua")
		logWatcher:RegisterEvent("QUEST_LOG_UPDATE")
		logWatcher:SetScript("OnEvent", function()
			if not pending then
				pending = true
				ns.TimedAfter("Frames.lua", 0.2, Scan)
			end
		end)
	end

	-- Scenarios (a raid boss's or dungeon's stages and objectives, as in the
	-- tracker's scenario block) aren't quests: their progress is the stage
	-- number plus each criterion's count plus the step's weighted percent,
	-- summed after a scenario update, and a sum gone up reveals the tracker
	-- (with "Show just that quest", just the scenario section). Entering a
	-- scenario doesn't.
	local scenario = C_ScenarioInfo
	if scenario and scenario.GetScenarioInfo and scenario.GetScenarioStepInfo and scenario.GetCriteriaInfo then
		local lastSum, lastName
		local scenarioPending = false
		local function Number(value)
			return type(value) == "number" and not IsSecretValue(value) and value or 0
		end
		local function ScanScenario()
			scenarioPending = false
			local info = scenario.GetScenarioInfo()
			local name = info and info.name
			if type(name) ~= "string" or IsSecretValue(name) or name == "" then
				lastSum, lastName = nil, nil
				return
			end
			local sum = Number(info.currentStage) * 1e6
			local step = scenario.GetScenarioStepInfo()
			if step then
				sum = sum + Number(step.weightedProgress)
				for i = 1, Number(step.numCriteria) do
					local criteria = scenario.GetCriteriaInfo(i)
					if criteria then
						sum = sum + Number(criteria.quantity)
					end
				end
			end
			if name == lastName and lastSum and sum > lastSum then
				Reveal("questRevealOnScenario", SCENARIO)
				ns.questActivityAt = GetTime()
			end
			lastSum, lastName = sum, name
		end
		local scenarioWatcher = ns.TimedFrame("Frames.lua")
		for _, event in ipairs({ "SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "CRITERIA_COMPLETE",
			"PLAYER_ENTERING_WORLD" }) do
			pcall(scenarioWatcher.RegisterEvent, scenarioWatcher, event)
		end
		scenarioWatcher:SetScript("OnEvent", function()
			if not scenarioPending then
				scenarioPending = true
				ns.TimedAfter("Frames.lua", 0.2, ScanScenario)
			end
		end)
	end
end

-- Gear damaged (yellow) or broken (red): the game shows the durability
-- figure then. (Its row, durability, decides whether CineMode leaves it up
-- since 2026-12-10; this still wakes the pass when it changes.)
-- Asked of each equipped slot when durability changes, not every tick. (A
-- secret status counts as fine.)
do
	local alert = false
	local function Look()
		alert = false
		if not GetInventoryAlertStatus then
			local frame = _G.DurabilityFrame
			alert = frame ~= nil and ns.Flag(frame:IsShown())
			return
		end
		for slot = 1, 19 do
			local status = GetInventoryAlertStatus(slot)
			if type(status) == "number" and status > 0 then
				alert = true
				return
			end
		end
	end
	-- (A change wakes the frames' pass itself: ns.FramesWatch no longer asks
	-- four times a second, 2026-12-03, the rest sleep.)
	local function Check()
		local was = alert
		Look()
		if alert ~= was then tickTables.WatchWake("durability") end
	end
	local durabilityWatcher = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_INVENTORY_DURABILITY", "UNIT_INVENTORY_CHANGED" }) do
		pcall(durabilityWatcher.RegisterEvent, durabilityWatcher, event)
	end
	durabilityWatcher:SetScript("OnEvent", function(_, event, unit)
		-- (A secret unit counts as another unit's: no check. 2026-12-16, Tools/audits/2026-12-16-event-unit-secret.md.)
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Durability watcher") end
		if event ~= "UNIT_INVENTORY_CHANGED" or unit == "player" then
			Check()
		end
	end)
	function ns.HasDurabilityAlert()
		return alert
	end
end

-- Hunter pet not happy (content or unhappy, not green): the pet frame stays up
-- in CineMode while it is (petUnhappyShow). Not retail, which has no happiness.
-- (A secret value counts as happy.) Forever has no GetPetHappiness: its pet
-- frame's happiness icon asks with GetHappinessStats, and updates itself.
do
	local unhappy = false
	local function Happiness()
		if GetPetHappiness then
			return GetPetHappiness()
		end
		local icon = _G.PetFrameHappiness
		if icon and icon.GetHappinessStats then
			local ok, happiness = pcall(icon.GetHappinessStats, icon)
			return ok and happiness or nil
		end
	end
	local function Check()
		local happiness = Happiness()
		local was = unhappy
		unhappy = type(happiness) == "number" and happiness < 3
		-- (A change wakes the frames' pass itself, as durability's above.)
		if unhappy ~= was then tickTables.WatchWake("pet happiness") end
	end
	local icon = _G.PetFrameHappiness
	if icon and icon.UpdateHappiness then
		ns.TimedHook("Frames.lua", icon, "UpdateHappiness", Check)
	end
	local petWatcher = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "UNIT_HAPPINESS", "PET_UI_UPDATE" }) do
		pcall(petWatcher.RegisterEvent, petWatcher, event)
	end
	petWatcher:SetScript("OnEvent", function(_, event, unit)
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Pet happiness watcher") end
		if event == "UNIT_PET" and unit ~= "player" then
			return
		end
		Check()
	end)
	-- (Not while the pet is dead, or dismissed: nothing to feed.)
	function ns.IsPetUnhappy()
		return unhappy and ns.Flag(UnitExists("pet")) and not ns.Flag(UnitIsDead("pet"))
	end
end

-- A group member pinging the minimap brings it up the same way
-- (minimapRevealOnPing) for ns.MINIMAP_PING_TIME seconds, even in a camera mode
-- that hides it. Your own pings too, but not the ones NodeSweep.lua makes on
-- ore and herbs (its own reveal shows those; theirs come back a moment later).
local pingRevealUntil = 0

-- What comes up with the map when a reveal, Keep open's tracking or a ping
-- brings it up (Minimap page's "Reveal shows", minimapRevealParts: the
-- header rows' keys listed there). Unlisted ones stay faded; hovering
-- shows them all.
do
	local PARTS = { minimapheader = true, minimapzone = true, minimaptracking = true, minimapcalendar = true,
		minimapclock = true, minimapdial = true, minimapaddons = true, minimapcompartment = true,
		minimapcoords = true, minimapmail = true }
	local parsed, shown = nil, {}
	function ns.MinimapRevealHides(member)
		if not PARTS[member] then
			return false
		end
		local list = ns.db and ns.db.minimapRevealParts or ""
		if list ~= parsed then
			parsed = list
			wipe(shown)
			for key in list:gmatch("[%w_]+") do
				shown[key] = true
			end
		end
		return not shown[member]
	end
	-- (Picked for it: Keep open's Indoors and zones and Always show bring it up too.)
	function ns.MinimapRevealShows(group)
		return PARTS[group] and not ns.MinimapRevealHides(group) or false
	end
end
do
	local NODE_PING_ECHO = 3 -- seconds after a node ping that a ping of yours is taken as its echo
	local function Reveal(how, mine)
		if not (ns.db and ns.db.minimapRevealOnPing) then
			if ns.pingDebug then ns.Print(how .. ": Pings is off") end
			return
		end
		if mine and GetTime() - (ns.nodePingAt or -math.huge) < NODE_PING_ECHO then
			if ns.pingDebug then ns.Print(how .. ": taken as an ore/herb ping, skipped") end
			return
		end
		-- (30 seconds once faded in, fixed since 2026-12-01: its Override Default
		-- Reveal Time slider went, the user's call; 30 was its default.)
		pingRevealUntil = GetTime() + ns.FadeInTime() + ns.MINIMAP_PING_TIME
		ns.framesWake = "minimap ping" -- (the frames' pass at once: Core.lua)
		if ns.WakeTick then ns.WakeTick("minimap ping") end
		if ns.pingDebug then
			ns.Print(("%s: minimap up for %.1f sec"):format(how, pingRevealUntil - GetTime()))
		end
	end
	local pingWatcher = ns.TimedFrame("Frames.lua")
	local function OnPing(unit)
		local ok, mine = pcall(UnitIsUnit, unit or "player", "player")
		local okName, name = pcall(tostring, unit)
		Reveal("ping event (" .. (okName and not (issecretvalue and issecretvalue(name)) and name or "?") .. ")",
			ok and ns.Flag(mine))
	end
	-- (WoW Forever game 71139: MINIMAP_PING is a callback event an addon can't
	-- take. RegisterEvent errors "unknown event" (pingtip run 1, 2026-11-30),
	-- and RegisterEventCallback, Blizzard Minimap.lua's way, is FORBIDDEN for
	-- addons (the user's error window, same day). So someone else's ping can't
	-- bring the minimap up there; your own still does, by the hook below. Never
	-- try RegisterEventCallback for it again. Which way worked, for the tests.)
	if pcall(pingWatcher.RegisterEvent, pingWatcher, "MINIMAP_PING") then
		ns.pingWatchHow = "event"
		pingWatcher:SetScript("OnEvent", function(_, _, unit) OnPing(unit) end)
	else
		ns.pingWatchHow = "none"
	end
	-- (Your own clicks, in case the event doesn't come for them: the click
	-- pings through Minimap:PingLocation. NodeSweep.lua's pings go through it
	-- too and are told apart the same way.)
	if Minimap and Minimap.PingLocation then
		ns.TimedHook("Frames.lua", Minimap, "PingLocation", function()
			Reveal("your ping", true)
		end)
	end
	-- /cine debug ping: also what would bring the minimap up with it.
	function ns.ReportPingReveal()
		ns.pingDebug = not ns.pingDebug
		ns.Print("print minimap pings: " .. (ns.pingDebug and "on" or "off") .. " (until you /reload)")
		ns.Print(("Minimap page on: %s, Pings: %s, Show for: %s sec, Reveal row on here: %s"):format(
			tostring(ns.PageOn("handleMinimap")), tostring(ns.db.minimapRevealOnPing),
			tostring(ns.MINIMAP_PING_TIME), tostring(ns.IsMinimapRevealHere())))
		local any = false
		for _, group in ipairs(ns.GetHoverGroups()) do
			if group.triggers and group.triggers.ping then
				any = true
				ns.Print(("group %s (Minimap ping ticked)%s%s: %s"):format(tostring(group.name),
					group.off and ", turned off" or "", ns.HoverGroupWorks(group, false) and "" or ", not working here (Show in)",
					table.concat(group.members or {}, ", ")))
			end
		end
		if not any then
			ns.Print("no Hover group has Minimap ping ticked: pings bring nothing up")
		end
	end
end

-- Someone joining or leaving your group (or you joining or leaving one)
-- brings up the Mouseover groups with it ticked the same way: the raid
-- frames by default. Just the group's size changing, not every roster update.
-- Which changes count, and for how long: Party & Raid's Show Advanced. (Its own
-- switch and ticks as they're set, not ns.PageOn: an addon's frames in a Hover
-- Group with this event come up with the game's party and raid pages off too.)
local rosterRevealUntil = 0
do
	-- (The others of a group counted in after you are part of your starting or
	-- joining it, not someone joining: for this long, and, while you're alone in
	-- it, however long they take. Queued into a dungeon you're counted in alone,
	-- the rest only after the loading screen, 10 s later: queues qe944, qc691.)
	local JOINING = 2
	local joinedAt = -JOINING
	-- Yours, not one you joined: you lead it, and the game didn't make it (a
	-- queued dungeon's can have you leading too). Asked as you get in one only.
	local function Started()
		return ns.Flag(UnitIsGroupLeader("player")) and not ns.Flag(IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE or 2))
	end
	local groupSize = GetNumGroupMembers and GetNumGroupMembers() or 0
	-- (In a group of one since you got in it. As a /reload finds it: your invite still out.)
	local alone = groupSize == 1
	local rosterRevealWatcher = ns.TimedFrame("Frames.lua")
	rosterRevealWatcher:RegisterEvent("GROUP_ROSTER_UPDATE")
	-- (On ns, the size handed in: Dev/PartyFlickerTest.lua times it and gives it sizes.
	-- Returns the setting the change went by, and whether it brought anything up.)
	function ns.GroupSizeNow(size)
		if (issecretvalue and issecretvalue(size)) or type(size) ~= "number" or size == groupSize or not ns.db then
			return
		end
		local was, now, db = groupSize, GetTime(), ns.db
		groupSize = size
		-- (Alone in it, your invite not taken yet, or declined: no one to show,
		-- and no one left. Queue qfa67: counted in, leading, as the invite goes out.)
		if was == 0 and size == 1 then
			alone = true
			return
		elseif alone and size == 0 then
			alone = false
			return
		end
		local key
		if size < was then
			key = "groupRevealLeaves"
		else
			if was == 0 or alone then joinedAt = now end
			alone = false
			key = now - joinedAt >= JOINING and "groupRevealJoins"
				or Started() and "groupRevealYouStart" or "groupRevealYouJoin"
		end
		if db.handleGroupReveal == false or not db[key] then return key, false end
		local hold = ns.HoldTime("mouseoverHold") - ns.FadeOutTime()
		local override = tonumber(ns.HoldTime("groupRevealTime")) or 0 -- (0 in camera modes)
		if override > 0 then hold = override end
		rosterRevealUntil = now + ns.FadeInTime() + math.max(0, hold)
		ns.framesWake = "group changed" -- (the frames' pass at once: Core.lua)
		if ns.WakeTick then ns.WakeTick("group changed") end
		return key, true
	end
	rosterRevealWatcher:SetScript("OnEvent", function() ns.GroupSizeNow(GetNumGroupMembers()) end)
end

-- Gamepad mode: pressing a gamepad button brings its action bars up, as
-- hovering does with the mouse (gamepadPressReveal): they fade in, then are
-- gone the bars' mouseover time later. The pad's buttons are read each
-- frame (C_GamePad), which leaves the presses to the game; the button event,
-- where the client has one, counts too.
-- Which buttons count is the player's choice (the Gamepad page's list).
-- Besides that,
-- not while fishing (the fish camera on, a cast going, or looting), nor
-- buttons bound to moving, turning or the camera, nor the fishing button
-- while it casts: going by what the button does now (override bindings too).
-- (Not by watching whether you moved or turned after a press: in gamepad mode
-- you turn with the camera all the time, so presses on the move never counted.)
local NO_REVEAL = {
	MOVEFORWARD = true, MOVEBACKWARD = true, TURNLEFT = true, TURNRIGHT = true,
	STRAFELEFT = true, STRAFERIGHT = true, TOGGLEAUTORUN = true, SITORSTAND = true,
	CAMERAZOOMIN = true, CAMERAZOOMOUT = true,
}
-- The buttons a press can come from, for the Gamepad page's list (each
-- ticked or not: db.gamepadPressButtons[key], missing = the default here).
-- Off by default: the right stick (the camera), clicking a stick in (ping
-- and auto-run) and the menu buttons. (Jumping is seen as it happens, so the
-- jump button can stay ticked.) Face buttons go by where they sit: pads print different
-- letters there (a Nintendo-style pad's A is on the right, Xbox's B). The left stick's directions are left to
-- the moving check: they don't always walk you.
ns.GAMEPAD_BUTTONS = {
	{ key = "PAD1", label = L["Bottom face button"], default = true },
	{ key = "PAD2", label = L["Right face button"], default = true },
	{ key = "PAD3", label = L["Left face button"], default = true },
	{ key = "PAD4", label = L["Top face button"], default = true },
	{ key = "PADDUP", label = L["D-pad up"], default = true },
	{ key = "PADDDOWN", label = L["D-pad down"], default = true },
	{ key = "PADDLEFT", label = L["D-pad left"], default = true },
	{ key = "PADDRIGHT", label = L["D-pad right"], default = true },
	{ key = "PADLSHOULDER", label = L["Left bumper (LB)"], default = true },
	{ key = "PADRSHOULDER", label = L["Right bumper (RB)"], default = true },
	{ key = "PADLTRIGGER", label = L["Left trigger (LT)"], default = true },
	{ key = "PADRTRIGGER", label = L["Right trigger (RT)"], default = true },
	{ key = "PADLSTICKUP", label = L["Left stick up"], default = true },
	{ key = "PADLSTICKDOWN", label = L["Left stick down"], default = true },
	{ key = "PADLSTICKLEFT", label = L["Left stick left"], default = true },
	{ key = "PADLSTICKRIGHT", label = L["Left stick right"], default = true },
	{ key = "PADRSTICKUP", label = L["Right stick up"], default = false },
	{ key = "PADRSTICKDOWN", label = L["Right stick down"], default = false },
	{ key = "PADRSTICKLEFT", label = L["Right stick left"], default = false },
	{ key = "PADRSTICKRIGHT", label = L["Right stick right"], default = false },
	{ key = "PADLSTICK", label = L["Left stick click"], default = false },
	{ key = "PADRSTICK", label = L["Right stick click"], default = false },
	{ key = "PADFORWARD", label = L["Start / Menu"], default = false },
	{ key = "PADBACK", label = L["Back / View"], default = false },
}
-- The labels above were made before the language was known: translated again.
ns.OnLanguage(function()
	ns.TranslateFields(ns.COMBAT_SHOW, "label", "tip", "alwaysTip", "hoverLabel")
	ns.TranslateFields(ns.HOVER_ROWS, "label", "tip")
	ns.TranslateFields(ns.HOVER_TRIGGERS, "label", "tip")
	ns.TranslateFields(ns.HOVER_GROUPS_DEFAULT, "name")
	ns.TranslateFields(ns.PLACE_SHOW, "label", "tip")
	ns.TranslateFields(ns.GAMEPAD_BUTTONS, "label")
end)
local PAD_BUTTON_DEFAULT = {}
for _, item in ipairs(ns.GAMEPAD_BUTTONS) do
	PAD_BUTTON_DEFAULT[item.key] = item.default
end

-- The game's own name for a button, as your pad labels it ("" if none).
function ns.PadButtonText(button)
	local ok, text = pcall(GetBindingText, button)
	if ok and type(text) == "string" and text ~= button then
		return text
	end
	return ""
end

-- Whether presses of this button reveal the bars (buttons not listed do).
function ns.IsPadButtonOn(button)
	local on = ns.db.gamepadPressButtons[button]
	if on == nil then
		on = PAD_BUTTON_DEFAULT[button]
	end
	return on ~= false
end

local function RevealsBars(button)
	if not ns.IsPadButtonOn(button) then
		return false
	end
	local ok, action = pcall(GetBindingAction, button, true)
	if not ok or type(action) ~= "string" then
		return true
	end
	return not (NO_REVEAL[action] or action:find("^CLICK CinematicFishingCastButton"))
end
local padRevealUntil = 0
-- A press that starts a cast is seen just before the cast begins, so presses
-- wait CAST_WAIT seconds and don't count if you're fishing by then. Nor if
-- you're in the air by then: that press jumped, whichever button jumps on
-- your pad.
local CAST_WAIT = 0.25
local pendingPress -- { at, button } while a press waits
local function Fishing()
	return (ns.IsFishingNow and ns.IsFishingNow()) or (LootFrame and ns.Flag(LootFrame:IsShown())) or false
end
local function DebugPress(button, text)
	if ns.padDebug then
		ns.Print(("pad %s: %s"):format(tostring(button), text))
	end
end
local function OnPadButton(button, via)
	local ok, action = pcall(GetBindingAction, button, true)
	DebugPress(button, ("%s (the game calls it %s), bound to \"%s\""):format(via, ns.PadButtonText(button),
		ok and tostring(action) or "?"))
	-- Fishing (casting, catching, looting): presses are for that.
	if Fishing() then
		DebugPress(button, "not revealing (fishing)")
		return
	end
	if not RevealsBars(button) then
		DebugPress(button, ("not revealing (%s)"):format(not ns.IsPadButtonOn(button)
			and "unticked on the Gamepad Frames page" or "what it's bound to"))
		return
	end
	-- (Its tick on the page's Settings tab: off with that tab. Audit 2026-11-25.)
	if ns.db and ns.db.gamepadPressReveal and ns.PageOn("handleGamepad") and ns.PageOn("tabOn:Gamepad/tab:2")
		and not pendingPress then
		pendingPress = { at = GetTime(), button = button }
	end
end
-- A waiting press: dropped if it started fishing, else the bars come up.
-- (The bars' own times, Gamepad page: see GroupFadeTime.)
function ns.PadRevealEnd()
	local hold = ns.db.gamepadPressHold - ns.db.gamepadBarsFadeOut
	return GetTime() + ns.db.gamepadBarsFadeIn + math.max(0, hold)
end
local function CheckPendingPress()
	local press = pendingPress
	if not press then
		return
	end
	if Fishing() then
		pendingPress = nil
		DebugPress(press.button, "not revealing (started fishing)")
	elseif ns.Flag(IsFalling()) then
		pendingPress = nil
		DebugPress(press.button, "not revealing (jumped)")
	elseif GetTime() - press.at >= CAST_WAIT then
		pendingPress = nil
		DebugPress(press.button, "reveals")
		padRevealUntil = ns.PadRevealEnd()
		ns.framesWake = "gamepad press" -- (the frames' pass at once: Core.lua)
		if ns.WakeTick then ns.WakeTick("gamepad press") end
	end
end
local padWatcher = ns.TimedFrame("Frames.lua")
ns.padEventOK = pcall(padWatcher.RegisterEvent, padWatcher, "GAME_PAD_BUTTON_DOWN")
padWatcher:SetScript("OnEvent", function(_, _, button)
	OnPadButton(button, "event")
end)
-- Buttons held last frame (index -> true), to see new presses.
local padHeld = {}
-- A button's name by its place in the mapped state's buttons. Like the
-- sticks' (ns.PadStickName), the game counts the names from 0 and the list
-- from 1 (seen on WoW Forever: the bottom button came as PAD2, a left stick
-- click as PADRSTICK); worked out from whether there's a name at 0.
function ns.PadButtonName(index)
	if not (C_GamePad and C_GamePad.ButtonIndexToBinding) then
		return nil
	end
	if ns.padButtonBase == nil then
		local okZero, zero = pcall(C_GamePad.ButtonIndexToBinding, 0)
		ns.padButtonBase = (okZero and type(zero) == "string") and 1 or 0
	end
	local ok, name = pcall(C_GamePad.ButtonIndexToBinding, index - ns.padButtonBase)
	return ok and type(name) == "string" and name or nil
end
local function ButtonName(index)
	return ns.PadButtonName(index) or ("button" .. index)
end
-- Moving and auto-run in gamepad mode: the left stick walks you and clicking
-- it toggles auto-run, all handled by the gamepad UI itself (no bindings, so
-- none of the Move*/ToggleAutoRun functions Core.lua hooks are called). So
-- the stick's directions held count as movement keys (ns.PadMovementHeld),
-- up or down ends auto-run as forward and back do, and the click toggles it.
local PAD_MOVE = { PADLSTICKUP = true, PADLSTICKDOWN = true, PADLSTICKLEFT = true, PADLSTICKRIGHT = true }
local PAD_ENDS_AUTORUN = { PADLSTICKUP = true, PADLSTICKDOWN = true }
local padMoveHeld = false
-- With the game's gamepad bars hidden on WoW Forever (ConsolePort hides them)
-- the watch below is off, so the stick is read here instead, once a frame:
-- walking with it passed for auto-run. (Kept on ns: no locals to spare here.)
-- A stick's name by its place in the mapped state's sticks. The game counts
-- the names from 0 and the list from 1 (seen on WoW Forever: the left
-- stick's push came under "Right"), so the name is the one before; worked
-- out from whether there's a name at 0, in case a client counts both alike.
function ns.PadStickName(index)
	if not (C_GamePad and C_GamePad.StickIndexToConfigName) then
		return nil
	end
	if ns.padStickBase == nil then
		local okZero, zero = pcall(C_GamePad.StickIndexToConfigName, 0)
		ns.padStickBase = (okZero and type(zero) == "string") and 1 or 0
	end
	local ok, name = pcall(C_GamePad.StickIndexToConfigName, index - ns.padStickBase)
	return ok and type(name) == "string" and name or nil
end
-- (The stick's directions aren't buttons on WoW Forever, so the watch's own
-- answer isn't enough there either: the stick itself is read too.)
function ns.PadMovementHeld()
	if padWatcher:IsShown() and padMoveHeld then
		return true
	end
	ns.ReadPad()
	return ns.padStickHeld
end
-- Whether a shoulder or trigger is held: the start of the game's own chords.
function ns.PadShoulderHeld()
	ns.ReadPad()
	return ns.padShoulderHeld
end
ns.PAD_SHOULDERS = { PADLSHOULDER = true, PADRSHOULDER = true, PADLTRIGGER = true, PADRTRIGGER = true }
-- One reading of the pad a frame, for both.
function ns.ReadPad()
	local now = GetTime()
	if ns.padStickAt == now then
		return
	end
	ns.padStickAt, ns.padStickHeld, ns.padShoulderHeld = now, false, false
	-- (Not in use: not read, each read is a new table. Core.lua, ns.PadInUse.)
	if not (C_GamePad and C_GamePad.GetDeviceMappedState and ns.PadInUse() and GetCVarBool("GamePadEnable")) then
		return
	end
	local ok, state = pcall(C_GamePad.GetDeviceMappedState, C_GamePad.GetActiveDeviceID
		and C_GamePad.GetActiveDeviceID() or nil)
	if not ok or type(state) ~= "table" then
		return
	end
	if type(state.buttons) == "table" then
		for index, down in ipairs(state.buttons) do
			if down then
				local name = ButtonName(index)
				if PAD_MOVE[name] then
					ns.padStickHeld = true
				elseif ns.PAD_SHOULDERS[name] then
					ns.padShoulderHeld = true
				end
			end
		end
	end
	-- (The stick itself too, past a dead zone: its directions aren't buttons on every client.)
	if not ns.padStickHeld and type(state.sticks) == "table" then
		for index, stick in ipairs(state.sticks) do
			local name = ns.PadStickName(index)
			if (name == "Left" or name == "Movement") and type(stick) == "table"
				and type(stick.len) == "number" and stick.len > 0.25 then
				ns.padStickHeld = true
			end
		end
	end
end
-- For /cine debug mode: what the gamepad reads now (mode, the watch, every
-- button down by name, each stick by name and push).
function ns.PadDebugLine()
	local parts = { ("gamepad: mode %s, watch %s, GamePadEnable %s, stick held %s"):format(
		tostring(ns.IsGamePadOn()), tostring(padWatcher:IsShown()), tostring(GetCVar("GamePadEnable")),
		tostring(ns.PadMovementHeld())) }
	if not (C_GamePad and C_GamePad.GetDeviceMappedState) then
		return parts[1] .. ", no reading"
	end
	local device = C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID() or nil
	local ok, state = pcall(C_GamePad.GetDeviceMappedState, device)
	parts[#parts + 1] = ("device %s, state %s"):format(tostring(device), ok and type(state) or "error")
	if ok and type(state) == "table" then
		local down = {}
		for index, held in ipairs(type(state.buttons) == "table" and state.buttons or {}) do
			if held then down[#down + 1] = tostring(ButtonName(index)) end
		end
		parts[#parts + 1] = "down: " .. (#down > 0 and table.concat(down, " ") or "none")
		local sticks = {}
		for index, stick in ipairs(type(state.sticks) == "table" and state.sticks or {}) do
			sticks[#sticks + 1] = ("%s=%.2f"):format(tostring(ns.PadStickName(index) or index),
				type(stick) == "table" and type(stick.len) == "number" and stick.len or -1)
		end
		parts[#parts + 1] = "sticks: " .. (#sticks > 0 and table.concat(sticks, " ") or "none")
	end
	return table.concat(parts, "; ")
end
-- /cine debug padtest: one run that settles how the gamepad, the turn keys
-- and the chat time are read. Five timed steps, each sampled ten times a
-- second after a moment to get going (presses the whole step through), then
-- a line of what was read per step, a verdict for each and one overall.
-- Show chat for is set to 15 for the run (put back after), so a camera's
-- shorter time shows. Typed again while running: stops.
-- (On ns, not locals: this file is at Lua's cap of 200.)
-- The test's box: what to do, in large type on a dark panel near the top of
-- the screen, up the whole step with a countdown under it (the error-text
-- line it used faded in seconds and was lost against the world). Not a
-- child of UIParent, so CineMode hiding the interface can't take it.
function ns.PadTestBox(text, sub, r, g, b)
	local box = ns.padTestBox
	if not box then
		box = ns.TimedFrame("Frames.lua")
		-- (Ours, not the addon's: an addon setting a field on it made the
		-- addon test count it NOT COVERED, ElvUI's run q9ef0.)
		if ns.LeaveAloneFrame then ns.LeaveAloneFrame(box) end
		box:SetFrameStrata("FULLSCREEN_DIALOG")
		box:SetPoint("TOP", UIParent, "TOP", 0, -120)
		local edge = box:CreateTexture(nil, "BACKGROUND", nil, -1)
		edge:SetPoint("TOPLEFT", -3, 3)
		edge:SetPoint("BOTTOMRIGHT", 3, -3)
		edge:SetColorTexture(1, 0.82, 0, 1)
		local fill = box:CreateTexture(nil, "BACKGROUND", nil, 0)
		fill:SetAllPoints()
		fill:SetColorTexture(0, 0, 0, 0.92)
		box.text = box:CreateFontString(nil, "OVERLAY")
		box.text:SetFont((GameFontNormalLarge:GetFont()), 22, "")
		box.text:SetWidth(660)
		box.text:SetPoint("TOP", 0, -18)
		box.text:SetTextColor(1, 1, 1)
		box.sub = box:CreateFontString(nil, "OVERLAY")
		box.sub:SetFont((GameFontNormalLarge:GetFont()), 18, "")
		box.sub:SetWidth(660)
		box.sub:SetPoint("TOP", box.text, "BOTTOM", 0, -12)
		-- (Its timers, under the rest: ns.PadTestBoxClock.)
		box.clock = box:CreateFontString(nil, "OVERLAY")
		box.clock:SetFont((GameFontNormalLarge:GetFont()), 16, "")
		box.clock:SetWidth(660)
		box.clock:SetPoint("TOP", box.sub, "BOTTOM", 0, -10)
		box.clock:SetTextColor(0.75, 0.75, 0.75)
		box.Fit = function(self)
			local clock = self.clock:GetText() and self.clock:GetText() ~= "" and (self.clock:GetStringHeight() + 10) or 0
			self:SetSize(700, self.text:GetStringHeight() + self.sub:GetStringHeight() + clock + 48)
		end
		-- (Under any of the game's popups that's up: they open where it sits, and
		-- it hid them, loadvisions run 2's Reload box. Back up once they go.)
		-- Placed at the popup's spot, not anchored to it: the Reload popup
		-- carries our secure Reload cover (QoL/Reload.lua), so a box hung on
		-- it was locked with it in a fight, and each Fit was blocked
		-- (ADDON_ACTION_BLOCKED Frame:SetSize x71, addon kit run q1eb0).
		box.Place = function(self)
				if self.dragging then return end
			local under, bottom
			-- (Our own popup window too, last: ns.ShowPopup's with the gamepad
			-- UI on, QoL/Reload.lua, at the game's popup spot; it was hidden
			-- under the box in run qafa3.)
			for i = 1, (_G.STATICPOPUP_NUMDIALOGS or 4) + 1 do
				local popup = _G["StaticPopup" .. i] or _G.CinematicPadPopup
				local low = popup and popup:IsShown() and popup:GetBottom()
				if low then
					low = low * popup:GetEffectiveScale() / self:GetEffectiveScale()
					if not bottom or low < bottom then under, bottom = popup, low end
				end
			end
			bottom = bottom and math.floor(bottom + 0.5)
			local spot = self.spot
				if self.placed and under == self.placedUnder and bottom == self.placedAt and spot == self.placedSpot then return end
			self.placed, self.placedUnder, self.placedAt, self.placedSpot = true, under, bottom, spot
			self:ClearAllPoints()
			if bottom then
				-- (bottom: in the box's own units, as its offsets are.)
				self:SetPoint("TOP", UIParent, "BOTTOM", 0, bottom - 16)
			else
				if spot then
						-- (Where it was dragged to, in the box's own units.)
						self:SetPoint("TOP", UIParent, "BOTTOMLEFT", spot.x, spot.y)
					else
						self:SetPoint("TOP", UIParent, "TOP", 0, -120)
					end
			end
		end
		-- Drag it with the left mouse button when it's in the way; right-click
			-- puts it back. The spot is kept in CinematicDB.kitBoxSpot (dev only),
			-- so a Reload mid-run keeps it. The small buttons, the big ones and the
			-- banners follow it (Dev/TestKit.lua, UI/TooltipParts.lua).
			-- (The user, 2026-12-18: "can we make these windows movable?")
			box:SetMovable(true)
			box:SetClampedToScreen(true)
			box:EnableMouse(true)
			box:RegisterForDrag("LeftButton")
			box:SetScript("OnDragStart", function(self)
				self.dragging = true
				self:StartMoving()
			end)
			box:SetScript("OnDragStop", function(self)
				self:StopMovingOrSizing()
				self.dragging = nil
				local x, top = self:GetCenter(), self:GetTop()
				if x and top then
					self.spot = { x = x, y = top }
					if CinematicDB then CinematicDB.kitBoxSpot = { x = x, y = top } end
				end
				self.placed = nil
				self:Place()
			end)
			box:SetScript("OnMouseUp", function(self, button)
				if button ~= "RightButton" then return end
				self.spot = nil
				if CinematicDB then CinematicDB.kitBoxSpot = nil end
				self.placed = nil
				self:Place()
			end)
			local saved = CinematicDB and CinematicDB.kitBoxSpot
			if type(saved) == "table" and type(saved.x) == "number" and type(saved.y) == "number" then
				box.spot = { x = saved.x, y = saved.y }
			end
			-- (Named: the perf bench's rest rows leave the test's own box out, as
		-- its profiler rows. It was "Frames.lua OnUpdate", every frame of every
		-- test, run qff3e 2026-12-03.)
		box:SetScript("OnUpdate", ns.Profiled("Test kit box", function(self, elapsed)
			self.clockWait = (self.clockWait or 0) - elapsed
			if self.clockWait > 0 then return end
			self.clockWait = 0.25
			self:Place()
			if not self.clockFn then return end
			local ok, line = pcall(self.clockFn)
			local had = self.clock:GetText()
			self.clock:SetText(ok and line or "")
			if (had or "") ~= (self.clock:GetText() or "") then self:Fit() end
		end))
		ns.padTestBox = box
	end
	box:SetScale(UIParent:GetEffectiveScale())
	if box.clockFn ~= ns.padTestClockFn then box.clockFn, box.clockWait = ns.padTestClockFn, 0 end
	box.text:SetText(text)
	box.sub:SetText(sub or "")
	box.sub:SetTextColor(r or 1, g or 1, b or 1)
	box:Fit()
	box:Place()
	box:Show()
end
-- Timers on the test's box: fn gives its line (time on the step, the run,
-- what's left), asked four times a second; nil takes them off. A minute and
-- seconds as "1:05": ns.PadTestTime. (The user, 2026-11-21: "i want timers".)
function ns.PadTestBoxClock(fn)
	-- (Kept for the box till it's made: the first step's box shows it.)
	ns.padTestClockFn = fn
	local box = ns.padTestBox
	if not box then return end
	box.clockFn, box.clockWait = fn, 0
	if not fn then
		box.clock:SetText("")
		box:Fit()
	end
end
function ns.PadTestTime(seconds)
	seconds = math.max(0, math.floor((seconds or 0) + 0.5))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
function ns.PadTestBoxHide(run)
	if ns.padTestBox and (run == nil or run == ns.padTestRun) then ns.padTestBox:Hide() end
end
function ns.PadTestEnd(keptChat)
	if ns.padTestTicker then ns.padTestTicker:Cancel() end
	ns.padTestTicker = nil
	if ns.db and keptChat ~= nil then ns.db.chatPeekTime = keptChat end
	ns.padTestChat = nil
end
function ns.PadTest(only)
	local PAD_TEST_CHAT, PadTestEnd = 15, ns.PadTestEnd
	if ns.padTestTicker then
		PadTestEnd(ns.padTestChat)
		ns.PadTestBoxHide()
		ns.Print("gamepad test stopped")
		return
	end
	local PHASES = {
		{ key = "walk", say = "1/5: WALK with the LEFT stick, don't touch the camera" },
		{ key = "look", say = "2/5: STAND STILL and turn the camera with the RIGHT stick" },
		{ key = "button", say = "3/5: STAND STILL and press A (Xbox) or Cross (PlayStation) a few times, slowly: "
			.. "the LOWEST of the 4 buttons on the RIGHT, not the d-pad" },
		{ key = "auto", say = "4/5: CLICK the LEFT stick to auto-run, then let go of everything" },
		{ key = "keys", say = "5/5: LET GO of the pad. On the KEYBOARD hold the RIGHT mouse button and hold A or D (strafe)" },
	}
	-- (Step numbers given, "3 5": only those steps.)
	if type(only) == "string" and only:find("%d") then
		local kept = {}
		for number in only:gmatch("%d") do
			if PHASES[tonumber(number)] then kept[#kept + 1] = PHASES[tonumber(number)] end
		end
		if #kept > 0 then PHASES = kept end
	end
	local LEAD, LENGTH = 4, 12
	local started, results, at = GetTime(), {}, 0
	ns.padTestRun = (ns.padTestRun or 0) + 1
	local downBefore = {}
	ns.padTestChat = ns.db.chatPeekTime
	ns.db.chatPeekTime = PAD_TEST_CHAT
	local CHAT_CAMS = { flight = true, walk = true, run = true, idle = true, cozy = true, vista = true, fish = true }
	local function Say(text)
		ns.Print(text)
		ns.Log("padtest", text)
	end
	local function Has(list, name)
		for _, each in ipairs(list) do
			if each == name then return true end
		end
		return false
	end
	local function Report()
		local failed = {}
		for index, phase in ipairs(PHASES) do
			local r = results[index]
			local sticks, buttons, cams = {}, {}, {}
			for name, push in pairs(r.sticks) do sticks[#sticks + 1] = ("%s=%.2f"):format(name, push) end
			for name in pairs(r.buttons) do buttons[#buttons + 1] = name end
			for name, count in pairs(r.cams) do cams[#cams + 1] = ("%s=%d"):format(name, count) end
			table.sort(sticks)
			table.sort(buttons)
			table.sort(cams)
			Say(("%s: %d samples, moving %d, stick held %d, by hand %d, auto-run %d (flag %d), camera stick %d; "
				.. "top push %s; held %s; presses %s (game's raw name %s); camera now %s; chat time wrong %d of %d"):format(
				phase.key, r.n, r.moving, r.held, r.manual, r.auto, r.flag, r.cam,
				#sticks > 0 and table.concat(sticks, " ") or "none", #buttons > 0 and table.concat(buttons, " ") or "none",
				#r.presses > 0 and table.concat(r.presses, " ") or "none",
				#r.raw > 0 and table.concat(r.raw, " ") or "none",
				#cams > 0 and table.concat(cams, " ") or "none", r.chatWrong, r.n))
			local ok
			if phase.key == "walk" then
				ok = r.moving > 0 and r.held >= r.moving * 0.8 and r.auto == 0 and r.cam == 0
			elseif phase.key == "look" then
				ok = r.cam >= r.n * 0.5 and r.held == 0
			elseif phase.key == "button" then
				ok = Has(r.presses, "PAD1") and not Has(r.presses, "PAD2")
			elseif phase.key == "auto" then
				ok = r.auto >= r.n * 0.5 and r.held == 0 and Has(r.presses, "PADLSTICK")
			else
				-- (By the keys alone: the pad's stick held passed it last time.)
				ok = r.moving > 0 and r.manual >= r.moving * 0.8 and r.auto == 0 and r.held == 0 and #r.presses == 0
			end
			if r.chatWrong > 0 then ok = false end
			if not ok then failed[#failed + 1] = phase.key end
		end
		ns.PadStickName(1) -- (each works out where its names start on first use: a run with no press hadn't yet)
		ns.PadButtonName(1)
		Say(("setup: gamepad mode %s, watch %s, GamePadEnable %s, stick names start at %s, button names start at %s, "
			.. "button event %s, client %s, chat default %s"):format(
			tostring(ns.IsGamePadOn()), tostring(padWatcher:IsShown()), tostring(GetCVar("GamePadEnable")),
			tostring(ns.padStickBase == 1 and 0 or 1), tostring(ns.padButtonBase == 1 and 0 or 1),
			tostring(ns.padEventOK), ns.isRetail and "retail" or "forever", tostring(ns.DEFAULTS.chatPeekTime)))
		local result = #failed == 0 and ("RESULT: all %d passed"):format(#PHASES)
			or ("RESULT: FAILED " .. table.concat(failed, ", "))
		Say(result)
		return result, #failed == 0
	end
	local function Tick()
		local elapsed = GetTime() - started
		local index = math.floor(elapsed / LENGTH) + 1
		if index > #PHASES then
			PadTestEnd(ns.padTestChat)
			local result, passed = Report()
			ns.PadTestBox("Test done. You can let go.", result .. "  (details in chat; say \"check log\")",
				passed and 0.3 or 1, passed and 1 or 0.35, passed and 0.3 or 0.35)
			local run = ns.padTestRun
			ns.TimedAfter("Frames.lua", 12, function() ns.PadTestBoxHide(run) end)
			return
		end
		if index ~= at then
			at = index
			results[index] = { n = 0, moving = 0, held = 0, manual = 0, auto = 0, flag = 0, cam = 0, sticks = {},
				buttons = {}, presses = {}, raw = {}, cams = {}, chatWrong = 0 }
			Say(PHASES[index].say)
		end
		local r = results[index]
		-- (What the game itself reads, the whole step through: new presses by
		-- our name and the game's own for the same place, unshifted.)
		if C_GamePad and C_GamePad.GetDeviceMappedState then
			local ok, state = pcall(C_GamePad.GetDeviceMappedState, C_GamePad.GetActiveDeviceID
				and C_GamePad.GetActiveDeviceID() or nil)
			if ok and type(state) == "table" then
				for i, down in ipairs(type(state.buttons) == "table" and state.buttons or {}) do
					if down then
						r.buttons[tostring(ButtonName(i))] = true
						if not downBefore[i] and #r.presses < 12 then
							r.presses[#r.presses + 1] = tostring(ButtonName(i))
							local okRaw, raw = pcall(C_GamePad.ButtonIndexToBinding, i)
							r.raw[#r.raw + 1] = okRaw and tostring(raw) or "?"
						end
					end
					downBefore[i] = down or nil
				end
				for i, stick in ipairs(type(state.sticks) == "table" and state.sticks or {}) do
					local name = tostring(ns.PadStickName(i) or i)
					local push = type(stick) == "table" and type(stick.len) == "number" and stick.len or 0
					if push > 0.25 and push > (r.sticks[name] or 0) then r.sticks[name] = push end
				end
			end
		end
		-- (The box: the step the whole time, a get-ready count, then the time left.)
		local into = elapsed - (index - 1) * LENGTH
		if into < LEAD then
			ns.PadTestBox(PHASES[index].say, ("GET READY: recording starts in %d"):format(math.ceil(LEAD - into)), 1, 0.82, 0)
		else
			ns.PadTestBox(PHASES[index].say, ("RECORDING: keep going, %d sec left"):format(math.ceil(LENGTH - into)),
				0.3, 1, 0.3)
		end
		if into < LEAD then
			return
		end
		r.n = r.n + 1
		if ns.playerMoving then r.moving = r.moving + 1 end
		if ns.PadMovementHeld() then r.held = r.held + 1 end
		if ns.MovingManually and ns.MovingManually() then r.manual = r.manual + 1 end
		if ns.IsAutoRunning and ns.IsAutoRunning() then r.auto = r.auto + 1 end
		if ns.autoRunning then r.flag = r.flag + 1 end
		if ns.PadCameraStick and ns.PadCameraStick() then r.cam = r.cam + 1 end
		-- The chat time: the player's own with no camera playing, at most the
		-- default while one of the cameras that shorten it plays.
		local cam = ns.activeCam
		r.cams[tostring(cam)] = (r.cams[tostring(cam)] or 0) + 1
		local expected = PAD_TEST_CHAT
		if cam == "flight" or cam == "walk" or cam == "run" then
			expected = math.min(ns.DEFAULTS.chatPeekTime, PAD_TEST_CHAT)
		elseif cam and CHAT_CAMS[cam] then
			expected = nil -- (a standing-still one: short only past the standing-still delay, not tested here)
		end
		if expected and ns.HoldTime("chatPeekTime") ~= expected then r.chatWrong = r.chatWrong + 1 end
	end
	ns.padTestTicker = ns.TimedTicker("Frames.lua", 0.1, function()
		local ok, err = pcall(Tick)
		if not ok then
			PadTestEnd(ns.padTestChat)
			Say("gamepad test error: " .. tostring(err))
			pcall(ns.PadTestBox, "Test stopped by an error", "say \"check log\"", 1, 0.35, 0.35)
			local run = ns.padTestRun
			ns.TimedAfter("Frames.lua", 12, function() ns.PadTestBoxHide(run) end)
		end
	end)
end
ns.SetOnUpdate(padWatcher, ns.Profiled("Gamepad watch", function()
	CheckPendingPress()
	if not (ns.db and C_GamePad and C_GamePad.GetDeviceMappedState and ns.IsGamePadOn()) then
		padMoveHeld = false
		return
	end
	local ok, state = pcall(C_GamePad.GetDeviceMappedState, C_GamePad.GetActiveDeviceID
		and C_GamePad.GetActiveDeviceID() or nil)
	if not ok or type(state) ~= "table" or type(state.buttons) ~= "table" then
		padMoveHeld = false
		return
	end
	local moving, keepUp = false, false
	local revealed = padRevealUntil > GetTime()
	for index, down in ipairs(state.buttons) do
		local name = (down or padHeld[index]) and ButtonName(index)
		if down and PAD_MOVE[name] then
			moving = true
		end
		if down and not padHeld[index] then
			if name == "PADLSTICK" and ns.OnAutoRunToggle then
				ns.OnAutoRunToggle()
			elseif PAD_ENDS_AUTORUN[name] then
				ns.autoRunning = false
			end
			OnPadButton(name, "read")
		end
		-- Bars up and a button that shows them still held: they stay until it's
		-- let go, then "Stay after a press" runs. Not stick directions: you'd
		-- walk or turn with the bars up the whole way.
		if down and revealed and not name:find("^PAD[LR]STICK%u") and RevealsBars(name) then
			keepUp = true
		end
		padHeld[index] = down or nil
	end
	if keepUp and not Fishing() then
		padRevealUntil = ns.PadRevealEnd()
		ns.framesWake = "gamepad held" -- (the frames' pass at once: Core.lua)
		if ns.WakeTick then ns.WakeTick("gamepad held") end
	end
	padMoveHeld = moving
end))
-- The watch runs only in gamepad mode: hidden otherwise (its button event
-- still comes). Checked at login, as the setting or the gamepad bar
-- changes, and every second in case neither says.
do
local function SyncPadWatcher()
	-- (The gamepad UI switched: the settings that differ by input, and Edit Mode's layout. A compare when not.)
	if ns.OnGamepadUIChecked then ns.OnGamepadUIChecked() end
	if ns.IsGamePadOn() then
		padWatcher:Show()
	elseif padWatcher:IsShown() then
		padWatcher:Hide()
		padMoveHeld, pendingPress = false, nil
		wipe(padHeld)
	end
end
local padModeWatch = ns.TimedFrame("Frames.lua")
padModeWatch:RegisterEvent("PLAYER_LOGIN")
padModeWatch:RegisterEvent("CVAR_UPDATE")
padModeWatch:SetScript("OnEvent", function(_, event, name)
	if event == "PLAYER_LOGIN" then
		local bar = _G.GamepadMainActionBarFrame
		local hooked = false
		if type(bar) == "table" and bar.HookScript then
			ns.TimedHookScript("Frames.lua", bar, "OnShow", SyncPadWatcher)
			ns.TimedHookScript("Frames.lua", bar, "OnHide", SyncPadWatcher)
			hooked = true
		end
		-- (Event audit 2026-12-07: off the clients where the gamepad bar's
		-- own show and hide say it (WoW Forever: IsGamePadOn reads the bar
		-- alone, hooked above). Kept elsewhere, 1 s, one CVar read: no
		-- event: proven by nothing yet. Retail's GamePadEnable goes by
		-- CVAR_UPDATE, not proven to come for every change (a script's
		-- SetCVar), so "in case neither says" stays there; Not known.)
		if not (hooked and not ns.isRetail) then
			ns.TimedTicker("Frames.lua", 1, function() SyncPadWatcher() end)
		end
	elseif not (type(name) == "string" and name:lower() == "gamepadenable") then
		return
	end
	SyncPadWatcher()
end)
end

-- A quest timer running (Classic clients; retail has no quest timer box).
-- Clients without GetQuestTimers go by the box: the game only shows it while
-- a timer runs (the fade only changes its alpha).
local function HasQuestTimer()
	if ns.isRetail then
		return false
	end
	if GetQuestTimers then
		return select("#", GetQuestTimers()) > 0
	end
	local frame = _G.QuestTimerFrame
	return frame ~= nil and ns.Flag(frame:IsShown())
end

-- A quest tracked in the quest tracker (Keep open, Minimap page), or on
-- retail one focused for its waypoint.
function ns.HasTrackedQuest()
	local count = C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()
		or GetNumQuestWatches and GetNumQuestWatches()
	if type(count) == "number" and count > 0 then
		return true
	end
	local superTracked = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
	return type(superTracked) == "number" and superTracked > 0
end

-- A cooldown still recharging in the Cooldown Manager's spell bars (not its
-- buff bars) or Enhanced Cooldown Manager's cooldown bars, longer than the
-- global cooldown. Each icon's spell is asked about first; failing that, the
-- cooldown swipe on it. Looked at a few times a second. The game keeps some
-- of this secret (in fights, and on some clients whether the bars are shown):
-- a secret time counts as ready, a secret "shown" as shown.
local COOLDOWN_VIEWERS = { EssentialCooldownViewer = true, UtilityCooldownViewer = true }
local GCD = 1.6
local cooldownCheckedAt, cooldownRecharging = 0, {} -- (group -> true while one in it is)

local function Secret(...)
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do
		if issecretvalue((select(i, ...))) then return true end
	end
	return false
end

-- Hidden for sure (a secret answer isn't).
local function Hidden(frame)
	local ok, shown = pcall(frame.IsShown, frame)
	return ok and not Secret(shown) and not shown
end

-- The spell an icon shows, if it says.
local ItemSpell
do
local INFO_SPELL_FIELDS = { "overrideSpellID", "spellID" }
-- (The Cooldown Manager's info gives a new table each time, and in a fight
-- GetSpellID is secret, so it was asked for every icon on every pass: its
-- spell is kept by cooldown ID for INFO_HOLD seconds, or till spells or
-- their overrides change.)
local INFO_HOLD = 0.5
local infoSpell, infoAt = {}, {} -- [cooldownID] = spell ID (false: none), when read
local infoForgetter = ns.TimedFrame("Frames.lua")
for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD",
	"COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED", "COOLDOWN_VIEWER_DATA_LOADED" }) do
	pcall(infoForgetter.RegisterEvent, infoForgetter, event)
end
infoForgetter:SetScript("OnEvent", function()
	wipe(infoSpell)
	wipe(infoAt)
end)
local function InfoSpell(cooldownID)
	local now = GetTime()
	local at = infoAt[cooldownID]
	if at and now - at < INFO_HOLD then
		return infoSpell[cooldownID] or nil
	end
	local found = false
	local count = ns.garbageCount
	count.cdmInfo = count.cdmInfo + 1
	if InCombatLockdown() then count.cdmInfoFight = count.cdmInfoFight + 1 end
	local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cooldownID)
	if ok and type(info) == "table" then
		for _, field in ipairs(INFO_SPELL_FIELDS) do
			local id = info[field]
			if type(id) == "number" and not Secret(id) and id > 0 then
				found = id
				break
			end
		end
	end
	infoSpell[cooldownID], infoAt[cooldownID] = found, now
	return found or nil
end
function ItemSpell(item)
	-- (While the game shows a buff of the spell's on its icon, as Read
	-- Leyline's Attuned, the icon's spell ID is the buff's: its cooldown
	-- info says the spell itself.)
	local fromAura = item.wasSetFromAura
	if item.GetSpellID and not (Secret(fromAura) or fromAura == true) then
		local ok, id = pcall(item.GetSpellID, item)
		if ok and not Secret(id) and type(id) == "number" and id > 0 then return id end
	end
	-- (The icon's own info first: the game keeps it on the icon, its override
	-- set by its events (CooldownViewerItemData.lua SetOverrideSpell), so no
	-- new table. The Cooldown Manager's info below makes one each ask: ~3 a
	-- second in a fight, ~2.4 KB/s, run q1d09 2026-12-04. Either field secret:
	-- asked as before. ns.perfOld.itemInfo: as before.)
	if item.GetCooldownInfo and not (ns.perfOld and ns.perfOld.itemInfo) then
		local ok, info = pcall(item.GetCooldownInfo, item)
		if ok and type(info) == "table" then
			local override, base = info.overrideSpellID, info.spellID
			if not (Secret(override) or Secret(base)) then
				if type(override) == "number" and override > 0 then return override end
				if type(base) == "number" and base > 0 then return base end
			end
		end
	end
	-- (Only type() and Secret() on values that may be secret: testing one errors.)
	local cooldownID = item.cooldownID
	if type(cooldownID) == "nil" and item.GetCooldownID then
		local ok, id = pcall(item.GetCooldownID, item)
		if ok then cooldownID = id end
	end
	if type(cooldownID) == "number" and not Secret(cooldownID)
		and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo then
		return InfoSpell(cooldownID)
	end
end
end

-- An icon's Cooldown Manager info (spellID, overrideSpellID, charges...), if it says.
function ns.IconCooldownInfo(icon)
	if type(icon.GetCooldownInfo) == "function" then
		local ok, info = pcall(icon.GetCooldownInfo, icon)
		if ok and type(info) == "table" then return info end
	end
	local cooldownID = icon.cooldownID
	if type(cooldownID) == "number" and not Secret(cooldownID)
		and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo then
		local ok, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cooldownID)
		if ok and type(info) == "table" then return info end
	end
end

-- The spell a spell turned into came from (Tempest: Lightning Bolt), else
-- itself, as the Cooldown Manager's icons say (their spellID under what they
-- show now). Not the game's FindBaseSpellByID: that says Lava Burst's is
-- Primal Strike. The page's settings are kept under it, so a spell keeps its
-- mode while it's turned into another.
do
	local baseOf = {} -- spell shown -> the icon's own spell
	ns.cooldownChargeSpells = {} -- spell ID -> true: the Cooldown Manager says it has charges
	ns.cooldownAuraSpells = {} -- spell ID -> true: it shows an aura that isn't on you (a DoT), it says
	-- (Each icon's info read once per spell it shows: a new table each time.)
	local noted = setmetatable({}, { __mode = "k" }) -- icon -> the spell it was read for
	function ns.ForgetCooldownNotes()
		wipe(noted)
		wipe(ns.cooldownChargeSpells)
		wipe(ns.cooldownAuraSpells)
	end
	function ns.NoteCooldownIcon(icon, id)
		if noted[icon] == id then return end
		noted[icon] = id
		ns.NoteCooldownBase(icon, id)
		ns.NoteCooldownCharges(icon, id)
		ns.NoteCooldownAura(icon, id)
	end
	function ns.NoteCooldownBase(icon, id)
		local info = ns.IconCooldownInfo(icon)
		local base = info and info.spellID
		if type(base) == "number" and not Secret(base) and base > 0 and base ~= id then
			baseOf[id] = base
		end
	end
	function ns.BaseSpell(id)
		return baseOf[id] or id
	end
end

-- A spell's cooldown: start and duration in seconds, or nil if the game won't say.
-- (Asked for every Cooldown Manager icon ten times a second, and the game
-- gives a new table each time: each answer is kept until the game says
-- cooldowns changed, or for a second at most; a fight starting or ending
-- too, as it changes what's secret.)
local SpellCooldown
do
local NOT_KNOWN = false
local keptStart, keptDuration, keptAt, keptName = {}, {}, {}, {}
local function ForgetAll()
	wipe(keptStart)
	wipe(keptDuration)
	wipe(keptAt)
	wipe(keptName)
end
-- The spell's name (any rank's: Forever's icons may show another rank than
-- the one cast), or nil when unreadable.
local function NameOf(id)
	if not (C_Spell and C_Spell.GetSpellName) then return nil end
	local ok, name = pcall(C_Spell.GetSpellName, id)
	if ok and type(name) == "string" and not Secret(name) then return name end
	return nil
end
-- (SPELL_UPDATE_COOLDOWN for one spell forgets only that spell's kept
-- answers, by name: every one forgotten made each icon ask again on the
-- ready pass after each cast, a game table an icon: UpdateReadyOnly 7.6-31
-- KB/s; /perf garbage 2026-12-03. All forgotten as before: no spell (all
-- cooldowns changed), a shared cooldown category, an unreadable name,
-- every other event, and ns.perfOld.cooldownForget. The GCD alone isn't
-- read as a cooldown (Recharging), so the other spells' GCD needs no forget.)
local function Forget(_, event, spellID, baseSpellID, category)
	if event ~= "SPELL_UPDATE_COOLDOWN" or type(spellID) ~= "number" or category ~= nil
		or (ns.perfOld and ns.perfOld.cooldownForget) then
		ForgetAll()
		return
	end
	local name = NameOf(spellID)
	if not name then
		ForgetAll()
		return
	end
	keptAt[spellID], keptAt[baseSpellID or spellID] = nil, nil
	for id, keptAs in pairs(keptName) do
		if keptAs == name then keptAt[id] = nil end
	end
end
local forgetter = ns.TimedFrame("Frames.lua")
for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE" }) do
	pcall(forgetter.RegisterEvent, forgetter, event)
end
forgetter:SetScript("OnEvent", Forget)
ns.cooldownKept = { Forget = Forget, at = keptAt, name = keptName } -- (the offline check's handle)
local function AskCooldown(id)
	local ok, start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local info
		local count = ns.garbageCount
		-- (Not asked when the game says its answer would be secret: a plain
		-- yes/no, no table. 3.6 of 4.3 asks a second came back secret in a
		-- fight, a table each that said nothing, run q1d09 2026-12-04.
		-- ns.perfOld.cooldownSecretAsk: asked anyway.)
		local Should = C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret
		if Should and not (ns.perfOld and ns.perfOld.cooldownSecretAsk) then
			local okSecret, secret = pcall(Should, id)
			if okSecret and not Secret(secret) and secret == true then
				count.spellCooldownSkipped = count.spellCooldownSkipped + 1
				return nil
			end
		end
		count.spellCooldown = count.spellCooldown + 1
		ok, info = pcall(C_Spell.GetSpellCooldown, id)
		if ok and type(info) == "table" then
			start, duration = info.startTime, info.duration
			if Secret(start, duration) then count.spellCooldownSecret = count.spellCooldownSecret + 1 end
		end
	elseif GetSpellCooldown then
		ok, start, duration = pcall(GetSpellCooldown, id)
	end
	if not ok or Secret(start, duration) or type(start) ~= "number" or type(duration) ~= "number" then
		return nil
	end
	return start, duration
end
ns.cooldownKept.Ask = AskCooldown -- (the offline check's handle)
function SpellCooldown(id)
	local now = GetTime()
	local at = keptAt[id]
	if at and now - at < 1 then
		local start = keptStart[id]
		if start == NOT_KNOWN then
			return nil
		end
		return start, keptDuration[id]
	end
	local start, duration = AskCooldown(id)
	keptAt[id], keptStart[id], keptDuration[id] = now, start or NOT_KNOWN, duration
	if keptName[id] == nil then keptName[id] = NameOf(id) or false end
	return start, duration
end
end

-- A cooldown swipe's start and duration, in seconds, or nil.
local function SwipeTimes(cooldown)
	if not cooldown.GetCooldownTimes then return nil end
	local ok, start, duration = pcall(cooldown.GetCooldownTimes, cooldown)
	if not ok or Secret(start, duration) or type(start) ~= "number" or type(duration) ~= "number" then
		return nil
	end
	return start / 1000, duration / 1000
end

-- Calls visit(frame, kind) for each icon ("item", one with a spell) and each
-- cooldown swipe ("swipe") under frame (all: hidden ones too).
-- (Looked through several times a second: each walk's list of children is
-- kept and reused, one for each walk running inside another, not made anew.)
local EachCooldownPart
do
local childLists, walking = {}, 0
local FillChildren = ns.FillChildren
function EachCooldownPart(frame, depth, visit, all)
	walking = walking + 1
	local list = childLists[walking]
	if not list then
		list = {}
		childLists[walking] = list
	end
	for i = 1, FillChildren(list, frame:GetChildren()) do
		local child = list[i]
		if all or not Hidden(child) then
			local isCooldown = child.GetObjectType and child:GetObjectType() == "Cooldown"
			if isCooldown then
				visit(child, "swipe")
			elseif child.GetSpellID or child.GetCooldownID or type(child.cooldownID) ~= "nil" then
				visit(child, "item")
			end
			if not isCooldown and depth > 0 then
				EachCooldownPart(child, depth - 1, visit, all)
			end
		end
	end
	-- (A visit that errored leaves this a step high: the next walks just use
	-- lists further in.)
	walking = walking - 1
end
end

local function Recharging(start, duration, now)
	return duration > GCD and start + duration > now
end

-- The Cooldown Manager frames to look in.
local function EachCooldownFrame(visit)
	for _, entry in ipairs(ns.managed) do
		local frame = entry.frame
		if COOLDOWN_VIEWERS[entry.name] or (entry.group == "addon:fecm" and frame.kind == "cooldown") then
			visit(entry, frame)
		end
	end
end

-- Whether a cooldown in a bar is recharging: group "essential" (with
-- Enhanced Cooldown Manager's bars) or "utility".
local function AnyCooldownRecharging(now, group)
	-- (A recharge found: the frames' pass again as it ends, Core.lua's
	-- ns.WakeFramesAt, then looked at afresh: another may still recharge.)
	if now - cooldownCheckedAt < 0.25 then
		if cooldownRecharging[group] then tickTables.WakeAt(tickTables.cooldownEnds[group], "end: cooldown") end
		return cooldownRecharging[group] or false
	end
	cooldownCheckedAt = now
	wipe(cooldownRecharging)
	EachCooldownFrame(function(entry, frame)
		local bar = ns.COOLDOWN_BAR_GROUPS[entry.name] or "essential"
		if cooldownRecharging[bar] or Hidden(frame) then return end
		local found = false
		EachCooldownPart(frame, 3, function(part, kind)
			if found then return end
			local start, duration
			if kind == "item" then
				local id = ItemSpell(part)
				if id then start, duration = SpellCooldown(id) end
			else
				start, duration = SwipeTimes(part)
				if start and ns.SwipeIsBuff(part, duration) then start = nil end
			end
			if start and Recharging(start, duration, now) then
				found = true
				tickTables.cooldownEnds[bar] = start + duration + 0.05
			end
		end)
		cooldownRecharging[bar] = found or nil
	end)
	if cooldownRecharging[group] then tickTables.WakeAt(tickTables.cooldownEnds[group], "end: cooldown") end
	return cooldownRecharging[group] or false
end

-- The Cooldown Manager page's "Only when ready in combat" spells
-- (db.cooldownReadyOnly: spell ID -> true): out of fights (unless its Out of
-- fights is ticked, db.cooldownReadyAnyTime), and in fights while it's
-- recharging, a spell's icon fades out, the rest of its bar as
-- usual (the icon's place stays: it leaves a gap). It comes back once it's
-- ready, or with Show early (db.cooldownEarlyOn[spell ID]) a little before:
-- db.cooldownReadyEarly[spell ID] seconds, or by default READY_EARLY of its
-- cooldown. Recharging: its swipe
-- says so, when the game lets it be read; in fights WoW Forever keeps it
-- secret, so then it goes by when you last cast the spell and how long its
-- cooldown is. Not knowing (say, cast before a reload), it shows.
-- The page's "While recharging" spells (db.cooldownRechargeOnly) are the
-- other way round, in fights or not: shown while recharging, faded once
-- ready. Not knowing, those stay faded (most likely it's ready).
-- (Sec: quicker than the CineMode fades, it's a cue. Coming back eases in;
-- going, as it's cast, it's out of the way at once.)
local READY_FADE_IN, READY_FADE_OUT = 0.5, 0.25
ns.READY_EARLY = 0.15 -- (of its cooldown)
local lastCastOf = {} -- spell ID -> when you last cast it
local cooldownLength = {} -- spell ID -> its cooldown (sec), last read off its swipe
local iconSpell = setmetatable({}, { __mode = "k" }) -- icon -> its spell, last read (for when it's secret)
local readyTargets = {} -- icon -> 0 or 1, for the ticked spells' icons
local readyAlpha = {} -- icon -> its alpha, while not full
local readyCheckedAt = 0

do
	-- (Your last few casts, and when an item last went on cooldown, for
	-- /cine debug cooldowns: which spell ID an item's use comes as, if any.)
	ns.recentCasts = {} -- { id = spell ID or "secret", at = time }, newest last
	ns.itemCooldownAt = nil
	-- Casts that come as another spell than the Cooldown Manager's icon: a
	-- mana gem's use is Replenish Mana (5405 for a Mana Agate; the bigger
	-- gems' have other IDs but the same name), its icon Mana Gems (1318827).
	-- (Tested: /cine debug cooldowns' last casts, 2026-11-14.)
	local CAST_ALIASES = { [5405] = 1318827 }
	ns.CAST_ALIAS_TARGETS = { [1318827] = true }
	local aliasByName = {} -- the game's name of each alias, once it says -> its icon's spell
	local function AliasOf(id)
		if CAST_ALIASES[id] then return CAST_ALIASES[id] end
		local GetName = C_Spell and C_Spell.GetSpellName or _G.GetSpellInfo
		if not GetName then return nil end
		for from, to in pairs(CAST_ALIASES) do
			local name = GetName(from)
			if type(name) == "string" and not Secret(name) then aliasByName[name] = to end
		end
		local name = GetName(id)
		return type(name) == "string" and not Secret(name) and aliasByName[name] or nil
	end
	local castWatcher = ns.TimedFrame("Frames.lua")
	castWatcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	pcall(castWatcher.RegisterEvent, castWatcher, "BAG_UPDATE_COOLDOWN")
	castWatcher:SetScript("OnEvent", function(_, event, _, _, spellID)
		if event == "BAG_UPDATE_COOLDOWN" then
			ns.itemCooldownAt = GetTime()
			return
		end
		local recent = ns.recentCasts
		recent[#recent + 1] = { id = Secret(spellID) and "secret" or spellID, at = GetTime() }
		if #recent > 12 then table.remove(recent, 1) end
		if not Secret(spellID) and type(spellID) == "number" then
			lastCastOf[spellID] = GetTime()
			local alias = AliasOf(spellID)
			if alias then lastCastOf[alias] = GetTime() end
		end
	end)
end

-- The page's "When it procs" spells (db.cooldownProcOnly): shown only while
-- the game glows the spell (a proc up, like an instant Lightning Bolt), in
-- fights or not. The glow's events say which spell; failing that the game is
-- asked, then the icon's own glow frame. Not knowing: faded.
do
	local glowing = {} -- spell ID -> true while its glow is up
	local glowWatcher = ns.TimedFrame("Frames.lua")
	glowWatcher:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
	glowWatcher:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
	glowWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	glowWatcher:SetScript("OnEvent", function(_, event, spellID)
		if event == "PLAYER_ENTERING_WORLD" then
			wipe(glowing)
		elseif not Secret(spellID) and type(spellID) == "number" then
			glowing[spellID] = event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or nil
		end
	end)

	local IsOverlayed = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed)
		or _G.IsSpellOverlayed
	-- (Its glow may come under what it's turned into or its base: Tempest's Lightning Bolt.)
	local function Glows(id)
		if glowing[id] then return true end
		if IsOverlayed then
			local ok, on = pcall(IsOverlayed, id)
			if ok and not Secret(on) and on then return true end
		end
		return false
	end
	function ns.SpellGlowing(id, icon)
		if Glows(id) then return true end
		local base = ns.BaseSpell(id)
		if base ~= id and Glows(base) then return true end
		local alert = icon and icon.SpellActivationAlert
		if type(alert) == "table" and alert.IsShown then
			local ok, shown = pcall(alert.IsShown, alert)
			if ok and not Secret(shown) and shown then return true end
		end
		return false
	end
end

function ns.CooldownLength(id)
	if cooldownLength[id] then
		return cooldownLength[id]
	end
	if GetSpellBaseCooldown then
		local ok, ms = pcall(GetSpellBaseCooldown, id)
		if ok and not Secret(ms) and type(ms) == "number" and ms > 0 then
			return ms / 1000
		end
	end
end

local CooldownLength = ns.CooldownLength

-- The page's groups (each bar of the Cooldown Manager) and what a spell in
-- one does when it hasn't been set on its own: the group's settings
-- (db.cooldownGroupDefaults[group]), else these.
ns.COOLDOWN_GROUP_MODES = { utility = "recharge" }
-- The bars whose spells with no cooldown go by Smart set (ns.SmartCooldownMode)
-- until their group's mode is set.
ns.COOLDOWN_SMART_GROUPS = { essential = true, utility = true }
ns.COOLDOWN_BAR_GROUPS = { EssentialCooldownViewer = "essential", UtilityCooldownViewer = "utility" }
-- Its tracked buffs and bars: groups of their own, with modes of their own
-- (ns.CooldownBuffMode), and not counted for recharging.
ns.COOLDOWN_BUFF_GROUPS = { BuffIconCooldownViewer = "buffs", BuffBarCooldownViewer = "bars" }

-- Whether any of the game's Cooldown Manager bars is up: none with the game's
-- Cooldown Manager switched off (or its bars hidden in Edit Mode), and then
-- the page's ticks and flashes have no icons to go over. (A secret answer
-- counts as up.)
do
	local CDM_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
		"BuffBarCooldownViewer" }
	function ns.CooldownViewersShown()
		for _, name in ipairs(CDM_VIEWERS) do
			local viewer = _G[name]
			if viewer and viewer.IsShown then
				local ok, shown = pcall(viewer.IsShown, viewer)
				if not ok or (issecretvalue and issecretvalue(shown)) or shown then return true end
			end
		end
		return false
	end
end
-- (The Mouseover groups' cooldown bar rows, and whose Stay up while
-- recharging brings each up.)
ns.COOLDOWN_MEMBER_BAR = { cooldowns = "essential", ["addon:fecm"] = "essential", cooldownsutility = "utility" }
-- The bars with Close the gaps on until it's set (below: CenterCooldownIcons).
ns.COOLDOWN_GROUP_CENTER = { essential = true, utility = true, buffs = true }
-- The bars Close the gaps can center: the two spell bars and the tracked
-- buffs (whose inactive buffs the game hides, leaving their places empty).
ns.COOLDOWN_CENTER_BARS = { EssentialCooldownViewer = "essential", UtilityCooldownViewer = "utility",
	BuffIconCooldownViewer = "buffs" }

-- Whether a bar's Close the gaps is on. (Off with its tab or the page off,
-- but for the page's own read, own false: Audit 2026-11-25, the bars' Layout
-- hooks centered them again after the switch let them go.)
function ns.CooldownGroupCentered(group, own)
	if own ~= false and ns.CdmTabOff(group) then return false end -- Audit 2026-11-25
	local set = ns.db.cooldownGroupDefaults[group]
	if set and set.center ~= nil then return set.center end
	return ns.COOLDOWN_GROUP_CENTER[group] or false
end

-- Each of these asks the row's cell for the place group in use first
-- (CooldownRules.lua: the first group that fits where you are now), a
-- spell's or buff's then its bar's cell, then its own mode (the page's
-- Otherwise column), then its bar's. own false: the Otherwise alone, as the
-- page's Otherwise column shows it, no cells.

-- A group's mode, and its Resources and Show early seconds (nil: the default share).
function ns.CooldownGroupSettings(group, own)
	local set = ns.db.cooldownGroupDefaults[group] or NO_DEFAULTS
	local ruled = own ~= false and ns.CooldownRuleMode("group", group)
	if ruled then return ruled, set.power, set.early, set.anyTime end
	-- (The built-in mode stands aside for an addon placing the icons itself,
	-- EllesmereUI: a faded icon left an empty slot in its bar.)
	local builtIn = not set.mode and not ns.FeatureYieldedTo("cooldownDefaults") and ns.COOLDOWN_GROUP_MODES[group]
	return set.mode or builtIn or "always", set.power, set.early, set.anyTime
end

-- A spell's mode ("always", "ready", "recharge", "proc", "missing": while its
-- aura is off, a DoT off your target, "never"), whether it's its
-- own (else its group's), and for "ready" its Resources, Show early on,
-- seconds (nil: the default share) and Out of fights (shown when ready out of
-- fights too, not faded). Set under what it's turned into (from
-- before settings went by the base) or its base.
-- The Cooldown Manager page's bar tabs, each a container (2026-11-17): off,
-- Cinematic leaves that bar's spells shown (no mode of ours).
ns.CDM_TABS = {}
for _, group in ipairs({ "essential", "utility", "buffs", "bars", "other", "otherbuffs" }) do
	ns.CDM_TABS[group] = "tabOn:Cooldown Manager:" .. group
	ns.DEFAULTS[ns.CDM_TABS[group]] = true
	ns.SetPageMaster({ ns.CDM_TABS[group] }, "handleCooldowns")
end
ns.SetPageMaster({ "cooldownFlash" }, "handleCooldowns") -- (its Flash switch: under the page's)
-- (On ns: this file's main chunk is at Lua's 200 locals.)
function ns.CdmTabOff(group)
	local key = group and ns.CDM_TABS[group]
	return key ~= nil and not ns.PageOn(key)
end
function ns.CooldownSpellMode(id, group, own)
	-- (Not for the page's own read (own false): with the tab off it showed and
	-- copied Always for every Otherwise. Audit, 2026-11-22.)
	if own ~= false and ns.CdmTabOff(group) then return "always", false end
	local db = ns.db
	-- (A cell of its own for the group in use: When ready with its own When
	-- ready parts if it has them, else its bar's. None: its bar's cell for it,
	-- before its own Otherwise, as the page's grid shows it.)
	local ruled = own ~= false and ns.CooldownRuleMode("spell", id)
	local barCell = not ruled and own ~= false and ns.CooldownRuleMode("group", group or "other")
	if ruled or barCell then
		-- (When ready parts: the spell's own if it has any (the grid's choice
		-- strip sets them), else its bar's.)
		local partsKey = ns.CooldownOwnReadyKey and ns.CooldownOwnReadyKey(id)
		if partsKey then
			return ruled or barCell, ruled and true or false, db.cooldownNeedsPower[partsKey],
				db.cooldownEarlyOn[partsKey], db.cooldownReadyEarly[partsKey], db.cooldownReadyAnyTime[partsKey]
		end
		local set = db.cooldownGroupDefaults[group or "other"] or NO_DEFAULTS
		return ruled or barCell, ruled and true or false, set.power, true, set.early, set.anyTime
	end
	if not (db.cooldownReadyOnly[id] or db.cooldownRechargeOnly[id] or db.cooldownProcOnly[id]
		or db.cooldownMissingOnly[id] or db.cooldownAlwaysShow[id] or db.cooldownNeverShow[id]) then
		id = ns.BaseSpell(id)
	end
	if db.cooldownReadyOnly[id] then
		return "ready", true, db.cooldownNeedsPower[id], db.cooldownEarlyOn[id], db.cooldownReadyEarly[id],
			db.cooldownReadyAnyTime[id]
	elseif db.cooldownRechargeOnly[id] then
		return "recharge", true
	elseif db.cooldownProcOnly[id] then
		return "proc", true
	elseif db.cooldownMissingOnly[id] then
		return "missing", true
	elseif db.cooldownAlwaysShow[id] then
		return "always", true
	elseif db.cooldownNeverShow[id] then
		return "never", true
	end
	local set = db.cooldownGroupDefaults[group or "other"]
	-- (Its group's mode not set: the Smart set pick, if it has one and Smart
	-- set's ticked, and no addon places the icons itself: see CooldownGroupSettings.)
	if db.cooldownSmartDefaults and not (set and set.mode) and ns.COOLDOWN_SMART_GROUPS[group]
		and not ns.FeatureYieldedTo("cooldownDefaults") then
		local pick = ns.SmartCooldownMode(id)
		if pick == "power" then
			return "ready", false, true, true, set and set.early, set and set.anyTime
		elseif pick == "proc" then
			return "proc", false
		end
	end
	local mode, power, early, anyTime = ns.CooldownGroupSettings(group or "other", false)
	return mode, false, power, true, early, anyTime
end

-- A tracked buff's or bar's mode ("always", "combat": in fights, "quiet":
-- out of fights, "missing" / "missingeach": UI/CooldownMissing.lua, "hidden"), and whether it's its own (db.cooldownBuffMode,
-- by spell ID), else its group's. Each goes by whether you're in a fight
-- only: the game keeps your buffs secret in fights.
function ns.CooldownBuffMode(id, group, ownOnly)
	if ownOnly ~= false and ns.CdmTabOff(group) then return "always", false end
	-- (In a group of buffs that count as one: its lead's settings, UI/CooldownMissing.lua.)
	if ns.CooldownBuffKey then id = ns.CooldownBuffKey(id) end
	local ruled = ownOnly ~= false and ns.CooldownRuleMode("buff", id)
	if ruled then return ruled, true end
	-- (Its bar's cell for the group in use, before its own Otherwise.)
	local barCell = ownOnly ~= false and ns.CooldownRuleMode("group", group or "buffs")
	if barCell then return barCell, false end
	local own = ns.db.cooldownBuffMode[id] or ns.db.cooldownBuffMode[ns.BaseSpell(id)]
	if own then return own, true end
	return (ns.CooldownGroupSettings(group or "buffs", ownOnly)), false
end

-- The bars whose Flash is on with Smart set ticked, until their group's Flash is set.
ns.COOLDOWN_SMART_FLASH = { utility = true }

-- Whether a group's Flash is on: set (true or false), else Smart set's pick.
function ns.CooldownGroupFlash(group)
	local set = ns.db.cooldownGroupDefaults[group or "other"]
	if set and set.flash ~= nil then return set.flash end
	return (ns.db.cooldownSmartDefaults and ns.COOLDOWN_SMART_FLASH[group]) or false
end

-- Whether a spell's icon flashes as its cooldown ends (the page's Flash):
-- set on its own (db.cooldownFlashReady, true or false), else its group's.
function ns.CooldownSpellFlash(id, group)
	local own = ns.db.cooldownFlashReady
	local value = own[id]
	if value == nil then value = own[ns.BaseSpell(id)] end
	if value ~= nil then return value end
	return ns.CooldownGroupFlash(group)
end

-- Whether a tracked buff's or bar's icon shows in a mode. icon: for Missing,
-- shown while its buff is off you (UI/CooldownMissing.lua); no icon, shown.
function ns.CooldownBuffShows(mode, inCombat, icon)
	if mode == "hidden" then return false end
	if mode == "missing" or mode == "missingeach" then
		return not icon or not ns.CooldownMissingShows or ns.CooldownMissingShows(icon, mode)
	end
	if mode == "combat" then return inCombat end
	if mode == "quiet" then return not inCombat end
	return true
end

-- How long before a spell's icon is ready it comes back (sec), or nil until its cooldown's known.
local function ReadyEarly(earlyOn, seconds, length)
	if not earlyOn then
		return 0 -- (Show early unticked: back once it's ready)
	end
	return seconds or (length and length * ns.READY_EARLY)
end

-- How long until an icon's spell is ready (sec, 0 when it is), and its
-- cooldown; nil when it can't tell.
local IconTimeLeft
do
-- (The first swipe's times, found by one function made once.)
local swipeStart, swipeDuration
local function FirstSwipe(part, kind)
	if kind == "swipe" and not swipeStart then
		swipeStart, swipeDuration = SwipeTimes(part)
	end
end
-- (A swipe longer than the spell's own cooldown is a buff's: the Cooldown
-- Manager draws one on the icon while it's up, as Read Leyline's hour of
-- Attuned over its 2 minutes. That's no cooldown: not read, nor kept as its length.)
local SWIPE_SLACK = 1.5 -- (sec)
local function BuffSwipe(id, duration)
	if not GetSpellBaseCooldown then return false end
	local ok, ms = pcall(GetSpellBaseCooldown, id)
	if not ok or Secret(ms) or type(ms) ~= "number" or ms <= 0 then return false end
	return duration > ms / 1000 + SWIPE_SLACK
end
-- Whether a swipe is its icon's buff, not its cooldown (Stay up while
-- recharging looks at every swipe in a bar).
function ns.SwipeIsBuff(swipe, duration)
	local icon = swipe.GetParent and swipe:GetParent()
	local id = icon and ItemSpell(icon)
	return id and BuffSwipe(id, duration) or false
end
function IconTimeLeft(icon, id, now)
	local start, duration = SpellCooldown(id)
	if not start then
		swipeStart, swipeDuration = nil, nil
		EachCooldownPart(icon, 1, FirstSwipe)
		start, duration = swipeStart, swipeDuration
		if start and BuffSwipe(id, duration) then
			start, duration = nil, nil
		end
	end
	if start then
		if not Recharging(start, duration, now) then
			-- (A mana gem's icon spell says ready while the gem's cooldown runs:
			-- that's on the item. Its last use says.)
			local cast, length = lastCastOf[id], CooldownLength(id)
			if ns.CAST_ALIAS_TARGETS[id] and cast and length and cast + length > now then
				return cast + length - now, length
			end
			return 0, CooldownLength(id)
		end
		cooldownLength[id] = duration
		return start + duration - now, duration
	end
	local cast, length = lastCastOf[id], CooldownLength(id)
	if cast and length then
		return math.max(0, cast + length - now), length
	end
	return nil
end
end

-- A spell's costs, as the game lists them, or nil. (In fights the "usable"
-- check below is secret, so these are asked for every icon ten times a
-- second, a new table of tables each time: kept for a second, or until your
-- spells, form or talents change.)
do
	local keptCosts, keptAt = {}, {}
	local forgetter = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TALENT_UPDATE",
		"PLAYER_ENTERING_WORLD" }) do
		pcall(forgetter.RegisterEvent, forgetter, event)
	end
	forgetter:SetScript("OnEvent", function()
		wipe(keptCosts)
		wipe(keptAt)
	end)
	function ns.SpellCosts(id)
		local now = GetTime()
		if keptAt[id] and now - keptAt[id] < 1 then
			return keptCosts[id] or nil
		end
		local GetCosts = (C_Spell and C_Spell.GetSpellPowerCost) or _G.GetSpellPowerCost
		local ok, costs = false, nil
		if GetCosts then
			ok, costs = pcall(GetCosts, id)
		end
		costs = ok and type(costs) == "table" and costs or nil
		keptCosts[id], keptAt[id] = costs or false, now
		return costs
	end
end

-- Whether you have the resources to cast a spell (mana, Maelstrom...): the
-- game's "usable" check first, else its costs against your power. True when
-- the game won't say.
function ns.SpellHasPower(id)
	local IsUsable = (C_Spell and C_Spell.IsSpellUsable) or _G.IsUsableSpell
	if IsUsable then
		local ok, usable, noPower = pcall(IsUsable, id)
		if ok and not Secret(usable, noPower) then
			return not noPower
		end
	end
	local costs = ns.SpellCosts(id)
	if not costs then return true end
	for _, cost in ipairs(costs) do
		-- (type() only on what may be secret: testing one errors.)
		local need, kind = cost.minCost, cost.type
		if type(need) == "nil" then need = cost.cost end
		local have = type(kind) == "number" and not Secret(kind) and UnitPower("player", kind)
		if type(need) == "number" and type(have) == "number" and not Secret(need, have) and have < need then
			return false
		end
	end
	return true
end

-- The Cooldown Manager page's Smart set: what a spell with no cooldown is
-- best as. "power" (When ready with Resources) when it costs a resource you
-- build up, like Maelstrom; "proc" when it costs nothing or only one that's
-- always there (mana, rage, energy, focus: an instant Lightning Bolt). nil
-- for a spell with a cooldown or charges (even one that recharges), or when the game won't say.
-- It's also what those spells are by default (ns.CooldownSpellMode), until
-- you set their group's mode.
do
	local EVERYDAY_POWER = {}
	for _, name in ipairs({ "Mana", "Rage", "Energy", "Focus" }) do
		local number = Enum and Enum.PowerType and Enum.PowerType[name]
		if number then EVERYDAY_POWER[number] = true end
	end

	-- (Its pick, and whether the game said for sure: a secret answer isn't kept.)
	local function Pick(id)
		-- (The Cooldown Manager says it has charges: Lava Burst at full charges
		-- shows no recharge.)
		if ns.cooldownChargeSpells[id] then return nil, true end
		-- (A DoT: its icon shows its time on the target, left to its group.)
		if ns.cooldownAuraSpells[id] then return nil, true end
		-- (A totem: its icon shows the totem's time, as a DoT's. Learned the
		-- first time it's put down: a shaman's Searing Totem, no cooldown and
		-- mana, was When it procs and never showed, 2026-11-23.)
		if ns.IsTotemSpell(id) then return nil, true end
		local ok, base = pcall(GetSpellBaseCooldown or error, id)
		if not ok or Secret(base) then return nil, false end
		if type(base) ~= "number" or base > 0 then return nil, true end
		if C_Spell and C_Spell.GetSpellCharges then
			local okCharges, charges = pcall(C_Spell.GetSpellCharges, id)
			if not okCharges or Secret(charges) then return nil, false end
			-- (A spell with charges has its cooldown there, not in its base
			-- cooldown: Lava Burst. One charge and no recharge is no cooldown:
			-- Elemental Blast says 1/1.)
			if type(charges) == "table" then
				local most, recharge = charges.maxCharges, charges.cooldownDuration
				if Secret(most, recharge) then return nil, false end
				if type(most) ~= "number" or most > 1 then return nil, true end
				if type(recharge) == "number" and recharge > 0 then return nil, true end
			end
		end
		local GetCosts = (C_Spell and C_Spell.GetSpellPowerCost) or _G.GetSpellPowerCost
		if not GetCosts then return nil, true end
		local okCosts, costs = pcall(GetCosts, id)
		if not okCosts or Secret(costs) then return nil, false end
		for _, cost in ipairs(type(costs) == "table" and costs or {}) do
			local kind, need = cost.type, cost.minCost
			if type(need) == "nil" then need = cost.cost end
			if Secret(kind, need) then return nil, false end
			if type(kind) == "number" and not EVERYDAY_POWER[kind] and type(need) == "number" and need > 0 then
				return "power", true
			end
		end
		return "proc", true
	end

	-- (Asked a few times a second for each icon: kept until your spells or talents change.)
	local picks = {} -- spell ID -> its pick, or false for none
	local watcher = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
		"PLAYER_SPECIALIZATION_CHANGED" }) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	watcher:SetScript("OnEvent", function()
		wipe(picks)
		ns.ForgetCooldownNotes()
	end)

	-- Totems: no spell says it is one till it's down (the game's own Cooldown
	-- Manager finds them the same way: PLAYER_TOTEM_UPDATE, GetTotemInfo). Kept
	-- by character (CinematicCharDB.cooldownTotemSpells), so once is enough.
	function ns.IsTotemSpell(id)
		local known = CinematicCharDB and CinematicCharDB.cooldownTotemSpells
		return type(id) == "number" and type(known) == "table" and known[id] == true
	end
	function ns.NoteTotemSlot(slot)
		if not GetTotemInfo then return end
		local ok, _, _, _, _, _, _, spellID = pcall(GetTotemInfo, slot)
		if not ok or Secret(spellID) or type(spellID) ~= "number" or spellID <= 0 then return end
		CinematicCharDB = CinematicCharDB or {}
		local known = CinematicCharDB.cooldownTotemSpells or {}
		CinematicCharDB.cooldownTotemSpells = known
		local base = ns.BaseSpell and ns.BaseSpell(spellID) or spellID
		if known[spellID] and known[base] then return end
		known[spellID], known[base] = true, true
		wipe(picks)
	end
	local totems = ns.TimedFrame("Frames.lua")
	pcall(totems.RegisterEvent, totems, "PLAYER_TOTEM_UPDATE")
	pcall(totems.RegisterEvent, totems, "PLAYER_ENTERING_WORLD") -- (ones already down at a /reload)
	totems:SetScript("OnEvent", function(_, event, slot)
		if event == "PLAYER_TOTEM_UPDATE" then return ns.NoteTotemSlot(slot) end
		for each = 1, (MAX_TOTEMS or 4) do ns.NoteTotemSlot(each) end
	end)

	function ns.SmartCooldownMode(id)
		if picks[id] ~= nil then return picks[id] or nil end
		local pick, sure = Pick(id)
		if sure then picks[id] = pick or false end
		return pick
	end

	-- Notes an icon's spell has charges, if the Cooldown Manager says (its
	-- cooldown info's charges); its pick is made again.
	function ns.NoteCooldownCharges(icon, id)
		if ns.cooldownChargeSpells[id] then return end
		local info = ns.IconCooldownInfo(icon)
		local charges = info and info.charges
		if Secret(charges) or charges ~= true then return end
		ns.cooldownChargeSpells[id] = true
		ns.cooldownChargeSpells[ns.BaseSpell(id)] = true
		for _, field in ipairs({ "spellID", "overrideSpellID" }) do
			local other = info[field]
			if type(other) == "number" and not Secret(other) then ns.cooldownChargeSpells[other] = true end
		end
		wipe(picks)
	end

	-- Notes an icon's spell puts an aura somewhere other than on you (a DoT
	-- on the target), if the Cooldown Manager says (its cooldown info's
	-- hasAura, and not selfAura): its icon shows the DoT's time, so Smart set
	-- leaves it to its group (Always), not When it procs (2026-11-19: a
	-- warlock's Corruption, Bane of Agony and Curses hidden). Secret: unknown.
	function ns.NoteCooldownAura(icon, id)
		if ns.cooldownAuraSpells[id] then return end
		local info = ns.IconCooldownInfo(icon)
		if type(info) ~= "table" then return end
		local hasAura, selfAura = info.hasAura, info.selfAura
		if Secret(hasAura, selfAura) or hasAura ~= true or selfAura == true then return end
		ns.cooldownAuraSpells[id] = true
		ns.cooldownAuraSpells[ns.BaseSpell(id)] = true
		for _, field in ipairs({ "spellID", "overrideSpellID" }) do
			local other = info[field]
			if type(other) == "number" and not Secret(other) then ns.cooldownAuraSpells[other] = true end
		end
		wipe(picks)
	end

	-- Smart set's reasons for a spell, for /cine debug cooldowns.
	function ns.ReportSmartPick(id)
		local function Show(value)
			if Secret(value) then return "secret" end
			return tostring(value)
		end
		local ok, base = pcall(GetSpellBaseCooldown or error, id)
		local charges = "none"
		if C_Spell and C_Spell.GetSpellCharges then
			local okCharges, info = pcall(C_Spell.GetSpellCharges, id)
			if okCharges and type(info) == "table" then
				charges = ("%s/%s recharge %s"):format(Show(info.currentCharges), Show(info.maxCharges),
					Show(info.cooldownDuration))
			end
		end
		print(("    smart set: %s (base cooldown %s, charges %s, manager says charges %s, DoT %s, totem %s)"):format(
			tostring(Pick(id)), ok and Show(base) or "?", charges, tostring(ns.cooldownChargeSpells[id] or false),
			tostring(ns.cooldownAuraSpells[id] or false), tostring(ns.IsTotemSpell(id))))
	end
end

-- Whether a When ready spell's icon shows: in fights, once it's nearly ready
-- (or when it can't tell), and with Resources ticked once you can pay for it.
local function IconShows(icon, id, now, power, earlyOn, seconds)
	local left, length = IconTimeLeft(icon, id, now)
	local early = left ~= nil and (ReadyEarly(earlyOn, seconds, length) or 0)
	-- (The soonest time an icon comes up, and whether one can't be told:
	-- UpdateReadyOnly asks the tick for its next look then. A cooldown's
	-- end has no event (below, the flash's comment); power neither.)
	local pace = ns.readyPace
	if (left == nil and pace.fight) or power then pace.poll = true end
	if left ~= nil and left > early then
		local at = now + left - early
		if pace.nextAt == nil or at < pace.nextAt then pace.nextAt = at end
		return false
	end
	return not power or ns.SpellHasPower(id)
end

-- Calls visit(icon, spell, bar) for each icon in the Cooldown Manager's spell
-- bars and its tracked buffs and bars (bar: the viewer's name). all: hidden
-- ones too (a buff that isn't up), for its page: the viewer's own icons in
-- use when it says, else every icon in it.
local EachCooldownIcon
do
-- (One Item function made once, not one for each bar on every pass: the walk
-- under way's visit and bar, kept aside while another walk runs inside it.)
local visiting, visitingBar
local function Item(part, kind)
	if kind == "item" then
		local id = ItemSpell(part)
		if id then
			iconSpell[part] = id
		end
		id = id or iconSpell[part]
		if id then
			ns.NoteCooldownIcon(part, id)
			visiting(part, id, visitingBar)
		end
	end
end
-- (The frames resting, ns.FramesPassWanted: every frame let go, ns.managed
-- empty. The bars are then taken by name, in the scan's order, while their
-- section is handled: the Cooldown Manager's own looks (When ready, Flash,
-- the ring, ticks...) don't rest with the frames' fades. Release review
-- 2026-12-03: every row Always stopped them all.)
local RESTING_BARS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer",
	"BuffBarCooldownViewer" }
local restingEntries = {}
local function CooldownEntries()
	if not ns.framesResting then return ns.managed end
	local n = 0
	if GroupHandled("cooldowns") then
		for _, name in ipairs(RESTING_BARS) do
			local frame = _G[name]
			if frame then
				n = n + 1
				local entry = restingEntries[n] or {}
				restingEntries[n] = entry
				entry.name, entry.frame = name, frame
			end
		end
	end
	for i = n + 1, #restingEntries do restingEntries[i] = nil end
	return restingEntries
end
function EachCooldownIcon(visit, all, onlyBar)
	local outerVisit, outerBar = visiting, visitingBar
	visiting = visit
	for _, entry in ipairs(CooldownEntries()) do
		local name, frame = entry.name, entry.frame
		-- (onlyBar: one bar's icons, for its own Layout hook.)
		if (not onlyBar or name == onlyBar) and (COOLDOWN_VIEWERS[name] or ns.COOLDOWN_BUFF_GROUPS[name]) then
			visitingBar = name
			local pool = all and frame.itemFramePool
			-- (One by one with GetNextActive: on Forever the pool is the game's
			-- secure one behind a proxy, whose EnumerateActive makes a new
			-- iterator closure every walk, 0.75 KB a walk of the four bars at
			-- each ready pass (perf step 13 cdmwalk); GetNextActive is the
			-- proxy's plain call, nothing made. Nothing we visit takes an icon
			-- from the pool or gives one back, so the walk's next holds.)
			if type(pool) == "table" and type(pool.GetNextActive) == "function" then
				local part = pool:GetNextActive(nil)
				while part ~= nil do
					Item(part, "item")
					part = pool:GetNextActive(part)
				end
			elseif type(pool) == "table" and type(pool.EnumerateActive) == "function" then
				for part in pool:EnumerateActive() do Item(part, "item") end
			else
				EachCooldownPart(frame, 3, Item, all)
			end
		end
	end
	visiting, visitingBar = outerVisit, outerBar
end
end
-- (For the dev copy's tests, Dev/EuiCooldownTest.lua: the walk, and an icon's spell.)
ns.EachCooldownIcon = EachCooldownIcon
function ns.CooldownIconSpellOf(icon)
	return ItemSpell(icon) or iconSpell[icon]
end

-- The spells in the Cooldown Manager now, for its page, as its settings
-- group them: the Essential bar's, the Utility bar's, the tracked buffs',
-- then the tracked bars', each in the order you set there (the icon's place
-- in its bar). Each is { id = spell ID, group = "essential", "utility",
-- "buffs" or "bars" }. (A spell can be in two: a cooldown and its buff.)
do
	local BAR_ORDER = { EssentialCooldownViewer = 1, UtilityCooldownViewer = 2, BuffIconCooldownViewer = 3,
		BuffBarCooldownViewer = 4 }
	function ns.CooldownManagerSpells()
		local found, listed = {}, {}
		EachCooldownIcon(function(icon, id, bar)
			id = ns.BaseSpell(id) -- (its settings go under it: ns.CooldownSpellMode)
			local group = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
			listed[group] = listed[group] or {}
			if not listed[group][id] then
				listed[group][id] = true
				local place = icon.layoutIndex
				if Secret(place) or type(place) ~= "number" then place = math.huge end
				found[#found + 1] = { id = id, group = group, bar = BAR_ORDER[bar] or 5, place = place, seen = #found }
			end
		end, true)
		table.sort(found, function(a, b)
			if a.bar ~= b.bar then return a.bar < b.bar end
			if a.place ~= b.place then return a.place < b.place end
			return a.seen < b.seen
		end)
		return found
	end
end

-- The Cooldown Manager page's row settings (db.cooldownRowSettings,
-- 2026-11-19): each bar's row and each spell's row opens on settings of its
-- own for its icons: numbers ("game": as the game's Show Numbers for
-- Cooldowns, "show", "hide"), keybinds (true/false) and notBuff (Use the
-- spell's cooldown, not its buff). A spell not set follows its bar's row; a
-- bar not set, the page's settings from before (db.cooldownFollowNumbers,
-- cooldownShowNumbers, cooldownKeybinds, cooldownSpellNotBuff: kept as the
-- base, their boxes gone). Spells by ns.BaseSpell, as their other settings.
do
	local function Base(what)
		local db = ns.db
		if what == "numbers" then
			if db.cooldownFollowNumbers then return "game" end
			-- (Follow off: left to the game, as before the rows came.)
			return db.cooldownShowNumbers == false and "hide" or "untouched"
		elseif what == "keybinds" then
			return db.cooldownKeybinds and true or false
		elseif what == "notBuff" then
			return db.cooldownSpellNotBuff and true or false
		elseif what == "ring" then
			return "off" -- (UI/CooldownRing.lua: set per row, none to start)
		elseif what == "ringAmount" then
			return true -- (the amount in the ring's middle, shown to start)
		elseif what == "ticks" then
			return false -- (UI/CooldownTicks.lua: tick pips, off to start)
		end
	end
	ns.CooldownRowBase = Base

	-- A row's own value (key: a group or a spell ID), nil when it follows.
	function ns.CooldownRowOwn(key, what)
		local all = ns.db and ns.db.cooldownRowSettings
		local own = type(all) == "table" and key ~= nil and all[key]
		if type(own) == "table" then return own[what] end
		return nil
	end

	-- What an icon gets: its spell's own, else its bar's, else the base.
	-- (Its bar's tab off, or the page: the icons as the game has them, but for
	-- the page's own read, own false. Audit 2026-11-25.)
	function ns.CooldownRowSetting(what, spell, group, own)
		if not ns.db then return nil end
		if own ~= false and group and ns.CdmTabOff(group) then -- Audit 2026-11-25
			if what == "numbers" then return "untouched" elseif what == "ring" then return "off" end
			return what == "ringAmount"
		end
		local value
		if spell then value = ns.CooldownRowOwn(ns.BaseSpell and ns.BaseSpell(spell) or spell, what) end
		if value == nil and group then value = ns.CooldownRowOwn(group, what) end
		if value == nil then value = Base(what) end
		return value
	end

	-- (value nil: back to following.)
	function ns.SetCooldownRow(key, what, value)
		local db = ns.db
		db.cooldownRowSettings = db.cooldownRowSettings or {}
		local all = db.cooldownRowSettings
		all[key] = all[key] or {}
		all[key][what] = value
		if next(all[key]) == nil then all[key] = nil end
	end

	-- Whether the base or any row gives what a value test likes (watchers
	-- that only need to run then).
	function ns.CooldownRowAny(what, test)
		if not ns.db then return false end
		test = test or tickTables.IsTrue -- (made once: a closure each call was garbage)
		if test(Base(what)) then return true end
		for _, own in pairs(ns.db.cooldownRowSettings or {}) do
			if type(own) == "table" and own[what] ~= nil and test(own[what]) then return true end
		end
		return false
	end
end

-- The Cooldown Manager page's Show keybinds (its rows' keybinds, above): each
-- spell's key in the top right corner of its icon in the Essential and
-- Utility bars, as on an action button. The key is the first action bar
-- button's holding the spell (or a macro casting it) that has one bound,
-- the main bar first. The bars are read again when a binding, a button or
-- the stance changes; the icons are looked at twice a second while it's on.
do
	local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer" }
	-- Each bar's first action slot and its buttons' binding (the main bar's
	-- slot moves with a stance or form: below).
	local SLOT_BARS = {
		{ 1, "ACTIONBUTTON" }, { 61, "MULTIACTIONBAR1BUTTON" }, { 49, "MULTIACTIONBAR2BUTTON" },
		{ 25, "MULTIACTIONBAR3BUTTON" }, { 37, "MULTIACTIONBAR4BUTTON" }, { 145, "MULTIACTIONBAR5BUTTON" },
		{ 157, "MULTIACTIONBAR6BUTTON" }, { 169, "MULTIACTIONBAR7BUTTON" },
	}
	local keyOf = {} -- spell ID -> its key text
	local keyOfSlot = {} -- action slot (a spell's or a macro's) -> its key text
	local labels = setmetatable({}, { __mode = "k" }) -- icon -> its key's font string
	local dirty = true
	local watcher = ns.TimedFrame("Frames.lua")

	-- The plain number a call gives, or nil.
	local function Number(func, ...)
		if type(func) ~= "function" then return nil end
		local ok, value = pcall(func, ...)
		if ok and not Secret(value) and type(value) == "number" and value > 0 then return value end
	end

	local function Store(id, text)
		if id and not keyOf[id] then keyOf[id] = text end
	end

	local function Rebuild()
		dirty = false
		wipe(keyOf)
		wipe(keyOfSlot)
		local offset = Number(GetBonusBarOffset)
		for _, bar in ipairs(SLOT_BARS) do
			local first, command = bar[1], bar[2]
			if command == "ACTIONBUTTON" and offset then
				first = 72 + (offset - 1) * 12 + 1
			end
			for i = 1, 12 do
				local ok, kind, id = pcall(GetActionInfo, first + i - 1)
				local key = ok and not Secret(kind, id) and GetBindingKey(command .. i)
				if key and (kind == "spell" or kind == "macro") then
					if kind == "macro" then
						id = Number(GetMacroSpell, id) or id
					end
					if type(id) == "number" then
						local text = GetBindingText and GetBindingText(key, true) or key
						keyOfSlot[first + i - 1] = text
						-- (The icon may show the spell's base or what it's
						-- turned into now.)
						Store(id, text)
						Store(Number(FindBaseSpellByID, id), text)
						Store(C_Spell and Number(C_Spell.GetOverrideSpell, id), text)
					end
				end
			end
		end
	end

	-- Every spell's key and every slot's, read now (Range Vision's attack list,
	-- as it opens; by slot for the spells inside a macro).
	function ns.ReadSpellKeys()
		Rebuild()
		return keyOf, keyOfSlot
	end

	local function Label(icon)
		local text = labels[icon]
		if not text then
			local ok, holder = pcall(CreateFrame, "Frame", nil, icon)
			if not ok then return nil end
			holder:SetAllPoints()
			holder:SetFrameLevel(icon:GetFrameLevel() + 10)
			text = holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
			text:SetPoint("TOPRIGHT", -2, -3)
			text:SetJustifyH("RIGHT")
			labels[icon] = text
		end
		return text
	end

	local function ShowIcon(icon, group)
		if IsForbidden(icon) then return end
		local id = ItemSpell(icon) or iconSpell[icon]
		local key = id and ns.CooldownRowSetting("keybinds", id, group) and keyOf[id]
		if key then
			local text = Label(icon)
			if text then
				text:SetText(key)
				text:Show()
			end
		elseif labels[icon] then
			labels[icon]:Hide()
		end
	end

	local function Update()
		if not (ns.CooldownRowAny("keybinds") and ns.PageOn("handleCooldowns")) then
			for _, text in pairs(labels) do text:Hide() end
			return
		end
		if dirty then Rebuild() end
		for _, name in ipairs(VIEWERS) do
			local viewer = _G[name]
			local group = ns.COOLDOWN_BAR_GROUPS[name]
			local pool = viewer and viewer.itemFramePool
			if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
				for icon in pool:EnumerateActive() do ShowIcon(icon, group) end
			elseif viewer then
				EachCooldownPart(viewer, 3, function(part, kind)
					if kind == "item" then ShowIcon(part, group) end
				end, true)
			end
		end
	end

	local since = 0
	-- (Timed: each look, not every frame's count. 2026-11-28 profiler audit.
	-- A field, not a local: this chunk is at Lua's 200-locals limit.)
	watcher.Update = ns.Profiled("Cooldown keybinds", Update)
	ns.SetOnUpdate(watcher, function(_, elapsed)
		since = since + elapsed
		if since < 0.5 then return end
		since = 0
		watcher.Update()
	end)
	watcher:Hide()
	watcher:SetScript("OnEvent", function(_, event)
		dirty = true
		if event == "PLAYER_ENTERING_WORLD" then ns.ApplyCooldownKeybinds() end
	end)
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED",
		"UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "UPDATE_MACROS", "SPELLS_CHANGED" }) do
		pcall(watcher.RegisterEvent, watcher, event)
	end

	-- Starts or stops it as the page says (its tick box).
	function ns.ApplyCooldownKeybinds()
		if not ns.db then return end
		dirty = true
		Update()
		-- (Running only while some row shows them; Update hid them otherwise.)
		watcher:SetShown(ns.CooldownRowAny("keybinds"))
	end
end

-- The countdown numbers on the Cooldown Manager's icons, as each one's row
-- says (its numbers, ns.CooldownRowSetting above): "game", only with the
-- game's option (Action Bars: CVar countdownForCooldowns) on, as the
-- Cooldown Manager draws them either way; "show" or "hide", whatever that
-- says. Its icons' Cooldown frames are put that way twice a second and kept
-- there (a hook on their SetHideCountdownNumbers: the game sets it again as
-- it refreshes them); the page off, each gets back what the game last set.
do
	local gameHides = setmetatable({}, { __mode = "k" }) -- cooldown -> what the game last set (true: hidden)
	local wants = setmetatable({}, { __mode = "k" }) -- cooldown -> what we keep it at (true: hidden)
	local applying, active = false, false
	local gameShows = false -- (the game's option, read once each pass)

	local function Hook(cooldown)
		if gameHides[cooldown] ~= nil then return end
		gameHides[cooldown] = false
		ns.TimedHook("Frames.lua", cooldown, "SetHideCountdownNumbers", function(self, hide)
			if applying then return end
			gameHides[self] = hide and true or false
			local want = wants[self]
			if want ~= nil and (hide and true or false) ~= want then
				applying = true
				pcall(self.SetHideCountdownNumbers, self, want)
				applying = false
			end
		end)
	end

	local function Apply(icon, id, bar)
		local cooldown = not IsForbidden(icon) and icon.Cooldown
		if type(cooldown) ~= "table" or type(cooldown.SetHideCountdownNumbers) ~= "function" then return end
		Hook(cooldown)
		local group = ns.COOLDOWN_BAR_GROUPS[bar] or ns.COOLDOWN_BUFF_GROUPS[bar]
		local mode = ns.CooldownRowSetting("numbers", id, group)
		-- ("untouched": left as the game sets it, and given back what the
		-- game last set if we'd changed it. A player's report 2026-11-19:
		-- with Follow off they were forced on, big numbers on blank icons.)
		if mode == "untouched" then
			if wants[cooldown] ~= nil then
				wants[cooldown] = nil
				applying = true
				pcall(cooldown.SetHideCountdownNumbers, cooldown, gameHides[cooldown])
				applying = false
			end
			return
		end
		local want
		if mode == "hide" then want = true elseif mode == "show" then want = false else want = not gameShows end
		wants[cooldown] = want
		applying = true
		pcall(cooldown.SetHideCountdownNumbers, cooldown, want)
		applying = false
	end

	-- (Only the ones we changed: one never changed keeps what the game has.)
	local function Release()
		applying = true
		for cooldown, hide in pairs(gameHides) do
			if wants[cooldown] ~= nil then
				wants[cooldown] = nil
				pcall(cooldown.SetHideCountdownNumbers, cooldown, hide)
			end
		end
		applying = false
	end

	-- (Any row's numbers not "untouched": else every icon is left as the game
	-- sets it, and there's nothing to do. Kept, ns.SettingsGate. Inert plan
	-- 2026-12-03: the loop ran over every icon twice a second for nothing.)
	local function Touched(value) return value ~= "untouched" end
	local NumbersTouched = ns.SettingsGate(function() return ns.CooldownRowAny("numbers", Touched) end)
	local function Wanted()
		return ns.db and ns.PageOn("handleCooldowns") and NumbersTouched() or false
	end
	local function Update()
		if not ns.db then return end
		if not Wanted() then
			if active then
				active = false
				Release()
			end
			return
		end
		active = true
		local ok, shown = pcall(GetCVarBool, "countdownForCooldowns")
		gameShows = ok and shown and true or false
		EachCooldownIcon(Apply, true)
	end

	local watcher = ns.TimedFrame("Frames.lua")
	-- (Ran while a row changes the numbers with the page on, or the game's own
	-- still need putting back, twice a second on a game timer. Since
	-- 2026-12-03 (the rest sleep) only as the icons can change: a bar given
	-- its spells afresh or laid out again (each viewer's RefreshData and
	-- RefreshLayout, Blizzard_CooldownViewer: every icon acquired or given a
	-- spell goes through them), shown, the settings, the game's own setting;
	-- the game hiding or showing an icon's numbers is put back by the hook
	-- above. On the next frame, once however often asked. ns.perfOld.cdmNumbers:
	-- the timer, as before.)
	-- (One table: this file's main chunk is at Lua's 200 locals.)
	local soon = { pending = false, hooked = {} }
	function soon.Run()
		soon.pending = false
		ns.NoteLoopWake("Cooldown numbers", "the icons changed")
		Update()
	end
	function soon.Again()
		if soon.pending or not (active or Wanted()) then return end
		soon.pending = true
		ns.TimedAfter("Frames.lua", 0, soon.Run)
	end
	local Again = soon.Again
	function soon.HookViewers()
		for _, list in ipairs({ COOLDOWN_VIEWERS, ns.COOLDOWN_BUFF_GROUPS }) do
			for name in pairs(list) do
				local viewer = _G[name]
				if type(viewer) == "table" and not soon.hooked[name] and not IsForbidden(viewer) then
					soon.hooked[name] = true
					for _, method in ipairs({ "RefreshData", "RefreshLayout" }) do
						if type(viewer[method]) == "function" then ns.TimedHook("Frames.lua", viewer, method, Again) end
					end
					if viewer.HookScript then ns.TimedHookScript("Frames.lua", viewer, "OnShow", Again) end
				end
			end
		end
	end
	local HookViewers = soon.HookViewers
	ns.FeatureLoop(watcher, ns.Profiled("Cooldown numbers", function()
		Update()
	end), function()
		local want = active or Wanted() and true or false
		-- (Hooked the first time it's wanted, all loaded by then; a look as it
		-- starts being wanted, as the timer's first run did.)
		if want then
			HookViewers()
			if not watcher.wanted then Again() end
		end
		watcher.wanted = want
		return want and ns.perfOld ~= nil and ns.perfOld.cdmNumbers or false
	end, 0.5)
	watcher:RegisterEvent("CVAR_UPDATE")
	-- (On the next frame; only for its own setting: a camera script's speed
	-- writes, 20 a second, had it going over every icon each time.)
	watcher:SetScript("OnEvent", function(_, _, name)
		if not (active or Wanted()) then return end
		if type(name) == "string" and name:lower() == "countdownforcooldowns" then
			if ns.perfOld and ns.perfOld.cdmNumbers then ns.RunFeatureLoopSoon(watcher) else Again() end
		end
	end)
	-- (A setting changed (a row, a profile): once, the last one put back if none is wanted now.)
	ns.Listen("SETTINGS_CHANGED", function()
		if ns.db and (active or Wanted()) then
			HookViewers()
			Again()
		end
	end)
	ns.ApplyCooldownNumbers = Update
end

-- /cine debug cdm: what the game says about each Cooldown Manager spell -
-- its cooldown (base, charges, now), what it costs and in which resource,
-- and whether you can pay - plain, secret or missing. Run in and out of fights.
do
	local function Show(ok, value)
		if not ok then return "error" end
		if Secret(value) then return "secret" end
		return tostring(value)
	end

	local POWER_NAMES = {}
	for name, number in pairs(Enum and Enum.PowerType or {}) do
		POWER_NAMES[number] = name
	end

	local function Costs(id)
		local GetCosts = (C_Spell and C_Spell.GetSpellPowerCost) or _G.GetSpellPowerCost
		if not GetCosts then return "no cost check here" end
		local ok, costs = pcall(GetCosts, id)
		if not ok then return "error" end
		if Secret(costs) then return "secret" end
		if type(costs) ~= "table" or #costs == 0 then return "none" end
		local parts = {}
		for _, cost in ipairs(costs) do
			local kind = cost.type
			local name = (not Secret(kind) and POWER_NAMES[kind]) or Show(true, cost.name)
			parts[#parts + 1] = ("%s (type %s) %s, min %s, %s%%%s"):format(name, Show(true, kind),
				Show(true, cost.cost), Show(true, cost.minCost), Show(true, cost.costPercent),
				type(cost.requiredAuraID) == "number" and not Secret(cost.requiredAuraID) and cost.requiredAuraID > 0
					and (", needs aura " .. Show(true, cost.requiredAuraID)) or "")
		end
		return table.concat(parts, " + ")
	end

	local function Charges(id)
		if not (C_Spell and C_Spell.GetSpellCharges) then return "no check" end
		local ok, info = pcall(C_Spell.GetSpellCharges, id)
		if not ok then return "error" end
		if Secret(info) then return "secret" end
		if type(info) ~= "table" then return "none" end
		return Show(true, info.currentCharges) .. "/" .. Show(true, info.maxCharges)
	end

	local function CooldownNow(id)
		if not (C_Spell and C_Spell.GetSpellCooldown) then return "no check" end
		local ok, info = pcall(C_Spell.GetSpellCooldown, id)
		if not ok then return "error" end
		if Secret(info) then return "secret" end
		if type(info) ~= "table" then return "none" end
		return ("start %s, %s s"):format(Show(true, info.startTime), Show(true, info.duration))
	end

	function ns.PrintCooldownManagerDebug()
		local power = { pcall(UnitPowerType, "player") }
		local secrets, secret = _G.C_Secrets, "no such check"
		ns.Print(("client: %s; in combat: %s; your power: %s (type %s)"):format(
			ns.isRetail and "retail" or "Forever", tostring(InCombatLockdown() and true or false),
			Show(power[1], power[3]), Show(power[1], power[2])))
		local spells = ns.CooldownManagerSpells()
		if #spells == 0 then
			ns.Print("no spells found in the Cooldown Manager (is it on, in Edit Mode or Options > Gameplay?)")
			return
		end
		local GetName = (C_Spell and C_Spell.GetSpellName) or _G.GetSpellInfo
		local IsUsable = (C_Spell and C_Spell.IsSpellUsable) or _G.IsUsableSpell
		for _, spell in ipairs(spells) do
			local id = spell.id
			local okName, name = pcall(GetName, id)
			local okBase, base = pcall(GetSpellBaseCooldown or error, id)
			if secrets and secrets.ShouldSpellCooldownBeSecret then
				secret = Show(pcall(secrets.ShouldSpellCooldownBeSecret, id))
			end
			ns.Print(("%s %s (%s): base cd %s ms, charges %s, now %s, cd secret: %s"):format(spell.group,
				Show(okName, name), id, Show(okBase, base), Charges(id), CooldownNow(id), secret))
			local usable = IsUsable and { pcall(IsUsable, id) } or { false }
			ns.Print(("  costs: %s; usable %s, short of power %s"):format(Costs(id),
				Show(usable[1], usable[2]), Show(usable[1], usable[3])))
		end
	end
end

-- Every icon faded here back to full (and back in its place).
local function ReleaseReadyIcons()
	wipe(readyTargets)
	for icon in pairs(readyAlpha) do
		if not IsForbidden(icon) then
			icon:SetAlpha(1)
		end
		readyAlpha[icon] = nil
	end
	ns.UncenterCooldownIcons()
end

-- A bar's Close the gaps (ns.CooldownGroupCentered; the Essential and
-- Utility bars and the tracked buffs): the icons it shows sit together in their
-- order, centered on the bar's rows (or columns), instead of faded ones
-- leaving gaps; the faded ones wait after the last shown. Each icon's place
-- in the game's own layout is caught as the game sets it (a hook on the
-- icon's SetPoint: comparing with where it was last put here missed some,
-- leaving the Essential bar's places from two different layouts), and the
-- icon goes straight back where it showed, on to its new goal next pass.
-- Not in Edit Mode. (The others slide; one coming back from faded is put
-- straight in its place.)
do
	local SLIDE_RATE = 12 -- (share of the distance left, a second)
	local slotOf = setmetatable({}, { __mode = "k" }) -- icon -> the game's place: { point, relativeTo, relativePoint, x, y }
	local putAt = setmetatable({}, { __mode = "k" }) -- icon -> { x, y }, where it was last put here
	local goal = setmetatable({}, { __mode = "k" }) -- icon -> { x, y }, where it's going
	local placeOf = setmetatable({}, { __mode = "k" }) -- icon -> its place in its bar (layoutIndex)
	local watched = setmetatable({}, { __mode = "k" }) -- icon -> true once its SetPoint is hooked
	-- (hidden: tracked buffs the game hides while inactive, gaps like faded
	-- ones; wasHidden: last pass, so those just shown again go straight to
	-- their place rather than sliding there. In one table: the main chunk's
	-- locals are at Lua's cap.)
	local barIcons, lineCross, wanted, shownIn = {}, {}, {}, {
		hidden = setmetatable({}, { __mode = "k" }), wasHidden = setmetatable({}, { __mode = "k" }),
		hooked = setmetatable({}, { __mode = "k" }), barOf = setmetatable({}, { __mode = "k" }) }
	local putting = false -- (our own SetPoint: not the game's place)

	local function Movable(icon)
		return not IsForbidden(icon)
			and not (InCombatLockdown() and icon.IsProtected and ns.Flag(icon:IsProtected()))
	end

	-- Reads an icon's one point into its slot; false if it can't be read.
	local function ReadPoint(icon)
		local okCount, count = pcall(icon.GetNumPoints, icon)
		if not okCount or Secret(count) or count ~= 1 then return false end
		local ok, point, relativeTo, relativePoint, x, y = pcall(icon.GetPoint, icon, 1)
		if not ok or Secret(point, relativeTo, relativePoint, x, y) or type(x) ~= "number" or type(y) ~= "number" then
			return false
		end
		local slot = slotOf[icon] or {}
		slot[1], slot[2], slot[3], slot[4], slot[5] = point, relativeTo, relativePoint, x, y
		slotOf[icon] = slot
		return true
	end

	local function Put(icon, x, y)
		local slot = slotOf[icon]
		if not slot or not Movable(icon) then return end
		putting = true
		icon:SetPoint(slot[1], slot[2], slot[3], x, y)
		putting = false
		local at = putAt[icon] or {}
		at[1], at[2] = x, y
		putAt[icon] = at
	end

	-- The game placed an icon: that's its slot now; one that was put here
	-- goes straight back where it showed.
	local function GameSetPoint(icon)
		if putting or not ReadPoint(icon) then return end
		local at = putAt[icon]
		putAt[icon] = nil
		if at and goal[icon] then Put(icon, at[1], at[2]) end
	end
	-- (Timed: the game's every SetPoint on a centered icon runs it, outside
	-- our tick. Untimed hooks were 0.39 ms a frame, 2026-12-03 /perf.)
	GameSetPoint = ns.Profiled("Cooldown icon placed by the game (hook)", GameSetPoint)

	-- The game's place for an icon, or nil. (Before its hook, read while it's
	-- not been put here.)
	local function ReadSlot(icon)
		if not watched[icon] then
			if not putAt[icon] then ReadPoint(icon) end
			if slotOf[icon] and type(icon.SetPoint) == "function" then
				watched[icon] = true
				ns.TimedHook("Frames.lua", icon, "SetPoint", GameSetPoint)
			end
		end
		return slotOf[icon]
	end

	local function PutBack(icon)
		ReadSlot(icon)
		local slot = slotOf[icon]
		if slot and putAt[icon] and Movable(icon) then
			putting = true
			icon:SetPoint(slot[1], slot[2], slot[3], slot[4], slot[5])
			putting = false
		end
		putAt[icon], goal[icon] = nil, nil
	end

	local function SetGoal(icon, x, y)
		local at = goal[icon] or {}
		at[1], at[2] = x, y
		goal[icon] = at
	end

	local function ByPlace(a, b)
		local placeA, placeB = placeOf[a], placeOf[b]
		if placeA ~= placeB then return placeA < placeB end
		local slotA, slotB = slotOf[a], slotOf[b]
		if slotA[5] ~= slotB[5] then return slotA[5] > slotB[5] end
		return slotA[4] < slotB[4]
	end

	-- The bar being placed: its grid's numbers, for Goal and FadedGoal. (Made
	-- once, not as two closures per bar per pass: ~0.7 KB a bar, 10 passes a
	-- second in fights, ~21 KB/s. Tools/perf/ledger.md 2026-11-23.)
	-- (On shownIn, no new locals: Frames.lua's main chunk is at Lua's 200.)
	shownIn.placing = {}
	function shownIn.Goal(icon, line, along)
		local p = shownIn.placing
		local cross = lineCross[line + 1] or lineCross[#lineCross]
		if p.across then
			SetGoal(icon, p.first[4] + along * p.stepX, cross)
		else
			SetGoal(icon, cross, p.first[5] + along * p.stepY)
		end
	end
	-- The faded ones stay inside the game's own grid: the game sizes the
	-- bar to its icons when it lays it out again (centered on its anchor),
	-- so ones queued past its edge widened it and pulled the shown ones
	-- off center. First the game's lines after the last shown, then the
	-- whole places either side of the shown in theirs; any left over
	-- share the first faded one's place (or, with none, go just after
	-- the shown: on one line that's still inside the bar's width).
	function shownIn.FadedGoal(icon, k)
		local p, Goal = shownIn.placing, shownIn.Goal
		if p.count == 0 then
			Goal(icon, math.floor(k / p.lineLength), k % p.lineLength)
		elseif k < p.below then
			Goal(icon, p.lastLine + 1 + math.floor(k / p.lineLength), k % p.lineLength)
		elseif k - p.below < p.side then
			Goal(icon, p.lastLine, p.start + p.inLast + (k - p.below))
		elseif k - p.below < 2 * p.side then
			Goal(icon, p.lastLine, p.start - 1 - (k - p.below - p.side))
		elseif p.below + 2 * p.side > 0 then
			shownIn.FadedGoal(icon, 0)
		else
			Goal(icon, p.lastLine, p.start + p.inLast + (k - p.below - 2 * p.side))
		end
	end

	-- A bar's icons (each with its game place) to their goals.
	local function PlaceBar(icons)
		table.sort(icons, ByPlace)
		local first, second = slotOf[icons[1]], slotOf[icons[2]]
		local stepX, stepY = second[4] - first[4], second[5] - first[5]
		if math.abs(stepX) < 0.5 and math.abs(stepY) < 0.5 then return end -- (two in one place: no grid to read)
		local across = math.abs(stepY) < 0.5 -- (side by side: rows; else columns)
		-- The game's lines (rows or columns), by where each sits across them.
		wipe(lineCross)
		local lineLength, count = 0, 0
		for _, icon in ipairs(icons) do
			local slot = slotOf[icon]
			local cross = across and slot[5] or slot[4]
			if #lineCross == 0 or math.abs(cross - lineCross[#lineCross]) > 0.5 then
				lineCross[#lineCross + 1] = cross
			end
			if #lineCross == 1 then lineLength = lineLength + 1 end
			shownIn[icon] = readyTargets[icon] ~= 0 and not shownIn.hidden[icon]
			if shownIn[icon] then count = count + 1 end
		end
		local lastLine = math.max(0, math.floor((count - 1) / lineLength))
		local inLast = count - lastLine * lineLength
		local below = count == 0 and 0 or math.max(0, #lineCross - 1 - lastLine) * lineLength
		local start = (lineLength - inLast) / 2
		local p, Goal, FadedGoal = shownIn.placing, shownIn.Goal, shownIn.FadedGoal
		p.first, p.stepX, p.stepY, p.across = first, stepX, stepY, across
		p.count, p.lineLength, p.lastLine, p.inLast = count, lineLength, lastLine, inLast
		p.below, p.start, p.side = below, start, math.floor(start)
		local shown, faded = 0, 0
		for _, icon in ipairs(icons) do
			wanted[icon] = true
			if shownIn[icon] then
				local line = math.floor(shown / lineLength)
				local inLine = math.min(lineLength, count - line * lineLength)
				Goal(icon, line, shown % lineLength + (lineLength - inLine) / 2)
				if shownIn.wasHidden[icon] then Put(icon, goal[icon][1], goal[icon][2]) end
				shown = shown + 1
			else
				FadedGoal(icon, faded)
				faded = faded + 1
			end
		end
		for _, icon in ipairs(icons) do shownIn[icon] = nil end
	end

	-- (Walked with hidden icons too: the spell bars' are left out as before,
	-- the tracked buffs' kept, so their places still give the bar's grid.)
	local function Collect(icon, _, bar)
		local group = ns.COOLDOWN_CENTER_BARS[bar]
		shownIn.barOf[icon] = bar -- (which bar's Layout hook may place or put it back)
		local hidden = Hidden(icon)
		if hidden and not ns.COOLDOWN_BUFF_GROUPS[bar] then return end
		shownIn.wasHidden[icon], shownIn.hidden[icon] = shownIn.hidden[icon], hidden or nil
		-- (A tracked buff the game shows again: placed the same frame, not up
		-- to a pass later where its gap was.)
		if ns.COOLDOWN_BUFF_GROUPS[bar] and not shownIn.hooked[icon] and type(icon.HookScript) == "function" then
			shownIn.hooked[icon] = true
			-- (One timed function for every icon, not a closure each.)
			shownIn.OnShowHook = shownIn.OnShowHook or ns.Profiled("Cooldown buff icon shown (hook)",
				function() ns.CenterCooldownIcons() end)
			ns.TimedHookScript("Frames.lua", icon, "OnShow", shownIn.OnShowHook)
			-- (And hidden: its gap closed at the next ready pass, as when every
			-- pass placed the bars (before 2026-12-03). Not at once: a whole bar
			-- hiding would place it again for each icon.)
			shownIn.OnHideHook = shownIn.OnHideHook or function() ns.readyPace.recenter = true end
			ns.TimedHookScript("Frames.lua", icon, "OnHide", shownIn.OnHideHook)
		end
		if group and ns.CooldownGroupCentered(group) and ReadSlot(icon) then
			local place = icon.layoutIndex
			if Secret(place) or type(place) ~= "number" then place = math.huge end
			placeOf[icon] = place
			barIcons[bar] = barIcons[bar] or {}
			table.insert(barIcons[bar], icon)
		end
	end

	-- The game just laid a bar out again (maybe with new icons: it reuses
	-- them for other spells; their places were caught by GameSetPoint): new
	-- goals the same frame.
	-- (Only that bar's icons: a target change lays the three bars out one
	-- after another in a frame, and each hook placed all three: 3 x 3 bar
	-- passes, 0.4 to 1.3 ms each. /perf 2026-12-17.)
	local hooked, relaying = {}, false
	local laidOut = {} -- [bar name] = its hook function, made once
	local function LaidOutFn(name)
		local fn = laidOut[name]
		if not fn then
			fn = ns.Profiled("Cooldown bar laid out (hook)", function()
				if relaying then return end
				relaying = true
				ns.CenterCooldownIcons(name)
				relaying = false
			end)
			laidOut[name] = fn
		end
		return fn
	end

	local function HookBars()
		for name in pairs(ns.COOLDOWN_CENTER_BARS) do
			local viewer = _G[name]
			if not hooked[name] and type(viewer) == "table" and type(viewer.Layout) == "function" then
				hooked[name] = true
				ns.TimedHook("Frames.lua", viewer, "Layout", LaidOutFn(name))
			end
		end
	end

	-- Each pass of the When ready check: every centered bar's goals.
	-- (only: one bar's name, from its own Layout hook: that bar's icons are
	-- taken and placed, the others' goals and places stay as the last full
	-- pass left them.)
	function ns.CenterCooldownIcons(only)
		local on = false
		for _, group in pairs(ns.COOLDOWN_CENTER_BARS) do
			on = on or ns.CooldownGroupCentered(group)
		end
		-- (An addon laying the bars' icons out itself, EllesmereUI's cooldown
		-- manager: ours moved them off its spots, spread out and to the right.)
		if on and ns.FeatureYieldedTo("cooldownCenter") then on = false end
		if not on and not next(putAt) then return end
		if on then HookBars() end
		local barOf = shownIn.barOf
		if only then
			for icon in pairs(wanted) do
				if barOf[icon] == only then wanted[icon] = nil end
			end
		else
			wipe(wanted)
		end
		local editMode = _G.EditModeManagerFrame
		if on and not (editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive())) then
			if only then
				if barIcons[only] then wipe(barIcons[only]) end
			else
				for _, icons in pairs(barIcons) do wipe(icons) end
			end
			EachCooldownIcon(Collect, true, only)
			for bar, icons in pairs(barIcons) do
				if #icons > 1 and (not only or bar == only) then PlaceBar(icons) end
			end
		end
		for icon in pairs(putAt) do
			if not wanted[icon] and (not only or barOf[icon] == only) then PutBack(icon) end
		end
		for icon in pairs(goal) do
			if not wanted[icon] and (not only or barOf[icon] == only) then goal[icon] = nil end
		end
		-- (New goals: slid from the next tick, UpdateReadyOnly.)
		if next(goal) then ns.readyPace.slide = true end
	end

	-- Each frame while one's on its way (UpdateReadyOnly's pace.slide): the
	-- icons on their way; whether any is still off its goal.
	function ns.SlideCooldownIcons(elapsed)
		local moving = false
		for icon, at in pairs(goal) do
			local was = putAt[icon]
			local slot = ReadSlot(icon)
			if was and not putAt[icon] then
				goal[icon] = nil -- (the game laid it out again: placed on the next pass)
			elseif slot then
				local x, y = slot[4], slot[5]
				if was then x, y = was[1], was[2] end
				local alpha = readyAlpha[icon]
				local faint = alpha and alpha < 0.2
				-- (One fading out waits where it is till it's nearly gone,
				-- rather than sliding across the others.)
				if (x ~= at[1] or y ~= at[2]) and (faint or readyTargets[icon] ~= 0) then
					local share = faint and 1 or math.min(1, elapsed * SLIDE_RATE)
					x, y = x + (at[1] - x) * share, y + (at[2] - y) * share
					if math.abs(at[1] - x) < 0.5 and math.abs(at[2] - y) < 0.5 then x, y = at[1], at[2] end
					Put(icon, x, y)
				end
				if x ~= at[1] or y ~= at[2] then moving = true end
			end
		end
		return moving
	end

	function ns.UncenterCooldownIcons()
		for icon in pairs(putAt) do PutBack(icon) end
		wipe(goal)
	end

	-- /cine debug cooldowns: what Close the gaps sees in each bar.
	function ns.ReportCenteredIcons()
		local function Num(value)
			if Secret(value) then return "secret" end
			return type(value) == "number" and ("%.1f"):format(value) or tostring(value)
		end
		local editMode = _G.EditModeManagerFrame
		ns.Print(("close the gaps: edit mode %s, in combat %s, left to %s"):format(
			tostring(editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive()) or false),
			tostring(InCombatLockdown()), tostring(ns.FeatureYieldedTo("cooldownCenter") or "nobody")))
		for bar, group in pairs(ns.COOLDOWN_CENTER_BARS) do
			local viewer = _G[bar]
			local geometry = "?"
			if type(viewer) == "table" and viewer.GetCenter then
				local okC, cx, cy = pcall(viewer.GetCenter, viewer)
				local okW, width = pcall(viewer.GetWidth, viewer)
				local okS, scale = pcall(viewer.GetEffectiveScale, viewer)
				local okP, point, relativeTo, relativePoint, px, py = pcall(viewer.GetPoint, viewer, 1)
				local relName = okP and not Secret(relativeTo) and type(relativeTo) == "table" and relativeTo.GetName
					and relativeTo:GetName() or "?"
				geometry = ("center %s,%s width %s scale %s | %s on %s %s %s,%s | stride %s, horizontal %s"):format(
					okC and Num(cx) or "?", okC and Num(cy) or "?", okW and Num(width) or "?", okS and Num(scale) or "?",
					okP and tostring(point) or "?", tostring(relName), okP and tostring(relativePoint) or "?",
					okP and Num(px) or "?", okP and Num(py) or "?",
					Num(viewer.stride or viewer.iconLimit), tostring(viewer.isHorizontal))
			end
			print(("  %s (%s): on=%s, viewer %s, Layout hooked %s"):format(bar, group,
				tostring(ns.CooldownGroupCentered(group)), type(viewer),
				tostring(hooked[bar] or false)))
			print("    " .. geometry)
		end
		local count = 0
		EachCooldownIcon(function(icon, id, bar)
			local group = ns.COOLDOWN_CENTER_BARS[bar]
			if not group then return end
			count = count + 1
			if count > 30 then return end
			local okCount, points = pcall(icon.GetNumPoints, icon)
			local ok, point, relativeTo, _, x, y = pcall(icon.GetPoint, icon, 1)
			local slot, at, to = slotOf[icon], putAt[icon], goal[icon]
			local relName = ok and not Secret(relativeTo) and type(relativeTo) == "table" and relativeTo.GetName
				and relativeTo:GetName() or "?"
			local okC, cx = pcall(icon.GetCenter, icon)
			print(("  %s spell=%s hidden=%s place=%s points=%s now %s %s,%s on %s screen x %s | slot %s | put %s | goal %s | target %s, movable %s")
				:format(group, tostring(id), tostring(Hidden(icon)), Num(icon.layoutIndex), okCount and Num(points) or "?",
				ok and tostring(point) or "?", ok and Num(x) or "?", ok and Num(y) or "?", tostring(relName),
				okC and Num(cx) or "?",
				slot and (Num(slot[4]) .. "," .. Num(slot[5])) or "none",
				at and (Num(at[1]) .. "," .. Num(at[2])) or "none",
				to and (Num(to[1]) .. "," .. Num(to[2])) or "none",
				tostring(readyTargets[icon]), tostring(Movable(icon))))
		end, true)
		if count == 0 then print("  (no Essential, Utility or tracked buff icons found)") end
	end
end

-- The personal resource bars' power half (personalPower, above). The bars are
-- found inside the personal bars by the fields each client gives them: in
-- the Edit Mode frame (retail's, and Forever's where it has one), or on your
-- own nameplate's unit frame or the nameplate driver, which parents them to
-- that plate (not when it puts combo points on your target's plate: those
-- are left alone).
-- /cine debug plates lists what's found.
do
	local POWER_FIELDS = { "PowerBar", "AlternatePowerBar", "ClassFrameContainer", "powerBar", "classPowerBar" }
	local DRIVER_FIELDS = { "classNamePlatePowerBar", "classNamePlateAlternatePowerBar", "classNamePlateMechanicFrame" }
	local held = personalPower.held -- [bar] = the pass it was last faded on

	-- Where the personal bars are: the Edit Mode frame, and (Forever) your
	-- own nameplate. Either can be missing.
	local function Roots()
		local plate = personalPower.healthStandIn and C_NamePlate and C_NamePlate.GetNamePlateForUnit
			and C_NamePlate.GetNamePlateForUnit("player")
		return _G.PersonalResourceDisplayFrame, plate or nil
	end

	local function Open(root)
		return root and ns.Reachable(root) and root or nil
	end

	local function Usable(frame)
		return type(frame) == "table" and frame.SetAlpha and frame.SetIgnoreParentAlpha and frame.GetParent
			and ns.Reachable(frame)
	end

	-- Whether a frame sits inside the personal bars (a few parents up at most).
	local function Inside(frame, root)
		local parent = frame:GetParent()
		for _ = 1, 6 do
			if parent == root then
				return true
			elseif not parent then
				return false
			end
			parent = parent:GetParent()
		end
		return false
	end

	-- Calls fn(bar, root, ...) for each power bar found on owner's fields.
	local function EachOn(owner, fields, root, fn, ...)
		if type(owner) ~= "table" then
			return
		end
		for _, field in ipairs(fields) do
			local bar = owner[field]
			if Usable(bar) and Inside(bar, root) then
				fn(bar, root, ...)
			end
		end
	end

	-- Fields not in the lists above, found by name (power, mana, class
	-- resources), so a client naming them otherwise is still covered. Not the
	-- elite dragon (classification), nor anything holding the health bar.
	local function NamedLikePower(field)
		if type(field) ~= "string" or field:lower():find("classification") then
			return false
		end
		local lower = field:lower()
		return lower:find("power") or lower:find("mana") or lower:find("class") or lower:find("combo")
			or lower:find("rune") or lower:find("resource")
	end

	local function HoldsHealth(frame, root)
		local health = root.healthBar or (root.UnitFrame and root.UnitFrame.healthBar) or root.HealthBarsContainer
			or (root.UnitFrame and root.UnitFrame.HealthBarsContainer)
		if type(health) ~= "table" or not health.GetParent then
			return false
		end
		return health == frame or Inside(health, frame)
	end

	-- The bars found ([bar] = the root it's in), looked for again when the
	-- personal bars change (Forever's plate comes and goes) or every second
	-- (bars made later).
	local found, foundFrame, foundPlate, foundPass = {}, nil, nil, -math.huge
	local function Add(bar, root)
		if not found[bar] and not HoldsHealth(bar, root) then
			found[bar] = root
		end
	end
	local function AddNamed(owner, root)
		if type(owner) ~= "table" then
			return
		end
		for field, bar in pairs(owner) do
			if NamedLikePower(field) and Usable(bar) and Inside(bar, root) then
				Add(bar, root)
			end
		end
	end
	local function FindIn(root)
		if not root then
			return
		end
		EachOn(root, POWER_FIELDS, root, Add)
		EachOn(root.UnitFrame, POWER_FIELDS, root, Add)
		EachOn(_G.NamePlateDriverFrame, DRIVER_FIELDS, root, Add)
		AddNamed(root, root)
		AddNamed(root.UnitFrame, root)
		AddNamed(_G.NamePlateDriverFrame, root)
	end

	local function EachPowerBar(fn, ...)
		local frame, plate = Roots()
		frame, plate = Open(frame), Open(plate)
		if frame ~= foundFrame or plate ~= foundPlate or personalPower.pass - foundPass > 60 then
			wipe(found)
			foundFrame, foundPlate, foundPass = frame, plate, personalPower.pass
			FindIn(frame)
			FindIn(plate)
		end
		for bar, root in pairs(found) do
			if Usable(bar) and Inside(bar, root) then
				fn(bar, root, ...)
			end
		end
	end

	local function Hold(bar, _, alpha)
		if not held[bar] then
			bar:SetIgnoreParentAlpha(true)
		end
		held[bar] = personalPower.pass
		if personalPower.secret then
			if personalPower.secretEase then
				bar:SetAlpha(personalPower.secretEase.alpha)
			else
				ns.SetThresholdSecretAlpha(bar, personalPower.secret)
			end
		else
			bar:SetAlpha(alpha)
		end
	end

	local function LetGo(bar)
		held[bar] = nil
		bar:SetIgnoreParentAlpha(false)
		bar:SetAlpha(1)
	end

	-- Whether the resource row holds this bar (its alpha ours, not its display's):
	-- the uncovered finder, Dev/Uncovered.lua, listed the held bar as ignoring its
	-- faded display (run qcd67, 2026-12-16). One lookup.
	function ns.IsHeldPowerBar(bar) return held[bar] ~= nil end

	-- (Between passes, while the bars' secret alpha fades: PersonalResources.lua's driver.)
	function ns.RedrawPowerBars()
		local ease = personalPower.secretEase
		if not ease then return end
		for bar in pairs(held) do
			if Usable(bar) then bar:SetAlpha(ease.alpha) end
		end
	end

	-- Each tick, after the fade: while either row is faded the power bars
	-- take their own row's alpha; with both up they're the game's again.
	function personalPower.Apply()
		personalPower.pass = personalPower.pass + 1
		if personalPower.level < 1 or personalPower.health < 1 then
			EachPowerBar(Hold, personalPower.level)
		end
		-- (Bars not found this time, or all of them with both rows up.)
		for bar, pass in pairs(held) do
			if pass ~= personalPower.pass then
				LetGo(bar)
			end
		end
	end

	-- One of the rows' frames into the rows' levels (each pass starts them at
	-- 1): the frames pass, and the passes in between, ns.UpdateFadingFrames.
	-- (The health row's lowest: on Forever both the display frame and the health
	-- stand-in are in it, and they part ways with secret health in a fight
	-- (the frame on the game's curve, the stand-in up while health
	-- changes). The last one's alone let the power bars go with the frame
	-- faded, and they vanished with it: a player's report, 2026-11-22,
	-- /cine debug prdkill run 4.)
	function personalPower.Levels(entry)
		if entry.group == "prd" then
			personalPower.health = math.min(personalPower.health, entry.alpha or 1)
		elseif entry.group == "prdpower" then
			personalPower.level = entry.alpha
			-- (Fading out, or faded, under a secret share: the bars take the game's
			-- curve, eased as the player frame's is, PersonalResources.lua's
			-- ns.BeginSecretEase, and under our own fade whichever is further up.
			-- From hidden only, they went all the way out as a fight ended and came
			-- back, with your power still under the share: checkup 2026-12-13.)
			local spec = not ns.layoutFadeUntil and not ns.previewRows and entry.standInSecret or nil
			local eased = false
			if spec then
				eased = ns.BeginSecretEase(entry, spec, entry.alpha > 0, true) and ns.DrawSecretEase(entry)
			elseif entry.ease then
				-- (Coming up, the mouse on them or a fight: from where they are.)
				if entry.alpha < 1 and (entry.fadeTarget or 0) > entry.alpha and ns.SecretEased(entry) then
					eased = ns.DrawSecretEase(entry)
				else
					ns.EndSecretEase(entry)
				end
			end
			personalPower.secretEase = eased and entry.ease or nil
			personalPower.easing = eased and entry or nil
			-- (Not eased here: the plain curve, once out.)
			personalPower.secret = (eased or entry.alpha == 0) and (spec or eased) or nil
		elseif entry.group == "prdmana" then
			personalPower.mana = entry.alpha
		end
	end

	-- After the rows' levels: the power bars and the mana bar follow them.
	-- (Display off: its bars let go once, then nothing.)
	function personalPower.AfterFade(displayOff)
		if displayOff and personalPower.easing then
			-- (Its rows are out of the pass: nothing else lets the ease go.)
			ns.EndSecretEase(personalPower.easing)
			personalPower.easing, personalPower.secretEase, personalPower.secret = nil, nil, nil
		end
		if personalPower.standIn and (not displayOff or next(held)) then
			personalPower.Apply()
		end
		if ns.FadePersonalMana and (not displayOff or not personalPower.manaLetGo) then
			ns.FadePersonalMana(personalPower.health, personalPower.mana)
		end
		personalPower.manaLetGo = displayOff or nil
	end

	-- Where the resource row's bars are, for the Why window (its stand-in has no size):
	-- whether any is drawn, then the box round those whose place can be read, in screen
	-- pixels (left, bottom, width, height), nil with none.
	local box = {}
	local function Read(value)
		return value ~= nil and not (issecretvalue and issecretvalue(value))
	end
	local function Around(bar)
		if not ns.Flag(bar:IsVisible()) then return end
		box.drawn = true
		local left, bottom, width, height = bar:GetRect()
		local scale = bar:GetEffectiveScale()
		if not (Read(left) and Read(bottom) and Read(width) and Read(height) and Read(scale)) then return end
		local right, top = (left + width) * scale, (bottom + height) * scale
		left, bottom = left * scale, bottom * scale
		box.left, box.right = math.min(box.left or left, left), math.max(box.right or right, right)
		box.bottom, box.top = math.min(box.bottom or bottom, bottom), math.max(box.top or top, top)
	end
	function ns.PersonalPowerPlace()
		wipe(box)
		if personalPower.standIn and personalPower.displayOn then EachPowerBar(Around) end
		if not box.left then return box.drawn or false end
		return true, box.left, box.bottom, box.right - box.left, box.top - box.bottom
	end

	-- For /cine debug plates: the two rows' fades and the power bars found.
	function ns.DescribePersonalPower()
		if not personalPower.standIn then
			return "no personal resource bars on this client"
		end
		local names = {}
		-- (A secret alpha or name formats to a secret string, which concat refuses.)
		local function Plain(ok, value)
			return ok and not (issecretvalue and issecretvalue(value)) and value ~= nil
		end
		EachPowerBar(function(bar)
			local okName, name = pcall(bar.GetDebugName, bar)
			local okAlpha, alpha = pcall(bar.GetAlpha, bar)
			names[#names + 1] = (Plain(okName, name) and tostring(name):match("[^.]*%.?[^.]+$") or "?") .. " "
				.. (Plain(okAlpha, alpha) and ("%.2f"):format(alpha) or (okAlpha and "secret" or "?"))
				.. (held[bar] and " (ours)" or "")
		end)
		-- (And the nameplate driver's bars wherever they are, by their parents.)
		local driver = {}
		for field, bar in pairs(type(_G.NamePlateDriverFrame) == "table" and _G.NamePlateDriverFrame or {}) do
			if NamedLikePower(field) and type(bar) == "table" and bar.GetParent then
				local okParent, parent = pcall(function() return bar:GetParent():GetDebugName() end)
				driver[#driver + 1] = field .. " in " .. (Plain(okParent, parent) and tostring(parent) or "?")
			end
		end
		local frame, plate = Roots()
		return ("health row %.2f, resource row %.2f, mana row %.2f, frame %s, plate %s, bars: %s; driver: %s"):format(
			personalPower.health, personalPower.level, personalPower.mana, frame and (ns.Flag(frame:IsShown()) and "shown" or "hidden") or "none",
			plate and "up" or "none", #names > 0 and table.concat(names, ", ") or "NONE found",
			#driver > 0 and table.concat(driver, ", ") or "none")
	end
end

-- The master switches changing (on their pages, or with a profile): frames
-- no longer handled are let go, and switched back on they're picked up and
-- fade from now. Looked at each frame.
local switchesWere = {}
-- (The two lists, made once: a new table every pass was garbage. Inert plan
-- 2026-12-03. On tickTables: this file is at Lua's 200 locals.)
tickTables.switchLists = { ns.HANDLE_SWITCHES, ns.SHOW_IN_SWITCHES }
local function SyncSwitches()
	local changed, turnedOn = false, false
	for _, list in ipairs(tickTables.switchLists) do
		for _, key in ipairs(list) do
			local on = ns.db[key] ~= false and (list ~= ns.HANDLE_SWITCHES or ns.db[key]) and true or false
			if switchesWere[key] ~= nil and switchesWere[key] ~= on then
				changed = true
				turnedOn = turnedOn or on
			end
			switchesWere[key] = on
		end
	end
	-- (The Gamepad page's Show tab, over the gamepad frames' rows: off, they're
	-- let go too, GroupHandled. Audit 2026-11-25.)
	local padShow = ns.PageOn("tabOn:Gamepad/tab:1")
	if switchesWere["audit:padShow"] ~= nil and switchesWere["audit:padShow"] ~= padShow then
		changed, turnedOn = true, turnedOn or padShow
	end
	switchesWere["audit:padShow"] = padShow
	-- (Menus & Info's Show in off: its XP and rep bars are the Gamepad page's
	-- rows' in gamepad mode, let go out of it, ns.ShowInSectionOn. Only asked
	-- with it off.)
	local padBars = ns.db.showInInterface == false and ns.IsGamePadOn() or false
	if switchesWere.padBars ~= nil and switchesWere.padBars ~= padBars then
		changed, turnedOn = true, turnedOn or padBars
	end
	switchesWere.padBars = padBars
	-- (The totem timers' row given its own settings, or back to following the
	-- Player frame: apart from it or not, at once. One table read a pass.)
	local timersApart = ns.TotemTimersApart()
	if switchesWere.timersApart ~= timersApart then
		switchesWere.timersApart = timersApart
		ns.RefreshDetached()
	end
	-- (The Cooldown Manager page and its tracked buffs' tabs: its rings and
	-- stack counts started or stopped as they flip. Audit 2026-11-25.)
	local cdm = (ns.PageOn("handleCooldowns") and 1 or 0) + (ns.CdmTabOff("buffs") and 0 or 2)
		+ (ns.CdmTabOff("bars") and 0 or 4)
	if switchesWere["audit:cdm"] ~= nil and switchesWere["audit:cdm"] ~= cdm then
		if ns.ApplyCooldownRing then ns.ApplyCooldownRing() end
		if ns.ApplyCooldownStacks then ns.ApplyCooldownStacks() end
	end
	switchesWere["audit:cdm"] = cdm
	-- (A frame's key pressed, Keybinds page: its frames handled, page off or not.)
	local force = ns.frameForceStamp or 0
	if switchesWere.frameForce ~= nil and switchesWere.frameForce ~= force then
		changed, turnedOn = true, true
	end
	switchesWere.frameForce = force
	-- (Another addon taking frames over or giving them back: ns.FrameYieldedTo.)
	local yieldStamp = ns.frameYieldStamp or 0
	if switchesWere.frameYield ~= nil and switchesWere.frameYield ~= yieldStamp then
		changed, turnedOn = true, true
	end
	switchesWere.frameYield = yieldStamp
	if not changed then
		return
	end
	for i = #ns.managed, 1, -1 do
		local entry = ns.managed[i]
		if not GroupHandled(entry.group, entry.name) then
			RemoveFrame(entry.frame)
		elseif ns.FrameYieldedTo(entry.frame) then
			RemoveFrame(entry.frame, true)
		end
	end
	if not GroupHandled("cooldowns") or not ns.PageOn("handleCooldowns") then
		ReleaseReadyIcons() -- (the "Only when ready in combat" icons)
	end
	if not GroupHandled("prd") then
		ns.SetPersonalPlateAlpha(1) -- (Forever's: your own nameplate)
	end
	-- (Resting, no row able to fade a frame: none picked up, ns.FramesPassWanted
	-- below picks them all up as it wakes.)
	if turnedOn and not ns.framesResting then
		ns.BuildManagedList()
	end
end
ns.SyncSwitches = SyncSwitches

-- On but unchanged costs nothing (the user, 2026-12-03; Tools/inert-plan.md):
-- with no row able to fade a frame (every row of every page that fades
-- frames Always, no rule over it), the frames' pass, the frame scan and the
-- pass's wake events rest, and every frame is let go once, its own alpha
-- back, as with the HUD's switch off. ns.AnyRowFades: that answer, kept
-- (ns.SettingsGate, Core.lua). The rest that fades without a row (Ultra
-- immersive, the death fade, a frame's key, unit frame parts hidden, a
-- profile's preview or layout fade, the welcome window's demo) wakes it as it
-- comes, asked by the tick (Core.lua) from what it has already.
do
	-- (Kept, made once: the rows' frames and groups that are up whatever
	-- happens, each for gamepad mode off [1] and on [2].)
	local up = { { frames = {}, groups = {} }, { frames = {}, groups = {} } }
	local function Covered(set, entry, ownParty)
		local name = entry.name
		if name and ns.CHAT_PART_ROW[name] then
			return set.frames[name] and set.groups.chat or false
		end
		if name and set.frames[name] then return true end
		return set.groups[ownParty and entry.rspGroup or entry.group] or false
	end
	-- (The frames the game shows only now and then: the possess bar, the quest
	-- timer and the queue eye, which no row covers, and the damaged gear
	-- figure, whose row has a rule to start with, "not camera". Hidden, none
	-- is there to fade, so they don't keep the pass awake: with every row
	-- Always it never rested for them. Asked again as one shows or hides, its
	-- own OnShow and OnHide. Fix card 2026-12-12-frames-rest-now-and-then.md.)
	local NOW_AND_THEN = {
		{ name = "PossessActionBar", group = "bars" },
		{ name = "QueueStatusButton", group = ns.isRetail and "bars" or "minimap" },
		{ name = "DurabilityFrame", group = "misc" },
		not ns.isRetail and { name = "QuestTimerFrame", group = "questtimer" } or nil, -- (retail has none)
	}
	for _, each in ipairs(NOW_AND_THEN) do NOW_AND_THEN[each.name] = each end
	local watched = setmetatable({}, { __mode = "k" }) -- frame -> its record, once hooked
	-- (Whether it's hidden now, and watched for the change. A secret answer: no.)
	local function Away(each)
		local frame = _G[each.name]
		if not frame then return true end
		if not frame.HookScript or not frame.IsVisible or IsForbidden(frame) then return false end
		if not watched[frame] then
			watched[frame] = each
			local function Changed()
				ns.AnyRowFadesAgain()
				-- (Resting, it was let go at full alpha: picked up and put right
				-- at once, not faded out from full. ns.FramesPassWanted.)
				if ns.framesResting and not Away(each) and ns.AnyRowFades() then
					each.snap = true
					ns.framesWake = ns.framesWake or "a frame shown"
					if ns.WakeTick then ns.WakeTick("a frame shown") end
				end
			end
			ns.TimedHookScript("Frames.lua", frame, "OnShow", Changed)
			ns.TimedHookScript("Frames.lua", frame, "OnHide", Changed)
		end
		local visible = frame:IsVisible()
		if issecretvalue and issecretvalue(visible) then return false end
		return visible ~= true
	end
	-- (A row with only such frames, all hidden.)
	local function RowAway(item)
		for _, name in ipairs(item.frames or NO_DEFAULTS) do
			if not NOW_AND_THEN[name] or not Away(NOW_AND_THEN[name]) then return false end
		end
		return item.frames ~= nil and item.frames[1] ~= nil
	end
	-- (Whether any row could fade a frame. When unsure: yes.)
	local function RowsCouldFade()
		local db = ns.db
		if not db then return true end
		if not ns.AnyFramePageOn() then return false end
		-- (Added frames: no Always of their own, Advanced Frames page.)
		if db.handleAddonFrames and next(db.extraFrames or NO_DEFAULTS) then return true end
		-- (The Swing timer page's unused bars, faded in CineMode and out.)
		if ns.PageOn("handleSwing") and (db.swingHideOffHand or db.swingSmartShow) then return true end
		for _, set in ipairs(up) do
			wipe(set.frames)
			wipe(set.groups)
		end
		for _, item in ipairs(ns.COMBAT_SHOW) do
			-- (A row of a section that's off fades nothing: its frames aren't handled.)
			local handled = item.groups == nil
			for _, group in ipairs(item.groups or NO_DEFAULTS) do
				if GroupHandled(group) then handled = true end
			end
			if handled then
				if not ns.AlwaysTickOn(item.key) and not RowAway(item) then return true end
				for mode, set in ipairs(up) do
					if not (mode == 1 and item.gamepadOnly) and not (mode == 2 and item.notGamepad) then
						for _, name in ipairs(item.frames or NO_DEFAULTS) do set.frames[name] = true end
						for _, group in ipairs(item.groups or NO_DEFAULTS) do set.groups[group] = true end
					end
				end
			end
		end
		-- (Every frame found so far up by a row, in gamepad mode and out: one
		-- with no row, or a row that's off now, would fade in CineMode.)
		local ownParty = db.raidStylePartySame == false
		for _, entry in ipairs(ns.managed) do
			local follows = followsRow[entry.frame]
			if follows and ownParty and (entry.rspGroup or entry.rsParty) then
				follows = ns.RAID_STYLE_PARTY[follows] or follows
			end
			for _, set in ipairs(up) do
				if not Covered(set, entry, ownParty) or (follows and not set.groups[follows]) then
					if follows or not NOW_AND_THEN[entry.name or ""] or not Away(NOW_AND_THEN[entry.name]) then
						return true
					end
				end
			end
		end
		-- (Resting, none of them is in ns.managed: each looked at by name.)
		for _, each in ipairs(NOW_AND_THEN) do
			if GroupHandled(each.group, each.name) and not (Covered(up[1], each) and Covered(up[2], each)) and not Away(each)
				and not db.ignoredFrames[each.name] and not leftAlone[each.name]
				and not ns.FrameYieldedTo(_G[each.name]) then
				return true
			end
		end
		return false
	end
	-- (An error in it: yes, as before. The gate's own says no.)
	local AnyRowFades, AnyRowFadesAgain = ns.SettingsGate(function()
		local ok, fades = pcall(RowsCouldFade)
		return not ok or fades
	end)
	ns.AnyRowFades, ns.AnyRowFadesAgain = AnyRowFades, AnyRowFadesAgain
	-- (Resting, the switches are still looked at as the settings change: the
	-- Cooldown Manager page's tabs start and stop its rings there.)
	local SwitchesSynced = ns.SettingsGate(function() SyncSwitches() return true end)
	ns.framesResting = false
	ns.framesRests = 0 -- (times it rested: the offline matrix)
	-- (immersive: Chat Cam's Ultra immersive now, from the tick. Every check a
	-- field or a kept answer: asked every tick.)
	function ns.FramesPassWanted(immersive)
		if AnyRowFades() or immersive or ns.frameForceOn or ns.layoutFadeUntil or ns.previewRows or ns.fadeDemo
			or not ns.framesSettled or (ns.scene and ns.scene.dead) or ns.whyPicking
			or (ns.AnyUnitPartHidden and ns.AnyUnitPartHidden()) then
			if ns.framesResting then
				ns.framesResting = false
				if ns.FramesWakeEvents then ns.FramesWakeEvents(true) end
				ns.framesWake = "rows" -- (a whole pass at once)
				ns.BuildManagedList()
				for _, entry in ipairs(ns.managed) do
					local each = NOW_AND_THEN[entry.name or ""]
					if each and each.snap then entry.snapTo = true end
				end
				for _, each in ipairs(NOW_AND_THEN) do each.snap = nil end
			end
			return true
		end
		-- (Put back once: every frame let go, as the HUD's switch off does. And
		-- again for any a scan or a switch picked up meanwhile.)
		if not ns.framesResting or ns.managed[1] then
			if not ns.framesResting then
				ns.framesResting = true
				ns.framesRests = ns.framesRests + 1
				if ns.FramesWakeEvents then ns.FramesWakeEvents(false) end
			end
			for i = #ns.managed, 1, -1 do
				RemoveFrame(ns.managed[i].frame)
			end
			ns.SetPersonalPlateAlpha(1) -- (Forever's: your own nameplate)
			-- (What only the pass lets go of, with its rows: the personal
			-- resource display's power and mana bars, and the chat windows'
			-- button columns. They stayed hidden till a reload, on a switch to
			-- Blank Slate from CineMode. Fix card 2026-12-12-frames-rest-let-go.md.)
			personalPower.health, personalPower.level, personalPower.mana, personalPower.secret = 1, 1, 1, nil
			personalPower.AfterFade(not personalPower.displayOn)
			for _, name in ipairs(ns.CHAT_BUTTON_COLUMNS) do
				local column = _G[name]
				if column and not IsForbidden(column) then ns.FadeRelative(column, 1) end
			end
		end
		SwitchesSynced()
		return false
	end
end

-- (The icons' check asked for at once: UpdateReadyOnly below. On ns: this
-- file is near Lua's 200 locals.)
ns.readyPace = { due = true }
ns.Guard(function()
	local watch = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",
		"SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		pcall(watch.RegisterEvent, watch, event)
	end
	pcall(watch.RegisterUnitEvent, watch, "UNIT_AURA", "player")
	-- (And the tick's second half asked to run, while a mode of the icons'
	-- is on: it waits on changes since 2026-12-07.)
	watch:SetScript("OnEvent", function()
		ns.readyPace.due = true
		if ns.readyPace.any and ns.RestAt then ns.RestAt(GetTime(), "ready icons: an event") end
	end)
end)

-- The Cooldown Manager page's "Use the spell's cooldown, not its buff"
-- (db.cooldownSpellNotBuff). While a buff of a spell's is up, the game shows
-- the buff on its icon in the spell bars (Read Leyline: Attuned's picture and
-- its hour). Ticked, every icon shows its spell's own picture and cooldown
-- instead: put back each time the game sets the icon (hooked, once it's
-- ticked), and on each look at the icons. Unticked, the game's own comes
-- back the next time it sets the icon.
do
	local hooked = setmetatable({}, { __mode = "k" }) -- icon -> true
	local applying = false
	local GetTexture = (C_Spell and C_Spell.GetSpellTexture) or _G.GetSpellTexture
	local SETTERS = { "SetCooldown", "SetCooldownFromDurationObject", "SetCooldownDuration",
		"SetCooldownFromExpirationTime" }

	-- (In fights whether it's a buff may be secret: then its aura's ID says.)
	local function ShowsBuff(icon)
		local fromAura = icon.wasSetFromAura
		if Secret(fromAura) then return type(icon.auraInstanceID) == "number" end
		return fromAura == true
	end

	-- (Each spell's row, else its bar's: ns.CooldownRowSetting. The bar an
	-- icon is in kept as it's looked at, for its hooks.)
	local groupOfIcon = setmetatable({}, { __mode = "k" }) -- icon -> its bar's group

	-- A spell with no cooldown of its own (a DoT: Corruption, Immolate) is
	-- left to the game: its "buff" is its debuff on the target, with the time
	-- left and the countdown, and the spell's cooldown swapped in was nothing
	-- but the global cooldown's flick. (A player's report 2026-11-20: no
	-- numbers on a warlock's DoTs; /cine debug dotnumbers, Forever.) Known
	-- once read plainly, out of a fight; not known yet, swapped as before.
	local noCooldown = {} -- spell ID -> true (none of its own) or false
	local function OwnCooldown(id)
		if type(id) ~= "number" then return true end
		local known = noCooldown[id]
		if known == nil and GetSpellBaseCooldown then
			local ok, base = pcall(GetSpellBaseCooldown, id)
			if ok and type(base) == "number" and not Secret(base) then
				local charges = C_Spell and C_Spell.GetSpellCharges
				local okCharges, info = false, nil
				if charges then okCharges, info = pcall(charges, id) end
				local max = okCharges and type(info) == "table" and info.maxCharges
				local many = type(max) == "number" and not Secret(max) and max > 1
				known = base <= 0 and not many
				noCooldown[id] = known
			end
		end
		return not known
	end
	-- (The row's Shows: false the buff or DoT (the game's), true the spell's
	-- own cooldown in its place, "both" the DoT left to the game with the
	-- cooldown drawn over it, UI/CooldownBoth.lua; 2026-11-25.)
	function ns.CooldownNoBuffOn(id, group)
		return ns.CooldownRowSetting("notBuff", id, group) == true and OwnCooldown(id) and true or false
	end
	function ns.CooldownBothOn(id, group)
		return ns.CooldownRowSetting("notBuff", id, group) == "both" and OwnCooldown(id) and true or false
	end
	ns.CooldownOwnCooldown = OwnCooldown

	local function Apply(icon, id)
		if applying or not ShowsBuff(icon) then return end
		applying = true
		local art, swipe = icon.Icon, icon.Cooldown
		if type(art) == "table" and art.SetTexture and GetTexture then
			local ok, file = pcall(GetTexture, id)
			if ok and type(file) ~= "nil" then pcall(art.SetTexture, art, file) end
		end
		if type(swipe) == "table" and swipe.SetCooldown then
			local start, duration = SpellCooldown(id)
			if start then
				if Recharging(start, duration, GetTime()) then
					pcall(swipe.SetCooldown, swipe, start, duration)
				else
					pcall(swipe.Clear, swipe)
				end
			elseif C_Spell and C_Spell.GetSpellCooldownDuration and swipe.SetCooldownFromDurationObject then
				-- (Secret in a fight: the game's duration, which takes a secret.)
				local ok, length = pcall(C_Spell.GetSpellCooldownDuration, id)
				if ok and type(length) ~= "nil" then
					pcall(swipe.SetCooldownFromDurationObject, swipe, length, true)
				end
			end
		end
		applying = false
	end

	local function Handled()
		return ns.db and GroupHandled("cooldowns") and ns.PageOn("handleCooldowns")
	end

	-- (Its tooltip too: the spell's, not the buff's. Put back as the game
	-- shows it, and each time the game sets the tooltip again while it's up,
	-- the buff's time ticking down.)
	local function FixTooltip(icon)
		if applying or not Handled() or not ShowsBuff(icon) then return end
		local tip = _G.GameTooltip
		if not tip or tip:GetOwner() ~= icon then return end
		local id = ItemSpell(icon) or iconSpell[icon]
		if not id or not ns.CooldownNoBuffOn(id, groupOfIcon[icon]) then return end
		applying = true
		pcall(tip.SetSpellByID, tip, id)
		applying = false
	end
	local TOOLTIP_SETTERS = { "SetUnitBuffByAuraInstanceID", "SetUnitAuraByAuraInstanceID", "SetUnitBuff",
		"SetUnitAura", "SetSpellByID" }
	local tooltipHooked = false
	local function HookTooltip()
		local tip = _G.GameTooltip
		if tooltipHooked or not tip then return end
		tooltipHooked = true
		local function Again(self)
			local owner = self:GetOwner()
			if owner and hooked[owner] then FixTooltip(owner) end
		end
		Again = ns.Profiled("Cooldown no-buff: tooltip set (hook)", Again)
		for _, name in ipairs(TOOLTIP_SETTERS) do
			if type(tip[name]) == "function" then ns.TimedHook("Frames.lua", tip, name, Again) end
		end
	end

	local function Hook(icon)
		if hooked[icon] then return end
		hooked[icon] = true
		HookTooltip()
		if icon.HookScript then
			icon:HookScript("OnEnter", function(self) FixTooltip(self) end)
		end
		local function Again()
			if applying or not Handled() then
				return
			end
			-- (A pooled icon can come back for another spell: asked again.)
			local id = ItemSpell(icon) or iconSpell[icon]
			if id and ns.CooldownNoBuffOn(id, groupOfIcon[icon]) then Apply(icon, id) end
		end
		Again = ns.Profiled("Cooldown no-buff: icon art or swipe set (hook)", Again)
		local art, swipe = icon.Icon, icon.Cooldown
		if type(art) == "table" and type(art.SetTexture) == "function" then
			ns.TimedHook("Frames.lua", art, "SetTexture", Again)
		end
		if type(swipe) == "table" then
			for _, name in ipairs(SETTERS) do
				if type(swipe[name]) == "function" then ns.TimedHook("Frames.lua", swipe, name, Again) end
			end
		end
	end

	function ns.CooldownNoBuff(icon, id, group)
		groupOfIcon[icon] = group
		if not ns.CooldownNoBuffOn(id, group) then return end
		Hook(icon)
		Apply(icon, id)
	end
end

local UpdateReadyOnly
do
-- (Each pass's icons looked at by one function made once, with the pass's
-- time and whether you're in a fight.)
local passNow, passInCombat
local function ReadyTarget(icon, id, bar)
	-- (Paused by the dev copy's /cine debug euicd: every icon back to full.)
	if ns.cooldownFadePaused then return end
	local buffGroup = ns.COOLDOWN_BUFF_GROUPS[bar]
	if buffGroup then
		if not ns.CooldownBuffShows(ns.CooldownBuffMode(id, buffGroup), passInCombat, icon) then
			readyTargets[icon] = 0
		end
		return
	end
	ns.CooldownNoBuff(icon, id, ns.COOLDOWN_BAR_GROUPS[bar])
	local mode, _, power, earlyOn, seconds, anyTime = ns.CooldownSpellMode(id, ns.COOLDOWN_BAR_GROUPS[bar])
	if mode == "ready" then
		-- (Out of fights faded, unless its Out of fights is ticked: then as in one.)
		readyTargets[icon] = ((passInCombat or anyTime) and IconShows(icon, id, passNow, power, earlyOn, seconds))
			and 1 or 0
	elseif mode == "recharge" then
		local left = IconTimeLeft(icon, id, passNow) -- (not knowing: faded)
		readyTargets[icon] = (left and left > 0) and 1 or 0
	elseif mode == "proc" then
		readyTargets[icon] = ns.SpellGlowing(id, icon) and 1 or 0
	elseif mode == "missing" then
		-- (Its aura on you or your target: the game's icon holds it, its type
		-- plain in fights: rule forever.cooldownviewer.tracked-dot-follows-target.)
		readyTargets[icon] = ns.CooldownBuffActive(icon) and 0 or 1
	elseif mode == "never" then
		readyTargets[icon] = 0
		return -- (Never: hidden, its flash too)
	end
	-- (Flashing as its cooldown ends: shown for it, whatever its mode.)
	if readyTargets[icon] == 0 and ns.CooldownIconFlashing(icon) then
		readyTargets[icon] = 1
	end
end
-- (In the tick's second half, Core.lua's tickRest: in the frames' half it
-- stacked with GetCombatShownFrames' pass into 5 ms frames. SyncSwitches
-- stays in ns.UpdateFrames.)
local viewersUp, viewersAskedAt = true, -math.huge
local readyCenteredAt = -math.huge
function UpdateReadyOnly(elapsed, now)
	-- (Counted for Dev/PerfTest.lua step 15: calls, and full walks below.)
	ns.readyPace.calls = (ns.readyPace.calls or 0) + 1
	local wasMoving = ns.readyPace.moving
	ns.readyPace.moving = false -- (set again below while something moves)
	if not GroupHandled("cooldowns") or not ns.PageOn("handleCooldowns") then
		return
	end
	-- (The game's Cooldown Manager off: nothing to do, once nothing's left
	-- fading back. Asked as often as the icons are: its bars can be set to
	-- show only in fights, and must be caught as they come up.)
	if now - viewersAskedAt >= (ns.SlowChecks() and 0.5 or 0.1) then
		viewersAskedAt = now
		viewersUp = ns.CooldownViewersShown()
	end
	if not viewersUp and not next(readyAlpha) then
		return
	end
	-- (Ten times a second in a fight, where When ready icons come up as
	-- their time nears. Out of one, three: what changes an icon there, a
	-- cooldown starting, a buff, a proc, a flash, the fight itself, asks at
	-- once, ns.readyPace.due.)
	local pace = ns.readyPace
	local fight = (InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))) and true or false
	-- (Performance mode's Cooldown icons lever, PerfMode.lua: the looks below twice as far apart.)
	local stretch = ns.PerfStretch("perfReadyIcons")
	-- (ns.perfOld.ready: the loops every call as before 2026-12-03, for the
	-- old-vs-new test (Tools/offline/cooldowngrid.lua) and /cine debug perf.)
	local old = ns.perfOld and ns.perfOld.ready
	local passRan = false
	-- (Once a second while the "in case" checks may slow, ns.SlowChecks.)
	if pace.due or fight ~= pace.fight
		or now - readyCheckedAt >= (fight and 0.1 or (ns.SlowChecks() and 1 or 0.3)) * stretch then
		passRan = true
		pace.due, pace.fight = nil, fight
		readyCheckedAt = now
		-- (Last pass's targets, to tell whether this one changed any: Close the
		-- gaps places the bars again only then, below. On pace: no new locals.)
		local last = pace.lastTargets
		if not last then last = {} pace.lastTargets = last end
		wipe(last)
		for icon, target in pairs(readyTargets) do last[icon] = target end
		wipe(readyTargets)
		local db = ns.db
		local any = next(db.cooldownReadyOnly) or next(db.cooldownRechargeOnly) or next(db.cooldownProcOnly)
			or next(db.cooldownMissingOnly) or next(db.cooldownNeverShow) or next(db.cooldownBuffMode) or ns.CooldownRowAny("notBuff") or ns.CooldownRulesAny()
		for _, group in pairs(ns.COOLDOWN_BAR_GROUPS) do
			any = any or ns.CooldownGroupSettings(group) ~= "always"
		end
		for _, group in pairs(ns.COOLDOWN_BUFF_GROUPS) do
			any = any or ns.CooldownGroupSettings(group) ~= "always"
		end
		pace.passes = (pace.passes or 0) + 1
		pace.nextAt, pace.poll = nil, false
		pace.any = any and true or false
		if any then
			pace.walks = (pace.walks or 0) + 1
			passNow, passInCombat = now, InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
			EachCooldownIcon(ReadyTarget)
		end
		-- (The tick's second half runs on changes since 2026-12-07, not on a
		-- clock: the next look is asked for. At the soonest cooldown's end (no
		-- event as one ends: ns.CooldownSpellFlash's comment); at this pace
		-- while an icon's time can't be read (secret in fights) or waits on
		-- power (no event per spell); none with no mode on.)
		if ns.RestAt and not (ns.perfOld and ns.perfOld.restEvent) then
			local at = any and pace.nextAt or nil
			if any and pace.poll then
				local poll = now + (fight and 0.1 or (ns.SlowChecks() and 1 or 0.3)) * stretch
				if at == nil or poll < at then at = poll end
			end
			ns.RestAt(at and at + 0.01 or nil, "ready icons: next look")
		end
		-- (Centered bars: placed again as the game lays a bar out, its own
		-- hook, or a tracked buff shows or hides, theirs. With no spell or bar
		-- on a mode of its own, no icon comes or goes by our fade, so only
		-- once a second, in case. With one, only when a target changed: every
		-- pass placed every bar again, 10 a second in fights, mostly where
		-- they were. /perf 2026-12-03.)
		local changed = old
		if any and not changed then
			for icon, target in pairs(readyTargets) do
				if last[icon] ~= target then changed = true break end
			end
			if not changed then
				for icon in pairs(last) do
					if readyTargets[icon] == nil then changed = true break end
				end
			end
		end
		if (any and (changed or pace.recenter)) or now - readyCenteredAt >= 1 then
			readyCenteredAt, pace.recenter = now, nil
			pace.centered = (pace.centered or 0) + 1 -- (counted for the tests and /cine debug perf)
			ns.CenterCooldownIcons()
		end
		for icon, target in pairs(readyTargets) do
			if target < 1 and not readyAlpha[icon] then
				readyAlpha[icon] = 1
			end
		end
	end
	-- (Slid only while one is on its way, or an alpha it waits on moves:
	-- ns.CenterCooldownIcons sets pace.slide as it gives goals.)
	if old or pace.slide or wasMoving then
		pace.slide = ns.SlideCooldownIcons(elapsed)
	end
	-- (Re-applied at each pass while faded, in case the game sets it; between
	-- passes only while one is on its way to its target. Back to full, and
	-- unticked or reused for another spell, it's left alone again.)
	local moving = false
	if old or passRan or wasMoving then
		for icon, alpha in pairs(readyAlpha) do
			local target = readyTargets[icon] or 1
			if old or passRan or alpha ~= target then
				alpha = ns.Approach(alpha, target, elapsed, target > alpha and READY_FADE_IN or READY_FADE_OUT)
				if not IsForbidden(icon) then
					icon:SetAlpha(alpha)
				end
				readyAlpha[icon] = alpha < 1 and alpha or nil
			end
			if alpha ~= target and alpha < 1 then moving = true end
		end
	end
	-- (Core.lua's idleTick.RestMoving: every tick while this moves.)
	pace.moving = moving or (pace.slide and true) or false
end
end
-- (Not wrapped in ns.Profiled: Core.lua's Step already times it under this
-- name, and both under one name read as two calls a tick.)
function ns.UpdateReadyOnly(elapsed)
	UpdateReadyOnly(elapsed, GetTime())
end
-- (An icon's per-spell fade, for the dev copy's tests: its target, 0 or 1,
-- and its alpha while not full.)
function ns.CooldownReadyState(icon)
	return readyTargets[icon], readyAlpha[icon]
end

-- The Cooldown Manager page's Flash (ns.CooldownSpellFlash, any mode): as a
-- spell's cooldown ends, its icon in the Essential or Utility bar pulses
-- bright for a few seconds, shown while it does even if its mode fades it
-- (UpdateReadyOnly asks ns.CooldownIconFlashing). The icons are looked at ten
-- times a second while any is set; an icon flashes only if it was seen
-- recharging (the GCD doesn't count) with the same spell. Its style is the
-- page's, for all of them (db.cooldownFlashTime, Glow, Grow, Border and its
-- color): Grow draws the spell's picture over the icon, swelling and
-- shrinking with each beat (the game's icon itself isn't scaled: that would
-- move it in its bar).
do
	local FLASH_PULSE, FLASH_GROW, FLASH_OUT, BORDER = 0.6, 0.2, 0.3, 2 -- (sec a beat, grown by, fading out; px)
	local wasRecharging = setmetatable({}, { __mode = "k" }) -- icon -> its spell, while seen recharging
	local flashUntil = {} -- icon -> when its flash ends
	local flashSpell = {} -- icon -> the spell it's flashing for
	local flashes = setmetatable({}, { __mode = "k" }) -- icon -> its flash frame
	local checkedAt, passNow = 0, 0
	local GetIcon = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture

	local function Flash(icon)
		local flash = flashes[icon]
		if not flash then
			local ok, holder = pcall(CreateFrame, "Frame", nil, icon)
			if not ok then return nil end
			flash = holder
			-- (Centered and sized, not on its corners: scaled, it grows about its middle.)
			flash:SetPoint("CENTER")
			flash:SetFrameLevel(icon:GetFrameLevel() + 5)
			flash.art = flash:CreateTexture(nil, "ARTWORK")
			flash.art:SetAllPoints()
			flash.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			flash.glow = flash:CreateTexture(nil, "OVERLAY")
			flash.glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
			flash.glow:SetBlendMode("ADD")
			flash.glow:SetAllPoints()
			flash.edges = {}
			for i, sides in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
				{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
				local edge = flash:CreateTexture(nil, "OVERLAY", nil, 1)
				edge:SetPoint(sides[1])
				edge:SetPoint(sides[2])
				if i <= 2 then edge:SetHeight(BORDER) else edge:SetWidth(BORDER) end
				flash.edges[i] = edge
			end
			flashes[icon] = flash
		end
		return flash
	end

	-- Puts an icon's flash in its look for this frame (left: sec till it ends).
	local function Draw(icon, flash, left)
		local db = ns.db
		local okW, w, h = pcall(icon.GetSize, icon)
		if okW and not Secret(w, h) and type(w) == "number" and w > 0 then
			flash:SetSize(w, h)
		end
		-- (A smooth beat, 0 to 1 and back, starting at 0.)
		local into = (db.cooldownFlashTime or 3) - left
		local beat = 0.5 - 0.5 * math.cos(into / FLASH_PULSE * 2 * math.pi)
		local grow = db.cooldownFlashGrow and flashSpell[icon] and GetIcon
		if grow then
			local ok, texture = pcall(GetIcon, flashSpell[icon])
			grow = ok and texture ~= nil
			if grow then flash.art:SetTexture(texture) end
		end
		flash.art:SetShown(grow and true or false)
		flash:SetScale(grow and 1 + FLASH_GROW * beat or 1)
		flash.glow:SetShown(db.cooldownFlashGlow and true or false)
		flash.glow:SetAlpha(0.15 + 0.85 * beat)
		local r, g, b = db.cooldownFlashR or 1, db.cooldownFlashG or 0.82, db.cooldownFlashB or 0
		-- (Round icons (round action buttons, ActionBarStyle.lua): the picture
		-- and glow cut round, and a ring for the border in place of its lines.)
		local mask, ring
		if ns.CooldownRoundArt then mask, ring = ns.CooldownRoundArt(BORDER) end
		if mask and not flash.mask then
			flash.mask = flash:CreateMaskTexture()
			flash.mask:SetAllPoints()
			flash.ring = flash:CreateTexture(nil, "OVERLAY", nil, 1)
			flash.ring:SetAllPoints()
		end
		if mask and flash.maskArt ~= mask then
			flash.maskArt = mask
			flash.mask:SetTexture(mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		end
		if flash.mask and (mask ~= nil) ~= (flash.masked or false) then
			flash.masked = mask ~= nil
			for _, texture in ipairs({ flash.art, flash.glow }) do
				if mask then texture:AddMaskTexture(flash.mask) else texture:RemoveMaskTexture(flash.mask) end
			end
		end
		local border = db.cooldownFlashBorder and true or false
		for _, edge in ipairs(flash.edges) do
			edge:SetColorTexture(r, g, b, 1)
			edge:SetShown(border and not ring)
		end
		if flash.ring then
			if ring then
				flash.ring:SetTexture(ring)
				flash.ring:SetVertexColor(r, g, b, 1)
			end
			flash.ring:SetShown(border and ring ~= nil)
		end
		flash:SetAlpha(math.min(1, left / FLASH_OUT))
		flash:Show()
	end

	-- (An icon whose own ready call is hooked (Ready, below) isn't looked at:
	-- the Cooldown Manager says when it's ready.)
	-- (One table: this file's main chunk is at Lua's 200 locals. icon: icon ->
	-- true, its TriggerAvailableAlert hooked; bar: hooked icon -> its bar;
	-- viewer: bar -> its Layout hooked; unhookable: icons with Flash on and no
	-- such call, counted at the last walk; at: when that was.)
	local ready = { icon = setmetatable({}, { __mode = "k" }), bar = setmetatable({}, { __mode = "k" }), viewer = {},
		unhookable = 0, at = -math.huge }
	local function Look(icon, id, bar)
		if ready.icon[icon] and not ready.poll[icon] then return end
		local group = ns.COOLDOWN_BAR_GROUPS[bar]
		if not group then return end
		if not ns.CooldownSpellFlash(id, group) then
			wasRecharging[icon] = nil
			return
		end
		local left = IconTimeLeft(icon, id, passNow)
		if left == nil then return end -- (can't tell: as it was)
		if left > 0 then
			wasRecharging[icon] = id
		elseif wasRecharging[icon] then
			if wasRecharging[icon] == id then
				flashUntil[icon], flashSpell[icon] = passNow + (ns.db.cooldownFlashTime or 3), id
				ns.readyPace.due = true -- (its icon shown for it at once: UpdateReadyOnly)
			end
			wasRecharging[icon] = nil
		end
	end

	-- (Any spell or group with Flash on.)
	local function AnyFlash()
		if ns.db.cooldownFlash == false then return false end -- (the page's Flash switch off)
		for _, on in pairs(ns.db.cooldownFlashReady) do
			if on then return true end
		end
		for _, set in pairs(ns.db.cooldownGroupDefaults) do
			if type(set) == "table" and set.flash then return true end
		end
		for group in pairs(ns.COOLDOWN_SMART_FLASH) do
			if ns.CooldownGroupFlash(group) then return true end
		end
		return false
	end

	-- Ready, on a timer from the Cooldown Manager's own numbers. The game
	-- sends no event as a cooldown ends (Blizzard_CooldownViewer/
	-- CooldownViewer.lua, the comment by TriggerAvailableAlert); each icon
	-- refreshes as one starts or changes (SPELL_UPDATE_COOLDOWN: its
	-- RefreshData) and keeps it: isOnActualCooldown (not the GCD),
	-- cooldownStartTime, cooldownDuration. Hooked on each icon showing a spell
	-- with Flash on: its refresh read, one timer for its end, moved as it
	-- changes; ended early (a reset), at once. Its own ready call isn't used:
	-- the Cooldown Manager makes it only for a spell with one of its alerts
	-- set (NeedsOnUpdateRegistration), none of Enrage's in cdmgrid q4f7e.
	-- Looked at again as it fires (the icon may show another spell now, Flash
	-- may be off): the hook can't be taken off. The 0.1 s look stays for icons
	-- with no such refresh (another addon's), charges, and a cooldown the game
	-- won't say (secret). (It looked every 0.1 s and ran every frame
	-- meanwhile, flashing nothing: the replay bench's engine map, 2026-12-01.)
	ready.due = setmetatable({}, { __mode = "k" }) -- icon -> its cooldown's end, timed
	ready.poll = setmetatable({}, { __mode = "k" }) -- icon -> true: on the 0.1 s look
	local watcher -- (the loop's frame: made below)
	function ready.Ready(icon)
		if not (ns.db and AnyFlash()) then return end
		local group = ns.COOLDOWN_BAR_GROUPS[ready.bar[icon] or ""]
		local id = ns.CooldownIconSpellOf and ns.CooldownIconSpellOf(icon)
		if not (group and id and ns.CooldownSpellFlash(id, group)) then return end
		if not (GroupHandled("cooldowns") and ns.PageOn("handleCooldowns") and ns.CooldownViewersShown()) then return end
		flashUntil[icon], flashSpell[icon] = GetTime() + (ns.db.cooldownFlashTime or 3), id
		ns.readyPace.due = true -- (its icon shown for it at once: UpdateReadyOnly)
		if watcher then ns.WakeFeatureLoop(watcher) end
	end
	-- An icon refreshed: its cooldown's end timed, or the 0.1 s look for it.
	function ready.Read(icon)
		-- (The method itself under pcall, not a closure each refresh.)
		local okCharges, charges = pcall(icon.HasVisualDataSource_Charges, icon)
		local active, start, duration = icon.isOnActualCooldown, icon.cooldownStartTime, icon.cooldownDuration
		if (okCharges and charges) or Secret(active, start, duration) then
			ready.poll[icon], ready.due[icon] = true, nil
			if watcher then ns.WakeFeatureLoop(watcher) end
			if ready.looker then ns.WakeFeatureLoop(ready.looker) end -- (its 0.1 s look)
			return
		end
		ready.poll[icon] = nil
		if active == true and type(start) == "number" and type(duration) == "number" and duration > 1.5 then
			local at = start + duration
			if ready.due[icon] ~= at then
				ready.due[icon] = at
				ns.TimedAfter("Frames.lua", math.max(0, at - GetTime()) + 0.01, function()
					if ready.due[icon] == at then
						ready.due[icon] = nil
						ready.Ready(icon)
					end
				end)
			end
		elseif ready.due[icon] and GetTime() < ready.due[icon] then
			-- (Off its cooldown before its end: reset, as the 0.1 s look saw.)
			ready.due[icon] = nil
			ready.Ready(icon)
		end
	end
	function ready.Hook()
		ready.at = GetTime()
		ready.unhookable = 0
		if not (ns.db and AnyFlash()) then return end
		-- (The bars laid out again, icons added or handed another spell: walked again.)
		for bar in pairs(ns.COOLDOWN_BAR_GROUPS) do
			local viewer = _G[bar]
			if not ready.viewer[bar] and type(viewer) == "table" and type(viewer.Layout) == "function" then
				ready.viewer[bar] = true
				ready.OnLayout = ready.OnLayout or ns.Profiled("Cooldown flash: bar laid out (hook)",
					function() ready.Hook() end)
				ns.TimedHook("Frames.lua", viewer, "Layout", ready.OnLayout)
			end
		end
		EachCooldownIcon(function(icon, id, bar)
			local group = ns.COOLDOWN_BAR_GROUPS[bar]
			if not group then return end
			if ready.icon[icon] then
				ready.bar[icon] = bar
				return
			end
			if not ns.CooldownSpellFlash(id, group) then return end
			if type(icon.RefreshData) == "function" then
				ready.icon[icon], ready.bar[icon] = true, bar
				ready.OnRefresh = ready.OnRefresh or ns.Profiled("Cooldown flash: icon refreshed (hook)",
					function(self) ready.Read(self) end)
				ns.TimedHook("Frames.lua", icon, "RefreshData", ready.OnRefresh)
				ready.Read(icon) -- (one under way already)
			else
				ready.unhookable = ready.unhookable + 1
			end
		end)
	end

	local anyDrawn = true -- (a flash drawn last frame: hidden once it's done)
	-- The 0.1 s look, for icons with no ready call to hook (HookIcons counts
	-- them) or left to it (charges, a secret cooldown): on a 0.1 s game timer
	-- of its own since 2026-12-03 (the rest sleep), the flashes drawn every
	-- frame only while one shows (ready.drawer). It ran every frame to count
	-- the 0.1 s whenever one icon was left to it: a charges spell set to
	-- flash kept it going for good. (ns.perfOld.flashTicker: one loop, as before.)
	function ready.LookAt(now)
		checkedAt = now
		-- (Only for icons with no ready call to hook: HookIcons counts them.)
		if (ready.unhookable > 0 or next(ready.poll)) and AnyFlash() and GroupHandled("cooldowns")
			and ns.PageOn("handleCooldowns")
			and ns.CooldownViewersShown() then
			passNow = now
			EachCooldownIcon(Look)
			if next(flashUntil) and ready.drawer then ns.WakeFeatureLoop(ready.drawer) end
		else
			wipe(wasRecharging) -- (a flash under way plays out: the page's Test needs none ticked)
		end
	end
	ready.LookAll = function()
		if ns.db then ready.LookAt(GetTime()) end
	end
	local function Update()
		local now = GetTime()
		if ns.perfOld and ns.perfOld.flashTicker and now - checkedAt >= 0.1 and ns.db then
			ready.LookAt(now)
		end
		-- (Nothing flashing, none left up from last frame: nothing to draw or hide.)
		if not next(flashUntil) and not anyDrawn then
			return
		end
		anyDrawn = false
		for icon, flash in pairs(flashes) do
			local untilAt = flashUntil[icon]
			if untilAt and now < untilAt and not IsForbidden(icon) then
				Draw(icon, flash, untilAt - now)
				anyDrawn = true
			else
				flash:Hide()
				-- (Its end: the icon's fade goes by it (UpdateReadyOnly), whose
				-- tick runs on changes since 2026-12-07: asked for now.)
				if untilAt then
					ns.readyPace.due = true
					if ns.RestAt then ns.RestAt(now, "ready icons: a flash ended") end
				end
				flashUntil[icon], flashSpell[icon] = nil, nil
			end
		end
		for icon in pairs(flashUntil) do
			if not flashes[icon] and (IsForbidden(icon) or not Flash(icon)) then
				flashUntil[icon], flashSpell[icon] = nil, nil
			end
		end
	end

	-- The page's Test: flashes every icon in the Essential and Utility bars
	-- once, the bars brought up for it (ns.CooldownFlashTesting, asked by the
	-- fade each frame) a moment before and kept till it's done.
	local TEST_LEAD = 0.4 -- (sec the bars have to come up before it flashes)
	local testUntil = 0
	function ns.CooldownFlashTesting(now)
		if now < testUntil and ns.WakeFramesAt then ns.WakeFramesAt(testUntil, "end: flash test") end -- (its end: the frames' pass again)
		return now < testUntil
	end
	local function StartTest()
		local now = GetTime()
		EachCooldownIcon(function(icon, id, bar)
			if ns.COOLDOWN_BAR_GROUPS[bar] then
				flashUntil[icon], flashSpell[icon] = now + (ns.db.cooldownFlashTime or 3), id
			end
		end)
	end
	function ns.TestCooldownFlash()
		testUntil = GetTime() + TEST_LEAD + (ns.db.cooldownFlashTime or 3) + 0.5
		ns.framesWake = "cooldown flash test" -- (the bars up for it at once)
		if ns.WakeCooldownFlash then ns.WakeCooldownFlash() end
		ns.TimedAfter("Frames.lua", TEST_LEAD, StartTest)
	end

	function ns.CooldownIconFlashing(icon)
		local untilAt = flashUntil[icon]
		return untilAt ~= nil and GetTime() < untilAt
	end

	watcher = ns.TimedFrame("Frames.lua")
	-- (Runs only while a flash or the page's Test is going, or, for icons with
	-- no ready call to hook, while one's set to flash and the Cooldown Manager
	-- shows: no loop at all otherwise.)
	function ready.LookWanted()
		-- (Icons hooked afresh now and then too: a profile switch or a smart
		-- group's Flash turning on, no setter of ours to say so. A setting
		-- changed on the page does at once: ns.WakeCooldownFlash.)
		if ns.db and GetTime() - ready.at >= 5 then ready.Hook() end
		return ns.db and (ready.unhookable > 0 or next(ready.poll) ~= nil) and ns.PageOn("handleCooldowns") and AnyFlash()
			and ns.CooldownViewersShown() or false
	end
	ready.drawer = watcher
	ns.FeatureLoop(watcher, ns.Profiled("CooldownFlash", Update), function()
		if anyDrawn or next(flashUntil) or GetTime() < testUntil then return true end
		if ns.perfOld and ns.perfOld.flashTicker then return ready.LookWanted() end
		return false
	end)
	-- (The look's own 0.1 s timer: ready.LookAll above.)
	ready.looker = ns.TimedFrame("Frames.lua")
	ns.FeatureLoop(ready.looker, ns.Profiled("Cooldown flash look", ready.LookAll), function()
		if ns.perfOld and ns.perfOld.flashTicker then return false end
		return ready.LookWanted()
	end, 0.1)
	-- (The cdmgrid kit test's: how many icons are on the 0.1 s look, unhooked or
	-- left to it; and an icon's timed end, nil for none.)
	function ns.CooldownFlashUnhooked()
		local n = ready.unhookable
		for _ in pairs(ready.poll) do n = n + 1 end
		return n
	end
	function ns.CooldownFlashDue(icon)
		return ready.due[icon]
	end
	ns.WakeCooldownFlash = function()
		ready.Hook()
		ns.WakeFeatureLoop(watcher)
		ns.WakeFeatureLoop(ready.looker)
	end
end

-- (For /cine debug cooldowns: what an icon shows and where it comes from,
-- its spell's name, picture, the game's aura on it and its info's spells.)
function ns.ReportCooldownIconLook(icon, id)
	local function Show(value)
		if Secret(value) then return "secret" end
		return tostring(value)
	end
	local name = id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	local picture
	local art = icon.Icon
	if type(art) == "table" and art.GetTexture then
		local ok, file = pcall(art.GetTexture, art)
		picture = ok and Show(file) or "?"
	end
	local info = ns.IconCooldownInfo(icon)
	local linked = "none"
	if info and type(info.linkedSpellIDs) == "table" then
		local list = {}
		for _, other in ipairs(info.linkedSpellIDs) do list[#list + 1] = Show(other) end
		linked = table.concat(list, ",")
	end
	local okAlpha, alpha = pcall(icon.GetAlpha, icon)
	print(("    name %s, picture %s, from aura %s, aura id %s, aura spell %s, info spell %s override %s " ..
		"linked %s selfAura %s, alpha %s, our target %s, only cooldown %s"):format(Show(name), tostring(picture),
		Show(icon.wasSetFromAura), Show(icon.auraInstanceID), Show(icon.auraSpellID),
		info and Show(info.spellID) or "-", info and Show(info.overrideSpellID) or "-", linked,
		info and Show(info.selfAura) or "-", okAlpha and Show(alpha) or "?", tostring(readyTargets[icon]),
		tostring(id and ns.CooldownNoBuffOn(id) or false)))
end

-- /cine debug cooldowns: what the Cooldown Manager check sees.
-- For tests (ReadyAnyTimeTest.lua): a spell's first icon in the Essential or
-- Utility bar now: { alpha, target (the ready pass's 0 or 1, nil: left
-- alone), left (sec, nil: can't tell), mode, anyTime }, or nil if not in them.
function ns.ReadyIconProbe(id)
	local found
	EachCooldownIcon(function(icon, spell, bar)
		if found or not COOLDOWN_VIEWERS[bar] or ns.BaseSpell(spell) ~= id then return end
		local mode, _, _, _, _, anyTime = ns.CooldownSpellMode(spell, ns.COOLDOWN_BAR_GROUPS[bar])
		local alpha = icon:GetAlpha()
		found = { alpha = Secret(alpha) and -1 or alpha, target = readyTargets[icon],
			left = (IconTimeLeft(icon, spell, GetTime())), mode = mode, anyTime = anyTime and true or false }
	end)
	return found
end

function ns.ReportCooldowns()
	local now = GetTime()
	local any = false
	local function Show(value)
		if Secret(value) then return "secret" end
		return type(value) == "number" and ("%.1f"):format(value) or tostring(value)
	end
	ns.ReportCooldownRules()
	EachCooldownFrame(function(entry, frame)
		any = true
		local ok, shown = pcall(frame.IsShown, frame)
		ns.Print(("%s: shown=%s"):format(entry.name or entry.group, ok and Show(shown) or "?"))
		local count = 0
		EachCooldownPart(frame, 3, function(part, kind)
			count = count + 1
			if count > 20 then return end
			if kind == "item" then
				local id = ItemSpell(part)
				local start, duration
				if id then start, duration = SpellCooldown(id) end
				print(("  icon spell=%s cooldown %s"):format(tostring(id), start
					and ("%.1fs left of %.1fs"):format(math.max(0, start + duration - now), duration)
					or "unreadable"))
				ns.ReportCooldownIconLook(part, id)
				local mode, own, power, earlyOn, seconds, anyTime
				if id then
					ns.NoteCooldownIcon(part, id)
					local base = ns.BaseSpell(id)
					if base ~= id then print(("    turned into from %d (its settings go under it)"):format(base)) end
					ns.ReportSmartPick(base)
					mode, own, power, earlyOn, seconds, anyTime =
						ns.CooldownSpellMode(id, ns.COOLDOWN_BAR_GROUPS[entry.name])
				end
				local from = own and "" or " (its group's)"
				if mode == "ready" then
					local left, length = IconTimeLeft(part, id, now)
					local early = ReadyEarly(earlyOn, seconds, length)
					local cast = lastCastOf[id]
					print(("    when ready%s: %s, back %s early (last cast %s, cooldown %s)"):format(from,
						left == nil and "can't tell, shown" or (left > 0 and ("%.0fs left"):format(left) or "ready"),
						early and ("%.0fs"):format(early) or "?",
						cast and ("%.0fs ago"):format(now - cast) or "not seen",
						length and ("%.0fs"):format(length) or "unknown"))
					print(("    out of fights: %s"):format(anyTime and "shown when ready" or "faded"))
					if power then
						print(("    resources: %s"):format(ns.SpellHasPower(id) and "enough" or "not enough"))
					end
				elseif mode == "recharge" then
					local left = IconTimeLeft(part, id, now)
					print(("    while recharging%s: %s"):format(from, left == nil and "can't tell, faded"
						or (left > 0 and ("%.0fs left, shown"):format(left) or "ready, faded")))
				elseif mode == "proc" then
					print(("    when it procs%s: %s"):format(from,
						ns.SpellGlowing(id, part) and "glowing, shown" or "no glow, faded"))
				elseif mode == "missing" then
					print(("    missing%s: %s"):format(from,
						ns.CooldownBuffActive(part) and "its aura is up, faded" or "its aura is off, shown"))
				elseif mode == "never" then
					print(("    never%s: faded"):format(from))
				end
			else
				local start, duration = SwipeTimes(part)
				print(("  swipe %s"):format(start
					and ("%.1fs left of %.1fs"):format(math.max(0, start + duration - now), duration)
					or "unreadable"))
			end
		end)
		if count == 0 then print("  (no icons or swipes found)") end
	end)
	-- Your last casts, as the game said them (an item's use: which spell ID, if any).
	local casts = {}
	for i = #ns.recentCasts, 1, -1 do
		local cast = ns.recentCasts[i]
		local name = type(cast.id) == "number" and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(cast.id)
		casts[#casts + 1] = ("%s %s %.0fs ago"):format(tostring(cast.id), name and ("(" .. Show(name) .. ")") or "",
			now - cast.at)
	end
	ns.Print("last casts, newest first: " .. (#casts > 0 and table.concat(casts, ", ") or "none seen"))
	ns.Print("an item last went on cooldown: " .. (ns.itemCooldownAt and ("%.0fs ago"):format(now - ns.itemCooldownAt)
		or "not seen"))
	-- The tracked buffs and bars: each icon in use (a buff not up too) and its mode.
	local inCombat = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	for _, entry in ipairs(ns.managed) do
		local group = ns.COOLDOWN_BUFF_GROUPS[entry.name]
		if group then
			any = true
			local ok, shown = pcall(entry.frame.IsShown, entry.frame)
			ns.Print(("%s: shown=%s, in a fight=%s, %s's mode %s"):format(entry.name, ok and Show(shown) or "?",
				tostring(inCombat), group, (ns.CooldownGroupSettings(group))))
		end
	end
	local count = 0
	EachCooldownIcon(function(icon, id, bar)
		local group = ns.COOLDOWN_BUFF_GROUPS[bar]
		if not group then return end
		count = count + 1
		if count > 30 then return end
		local mode, own = ns.CooldownBuffMode(id, group)
		local okShown, shown = pcall(icon.IsShown, icon)
		print(("  %s spell=%s up=%s mode=%s%s -> %s, alpha %s"):format(group, tostring(id),
			okShown and Show(shown) or "?", mode, own and "" or " (its group's)",
			ns.CooldownBuffShows(mode, inCombat, icon) and "shown" or "faded", Show(readyAlpha[icon] or 1)))
		ns.ReportCooldownIconLook(icon, id)
	end, true)
	if not any then
		ns.Print("no Cooldown Manager frames found among the faded frames")
	end
	ns.ReportCenteredIcons()
	cooldownCheckedAt = 0
	ns.Print(("recharging now: essential %s, utility %s"):format(tostring(AnyCooldownRecharging(now, "essential")),
		tostring(AnyCooldownRecharging(now, "utility"))))
end

-- /cine debug frame <text>: how the faded frames with <text> in their name,
-- or their fade group (for unnamed ones), stand (matched ignoring case: slash
-- commands come lowercased).
function ns.ReportFrames(text)
	local found = false
	ns.Print(("addon on %s, CineMode %s, HUD switch %s, in combat %s"):format(
		tostring(ns.db.enabled), ns.lastCinematic and "on" or ("off: " .. tostring(ns.cineOffWhy)),
		tostring(ns.db.handleFrames), tostring(InCombatLockdown())))
	-- ([group]: only that fade group, exactly: [party] leaves out the raid-style
	-- party frames' parts and the game's hidden party frames.)
	local onlyGroup = text:match("^%[(.+)%]$")
	for _, entry in ipairs(ns.managed) do
		local name = entry.name or entry.frame:GetDebugName()
		if (onlyGroup and entry.group:lower() == onlyGroup)
			or (not onlyGroup and (name:lower():find(text, 1, true) or entry.group:lower():find(text, 1, true))) then
			found = true
			local frame = entry.frame
			local function Number(value)
				if issecretvalue and issecretvalue(value) then
					return "secret"
				end
				return value and ("%.2f"):format(value) or "-"
			end
			local parent = frame:GetParent()
			ns.Print(("%s [%s] shown=%s visible=%s nested=%s"):format(name, entry.group,
				tostring(frame:IsShown()), tostring(frame:IsVisible()), tostring(entry.nested or false)))
			ns.Print(("  alpha now %s, fade %s, applied %s, base %s, own=%s hooked=%s scale %s, addon fade ends %s"):format(
				Number(frame:GetAlpha()), Number(entry.alpha), Number(entry.applied), Number(entry.baseAlpha),
				tostring(entry.ownAlpha or false), tostring(alphaHooked[frame] == entry),
				Number(frame:GetScale()), Number(rawget(frame, "cinematicFadeEnd"))))
			ns.Print(("  parent %s (shown=%s, alpha %s, on screen %s)"):format(
				parent and (parent:GetName() or parent:GetDebugName()) or "none",
				tostring(parent and parent:IsShown()), Number(parent and parent:GetAlpha()),
				Number(frame.GetEffectiveAlpha and frame:GetEffectiveAlpha())))
			-- (The parents above, up to UIParent: an addon's wrapper at alpha 0,
			-- like EllesmereUI's player frame's, hides it whatever its row says.)
			local chain, up = {}, parent and parent:GetParent()
			while up and up ~= UIParent and #chain < 4 do
				-- (Ours to fade too? Then the group fading it.)
				local by = ""
				for _, other in ipairs(ns.managed) do
					if other.frame == up then by = " (faded by us: " .. other.group .. ")" end
				end
				chain[#chain + 1] = ("%s %s%s"):format(up:GetName() or "unnamed", Number(up:GetAlpha()), by)
				up = up:GetParent()
			end
			if #chain > 0 then
				ns.Print("  above: " .. table.concat(chain, " < "))
			end
			-- (The HUD row it follows, and that row's settings.)
			local rowKey = ns.HoverRowFor(entry)
			local rowLabel
			for _, row in ipairs(ns.HOVER_ROWS) do
				if row.key == rowKey then rowLabel = row.label end
			end
			ns.Print(("  row %s (%s): Always %s, In combat %s"):format(tostring(rowKey), tostring(rowLabel or "-"),
				tostring(ns.IsCineShowOn(rowKey)), tostring(ns.IsCombatShowOn(rowKey))))
			-- (Where it sits, and how many of its parts the Unit Frames grid holds hidden.)
			local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, 1)
			local held = 0
			for region in pairs(ns.unitPartsHidden or {}) do
				local up = region
				while up and up ~= frame do up = up:GetParent() end
				if up then held = held + 1 end
			end
			ns.Print(("  at %s to %s %s %s, %s; size %s x %s; parts held hidden %d"):format(tostring(ok and point),
				ok and relativeTo and select(2, pcall(function() return relativeTo:GetName() or relativeTo:GetDebugName() end))
					or "screen",
				tostring(ok and relativePoint), Number(ok and x or nil), Number(ok and y or nil),
				Number(frame:GetWidth()), Number(frame:GetHeight()), held))
		end
	end
	if not found then
		ns.Print("no faded frames with " .. text .. " in the name or group")
	end
end

-- /cine debug minimap: the settings that decide it, then the minimap itself:
-- shown, alpha, size, where it's anchored, and whether it's shrunk and moved
-- off the screen (with the anchors it gets back when it grows).
function ns.ReportMinimap()
	local db = ns.db
	local function Value(value)
		if issecretvalue and issecretvalue(value) then
			return "secret"
		end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local function Point(p)
		local relativeTo = p[2]
		local ok, name = pcall(function()
			return relativeTo and (relativeTo:GetName() or relativeTo:GetDebugName()) or "screen"
		end)
		return ("%s to %s %s %s, %s"):format(tostring(p[1]), ok and tostring(name) or "?", tostring(p[3]),
			Value(p[4]), Value(p[5]))
	end
	ns.Print(("minimap settings: profile %s, HUD switch %s, Minimap page switch %s, Always %s, " ..
		"In combat %s"):format(tostring(ns.ActiveProfile()), tostring(db.handleFrames), tostring(db.handleMinimap),
		tostring(ns.IsCineShowOn("minimap")), tostring(ns.IsCombatShowOn("minimap"))))
	ns.Print(("addon on %s, keep up indoors %s, always show (old setting) %s"):format(
		tostring(db.enabled), tostring(db.minimapIndoors), tostring(db.alwaysShowMinimap)))
	local frame = Minimap
	ns.Print(("Minimap shown=%s visible=%s alpha %s, on screen %s, scale %s, size %s x %s"):format(
		Value(frame:IsShown()), Value(frame:IsVisible()), Value(frame:GetAlpha()),
		Value(frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()), Value(frame:GetScale()),
		Value(frame:GetWidth()), Value(frame:GetHeight())))
	-- (B75: read now, so the state it was read in is named: a paste taken faded
	-- has its quest areas gone by our own hide, not the game's.)
	local okAlpha, seen = pcall(function() return frame:GetEffectiveAlpha() end)
	local up = okAlpha and type(seen) == "number" and not (issecretvalue and issecretvalue(seen)) and seen > 0.5
	ns.Print(("read with the map %s (on screen alpha %s)"):format(up and "UP" or "FADED, not the map-up state",
		okAlpha and Value(seen) or "?"))
	if ns.MinimapGameSettings then
		for _, line in ipairs(ns.MinimapGameSettings()) do ns.Print("  " .. line) end
	end
	if ns.MinimapIconState then
		ns.Print("  quest areas, read " .. (up and "with the map up" or "FADED") .. ": " .. ns.MinimapIconState())
	end
	local count = ns.NumPoints(frame)
	ns.Print(("  %d anchor%s"):format(count, count == 1 and "" or "s"))
	for i = 1, count do
		local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, i)
		ns.Print("    " .. (ok and Point({ point, relativeTo, relativePoint, x, y }) or "can't read"))
	end
	local parent = frame:GetParent()
	ns.Print(("  parent %s (shown=%s, alpha %s)"):format(parent and (parent:GetName() or parent:GetDebugName()) or "none",
		Value(parent and parent:IsShown()), Value(parent and parent:GetAlpha())))
	-- The header above the map (zone name, its border, the buttons on it):
	-- every frame and texture on MinimapCluster, and the older clients' globals,
	-- each with its size, for finding which is which.
	local function Describe(name, region)
		local okType, kind = pcall(region.GetObjectType, region)
		local okShown, shown = pcall(region.IsShown, region)
		local okSize, width, height = pcall(function() return region:GetWidth(), region:GetHeight() end)
		local okText, text = pcall(function() return kind == "FontString" and region:GetText() or nil end)
		local okAtlas, atlas = pcall(function() return kind == "Texture" and region.GetAtlas and region:GetAtlas() or nil end)
		local okFile, file = pcall(function() return kind == "Texture" and region:GetTexture() or nil end)
		return name .. ":" .. (okType and tostring(kind) or "?") .. ((okShown and not ns.Flag(shown)) and "(hidden)" or "")
			.. (okSize and (" " .. Value(width) .. "x" .. Value(height)) or "")
			.. ((okText and type(text) == "string") and (' "' .. text .. '"') or "")
			.. ((okAtlas and type(atlas) == "string") and (" atlas " .. atlas) or "")
			.. ((okFile and file and not (okAtlas and atlas)) and (" file " .. tostring(file)) or "")
	end
	-- A frame's fields (frames and textures), then its regions that have none.
	local function Contents(container)
		local found, named, frames = {}, {}, {}
		for field, value in pairs(container) do
			if type(field) == "string" and type(value) == "table" and value.GetObjectType then
				named[value] = true
				found[#found + 1] = Describe(field, value)
				if value.GetRegions then
					frames[#frames + 1] = field
				end
			end
		end
		table.sort(found)
		table.sort(frames)
		local ok, regions = pcall(function() return { container:GetRegions() } end)
		for i, region in ipairs(ok and regions or {}) do
			if not named[region] then
				found[#found + 1] = Describe("#" .. i, region)
			end
		end
		return found, frames
	end
	local cluster = _G.MinimapCluster
	if cluster then
		local found, frames = Contents(cluster)
		ns.Print("MinimapCluster: " .. table.concat(found, ", "))
		-- And what's in each of its frames (bar the map's own pins and blips).
		for _, field in ipairs(frames) do
			local inside = Contents(cluster[field])
			if #inside > 0 and field ~= "MinimapContainer" then
				ns.Print("  ." .. field .. ": " .. table.concat(inside, ", "))
			end
		end
		local container = cluster.MinimapContainer
		if type(container) == "table" and container.GetRegions then
			local inside = {}
			local ok, regions = pcall(function() return { container:GetRegions() } end)
			for i, region in ipairs(ok and regions or {}) do
				inside[#inside + 1] = Describe("#" .. i, region)
			end
			ns.Print("  .MinimapContainer textures: " .. (#inside > 0 and table.concat(inside, ", ") or "none"))
		end
	end
	local globals = {}
	for _, name in ipairs({ "MinimapBorderTop", "MinimapZoneTextButton", "MinimapZoneText", "MinimapBorder",
		"MinimapToggleButton", "MiniMapWorldMapButton", "TimeManagerClockButton", "GameTimeFrame" }) do
		local region = _G[name]
		if type(region) == "table" and region.GetObjectType then
			local okParent, parentName = pcall(function()
				local p = region:GetParent()
				return p and (p:GetName() or p:GetDebugName()) or "none"
			end)
			globals[#globals + 1] = Describe(name, region) .. " in " .. (okParent and tostring(parentName) or "?")
		end
	end
	ns.Print("header globals: " .. (#globals > 0 and table.concat(globals, ", ") or "NONE"))
	-- And what the header's buttons are made of.
	for name, button in pairs({ GameTimeFrame = _G.GameTimeFrame, ["Tracking.Button"] = cluster and cluster.Tracking
		and cluster.Tracking.Button }) do
		if type(button) == "table" and button.GetRegions then
			ns.Print("  " .. name .. ": " .. table.concat(Contents(button), ", "))
		end
	end
	local entry
	for _, managed in ipairs(ns.managed) do
		if managed.frame == frame then
			entry = managed
		end
	end
	if not entry then
		-- (Why no entry: AddFrame's gates, read now, and CineMode. A report of the minimap that
		-- never fades, B75 tests q2ad2, qe11a, q0142: no entry was there to say why.)
		local name = frame:GetName()
		ns.Print(("  not faded by Cinematic now: CineMode %s, ignored by you %s, left alone %s, another addon fading it %s, minimap page handled %s"):format(
			tostring(ns.IsCineModeOn and ns.IsCineModeOn()), tostring(name and ns.db.ignoredFrames[name] or false),
			tostring(name and leftAlone[name] or false), tostring(ns.FrameYieldedTo(frame) and true or false),
			tostring(GroupHandled("minimap", name) and true or false)))
		return
	end
	ns.Print(("  faded: fade %s, applied %s, shrunk %s (shrunk scale %s), moved off the screen %s, hooked %s"):format(
		Value(entry.alpha), Value(entry.applied), tostring(entry.shrunk or false), Value(SHRUNK_SCALE),
		tostring(ns.IsParked(entry)), tostring(alphaHooked[frame] == entry)))
	ns.Print(("  size to grow back to %s"):format(Value(entry.savedScale)))
	-- (Inspect's reasons, what's keeping it up or down: printed last, half a
	-- second on, once the fade has noted them.)
	if ns.PrintWhyLater then ns.PrintWhyLater(entry, "  ") end
	ns.Print("  " .. ns.MinimapIconState())
	if entry.savedPoints then
		ns.Print(("  anchors to put back (%d):"):format(#entry.savedPoints))
		for _, p in ipairs(entry.savedPoints) do
			ns.Print("    " .. Point(p))
		end
	end
	-- Moved off the screen, nothing of the map's should show: list what's still
	-- on it (its parts, its parent when not UIParent - EllesmereUI's crop frame -
	-- and the frames on UIParent anchored to either), for a stray pixel.
	local uiScale = UIParent:GetEffectiveScale()
	local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
	-- A frame's or texture's rect in UIParent units, or nil.
	local function ScreenRect(region, scale)
		local ok, left, bottom, width, height = pcall(region.GetRect, region)
		if not ok or type(left) ~= "number" or Secret(left) or Secret(width) then
			return nil
		end
		local k = scale / uiScale
		return left * k, bottom * k, width * k, height * k
	end
	local function Rect(left, bottom, width, height)
		return left and ("%.1f,%.1f %.1fx%.1f"):format(left, bottom, width, height) or "none"
	end
	-- (Not Rect(parent and ScreenRect(...)): "and" keeps only the first value.)
	local parentRect = "none"
	if parent then
		parentRect = Rect(ScreenRect(parent, parent:GetEffectiveScale()))
	end
	ns.Print(("  rect %s (screen %.0fx%.0f), parent rect %s, clamped to the screen %s (put back when it grows %s)"):format(
		Rect(ScreenRect(frame, frame:GetEffectiveScale())), screenW, screenH, parentRect,
		Value(frame.IsClampedToScreen and frame:IsClampedToScreen()), tostring(entry.savedClamped or false)))
	if not entry.shrunk then
		return
	end
	local onScreen, checked = {}, {}
	local function Check(name, region, scale, alpha)
		local left, bottom, width, height = ScreenRect(region, scale)
		if left and left < screenW and left + width > 0 and bottom < screenH and bottom + height > 0 then
			onScreen[#onScreen + 1] = ("%s (%s) at %s, alpha %s"):format(name,
				tostring(select(2, pcall(region.GetObjectType, region))), Rect(left, bottom, width, height), Value(alpha))
		end
	end
	local function Walk(target, depth)
		if checked[target] or depth > 6 or IsForbidden(target) or not ns.Flag(target:IsVisible()) then
			return
		end
		checked[target] = true
		local name = target:GetName() or target:GetDebugName()
		local scale, alpha = target:GetEffectiveScale(), target:GetEffectiveAlpha()
		if not Secret(alpha) and alpha > 0 then
			Check(name, target, scale, alpha)
		end
		local ok, regions = pcall(function() return { target:GetRegions() } end)
		for i, region in ipairs(ok and regions or {}) do
			local okShown, shown = pcall(region.IsShown, region)
			local okAlpha, own = pcall(region.GetAlpha, region)
			if okShown and ns.Flag(shown) and okAlpha and not Secret(own) and not Secret(alpha) then
				local ignores = region.IsIgnoringParentAlpha and ns.Flag(region:IsIgnoringParentAlpha())
				local shownAlpha = ignores and own or own * alpha
				if shownAlpha > 0 then
					Check(name .. "#" .. i, region, scale, shownAlpha)
				end
			end
		end
		for _, child in ipairs({ target:GetChildren() }) do
			Walk(child, depth + 1)
		end
	end
	local roots = { [frame] = true }
	if parent and parent ~= UIParent then
		roots[parent] = true
	end
	Walk(frame, 1)
	if roots[parent] then
		Walk(parent, 1)
	end
	for _, child in ipairs({ UIParent:GetChildren() }) do
		if not IsForbidden(child) then
			for i = 1, ns.NumPoints(child) do
				local ok, _, relativeTo = pcall(child.GetPoint, child, i)
				if ok and relativeTo and (roots[relativeTo] or checked[relativeTo]) then
					Walk(child, 1)
					break
				end
			end
		end
	end
	ns.Print(("  still on the screen while moved off (%d):"):format(#onScreen))
	for i, line in ipairs(onScreen) do
		if i <= 15 then ns.Print("    " .. line) else ns.Log("minimap", line) end
	end
	if #onScreen > 15 then ns.Print(("    ...and %d more in /cine log"):format(#onScreen - 15)) end
end

-- /cine debug mapback: everything drawn in the strip above the minimap (the
-- header: zone name, its bar, the clock), the textures of every shown frame
-- there, biggest first, with owner, layer, art, color and alpha. For a dark
-- band a player still sees there with the header's rows hidden (2026-11-12).
-- /cine debug mapicon: our minimap button and every LibDBIcon button (other
-- addons', and the copies Leatrix Plus makes of buttons like ours) or other
-- addon's own button on the map (ns.IsAddonMapButton), each
-- with where it is, its alpha and whether the fade has it, plus the map's.
-- For "our minimap icon isn't fading with the minimap" (2026-11-12).
function ns.ReportMinimapIcon()
	local function Num(value)
		if Secret(value) then return "secret" end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local function Line(label, frame)
		if type(frame) ~= "table" or IsForbidden(frame) then return label .. ": none" end
		local entry
		for _, managed in ipairs(ns.managed) do
			if managed.frame == frame then entry = managed break end
		end
		local okParent, parent = pcall(function()
			local p = frame:GetParent()
			return p and (p:GetName() or p:GetDebugName()) or "none"
		end)
		return ("%s: shown %s visible %s, parent %s, alpha %s (on screen %s), strata %s; %s"):format(label,
			Num(frame:IsShown()), Num(frame:IsVisible()), okParent and tostring(parent) or "?", Num(frame:GetAlpha()),
			Num(frame:GetEffectiveAlpha()), tostring(frame:GetFrameStrata()),
			entry and ("faded in %s at %s"):format(tostring(entry.group), Num(entry.alpha)) or "not faded by Cinematic")
	end
	ns.Print(Line("Minimap", Minimap))
	ns.Print(Line("our button", _G.CinematicMinimapButton) .. (", gathered %s"):format(
		tostring(ns.MinimapButtonGathered and ns.MinimapButtonGathered())))
	ns.Print(("Addon buttons row handled %s"):format(tostring(GroupHandled("minimapaddons"))))
	local frame = EnumerateFrames()
	while frame do
		if not IsForbidden(frame) then
			local ok, name = pcall(frame.GetName, frame)
			if ok and type(name) == "string" and (name:find("^LibDBIcon10_")
				or (frame:GetParent() == Minimap and ns.IsAddonMapButton(frame))) then
				ns.Print("  " .. Line(name, frame))
			end
		end
		frame = EnumerateFrames(frame)
	end
	if _G.LeaPlusGlobalMinimapCombinedButtonFrame then
		ns.Print(Line("Leatrix Plus button bag", _G.LeaPlusGlobalMinimapCombinedButtonFrame))
	end
end

function ns.ReportMinimapBack()
	if type(Minimap) ~= "table" then ns.Print("mapback: no minimap") return end
	local function Rect(region)
		local ok, left, bottom, width, height = pcall(region.GetRect, region)
		if not ok or type(left) ~= "number" or Secret(left, bottom, width, height) then return nil end
		local k = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
		return left * k, bottom * k, width * k, height * k
	end
	local mLeft, mBottom, mWidth, mHeight = Rect(Minimap)
	if not mLeft then ns.Print("mapback: can't read the minimap's place") return end
	-- The strip: the map's width plus a margin, from its top up 50 units.
	local x1, x2 = mLeft - 20, mLeft + mWidth + 20
	local y1, y2 = mBottom + mHeight, mBottom + mHeight + 50
	local function Name(object)
		if object.cineName then return object.cineName end
		local ok, name = pcall(function() return object:GetName() or object:GetDebugName() end)
		return ok and tostring(name) or "?"
	end
	local function Num(value)
		if Secret(value) then return "secret" end
		return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
	end
	local found = {}
	local frame = EnumerateFrames()
	while frame do
		if not IsForbidden(frame) then
			local okVis, visible = pcall(frame.IsVisible, frame)
			local okAlpha, alpha = pcall(frame.GetEffectiveAlpha, frame)
			if okVis and ns.Flag(visible) and okAlpha and (Secret(alpha) or alpha > 0) then
				local okRegions, regions = pcall(function() return { frame:GetRegions() } end)
				for _, region in ipairs(okRegions and regions or {}) do
					local okType, kind = pcall(region.GetObjectType, region)
					local okShown, shown = pcall(region.IsShown, region)
					if okType and kind == "Texture" and okShown and ns.Flag(shown) then
						local left, bottom, width, height = Rect(region)
						-- Overlapping the strip, and at least a third as wide as the map.
						if left and width >= mWidth / 3 and left < x2 and left + width > x1
							and bottom < y2 and bottom + height > y1 then
							local okArt, atlas, file = pcall(function() return region:GetAtlas(), region:GetTexture() end)
							local okColor, r, g, b, a = pcall(region.GetVertexColor, region)
							local layer, sub = region:GetDrawLayer()
							local okStrata, strata = pcall(frame.GetFrameStrata, frame)
							local okLevel, level = pcall(frame.GetFrameLevel, frame)
							found[#found + 1] = { area = width * height, line = ("%s in %s (%s %s): %s %s, color %s,%s,%s a%s, " ..
								"alpha %s x frame %s, %s/%s, at %.0f,%.0f %.0fx%.0f"):format(
								Name(region), Name(frame), okStrata and tostring(strata) or "?", okLevel and tostring(level) or "?",
								okArt and type(atlas) == "string" and ("atlas " .. atlas) or "file",
								okArt and tostring(file) or "?", Num(okColor and r), Num(okColor and g), Num(okColor and b),
								Num(okColor and a), Num(select(2, pcall(region.GetAlpha, region))), Num(alpha), tostring(layer), tostring(sub),
								left, bottom, width, height) }
						end
					end
				end
			end
		end
		frame = EnumerateFrames(frame)
	end
	table.sort(found, function(p, q) return p.area > q.area end)
	ns.Print(("mapback: map at %.0f,%.0f %.0fx%.0f; %d texture%s in the strip above it, biggest first:"):format(
		mLeft, mBottom, mWidth, mHeight, #found, #found == 1 and "" or "s"))
	for i, entry in ipairs(found) do
		ns.Log("mapback", entry.line)
		if i <= 20 then ns.Print("  " .. entry.line) end
	end
	if #found > 20 then ns.Print(("  ...and %d more in the log (/reload to save it)"):format(#found - 20)) end
end

-- /cine debug frames: the shown top-level frames not faded, and every global
-- frame with GamePad in its name, to the log (and chat), for finding frames
-- a client feature adds (WoW Forever's gamepad mode).
function ns.ReportUnfadedFrames()
	local function Report(text)
		ns.Print(text)
		ns.Log("frames", text)
	end
	local cvar = C_CVar and C_CVar.GetCVar or GetCVar
	Report(("GamePadEnable=%s C_GamePad=%s"):format(tostring(cvar and cvar("GamePadEnable")),
		tostring(C_GamePad ~= nil)))
	local function Describe(frame)
		local measured, left, bottom, width, height = pcall(frame.GetRect, frame)
		if not measured then
			left, bottom, width, height = nil, nil, nil, nil
		end
		local parent = frame:GetParent()
		return ("%s %s %s strata=%s rect=%d,%d %dx%d parent=%s"):format(frame:GetName() or "(unnamed)",
			frame:GetDebugName(), frame:GetObjectType(), frame.GetFrameStrata and frame:GetFrameStrata() or "-",
			left or -1, bottom or -1,
			width or 0, height or 0, parent and (parent:GetName() or parent:GetDebugName()) or "none")
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if not IsForbidden(frame) and not seen[frame] and ns.Flag(frame:IsVisible()) and frame ~= ns.letterbox then
			Report("unfaded: " .. Describe(frame))
		end
	end
	-- Small things at the middle of the screen (gamepad mode's dot), a few
	-- levels down, with what they draw.
	local centerX, centerY = UIParent:GetCenter()
	local function Textures(frame)
		local list = {}
		for _, region in ipairs(ReadParts(frame, "GetRegions") or {}) do
			if not IsForbidden(region) and region.GetTexture and ns.Flag(region:IsVisible()) then
				list[#list + 1] = tostring(region.GetAtlas and region:GetAtlas() or region:GetTexture())
			end
		end
		return table.concat(list, ",")
	end
	local function AtCenter(frame, depth)
		if IsForbidden(frame) or not ns.Flag(frame:IsVisible()) then
			return
		end
		-- (Nameplates can't be measured: they error. They're reported below.)
		local measured, left, bottom, width, height = pcall(frame.GetRect, frame)
		if not measured then
			return
		end
		if left and width < 100 and height < 100 and left <= centerX and left + width >= centerX
			and bottom <= centerY and bottom + height >= centerY then
			Report(("center: %s alpha=%.2f textures=%s"):format(Describe(frame), frame:GetEffectiveAlpha(),
				Textures(frame)))
		end
		if depth > 0 then
			for _, child in ipairs(ReadParts(frame, "GetChildren") or {}) do
				AtCenter(child, depth - 1)
			end
		end
	end
	AtCenter(UIParent, 5)
	AtCenter(WorldFrame, 2)
	-- The soft targets' plates (gamepad mode's interact prompt sits on one),
	-- with what's shown inside them.
	local function Inside(frame, depth, indent)
		for _, child in ipairs(ReadParts(frame, "GetChildren") or {}) do
			if not IsForbidden(child) and ns.Flag(child:IsShown()) then
				Report(("%s%s %s textures=%s"):format(indent, child:GetDebugName(), child:GetObjectType(),
					Textures(child)))
				if depth > 0 then
					Inside(child, depth - 1, indent .. "  ")
				end
			end
		end
	end
	for _, unit in ipairs({ "softinteract", "softenemy", "softfriend", "target" }) do
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit
			and C_NamePlate.GetNamePlateForUnit(unit)
		Report(("unit %s: exists=%s plate=%s"):format(unit, tostring(UnitExists(unit)),
			plate and (IsForbidden(plate) and "forbidden" or plate:GetDebugName()) or "none"))
		if plate and not IsForbidden(plate) then
			Inside(plate, 4, "  ")
		end
	end
	-- Settings that may draw it (C_Console lists every setting the game has).
	if C_Console and C_Console.GetAllCommands then
		local cvar = C_CVar and C_CVar.GetCVar or GetCVar
		for _, command in ipairs(C_Console.GetAllCommands()) do
			local name = command.command
			if type(name) == "string" then
				local lower = name:lower()
				if lower:find("reticle") or lower:find("crosshair") or lower:find("cursor")
					or lower:find("gamepad") or lower:find("softtarget") then
					Report(("cvar %s = %s"):format(name, tostring(cvar(name))))
				end
			end
		end
	end
	for name, value in pairs(_G) do
		if type(name) == "string" and name:lower():find("gamepad") and IsFrame(value)
			and value.GetRect and not IsForbidden(value) then
			Report(("gamepad global: %s shown=%s faded=%s"):format(Describe(value), tostring(value:IsVisible()),
				tostring(seen[value] or false)))
		end
	end
end

-- /cine debug questtimer: why the quest timer is or isn't kept up.
function ns.ReportQuestTimer()
	local frame = _G.QuestTimerFrame
	local timers = {}
	for i, seconds in ipairs(GetQuestTimers and { GetQuestTimers() } or {}) do
		timers[i] = tostring(seconds)
	end
	ns.Print(("quest timer: running=%s option=%s retail=%s timers=%s"):format(tostring(HasQuestTimer()),
		tostring(ns.db.questTimerShow), tostring(ns.isRetail),
		GetQuestTimers and table.concat(timers, ",") or "no API"))
	if ns.isRetail then
		-- (Retail: timers in the tracker, each the quest or scenario kept up.)
		local keys = {}
		for key in pairs(ns.TrackerTimerKeys() or {}) do
			keys[#keys + 1] = tostring(key)
		end
		local tracker = _G.ObjectiveTrackerFrame
		ns.Print(("tracker timers: %s page=%s combat=%s tracker alpha=%s scenario=%s"):format(
			#keys > 0 and table.concat(keys, ",") or "none", tostring(ns.PageOn("handleQuests")),
			tostring(ns.Flag(InCombatLockdown())), tracker and ("%.2f"):format(tracker:GetAlpha()) or "no tracker",
			tostring(_G.ScenarioObjectiveTracker and ns.Flag(_G.ScenarioObjectiveTracker:IsShown()))))
		return
	end
	if not frame then
		ns.Print("no QuestTimerFrame")
		return
	end
	local parents = {}
	local parent = frame:GetParent()
	while parent do
		parents[#parents + 1] = (parent:GetName() or "?") .. (seen[parent] and "(faded)" or "")
		parent = parent:GetParent()
	end
	ns.Print("parents: " .. table.concat(parents, " > "))
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then
			ns.Print(("group=%s alpha=%.2f nested=%s shown=%s ignoreParentAlpha=%s"):format(entry.group,
				entry.alpha, tostring(entry.nested or false), tostring(frame:IsShown()),
				tostring(frame.IsIgnoringParentAlpha and frame:IsIgnoringParentAlpha())))
			return
		end
	end
	ns.Print("QuestTimerFrame isn't managed")
end

local DEATH_FADE_TIME = 0.5 -- seconds for the UI to go when you die (death camera)

-- How long a group takes to fade in or out: the shared fade times, but for
-- gamepad mode's action bars, which have their own (Gamepad page) so they
-- come and go quickly with button presses.
local function GroupFadeTime(group, fadeIn)
	if group == "gamepadbars" then
		return fadeIn and ns.db.gamepadBarsFadeIn or ns.db.gamepadBarsFadeOut
	end
	return fadeIn and ns.FadeInTime() or ns.FadeOutTime()
end
-- Chat you hover comes up in this many seconds, not the Fade in time: a slow
-- fade left the window's lines and the Show just those messages copy over
-- them half see-through together, two layers of text (user, 2026-11-23).
-- The copy stays whole till the window is up (Chat.lua). (In ns: this file is
-- at the 200-local cap.)
ns.CHAT_HOVER_FADE_IN = 0.1
-- Whether a row is the chat window or one of its parts (tabs, buttons, background).
function ns.IsChatRow(row)
	return row == "chat" or ROW_FALLBACK[row] == "chat"
end
-- The portrait shown while health or power recovers (addons' can stand in
-- for the game's: see ns.AddPortraitFrame), and the personal resource
-- display: each with the setting that keeps it up.
local PORTRAIT_FRAMES = {
	PlayerFrame = "portraitWhenNotFull",
	PersonalResourceDisplayFrame = "prdWhenNotFull", CinematicPersonalResource = "prdWhenNotFull",
	CinematicPersonalPower = "prdWhenNotFull", CinematicPersonalMana = "prdWhenNotFull",
}
ns.PORTRAIT_FRAMES = PORTRAIT_FRAMES -- (Why.lua: which "until full" setting each goes by)
-- The pet frame kept up until your pet's health is full (addons' too: see
-- ns.AddPetFrame). (In ns: this file is at the 200-local cap.)
ns.PET_FRAMES = { PetFrame = true }

-- Swing timer page (Classic clients' own swing timer): a bar fades out once
-- its weapon hasn't been used for a while, and the off-hand's can go for
-- good. A bar counts as used while it runs down (after a real swing or
-- shot). Without a bar to read, melee counts while auto-attack is on and the
-- target is in melee range, ranged while Auto Shot or a wand repeats and the
-- target is in its range, and on single shots (Shoot Bow or Throw).
-- Each holds on past its last use for the bar to run down to 0 and the
-- swingHideAfter seconds after.
-- (In a do block: the file is near Lua's 200 locals.)
do
	local BAR_WEAPON = {
		SwingTimerMainHandFrame = "melee", SwingTimerOffHandFrame = "melee", SwingTimerRangedFrame = "ranged",
	}
	-- Auto Shot, Shoot (wands; and Shoot as later clients name every ranged weapon's), Throw,
	-- Shoot Bow, Shoot Gun, Shoot Crossbow.
	local RANGED_SHOTS = { [75] = true, [5019] = true, [3018] = true, [2764] = true, [2480] = true,
		[7918] = true, [7919] = true }
	local usedAt = { melee = -math.huge, ranged = -math.huge }
	local inUse = { melee = false, ranged = false }

	local function Number(value)
		if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) then
			return nil
		end
		return value
	end

	-- Seconds the weapon's bar takes to run down.
	local function Speed(weapon)
		local speed
		if weapon == "ranged" then
			speed = UnitRangedDamage and Number((UnitRangedDamage("player")))
		else
			speed = UnitAttackSpeed and Number((UnitAttackSpeed("player")))
		end
		return math.min(speed or 2, 5)
	end

	-- (Switching off doesn't count as a use: a hunter's /startattack plus
	-- /cast !Auto Shot macro switches auto-attack on and straight off again.
	-- While a weapon's switched on and in reach, each check counts instead.)
	local function SetInUse(weapon, on)
		inUse[weapon] = on
	end

	-- Spells whose range says whether the target is in reach of each weapon:
	-- Auto Attack, then a hunter's melee strikes (in case the game won't range
	-- check Auto Attack); Auto Shot (too close counts as out of range), then Shoot.
	local RANGE_SPELLS = { melee = { 6603, 2973, 2974, 1495 }, ranged = { 75, 5019 } }

	-- Whether the target is in range of the weapon: true, false, or nil when
	-- the game can't say (no target, a secret answer), which counts as in range.
	local function InRange(weapon)
		if not UnitExists("target") then
			return nil
		end
		for _, spellID in ipairs(RANGE_SPELLS[weapon]) do
			local ok, inRange
			if C_Spell and C_Spell.IsSpellInRange then
				ok, inRange = pcall(C_Spell.IsSpellInRange, spellID, "target")
			elseif IsSpellInRange and GetSpellInfo then
				local spellName = GetSpellInfo(spellID)
				if spellName then
					ok, inRange = pcall(IsSpellInRange, spellName, "target")
				end
			end
			if ok and not (issecretvalue and issecretvalue(inRange)) then
				if inRange == true or inRange == 1 then
					return true
				elseif inRange == false or inRange == 0 then
					return false
				end
			end
		end
		return nil
	end

	if not ns.isRetail then
		-- (No combat log for the swings themselves: registering for it gets the
		-- addon blocked on Forever.)
		local watcher = ns.TimedFrame("Frames.lua")
		watcher:RegisterEvent("PLAYER_ENTER_COMBAT") -- (auto-attack on)
		watcher:RegisterEvent("PLAYER_LEAVE_COMBAT")
		watcher:RegisterEvent("START_AUTOREPEAT_SPELL")
		watcher:RegisterEvent("STOP_AUTOREPEAT_SPELL")
		watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		watcher:SetScript("OnEvent", function(_, event, _, _, spellID)
			if event == "PLAYER_ENTER_COMBAT" or event == "PLAYER_LEAVE_COMBAT" then
				SetInUse("melee", event == "PLAYER_ENTER_COMBAT")
			elseif event == "START_AUTOREPEAT_SPELL" or event == "STOP_AUTOREPEAT_SPELL" then
				SetInUse("ranged", event == "START_AUTOREPEAT_SPELL")
			elseif Number(spellID) and RANGED_SHOTS[spellID] then
				usedAt.ranged = GetTime()
			end
		end)
		-- (Auto-attack already on after a /reload.)
		local ok, attacking = pcall(IsCurrentSpell, 6603)
		inUse.melee = ok and attacking == true
	end

	-- The game's own bar shows whether the weapon has really been used: it
	-- sits still (at 0.0) until a swing or shot, then runs down. Its status
	-- bar's value, or nil when there's none to read (a secret value, say).
	local statusBars = {}
	local function FindStatusBar(frame, depth)
		if frame:IsObjectType("StatusBar") then
			return frame
		end
		if depth > 0 then
			for _, child in ipairs({ frame:GetChildren() }) do
				local bar = FindStatusBar(child, depth - 1)
				if bar then
					return bar
				end
			end
		end
	end
	local function BarValue(name)
		local bar = statusBars[name]
		if bar == nil then
			local frame = _G[name]
			if not frame then
				return nil
			end
			local ok, found = pcall(FindStatusBar, frame, 2)
			bar = ok and found or false
			statusBars[name] = bar
		end
		if not bar then
			return nil
		end
		local ok, value = pcall(bar.GetValue, bar)
		return ok and Number(value) or nil
	end
	local lastValue, moves, lastDecision = {}, {}, {}

	-- /cine debug swing: each bar's showing or fading, as it changes, and why.
	-- (why: a format and its two values, made into text only when it's
	-- printed: it was made every check, ~120 B a bar a frames pass, 2026-12-04.)
	local function DebugSwing(name, unused, why, a, b)
		if ns.swingDebug and lastDecision[name] ~= unused then
			ns.Print(("swing %s: %s (%s)"):format(name, unused and "fades" or "shows",
				why:format(tostring(a), tostring(b))))
		end
		lastDecision[name] = unused
		return unused
	end

	function ns.ReportSwing()
		for name in pairs(BAR_WEAPON) do
			local frame = _G[name]
			local value = BarValue(name)
			local bar = statusBars[name]
			local minValue, maxValue
			if bar then
				local ok, a, b = pcall(bar.GetMinMaxValues, bar)
				minValue, maxValue = ok and Number(a), ok and Number(b)
			end
			local weapon = BAR_WEAPON[name]
			ns.Print(("%s: frame %s, status bar %s, value %s (%s-%s), %s switched on %s, in range %s, last used %s sec ago"):format(
				name, frame and "yes" or "no", bar and (bar:GetName() or "unnamed") or "none", tostring(value),
				tostring(minValue), tostring(maxValue), weapon, tostring(inUse[weapon]), tostring(InRange(weapon)),
				usedAt[weapon] > -math.huge and ("%.1f"):format(GetTime() - usedAt[weapon]) or "never"))
		end
	end

	-- Whether the swing timer frame is to be faded out (it fades at the usual speed).
	function ns.IsSwingBarUnused(name)
		local weapon = BAR_WEAPON[name]
		if not weapon then
			return false
		end
		if not ns.PageOn("handleSwing") then
			return false
		end
		if name == "SwingTimerOffHandFrame" and ns.db.swingHideOffHand then
			return true
		end
		if not ns.db.swingSmartShow then
			return false
		end
		-- The bar moving: a real swing or shot (switched on with nothing in
		-- reach, it stays still). It has to move on two checks running: auto-
		-- attack switching on can jump it once without a swing.
		local value = BarValue(name)
		if value then
			if lastValue[name] and value ~= lastValue[name] then
				moves[name] = (moves[name] or 0) + 1
				if moves[name] >= 2 then
					usedAt[weapon] = GetTime()
				end
			else
				moves[name] = 0
			end
			local previous = lastValue[name]
			lastValue[name] = value
			-- (Its fade-out time: the frames' pass again then, Core.lua's ns.WakeFramesAt.)
			tickTables.WakeAt(usedAt[weapon] + ns.db.swingHideAfter + 0.05, "end: swing bar")
			return DebugSwing(name, GetTime() - usedAt[weapon] > ns.db.swingHideAfter, "bar %s -> %s", previous, value)
		end
		-- No bar to read: switched on and the target in reach: in use (and it holds on from
		-- here once it isn't). Switched on out of reach doesn't count: a
		-- hunter's /startattack plus /cast !Auto Shot macro turns on both.
		local inRange = InRange(weapon)
		if inUse[weapon] and inRange ~= false then
			usedAt[weapon] = GetTime()
			return DebugSwing(name, false, "no bar to read; switched on, in range %s", inRange)
		end
		tickTables.WakeAt(usedAt[weapon] + Speed(weapon) + ns.db.swingHideAfter + 0.05, "end: swing bar")
		return DebugSwing(name, GetTime() - usedAt[weapon] > Speed(weapon) + ns.db.swingHideAfter,
			"no bar to read; switched on %s, in range %s", inUse[weapon], inRange)
	end

	-- Ranged bar on top (swingRangedOnTop<CLASS>, for your class): the ranged bar
	-- takes the main hand's place, and the main hand and off-hand bars each move
	-- down one (main hand, off hand, ranged becomes ranged, main hand, off hand).
	-- Each bar is pinned to the screen spot of the place it moves to. The
	-- game's own anchors are kept (and taken afresh whenever it moves a bar),
	-- so it can be undone and redone. Without an off-hand bar: main hand and ranged trade places.
	local order = { swapped = false, game = {}, moving = false }
	order.barNames = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }

	-- (/cine debug swing: a bar's anchors and where it is, as text.)
	function order.Describe(frame)
		local parts = {}
		for i = 1, ns.NumPoints(frame) do
			local point, to, toPoint, x, y = frame:GetPoint(i)
			to = type(to) == "table" and to.GetName and to:GetName() or tostring(to)
			parts[#parts + 1] = ("%s %s %s %s %s"):format(tostring(point), tostring(to), tostring(toPoint), tostring(x), tostring(y))
		end
		local cx, cy = frame:GetCenter()
		return ("[%s] at %s,%s shown %s"):format(#parts > 0 and table.concat(parts, "; ") or "NO ANCHORS",
			tostring(cx), tostring(cy), tostring(frame:IsShown()))
	end

	local function ReadPoints(frame)
		local points = {}
		for i = 1, ns.NumPoints(frame) do
			local point, relativeTo, relativePoint, x, y = frame:GetPoint(i)
			if not (Number(x) and Number(y)) then
				return nil -- (secret: leave it alone)
			end
			points[i] = { point, relativeTo, relativePoint, x, y }
		end
		return points
	end

	local function SetPoints(frame, points)
		order.moving = true
		for _, p in ipairs(points) do
			frame:SetPoint(p[1], p[2], p[3], p[4], p[5])
		end
		order.moving = false
	end

	local function Apply(swap)
		local main, ranged = _G.SwingTimerMainHandFrame, _G.SwingTimerRangedFrame
		local off = _G.SwingTimerOffHandFrame
		local bars = { main, ranged, off }
		if not (main and ranged) then
			return
		end
		for _, bar in ipairs(bars) do
			if InCombatLockdown() and bar:IsProtected() then return end
		end
		for _, bar in ipairs(bars) do
			order.game[bar] = order.game[bar] or ReadPoints(bar)
			if not (order.game[bar] and #order.game[bar] > 0) then
				return
			end
		end
		if not order.hooked then
			order.hooked = true
			-- The game moving a bar: its new anchors are the game's, and the order is done again.
			local function OnMoved(frame)
				if ns.swingDebug then
					ns.Log("swing", ("%s SetPoint%s -> %s | %s"):format(frame:GetName() or "?", order.moving and " (ours)" or "",
						order.Describe(frame), ns.Stack(4, 2, 0):gsub("\n", " < ")))
				end
				if order.moving then return end
				order.game[frame] = nil
				order.Redo()
			end
			-- (Done again at once, not next tick: the game lays the bars out in
			-- its bottom stack whenever one comes or goes, and a tick in its
			-- places showed as a bar jumping.)
			function order.Redo()
				order.swapped = nil
				if order.want and not order.applying then
					order.applying = true
					if not pcall(Apply, true) then
						order.moving = false
						order.swapped = true -- (an error: not tried again every tick)
					end
					order.applying = false
				end
			end
			for _, bar in ipairs(bars) do ns.TimedHook("Frames.lua", bar, "SetPoint", OnMoved) end
			-- (/cine debug swing: the game clearing a bar's anchors, logged.)
			for _, bar in ipairs(bars) do
				ns.TimedHook("Frames.lua", bar, "ClearAllPoints", function(frame)
					if ns.swingDebug and not order.moving then
						ns.Log("swing", ("%s ClearAllPoints by the game | %s"):format(frame:GetName() or "?",
							ns.Stack(4, 2, 0):gsub("\n", " < ")))
					end
				end)
			end
			-- (A bar coming or going: the order is done again.)
			for _, bar in ipairs(bars) do
				ns.TimedHookScript("Frames.lua", bar, "OnShow", function() order.Redo() end)
				ns.TimedHookScript("Frames.lua", bar, "OnHide", function() order.Redo() end)
			end
		end
		-- First the game's own places (all cleared before any is set: they anchor to each other).
		order.moving = true
		for _, bar in ipairs(bars) do bar:ClearAllPoints() end
		order.moving = false
		for _, bar in ipairs(bars) do SetPoints(bar, order.game[bar]) end
		order.swapped = false
		if not swap then
			return
		end
		-- Swapped: only the bars showing count (the game parks a hidden one in
		-- the screen's corner and closes the gap). Top to bottom, the ranged
		-- bar goes first and the others each move down one. Each bar is pinned
		-- to the screen spot of the place it takes, from the middle of the
		-- screen, not to another bar or the game's stack (the game laying its
		-- anchors out later can't then make a loop of them).
		local ux, uy = UIParent:GetCenter()
		local uScale = UIParent:GetEffectiveScale()
		if not (Number(ux) and Number(uy)) then
			order.waitUntil = GetTime() + 1
			return
		end
		local shown, at = {}, {}
		for _, bar in ipairs(bars) do
			if ns.Flag(bar:IsShown()) then
				local x, y = bar:GetCenter()
				if not (Number(x) and Number(y)) then
					order.waitUntil = GetTime() + 1 -- (not laid out yet, or secret: the game's places for now)
					return
				end
				local scale = bar:GetEffectiveScale()
				at[bar] = { x * scale, y * scale } -- (in screen units)
				shown[#shown + 1] = bar
			end
		end
		if not at[ranged] or #shown < 2 then
			order.swapped = true -- (nothing to swap: the game's places, done again when a bar comes or goes)
			return
		end
		table.sort(shown, function(a, b) return at[a][2] > at[b][2] end)
		local wanted = { ranged }
		for _, bar in ipairs(shown) do
			if bar ~= ranged then wanted[#wanted + 1] = bar end
		end
		local spots = {}
		for i, bar in ipairs(wanted) do
			local spot, scale = at[shown[i]], bar:GetEffectiveScale()
			spots[bar] = { (spot[1] - ux * uScale) / scale, (spot[2] - uy * uScale) / scale }
		end
		order.moving = true
		for bar in pairs(spots) do bar:ClearAllPoints() end
		for bar, spot in pairs(spots) do bar:SetPoint("CENTER", UIParent, "CENTER", spot[1], spot[2]) end
		order.moving = false
		if ns.swingDebug then
			ns.Log("swing", ("swapped %d bars: main %s; ranged %s; off %s"):format(#shown,
				order.Describe(main), order.Describe(ranged), off and order.Describe(off) or "none"))
		end
		order.swapped = true
	end

	-- The game's places for the bars, as one string (nil: no bars, or secret).
	-- A bar with no game anchors kept was just moved by the game (or never
	-- swapped), so where it is now is the game's place.
	function order.Places()
		local parts = {}
		for _, name in ipairs(order.barNames) do
			local bar = _G[name]
			local points = bar and (order.game[bar] or ReadPoints(bar))
			if not points then
				if bar then return nil end
			else
				for _, p in ipairs(points) do
					local to = p[2]
					to = type(to) == "table" and to.GetName and to:GetName() or tostring(to)
					parts[#parts + 1] = ("%s %s %s %s %.1f %.1f"):format(name, tostring(p[1]), to, tostring(p[3]), p[4], p[5])
				end
			end
		end
		return table.concat(parts, ";")
	end

	-- /cine debug swing: each bar's anchors now, and the game's kept ones, in the log.
	function ns.ReportSwingOrder()
		ns.Log("swing", ("order: swapped %s, editing %s, setting %s"):format(tostring(order.swapped),
			tostring(order.editing), tostring(order.key and ns.db[order.key])))
		for _, name in ipairs(order.barNames) do
			local bar = _G[name]
			if bar then
				local kept = {}
				for _, p in ipairs(order.game[bar] or {}) do
					local to = type(p[2]) == "table" and p[2].GetName and p[2]:GetName() or tostring(p[2])
					kept[#kept + 1] = ("%s %s %s %s %s"):format(tostring(p[1]), to, tostring(p[3]), tostring(p[4]), tostring(p[5]))
				end
				ns.Log("swing", ("%s now %s; game's %s"):format(name, order.Describe(bar),
					#kept > 0 and table.concat(kept, "; ") or "none kept"))
			end
		end
	end

	-- Each tick: the bars as the setting (and the page's master switch) say.
	function ns.UpdateSwingOrder()
		-- (The Swing timer page off, and nothing of ours swapped: nothing to do.)
		if not ns.PageOn("handleSwing") and not order.swapped and not next(order.game) then return end
		-- (The class's setting name made once: a new string each tick was garbage.)
		order.key = order.key or "swingRangedOnTop" .. select(2, UnitClass("player"))
		-- In Edit Mode the bars sit in their own places, so the one you drag is
		-- the one that moves. Leaving it with a bar moved: you place the bars
		-- yourself now, so the swap goes off for this class (swapping would put
		-- the bar you dropped in another bar's place).
		local editMode = _G.EditModeManagerFrame
		local editing = editMode and editMode.IsEditModeActive and ns.Flag(editMode:IsEditModeActive()) or false
		if editing ~= order.editing then
			order.editing = editing
			if editing then
				order.before = order.Places()
			else
				local after = order.Places()
				if order.before and after and after ~= order.before and ns.db[order.key] then
					ns.db[order.key] = false
					ns.Print(L["You moved a swing timer bar, so \"Ranged bar on top\" is now off for %s and the bars stay where you put them."]
						:format((UnitClass("player"))))
				end
				order.before = nil
			end
		end
		local swap = not editing and ns.PageOn("handleSwing") and ns.db[order.key] and true or false
		order.want = swap -- (the game moving a bar: the swap done again at once)
		if order.swapped ~= swap and GetTime() >= (order.waitUntil or 0) then
			-- (Not swapped and the game's anchors not taken yet: nothing to put back.)
			if swap or next(order.game) then
				if not pcall(Apply, swap) then
					order.moving = false
					order.swapped = swap -- (an error: not tried again every tick)
				end
			else
				order.swapped = false
			end
		end
	end
end

-- Profiling only, at the end of each whole pass: did a pass that came by its
-- timer alone (Core.lua's ns.framesPassWhy "its timer") change anything? Counts
-- "frames pass timer: changed a frame" / "... game alpha only" / "... nothing",
-- and each rule word that moved since the last whole pass ("frames pass timer:
-- word moved: <word>"), so each thing the timer catches can get its own event or
-- watch (2026-12-03). The words' copy: one kept table, walked while profiling.
tickTables.timerFacts = {}
function tickTables.TimerProbe()
	local byTimer = ns.framesPassWhy == "its timer"
	local before, facts = tickTables.timerFacts, ns.sharedFacts
	if facts then
		for word, value in pairs(facts) do
			if byTimer and before[word] ~= nil and before[word] ~= value then
				ns.ProfileCount("frames pass timer: word moved: " .. tostring(word))
			end
			before[word] = value
		end
	end
	if byTimer then
		ns.ProfileCount("frames pass timer: " .. (tickTables.timerChanged and "changed a frame"
			or ns.framesTimerReapplied and "game alpha only" or "nothing"))
	end
	tickTables.timerChanged, ns.framesTimerReapplied, ns.framesPassWhy = nil, nil, nil
end

-- The watch (Core.lua's tick, every framesPass.WATCH seconds out of fights;
-- not with ns.perfOld.passTimer): what the frames pass's safety timer was
-- there for, now its timer is long (2026-12-03). Each look wakes the pass
-- only on a change (ns.framesWake "watch: <what>"):
--   the rule words some rule names (ns.factsUsed) and the camera and taxi
--   words row ticks read, as ns.RuleFacts works them out (held FACTS_HOLD,
--   so a working out at most every 0.1 s, 0.5 s with slow checks): range,
--   near, swimming, moving, stealth, the time of day and the rest;
--   the frame groups' own checks with no event of ours: a spellbook window,
--   a tracked quest, the quest timer, an unread whisper, a durability alert,
--   an unhappy pet;
--   falling (the fall damage check's sample, Frames.lua's UNIT_HEALTH; the
--   pass took it before);
--   the faded frames whose alpha was found changed (ns.framesResetWatch):
--   put back here at once, no pass.
-- Its cost: a facts working out where none was due anyway, a dozen reads,
-- nothing made (kept tables; a word's name joined only on a change).
tickTables.watchSeen, tickTables.watchGroup, tickTables.cooldownEnds = {}, {}, {}
-- (Core.lua's ns.WakeFramesAt, where it's loaded: the pass again at t.)
function tickTables.WakeAt(t, why)
	if ns.WakeFramesAt then ns.WakeFramesAt(t, why) end
end
tickTables.WATCH_SKIP = { combat = true, nocombat = true, calm = true, entering = true, leaving = true,
	tipenemy = true, tipfriendly = true, tipgather = true, tipquest = true, tipother = true, target = true,
	enemy = true, friendly = true, always = true, never = true }
-- (evented: woken by its own event as it changes, tickTables.WatchWake, not
-- asked here: durability (UPDATE_INVENTORY_DURABILITY, UNIT_INVENTORY_CHANGED),
-- pet happiness (UNIT_HAPPINESS, PET_UI_UPDATE, the icon's UpdateHappiness)
-- and Edit Mode (its Enter and Exit callbacks, where the client has them).
-- 2026-12-03, the rest sleep; ns.perfOld.watchEvents: asked as before.)
tickTables.WATCH_GROUP = {
	{ "spellbook", function() return ns.SpellbookOpen() end },
	{ "tracked quest", function() return ns.HasTrackedQuest() end },
	{ "quest timer", function() return HasQuestTimer() end },
	{ "whisper", function() return ns.HasUnreadWhisper ~= nil and ns.HasUnreadWhisper() end },
	{ "durability", function() return ns.HasDurabilityAlert() end, evented = true },
	{ "pet happiness", function() return ns.IsPetUnhappy() end, evented = true },
	-- (Keep minimap open indoors, Minimap page: no event for every doorway.)
	{ "indoors", function() return IsIndoors ~= nil and ns.Flag(IsIndoors()) end },
	{ "edit mode", function() return ns.EditModeActive ~= nil and ns.EditModeActive() end, evented = "editMode" },
	{ "hunting prey", function() return ns.IsHuntingPrey ~= nil and ns.IsHuntingPrey(GetTime()) end },
}
-- (Edit Mode's callbacks, where there are: ns.OnEditMode, Core.lua.)
tickTables.editModeEvented = _G.EventRegistry ~= nil and _G.EventRegistry.RegisterCallback ~= nil
	and _G.EditModeManagerFrame ~= nil and ns.OnEditMode ~= nil
if tickTables.editModeEvented then
	ns.OnEditMode(function() tickTables.WatchWake("edit mode") end, function() tickTables.WatchWake("edit mode") end)
end
-- An evented word changed: the pass at once, as the watch would have woken it.
function tickTables.WatchWake(why)
	if ns.perfOld and ns.perfOld.watchEvents then return end -- (the watch asks, as before)
	ns.framesWake = ns.framesWake or why
	if ns.WakeTick then ns.WakeTick(why) end
end
function tickTables.WatchWord(word, value)
	local seen = tickTables.watchSeen
	local was = seen[word]
	seen[word] = value
	return was ~= nil and was ~= value
end
-- The rule words' looks (2026-12-07, the event audit): a facts working out
-- only when one in use could have changed since the last look. Each word
-- goes in one of:
--   evented: worked out again after its own event (ns.AddEventFact and the
--     facts' watch above: class, role, group, flags, resting, dead, mounted,
--     casting, the place's words, taxi...); the event marks the look due
--     (tickTables.factsEvented);
--   position: change only as you move: looked at while you move or fall,
--     and MOVED_LOOK after (a stop landing in water). No event of their own:
--     engine rule forever.player-state.change-events (indoors NEW_WMO_CHUNK
--     2/4, water MIRROR_TIMER_START 1/2, speed none; runs q5fc7, qd386);
--   your target's (or focus's): while you have one (its distance: no event,
--     CheckInteractDistance changes with no event in the same rule; its
--     death: not proven);
--   the rest: no event known or proven (weather (WEATHER_CHANGED exists but
--     not proven to cover intensity), time of day, the mouse words, windows
--     open, the boss words, zone:/aura: words...): every look, as before.
-- Our cameras and the flight: our own state, compared each look (no game call).
tickTables.WORD_EVENTED = {}
for _, word in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "deathknight", "shaman", "mage", "warlock",
	"monk", "druid", "demonhunter", "evoker", "tank", "healer", "damage", "group", "flagged", "afk", "resting", "dead",
	"mounted", "casting", "ghost", "dnd", "vehicle", "pet", "leader", "raidgroup", "maxlevel", "aggro", "shapeshifted",
	"stealthed", "warmode", "sanctuary", "contested", "scenario", "delve", "mythicplus", "bg", "arena", "battleground",
	"dungeon", "raid", "instance", "city", "inn", "world", "taxi" }) do
	tickTables.WORD_EVENTED[word] = true
end
tickTables.WORD_MOVING = { indoors = true, outdoors = true, swimming = true, underwater = true, flying = true,
	fast = true, gliding = true, falling = true, moving = true, rpwalk = true, autorun = true }
tickTables.WORD_TARGET = { near = true, near28 = true, noplate = true, hostile = true, neutral = true, player = true,
	npc = true, enemyplayer = true, hostilenpc = true, neutralplayer = true, neutralnpc = true, friendlyplayer = true,
	friendlynpc = true, boss = true }
for _, band in ipairs(ns.RANGE_BANDS or {}) do tickTables.WORD_TARGET[band.field] = true end
-- (The same lists for the camera director's rest, Director.lua: a camera row's or trigger's rule words.)
ns.ruleWordKinds = { evented = tickTables.WORD_EVENTED, moving = tickTables.WORD_MOVING,
	target = tickTables.WORD_TARGET }
tickTables.MOVED_LOOK = 0.5
tickTables.factsEvented = true -- (the first look: always)
tickTables.camSeen = {}
-- An evented word's answer settling: the game may set it a moment after its
-- event, and the facts ask again for ns.eventFacts.settle (0.5 s) after it
-- (ns.placeWatch's own 0.5 s for the place's words). The watch looks at each
-- run till then, each worked out afresh (the facts' hold, up to 0.5 s with the
-- slow checks, would keep their answers from before the event), and once
-- after (what other code's workings out read late in it). Before: one look
-- after the event (b091cb5f), and an answer after it, or facts held from
-- before the event, went unseen till the word's next event. Checkup 2026-12-09,
-- fix card Tools/audits/2026-12-10-facts-look.md.
tickTables.factsSettleTill, tickTables.factsLookedAt = -math.huge, -math.huge
function tickTables.FactsLookDue(now)
	if ns.perfOld and ns.perfOld.restEvent then return true end
	local due = tickTables.factsEvented or now >= tickTables.heldDue
	tickTables.factsEvented = false
	local settleTill = tickTables.factsSettleTill
	local place = ns.placeWatch and ns.placeWatch.settleTill
	if place and place > settleTill then settleTill = place end
	if tickTables.factsLookedAt <= settleTill then
		due = true
		if now <= settleTill then tickTables.FactsUnhold() end
	end
	local seen = tickTables.camSeen
	local cam = ns.activeCam or false
	local key = ns.PlayingCameraKey and ns.PlayingCameraKey() or false
	local script = ns.PlayingCameraScript ~= nil and ns.PlayingCameraScript() ~= nil
	local taxi = ns.Flag(ns.OnTaxi()) and true or false
	if seen.cam ~= cam or seen.key ~= key or seen.script ~= script or seen.taxi ~= taxi then
		seen.cam, seen.key, seen.script, seen.taxi = cam, key, script, taxi
		due = true
	end
	if due then return true end
	if ns.playerMoving or ns.stopWhileGliding or ns.Flag(IsFalling()) then tickTables.movedAt = now end
	local moved = now - (tickTables.movedAt or -math.huge) < tickTables.MOVED_LOOK
	local skip, evented, moving, targetWords = tickTables.WATCH_SKIP, tickTables.WORD_EVENTED, tickTables.WORD_MOVING,
		tickTables.WORD_TARGET
	local target, focus
	for word in pairs(ns.factsUsed) do
		if not skip[word] and not evented[word] then
			if moving[word] then
				if moved then return true end
			elseif targetWords[word] or word:find("^target") then
				if target == nil then target = ns.Flag(UnitExists("target")) and true or false end
				if target then return true end
			elseif word:find("^focus") then
				if focus == nil then focus = ns.Flag(UnitExists("focus")) and true or false end
				if focus then return true end
			else
				return true -- (no event known for it: looked at as before)
			end
		end
	end
	return false
end
-- framesRest: no row can fade a frame (Core.lua): only the rule words, for
-- the tick's second half (its effects' rows), no pass woken.
function ns.FramesWatch(_, framesRest)
	local now = GetTime()
	if ns.Flag(IsFalling()) then lastFallingAt = now end
	-- (Faded frames found changed before: put back if changed again; let go
	-- once not faded or no longer managed.)
	if not framesRest then
		for entry in pairs(ns.framesResetWatch) do
			if entry.removed or entry.ownAlpha or entry.alpha ~= 0 or entry.applied ~= 0 then
				ns.framesResetWatch[entry] = nil
			else
				ReapplyIfChanged(entry)
			end
		end
	end
	local wake
	local Word = tickTables.WatchWord
	if tickTables.FactsLookDue(now) then
		tickTables.factsLookedAt = now
		local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
		local facts = ns.RuleFacts(fighting or ns.InCalm(), fighting and true or false)
		local skip = tickTables.WATCH_SKIP
		for word in pairs(ns.factsUsed) do
			if not skip[word] and Word(word, facts[word]) then wake = wake or word end
		end
		for _, held in ipairs(ns.heldWords) do
			if Word(held.key, facts[held.key]) then wake = wake or held.key end
		end
		if Word("camera", facts.camera) then wake = wake or "camera" end
		for _, cam in ipairs(ns.RULE_CAMERAS) do
			if Word(cam[1], facts[cam[1]]) then wake = wake or cam[1] end
		end
		if Word("taxi", facts.taxi) then wake = wake or "taxi" end
		if Word("axisSig", facts.axisSig) then wake = wake or "zone, aura or other value word" end
		-- (A word changed: the tick's second half goes by them too (its
		-- effects' rows, CVars, music, plates): marked, no clock.)
		if wake and ns.RestDirty then ns.RestDirty("a rule word changed") end
	end
	if not framesRest then
		local group = tickTables.watchGroup
		local polled = ns.perfOld and ns.perfOld.watchEvents
		for _, check in ipairs(tickTables.WATCH_GROUP) do
			local evented = check.evented
			if evented == "editMode" then evented = tickTables.editModeEvented end
			if polled or not evented then
				local ok, value = pcall(check[2])
				value = ok and value and true or false
				if group[check[1]] ~= nil and group[check[1]] ~= value then wake = wake or check[1] end
				group[check[1]] = value
			end
		end
	end
	-- (The controller entering or leaving a frame: no event of the game's for it.)
	if not framesRest then
		local padFocus = ns.PadFocusFrame() or false
		if tickTables.padFocus ~= nil and tickTables.padFocus ~= padFocus then wake = wake or "gamepad focus" end
		tickTables.padFocus = padFocus
	end
	if wake and not framesRest then
		ns.framesWake = ns.framesWake or ("watch: " .. wake)
		if ns.profiling then ns.ProfileCount("frames watch woke the pass: " .. wake) end
	end
	return wake
end
ns.ProfileName(ns.FramesWatch, "FramesWatch")

-- Where the mouse was when the hover checks last ran (see below).
tickTables.hoverMouse = { at = -math.huge }
-- (The bench, Dev/PerfTest.lua: the next pass asks every frame afresh, as
-- a pass a second apart does in play. /perf 2026-12-03.)
function ns.ForgetHoverAnswers() tickTables.hoverMouse.at = -math.huge end
-- With the mouse over the 3D world (no frame has it), the only faded frames
-- ns.IsEntryHovered can say yes for: a shrunk or parked one (its saved
-- spot), the buffs (near an icon), the quest tracker (its lines), an action
-- bar (its empty slots), the chat (its rect) and an addon's frame that lets
-- the mouse through (its rect: ns.HoverByRect). The other 180 or
-- so of 208 aren't asked at all then (0.8 ms of a pass, 2026-11-11). Keep in
-- step with ns.IsEntryHovered. (On tickTables: this file is at Lua's 200 locals.)
function tickTables.WorldHover(entry)
	local group = entry.group
	if entry.shrunk or entry.parkedFullSize or group == "bars" or group == "sidebars" or group == "chat"
		or group == "buffs" or group == "quests" then
		return true
	end
	return ns.HoverByRect(entry)
end

-- The faded frames whose hover is only "the frame under the mouse is one of
-- theirs": ns.IsEntryHovered's last case, for every group without a case of
-- its own above it. Those are answered from the mouse's frame and its
-- parents, worked out once (tickTables.FocusChain), not by each walking up
-- from the mouse itself: asked of every faded frame, 137 here, as the mouse
-- moves over the UI. The rest still ask ns.IsEntryHovered. Keep in step with it.
tickTables.OWN_HOVER = { bars = true, sidebars = true, chat = true, buffs = true, quests = true, raidmanager = true,
	minimap = true }
function tickTables.FocusOnly(entry)
	local group = entry.group
	if PART_GROUPS[group] or tickTables.OWN_HOVER[group] or entry.shrunk or entry.parkedFullSize
		or (ns.minimapUnderTest and entry.frame == Minimap) then
		return false
	end
	return not ns.HoverByRect(entry)
end
-- The mouse's frame and each of its parents, as a set (as IsInside walks
-- them: up to and including a forbidden one, and through a stand-in to the
-- frame it stands in for, ns.hoverStandIn: Shoulder Cam's button over your
-- player frame). Once per frame drawn and focus.
do
	local chain, chainFocus, chainAt = {}, nil, -1
	function tickTables.FocusChain(focus)
		local now = GetTime()
		if focus ~= chainFocus or now ~= chainAt then
			chainFocus, chainAt = focus, now
			wipe(chain)
			local frame = focus
			while frame and not chain[frame] do
				chain[frame] = true
				if IsForbidden(frame) then break end
				frame = ns.hoverStandIn[frame] or frame:GetParent()
			end
		end
		return chain
	end
end
-- The mouse's frame is one of this entry's by rect: its box says nothing then
-- (a part can stick out of its rect).
function tickTables.RectFocus(entry, kind, focus)
	return kind == "rect" and focus ~= nil and tickTables.FocusChain(focus)[entry.frame] == true
end
-- One faded frame under the mouse (focus: MouseFocus()). The same answer as
-- ns.IsEntryHovered, asked only of the frames it has a case of its own for.
function tickTables.Hovered(entry, focus)
	local over
	if tickTables.FocusOnly(entry) then
		-- (Its last case: visible, and the mouse's frame inside it.)
		over = focus ~= nil and tickTables.FocusChain(focus)[entry.frame] == true
			and ns.Flag(entry.frame:IsVisible()) and true or false
	elseif focus == nil and not tickTables.WorldHover(entry) then
		return false
	else
		over = ns.IsEntryHovered(entry) and true or false
	end
	-- (Only a frame the mouse is on is looked at: its groups all Off, the mouse
	-- brings nothing up. The pass and every probe ask here, so they agree.)
	if over and ns.HoverRowBlocked(ns.db.raidStylePartySame == false and entry.rspGroup or entry.row
		or ns.HoverRowFor(entry)) then
		return false
	end
	return over
end
ns.FrameEntryHovered = tickTables.Hovered -- (Dev/PerfTest.lua step 15 weighs one round)

-- In CineMode, out of fights, with every frame settled, the frames' pass runs
-- only a few times a second (Core.lua); these bring it on at once, as what it
-- goes by changes: your target and focus, your auras, health and power
-- (Vitals, your frames kept up while you recover), cooldowns, casts, the
-- group, the place, the mouse on a unit. (ns.framesWake; the reveals and
-- peeks set it too.)
do
	local wake = ns.TimedFrame("Frames.lua")
	wake.events = { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "SPELL_UPDATE_COOLDOWN",
		"GROUP_ROSTER_UPDATE", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
		"UPDATE_MOUSEOVER_UNIT", "PLAYER_UPDATE_RESTING", "UPDATE_SHAPESHIFT_FORM", "PLAYER_MOUNT_DISPLAY_CHANGED",
		"MINIMAP_PING", "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
		"UNIT_PET", "PET_BAR_UPDATE",
		-- (Rare ones the pass goes by that only its safety timer caught, now it's
		-- long, 2026-12-03: the minimap's tracking and its kept quests, the retail
		-- tracker's timer, dying and coming back, a flight path's start and end.
		-- One a client lacks is skipped, pcall below.)
		"MINIMAP_UPDATE_TRACKING", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "WORLD_STATE_TIMER_START",
		"WORLD_STATE_TIMER_STOP", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_LOST",
		"PLAYER_CONTROL_GAINED" }
	wake.unitEvents = { "UNIT_AURA", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_DISPLAYPOWER",
		"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED" }
	-- (Off while the frames rest, no row able to fade one: ns.FramesPassWanted.
	-- A fight's end, below, is kept: the Calm Timer counts from it.)
	function ns.FramesWakeEvents(on)
		for _, event in ipairs(wake.events) do
			if on then pcall(wake.RegisterEvent, wake, event) else wake:UnregisterEvent(event) end
		end
		for _, event in ipairs(wake.unitEvents) do
			if on then pcall(wake.RegisterUnitEvent, wake, event, "player", "pet") else wake:UnregisterEvent(event) end
		end
	end
	ns.FramesWakeEvents(true)
	-- (The event's name: /cine debug framepass says what woke it.)
	-- (In a fight these come many times a second, and the pass ran for each:
	-- 14 a second, a third of all our time in a fight, 2026-11-11. There
	-- they wait for the fight's own timer, Core.lua's framesPass.fightWait,
	-- an eighth of a second at most; out of one, at once as ever. The rest,
	-- your target, a cast starting, the mouse on a unit, always at once.)
	wake.soft = { UNIT_AURA = true, UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_POWER_UPDATE = true,
		SPELL_UPDATE_COOLDOWN = true, UNIT_SPELLCAST_SUCCEEDED = true, BAG_UPDATE_DELAYED = true,
		QUEST_LOG_UPDATE = true }
	-- (Core.lua's idle tick: these wake it, but don't keep it at the full pace after.)
	ns.FRAMES_SOFT_WAKE = wake.soft
	-- (A fight's end: the rows' ticks kept for it go, GetCombatShownFrames.)
	pcall(wake.RegisterEvent, wake, "PLAYER_REGEN_ENABLED")
	wake:SetScript("OnEvent", function(self, event)
		-- (The Calm Timer counts from the fight's end too: the passes in the
		-- fight stamp it as well, the last one up to an eighth of a second
		-- before. Offline tests start one this way: combatshownhold.lua.)
		if event == "PLAYER_REGEN_ENABLED" then tickTables.fightTicks, lastCombatAt = nil, GetTime() end
		if self.soft[event] and InCombatLockdown() then return end
		-- (The mouse on a new unit: only the mouse words go by it (ns.HoverWords). Turning in a crowd the unit
		-- under a still mouse changes 3-5 times a second, and each woke the whole pass, ~1.5 ms: a third of
		-- the passes there, the turning bench 2026-12-03. The faded frames' own hover goes by the cursor.)
		if event == "UPDATE_MOUSEOVER_UNIT" and not ns.HoverWordsWanted() then return end
		ns.framesWake = event
		-- (The tick asleep, Core.lua: at once in CineMode, where the pass runs at
		-- once for it; out of it a wake waits its OFF_WOKEN anyway.)
		if ns.lastCinematic and ns.WakeTick then ns.WakeTick(event) end
	end)
end

-- The mouse moved and nothing else changed (Core.lua's tick, in CineMode):
-- is it on or off a faded frame it wasn't a moment ago? Only then does the
-- whole pass run for it; moving about over the world, it ran every other
-- tick, 17 times a second, for nothing (2026-11-11 recording). The answers
-- are kept as the pass's own (entry.hoverWas, tickTables.hoverMouse), so a
-- pass straight after doesn't ask again. true: something changed.
--
-- Most moves change little: the probe asked every faded frame each time,
-- ~0.65 ms a call (Forever, 170 faded, 2026-12-03). Now, from what each
-- frame's answer goes by (tickTables.ProbeKind, keep in step with
-- ns.IsEntryHovered):
--   focus: only the frame under the mouse (MouseFocus) and its parents. The
--     same frame under it as at the last probe: its answer stands, not asked.
--   bars: the same with a frame under the mouse; over the world, its empty
--     slots (where the cursor is): ns.slotBoxes' box first, as
--     ns.IsOverEmptySlot's own.
--   spot, rect, buffs, chat, tracker: where the cursor is. Each keeps a box
--     on the screen around all that can count (tickTables.MeasureBox): the
--     cursor outside it and the frame not hovered last time, still not
--     hovered, no game call. Measured again BOX_AGE seconds on, or at once
--     on what moves them (your auras, the UI's scale, Edit Mode, the quest
--     list, a loading screen: tickTables.probe.boxGen). Not trusted while
--     Shoulder Cam's Frames follow you moves frames, in Edit Mode, or where a
--     rect can't be read (secret, forbidden): asked as before.
--   never: a raid or party frame's part (PART_GROUPS): never hovered itself.
-- The lists are made again as frames come or go (ns.managedVersion) and
-- every second (a frame shrunk, an addon's frame by rect). A change found
-- ends the walk: the pass that follows asks every frame afresh
-- (tickTables.hoverMouse let go). ns.perfOld.hover: as before (the bench).
tickTables.probe = { builtAt = -math.huge, boxGen = 0, boxes = setmetatable({}, { __mode = "k" }), focusList = {},
	posList = {} }
tickTables.BOX_AGE = 0.5 -- (seconds a box is kept with nothing moving it)

-- Whether a faded frame is hovered by its rect: the ones a Support file lists
-- (ns.HOVER_BY_RECT), and any addon's frame that lets the mouse through. The
-- game never says the mouse is on such a frame (Vital Frame, added by hand to
-- the action bars' group: the bars brought it up, it never brought them up,
-- B156 2026-12-24). Addon's: added by hand (extra:), a supported addon's row
-- (addon:) or its frame in one of the game's rows (ns.addonFrames).
-- Not by rect, as before:
--   one with a shown part that takes the mouse: hovered by that part (a bar's
--     holder: its gaps would bring it up);
--   a row marked noRectHover (around the cursor, a crosshair, proc alerts), and
--     a frame found moving with the cursor: it'd never fade;
--   one over half the screen both ways: its group would never fade;
--   the groups with a hover of their own (RECT_OWN).
-- The one place that says so: ns.IsEntryHovered, WorldHover, FocusOnly and
-- ProbeKind all ask here. Cost: a kept answer (a table read or three); looked
-- at again once a second a frame, its parts every 5 or as their count changes.
-- No table made. ns.perfOld.addonRect: only the listed ones, as before.
do
	local RECT_OWN = { bars = true, sidebars = true, barart = true, chat = true, buffs = true, quests = true,
		raidmanager = true, gamepadbars = true, gamepadreticle = true }
	local LOOK, PARTS, MAX_PARTS_SEEN, MAX_DEPTH = 1, 5, 80, 4
	local lists = {} -- [depth] = that depth's children, kept
	local partsSeen = 0
	-- (An answer the game won't say, or an error, counts as taking the mouse: left as it was.)
	local function Motion(frame)
		local on
		if frame.IsMouseMotionEnabled then on = frame:IsMouseMotionEnabled() else on = frame:IsMouseEnabled() end
		if issecretvalue and issecretvalue(on) then return true end
		return on and true or false
	end
	local function PartTakesMouse(frame, depth)
		if not frame.GetChildren then return false end
		local children = lists[depth]
		if not children then
			children = {}
			lists[depth] = children
		end
		for i = 1, ns.FillChildren(children, frame:GetChildren()) do
			local child = children[i]
			partsSeen = partsSeen + 1
			if partsSeen > MAX_PARTS_SEEN or IsForbidden(child) then return true end
			local shown = child:IsVisible()
			if issecretvalue and issecretvalue(shown) then return true end
			if shown and (Motion(child) or (depth < MAX_DEPTH and PartTakesMouse(child, depth + 1))) then return true end
		end
		return false
	end
	local function Candidate(entry)
		local group = entry.group
		if type(group) ~= "string" or PART_GROUPS[group] or RECT_OWN[group] or group:find("^minimap") then return false end
		if group:find("^addon:") then
			local key = group:sub(7)
			for _, known in ipairs(ns.ADDON_FRAMES) do
				if known.key == key then return not known.noRectHover end
			end
			return true
		end
		return group:find("^extra:") ~= nil or ns.addonFrames[entry.frame]
			or (entry.name and ns.addonFrames[entry.name]) or false
	end
	-- (Its place against the cursor's at the last look: both moved the same way, it goes with the cursor.)
	local function Look(entry, now)
		local frame = entry.frame
		if IsForbidden(frame) or Motion(frame) then return false end
		local left, bottom, width, height = frame:GetRect()
		local scale, screen = frame:GetEffectiveScale(), UIParent
		if left == nil or scale == nil or (issecretvalue and (issecretvalue(left) or issecretvalue(bottom)
			or issecretvalue(width) or issecretvalue(height) or issecretvalue(scale))) then
			return false
		end
		local full = screen:GetEffectiveScale()
		if width * scale > screen:GetWidth() * full / 2 and height * scale > screen:GetHeight() * full / 2 then return false end
		local x, y = ns.CursorPosition()
		left, bottom = left * scale, bottom * scale
		local was = entry.rectX
		if was then
			local dx, dy = x - was, y - entry.rectY
			if math.abs(dx) + math.abs(dy) > 40 and math.abs(left - entry.rectLeft - dx) < 3
				and math.abs(bottom - entry.rectBottom - dy) < 3 then
				entry.rectCan = false
				return false
			end
		end
		entry.rectX, entry.rectY, entry.rectLeft, entry.rectBottom = x, y, left, bottom
		local count = frame:GetNumChildren()
		if entry.rectParts == nil or entry.rectCount ~= count or now - entry.rectPartsAt >= PARTS then
			partsSeen = 0
			entry.rectParts, entry.rectCount, entry.rectPartsAt = PartTakesMouse(frame, 1), count, now
		end
		return not entry.rectParts
	end
	function ns.HoverByRect(entry)
		local name = entry.name
		if name and ns.HOVER_BY_RECT[name] then return true end
		local can = entry.rectCan
		if can == nil then
			can = Candidate(entry) and true or false
			entry.rectCan = can
		end
		if not can or (ns.perfOld and ns.perfOld.addonRect) then return false end
		local now = GetTime()
		if now - (entry.rectAt or -math.huge) < LOOK then return entry.rectNow end
		entry.rectAt = now
		-- (Not on the screen: not hovered either way, its last answer stands.)
		if not ns.Flag(entry.frame:IsVisible()) then
			entry.rectNow = entry.rectNow or false
			return entry.rectNow
		end
		local ok, by = pcall(Look, entry, now)
		by = ok and by or false
		if by ~= (entry.rectNow or false) then tickTables.probe.builtAt = -math.huge end -- (its kind: the lists again)
		entry.rectNow = by
		return by
	end
end
function tickTables.ProbeKind(entry)
	local group = entry.group
	if PART_GROUPS[group] then return "never" end
	if entry.shrinkWhenFaded or entry.shrunk or entry.parkedFullSize then return "spot" end
	if ns.HoverByRect(entry) then return "rect" end
	if group == "buffs" then return "buffs" end
	if group == "chat" then return "chat" end
	if group == "quests" and entry.frame == _G.ObjectiveTrackerFrame then return "tracker" end
	if group == "bars" or group == "sidebars" then return "bars" end
	return "focus"
end
ns.HoverProbeKind = tickTables.ProbeKind -- (Dev/PerfTest.lua's hoverprobe step splits by it)
function ns.HoverProbeAged(...) return tickTables.ProbeAged(...) end -- (Tools/offline/hoverbox.lua)
-- (The boxes' age, read and set: the bench perf hover1204 times the aged pass
-- with them kept as now and kept for good, to split off their measuring.)
function ns.HoverBoxAge(seconds, still)
	local was, wasStill = tickTables.BOX_AGE, tickTables.BOX_AGE_STILL
	if seconds then tickTables.BOX_AGE = seconds end
	if still then tickTables.BOX_AGE_STILL = still end
	return was, wasStill
end
function ns.hoverProbeState() return tickTables.probe end -- (its counts: the bench, Tools/offline/hoverbox.lua)
-- What moves the boxes, each a new measure.
do
	local watch = ns.TimedFrame("Frames.lua")
	for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED",
		"PLAYER_ENTERING_WORLD", "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_UPDATE", "UPDATE_CHAT_WINDOWS" }) do
		pcall(watch.RegisterEvent, watch, event)
	end
	pcall(watch.RegisterUnitEvent, watch, "UNIT_AURA", "player")
	watch:SetScript("OnEvent", function() tickTables.probe.boxGen = tickTables.probe.boxGen + 1 end)
end
-- One region's rect into a box, pad (its own units) around it, in screen
-- pixels as GetCursorPosition. A rect that can't be read: the box isn't
-- trusted (box.bad). No rect (not laid out): nothing to hover there.
function tickTables.BoxAdd(box, region, pad)
	if box.bad or not region or not region.GetRect then return end
	if IsForbidden(region) then box.bad = true return end
	local ok, left, bottom, width, height = pcall(region.GetRect, region)
	if not ok then box.bad = true return end
	if left == nil then return end
	local okScale, scale = pcall(region.GetEffectiveScale, region)
	if not okScale or scale == nil or (issecretvalue and (issecretvalue(left) or issecretvalue(bottom)
		or issecretvalue(width) or issecretvalue(height) or issecretvalue(scale))) or scale <= 0 then
		box.bad = true
		return
	end
	local l, r = (left - pad) * scale - 1, (left + width + pad) * scale + 1
	local b, t = (bottom - pad) * scale - 1, (bottom + height + pad) * scale + 1
	if not box.left or l < box.left then box.left = l end
	if not box.right or r > box.right then box.right = r end
	if not box.bottom or b < box.bottom then box.bottom = b end
	if not box.top or t > box.top then box.top = t end
end
-- The buffs' icons (IsNearIcon's walk): every shown one, mouse-enabled or not.
function tickTables.IconShown(child)
	return not IsForbidden(child) and ns.Flag(child:IsVisible())
end
function tickTables.BoxIcons(box, depth, pad, ...)
	for i = 1, select("#", ...) do
		local child = select(i, ...)
		-- (An icon that errors doesn't count, as in IsNearIcon.)
		local ok, shown = pcall(tickTables.IconShown, child)
		if ok and shown then
			tickTables.BoxAdd(box, child, pad)
			if depth > 1 then tickTables.BoxIcons(box, depth - 1, pad, child:GetChildren()) end
		end
	end
end
function tickTables.MeasureBox(entry, kind, box, now)
	local probe = tickTables.probe
	box = box or {}
	probe.boxes[entry] = box
	box.at, box.gen, box.bad = now, probe.boxGen, nil
	box.left, box.right, box.bottom, box.top = nil, nil, nil, nil
	local frame = entry.frame
	if kind == "rect" then
		tickTables.BoxAdd(box, frame, 0)
	elseif kind == "chat" then
		-- (Its rect and its scroll parts', shown or not: one shown later is in.)
		tickTables.BoxAdd(box, frame, 0)
		local name = entry.name
		for _, key in ipairs(ns.CHAT_SCROLL_PARTS) do
			tickTables.BoxAdd(box, frame[key] or (name and _G[name .. key]), 0)
		end
	elseif kind == "tracker" then
		-- (Its sections' rects, as IsEntryHovered's 4 around each.)
		for i = 1, select("#", frame:GetChildren()) do
			local child = select(i, frame:GetChildren())
			if child ~= frame.NineSlice and not IsForbidden(child) then tickTables.BoxAdd(box, child, 4) end
		end
	elseif kind == "buffs" then
		local pad = math.max(ns.db.buffHoverPadX or 20, ns.db.buffHoverPadY or 20)
		tickTables.BoxIcons(box, BUFF_HOVER_DEPTH, pad, frame:GetChildren())
	end
	if probe.counts then probe.counts.measured = probe.counts.measured + 1 end
	return box
end
-- The cursor (x, y) outside all that can make this entry hovered: true. false:
-- inside, or not known (ask the frame).
-- (age: how long a box is kept, BOX_AGE if not given.)
function tickTables.OutsideBox(entry, kind, x, y, now, trust, age)
	if kind == "bars" then
		local box = ns.slotBoxes[entry.frame]
		if not (box and box.left and now - box.at < 2) then return false end
		local reach = (entry.row and ns.hoverReach[entry.row] or 0) * (box.scale or 1)
		return x < box.left - reach or x > box.right + reach or y < box.bottom - reach or y > box.top + reach
	elseif kind == "spot" then
		local rect, scale = entry.savedRect, entry.savedEffectiveScale
		if not ((entry.shrunk or entry.parkedFullSize) and rect and rect[1] and scale and scale > 0) then return false end
		x, y = x / scale, y / scale
		return x < rect[1] or x > rect[1] + rect[3] or y < rect[2] or y > rect[2] + rect[4]
	end
	if not trust then return false end
	local probe = tickTables.probe
	local box = probe.boxes[entry]
	if not box or box.gen ~= probe.boxGen or now - box.at >= (age or tickTables.BOX_AGE) then
		box = tickTables.MeasureBox(entry, kind, box, now)
	end
	if box.bad then return false end
	if not box.left then return true end -- (nothing there to hover)
	return x < box.left or x > box.right or y < box.bottom or y > box.top
end
function tickTables.ProbeLists(now)
	local probe = tickTables.probe
	-- (And a stand-in changed, ns.hoverStandInVersion: the same frame under the
	-- mouse may now count for another.)
	if probe.version == ns.managedVersion and probe.managed == ns.managed and now - probe.builtAt < 1
		and probe.underTest == ns.minimapUnderTest and probe.standIns == ns.hoverStandInVersion then
		return probe
	end
	-- (Only the second gone by: the kept focus answers stand unless a frame's
	-- kind changed. They were let go every second, 70 frames asked again, run q9305.)
	local same = probe.version == ns.managedVersion and probe.managed == ns.managed
		and probe.underTest == ns.minimapUnderTest and probe.standIns == ns.hoverStandInVersion
	probe.version, probe.managed, probe.builtAt, probe.underTest = ns.managedVersion, ns.managed, now, ns.minimapUnderTest
	probe.standIns = ns.hoverStandInVersion
	wipe(probe.focusList)
	wipe(probe.posList)
	for _, entry in ipairs(ns.managed) do
		entry.row = entry.row or ns.HoverRowFor(entry)
		local kind = tickTables.ProbeKind(entry)
		if kind ~= entry.probeKind then same = false end
		entry.probeKind = kind
		if kind == "focus" then
			probe.focusList[#probe.focusList + 1] = entry
		elseif kind ~= "never" then
			probe.posList[#probe.posList + 1] = entry
		end
	end
	if not same then probe.focus = probe end -- (none yet: every frame asked)
	return probe
end
-- (Mouse moves stood in by Dev/PerfTest.lua and Tools/offline/hoverbox.lua
-- set probe.counts: entries asked, answered by a box, left as they were.)
function tickTables.ProbeNew()
	local now, focus, Hovered = GetTime(), MouseFocus(), tickTables.Hovered
	local probe = tickTables.ProbeLists(now)
	local counts = probe.counts
	local focusMoved = focus ~= probe.focus
	if focusMoved then
		for _, entry in ipairs(probe.focusList) do
			local over = Hovered(entry, focus)
			if counts then counts.asked = counts.asked + 1 end
			local was = entry.hoverWas or false
			entry.hoverWas = over
			if over ~= was then
				tickTables.hoverMouse.at = -math.huge -- (the pass asks every frame afresh)
				return true
			end
		end
		probe.focus = focus
	elseif counts then
		counts.kept = counts.kept + #probe.focusList
	end
	local x, y = ns.CursorPosition()
	local trust = not (ns.FramesFollowing and ns.FramesFollowing()) and not (ns.EditModeActive and ns.EditModeActive())
	-- (Trusted again after frames moved: every box measured afresh.)
	if trust and not probe.trusted then probe.boxGen = probe.boxGen + 1 end
	probe.trusted = trust
	for _, entry in ipairs(probe.posList) do
		local kind = entry.probeKind
		-- (A bar with a frame under the mouse: its answer goes by that frame alone.)
		if kind ~= "bars" or focus == nil or focusMoved then
			local over
			if not entry.hoverWas and (kind ~= "bars" or focus == nil) and not tickTables.RectFocus(entry, kind, focus)
				and tickTables.OutsideBox(entry, kind, x, y, now, trust) then
				over = false
				if counts then counts.boxed = counts.boxed + 1 end
			else
				over = Hovered(entry, focus)
				if counts then counts.asked = counts.asked + 1 end
			end
			if over ~= (entry.hoverWas or false) then
				entry.hoverWas = over
				probe.focus = probe -- (the rest not asked: all of them next time)
				tickTables.hoverMouse.at = -math.huge
				return true
			end
			entry.hoverWas = over
		elseif counts then
			counts.kept = counts.kept + 1
		end
	end
	local mouse = tickTables.hoverMouse
	mouse.x, mouse.y, mouse.focus, mouse.at = x, y, focus, now
	return false
end
-- The frames pass with the mouse where it was, on the same frame, its kept
-- answers only aged (0.6 s): every faded frame's answer brought up to date
-- as the probe does (a focus frame's stands with the same frame under the
-- mouse; one that goes by where the cursor is, by its box), the walk not
-- ended at a change. A frame moving or showing under a still mouse changes
-- the frame under it (asked afresh) or a box (measured again BOX_AGE on, or
-- at once on what moves them). /perf 2026-12-04.
-- Its boxes kept BOX_AGE_STILL, not BOX_AGE: calm passes come ~1 s apart, so
-- each measured all ~28 again, 0.34 ms and 1.1 KB a pass, more than asking
-- every frame afresh (bench q87b0, 2026-12-04). What moves them (your auras,
-- the UI's scale, Edit Mode, the quest list, chat windows, a loading
-- screen) still measures them again at once. ns.perfOld.boxAgeStill: BOX_AGE.
tickTables.BOX_AGE_STILL = 5
function tickTables.ProbeAged(now, focus, x, y)
	local Hovered = tickTables.Hovered
	local age = not (ns.perfOld and ns.perfOld.boxAgeStill) and tickTables.BOX_AGE_STILL or nil
	local probe = tickTables.ProbeLists(now)
	local counts = probe.counts
	local focusMoved = focus ~= probe.focus
	if focusMoved then
		for _, entry in ipairs(probe.focusList) do
			entry.hoverWas = Hovered(entry, focus)
			if counts then counts.asked = counts.asked + 1 end
		end
		probe.focus = focus
	elseif counts then
		counts.kept = counts.kept + #probe.focusList
	end
	local trust = not (ns.FramesFollowing and ns.FramesFollowing()) and not (ns.EditModeActive and ns.EditModeActive())
	if trust and not probe.trusted then probe.boxGen = probe.boxGen + 1 end
	probe.trusted = trust
	for _, entry in ipairs(probe.posList) do
		local kind = entry.probeKind
		if kind ~= "bars" or focus == nil or focusMoved or entry.hoverWas == nil then
			if not entry.hoverWas and (kind ~= "bars" or focus == nil) and not tickTables.RectFocus(entry, kind, focus)
				and tickTables.OutsideBox(entry, kind, x, y, now, trust, age) then
				entry.hoverWas = false
				if counts then counts.boxed = counts.boxed + 1 end
			else
				entry.hoverWas = Hovered(entry, focus)
				if counts then counts.asked = counts.asked + 1 end
			end
		elseif counts then
			counts.kept = counts.kept + 1
		end
	end
end

-- (As before 2026-12-03: every faded frame asked each probe.)
function tickTables.ProbeOld()
	local changed = false
	local focus, Hovered = MouseFocus(), tickTables.Hovered
	for _, entry in ipairs(ns.managed) do
		entry.row = entry.row or ns.HoverRowFor(entry)
		local over = Hovered(entry, focus)
		if over ~= (entry.hoverWas or false) then changed = true end
		entry.hoverWas = over
	end
	local mouse = tickTables.hoverMouse
	mouse.x, mouse.y = ns.CursorPosition()
	mouse.focus, mouse.at = MouseFocus(), GetTime()
	return changed
end
function ns.HoverProbe()
	if not ns.db.mouseover then return false end -- (the mouse brings nothing up)
	if ns.whyPicking then return true end -- (Inspect picking frames: as before)
	-- (Nothing faded and no unit frame part hidden: the mouse brings nothing up
	-- either. A count kept as each fades, ns.FadedEntryCount. Inert plan 2026-12-03.)
	-- (But not with the mouse on a row at the last pass: its time to stay starts
	-- as the mouse leaves, so that's looked for. Checkup 2026-12-12.)
	if ns.FadedEntryCount() == 0 and next(tickTables.mouseRowsWas) == nil
		and not (ns.AnyUnitPartHidden and ns.AnyUnitPartHidden()) then
		return false
	end
	if ns.framePassTimes then ns.framePassTimes.probes = (ns.framePassTimes.probes or 0) + 1 end
	if ns.perfOld and ns.perfOld.hover then return tickTables.ProbeOld() end
	return tickTables.ProbeNew()
end
ns.ProfileName(ns.HoverProbe, "HoverProbe")
-- (Dev tests, Dev/FlareUISupportTest.lua: the last pass's rows the mouse is
-- on and the groups it brought up. Read-only, the pass's own tables.)
function ns.HoverRowsNow() return tickTables.hovered, tickTables.groupsUp end

-- The dirty set (/perf 2026-12-03, the user: "Build 2"): a pass works each
-- frame's target out only where something it goes by moved since the last
-- pass. The rest stand: at their target last time, nothing they go by moved,
-- their target is the same. A whole walk when an input not kept by row moved
-- (tickTables.InputsMoved: a fight, the chat, the timers kept up, the
-- settings...), the combat list's answers moved, something odd is on (death,
-- immersive, Edit Mode, a layout change, a preview, a frame key, Inspect, the
-- debug lines), and every DIRTY_FULL_EVERY seconds whatever (a setting
-- changed by /run, say). By row: hovered, triggered, auraOnly, pinged moved
-- (tickTables.DiffRows). Always walked: the frames whose target goes by more
-- than their row (tickTables.WalkAlways: your own frames, the swing bars,
-- chat, the buff frames, the tracker, the minimap, unit frames with parts...)
-- and any not at its target. A frame left standing faded is still put back
-- if the game changed its alpha, and its clicks seen to, as each pass did.
-- ns.perfOld.frames: every frame each pass, as before (the bench and
-- Tools/offline/framesdirty.lua's old-vs-new: the same alphas every pass).
-- (On tickTables: this file is at Lua's 200 locals.)
tickTables.DIRTY_FULL_EVERY = 2 -- (seconds)
tickTables.dirty = { was = {}, rows = {}, walk = {}, fullAt = -math.huge, listWas = {},
	hovered = {}, triggered = {}, auraOnly = {}, pinged = {} }
-- (Counts for the bench and the offline test: passes whole or not, frames walked or left.)
ns.framesDirty = { full = 0, partial = 0, walked = 0, left = 0, why = {} }
-- (Why a pass walked every frame, for a CPU recording's counts: the inputs
-- in InputsMoved's order.)
tickTables.DIRTY_INPUTS = { "CineMode", "a fight", "own party rows", "the personal resource display", "a chat peek",
	"typing", "the chat input box", "an unread whisper", "minimap always", "waypoint always", "keep minimap open",
	"a quest timer", "a tracker timer", "pet unhappy", "the flash test", "a buff peek", "debuffs only",
	"a debuff peek", "a buff peek's time", "a new buff unknown", "a new weapon enchant", "after a fight",
	"the Calm Timer", "the settings", "the frames found", "the frames walked", "the profile", "a settings row hovered" }
-- (Whether any of the pass's inputs not kept by row moved since the last
-- pass. Each kept, all of them every pass.)
function tickTables.InputsMoved(...)
	local was, moved = tickTables.dirty.was, nil
	for i = 1, select("#", ...) do
		local value = (select(i, ...))
		if was[i] ~= value then
			was[i] = value
			moved = moved or i
		end
	end
	return moved
end
-- (The rows whose answer moved, into changed; was kept as cur is now.)
function tickTables.DiffRows(changed, cur, was)
	for key, value in pairs(cur) do
		if was[key] ~= value then changed[key] = true end
	end
	for key, value in pairs(was) do
		if cur[key] ~= value then changed[key] = true end
	end
	wipe(was)
	for key, value in pairs(cur) do was[key] = value end
end
-- (The combat list's answers moved: its keys are frames' names and rows'
-- group keys, so any move walks every frame. Its copy kept.)
function tickTables.ListMoved(list)
	local was, moved = tickTables.dirty.listWas, false
	list = list or NO_DEFAULTS
	for key, value in pairs(list) do
		if was[key] ~= value then moved = true break end
	end
	if not moved then
		for key, value in pairs(was) do
			if list[key] ~= value then moved = true break end
		end
	end
	if moved then
		wipe(was)
		for key, value in pairs(list) do was[key] = value end
	end
	return moved
end
tickTables.WALK_GROUPS = { chat = true, swing = true, quests = true, questtimer = true, minimap = true }
tickTables.WALK_NAMES = { BuffFrame = true, TemporaryEnchantFrame = true, DebuffFrame = true,
	GeneralDockManager = true }
-- (A frame whose target goes by more than its row's answers, or which the
-- pass does more for than set its alpha: walked every pass.)
function tickTables.WalkAlways(entry)
	-- (What can't change, kept on the entry.)
	if entry.walkFixed == nil then
		local name, group = entry.name, entry.group
		entry.walkFixed = tickTables.WALK_GROUPS[group] or LOOSE_PART_GROUPS[group] or personalPower.GROUPS[group]
			or entry.shrinkWhenFaded or entry.frame == Minimap or entry.frame == _G.ObjectiveTrackerFrame
			or (name and (PORTRAIT_FRAMES[name] or ns.PET_FRAMES[name] or tickTables.WALK_NAMES[name]
				or ns.UNIT_PART_FRAME_NAMES[name] or ns.COOLDOWN_BAR_GROUPS[name] or ns.CHAT_PART_ROW[name]))
			and true or false
	end
	if entry.walkFixed then return true end
	local frame = entry.frame
	return entry.ownAlpha or entry.backgroundAlpha or entry.shrunk or entry.parkedFullSize or entry.fadeCastEnd
		or entry.manaSecret or entry.standInSecret or entry.curveDrawn
		or frame == artStandIn or frame == personalPower.standIn or frame == personalPower.healthStandIn
		or followsRow[frame] or ns.chatPeekUntil[frame] or ns.chatLinkRole[frame] or ns.chatLinkBackdrop[frame]
		or ns.chatPanelOwner[frame]
end
-- (The frames this pass walks: every one (whole: why, or nil) or those that
-- can't stand. One left standing faded: put back if changed, its clicks seen
-- to, as the walk's own "kept faded" does.)
function tickTables.DirtyWalk(entries, whole, now, ownPartyRows)
	local d, counts = tickTables.dirty, ns.framesDirty
	if not whole and (now - d.fullAt >= tickTables.DIRTY_FULL_EVERY or now < d.fullAt) then whole = "its time" end
	if whole then
		d.fullAt = now
		counts.full, counts.walked = counts.full + 1, counts.walked + #entries
		counts.why[whole] = (counts.why[whole] or 0) + 1 -- (a handful of fixed names)
		if ns.profiling then ns.ProfileCount("frames pass dirty: every frame: " .. whole) end
		return entries
	end
	counts.partial = counts.partial + 1
	local walk, rows = wipe(d.walk), d.rows
	for _, entry in ipairs(entries) do
		local stood = entry.dirtyTarget
		if stood == nil or entry.alpha ~= stood or rows[(ownPartyRows and entry.rspGroup) or entry.row]
			or (entry.row and rows[entry.row]) or tickTables.WalkAlways(entry) then
			walk[#walk + 1] = entry
		elseif stood == 0 then
			ReapplyIfChanged(entry)
			ns.UpdateEntryClicks(entry, entry.hiddenFloor or 0)
		end
	end
	counts.walked, counts.left = counts.walked + #walk, counts.left + #entries - #walk
	if ns.profiling then ns.ProfileCount("frames pass dirty: some frames", 1) end
	return walk
end
-- A row set to follow another comes up with it for what its ticks and rule
-- don't say: the mouse on the leader or its Mouseover groups, their events,
-- the Death Cam keeping them. Only the ticks and rule went along (ns.FollowKey),
-- so Action bar 6 following Action bar 1 came up only under the mouse itself
-- (a player, 2026-12-20). Through a chain, one way. up: row -> true, the
-- hovered, triggered or kept rows. rows: nil, or triggered's auraOnly and
-- pinged, so a follower comes up as its leader does. A table read or two per
-- following row a pass, nothing made. Offline followhovermatrix.lua.
function tickTables.FollowRow(up, key, auraOnly, pinged)
	local leader = ns.RowLeader(key)
	for _ = 1, 10 do -- (a loop, which the menu doesn't offer, ends here)
		if not leader then return end
		if up[leader] then
			if auraOnly then
				if not up[key] then
					auraOnly[key], pinged[key] = auraOnly[leader], pinged[leader]
				elseif not auraOnly[leader] then
					auraOnly[key] = nil
				end
			end
			up[key] = true
			return
		end
		leader = ns.RowLeader(leader)
	end
end
function tickTables.FollowUp(up, auraOnly, pinged)
	if next(up) == nil then return end
	local follow = ns.db.rowFollow
	if follow then
		for key in pairs(follow) do tickTables.FollowRow(up, key, auraOnly, pinged) end
	end
	for key in pairs(ns.FOLLOW_DEFAULTS) do
		if not follow or follow[key] == nil then tickTables.FollowRow(up, key, auraOnly, pinged) end
	end
end
-- (Why this pass walks every frame, or nil. All four asked every pass, in
-- the call's order, so each keeps its copy.)
function tickTables.DirtyWhy(cinematic, odd, listMoved, input)
	if ns.perfOld and ns.perfOld.frames then return "the old code" end
	if not cinematic then return "out of CineMode" end
	if odd or ns.layoutFadeUntil or ns.previewRows or ns.frameForceOn or ns.fadeDemo then
		tickTables.dirty.oddWas = true
		return "death, immersive, Edit Mode, a layout change, a preview or a frame key"
	end
	-- (Just over: every frame once more, or those it had fully up would stand there, with nothing of their row's moved, till
	-- the next whole pass: the bars, bags, XP bar and the buffs' arrow some seconds after a demo, 2026-12-26.)
	if tickTables.dirty.oddWas then
		tickTables.dirty.oddWas = nil
		return "a preview or the like just over"
	end
	if ns.whyLook or ns.whyPicking or ns.mmRec or ns.padDebug or ns.auraDebug or ns.framePassTimes then
		return "a debug look"
	end
	if listMoved then return "the combat list" end
	if input then return tickTables.DIRTY_INPUTS[input] or "?" end
end

-- Opacity while hidden (CineMode tab: db.hiddenAlpha; a row's own in its
-- Rule editor: db.rowHiddenAlpha, row key -> 0-1): how much of a frame
-- CineMode hides still shows. Kept on the entry (entry.hiddenFloor, nil for
-- none) and drawn by ApplyAlpha: entry.alpha still says 0 = hidden, so all
-- that goes by it (clicks aside, hover, peeks, the kept-faded check) is as
-- it was. A row with none of its own takes the row it follows's, then the
-- CineMode tab's. Never for what must be gone, not just CineMode's hiding:
-- the shrunk minimap, frames drawn by the game's secret curves, stand-ins
-- read by other frames, unused swing bars, a frame key's hide, Immersive,
-- Edit Mode, a layout change and a profile's preview. The death fade keeps
-- it (the user, 2026-12-10). Asked per frame a pass, only while something
-- is set: a table read or two, nothing made.
-- (On tickTables and ns, not locals: this file is at the 200 locals cap.)
tickTables.hiddenRowOf = setmetatable({}, { __mode = "k" }) -- entry -> its grid row key, or false
function tickTables.HiddenRow(entry)
	local rowOf = tickTables.hiddenRowOf
	if tickTables.hiddenRowVersion ~= ns.managedVersion then
		wipe(rowOf)
		tickTables.hiddenRowVersion = ns.managedVersion
	end
	local key = rowOf[entry]
	if key == nil then
		key = false
		-- (As Inspect finds it, UI/Why.lua: a row naming the frame, then its group.)
		for _, item in ipairs(ns.COMBAT_SHOW) do
			for _, name in ipairs(item.frames or NO_DEFAULTS) do
				if name == entry.name then key = item.key break end
			end
			if key then break end
		end
		if not key then
			for _, item in ipairs(ns.COMBAT_SHOW) do
				for _, group in ipairs(item.groups or NO_DEFAULTS) do
					if group == entry.group then key = item.key break end
				end
				if key then break end
			end
		end
		rowOf[entry] = key
	end
	return key or entry.row
end
-- (The CineMode tab's Opacity while hidden, 0-1: 0 with its Settings switch
-- off (or a page over it), as its slider greys. Through ns.PageSetting, not
-- ns.Setting: Allow outside CineMode isn't asked, the floor is CineMode's
-- own. A row's own value stays with the switch off, the user's pick
-- 2026-12-10. Offline hiddenalphatabmatrix.lua.)
function ns.TabHiddenAlpha()
	local value = ns.db.hiddenAlpha
	if not value or value <= 0 then return 0 end
	return ns.PageSetting("hiddenAlpha") or 0
end
-- (A row's opacity while hidden, 0-1: its own, the row it follows's, or
-- the CineMode tab's. For the menus too.)
function ns.RowHiddenAlpha(key)
	local db = ns.db
	local own = db.rowHiddenAlpha
	local value = key and own and own[key]
	if value == nil and key and own and next(own) ~= nil then
		local leader = ns.FollowKey(key)
		if leader ~= key then value = own[leader] end
	end
	return value or ns.TabHiddenAlpha()
end
function ns.UpdateHiddenFloor(entry, target, allowed)
	local floor
	local db = ns.db
	if allowed and (target < 1 or entry.alpha < 1) and (ns.TabHiddenAlpha() > 0 or next(db.rowHiddenAlpha) ~= nil)
		and not ns.layoutFadeUntil and not ns.previewRows and not entry.shrinkWhenFaded
		and not entry.manaSecret and not entry.standInSecret
		and entry.frame ~= personalPower.standIn and entry.frame ~= personalPower.healthStandIn
		and entry.frame ~= artStandIn
		and not (entry.group == "swing" and ns.IsSwingBarUnused(entry.name))
		and not (ns.frameForceOn and ns.FrameForced(entry) == "hide") then
		if entry.drift == nil then entry.drift = entry.frame.CinematicDrift or false end
		if not entry.drift then
			floor = ns.RowHiddenAlpha(tickTables.HiddenRow(entry))
			if floor <= 0 then floor = nil elseif floor > 1 then floor = 1 end
		end
	end
	-- (On its way up it keeps the floor it had: out of CineMode the faint
	-- bars fade up from it, not dip first. Offline hiddenalpha.lua.)
	if not floor and entry.hiddenFloor and target > entry.alpha then return end
	if floor ~= entry.hiddenFloor then
		entry.hiddenFloor = floor
		-- (Drawn again now: a frame kept hidden isn't, till something moves it.)
		if entry.alpha < 1 then ns.SetEntryAlpha(entry, entry.alpha) end
	end
end
-- (Whether a row has frames CineMode fades: the rule editor's Opacity
-- while hidden is for those rows only. On opening it: a walk of the frames.)
function ns.RowFadesFrames(key)
	if not key then return false end
	-- (Drawn inside the player frame, they take its opacity.)
	if key == "totemtimers" and not ns.TotemTimersApart() then return false end
	for _, entry in ipairs(ns.managed) do
		if tickTables.HiddenRow(entry) == key then return true end
	end
	return false
end
-- (What's on the screen for a frame's fade: its floor up to full.)
function ns.DrawnAlpha(entry, alpha)
	local floor = entry.hiddenFloor
	alpha = alpha or entry.alpha
	if floor then return floor + (1 - floor) * alpha end
	return alpha
end

function ns.UpdateFrames(cinematic, elapsed)
	-- (/cine debug framepass: where a pass's time goes, ns.framePassTimes.
	-- And while profiling, its parts go to the profiler, ns.ProfileAdd, on a
	-- table of its own: tickTables.passTimes is whichever is in use.)
	tickTables.passTimes = ns.framePassTimes or (ns.profiling and tickTables.passProf) or nil
	local clock = tickTables.passTimes and debugprofilestop
	local tick0 = clock and clock()
	-- (And the slowest pass's own parts: the memory before, for a garbage
	-- collection step landing in it; the switches and the combat list apart.
	-- Kept on the timing table: this function is near Lua's local limit.)
	if clock then tickTables.passTimes.kb0 = collectgarbage("count") end
	ns.questFocusFading = nil -- (the quest tracker's focus, ns.QuestFocusTick: set again below while it fades)
	local now = GetTime()
	SyncSwitches() -- (UpdateReadyOnly: the tick's second half, Core.lua)
	if not ns.isRetail then
		ns.UpdateSwingOrder()
	end
	if clock then tickTables.passTimes.syncAt, tickTables.passTimes.syncKb = clock(), collectgarbage("count") end
	local combatShown
	if cinematic then
		combatShown = GetCombatShownFrames()
	end
	if clock then tickTables.passTimes.combatAt, tickTables.passTimes.combatKb = clock(), collectgarbage("count") end
	local fighting = InCombatLockdown() or ns.Flag(UnitAffectingCombat("player"))
	-- (Casting at an enemy: the rows it brings up fade in over what's left of
	-- the cast, at the Combat fade in time just after it.)
	local castLeft = cinematic and not fighting and ns.StaysInCombat() and ns.HostileCastLeft(now)
	if fighting then
		lastCombatAt = now
		-- (A buff peek from just before the fight doesn't outlast it; ones
		-- in it, just the new one, do. So does one from the last moment
		-- before it, as a proc from the cast that starts the fight: it comes
		-- a moment before the game says you're in combat, and the fight's
		-- own look has counted it as there already. And a short buff's, up
		-- till it runs out: UI/FightBuffs.lua has it by now.)
		if not ns.buffPeekFightSeen then
			local justBefore = now - (ns.buffPeekStartedAt or -math.huge) < 1 -- (seconds)
				and ns.db.buffPeekOnlyNew and not ns.db.buffPeekAfterCombat and not ns.newBuffUnknown
			if not (justBefore or ns.FightBuffsOn and ns.FightBuffsOn()) then
				buffPeekUntil = 0
			end
			ns.buffPeekFightSeen = true
		end
	else
		ns.buffPeekFightSeen = nil
	end
	if ns.Flag(IsFalling()) then
		lastFallingAt = now
	end
	if resurrectRecovering and not IsPlayerRecovering() then
		resurrectRecovering = false
	end
	-- (Only after a fight, fall damage or other health loss (Life Tap), within
	-- the Calm Timer, or after resurrecting: not for a buff cast in town.)
	local portraitAllowed = now - math.max(lastCombatAt, lastFallDamageAt) < ns.db.calmTime
		or resurrectRecovering
	if ns.IsChatActive() then
		ns.chatTypingUntil = now + ns.HoldTime("chatPeekTime")
	end
	local typing = ns.chatTypingUntil > now
	-- (The end times this pass goes by: the pass again as each runs out, not at
	-- its safety timer, Core.lua's ns.WakeFramesAt. Past ones are let be. The
	-- rest as they're read below: the mouse's hold, chat peeks, the cooldowns,
	-- the hostile cast, the swing bars, recovering, the minimap's sweeps.)
	-- (No local for it: this function is near Lua's local limit.)
	tickTables.WakeAt(math.max(lastCombatAt, lastFallDamageAt) + ns.db.calmTime, "end: calm")
	tickTables.WakeAt(ns.chatTypingUntil, "end: typing")
	tickTables.WakeAt(buffPeekUntil, "end: buff peek")
	if ns.BuffEndingPass then ns.BuffEndingPass(now, cinematic, fighting) end
	if ns.StatusBars then tickTables.WakeAt(ns.StatusBars.NextEnd(GetTime()), "end: xp/rep step") end
	tickTables.WakeAt(ns.debuffPeekUntil, "end: debuff peek")
	tickTables.WakeAt(questRevealUntil, "end: quest reveal")
	tickTables.WakeAt(padRevealUntil, "end: gamepad reveal")
	tickTables.WakeAt(pingRevealUntil, "end: ping reveal")
	tickTables.WakeAt(rosterRevealUntil, "end: roster reveal")
	if (ns.db.minimapKeepQuestFor or 0) > 0 then -- (Keep open's quest time, Minimap page)
		tickTables.WakeAt(ns.questActivityAt + ns.db.minimapKeepQuestFor * 60, "end: kept quest")
	end
	if GetQuestTimers and not ns.isRetail then -- (a quest timer's end, Classic clients)
		for i = 1, select("#", GetQuestTimers()) do
			local left = select(i, GetQuestTimers())
			if type(left) == "number" then tickTables.WakeAt(now + left + 0.5, "end: quest timer") end
		end
	end
	-- (The Chat page's extras: none while its switch is off. The chat window
	-- then fades as its Standard Frames row says, the input box still up to type.)
	local chatPage = ns.PageOn("handleChat")
	-- (The Chat page's Typing row: where it's off, just the input box comes up.)
	-- (It's on the Conversations tab: off with it. Audit 2026-11-25.)
	local typingWindows = typing and chatPage and ns.PageOn("tabOn:Chat/page:2")
		and ns.RowOnNow("chat:typing", ns.db.chatShowWhileTyping)
	-- (Then the input box only while it's open: held after, it was an empty bar.)
	local activeEditBox = not typingWindows and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
	-- A whisper tab waiting to be read keeps the whole chat window up, tabs
	-- and all, so it can be clicked (Chat page).
	local whisperUnread = cinematic and chatPage and ns.db.chatUntilWhisperRead and ns.HasUnreadWhisper()
	if chatPage then
		ns.HoldScrolledChat(now)
	end
	-- A docked chat window peeking: the window comes up, with its background,
	-- tabs and buttons as the Chat page ticks them (and for Mouseover groups
	-- with "Chat message" ticked).
	local dockPeek = false
	-- (A peeking window, or the open input box, inside a faded frame of the
	-- chat group, ElvUI's chat panels: that frame comes up with it, or it
	-- can't be seen.)
	local peekHolders = ns.chatPeekHolders
	wipe(peekHolders)
	for chatFrame, untilTime in pairs(ns.chatPeekUntil) do
		if untilTime > now then
			if chatFrame.isDocked or chatFrame == DEFAULT_CHAT_FRAME then
				dockPeek = true
			end
			ns.MarkChatHolders(chatFrame)
		end
	end
	if activeEditBox then
		ns.MarkChatHolders(activeEditBox)
	end
	-- (The Minimap page's switch, for its extras.)
	local minimapPage = ns.PageOn("handleMinimap")
	-- (Keep Open's own switch since 2026-11-17: what keeps it up the whole
	-- time; minimapPage's, Show Advanced's, what brings it up a while.)
	local keepOpenOn = ns.PageOn("minimapKeepOpen")
	-- (The tracking list read only while one of them is on. Audit 2026-11-25.)
	local keepForGathering, keepForCreatures = false, false
	if keepOpenOn or minimapPage then
		keepForGathering, keepForCreatures = ns.IsKeepingMinimapForTracking(now)
	end
	-- (Quest tracker page, its switch on.)
	local questTimerUp = ns.PageOn("handleQuests") and ns.db.questTimerShow and HasQuestTimer()
	-- (Retail: a timer in the quest tracker keeps just that part up.)
	local trackerTimerUp = ns.isRetail and ns.PageOn("handleQuests") and ns.db.questTimerShow and ns.HasTrackerTimer()
	-- (The durability figure: its own Show in row since 2026-12-10, no keep-up here.)
	local petUnhappyUp = ns.Setting("petUnhappyShow") and not (ns.db.petUnhappyHideInCam and ns.activeCam)
		and ns.IsPetUnhappy()
	local questReveal = questRevealUntil > now
	local padReveal = padRevealUntil > now
	local pingReveal = pingRevealUntil > now
	local rosterReveal = rosterRevealUntil > now
	-- Tracking doesn't hold the minimap open in the places ticked under
	-- "Except in" (cities and the like).
	local trackingPaused = (keepOpenOn or minimapPage) and ns.IsTrackingOffHere() -- (Audit 2026-11-25)
	-- Mouseover groups: the rows the mouse is on (each held a while after it
	-- leaves), and the events going on now, bring up every row in their groups.
	-- (The Hover Groups page off: none at all, their events and reach too,
	-- page off = all off. Audit 2026-11-25: only hovering stopped.)
	local hoverGroups = ns.PageOn("mouseover") and ns.GetHoverGroups() or NO_DEFAULTS
	-- (A group that isn't working now, its Show in row saying not here or it
	-- turned Off, is left out: groupOn[group] false. A group left out for its
	-- row still has its frames coming up on their own; one turned Off has the
	-- mouse bring nothing up for them, ns.HoverRowBlocked. Asked once a pass,
	-- the rule's compiled test and no strings, ns.HoverGroupWorks.)
	local groupOn = wipe(tickTables.groupOn)
	local fightNow = fighting and true or false
	for _, group in ipairs(hoverGroups) do
		groupOn[group] = ns.HoverGroupWorks(group, fightNow)
	end
	local hovered, triggered, pinged = wipe(tickTables.hovered), wipe(tickTables.triggered), wipe(tickTables.pinged)
	-- (The groups up this tick, for the mouse or an event: which parts of a unit
	-- frame they bring, ns.SetUnitPartsOff.)
	wipe(tickTables.groupsUp)
	-- Each row's hover reach around its action bar buttons: the widest of
	-- the groups it's in that work now (ns.IsEntryHovered reads it).
	local reach = wipe(ns.hoverReach)
	for _, group in ipairs(hoverGroups) do
		local pad = ns.HoverGroupReach(group)
		for _, key in ipairs(pad > 0 and groupOn[group] and group.members or NO_DEFAULTS) do
			if pad > (reach[key] or 0) then reach[key] = pad end
		end
	end
	-- The raid-style party frames set apart from the raid frames (Standard
	-- Frames page): their own rows (rspGroup) decide for them, not the raid frames'.
	local ownPartyRows = ns.db.raidStylePartySame == false
	-- (Not while Inspect is picking frames, Why.lua: pointing at one would bring it up.
	-- Nor in the welcome window's Fading UI demo, ShowMe.lua: the mouse is on the
	-- window, which lets it through, and its buttons sit over the bars, which
	-- stayed up under it the whole demo, tested 2026-11-20.)
	local tick1 = clock and clock()
	if clock then tickTables.passTimes.kb1 = collectgarbage("count") end
	if cinematic and ns.db.mouseover and not ns.whyPicking and not ns.fadeDemo then
		local mouseRows = wipe(tickTables.mouseRows)
		-- (Asked of every faded frame, many times a second: with the mouse
		-- still, on the same thing, each frame's answer stands, asked again a
		-- few times a second in case a frame showed or moved under it.)
		local mouse = tickTables.hoverMouse
		local x, y = ns.CursorPosition()
		local focus = MouseFocus()
		-- (Turning the camera with the mouse, mouselook: the cursor's hidden
		-- and nothing new is under it, so last time's answers stand.)
		-- (0.6 s: longer than CineMode's idle pass, 0.25 s, Core.lua, or the
		-- answers were always out of date by the next pass and asked again.)
		local same = x == mouse.x and y == mouse.y and focus == mouse.focus or (IsMouselooking and IsMouselooking())
		local still = same and now - mouse.at < 0.6
		-- (Only aged, the mouse where it was on the same frame: each answer
		-- brought up to date the probe's way, not asked afresh. Calm passes
		-- come ~1 s apart, so it was nearly every one, ~0.78 ms, /perf
		-- 2026-12-04. ns.perfOld.hoverAged: asked afresh.)
		-- (And the mouse moved since, over the same frame: the probe's way handles
		-- a moved cursor (the mouse-move probe is it), Tools/offline/hoverbox.lua.
		-- Passes come ~3 s apart moving about, the cursor rarely where it was:
		-- every faded frame asked afresh, ~0.5 ms, the hover part of 9 of the 46
		-- frames over 5 ms turning in a city, /perf 2026-12-06.
		-- ns.perfOld.hoverMoved: only with the mouse where it was, as before.)
		local aged = same
		if not aged and mouse.x ~= nil and not (ns.perfOld and ns.perfOld.hoverMoved) then aged = true end
		if aged and not still and mouse.focus == focus and not (ns.perfOld and ns.perfOld.hoverAged) then
			tickTables.ProbeAged(now, focus, x, y)
			mouse.x, mouse.y, mouse.at = x, y, now
			still = true
		end
		if not still then
			mouse.x, mouse.y, mouse.focus, mouse.at = x, y, focus, now
			-- (Every frame asked below with this frame under the mouse: the
			-- probe's focus answers stand for it, ns.HoverProbe.)
			tickTables.probe.focus = focus
		end
		local padFocus = ns.PadFocusFrame()
		for _, entry in ipairs(ns.managed) do
			entry.row = entry.row or ns.HoverRowFor(entry)
			local over = entry.hoverWas
			if not still or over == nil then
				-- (Over the world: only the few that can be, tickTables.WorldHover.)
				over = tickTables.Hovered(entry, focus)
				entry.hoverWas = over
			end
			-- (The controller in it counts as the mouse on it. Not kept in hoverWas: the mouse's answer.)
			if over or (entry.frame == padFocus
				and not ns.HoverRowBlocked(ownPartyRows and entry.rspGroup or entry.row)) then
				mouseRows[ownPartyRows and entry.rspGroup or entry.row] = true
				-- (/cine debug minimappulse: which frames count as hovered.)
				if ns.mmRec then ns.mmRec.Over(entry, still) end
			end
		end
		-- Rows linger after the mouse leaves. The hold time counts the fade
		-- out, so a row is gone that long after the mouse leaves; a hold
		-- shorter than the fade just starts the fade straight away.
		-- Each group has its own hold (group.stay, else the page's time): a row
		-- stays for the longest of its groups', a group goes when its own ends.
		-- (Counted from the first pass with the mouse off it, then kept as it
		-- was: a camera mode starting or ending doesn't move it. Counted from
		-- the last one with it on, up to 5 s before with the mouse resting, "3
		-- sec" was 1.5 to 3: run qdd9f, 2026-12-12. mouseRowsWas: the rows
		-- it was on last pass, and now.)
		local groupHeld, rowHold = tickTables.groupHeldUntil, wipe(tickTables.rowHold)
		local rowsWas, mouseGroups = tickTables.mouseRowsWas, wipe(tickTables.mouseGroups)
		for row in pairs(mouseRows) do rowsWas[row] = true end
		if next(rowsWas) ~= nil then
			local base, fadeOut = ns.HoldTime("mouseoverHold"), ns.FadeOutTime()
			-- (Only groups a hovered row is in directly: groups sharing a row don't chain.)
			for _, group in ipairs(hoverGroups) do
				local hold, on
				for _, key in ipairs(groupOn[group] and group.members or NO_DEFAULTS) do
					if rowsWas[key] then
						on = on or mouseRows[key]
						hold = hold or ns.HoverGroupHold(group, base)
						if hold > (rowHold[key] or -1) then rowHold[key] = hold end
					end
				end
				if hold then groupHeld[group] = now + math.max(0, hold - fadeOut) end
				-- (Under the mouse counts even with no hold: the camera modes' is 0.)
				if on then
					mouseGroups[#mouseGroups + 1] = group
					tickTables.groupsUp[group] = true
				end
			end
			for row in pairs(rowsWas) do
				hoverHeldUntil[row] = now + math.max(0, (rowHold[row] or base) - fadeOut)
				if mouseRows[row] then hovered[row] = true else rowsWas[row] = nil end
			end
		end
		for row, untilTime in pairs(hoverHeldUntil) do
			if untilTime > now then
				hovered[row] = true
				tickTables.WakeAt(untilTime, "end: mouse hold") -- (its end: the pass again)
			end
		end
		for _, group in ipairs(hoverGroups) do
			local untilTime = groupHeld[group]
			if untilTime and untilTime > now and groupOn[group] then
				if not tickTables.groupsUp[group] then mouseGroups[#mouseGroups + 1] = group end
				tickTables.WakeAt(untilTime, "end: mouse hold")
			end
		end
		for _, group in ipairs(mouseGroups) do
			tickTables.groupsUp[group] = true
			for _, member in ipairs(group.members) do
				hovered[member] = true
			end
		end
	elseif next(tickTables.mouseRowsWas) ~= nil then
		wipe(tickTables.mouseRowsWas) -- (left while nothing looked: no hold to start later)
	end
	local tick2 = clock and clock()
	if clock then tickTables.passTimes.kb2 = collectgarbage("count") end
	local events = tickTables.events
	events.chat, events.whisper, events.typing = dockPeek, whisperUnread, typingWindows
	-- (The Minimap, Quest tracker, Buffs/debuffs and Cooldown Manager pages'
	-- extras: none while their page's switch is off. minimapPage and
	-- keepOpenOn: above, with the tracking reads.)
	local debuffPeekOn = ns.debuffPeekUntil > now or (debuffHeld and ns.db.debuffPeekUntilGone)
	events.aura = cinematic and ns.PageOn("handleBuffs") and (buffPeekUntil > now or ns.buffEnding.up or debuffPeekOn)
	-- (A debuff peek alone brings up just the debuffs, not the buffs beside
	-- them: see auraOnly below.)
	local debuffsOnly = events.aura and buffPeekUntil <= now and not ns.buffEnding.up
	-- (/cine debug peeks: when a peek starts and stops, and why not.)
	if ns.auraDebug and (events.aura or false) ~= (ns.auraDebugWas or false) then
		ns.auraDebugWas = events.aura or false
		ns.AuraSay(("buffs peek %s (CineMode %s, page on %s, peek %.1fs, fight peek %.1fs)"):format(
			events.aura and "on" or "off", tostring(cinematic), tostring(ns.PageOn("handleBuffs")),
			math.max(0, buffPeekUntil - now), math.max(0, ns.debuffPeekUntil - now)))
		-- (Which rows a peek brings up: the groups with New buff or debuff ticked.)
		if events.aura then
			local rows = {}
			for _, group in ipairs(hoverGroups) do
				if groupOn[group] and group.triggers and group.triggers.aura then
					rows[#rows + 1] = table.concat(group.members or {}, "/")
				end
			end
			ns.AuraSay("  rows it brings up: " .. (#rows > 0 and table.concat(rows, ", ") or "none (no group has New buff or debuff ticked)"))
		end
	end
	-- Where pings and the Reveal tab bring it up: its Reveal row (Minimap page;
	-- "not taxi" to start, in place of the Not on flight paths box since
	-- 2026-12-01, the user: "a show in row for reveal"). Keep open's zones and
	-- creature tracking stay down on flight paths, as the box had them by
	-- default; its gathering tracking goes by its Tracking row.
	local revealOff = minimapPage and not ns.IsMinimapRevealHere()
	local keepOnTaxi = keepOpenOn and ns.Flag(ns.OnTaxi())
	events.ping = minimapPage and pingReveal and not revealOff
	if ns.mmRec then
		ns.mmRec.keep = (keepForGathering and not trackingPaused and "gathering tracking")
			or (keepForCreatures and "creature tracking") or nil
	end
	-- (Keep open and Reveal, Minimap page: "Except in" is for gathering tracking only.)
	events.tracking = keepOpenOn and ((keepForGathering and not trackingPaused) or (keepForCreatures and not keepOnTaxi))
		or minimapPage and not revealOff and ns.IsMinimapRevealed(now)
	if ns.DotNameUnasked then ns.DotNameUnasked(now) end
	events.quest, events.roster = ns.PageOn("handleQuests") and questReveal, rosterReveal
	events.gamepad = ns.PageOn("handleGamepad") and padReveal
	if clock then tickTables.passTimes.ev0, tickTables.passTimes.ev0Kb = clock(), collectgarbage("count") end
	-- (Each bar's own Stay up while recharging: Essential's, with Enhanced
	-- Cooldown Manager's bars, and Utility's. A bar comes up only for its own
	-- cooldowns; anything else in the group, for either.)
	local calm = now - lastCombatAt < ns.db.calmTime
	local cooldownsOn = cinematic and ns.PageOn("handleCooldowns")
	local barUp = tickTables.cooldownBarUp
	barUp.essential = cooldownsOn and ns.db.cooldownWhileRecharging and (calm or not ns.db.cooldownAfterCombat)
		and AnyCooldownRecharging(now, "essential") or false
	barUp.utility = cooldownsOn and ns.db.cooldownUtilityWhileRecharging
		and (calm or not ns.db.cooldownUtilityAfterCombat) and AnyCooldownRecharging(now, "utility") or false
	events.cooldown = barUp.essential or barUp.utility
	-- (The page's Flash Test: the Essential and Utility bars up while it plays.)
	local flashTestUp = ns.CooldownFlashTesting(now)
	if clock then tickTables.passTimes.ev1, tickTables.passTimes.ev1Kb = clock(), collectgarbage("count") end
	-- (auraOnly: rows brought up by a buff or debuff peek and nothing else.)
	local auraOnly = wipe(tickTables.auraOnly)
	for _, group in ipairs(hoverGroups) do
		for key, on in pairs(groupOn[group] and group.triggers or NO_DEFAULTS) do
			if on and events[key] then
				for _, member in ipairs(group.members) do
					-- (A cooldown bar: only for its own bar's cooldowns.)
					local bar = key == "cooldown" and ns.COOLDOWN_MEMBER_BAR[member]
					-- (The collapse buffs button: only by hovering, not for a peek.)
					-- (A minimap reveal or ping: only the header parts picked for it.)
					if (not bar or barUp[bar]) and not (key == "aura" and member == "buffcollapse")
						and not ((key == "tracking" or key == "ping") and ns.MinimapRevealHides(member)) then
						if not triggered[member] then auraOnly[member] = key == "aura" or nil end
						if key ~= "aura" then auraOnly[member] = nil end
						triggered[member] = true
						tickTables.groupsUp[group] = true
						if key == "ping" then pinged[member] = true end
					end
				end
			end
		end
	end
	-- (Show while the spellbook is open, Action bars tab: the whole Mouseover
	-- group of its action bar rows comes up with them, bar art, micro menu,
	-- bags and XP bar too, as hovering the bars brings it. The user,
	-- 2026-12-10: on their own Edit Mode layout only the bare buttons came up.
	-- Only while the window is open: 4 frame reads a pass, nothing made.)
	if cinematic and #hoverGroups > 0 and ns.SpellbookOpen() then
		for _, group in ipairs(hoverGroups) do
			if groupOn[group] and ns.SpellbookGroup(group) then
				tickTables.groupsUp[group] = true
				for _, member in ipairs(group.members) do
					triggered[member], auraOnly[member] = true, nil
				end
			end
		end
	end
	-- (Rows that follow one of those come up too.)
	tickTables.FollowUp(hovered)
	tickTables.FollowUp(triggered, auraOnly, pinged)
	-- Mouseover wins over the Unit Frames page: a unit frame up for the mouse
	-- (or with its Mouseover groups) fades in the parts that page hides. Out
	-- of CineMode, the frame under the mouse, held as long (the fade out counted).
	-- (All but the parts unticked in its groups. After the events: they're
	-- groups up too. Out of CineMode no group's up: any group it's in counts.)
	local partsBusy = false
	if clock then tickTables.passTimes.ev2, tickTables.passTimes.ev2Kb = clock(), collectgarbage("count") end
	if ns.SetUnitPartsHovered then
		ns.SetUnitPartsOff(hoverGroups, cinematic and tickTables.groupsUp or nil, groupOn)
		local partsHovered, partsHeldUntil = wipe(tickTables.partsHovered), tickTables.partsHeldUntil
		for _, entry in ipairs(ns.db.mouseover and ns.managed or NO_DEFAULTS) do
			local name = entry.name
			if name and ns.UNIT_PART_FRAME_NAMES[name] then
				if cinematic then
					entry.row = entry.row or ns.HoverRowFor(entry)
					partsHovered[name] = hovered[ownPartyRows and entry.rspGroup or entry.row]
				else
					if ns.IsEntryHovered(entry) then
						entry.row = entry.row or ns.HoverRowFor(entry)
						local row = ownPartyRows and entry.rspGroup or entry.row
						-- (Its groups all Off: the mouse brings nothing up, as in CineMode.)
						if not ns.HoverRowBlocked(row) then
							local hold = ns.HoverRowHold(row, groupOn, ns.HoldTime("mouseoverHold"))
							partsHeldUntil[name] = now + math.max(0, hold - ns.FadeOutTime())
						end
					end
					partsHovered[name] = (partsHeldUntil[name] or 0) > now
					-- (Held after the mouse left: the pass keeps going till it lets go.)
					if partsHovered[name] then partsBusy = true end
				end
			end
		end
		if ns.SetUnitPartsHovered(partsHovered, elapsed) then partsBusy = true end
	end
	if clock then tickTables.passTimes.ev3, tickTables.passTimes.ev3Kb = clock(), collectgarbage("count") end

	-- Dead, with the death camera watching: everything goes, quickly, whatever
	-- would normally keep it up (the release button is a popup: it stays).
	-- Hovering still shows it.
	local deathFade = cinematic and ns.DeathCinematicWanted and ns.DeathCinematicWanted()
	-- (But the rows of the groups picked on the Death Cam page: up throughout.)
	local deathKept = wipe(tickTables.deathKept)
	if deathFade and ns.db.deathKeepGroups then
		for _, group in ipairs(hoverGroups) do -- (none with their page off: Audit 2026-11-25)
			if ns.db.deathKeepGroups[ns.HoverGroupId(group)] then
				for _, key in ipairs(group.members or NO_DEFAULTS) do deathKept[key] = true end
			end
		end
		tickTables.FollowUp(deathKept)
	end
	-- Chat Cam's Ultra immersive: through a conversation the whole UI goes,
	-- CineMode or not, hovering and all (typing still shows the input box).
	local immersive = ns.ChatCamImmersive and ns.ChatCamImmersive() or false
	-- Edit Mode open: every frame up, CineMode or not, so the frames being
	-- placed can be seen (faded, the party frames showed only on hover).
	local editingLayout = ns.EditModeActive and ns.EditModeActive() or false

	-- Keep minimap open indoors (Minimap page): see RedrawMinimapWhenShown.
	local keepIndoors = keepOpenOn and (ns.db.minimapIndoors and IsIndoors and ns.Flag(IsIndoors())
		or ns.db.minimapKeepQuest and ns.HasTrackedQuest()
			-- (Only after progress: 0 is off.)
			and ((ns.db.minimapKeepQuestFor or 0) <= 0 or now - ns.questActivityAt < ns.db.minimapKeepQuestFor * 60)
		-- (Retail: hunting your prey.)
		or ns.db.minimapKeepPrey and ns.IsHuntingPrey(now)
		-- (Zones you picked: not on flight paths.)
		or not keepOnTaxi and ns.IsMinimapKeptInZone())
	-- (The Minimap and Waypoint rows' Always: only while the row has no rule,
	-- ns.AlwaysTickOn.)
	local minimapAlways, waypointAlways = ns.AlwaysTickOn("minimap"), ns.AlwaysTickOn("waypoint")

	-- (Up unless their rows' frames are faded below: let go, they're up.)
	personalPower.health, personalPower.level, personalPower.mana = 1, 1, 1
	local chatButtonsAlpha
	-- (Every frame at its alpha, none fading: ns.framesSettled, so the tick
	-- can run this pass less often, Core.lua.)
	-- (The quest tracker's focus says it's fading in the loop below: after it.)
	local settled = not ns.layoutFadeUntil and not ns.previewRows and not partsBusy
	if ns.profiling and not settled then
		ns.ProfileCount("frames not settled: " .. (ns.layoutFadeUntil and "layout fade" or ns.previewRows and "preview"
			or "unit frame parts held after the mouse"))
	end
	if clock and partsBusy and ns.framePassTimes then
		local unsettled = ns.framePassTimes.unsettled
		unsettled["unit frame parts held after the mouse"] = (unsettled["unit frame parts held after the mouse"] or 0) + 1
	end
	local tick3, targetTime = clock and clock(), 0
	if clock then
		-- (And "applying" in its parts, summed over the frames: the fight's
		-- end pass was 4-5 ms of it with nothing saying what, /perf
		-- 2026-12-03. Fields, not locals: the file is at Lua's limit.)
		local t = tickTables.passTimes
		t.kb3, t.aKept, t.aFade, t.aCurve, t.aChat, t.aRows = collectgarbage("count"), 0, 0, 0, 0, 0
	end
	-- (The frames left fading after this pass, which the passes in between
	-- fade on alone, ns.UpdateFadingFrames. Not with a fade whose pace
	-- changes as it goes: a cast at an enemy's, the death fade's.)
	wipe(tickTables.fading)
	tickTables.outStarts = 0
	wipe(tickTables.outGroups)
	wipe(tickTables.chatButtons)
	wipe(tickTables.prdRows)
	-- (A cast at an enemy's fades too, since 2026-12-03: each keeps the cast's
	-- end (entry.fadeCastEnd) and the steps pace it by that, ending with the
	-- cast as the whole pass did. They held the whole pass every tick through
	-- each cast out of a fight. An interrupt or stop wakes a whole pass.)
	-- (ns.perfOld.cheap: as before, for Tools/offline/fadecheap.lua's old-vs-new.)
	local oldCheap = ns.perfOld and ns.perfOld.cheap
	tickTables.fadeOnly = not (oldCheap and castLeft) and not deathFade and not immersive and settled
	-- (A CPU recording: why the steps after this pass can't be the in-between
	-- ones, the first thing found: "frames pass not cheap: <why>", counted
	-- by the tick, Core.lua, as each whole pass for a fade runs. 2026-12-02.)
	tickTables.notCheap = ns.profiling and not tickTables.fadeOnly and (oldCheap and castLeft and "a cast at an enemy"
		or deathFade and "the death fade" or immersive and "immersive" or ns.layoutFadeUntil and "a layout change"
		or ns.previewRows and "a profile's preview" or partsBusy and "unit frame parts fading after the mouse") or nil
	-- (The personal resource display switched off in the game: its rows
	-- have nothing to fade, so they're left out, as they are, till it's back.)
	local displayOff = not personalPower.displayOn
	local entries = personalPower.PassEntries(ns.managed, not displayOff, tickTables.passEntries)
	-- (Inspect and the Why window, Why.lua: this tick's Advanced pages' state,
	-- for the frames being looked at.)
	if ns.whyLook then
		local w = tickTables.whyTick or {}
		tickTables.whyTick = w
		w.debuffsOnly, w.auraOnly, w.buffPeekUp = debuffsOnly, auraOnly, buffPeekUntil > now
		w.buffsOnly, w.buffEndingUp = events.aura and not debuffPeekOn, ns.buffEnding.up
		w.flashTestUp, w.trackerTimerUp, w.questTimerUp = flashTestUp, trackerTimerUp, questTimerUp
		w.revealOff, w.keepOnTaxi, w.trackingPaused, w.cooldownBarUp = revealOff, keepOnTaxi, trackingPaused, barUp
		w.portraitAllowed, w.fighting, w.calm, w.groupOn = portraitAllowed, fighting, calm, groupOn
		w.displayOff, w.chatPage, w.typing = displayOff, chatPage, typing
		ns.whyTick = w
	end
	-- (The dirty set: the frames whose target can't stand, or all of them,
	-- tickTables.DirtyWalk above. The rows' copies and the inputs' kept every
	-- pass, whole or not.)
	wipe(tickTables.dirty.rows)
	tickTables.DiffRows(tickTables.dirty.rows, hovered, tickTables.dirty.hovered)
	tickTables.DiffRows(tickTables.dirty.rows, triggered, tickTables.dirty.triggered)
	tickTables.DiffRows(tickTables.dirty.rows, auraOnly, tickTables.dirty.auraOnly)
	tickTables.DiffRows(tickTables.dirty.rows, pinged, tickTables.dirty.pinged)
	entries = tickTables.DirtyWalk(entries, tickTables.DirtyWhy(cinematic, deathFade or immersive or editingLayout,
		tickTables.ListMoved(combatShown), tickTables.InputsMoved(cinematic, fighting, ownPartyRows, displayOff,
			dockPeek, typingWindows, activeEditBox, whisperUnread, minimapAlways, waypointAlways, keepIndoors,
			questTimerUp, trackerTimerUp, petUnhappyUp, flashTestUp, events.aura, debuffsOnly,
			debuffPeekOn, buffPeekUntil > now, ns.newBuffUnknown, ns.newBuffEnchant, portraitAllowed, calm,
			ns.settingsStamp, ns.managedVersion, #entries, ns.db, ns.peekStamp or 0)), now, ownPartyRows)
	-- (Each frame's parts timed from the last one's end: one clock read a
	-- part, not one more at each start. /perf 2026-12-03: the timers cost
	-- 0.97 ms of a 2.5 ms pass, run q8e44.)
	if clock then tickTables.passTimes.mark = clock() end
	for _, entry in ipairs(entries) do
		local entryStart = clock and tickTables.passTimes.mark
		if entry.ownAlpha then
			SyncOwnAlpha(entry)
		end
		local target = 1
		-- (Typing always shows the input box, to see what you type, and the
		-- chat windows too where the Chat page's Typing row is on.)
		local typingShown = entry.group == "chat" and (typingWindows or (activeEditBox and entry.frame == activeEditBox))
		local chatShowing = (ns.chatPeekUntil[entry.frame] or 0) > now
			or (entry.group == "chat" and peekHolders[entry.frame])
			-- (An unread whisper brings up the Mouseover groups with it ticked,
			-- chat by default.)
			or typingShown
			-- (A docked window peeking brings its tabs and buttons too where the
			-- Chat page ticks them.)
			or (dockPeek and (entry.name == "GeneralDockManager" and ns.db.chatPeekTabs
				or entry.group == "chat" and NEVER_NESTED[entry.name] and ns.db.chatPeekButtons))
			-- (An addon's tabs or buttons linked in their place: FrameLinks.lua.)
			or (dockPeek and (ns.chatLinkRole[entry.frame] == "tabs" and ns.db.chatPeekTabs
				or ns.chatLinkRole[entry.frame] == "buttons" and ns.db.chatPeekButtons))
		-- (A peek's end: the frames' pass again then, Core.lua's ns.WakeFramesAt.)
		if (ns.chatPeekUntil[entry.frame] or 0) > now then tickTables.WakeAt(ns.chatPeekUntil[entry.frame], "end: chat peek") end
		entry.row = entry.row or ns.HoverRowFor(entry)
		-- (Its own row's group is its row too: see ns.RAID_STYLE_PARTY.)
		local ownRow = ownPartyRows and entry.rspGroup
		local row = ownRow or entry.row
		local peeked = ns.peekFrames and entry.name and ns.peekFrames[entry.name]
		-- (Kept up by a setting, or brought up by an event ticked for one of its Mouseover groups.)
		local tracking = ((minimapAlways or keepIndoors)
			and (entry.group == "minimap" or ns.MinimapRevealShows(entry.group)))
			or (waypointAlways and entry.group == "waypoint")
			or (questTimerUp and entry.group == "questtimer")
			or (trackerTimerUp and entry.group == "quests" and entry.frame == _G.ObjectiveTrackerFrame)
			or (petUnhappyUp and entry.name == "PetFrame")
			-- (The mouse on its row in the settings, UI/RowPeek.lua: up till it leaves.)
			or peeked
			or (entry.name and ns.KEEP_UP[entry.name] and ns.KEEP_UP[entry.name]() ~= nil)
			or (flashTestUp and ns.COOLDOWN_BAR_GROUPS[entry.name])
			or (triggered[row] and not (debuffsOnly and auraOnly[row]
				and (entry.name == "BuffFrame" or entry.name == "TemporaryEnchantFrame"))
				-- (...and the other way round: a buff peek alone leaves the debuffs
				-- faded, so a long one you always have, a rested XP debuff, isn't
				-- brought up by every kill's buff.)
				and not (events.aura and not debuffPeekOn and auraOnly[row] and entry.name == "DebuffFrame"))
		-- (The chat's tabs and buttons: by their own rows, not the chat window's.)
		local listShown = combatShown
			and (entry.name and combatShown[entry.name]
				or not ns.CHAT_PART_ROW[entry.name or ""] and combatShown[GROUP_KEY[ownRow or entry.group]])
		local fightingShown = listShown
		-- (Your frames kept up while you recover, or on low mana: PersonalResources.lua.)
		if not fightingShown and cinematic and (PORTRAIT_FRAMES[entry.name] or ns.PET_FRAMES[entry.name])
			and ns.KeepYourFrameUp(PORTRAIT_FRAMES[entry.name], entry, portraitAllowed, fighting) then
			fightingShown = true -- shown like a combat frame, at the normal fade speeds
		end
		if cinematic and not hovered[row] and not chatShowing and not tracking
			and not fightingShown then
			target = 0
		end
		if deathFade and deathKept[row] then
			target = 1
		elseif deathFade and not hovered[row] and not typingShown then
			target = 0
		end
		if immersive and not typingShown then
			target = 0
		end
		-- (Keep up's Fade to, the health rows': up as far as your health says,
		-- PersonalResources.lua.)
		entry.manaSecret = nil
		if target == 0 and cinematic and not deathFade and not immersive and PORTRAIT_FRAMES[entry.name]
			and entry.name ~= "CinematicPersonalPower" and entry.name ~= "CinematicPersonalMana" then
			local fade = ns.KeepUpFadeLevel(PORTRAIT_FRAMES[entry.name], entry, portraitAllowed, fighting)
			if fade then target = fade end
			-- (Under a Show below share the game won't say: it sets the alpha,
			-- PersonalResources.lua. Not the stand-ins: their alpha is read and
			-- worked with, Apply.)
			if target == 0 and entry.frame ~= personalPower.healthStandIn then
				entry.manaSecret = ns.ThresholdSecret(PORTRAIT_FRAMES[entry.name], entry) or nil
			end
		end
		-- (The resource bar's stand-in: a secret share's curve goes to the
		-- bars it drives, not to it: its alpha is read, personalPower.Apply.)
		entry.standInSecret = nil
		if entry.frame == personalPower.standIn and target == 0 and cinematic and not deathFade and not immersive then
			entry.standInSecret = ns.ThresholdSecret(PORTRAIT_FRAMES[entry.name], entry) or nil
		end
		-- (Swing timer page: in CineMode and out, hovering included.)
		if entry.group == "swing" and ns.IsSwingBarUnused(entry.name) then
			target = 0
		end
		local follows = followsRow[entry.frame]
		if follows and ownPartyRows and (entry.rspGroup or entry.rsParty) then
			follows = ns.RAID_STYLE_PARTY[follows] or follows
		end
		if follows and cinematic and not peeked and not hovered[follows] and not triggered[follows]
			and not (combatShown and combatShown[GROUP_KEY[follows]]) then
			target = 0
		end
		-- (The chat's tabs and buttons: never up in CineMode without a chat
		-- window, Chat page's Show in. Typing and docked peeks are chatShowing.)
		if cinematic and entry.group == "chat" and ns.CHAT_PART_ROW[entry.name or ""] and not chatShowing and not peeked
			and not hovered.chat and not triggered.chat and not (combatShown and combatShown[GROUP_KEY.chat]) then
			target = 0
		end
		-- (/cine debug pad: why the gamepad bars come up, as they start to.)
		if ns.padDebug and entry.group == "gamepadbars" then
			local up = target > 0 and cinematic
			if up and not entry.debugUp then
				ns.Print(("gamepad bars up: %s%s%s%s"):format(hovered[entry.row] and "hovered " or "",
					padReveal and "button press " or "", listShown and "fight/target column " or "",
					tracking and not padReveal and "kept up " or ""))
			end
			entry.debugUp = up
		end
		-- (Just the new ones, Buffs/debuffs page: up for a buff peek and nothing
		-- else, the other buff icons fade, and weapon enchants with them (unless one is the new one). Up for
		-- anything else they're all back; fading out, they stay as they are.)
		if entry.name == "BuffFrame" or entry.name == "TemporaryEnchantFrame" then
			-- (Buff running out alone: always just those.)
			local justNew = cinematic and auraOnly[row] and not hovered[row] and not fightingShown and not ns.previewRows
			if buffPeekUntil > now then
				justNew = justNew and ns.db.buffPeekOnlyNew and not ns.newBuffUnknown
			else
				justNew = justNew and ns.buffEnding.up
			end
			-- (/cine debug peeks: why a buff peek shows them all.)
			if ns.auraDebug and entry.name == "BuffFrame" then
				local why = not justNew and buffPeekUntil > now and ("option %s, row %s, peek only %s, hovered %s, " ..
					"fight frame %s, preview %s, buff unknown %s"):format(tostring(ns.db.buffPeekOnlyNew), tostring(row),
					tostring(auraOnly[row]), tostring(hovered[row]), tostring(fightingShown),
					tostring(ns.previewRows ~= nil), tostring(ns.newBuffUnknown)) or nil
				if why ~= ns.newBuffWhy then
					ns.newBuffWhy = why
					if why then ns.AuraSay("buff peek shows all: " .. why) end
				end
			end
			if entry.name == "TemporaryEnchantFrame" then
				if justNew and not (buffPeekUntil > now and ns.newBuffEnchant)
					and not (ns.buffEnding.up and ns.buffEnding.enchant) then target = 0 end
			elseif justNew then
				ns.ShowOnlyNewBuffs(true)
			elseif target > 0 or entry.alpha == 0 then
				ns.ShowOnlyNewBuffs(false)
			end
		end
		-- (Fading out for a profile's layout change, Layouts.lua; then a
		-- profile's preview: just its group up, ns.PreviewProfile.)
		if ns.layoutFadeUntil then
			target = 0
		elseif ns.previewRows and not immersive then
			target = ns.previewRows[row] and 1 or 0
		end
		-- (Shown or hidden by its row's key, Keybinds page: in CineMode and out.)
		if ns.frameForceOn then
			target = ns.FrameForcedTarget(entry, target)
		end
		if editingLayout then
			target = 1
		end
		-- A unit frame up only for a group: the parts unticked there stay hidden
		-- (and while it fades out, or they'd show for the fade). Up for anything
		-- else, a fight or a target, they're as they'd be.
		if ns.HoldUnitParts and ns.UNIT_PART_FRAME_NAMES[entry.name] then
			ns.HoldUnitParts(entry.name, cinematic and target > 0 and (hovered[row] or triggered[row])
				and not fightingShown and not (petUnhappyUp and entry.name == "PetFrame")
				and not (deathFade and deathKept[row]) and not ns.previewRows, target == 0 and entry.alpha > 0)
		end
		-- (Inspect, Why.lua: what decided it, for the frame being looked at.)
		if ns.whyLook and ns.whyLook[entry] then
			ns.WhyNote(entry, target, row, cinematic, hovered, triggered, tracking, listShown, fightingShown,
				chatShowing, typingShown, deathFade, deathKept[row], immersive, follows, events, keepIndoors,
				questTimerUp, petUnhappyUp, hoverGroups, groupOn, combatShown)
		end
		-- (/cine debug minimappulse, Diagnostics.lua: what decided each minimap frame.)
		if ns.mmRec and (entry.group == "minimap" or entry.frame == Minimap) then
			ns.mmRec.Entry(entry, target, row, cinematic, hovered[row], hoverHeldUntil[row], tracking, triggered[row],
				chatShowing, fightingShown, follows, events)
		end
		if entry.frame == Minimap then
			RedrawMinimapWhenShown()
		end
		-- (Show just that quest, Quest tracker page.)
		if entry.frame == _G.ObjectiveTrackerFrame and entry.group == "quests" then
			local shownAnyway = not cinematic or hovered[row] or fightingShown or ns.previewRows
			if ns.questFocusRec then
				ns.questFocusRec("why", ("cinematic %s, hovered %s, fight row %s, preview %s, triggered %s, " ..
					"target %s"):format(tostring(cinematic), tostring(hovered[row]), tostring(fightingShown),
					tostring(ns.previewRows ~= nil), tostring(triggered[row]), tostring(target)))
			end
			local questKb = clock and collectgarbage("count") -- (its garbage apart, inside "applying")
			-- (Kept on the entry for the steps between passes: the tracker
			-- fades there too, ns.UpdateFadingFrames, with its focus after.)
			-- (A search of the quest log holds its own quests up: nothing else
			-- shows the lot, ns.QuestSearchSet.)
			local searching = ns.questSearchOn
			entry.qfShowAll = ((shownAnyway or not ns.db.questRevealOnlyThat) and not searching) and true or false
			entry.qfTimerOnly = (trackerTimerUp and not shownAnyway and not searching
				and (not triggered[row] or (questReveal and ns.db.questRevealOnlyThat))) and true or false
			tickTables.qfEntry = entry -- (for the steps between passes, ns.UpdateFadingFrames)
			ns.QuestFocusTick(entry, entry.qfShowAll, elapsed, entry.qfTimerOnly)
			if questKb and not ns.framePassTimes then
				ns.ProfileAdd("frames pass: quest tracker focus", 0, collectgarbage("count") - questKb)
			end
		end
		-- (A CPU recording: what brought a frame up, or that it went down, when
		-- its target changed: "frames pass up: <group>: <what>", "frames pass
		-- down: <group>". The totem and stance bars and the PRD faded in and out
		-- ~2.3 times a second, keeping the pass full: /perf 2026-11-30.)
		if ns.profiling then
			if entry.profTarget ~= nil and entry.profTarget ~= target then
				if target > 0 then
					local why = (not cinematic and "out of CineMode " or "")
						.. (editingLayout and "Edit Mode " or "") .. (typingShown and "typing " or "")
						.. (chatShowing and "chat " or "") .. (hovered[row] and "hover " or "")
						.. (triggered[row] and "its trigger " or (tracking and "kept up " or ""))
						.. (listShown and "fight/target column " or (fightingShown and "keep up " or ""))
						.. (ns.previewRows and "preview " or "") .. (ns.frameForceOn and "keybind " or "")
						.. (target < 1 and "a share " or "")
					ns.ProfileCount("frames pass up: " .. tostring(entry.group) .. ": " .. (why ~= "" and why or "?"))
				else
					ns.ProfileCount("frames pass down: " .. tostring(entry.group))
				end
				-- (A pass by its timer alone that changed this frame's target: what
				-- the timer caught, tickTables.TimerProbe.)
				if ns.framesPassWhy == "its timer" then
					tickTables.timerChanged = true
					ns.ProfileCount("frames pass timer changed: " .. tostring(entry.group) .. " "
						.. (target > 0 and "up" or "down"))
				end
			end
			entry.profTarget = target
		end
		-- (Its target, for the dirty set: it stands while nothing it goes by moves.)
		entry.dirtyTarget = target
		-- (Under the mouse and on its way up: it takes clicks at once, ClicksWanted.)
		entry.hoverUp = (hovered[row] and target > 0) or nil
		-- (Just shown by the game while the frames rested: right at once.)
		if entry.snapTo then
			entry.snapTo = nil
			if entry.alpha ~= target then ns.SetEntryAlpha(entry, target) end
		end
		-- (Opacity while hidden: how much of it still shows while hidden,
		-- drawn by ApplyAlpha. The death fade keeps it; Immersive and Edit Mode don't.)
		ns.UpdateHiddenFloor(entry, target, (cinematic or deathFade) and not immersive and not editingLayout)
		-- (/cine debug framepass: a frame whose target keeps flipping between
		-- passes, which keeps the pass from settling.)
		if clock and ns.framePassTimes then
			if entry.passTarget ~= nil and entry.passTarget ~= target then
				local flips = ns.framePassTimes.flips
				local name = tostring(entry.name or entry.group)
				flips[name] = (flips[name] or 0) + 1
			end
			entry.passTarget = target
		end
		-- (A background partway only counts while its window's wanted up: with
		-- the window going to 0 it's held where it is (below), and it held
		-- the pass unsettled every tick till the window came up again.
		-- Audit 2026-11-22.)
		local backgroundMoving = target > 0 and entry.backgroundAlpha and entry.backgroundAlpha > 0
			and entry.backgroundAlpha < 1
		if entry.alpha ~= target or backgroundMoving then
			settled = false
			-- (Profiling: which frame kept the pass from settling, /cine debug perf 12.
			-- In a city "frames fading" held the pace busy 25% of frames, run q2b27.)
			if ns.profiling then
				ns.ProfileCount("frames not settled: " .. tostring(entry.name or entry.group)
					.. (backgroundMoving and " (its background)" or ""))
			end
			-- (Only frames whose fade is their alpha and nothing else can fade on
			-- in the passes in between: not a chat window while its background
			-- fades on its own, what shrinks, the minimap, unit frames' parts,
			-- the personal resource rows, the quest tracker, the stand-ins,
			-- secret health. The chat otherwise yes, its buttons' columns kept
			-- with them there: all chat was left out, and each peek for a
			-- message ran the whole pass every other frame for its fade, 93
			-- passes in 20 s in a busy city, /cine debug framepass 2026-11-15.)
			-- (The personal resource rows and their stand-ins, the bar art's
			-- stand-in, unit frames with parts and the target of target fade on
			-- there too, their rows' levels worked out again as they go
			-- (personalPower.Levels): they kept the whole pass going through
			-- every fight's fades, 4 of its 6.6 a second, /perf 2026-12-02.)
			-- (The minimap too while full size: its icons, quest areas and shrink
			-- at 0 go with each step (ns.SetEntryAlpha), and its redraw once shown
			-- with the steps in between too. Shrunk or parked off the screen, the
			-- whole pass. It held the pass through a fight's fades, 1.25 a
			-- second, run qa085 2026-12-02.)
			local group = entry.group
			if group == "chat" and backgroundMoving
				or entry.shrunk or entry.parkedFullSize or LOOSE_PART_GROUPS[group]
				or entry.manaSecret
				or (oldCheap and entry.frame == _G.ObjectiveTrackerFrame) or ns.chatLinkBackdrop[entry.frame] then
				tickTables.fadeOnly = false
				if ns.profiling and not tickTables.notCheap then
					tickTables.notCheap = ("%s: %s (%s)"):format(tostring(group), tostring(entry.name),
						group == "chat" and backgroundMoving and "chat background fading" or entry.shrunk and "shrunk"
						or entry.parkedFullSize and "parked" or LOOSE_PART_GROUPS[group] and "raid tile parts"
						or entry.manaSecret and "faded under secret health or power"
						or entry.frame == _G.ObjectiveTrackerFrame and "quest tracker" or "addon chat panel backdrop")
				end
			end
			-- (A CPU recording: which frames keep the pass from settling, "frames
			-- pass held by: <group>: <frame>", and which of them didn't move
			-- since the last pass, "... stuck: ...": stuck, never at its target,
			-- it keeps the pass full every 1/8 s a whole fight. /perf 2026-11-30.)
			if ns.profiling then
				local who = tostring(entry.group) .. ": " .. tostring(entry.name)
				ns.ProfileCount("frames pass held by: " .. who)
				if entry.passAlpha == entry.alpha then ns.ProfileCount("frames pass held, stuck: " .. who) end
				entry.passAlpha = entry.alpha
			end
			-- (/cine debug framepass: which frames keep the pass from settling.)
			if clock and ns.framePassTimes then
				local name = ("%s (%s)"):format(tostring(entry.name or entry.group), tostring(entry.group))
				local unsettled = ns.framePassTimes.unsettled
				unsettled[name] = (unsettled[name] or 0) + 1
				-- (The last one seen, for the report.)
				ns.framePassTimes.unsettledLast[name] = ("alpha %.3f to %.3f%s"):format(entry.alpha, target,
					entry.alpha == target and (", background %.3f"):format(entry.backgroundAlpha) or "")
			end
		end
		if clock then
			local mark = clock()
			targetTime = targetTime + mark - entryStart
			tickTables.passTimes.mark = mark
		end
		-- (On its way down to the game's secret curve: that from now on, under
		-- our own fade. Hurt, it stays up; it used to fade out, then jump back.)
		if entry.manaSecret and target == 0 and entry.alpha > 0 and not ns.layoutFadeUntil and not ns.previewRows
			and not ns.SecretEased(entry) then
			ns.BeginSecretEase(entry, entry.manaSecret, true)
		end
		if (typingShown or editingLayout) and entry.alpha < 1 then
			-- Pressing Enter shows the chat input (and its window) at once;
			-- opening Edit Mode, every frame.
			ns.SetEntryAlpha(entry, 1)
			if clock then
				local t, mark = tickTables.passTimes, clock()
				t.aFade, t.mark = t.aFade + mark - t.mark, mark
			end
		elseif target == 0 and entry.alpha == 0 and not entry.shrinkWhenFaded
			and not LOOSE_PART_GROUPS[entry.group] and entry.frame ~= artStandIn then
			-- Faded and staying so: put back only if something changed its alpha
			-- (frames setting their own were seen to above).
			if not entry.ownAlpha then
				ReapplyIfChanged(entry)
			end
			-- (Each tick: after a fight, and in and out of Edit Mode, nothing else calls it.)
			ns.UpdateEntryClicks(entry, entry.hiddenFloor or 0)
			if clock then
				local t, mark = tickTables.passTimes, clock()
				t.aKept, t.mark = t.aKept + mark - t.mark, mark
			end
		-- Keep re-applying 0 while hidden in case Blizzard code resets the alpha;
		-- once fully revealed, leave the frame alone.
		elseif entry.alpha ~= target or target == 0 or entry.shrunk then
			local duration
			entry.fadeCastEnd = nil
			if target > entry.alpha then
				-- (A chat window coming up: a copied chat line on it watched every
				-- frame meanwhile, UI/Chat.lua. Nothing while no copy's up.)
				if entry.group == "chat" and ns.WakeChatCopies then ns.WakeChatCopies() end
				if castLeft and listShown and not hovered[row] then
					-- (The time for a whole fade at the pace that ends with the cast.)
					duration = castLeft > 0 and castLeft / (1 - entry.alpha) or ns.db.combatFadeInTime
					if castLeft > 0 then entry.fadeCastEnd = now + castLeft end -- (the steps between: UpdateFadingFrames)
				elseif hovered[row] and ns.IsChatRow(row) then
					duration = ns.CHAT_HOVER_FADE_IN
				else
					duration = GroupFadeTime(entry.group, true)
				end
			else
				duration = deathFade and DEATH_FADE_TIME or GroupFadeTime(entry.group, false)
			end
			-- (A hovered chat's first step a quarter of its fade at most: the
			-- mouse crossing nothing faded skips the pass (Core.lua, HoverProbe),
			-- and the skipped time, up to 0.25 s, came in this step: the whole
			-- 0.1 s fade in one jump, chatlines run q4ac4.)
			-- (A fade out from full past this pass's batch: left at full, in the
			-- fading list below, so the next step starts it, tickTables.FadeOutHeld.)
			if not (target < entry.alpha and entry.alpha >= 1 and not deathFade and tickTables.FadeOutHeld(entry)) then
				ns.SetEntryAlpha(entry, ns.Approach(entry.alpha, target,
					duration == ns.CHAT_HOVER_FADE_IN and entry.fadeTarget ~= target and math.min(elapsed, duration / 4)
						or elapsed, duration))
			end
			if entry.alpha ~= target then
				local fading = tickTables.fading
				fading[#fading + 1] = entry
				entry.fadeTarget, entry.fadeDuration = target, duration
			end
			if clock then
				local t, mark = tickTables.passTimes, clock()
				t.aFade, t.mark = t.aFade + mark - t.mark, mark
			end
		end
		-- (Secret health: the game sets a faded-out health bar's alpha from it.
		-- curveDrawn: so ApplyAlpha between passes draws the curve again.)
		if entry.manaSecret and target == 0 and entry.alpha == 0
			and not ns.layoutFadeUntil and not ns.previewRows then
			-- (Ours: the own-alpha hook on an addon's frame mustn't put it back.)
			entry.settingAlpha = true
			entry.curveDrawn = true
			ns.DrawSecretCurve(entry)
			entry.settingAlpha = nil
		else
			entry.curveDrawn = nil
			-- (Hidden with no curve now, or whole-UI fades: the plain alpha's again.)
			if entry.ease and not entry.ease.bars and target == 0
				and (not entry.manaSecret or ns.layoutFadeUntil or ns.previewRows) then
				ns.EndSecretEase(entry)
			end
		end
		if clock then
			local t, mark = tickTables.passTimes, clock()
			t.aCurve, t.mark = t.aCurve + mark - t.mark, mark
		end
		if NEVER_NESTED[entry.name] and entry.group == "chat" then
			chatButtonsAlpha = math.max(chatButtonsAlpha or 0, ns.DrawnAlpha(entry))
			tickTables.chatButtons[#tickTables.chatButtons + 1] = entry
		end
		-- A chat window up just for a message: its background only where the
		-- Chat page's "Background" is ticked. (Held while the window fades out,
		-- so it doesn't come back for the fade.)
		if entry.isChatWindow == nil then
			entry.isChatWindow = entry.group == "chat" and type(entry.name) == "string"
				and entry.name:match("^ChatFrame%d+$") ~= nil
		end
		-- (An addon's chat panel linked as a window: its backdrop's regions
		-- the same way, by the window it draws: FrameLinks.lua.)
		if entry.isChatWindow or ns.chatLinkBackdrop[entry.frame] then
			if target > 0 then
				-- (Up for a message: as Background says. Kept up by its row's
				-- ticks: as the Chat background row's say. Hovered, typed in,
				-- brought up by its group: always.)
				local peeking = (ns.chatPeekUntil[ns.chatPanelOwner[entry.frame] or entry.frame] or 0) > now
				if peeking then
					tickTables.WakeAt(ns.chatPeekUntil[ns.chatPanelOwner[entry.frame] or entry.frame], "end: chat peek")
				end
				entry.backgroundAlpha = ns.Approach(entry.backgroundAlpha or 1,
					(cinematic and not hovered[row] and not typingShown and not tracking
						and (peeking or fightingShown)
						and not (peeking and ns.db.chatPeekBackground)
						and not (fightingShown and combatShown and combatShown[GROUP_KEY.chatbackground])) and 0 or 1,
					elapsed, hovered[row] and ns.CHAT_HOVER_FADE_IN or GroupFadeTime(entry.group, false))
			end
			if (entry.backgroundAlpha or 1) < 1 or entry.backgroundFaded then
				entry.backgroundFaded = entry.backgroundAlpha < 1
				if ns.chatLinkBackdrop[entry.frame] then
					entry.backgroundTextures = ns.chatLinkBackdrop[entry.frame]
				elseif not entry.backgroundTextures then
					entry.backgroundTextures = {}
					for _, key in ipairs(ns.CHAT_BACKGROUND_TEXTURES) do
						local texture = _G[entry.name .. key]
						if texture and texture.SetAlpha then
							entry.backgroundTextures[#entry.backgroundTextures + 1] = texture
						end
					end
				end
				for _, texture in ipairs(entry.backgroundTextures) do
					ns.FadeRelative(texture, entry.backgroundAlpha)
				end
			end
		elseif entry.backgroundAlpha then
			-- (An addon panel's backdrop link taken off (FrameLinks.lua): its
			-- regions back, and nothing left partway to keep the pass going.)
			for _, texture in ipairs(entry.backgroundTextures or NO_DEFAULTS) do
				ns.FadeRelative(texture, 1)
			end
			entry.backgroundAlpha, entry.backgroundFaded, entry.backgroundTextures = nil, nil, nil
		end
		if clock then
			local t, mark = tickTables.passTimes, clock()
			t.aChat, t.mark = t.aChat + mark - t.mark, mark
		end
		if entry.frame == personalPower.healthStandIn then
			ns.SetPersonalPlateAlpha(entry.alpha)
		end
		-- (The personal resource rows' levels: personalPower.Levels.)
		if personalPower.GROUPS[entry.group] then
			personalPower.Levels(entry)
			tickTables.prdRows[#tickTables.prdRows + 1] = entry
		end
		if clock then
			local t, mark = tickTables.passTimes, clock()
			t.aRows, t.mark = t.aRows + mark - t.mark, mark
		end
	end
	local tick4 = clock and clock()
	if clock then tickTables.passTimes.kb4 = collectgarbage("count") end
	personalPower.AfterFade(displayOff)
	-- A chat window's button column (inside the window on Classic clients)
	-- draws a strip of the window's dark background: it comes and goes with
	-- the chat buttons, so a window peeking for a message has no empty strip.
	for _, name in ipairs(ns.CHAT_BUTTON_COLUMNS) do
		local column = _G[name]
		if column and not IsForbidden(column) then
			ns.FadeRelative(column, chatButtonsAlpha or 1)
		end
	end
	-- (Just that quest's others still fading, said by the focus's tick in the
	-- loop. Read before the loop it was never set yet: with no other frame
	-- fading the tick idled a second between the fade's steps.
	-- Tools/offline/questfocuspacematrix.lua, 2026-12-26.)
	local questFading = ns.questFocusFading
	if questFading then
		if ns.profiling and settled then ns.ProfileCount("frames not settled: quest tracker focus fading") end
		settled = false
	end
	ns.framesSettled = settled
	if ns.profiling then tickTables.TimerProbe() end
	-- (Not settled, and every frame left fading can go on alone: the tick
	-- may run ns.UpdateFadingFrames instead of the whole pass, Core.lua.)
	ns.framesFadeOnly = not settled and tickTables.fadeOnly and (#tickTables.fading > 0 or questFading) or false
	-- (Profiling: why not, for the tick's count, Core.lua.)
	ns.framesNotCheap = ns.profiling and not settled and not ns.framesFadeOnly
		and (tickTables.notCheap or "nothing left fading, still not settled") or nil
	if clock and not ns.framePassTimes then
		-- (Profiling only: the parts, under the tick, named in its slow calls.)
		-- (Time only: the pass's garbage is its own row's, UpdateFrames.)
		local t, tick5 = tickTables.passTimes, clock()
		-- (Each stretch with its start, so a slow call line knows what it holds;
		-- "targets" and "applying" are sums, none. 2026-11-30.)
		-- (And its garbage, KB: the pass made ~26 KB a call standing still with
		-- no part saying where, run q3bc7 2026-12-02. "applying" holds the
		-- targets' too: they're worked out inside it.)
		local kb5 = collectgarbage("count")
		ns.ProfileAdd("frames pass: switches", t.syncAt - tick0, t.syncKb - t.kb0, tick0)
		ns.ProfileAdd("frames pass: combat list", t.combatAt - t.syncAt, t.combatKb - t.syncKb, t.syncAt)
		ns.ProfileAdd("frames pass: rest of setup", tick1 - t.combatAt, t.kb1 - t.combatKb, t.combatAt)
		ns.ProfileAdd("frames pass: mouse hover", tick2 - tick1, t.kb2 - t.kb1, tick1)
		ns.ProfileAdd("frames pass: peeks and minimap reveal", t.ev0 - tick2, t.ev0Kb - t.kb2, tick2)
		ns.ProfileAdd("frames pass: cooldown bars", t.ev1 - t.ev0, t.ev1Kb - t.ev0Kb, t.ev0)
		ns.ProfileAdd("frames pass: groups", t.ev2 - t.ev1, t.ev2Kb - t.ev1Kb, t.ev1)
		ns.ProfileAdd("frames pass: unit frame parts", t.ev3 - t.ev2, t.ev3Kb - t.ev2Kb, t.ev2)
		ns.ProfileAdd("frames pass: death and minimap", tick3 - t.ev3, t.kb3 - t.ev3Kb, t.ev3)
		-- (Applying's KB holds the targets' too: measured apart 0.00-0.01 KB a
		-- pass, run q8e44, and not read since, two memory reads a frame.)
		ns.ProfileAdd("frames pass: targets", targetTime)
		ns.ProfileAdd("frames pass: applying", tick4 - tick3 - targetTime, t.kb4 - t.kb3)
		ns.ProfileAdd("frames pass: applying: kept faded (put back, clicks)", t.aKept)
		ns.ProfileAdd("frames pass: applying: fading", t.aFade)
		ns.ProfileAdd("frames pass: applying: secret curve", t.aCurve)
		ns.ProfileAdd("frames pass: applying: chat background", t.aChat)
		ns.ProfileAdd("frames pass: applying: resource rows", t.aRows)
		ns.ProfileAdd("frames pass: after", tick5 - tick4, kb5 - t.kb4, tick4)
	elseif clock then
		local t = ns.framePassTimes
		local tick5 = clock()
		t.passes, t.entries = t.passes + 1, t.entries + #ns.managed
		t.setup, t.hover, t.events = t.setup + tick1 - tick0, t.hover + tick2 - tick1, t.events + tick3 - tick2
		t.target, t.apply, t.after = t.target + targetTime, t.apply + (tick4 - tick3 - targetTime), t.after + tick5 - tick4
		t.mouseMoved = t.mouseMoved + ((tickTables.hoverMouse.at == GetTime()) and 1 or 0)
		local passMs = tick5 - tick0
		if passMs > (t.worstMs or 0) then
			local kb = collectgarbage("count") - t.kb0
			t.worstMs = passMs
			t.worstLine = ("%.2f ms (%s, %s): switches %.2f, combat list %.2f, rest of setup %.2f, mouse hover %.2f, "
				.. "events %.2f (peeks and minimap reveal %.2f, cooldown bars %.2f, groups %.2f, unit frame parts %.2f, "
				.. "death and minimap %.2f), "
				.. "targets %.2f, applying %.2f, after %.2f; memory %+.0f KB%s"):format(passMs,
				t.lastWhy or "?", cinematic and "CineMode" or "not CineMode", t.syncAt - tick0, t.combatAt - t.syncAt,
				tick1 - t.combatAt, tick2 - tick1, tick3 - tick2, t.ev0 - tick2, t.ev1 - t.ev0, t.ev2 - t.ev1, t.ev3 - t.ev2,
				tick3 - t.ev3, targetTime, tick4 - tick3 - targetTime, tick5 - tick4,
				kb, kb < 0 and " (a garbage collection step ran in it)" or "")
		end
	end
end

-- The passes in between, while only a few frames are still fading and
-- nothing else changed (Core.lua decides): those frames go on toward the
-- alpha and at the pace the last whole pass gave them, and the other 200
-- or so are left as they are. (A whole pass ran every tick while any frame
-- faded: a buff peek fading out was 80 passes of every frame, /cine debug
-- framepass 2026-11-11.) Whatever changes meanwhile counts at the next
-- whole pass, still every quarter second at most.
-- (The frames the steps fade on, for Tools/offline/fadecheap.lua.)
function ns.FadingFramesList() return tickTables.fading end
function ns.UpdateFadingFrames(elapsed)
	local fading = tickTables.fading
	local left, buttons, rows = 0, false, false
	-- (Show just that quest's others fading: said again by the focus's tick
	-- below, so the steps go on till they're done.)
	local questFading, questTicked = ns.questFocusFading, false
	ns.questFocusFading = nil
	for i = 1, #fading do
		local entry = fading[i]
		fading[i] = nil
		if not entry.removed and entry.alpha ~= entry.fadeTarget then
			if entry.group == "chat" and NEVER_NESTED[entry.name] then buttons = true end
			-- (A fade paced by a cast at an enemy: what's left of the cast, as
			-- the whole pass works it out each time; just after, its own time.)
			local castEnd = entry.fadeCastEnd
			if castEnd and entry.fadeTarget > entry.alpha then
				local castLeft = castEnd - GetTime()
				entry.fadeDuration = castLeft > 0 and castLeft / (1 - entry.alpha) or ns.db.combatFadeInTime
			end
			ns.SetEntryAlpha(entry, ns.Approach(entry.alpha, entry.fadeTarget, elapsed, entry.fadeDuration))
			rows = rows or personalPower.GROUPS[entry.group]
			if entry.frame == personalPower.healthStandIn then
				ns.SetPersonalPlateAlpha(entry.alpha)
			elseif entry.frame == Minimap then
				RedrawMinimapWhenShown()
			elseif entry.qfShowAll ~= nil and entry.frame == _G.ObjectiveTrackerFrame and entry.group == "quests" then
				-- (Show just that quest: its focus with the tracker's alpha, as
				-- the whole pass does. Kept out of the steps before 2026-12-03.)
				ns.QuestFocusTick(entry, entry.qfShowAll, elapsed, entry.qfTimerOnly)
				questTicked = true
			end
			if entry.alpha ~= entry.fadeTarget then
				left = left + 1
				fading[left] = entry
			end
		end
	end
	-- (The tracker at its own alpha, only the other quests fading: not in the
	-- list above, so their fade stopped after one pass while other frames
	-- faded, till the next whole pass, seconds later (run q1690).)
	local tracker = tickTables.qfEntry
	if questFading and not questTicked and tracker and not tracker.removed then
		ns.QuestFocusTick(tracker, tracker.qfShowAll, elapsed, tracker.qfTimerOnly)
	end
	-- (A chat button fading: its column's strip with it, as the whole pass does:
	-- the buttons' drawn alpha, their Opacity while hidden floor and all.
	-- Offline hiddenalphachatmatrix.lua.)
	if buttons then
		local alpha
		for _, entry in ipairs(tickTables.chatButtons) do alpha = math.max(alpha or 0, ns.DrawnAlpha(entry)) end
		for _, name in ipairs(ns.CHAT_BUTTON_COLUMNS) do
			local column = _G[name]
			if column and not IsForbidden(column) then ns.FadeRelative(column, alpha or 1) end
		end
	end
	-- (A personal resource row fading: the rows' levels from all their frames
	-- again, and the power and mana bars after them, as the whole pass does.)
	if rows then
		personalPower.health, personalPower.level, personalPower.mana = 1, 1, 1
		for _, entry in ipairs(tickTables.prdRows) do
			if not entry.removed then personalPower.Levels(entry) end
		end
		personalPower.AfterFade(not personalPower.displayOn)
	end
	if left == 0 and not ns.questFocusFading then
		ns.framesSettled = true
		ns.framesFadeOnly = false
	end
	if ns.framePassTimes then ns.framePassTimes.fadeOnly = (ns.framePassTimes.fadeOnly or 0) + 1 end
end

-- Frames beyond the built-in list (and built-in ones kept up): added ones (including auto-matched) and
-- ones the player chose to stop fading (an added one stays in extraFrames
-- then too, so it fades again when let go). Sorted for stable display.
-- Lists saved names rather than managed frames, so frames that don't exist
-- yet (created later in the session) still show.
function ns.GetExtraFrames()
	local faded, ignored = {}, {}
	for name in pairs(ns.db.extraFrames) do
		if not ns.db.ignoredFrames[name] then
			faded[#faded + 1] = name
		end
	end
	for name in pairs(ns.db.ignoredFrames) do
		ignored[#ignored + 1] = name -- (built-in frames kept with /cine keep too)
	end
	table.sort(faded)
	table.sort(ignored)
	return faded, ignored
end

function ns.StopFading(name)
	ns.db.ignoredFrames[name] = true
	if _G[name] then RemoveFrame(_G[name]) end
	ns.RemoveGroupFrames("extra:" .. name) -- (an addon's unnamed frames: FrameGuess.lua)
end

-- Built-in, auto-matched and added frames come back on the next scan.
function ns.UnignoreFrame(name)
	ns.db.ignoredFrames[name] = nil
end

-- Drops a frame from the extras list altogether: an added one stops fading
-- (without being remembered as stopped), a stopped one is no longer ignored.
function ns.ForgetExtraFrame(name)
	if ns.db.extraFrames[name] and _G[name] then RemoveFrame(_G[name]) end
	ns.RemoveGroupFrames("extra:" .. name)
	ns.db.extraFrames[name] = nil
	ns.db.ignoredFrames[name] = nil
end

-- The Advanced Frames page's Default row: its key in the shared lists, its
-- Always a setting of its own (addonDefaultAlways, on to start with: an
-- addon you install isn't hidden till you say so). A supported addon newly
-- installed or a frame loaded on the Find frames tab starts with its settings,
-- a frame added by command with all but Always (added to be faded); Copy to
-- all gives them to every row on the page. Written out tick by tick (not left
-- nil), so a supported addon's own defaults don't come back through.
ns.EXTRA_DEFAULT_KEY = "extradefault"
-- A new install's Default row: In combat and Enemy target ticked, Always off, in
-- the live settings (the profile live now). Called at a new install's first load
-- (Core.lua) and again where the welcome window starts the player's own profile
-- from the defaults (Welcome.lua StartNewPlayer), which dropped the first one's.
-- Cost: three table writes, once or twice per new install.
function ns.SeedAddonDefaultRow()
	local db, key = ns.db, ns.EXTRA_DEFAULT_KEY
	db.addonDefaultAlways = false
	db.combatShow = db.combatShow or {}
	db.combatShow[key] = true
	db.enemyShow = db.enemyShow or {}
	db.enemyShow[key] = true
end
do -- (In a do block: the file is near Lua's 200 locals.)
	local function Set(list, key, value)
		ns.db[list] = ns.db[list] or {}
		ns.db[list][key] = value
	end
	local function Get(list, key) return ns.db[list] and ns.db[list][key] end
	local function CopyDefaultRow(to, from)
		from = from or ns.EXTRA_DEFAULT_KEY
		Set("combatShow", to, ns.IsCombatShowOn(from) and true or false)
		Set("calmShow", to, ns.IsCalmShowOn(from) and true or false)
		Set("enemyShow", to, ns.IsEnemyShowOn(from) and true or false)
		Set("friendlyShow", to, ns.IsFriendlyShowOn(from) and true or false)
		for _, place in ipairs(ns.PLACE_SHOW) do
			Set(place.list, to, ns.IsPlaceShowOn(place.list, from) and true or false)
		end
		Set("frameRules", to, Get("frameRules", from))
	end
	-- (always: its Always too, else the frame's left faded.)
	function ns.ApplyExtraDefault(name, always)
		CopyDefaultRow("extra:" .. name)
		if always and ns.db.addonDefaultAlways then
			ns.StopFading(name)
		else
			ns.UnignoreFrame(name)
		end
	end
	local function ApplyAddonDefault(key)
		CopyDefaultRow("addon:" .. key)
		ns.db.addonFrames[key] = not ns.db.addonDefaultAlways
	end
	-- A supported addon's new row whose frames sit in a holder you added by
	-- hand and left fading (known.from: HealKitAnchor, which its support drops
	-- as it holds the Party frames row's): they fade on, with the holder's
	-- ticks, in place of the Default row's. Once, as the row's first met.
	-- Checkup 2026-12-12.
	local carried = {}
	function ns.RowsFromHolders()
		local db = ns.db
		wipe(carried)
		for _, known in ipairs(ns.ADDON_FRAMES) do
			if known.from and db.extraFrames[known.from] and not db.ignoredFrames[known.from]
				and not (db.addonsSeen and db.addonsSeen[known.key]) and ns.AddOnInstalled(known.addon) then
				CopyDefaultRow("addon:" .. known.key, "extra:" .. known.from)
				db.addonFrames[known.key] = true
				carried[known.key] = true
			end
		end
	end
	function ns.CopyExtraDefaultToAll()
		for name in pairs(ns.db.extraFrames) do ns.ApplyExtraDefault(name, true) end
		for _, known in ipairs(ns.ADDON_FRAMES) do ApplyAddonDefault(known.key) end
		ns.BuildManagedList()
	end
	-- Supported addons installed since the last login take the Default row's
	-- settings. The first time, the ones installed now are just noted.
	function ns.DefaultNewAddons()
		local db = ns.db
		local first = not db.addonsSeen
		db.addonsSeen = db.addonsSeen or {}
		local any
		for _, known in ipairs(ns.ADDON_FRAMES) do
			if not db.addonsSeen[known.key] and ns.AddOnInstalled(known.addon) then
				db.addonsSeen[known.key] = true
				-- (A row following another keeps that row's settings till set.)
				if not first and not known.follows and not carried[known.key] then
					ApplyAddonDefault(known.key)
					any = true
				end
			end
		end
		if any then ns.BuildManagedList() end
	end
end

-- Frames that don't take the mouse (the Cooldown Manager's icons, many
-- addons' bars) are invisible to GetMouseFoci, so failing that, the smallest
-- named, shown top-level frame the cursor is over. Smallest, so a frame
-- covering the whole screen doesn't win over the one actually being pointed at.
-- accept(frame): only frames it says yes to (add mode: ones not picked yet).
local function GetTopLevelFrameUnderCursor(accept)
	local best, bestArea
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if not IsForbidden(frame) and frame ~= ns.letterbox and frame:GetName()
			and ns.Flag(frame:IsVisible()) and ns.Flag(frame:IsMouseOver()) and (not accept or accept(frame)) then
			local width, height = frame:GetSize()
			-- (Asked before the multiply: a secret size errored there, and the frame is skipped.)
			if issecretvalue and (issecretvalue(width) or issecretvalue(height)) then
				if not ns.pickSecretSkipLogged then
					ns.pickSecretSkipLogged = true
					ns.Log("safety", "Frame picker: a frame with a secret size was skipped (once a session)")
				end
			else
				local area = (width or 0) * (height or 0)
				if area > 0 and (not bestArea or area < bestArea) then
					best, bestArea = frame, area
				end
			end
		end
	end
	return best
end

-- The top-level (direct child of UIParent) frame under the cursor, so adding
-- e.g. a damage meter's bar picks up the whole meter window. Also the
-- outermost named frame below it that accept(frame) takes (any named one
-- without accept): an addon's button on one of the game's frames, like a
-- copy button on the chat window.
local function GetTopLevelFrameUnderMouse(accept)
	local focus = MouseFocus()
	local inner
	while focus and focus ~= UIParent and not IsForbidden(focus) do
		local parent = focus:GetParent() -- dont-ok: region-refuses-tainted-code (asked in the while)
		if parent == UIParent or parent == nil then
			if focus:GetName() then -- dont-ok: region-refuses-tainted-code
				return focus, inner
			end
			break
		end
		if focus:GetName() and (not accept or accept(focus)) then -- dont-ok: region-refuses-tainted-code
			inner = focus
		end
		focus = parent
	end
	return GetTopLevelFrameUnderCursor(), inner
end

-- name: a frame's global name (/cine add <name>), for frames that are hard
-- to hover; nil to use the one under the mouse.
function ns.AddUnderMouse(name)
	local frame
	if name and name ~= "" then
		frame = _G[name]
		if not IsFrame(frame) then
			ns.Print(L["no frame called %s (frame names are case-sensitive; /fstack shows them)."]:format(name))
			return
		end
	else
		local inner
		frame, inner = GetTopLevelFrameUnderMouse(function(f) return not seen[f] end)
		-- On a frame faded already (the chat window), its own named part.
		if inner and frame and seen[frame] then
			frame = inner
		end
		name = frame and frame:GetName()
	end
	if not name then
		ns.Print(L["hover over a named UI element, then type /cine add and press Enter " ..
			"(or /cine add <FrameName>). Frames without a name can't be added: the Addons " ..
			"settings page lists the addons faded out of the box."])
		return
	end
	if IsWindow(frame, name) then
		ns.Print(L["%s is a window, so it isn't faded (it would stay there invisible). " ..
			"Move the mouse off it onto the frame you want, then try again."]:format(name))
		return
	end
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.group:find("^extra:") then
			ns.Print(L["%s is already faded as part of the built-in \"%s\" group."]:format(name, entry.group))
			return
		end
	end
	-- (One holding a row's frames, like the game's PartyFrame: faded, it
	-- would hide them whatever their row says.)
	local held = ns.HeldBuiltIn(frame)
	if held then
		ns.Print(ns.HeldRowMessage(name, held))
		return
	end
	ns.db.ignoredFrames[name] = nil
	ns.db.extraFrames[name] = true
	AddFrame(frame, "extra:" .. name)
	ns.ApplyExtraDefault(name)
	ns.Print(L["now fading %s"]:format(name))
end

function ns.RemoveUnderMouse()
	local frame = GetTopLevelFrameUnderMouse()
	local name = frame and frame:GetName()
	if not name then
		ns.Print(L["hover over a faded UI element, then type /cine keep and press Enter."])
		return
	end
	ns.StopFading(name)
	ns.Print(L["%s will always be shown (untick its CineMode box under Custom frames on the Addons " ..
		"options page to undo)."]:format(name))
end

-- Add mode (/cine add mode): hovering frames collects them, and the second
-- /cine add mode fades them all. Only frames /cine add would take and that
-- aren't faded yet: not the game's own, not this addon's, not windows.
-- (In a do block: the file is near Lua's 200 locals.)
do
	local ADD_MODE_CHECK = 0.1 -- seconds between looks under the cursor
	local addMode            -- the ticker while on
	local pending = {}       -- names picked, in order
	local overlays = {}      -- name: its gold box
	local skipped = {}       -- names not to pick again this time: dropped, or kept (and told so)

	-- Whether the game made the frame's global (an addon's CreateFrame taints
	-- it), and if not, the addon that did.
	local function GlobalSource(name)
		if type(issecurevariable) ~= "function" then
			return false
		end
		local ok, secure, source = pcall(issecurevariable, name)
		if not ok then
			return false
		end
		return secure == true, type(source) == "string" and source or nil
	end

	-- A gold box over a collected frame, so it's clear what was picked.
	-- Unnamed and not taking the mouse, so the cursor checks never find it.
	local function ShowOverlay(frame, name)
		local overlay = CreateFrame("Frame", nil, UIParent)
		overlay:SetFrameStrata("TOOLTIP")
		overlay:SetAllPoints(frame)
		local fill = overlay:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints()
		fill:SetColorTexture(1, 0.82, 0, 0.2)
		local label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("TOPLEFT", 2, -2)
		label:SetText(name)
		overlays[name] = overlay
	end

	-- The Advanced Frames page's button and list (see Options.lua).
	local function AddModeChanged()
		if ns.OnAddModeChanged then
			ns.OnAddModeChanged()
		end
	end

	-- Whether add mode can pick the frame: not picked or faded already, not the
	-- game's own or this addon's, not a window.
	local function Pickable(frame)
		local name = frame:GetName()
		if not name or overlays[name] or skipped[name] or seen[frame] or ns.db.extraFrames[name]
			or leftAlone[name] then
			return false
		end
		local game, source = GlobalSource(name)
		return not (game or source == ADDON_NAME or IsWindow(frame, name))
	end

	-- Under the cursor, a frame faded already as a HUD row (an addon's
	-- unit frames standing in for the game's): said once which row, so it's
	-- clear where to set it rather than nothing happening.
	local told = {} -- row keys told so far this time
	local function TellFollowedRow()
		local focus = MouseFocus()
		while focus and focus ~= UIParent and not IsForbidden(focus) do
			if seen[focus] then
				for _, entry in ipairs(ns.managed) do
					if entry.frame == focus then
						local key = ns.HoverRowFor(entry)
						for _, row in ipairs(ns.HOVER_ROWS) do
							if row.key == key and not told[key] then
								told[key] = true
								ns.Print(ns.FollowedRowMessage(row))
							end
						end
						return
					end
				end
			end
			focus = focus:GetParent() -- dont-ok: region-refuses-tainted-code (asked in the while)
		end
	end

	-- Picks the frame under the cursor: true if it did.
	local function PickUnderMouse()
		local frame, inner = GetTopLevelFrameUnderMouse(Pickable)
		-- One already picked or faded can sit over one that isn't (an action bar
		-- addon's buttons over its art bar): the smallest one under the cursor
		-- that is, then. (Not under a window or the game's frames: what's behind
		-- the settings window isn't being pointed at.) On one of the game's
		-- frames, an addon's named frame on it (a copy button on the chat window).
		local name = frame and frame:GetName()
		if name and inner and GlobalSource(name) then
			frame = inner
		elseif name and (overlays[name] or seen[frame] or ns.db.extraFrames[name]) then
			frame = GetTopLevelFrameUnderCursor(Pickable)
		elseif not (frame and Pickable(frame)) then
			return
		end
		if not frame then
			return
		end
		name = frame:GetName()
		local _, source = GlobalSource(name)
		if ns.db.ignoredFrames[name] then
			skipped[name] = true
			ns.Print(L["%s skipped: you set it to always show (untick its CineMode box under Custom frames " ..
				"on Addons > More > All frames)."]:format(name))
			return
		end
		pending[#pending + 1] = name
		ShowOverlay(frame, name)
		ns.Print(L["found %s"]:format(name) .. (source and (" (" .. source .. ")") or ""))
		AddModeChanged()
		return true
	end

	local function CheckUnderMouse()
		if not PickUnderMouse() then
			TellFollowedRow()
		end
	end

	-- The frames picked so far, in the order found.
	function ns.GetPickedFrames()
		return pending
	end

	-- Takes a picked frame back out (the list's Drop), and doesn't pick it again.
	function ns.DropPickedFrame(name)
		for i, picked in ipairs(pending) do
			if picked == name then
				table.remove(pending, i)
				break
			end
		end
		if overlays[name] then
			overlays[name]:Hide()
			overlays[name] = nil
		end
		skipped[name] = true
		AddModeChanged()
	end

	-- The Advanced Frames page's search: every named frame add mode could
	-- pick (other addons', not faded yet), wherever it is, so frames under a
	-- window covering the screen can still be found. { name, source (the addon
	-- that made it), lower (both, lowercased, to match against) }, by name.
	local function Addable(name, frame)
		return not IsForbidden(frame) and type(frame.IsObjectType) == "function" and frame:IsObjectType("Frame")
			and frame:GetName() == name and Pickable(frame)
	end
	function ns.FindAddableFrames()
		local found = {}
		for name, frame in pairs(_G) do
			-- (pcall: a mixin table can look like a frame and error on its methods.)
			if type(name) == "string" and IsFrame(frame) then
				local ok, yes = pcall(Addable, name, frame)
				if ok and yes then
					local _, source = GlobalSource(name)
					found[#found + 1] = { name = name, source = source, lower = (name .. " " .. (source or "")):lower() }
				end
			end
		end
		table.sort(found, function(a, b) return a.name < b.name end)
		return found
	end

	-- A gold box over the frame a search match points at (nil: none). Whether
	-- it's on screen to mark.
	local marker
	function ns.MarkFrame(name)
		if marker then marker:Hide() end
		local frame = name and _G[name]
		if not (IsFrame(frame) and not IsForbidden(frame) and ns.Flag(frame:IsVisible())) then
			return false
		end
		if not marker then
			marker = CreateFrame("Frame", nil, UIParent)
			marker:SetFrameStrata("TOOLTIP")
			local fill = marker:CreateTexture(nil, "BACKGROUND")
			fill:SetAllPoints()
			fill:SetColorTexture(1, 0.82, 0, 0.3)
		end
		marker:ClearAllPoints()
		marker:SetAllPoints(frame)
		marker:Show()
		return true
	end

	local function EndAddMode()
		addMode:Cancel()
		addMode = nil
		for _, overlay in pairs(overlays) do
			overlay:Hide()
		end
		local names = pending
		pending, overlays, skipped, told = {}, {}, {}, {}
		return names
	end

	function ns.IsAddModeOn()
		return addMode ~= nil
	end

	-- toList: from the page's Hover Find, the frames go on its Find frames
	-- list to add (ns.NoteFoundFrame); from /cine add mode, they're faded.
	function ns.ToggleAddMode(toList)
		if not addMode then
			addMode = ns.TimedTicker("Frames.lua", ADD_MODE_CHECK, CheckUnderMouse)
			ns.addModeToList = toList and true or nil
			if toList then
				ns.Print(L["Hover Find: hover over the frames you want, then click Stop to put them on the Find frames " ..
					"list, ready to add. The game's own frames and ones already faded are left out."])
			else
				ns.Print(L["add mode: hover over the frames to fade. Type /cine add mode again to fade them " ..
					"(or /cine add cancel to drop them). The game's own frames and ones already faded are left out."])
			end
			AddModeChanged()
			return
		end
		if ns.addModeToList then
			ns.addModeToList = nil
			local listed = 0
			for _, name in ipairs(EndAddMode()) do
				if ns.NoteFoundFrame(name) then listed = listed + 1 end
			end
			ns.Print((listed == 1 and L["Hover Find: %d frame put on the Find frames list."]
				or L["Hover Find: %d frames put on the Find frames list."]):format(listed))
			AddModeChanged()
			return
		end
		local added = 0
		for _, name in ipairs(EndAddMode()) do
			local frame = _G[name]
			if IsFrame(frame) and not ns.HeldBuiltIn(frame) then -- (as /cine add)
				ns.db.ignoredFrames[name] = nil
				ns.db.extraFrames[name] = true
				AddFrame(frame, "extra:" .. name)
				ns.ApplyExtraDefault(name)
				added = added + 1
			end
		end
		ns.Print(added == 0 and L["add mode off: nothing found to add."]
			or (added == 1 and L["add mode off: now fading %d frame."] or L["add mode off: now fading %d frames."])
				:format(added))
		AddModeChanged()
	end

	function ns.CancelAddMode()
		if not addMode then
			ns.Print(L["add mode isn't on (/cine add mode starts it)."])
			return
		end
		ns.addModeToList = nil
		local count = #EndAddMode()
		ns.Print((count == 1 and L["add mode canceled: %d frame left as it was."]
			or L["add mode canceled: %d frames left as they were."]):format(count))
		AddModeChanged()
	end
end

function ns.ListExtras()
	local faded, ignored = ns.GetExtraFrames()
	for _, name in ipairs(faded) do ns.Print(L["fading %s"]:format(name)) end
	for _, name in ipairs(ignored) do ns.Print(L["ignoring %s"]:format(name)) end
	if #faded + #ignored == 0 then
		ns.Print(L["no extra frames."])
	end
end

-- For supported addons' setups (Support/), which run only once their addon
-- has loaded. A frame already faded is let go, to be picked up again by the
-- next scan the new way. keepAlpha: left at the alpha it has (RemoveFrame).
local function LetGo(name, keepAlpha)
	local frame = _G[name]
	if frame and seen[frame] then
		RemoveFrame(frame, keepAlpha)
	end
end

-- Its frames that stand in for the game's: they fade in that group and follow
-- the Standard Frames page's row (by key, see COMBAT_SHOW). own: they set
-- their own alpha; hook: follow it at once (the addon's own frames only).
-- group: nil for a row whose game frames are in none (the Breath bar's).
function ns.FadeWithRow(rowKey, group, names, own, hook)
	local row
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == rowKey then
			row = item
		end
	end
	-- (A group that isn't one fades nothing, silently: kept for the checks.
	-- Run q9206: Controller Forever's stance chip given "stance", not "bars".)
	if group and not FRAME_GROUPS[group] and not personalPower.GROUPS[group] then
		ns.fadeGroupMisses = ns.fadeGroupMisses or {}
		table.insert(ns.fadeGroupMisses, rowKey .. " / " .. tostring(group))
	end
	for _, name in ipairs(names) do
		if group and FRAME_GROUPS[group] then AddName(FRAME_GROUPS[group], name) end
		if group and personalPower.GROUPS[group] then personalPower.addonNames[name] = true end
		if row and row.frames then
			AddName(row.frames, name)
		end
		-- (Its Hover Groups row too: that list was made before this addon loaded.)
		if row and not row.noHoverRow and row.key ~= "gamepadxp" and row.key ~= "gamepadrep" then
			HOVER_ROW_BY_NAME[name] = HOVER_ROW_BY_NAME[name] or rowKey
		end
		ownAlphaNames[name] = own or nil
		hookedNames[name] = hook or nil
		ns.addonFrames[name] = true
		LetGo(name)
	end
	ns.ForgetSections() -- (its frames' sections, worked out again when next asked)
end

-- One name taken off a row again (a box the player's Add put with it: ns.LeaveRow,
-- FrameGuess.lua). Once per click.
function ns.UnfadeWithRow(rowKey, group, name)
	local function Drop(list)
		for i = #(list or {}), 1, -1 do
			if list[i] == name then table.remove(list, i) end
		end
	end
	Drop(FRAME_GROUPS[group])
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == rowKey then Drop(item.frames) end
	end
	if HOVER_ROW_BY_NAME[name] == rowKey then HOVER_ROW_BY_NAME[name] = nil end
	ownAlphaNames[name], hookedNames[name], ns.addonFrames[name] = nil, nil, nil
	LetGo(name)
	ns.ForgetSections()
end

-- fn(name, group) for every name the fade groups list (ns.HeldRows, FrameGuess.lua).
function ns.EachGroupName(fn)
	for group, names in pairs(FRAME_GROUPS) do
		for _, name in ipairs(names) do fn(name, group) end
	end
end

-- Game frames whose alpha the addon sets: followed (checked, never hooked).
-- hook: their SetAlpha followed at once, as an addon's own frames' (a clash
-- picked Ours, Conflicts.lua); off: that undone (only for names set so here).
-- off given (true or false) is the clash row's own follow: marked "clash" so
-- its off clears only what it set, never a support file's (true, off nil),
-- which stays for good. (Switching a row from Ours back to Theirs cleared a
-- support file's follow till a /reload: audit 2026-12-10.)
-- keepAlpha: a frame already faded is let go at the alpha it has, not put
-- back to the one it had when faded: a follow that starts as the addon sets
-- it (Controller Forever's skins: your first opacity change of a session
-- snapped back, audit 2026-12-11). Fights: nothing more to give back then
-- (a fight's start gave every faded bar its clicks back, fightWatch).
function ns.FollowOwnAlpha(names, hook, off, keepAlpha)
	for _, name in ipairs(names) do
		if off == nil then
			ownAlphaNames[name] = true
			if hook then hookedNames[name] = true end
		elseif off then
			if ownAlphaNames[name] == "clash" then ownAlphaNames[name] = nil end
			if hookedNames[name] == "clash" then hookedNames[name] = nil end
		else
			ownAlphaNames[name] = ownAlphaNames[name] or "clash"
			if hook then hookedNames[name] = hookedNames[name] or "clash" end
		end
		LetGo(name, keepAlpha)
	end
end

-- Game frames the addon hides for good: never faded.
-- An addon took the bar over (and may keep it at alpha 0): its art goes back
-- to following the bar.
local function ReleaseBarArt(barName)
	for i = #barArt, 1, -1 do
		local art = barArt[i]
		if art.bar == barName then
			ns.Reattach(art.region)
			art.region:SetAlpha(1)
			ns.SyncDetached(art.region)
			table.remove(barArt, i)
		end
	end
end

function ns.LeaveAlone(names)
	for _, name in ipairs(names) do
		leftAlone[name] = true
		ReleaseBarArt(name)
		LetGo(name)
	end
end

-- Whether a support file left the frame alone on purpose (the addon test,
-- Dev/AddonTest.lua: not a missed frame).
function ns.IsLeftAlone(name)
	return leftAlone[name] or false
end

-- A frame its own search found (see ns.AddScanner), unnamed ones too. own and
-- hook as for ns.FadeWithRow (own true or false: an addon's frame, nil: the game's).
function ns.AddFoundFrame(frame, group, own, hook)
	if own ~= nil then ns.addonFrames[frame] = true end
	ownAlphaFrames[frame] = own or nil
	hookedFrames[frame] = hook or nil
	return AddFrame(frame, group)
end

function ns.IsFaded(frame)
	return seen[frame] or false
end

-- An unnamed frame whose alpha the addon sets: followed at once, whichever
-- group takes it (ns.FollowOwnAlpha, by the frame itself).
function ns.FollowFrameAlpha(frame)
	ownAlphaFrames[frame], hookedFrames[frame] = true, true
	if seen[frame] then RemoveFrame(frame) end
end

-- Frames of a group that fn(frame) picks, let go: their own alpha back, and
-- following their parent's again.
function ns.LetGoOf(group, fn)
	local list
	for _, entry in ipairs(ns.managed) do
		if entry.group == group and fn(entry.frame) then
			list = list or {}
			list[#list + 1] = entry.frame
		end
	end
	for _, frame in ipairs(list or {}) do RemoveFrame(frame) end
end

-- fn runs with each scan for the frames to fade.
function ns.AddScanner(fn)
	table.insert(scanners, fn)
end

-- WoW Forever's gamepad LB prompt under the raid-style party or raid frames,
-- and the D-pad one while picking a member (Blizzard_GamepadTargeting): each
-- footer's inputLegend, no name, made the first time it shows and moved
-- between CompactPartyFrame and CompactRaidFrameContainer, whose box isn't
-- faded (its members are). The Group targeting prompt (LB) row's.
-- Cost: a scan step reads four fields till both are found, then AddFrame's
-- seen check; no garbage, no game call.
do
	local function AddLegend(footer)
		local legend = type(footer) == "table" and footer.inputLegend
		if type(legend) == "table" and legend.SetAlpha then
			ns.AddFoundFrame(legend, "grouptargeting")
		end
	end
	function ns.FindGroupTargeting()
		local selection = _G.RaidTargetingFreeSelection
		AddLegend(type(selection) == "table" and selection.raidTargetingFooter)
		local targeting = _G.GroupTargeting
		AddLegend(type(targeting) == "table" and targeting.targetingActiveDPadFooter)
	end
	-- (Retail's game hasn't this prompt: Blizzard_GamepadTargeting is Forever's.)
	if not ns.isRetail then ns.AddScanner(ns.FindGroupTargeting) end
end

-- fn runs each time the minimap gets its size back after being faded.
function ns.OnMinimapRestored(fn)
	table.insert(restoredHandlers, fn)
end

-- Its player frame, shown like the game's while health or power recovers.
-- display: its personal resource display instead, shown like the game's.
function ns.AddPortraitFrame(name, display)
	PORTRAIT_FRAMES[name] = display and "prdWhenNotFull" or "portraitWhenNotFull"
end

-- Its power bar on its own (ElvUI's detached one): shown like its player
-- frame, by its own row's ticks on the Health & Resources page (addon: the
-- row's; PersonalResources.lua, ns.ADDON_POWER_ROWS).
ns.ADDON_POWER_BARS = {}
-- Its frames whose SetAlpha it hooks with math on the value (ElvUI's player
-- frame: its 3D portrait fix): never given a secret alpha (low health or
-- mana the game won't say), or its hook errors on every pass. Faded as usual.
ns.NO_SECRET_ALPHA = {}
-- Its frames that let the mouse through once faded (FlareUI's XP bar turns
-- its mouse off below 5% alpha): hovered by their rect (ns.IsEntryHovered).
-- { [name] = true }
ns.HOVER_BY_RECT = {}
-- Of those, the ones whose rect is bigger than what they show (FlareUI's aura
-- grid): fn(frame) says true / false near what's shown, nil for the rect.
ns.HOVER_ICONS = {}
-- Its frames kept up by a state of the addon's own (Whisper Messenger's icon:
-- an unread whisper): { [name] = fn }. fn says why, in words, and the page and
-- setting it goes by (Inspect's line), or nil. Asked each pass, so only cheap
-- reads; as the state changes, ns.WakeFramesPass(why) has the pass run at once.
ns.KEEP_UP = {}
function ns.WakeFramesPass(why) tickTables.WatchWake(why) end
function ns.AddPowerBarFrame(name, addon)
	ns.AddPortraitFrame(name)
	ns.ADDON_POWER_BARS[name] = addon
end

-- Its pet frame, kept up like the game's until your pet's health is full.
function ns.AddPetFrame(name)
	ns.PET_FRAMES[name] = true
end

-- A raid frame's ready check icon: retail's readyCheckIcon texture, WoW
-- Forever's a frame named after the member's (<name>ReadyCheckIcon). That
-- frame's alpha is the game's, set (secret) as it dims members out of range,
-- so its texture inside (Icon) is what fades.
function ns.RaidReadyCheckIcon(frame)
	local name = frame.GetName and frame:GetName()
	local icon = frame.readyCheckIcon or frame.ReadyCheckIcon or (name and _G[name .. "ReadyCheckIcon"])
	return type(icon) == "table" and icon.Icon or icon
end

-- /cine debug readycheck: each raid frame's ready check icon, whether it's
-- faded as the Ready check row (and how far), and whether CineMode is on.
function ns.ReportRaidReadyCheck()
	ns.Print(("CineMode=%s, Ready check row Always=%s, Heal Vision on=%s, its Ready check Show while hidden=%s"):format(
		tostring(ns.lastCinematic), tostring(ns.IsCineShowOn("raidready")),
		tostring(ns.HealVisionActive and ns.HealVisionActive()),
		tostring(ns.HealVisionSetting and ns.HealVisionSetting("healVisionReadyCheck"))))
	local count = 0
	for _, holderName in ipairs({ "CompactRaidFrameContainer", "CompactPartyFrame" }) do
		local holder = _G[holderName]
		local members = {}
		if holder and not IsForbidden(holder) then
			for _, child in ipairs({ holder:GetChildren() }) do
				if not IsForbidden(child) then
					local name = child:GetName()
					if name and name:find("^CompactRaidGroup%d+$") then
						for _, member in ipairs({ child:GetChildren() }) do
							members[#members + 1] = member
						end
					else
						members[#members + 1] = child
					end
				end
			end
		end
		for _, member in ipairs(members) do
			local icon = not IsForbidden(member) and ns.RaidReadyCheckIcon(member)
			if icon and ns.Flag(icon:IsVisible()) then
				count = count + 1
				local managed = "not faded"
				for _, entry in ipairs(ns.managed) do
					if entry.frame == icon then
						managed = ("group=%s fade=%.2f"):format(entry.group, entry.alpha)
						break
					end
				end
				local alpha = icon:GetAlpha()
				ns.Print(("  %s: %s, alpha=%s, %s"):format(icon:GetDebugName(), icon:GetObjectType(),
					(issecretvalue and issecretvalue(alpha)) and "secret" or ("%.2f"):format(alpha), managed))
			end
		end
	end
	if count == 0 then
		ns.Print("  no ready check icons shown (start one with /readycheck)")
	end
end

-- The raid frames (and raid-style party frames): each member's frame, or
-- each group's when groups are kept together, in raidplayers; pets in
-- raidpets; and their parts (PART_GROUPS) in theirs. The game makes and
-- reuses them as the group changes (one can go from a player to a pet), so
-- they're sorted afresh at each scan, and soon after the group changes.
do
	-- (While sorting the raid-style party frames: theirs get their own rows'
	-- groups as well (rspGroup), for when they're set apart from the raid frames.)
	local sortingParty = false
	local function SortRaidPart(part, group)
		if not part or IsForbidden(part) then
			return
		end
		if seen[part] then
			for _, entry in ipairs(ns.managed) do
				if entry.frame == part then
					if entry.group == group then
						entry.rspGroup = sortingParty and ns.RAID_STYLE_PARTY[group] or nil
						entry.rsParty = sortingParty or nil
						return
					end
					RemoveFrame(part) -- (sorted again below)
					break
				end
			end
		end
		if AddFrame(part, group) then
			local entry = ns.managed[#ns.managed]
			entry.rspGroup = sortingParty and ns.RAID_STYLE_PARTY[group] or nil
			-- (In the raid-style party: the row it follows is the party's own
			-- with Same as raid frames unticked, though it has none itself.)
			entry.rsParty = sortingParty or nil
			if LOOSE_PART_GROUPS[group] then ns.HookGameTile(entry) end
		end
	end

	local function GroupTitle(group)
		local name = group:GetName()
		return group.title or (name and _G[name .. "Title"])
	end

	-- A member's or pet's frame (inGroup: inside a group's frame, which fades
	-- for it), and its parts.
	local function SortUnitFrame(frame, inGroup)
		local unit = frame.unit or frame.displayedUnit
		if Secret(unit) or type(unit) ~= "string" then
			return
		end
		local isPet = unit:find("pet") ~= nil
		if not inGroup then
			SortRaidPart(frame, isPet and "raidpets" or "raidplayers")
		end
		SortRaidPart(frame.roleIcon, "raidroles")
		-- (The game only shows and hides it, never sets its alpha.)
		SortRaidPart(frame.aggroHighlight, "raidthreat")
		-- (The white outline round your target's frame: shown and hidden too.)
		-- It and the ready check mark ignore their frame's alpha (the game's
		-- XML) and have rows of their own, so FadeLooseParts leaves them:
		-- they go only while their frame's row is up too (followsRow), as
		-- their rows' Always tip says. Else a hidden member left its outline
		-- alone on screen, an empty gold box (a player, 2026-12-11).
		local frameRow = isPet and "raidpets" or "raidplayers"
		local outline, ready = frame.selectionHighlight, ns.RaidReadyCheckIcon(frame)
		SortRaidPart(outline, "raidtarget")
		SortRaidPart(ready, "raidready")
		if outline then followsRow[outline] = frameRow end
		if ready then followsRow[ready] = frameRow end
		SortRaidPart(frame.name, isPet and "raidpetnames" or "raidnames")
		-- (No tables made: an empty list and a pair of lists a frame each scan
		-- were garbage, every 5 s, 2026-12-04. tickTables.NONE: never written.)
		local none = tickTables.NONE
		for _, aura in ipairs(frame.buffFrames or none) do
			SortRaidPart(aura, "raidbuffs")
		end
		for _, aura in ipairs(frame.debuffFrames or none) do
			SortRaidPart(aura, "raiddebuffs")
		end
		for _, aura in ipairs(frame.dispelDebuffFrames or none) do
			SortRaidPart(aura, "raiddebuffs")
		end
	end

	local function ScanRaidFrames()
		for _, holderName in ipairs(tickTables.RAID_HOLDERS) do
			local holder = _G[holderName]
			sortingParty = holderName == "CompactPartyFrame"
			if holder and not IsForbidden(holder) then
				if sortingParty then
					local title = GroupTitle(holder) -- ("Party")
					SortRaidPart(title, "raidtitles")
					if title then
						followsRow[title] = "raidplayers"
					end
				end
				for _, child in ipairs({ holder:GetChildren() }) do
					if not IsForbidden(child) then
						local name = child:GetName()
						if name and name:find("^CompactRaidGroup%d+$") then
							SortRaidPart(child, "raidplayers")
							SortRaidPart(GroupTitle(child), "raidtitles") -- ("Group 1")
							for _, member in ipairs({ child:GetChildren() }) do
								if not IsForbidden(member) then
									SortUnitFrame(member, true)
								end
							end
						else
							SortUnitFrame(child, false)
						end
					end
				end
			end
		end
		sortingParty = false
	end
	ns.AddScanner(ScanRaidFrames)

	-- WoW Forever's raid frames draw their auras as forbidden frames, out of
	-- reach (no buffFrames lists, nor the functions that fill them): there the
	-- Buffs and Debuffs rows switch the game's own settings instead. A stand-in
	-- fades as the row says, as the bar art's does, and each frame its alpha
	-- turns the setting off (under half) or back on. The player changing it in
	-- the game's options wins (playerWins), as for the addon's other settings.
	local AURA_CVAR_ROWS = { raidbuffs = "raidFramesDisplayBuffs", raiddebuffs = "raidFramesDisplayDebuffs" }
	local auraStandIns = {}
	function auraStandIns.Apply(standIn)
		ns.ApplyCVarSet(standIn.cvarSet, (not auraStandIns.reloading and standIn:GetAlpha() < 0.5 and IsInGroup()) and true or false)
	end
	-- A /reload with the settings at 0 (the row faded in a group) had the next login error in the game's
	-- Blizzard_PrivateAurasUI (line 408 "debuffs" nil), every time: runs qdd2a, qddf7 2026-12-23, 5, 5, 5, 3 and 3,
	-- 3, 3 errors; let go a second before the reload, none. Our let-go at PLAYER_LOGOUT (ns.LetGoForLogout) is too
	-- late: each switch has the game rebuild its raid frames, here in the middle of the teardown. C_UI.Reload is
	-- what the typed /reload, a macro and the add-on list all call, and it runs before the logout begins: the
	-- switches go back to the game's own there, and stay so (auraStandIns.reloading) till the UI is gone.
	-- Out of a fight only (a secure switch waits one out); logging out or quitting has no such reload and
	-- keeps its let-go at PLAYER_LOGOUT. Fix card 2026-12-23-frames-raid-aura-reload.md.
	function ns.RaidAuraReload()
		if InCombatLockdown() then return end
		auraStandIns.reloading = true
		-- (Still here ten seconds on: the reload was refused. The rows' switches work again.)
		C_Timer.After(10, function()
			auraStandIns.reloading = nil
			for _, standIn in pairs(auraStandIns) do
				if type(standIn) == "table" and standIn.cvarSet then auraStandIns.Apply(standIn) end
			end
		end)
		local before, was = GetCVar("raidFramesDisplayBuffs"), nil
		for _, standIn in pairs(auraStandIns) do
			if type(standIn) == "table" and standIn.cvarSet then
				was = was or standIn.cvarSet.active
				ns.ApplyCVarSet(standIn.cvarSet, false)
			end
		end
		-- (Run qddf7 + the fix, 2026-12-23: 0 errors, but raidFramesDisplayBuffs read 0 at the next login, not 1:
		-- the let-go here did not stick. What it did, so the next run can say.)
		ns.Log("cvar", ("reload: raid aura switches let go (were on %s): raidFramesDisplayBuffs %s -> %s"):format(
			tostring(was), tostring(before), tostring(GetCVar("raidFramesDisplayBuffs"))))
	end
	if C_UI and C_UI.Reload then
		hooksecurefunc(C_UI, "Reload", ns.RaidAuraReload)
	end
	-- (Joining or leaving a group: switched to match at once. A fight's end
	-- too: each switch has the game rebuild its secure raid frames, so it
	-- waits out fights (secure sets, ApplyCVarSet), and is made then.
	-- Audit 2026-11-22.)
	-- Whether a raid row shows in the fight just starting: CineMode off, or
	-- leaving for the fight, or the row's own In combat (or its rule) on.
	-- (Asked at PLAYER_REGEN_DISABLED, the last moment the switch is free:
	-- bdb2e1d's wait left auras off all fight for a row that comes up for it,
	-- card audit 2026-11-23, fix card 2026-11-23-frames-raid-aura-pull.md.)
	function auraStandIns.ShowsInFight(group)
		if not (ns.IsCineModeOn and ns.IsCineModeOn()) then return true end
		if not ns.StaysInCombat() then return true end
		if ns.db.exitByRow and ns.ExitRowOn and ns.ExitRowOn() then return true end
		return ns.RowOnNow and ns.RowOnNow(group) and true or false
	end
	do
		local groupWatch = ns.TimedFrame("Frames.lua")
		groupWatch:RegisterEvent("GROUP_ROSTER_UPDATE")
		groupWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
		groupWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
		groupWatch:SetScript("OnEvent", function(_, event)
			for group, standIn in pairs(auraStandIns) do
				if type(standIn) == "table" and standIn.cvarSet then
					if event == "PLAYER_REGEN_DISABLED" then
						-- (A row showing in this fight: its auras on now, before
						-- the lockdown; one staying faded is left as it is.)
						if ns.Flag(IsInGroup()) and auraStandIns.ShowsInFight(group) then
							ns.ApplyCVarSet(standIn.cvarSet, false)
						end
					else
						auraStandIns.Apply(standIn)
					end
				end
			end
		end)
	end
	local function AddAuraStandIns()
		if _G.CompactUnitFrame_UtilSetBuff then
			return -- (aura icons as frames: faded as parts)
		end
		for group, cvar in pairs(AURA_CVAR_ROWS) do
			if not auraStandIns[group] and GetCVar(cvar) ~= nil then
				local set = ns.CVarSet("Raid " .. group .. " off", "Forever: raid frame auras faded by their row",
					{ values = { [cvar] = "0" }, playerWins = true, secure = true })
				local standIn = CreateFrame("Frame", nil, UIParent)
				standIn:SetSize(1, 1)
				standIn:SetPoint("TOPLEFT")
				-- (As its alpha's set, rather than every frame: it only
				-- changes when the fade sets it. Only in a group, where the
				-- raid-style frames are: each switch has the game rebuild
				-- them, a frame of 30 ms, for nothing when solo.)
				standIn.cvarSet = set
				ns.TimedHook("Frames.lua", standIn, "SetAlpha", auraStandIns.Apply)
				auraStandIns[group] = standIn
			end
			if auraStandIns[group] then
				AddFrame(auraStandIns[group], group)
			end
		end
	end
	ns.AddScanner(AddAuraStandIns)

	-- A party member's frame, with its role icon and name (retail's are
	-- parent keys, Classic's named after the frame).
	-- The party frames dim members out of range (and light them back up) with
	-- their own SetAlpha, so while faded one flashed up until the next tick
	-- put ours back. Their own scripts are followed by ours straight away
	-- instead, as for the cast bars. Script hooks, not method hooks (see
	-- AddFrame); one for a frame no longer faded does nothing.
	local partyEntries = {} -- frame -> its entry (entry.removed once let go)
	local onPartyScript = ns.Profiled("Party frame alpha hook", function(frame)
		local entry = partyEntries[frame]
		if entry and not entry.removed and entry.alpha < 1 then
			ReapplyIfChanged(entry)
		end
	end)
	local function HookPartyScripts(frame)
		if partyEntries[frame] == nil and frame.HookScript then
			frame:HookScript("OnEvent", onPartyScript)
			frame:HookScript("OnShow", onPartyScript)
			ns.HookOnUpdate(frame, onPartyScript)
		end
		partyEntries[frame] = ns.managed[#ns.managed]
	end

	local function SortPartyFrame(frame)
		if not frame or IsForbidden(frame) then
			return
		end
		if AddFrame(frame, "party") then
			HookPartyScripts(frame)
		end
		local name = frame:GetName()
		local overlay = frame.PartyMemberOverlay
		SortRaidPart((overlay and overlay.RoleIcon) or frame.RoleIcon or (name and _G[name .. "RoleIcon"]),
			"partyroles")
		SortRaidPart(frame.Name or (name and _G[name .. "Name"]), "partynames")
		-- The icon for a summon on its way, or a member phased or elsewhere,
		-- ignores its frame's alpha (it stays bright as the frame dims), so it
		-- fades on its own: as its row says, and only while the frames are up.
		local status = frame.NotPresentIcon or (name and _G[name .. "NotPresentIcon"])
		SortRaidPart(status, "partystatus")
		if status then
			followsRow[status] = "party"
		end
	end

	-- Retail's party frames (unnamed, from a pool) are in PartyFrame, and so
	-- are the raid-style ones (CompactPartyFrame): fading the holder would
	-- fade those too, so its members fade instead.
	local function ScanPartyFrames()
		for i = 1, 4 do
			SortPartyFrame(_G["PartyMemberFrame" .. i])
		end
		local holder = _G.PartyFrame
		if not holder or IsForbidden(holder) then
			return
		end
		for _, child in ipairs({ holder:GetChildren() }) do
			if child ~= _G.CompactPartyFrame then
				SortPartyFrame(child)
			end
		end
	end
	ns.AddScanner(ScanPartyFrames)

	local rosterWatcher = ns.TimedFrame("Frames.lua")
	rosterWatcher:RegisterEvent("GROUP_ROSTER_UPDATE")
	rosterWatcher:RegisterEvent("UNIT_PET") -- (a pet's frame comes and goes)
	rosterWatcher:SetScript("OnEvent", function()
		-- (After the game has set its frames up for the new group.)
		ns.TimedAfter("Frames.lua", 0.5, function()
			if ns.db then
				ScanRaidFrames()
				RecomputeNesting()
			end
		end)
	end)
end

-- Unit frame parts (Unit Frames page): pieces of the player, pet, target,
-- focus and target of target frames hidden, CineMode or not, for those who
-- only want the bars. A section per frame, a Standard Frames row per part
-- (FRAMES.Hidden). One texture (FrameTexture) draws the portrait ring, the name box and
-- the bars' borders, so the frame art goes as a whole. Retail's (and WoW
-- Forever's) frame fields, then the classic clients' (their globals: _G.,
-- or @ for one named after the frame, as TargetFrame and FocusFrame share them).
do
	local PLAYER = {
		Portrait = { "PlayerFrameContainer.PlayerPortrait", "_G.PlayerPortrait" },
		Level = { "PlayerFrameContent.PlayerFrameContentMain.LevelBackgroundCircle", "_G.PlayerLevelText" },
		-- (The ring behind the number alone, or with it by the Level row.)
		LevelBack = { "PlayerFrameContent.PlayerFrameContentMain.LevelBackgroundCircle" },
		Name = { "_G.PlayerName" },
		-- The health and power bars (the containers retail and WoW Forever
		-- hold them in; healthbar and manabar: the keys the game keeps them on,
		-- every client).
		Health = { "PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer", "healthbar" },
		Power = { "PlayerFrameContent.PlayerFrameContentMain.ManaBarArea", "manabar" },
		-- Their numbers (percent, value), on the bars: hidden with a bar too.
		-- (The class's second power bar's as well, druid mana and the like.)
		Numbers = { "healthbar.TextString", "healthbar.LeftText", "healthbar.RightText",
			"manabar.TextString", "manabar.LeftText", "manabar.RightText",
			"_G.AlternatePowerBar.TextString", "_G.AlternatePowerBar.LeftText", "_G.AlternatePowerBar.RightText" },
		-- (Each frame art the game swaps in: vehicle, class resource bar.)
		Art = { "PlayerFrameContainer.FrameTexture", "PlayerFrameContainer.AlternatePowerFrameTexture",
			"PlayerFrameContainer.VehicleFrameTexture", "PlayerFrameContainer.FrameFlash",
			"PlayerFrameContent.PlayerFrameContentMain.StatusTexture",
			"PlayerFrameContent.PlayerFrameContentContextual.PlayerPortraitCornerIcon",
			-- (The aggro glow, under the key the game keeps it on every client.)
			"threatIndicator",
			"_G.PlayerFrameTexture", "_G.PlayerFrameVehicleTexture", "_G.PlayerFrameFlash",
			"_G.PlayerStatusTexture", "_G.PlayerStatusGlow", "_G.PlayerAttackBackground",
			-- (Classic's dark backdrop behind the bars, a texture of its own.)
			"_G.PlayerFrameBackground" },
		-- The damage and healing numbers on the portrait (feedbackText: where
		-- the game keeps them on every client).
		CombatText = { "feedbackText", "PlayerFrameContent.PlayerFrameContentMain.HitIndicator.HitText",
			"_G.PlayerHitIndicator" },
		-- (The faction flag, or the honor-level badge in its place, and the
		-- flag's timer. PvpBackgroundIcon: the flag WoW Forever shows by the
		-- level while the flag's timer runs, from /fstack.)
		PvP = { "PlayerFrameContent.PlayerFrameContentContextual.PVPIcon",
			"PlayerFrameContent.PlayerFrameContentMain.PvpBackgroundIcon",
			"PlayerFrameContent.PlayerFrameContentContextual.PrestigePortrait",
			"PlayerFrameContent.PlayerFrameContentContextual.PrestigeBadge", "_G.PlayerPVPTimerText",
			"_G.PlayerPVPIcon", "_G.PlayerPrestigePortrait", "_G.PlayerPrestigeBadge" },
		-- (The rest Zzz, the group leader's crown, the role and combat icons
		-- and the raid group number.)
		Icons = { "PlayerFrameContent.PlayerFrameContentContextual.PlayerRestLoop",
			"PlayerFrameContent.PlayerFrameContentContextual.LeaderIcon",
			"PlayerFrameContent.PlayerFrameContentContextual.GuideIcon",
			"PlayerFrameContent.PlayerFrameContentContextual.RoleIcon",
			"PlayerFrameContent.PlayerFrameContentContextual.AttackIcon",
			"PlayerFrameContent.PlayerFrameContentContextual.GroupIndicator",
			"_G.PlayerRestIcon", "_G.PlayerRestGlow", "_G.PlayerLeaderIcon", "_G.PlayerMasterIcon",
			"_G.PlayerGuideIcon", "_G.PlayerFrameRoleIcon", "_G.PlayerAttackIcon", "_G.PlayerAttackGlow",
			"_G.PlayerFrameGroupIndicator" },
	}
	-- (Fields on TargetFrame, and on FocusFrame, built the same way.)
	local TARGET = {}
	-- Buffs and debuffs: frames the game takes from a pool as it draws them
	-- (auraPools), or numbered globals (TargetFrameBuff1...) on older frames.
	-- (A function: the frames change as auras come and go. No locals of its
	-- own here: this file's main chunk is at Lua's cap of 200.)
	TARGET.Auras = function(frame)
		local list = {}
		local pools = frame.auraPools
		-- (WoW Forever: one frame holds them all, from GetAuraContainer.)
		local ok, container = pcall(function() return frame.GetAuraContainer and frame:GetAuraContainer() end)
		if ok and type(container) == "table" and container.SetAlpha then
			list[1] = container
		elseif pools and pools.EnumerateActive then
			for aura in pools:EnumerateActive() do
				list[#list + 1] = aura
			end
		else
			local name = frame.GetName and frame:GetName()
			for _, kind in ipairs({ "Buff", "Debuff" }) do
				for i = 1, 40 do
					local aura = name and _G[name .. kind .. i]
					if not aura then break end
					list[#list + 1] = aura
				end
			end
		end
		return list
	end
	for part, paths in pairs({
		Portrait = { "TargetFrameContainer.Portrait", "@Portrait" },
		Level = { "TargetFrameContent.TargetFrameContentMain.LevelBackgroundCircle",
			"TargetFrameContent.TargetFrameContentMain.LevelText",
			"TargetFrameContent.TargetFrameContentContextual.HighLevelTexture",
			"@TextureFrameLevelText", "@TextureFrameHighLevelTexture" },
		LevelBack = { "TargetFrameContent.TargetFrameContentMain.LevelBackgroundCircle" },
		-- (The coloured strip behind it with it, or alone by its own row.)
		Name = { "TargetFrameContent.TargetFrameContentMain.Name",
			"TargetFrameContent.TargetFrameContentMain.ReputationColor",
			"@TextureFrameName", "@NameBackground" },
		NameBack = { "TargetFrameContent.TargetFrameContentMain.ReputationColor", "@NameBackground" },
		-- (Older frames' "Dead" label over the bar with it: retail keeps its
		-- own inside HealthBarsContainer.)
		Health = { "TargetFrameContent.TargetFrameContentMain.HealthBarsContainer", "healthbar",
			"@TextureFrameDeadText", "@TextureFrameUnconsciousText" },
		-- (The "Dead" and "Unconscious" labels alone, keeping the bar.)
		DeadText = { "TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.DeadText",
			"TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.UnconsciousText",
			"@TextureFrameDeadText", "@TextureFrameUnconsciousText" },
		Power = { "TargetFrameContent.TargetFrameContentMain.ManaBar", "manabar" },
		Numbers = { "healthbar.TextString", "healthbar.LeftText", "healthbar.RightText",
			"manabar.TextString", "manabar.LeftText", "manabar.RightText" },
		Art = { "TargetFrameContainer.FrameTexture", "TargetFrameContainer.Flash",
			"TargetFrameContainer.BossPortraitFrameTexture", "threatIndicator",
			"@TextureFrameTexture", "@Flash", "@Background" },
		-- (PvpBackgroundIcon: the flag WoW Forever shows by the level, tested.)
		PvP = { "TargetFrameContent.TargetFrameContentContextual.PvpIcon",
			"TargetFrameContent.TargetFrameContentContextual.PvpBackgroundIcon",
			"TargetFrameContent.TargetFrameContentContextual.PrestigePortrait",
			"TargetFrameContent.TargetFrameContentContextual.PrestigeBadge",
			"@TextureFramePVPIcon", "@TextureFramePrestigePortrait", "@TextureFramePrestigeBadge" },
		-- (The group leader's crown, the quest and pet battle icons, and the
		-- raid target marker: skull, moon... BossIcon: retail's quest "!" and
		-- rare star by the bars.)
		Icons = { "TargetFrameContent.TargetFrameContentContextual.LeaderIcon",
			"TargetFrameContent.TargetFrameContentContextual.RaidTargetIcon",
			"TargetFrameContent.TargetFrameContentContextual.GuideIcon",
			"TargetFrameContent.TargetFrameContentContextual.QuestIcon",
			"TargetFrameContent.TargetFrameContentContextual.BossIcon",
			"TargetFrameContent.TargetFrameContentContextual.PetBattleIcon",
			"@TextureFrameLeaderIcon", "@TextureFrameRaidTargetIcon", "@TextureFrameQuestIcon",
			"@TextureFramePetBattleIcon" },
	}) do
		TARGET[part] = paths
	end
	-- Your pet's frame: no level or PvP of its own, and for icons only the
	-- hunter pet's happiness face, where the client has one (not retail).
	local PET = {
		Portrait = { "portrait", "_G.PetPortrait" },
		Name = { "name", "_G.PetName" },
		Health = { "healthbar" },
		Power = { "manabar" },
		Numbers = { "healthbar.TextString", "healthbar.LeftText", "healthbar.RightText",
			"manabar.TextString", "manabar.LeftText", "manabar.RightText" },
		-- (The aggro glow and the attack pulse, the red ring in a fight: by
		-- their keys too, for clients that don't name them.)
		Art = { "_G.PetFrameTexture", "_G.PetFrameFlash", "_G.PetAttackModeTexture", "threatIndicator",
			"AttackModeTexture", "Flash", "FrameTexture" },
		CombatText = { "feedbackText", "_G.PetHitIndicator" },
		Icons = _G.PetFrameHappiness and { "_G.PetFrameHappiness" } or nil,
	}
	-- The target of target frames (the target's and the focus's): a portrait,
	-- a name, the bars and the frame art, and on older frames numbered debuffs
	-- (TargetFrameToTDebuff1...). (In ns, not a local: see the cap above.)
	ns.UNIT_PARTS_TOT = { Portrait = { "Portrait", "@Portrait" }, Name = { "Name", "@TextureFrameName" },
		Art = { "FrameTexture", "@TextureFrameTexture", "@Background" },
		Health = { "HealthBar", "healthbar" }, Power = { "ManaBar", "manabar" } }
	if _G.TargetFrameToTDebuff1 then
		ns.UNIT_PARTS_TOT.Auras = function(frame)
			local list, name = {}, frame.GetName and frame:GetName()
			for i = 1, 40 do
				local aura = name and _G[name .. "Debuff" .. i]
				if not aura then break end
				list[#list + 1] = aura
			end
			return list
		end
	end
	-- The threat percentage over the frame and its aggro glow (also frame art:
	-- hidden while either column says so). By the keys the game keeps them
	-- on, the same on the target and focus frames.
	TARGET.Threat = { "threatNumericIndicator", "threatIndicator" }
	-- The percentage by a row of its own, which turns the game's setting for it
	-- on (FRAMES.ThreatNumbers). No row where the client hasn't the setting.
	TARGET.ThreatPercent = GetCVar("threatShowNumeric") ~= nil and { "threatNumericIndicator" } or nil
	-- The cast bar under the frame (spellbar on every client; by its name too).
	TARGET.CastBar = function(frame)
		local name = frame.GetName and frame:GetName()
		local bar = frame.spellbar or name and _G[name .. "SpellBar"]
		return type(bar) == "table" and bar.SetAlpha and { bar } or {}
	end
	ns.UNIT_PARTS_PLAYER, ns.UNIT_PARTS_PET, ns.UNIT_PARTS_TARGET = PLAYER, PET, TARGET
	-- Each frame: its parts, the unit it shows and its section (unitPart<section><part>).
	-- The focus and target of target ones: the setting that has them go by
	-- the target's section, and their own otherwise.
	local FRAMES = {
		{ "PlayerFrame", PLAYER, "player", "Player" },
		{ "TargetFrame", TARGET, "target", "Target" },
		{ "FocusFrame", TARGET, "focus", "Focus", "unitPartsFocusSame" },
		{ "TargetFrameToT", ns.UNIT_PARTS_TOT, "targettarget", "ToT", "unitPartsToTSame" },
		{ "FocusFrameToT", ns.UNIT_PARTS_TOT, "focustarget", "FocusToT", "unitPartsFocusToTSame" },
		{ "PetFrame", PET, "pet", "Pet" },
	}
	-- The setting for a frame's part.
	function FRAMES.Key(entry, part)
		local same = entry[5] and ns.db[entry[5]] ~= false
		return "unitPart" .. (same and "Target" or entry[4]) .. part
	end

	-- A field on a frame (_G. for a global of its own, @ for the global named
	-- after the frame: @Portrait on TargetFrame is TargetFramePortrait).
	-- (Each path split into its names once and kept: splitting it on every
	-- pass made garbage, some 200 paths a time.)
	FRAMES.split = {}
	local function Field(frame, path)
		local names = FRAMES.split[path]
		if not names then
			names = {}
			for name in path:gmatch("[^.]+") do
				names[#names + 1] = name
			end
			if path:sub(1, 1) == "@" then
				names.global = names[1]:sub(2)
			end
			FRAMES.split[path] = names
		end
		local value, first = frame, 1
		if names.global then
			local name = frame.GetName and frame:GetName()
			if not name then
				return nil
			end
			value, first = _G[name .. names.global], 2
		elseif names[1] == "_G" then
			value, first = _G, 2
		end
		for i = first, #names do
			if type(value) ~= "table" then
				return nil
			end
			value = value[names[i]]
		end
		if type(value) == "table" and value.SetAlpha then
			return value
		end
	end

	-- (A client whose level has no ring of its own, the badge being in the frame
	-- art, gets no Level background row.)
	if not Field(_G.PlayerFrame, PLAYER.LevelBack[1]) then PLAYER.LevelBack = nil end
	if not Field(_G.TargetFrame, TARGET.LevelBack[1]) then TARGET.LevelBack = nil end

	local function Ask(fn, ...)
		local ok, value = pcall(fn, ...)
		if not ok or (issecretvalue and issecretvalue(value)) then
			return nil
		end
		return value
	end

	-- [region] = the alpha to put back. While hidden, the game setting the
	-- alpha (the rest glow pulses) is undone.
	local hidden, hooked = {}, {}
	-- (For /cine debug unitframes: which regions are held hidden.)
	ns.unitPartsHidden = hidden
	local setting = false
	-- (Held at none, or as far as the mouse has faded its frame back in,
	-- FRAMES.show, or its rule has it right now, FRAMES.fade: both below.)
	local function KeepHidden(region)
		if hidden[region] and not setting then
			setting = true
			region:SetAlpha(hidden[region] * math.max(FRAMES.Reveal(region), FRAMES.fade[region] or 0))
			setting = false
		end
	end
	-- (Timed: the game's every set on a hidden part runs it, outside our
	-- tick. Untimed hooks were 0.39 ms a frame, 2026-12-03 /perf.)
	KeepHidden = ns.Profiled("Unit frame part kept hidden (hook)", KeepHidden)

	-- (An alpha the part's given while held (Style giving back a strip it had
	-- cleared, the game fading a glow) is the one it goes back to once let
	-- go. Kept at the one it had when hidden, a theme's cleared name strip
	-- came back at 0 on the game's look: gone till a /reload, the
	-- side-by-side run, 2026-11-21.)
	-- (A field, not a local: this chunk is at Lua's cap of 200.)
	function FRAMES.GivenAlpha(region, alpha)
		if hidden[region] and not setting and type(alpha) == "number"
			and not (issecretvalue and issecretvalue(alpha)) then
			hidden[region] = alpha
		end
		KeepHidden(region)
	end
	FRAMES.GivenAlpha = ns.Profiled("Unit frame part given alpha (hook)", FRAMES.GivenAlpha)
	local function SetHidden(region, hide)
		if hide and not hidden[region] then
			-- (WoW Forever can keep a cast bar's alpha secret: full put back then.)
			local alpha = region:GetAlpha()
			hidden[region] = not (issecretvalue and issecretvalue(alpha)) and alpha or 1
			if not hooked[region] then
				hooked[region] = true
				ns.TimedHook("Frames.lua", region, "SetAlpha", FRAMES.GivenAlpha)
				-- (WoW Forever's frames also set it this way, which SetAlpha's hook misses.)
				if type(region.SetAlphaFromBoolean) == "function" then
					ns.TimedHook("Frames.lua", region, "SetAlphaFromBoolean", KeepHidden)
				end
				-- (A texture's colour carries its alpha: the game colouring the
				-- target's name strip by its faction shows it again, tested.)
				if type(region.SetVertexColor) == "function" then
					ns.TimedHook("Frames.lua", region, "SetVertexColor", KeepHidden)
				end
				-- (And a text's colour, for the hit numbers; and, textures and
				-- texts only, shown again, for the glows the game shows in a fight.)
				if type(region.SetTextColor) == "function" then
					ns.TimedHook("Frames.lua", region, "SetTextColor", KeepHidden)
				end
				if not (region.IsObjectType and region:IsObjectType("Frame")) then
					ns.TimedHook("Frames.lua", region, "Show", KeepHidden)
					ns.TimedHook("Frames.lua", region, "SetShown", KeepHidden)
				end
			end
			-- (A part that changes (a rule, or columns over an unticked Always)
			-- fades out; not as first applied, at login.)
			if FRAMES.ruled[region] and FRAMES.applied[region] then
				FRAMES.fade[region] = 1
			end
			KeepHidden(region)
		elseif not hide and hidden[region] then
			if FRAMES.ruled[region] then
				-- (Let go once faded in: FRAMES.StepFades.)
				FRAMES.fade[region] = FRAMES.fade[region] or 0
			else
				local alpha = hidden[region]
				hidden[region] = nil
				FRAMES.fade[region] = nil
				region:SetAlpha(alpha)
			end
		end
		FRAMES.goal[region] = not hide and 1 or 0
		FRAMES.applied[region] = true
	end
	-- (For the offline test, Tools/offline/parthold.lua.)
	ns.UnitPartSetHidden = SetHidden

	-- Whether this client's frames have the parts (the Unit Frames page shows the grid then).
	function ns.HasUnitFrameParts()
		for _, path in ipairs(_G.PlayerFrame and PLAYER.Portrait or {}) do
			if Field(_G.PlayerFrame, path) then
				return true
			end
		end
		return false
	end

	-- (Settings unitPart<frame><part>, ticked = shown: see ns.UNIT_PART_FRAMES.)
	-- Each part a Standard Frames row (the setting: its Always), keyed by the
	-- setting: shown as that row is now (its rule, if it has one). One that
	-- isn't simply always shown has the frames applied again as things change
	-- (FRAMES.dynamic: the watcher below).
	function FRAMES.Hidden(key)
		-- (The addon switched off: every part back, as the game has it.)
		if not key or not ns.db.enabled then
			return false
		end
		local db = ns.db
		if not (db[key] == false or ns.RuleTest(key)) then
			return false -- (Always, no rule: shown, without working out the rest)
		end
		FRAMES.dynamic = true
		return not ns.RowOnNow(key, db[key] ~= false, true)
	end
	-- A region in two parts (the target's aggro glow: frame art and threat)
	-- is hidden while either says so: gathered first in want, then set.
	FRAMES.want = {}
	-- Frames the mouse brings up (UpdateFrames, each tick): their hidden parts
	-- fade in with them at the fade in time, and out at the fade out time.
	-- (show[frame name]: 0 to 1, how far in; owner[region]: its frame's name.)
	FRAMES.show, FRAMES.owner = {}, {}
	-- Parts with a rule fade as it changes, at the fade times, not at once.
	-- (fade[region]: 0 to 1, how far in, only while fading; goal[region]: where
	-- to; ruled[region]: its row has a rule; applied[region]: been set before.)
	FRAMES.fade, FRAMES.goal, FRAMES.ruled, FRAMES.applied = {}, {}, {}, {}
	function FRAMES.StepFades(elapsed)
		for region, level in pairs(FRAMES.fade) do
			local goal = FRAMES.goal[region] or 0
			level = ns.Approach(level, goal, elapsed, goal > level and ns.FadeInTime() or ns.FadeOutTime())
			if level ~= goal then
				FRAMES.fade[region] = level
				KeepHidden(region)
			else
				FRAMES.fade[region] = nil
				if goal == 1 and hidden[region] then
					local alpha = hidden[region]
					hidden[region] = nil
					region:SetAlpha(alpha)
				else
					KeepHidden(region)
				end
			end
		end
	end
	ns.UNIT_PART_FRAME_NAMES = {}
	for _, entry in ipairs(FRAMES) do
		ns.UNIT_PART_FRAME_NAMES[entry[1]] = true
	end
	-- The parts a Hover group leaves out of a frame (group.parts, by its row
	-- there: the focus's target of target has none of its own and goes with
	-- the target's). off[frame name]: the parts no group up has ticked, a table
	-- swapped for a new one as they change, nil for none. held[frame name]: the
	-- ones kept hidden right now. partOf[region]: the parts it's in.
	FRAMES.rows = { PlayerFrame = "player", PetFrame = "petframe", TargetFrame = "target", TargetFrameToT = "tot",
		FocusFrame = "focus", FocusFrameToT = "target" }
	FRAMES.off, FRAMES.held, FRAMES.themeHeld, FRAMES.partOf, FRAMES.scratch = {}, {}, {}, {}, {}
	-- How far the mouse has a hidden region up: none if its groups leave it out.
	function FRAMES.Reveal(region)
		local name = FRAMES.owner[region]
		local off = FRAMES.off[name] or FRAMES.held[name]
		if off then
			for part in pairs(FRAMES.partOf[region] or NO_DEFAULTS) do
				if off[part] then return 0 end
			end
		end
		return FRAMES.show[name] or 0
	end
	-- What one group says of a row: its unticked parts, false for every part
	-- ticked, nil when the row isn't in it.
	function FRAMES.GroupOff(group, row)
		for _, member in ipairs(group.members or NO_DEFAULTS) do
			if member == row then
				local off = group.parts and group.parts[row]
				return off and next(off) and off or false
			end
		end
	end
	-- A part stays out only if every group up leaves it out: gathered in scratch.
	-- Returns whether any group up has the row, and whether scratch is the answer.
	function FRAMES.OffFor(row, groups, up, groupOn)
		local scratch, found, some = wipe(FRAMES.scratch), false, true
		for _, group in ipairs(groups) do
			local counts
			if up then counts = up[group] else counts = groupOn[group] end
			local off
			if counts then off = FRAMES.GroupOff(group, row) end
			if off == false then
				found, some = true, false
			elseif off and not found then
				found = true
				for part in pairs(off) do scratch[part] = true end
			elseif off then
				for part in pairs(scratch) do
					if not off[part] then scratch[part] = nil end
				end
			end
		end
		return found, some and next(scratch) ~= nil
	end
	-- (groups: all of them; up: those up now, nil to count every one that's on.
	-- With no group up, what's off stands until the mouse's fade is done, or a
	-- part left out would show as the frame's other parts fade away.)
	function ns.SetUnitPartsOff(groups, up, groupOn)
		local used = false
		for _, group in ipairs(groups) do
			if group.parts and next(group.parts) then used = true break end
		end
		if not used and not next(FRAMES.off) then return end
		local changed = false
		for name, row in pairs(FRAMES.rows) do
			local was = FRAMES.off[name]
			local found, some = FRAMES.OffFor(row, used and groups or NO_DEFAULTS, up, groupOn)
			if found or (FRAMES.show[name] or 0) <= 0 then
				local same = (was ~= nil) == some
				for part in pairs(some and was and FRAMES.scratch or NO_DEFAULTS) do
					same = same and was[part] == true
				end
				for part in pairs(some and was or NO_DEFAULTS) do
					same = same and FRAMES.scratch[part] == true
				end
				if not same then
					local off = nil
					if some then
						off = {}
						for part in pairs(FRAMES.scratch) do off[part] = true end
					end
					FRAMES.off[name] = off
					changed = true
				end
			end
		end
		if changed then
			for region in pairs(hidden) do
				KeepHidden(region)
			end
		end
	end
	-- (up: the frame's up for a group alone; fading: fading out, held as it was.)
	function ns.HoldUnitParts(name, up, fading)
		local was = FRAMES.held[name]
		local held = up and FRAMES.off[name] or (not up and fading and was) or nil
		if held ~= was then
			FRAMES.held[name] = held
			ns.ApplyUnitFrameParts()
		end
	end
	-- A region of a frame's part: gathered in want, and known to be that part's.
	-- (keep: held by a group. At once, not at a rule's fade, or it'd show as the
	-- frame comes up.)
	function FRAMES.Claim(region, name, part, hide, keep, ruled)
		FRAMES.want[region] = FRAMES.want[region] or hide or keep
		FRAMES.owner[region] = FRAMES.owner[region] or name
		FRAMES.ruled[region] = FRAMES.ruled[region] or (ruled and not keep)
		local parts = FRAMES.partOf[region]
		if not parts then
			parts = {}
			FRAMES.partOf[region] = parts
		end
		parts[part] = true
	end
	function ns.SetUnitPartsHovered(names, elapsed)
		local changed = false
		for name in pairs(ns.UNIT_PART_FRAME_NAMES) do
			local was = FRAMES.show[name] or 0
			local goal = names[name] and 1 or 0
			if was ~= goal then
				local time = goal > was and ns.FadeInTime() or ns.FadeOutTime()
				local step = time > 0 and (elapsed or 0) / time or 1
				FRAMES.show[name] = goal > was and math.min(goal, was + step) or math.max(goal, was - step)
				changed = true
			end
		end
		if changed then
			for region in pairs(hidden) do
				KeepHidden(region)
			end
		end
		return changed -- (still fading in or out)
	end
	-- (Any unit frame part hidden: then the mouse over a unit frame matters out of CineMode too.)
	function ns.AnyUnitPartHidden()
		return next(hidden) ~= nil
	end
	-- The threat percent over the target and focus: a row of its own
	-- (ThreatPercent), which has the game's setting for it (threatShowNumeric,
	-- console only, one for both frames and the boss frames) held on while
	-- either frame's row is in use: any tick, a rule, or the Style hub's
	-- override showing it. Held the whole time, its ticks only fade the number,
	-- so no fight writes it. Not in use (as it starts): the number goes with the
	-- Threat row, as it did before it had its own, for those who turned it on
	-- themselves. numbers[frame name], as last applied: "row" (its own row
	-- decides), "off" (on only for the other frame: hidden), nil (with Threat).
	-- (numberUsed[frame name]: its row in use, a table kept between passes.)
	FRAMES.numbers, FRAMES.numberUsed = {}, {}
	FRAMES.GLOW = { "threatIndicator" }
	ns.threatNumberCVars = TARGET.ThreatPercent and ns.CVarSet("Threat percent on",
		"a Threat percent row (target, focus) is in use", { playerWins = true, values = { threatShowNumeric = "1" } }) or nil
	function FRAMES.ThreatRowUsed(key)
		if ns.db[key] or ns.RuleTest(key) or ns.IsCombatShowOn(key) or ns.IsQuietShowOn(key) or ns.IsCamShowOn(key)
			or ns.IsEnemyShowOn(key) or ns.IsFriendlyShowOn(key) then
			return true
		end
		for _, place in ipairs(ns.PLACE_SHOW) do
			if ns.IsPlaceShowOn(place.list, key) then return true end
		end
		return false
	end
	function FRAMES.ThreatNumbers(unitsOn)
		local numbers, set = FRAMES.numbers, ns.threatNumberCVars
		if not set then return numbers end
		local wanted = false
		local counts = unitsOn and ns.db.enabled and not ns.IsSuspended()
		for _, entry in ipairs(FRAMES) do
			if entry[2] == TARGET and _G[entry[1]] then
				local key = FRAMES.Key(entry, "ThreatPercent")
				local over = counts and ns.StyleOverride(key) or nil
				local used = over ~= nil or counts and FRAMES.ThreatRowUsed(key) or false
				if used and over ~= "hide" then wanted = true end
				FRAMES.numberUsed[entry[1]] = used
			end
		end
		ns.ApplyCVarSet(set, wanted)
		-- (On for one frame's row alone: the other's stays away, unless your own
		-- setting had it on there.)
		local other = wanted and tonumber(ns.db.savedCVars.threatShowNumeric or GetCVar("threatShowNumeric")) ~= 1
			and "off" or nil
		for name, used in pairs(FRAMES.numberUsed) do
			local number = used and "row" or other
			if numbers[name] ~= number then
				numbers[name] = number
				-- (Which row it goes with changed: the Hover groups' parts it's in too.)
				local region = Field(_G[name], "threatNumericIndicator")
				if region then FRAMES.partOf[region] = nil end
			end
		end
		return numbers
	end
	function ns.ApplyUnitFrameParts()
		if not ns.db then
			return
		end
		local want = FRAMES.want
		local hadHidden = next(hidden) ~= nil -- (for the update tick's look, at the end)
		FRAMES.dynamic = false
		wipe(FRAMES.ruled)
		-- (The HUD page's switch, and its Unit frames section's.)
		local unitsOn = ns.PageOn("showInUnits")
		local allParts = ns.perfOld and ns.perfOld.partsAll or false
		local numbers = FRAMES.ThreatNumbers(unitsOn)
		for _, entry in ipairs(FRAMES) do
			local frame = _G[entry[1]]
			if frame then
				local number = numbers[entry[1]]
				local held = FRAMES.held[entry[1]]
				local artHide, artKeep, artRuled = false, false, false
				for _, part in ipairs(ns.UNIT_PARTS) do
					-- (The threat percent by its own row only while that's in use: asked
					-- otherwise, its unticked Always would keep the loop below awake.)
					local apart = part == "ThreatPercent" and number ~= "row"
					local paths = entry[2][part]
					if apart and not number then
						paths = nil
					elseif part == "Threat" and number then
						paths = FRAMES.GLOW
					end
					-- (A part this frame has no regions for is left out before its row is
					-- asked: its key, override, rule and facts were worked out for
					-- nothing, about 45 of the 100 parts of a target change, 1.1 to
					-- 3.1 ms. Art always: the theme's ring and plate go by it. /perf
					-- 2026-12-17; ns.perfOld.partsAll is the old way, for the tests.)
					if paths or part == "Art" or allParts then
						local key = FRAMES.Key(entry, part)
						-- (The Style hub's Overrides tab over the row, with the HUD page on.)
						local over = unitsOn and ns.StyleOverride(key) or nil
						local hide
						if apart then
							hide = number == "off"
						else
							hide = over == "hide" or not over and unitsOn and FRAMES.Hidden(key)
						end
						-- (ruled: it fades as it changes. A rule, or Always unticked with
						-- the other columns bringing it up (a fight, a target): those
						-- snapped out while the rest of the UI faded, 2026-11-17.)
						local ruled = key and not over and not apart and (ns.RuleTest(key) ~= nil or ns.db[key] == false)
						local keep = not over and held and held[part] or false
						if part == "Art" then artHide, artKeep, artRuled = hide or false, keep, ruled or false end
						if type(paths) == "function" then
							for _, region in ipairs(paths(frame)) do
								FRAMES.Claim(region, entry[1], part, hide, keep, ruled)
							end
						else
							for _, path in ipairs(paths or NO_DEFAULTS) do
								local region = Field(frame, path)
								if region then
									FRAMES.Claim(region, entry[1], part, hide, keep, ruled)
								end
							end
						end
					end
				end
				-- (A style theme's ring and plate stand in for the frame art: hidden,
				-- faded and held with it, by its row or its override. The row alone
				-- left the theme's box drawn, 2026-11-20. Asked only while that's
				-- so, and once more to let go.)
				local themed = ns.UnitThemeArt and (artHide or artKeep) or false
				if themed or FRAMES.themeHeld[entry[1]] then
					FRAMES.themeHeld[entry[1]] = themed or nil
					for _, region in ipairs(ns.UnitThemeArt(frame)) do
						FRAMES.Claim(region, entry[1], "Art", artHide, artKeep, artRuled)
					end
				end
			end
		end
		-- The focus's target of target as a whole (its Standard Frames row's box,
		-- Classic Era only): held at no alpha, and not clickable either. (Its
		-- mouse only out of combat: the game guards it in one; set after the fight.)
		local tot = _G.FocusFrameToT
		if tot then
			local hide = ns.isClassicEra and unitsOn and ns.db.unitPartsFocusToT == false
			want[tot] = hide
			-- (Shown again at the alpha its Standard Frames row fades it to now,
			-- not the one it had when hidden.)
			for _, entry in ipairs(hidden[tot] and not hide and ns.managed or NO_DEFAULTS) do
				if entry.frame == tot and entry.applied then
					hidden[tot] = entry.applied
				end
			end
			-- (Left alone unless we turned it off: FRAMES.totMouseOff.)
			if hide ~= (FRAMES.totMouseOff or false) and not InCombatLockdown() then
				tot:EnableMouse(not hide)
				FRAMES.totMouseOff = hide
			end
		end
		for region, hide in pairs(want) do
			SetHidden(region, hide)
		end
		wipe(want)
		-- (A part hidden now, none before: the mouse matters out of CineMode
		-- (ns.Pace's watch), the update tick asleep with its long look at once.)
		if not hadHidden and next(hidden) ~= nil and ns.WakeTickLook then ns.WakeTickLook("unit parts") end
	end

	-- (UnitStyle.lua: a theme's plate or ring made after the parts were applied, a
	-- pet called later say. Applied once more next frame, so it goes with the art.)
	function ns.UnitThemeArtMade()
		if FRAMES.themeMadeSoon then return end
		FRAMES.themeMadeSoon = true
		ns.TimedAfter("Frames.lua", 0, function()
			FRAMES.themeMadeSoon = nil
			ns.ApplyUnitFrameParts()
		end)
	end

	-- For the Why window (WhyPanel.lua): the parts a unit frame has on this
	-- client, in the pages' order, each with its row's key and what decides it
	-- now, as ns.ApplyUnitFrameParts works it out. nil: not a unit frame here.
	-- (over: the Style hub's Overrides tab, "hide" or "show"; pageOff: the Game
	-- Frames page's switch; held: kept hidden while its frame's up only for
	-- the mouse or a Hover group; same: it goes by the target's rows.)
	function ns.UnitPartsWhy(name)
		local frame = _G[name]
		for _, entry in ipairs(frame and FRAMES or NO_DEFAULTS) do
			if entry[1] == name then
				local out = {}
				local held = FRAMES.held[name]
				local pageOff = not ns.PageOn("showInUnits")
				for _, part in ipairs(ns.UNIT_PARTS) do
					local paths = entry[2][part]
					local has = false
					if type(paths) == "function" then
						local ok, regions = pcall(paths, frame)
						has = ok and type(regions) == "table" and regions[1] ~= nil
					else
						for _, path in ipairs(paths or NO_DEFAULTS) do
							if Field(frame, path) then has = true break end
						end
					end
					-- (The threat percent not in use goes with the Threat row: no line of its own.)
					local number = part == "ThreatPercent" and FRAMES.numbers[name]
					if has and number ~= nil then
						local key = FRAMES.Key(entry, part)
						local over = not pageOff and ns.StyleOverride(key) or nil
						out[#out + 1] = { part = part, key = key, over = over, pageOff = pageOff,
							hidden = number == "off" or over == "hide"
								or (not over and not pageOff and FRAMES.Hidden(key)) or false,
							held = not over and held and held[part] or false,
							same = entry[5] and ns.db[entry[5]] ~= false or false }
					end
				end
				return out
			end
		end
	end

	-- A frame's regions for a part (UnitStyle.lua: the level, lifted over a shape's ring).
	function ns.UnitPartRegions(frame, part)
		local list = {}
		-- (The Shoulder Cam's target frame of you carries the target frame's part
		-- names: its parts go by the target frame's. Without, a theme took it for
		-- a frame with no level badge: its name moved left, its level ring left
		-- at full size, Fel Pact, 2026-11-20.)
		local stand = _G.CinematicShoulderSelfTarget
		for _, entry in ipairs(FRAMES) do
			if _G[entry[1]] == frame or (stand and frame == stand and entry[1] == "TargetFrame") then
				local paths = entry[2][part]
				for _, path in ipairs(type(paths) == "table" and paths or NO_DEFAULTS) do
					local region = Field(frame, path)
					if region then list[#list + 1] = region end
				end
			end
		end
		return list
	end

	-- (For /cine debug unitframes: what a part of the target and focus frames
	-- goes by right now, a line per region.)
	function ns.UnitPartDebug(part)
		-- (Applied first, any error said: a part decided hidden but not held.)
		local ok, err = pcall(ns.ApplyUnitFrameParts)
		wipe(FRAMES.want)
		local lines = { "apply: " .. (ok and "ok" or tostring(err)) }
		for _, entry in ipairs(FRAMES) do
			local frame = _G[entry[1]]
			local paths = frame and entry[2][part]
			if type(paths) == "function" then
				local key = FRAMES.Key(entry, part)
				for _, region in ipairs(paths(frame)) do
					lines[#lines + 1] = ("%s %s: %s = %s, rule %s, hide %s, held %s, alpha %s"):format(
						entry[1], part, tostring(key), tostring(key and ns.db[key]),
						tostring(key and ns.RuleTest(key) ~= nil), tostring(FRAMES.Hidden(key)),
						tostring(hidden[region]), tostring(Ask(region.GetAlpha, region)))
				end
			end
		end
		return lines
	end

	-- The game draws the target's and focus's auras again as they change,
	-- taking frames from its pool: those go by the grid too. (In a function
	-- of its own, for the cap of 200 locals.)
	(function()
	local function AurasDrawn(frame)
		if not ns.db then
			return
		end
		for _, entry in ipairs(FRAMES) do
			if _G[entry[1]] == frame and entry[2].Auras then
				local key = FRAMES.Key(entry, "Auras")
				local hide = FRAMES.Hidden(key)
				for _, region in ipairs(entry[2].Auras(frame)) do
					SetHidden(region, hide)
				end
			end
		end
	end
	AurasDrawn = ns.Profiled("Unit frame auras drawn (hook)", AurasDrawn)
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local frame = _G[name]
		if frame and type(frame.UpdateAuras) == "function" then
			ns.TimedHook("Frames.lua", frame, "UpdateAuras", AurasDrawn)
		end
	end
	if type(_G.TargetFrame_UpdateAuras) == "function" then
		ns.TimedHook("Frames.lua", "TargetFrame_UpdateAuras", AurasDrawn)
	end

	-- The game redrawing a frame's level or art (logging in, a level-up, a
	-- vehicle) can bring a hidden part back: hidden again straight after.
	local function Rehide()
		for region in pairs(hidden) do
			KeepHidden(region)
		end
	end
	Rehide = ns.Profiled("Unit frame parts hidden again (hook)", Rehide)
	for _, name in ipairs({ "PlayerFrame_UpdateLevel", "PlayerFrame_ToPlayerArt", "PlayerFrame_ToVehicleArt",
		"TargetFrame_CheckLevel" }) do
		if type(_G[name]) == "function" then
			ns.TimedHook("Frames.lua", name, Rehide)
		end
	end
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local frame = _G[name]
		if frame and type(frame.CheckLevel) == "function" then
			ns.TimedHook("Frames.lua", frame, "CheckLevel", Rehide)
		end
	end

	-- The target's and focus's cast bars while hidden (as for your own, see
	-- castBars): their fade-out as a cast ends is an alpha animation, which
	-- shows them whatever their alpha, so they're hidden as it starts, as at
	-- its end; one left over is stopped as they show again. And one finishing
	-- at alpha 0 skips that fade and stays up, empty, so it's hidden once idle.
	local fades = {}
	-- They're set to full alpha by more than SetAlpha, which ours undoes (as
	-- your own bar is: still showing, tested), so it's put back after each of
	-- their events and updates too.
	-- (event: nil as they show, when they may not have set what they cast yet.)
	local function BarEvent(bar, event)
		if not hidden[bar] then
			return
		end
		KeepHidden(bar)
		for _, group in ipairs(fades[bar]) do
			if ns.Flag(group:IsPlaying()) then
				group:Stop()
			end
		end
		if event and not (ns.Flag(bar.casting) or ns.Flag(bar.channeling) or ns.Flag(bar.reverseChanneling)
			or bar.isInEditMode) and ns.Flag(bar:IsShown()) then
			bar:Hide()
		end
	end
	BarEvent = ns.Profiled("Unit cast bar event hook", BarEvent)
	local function BarFade(group)
		local bar = group:GetParent()
		if hidden[bar] and not bar.isInEditMode then
			bar:Hide()
		end
	end
	for _, name in ipairs({ "TargetFrame", "FocusFrame" }) do
		local bar = _G[name] and TARGET.CastBar(_G[name])[1]
		if bar and bar.HookScript then
			fades[bar] = {}
			bar:HookScript("OnEvent", BarEvent)
			bar:HookScript("OnShow", BarEvent)
			ns.HookOnUpdate(bar, ns.Profiled("Unit cast bar update hook", function(self)
				if hidden[self] then
					KeepHidden(self)
				end
			end))
			for _, group in ipairs(bar.GetAnimationGroups and { bar:GetAnimationGroups() } or {}) do
				local ok, fadesBar = pcall(castBars.FadesFrame, group, bar)
				if ok and fadesBar then
					group:HookScript("OnPlay", BarFade)
					table.insert(fades[bar], group)
				end
			end
		end
	end
	end)()

	local watcher = ns.TimedFrame("Frames.lua")
	watcher:RegisterEvent("PLAYER_LOGIN")
	-- (Again once the world is up: the player frame's parts may not be there,
	-- or be drawn again, by then. And once after the game's own updates.)
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
	watcher:RegisterEvent("PLAYER_FOCUS_CHANGED")
	-- (A unit turning hostile, or a duel starting.)
	watcher:RegisterUnitEvent("UNIT_FACTION", "target", "focus")
	-- (The target or focus picking someone else: their target of target frames.)
	watcher:RegisterUnitEvent("UNIT_TARGET", "target", "focus")
	-- (After a fight: the focus's target of target's mouse, if left waiting.)
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- (event -> its timed apply, while recording. A field: the file is at
	-- Lua's 200 locals.)
	FRAMES.partsByEvent = {}
	-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
	watcher:SetScript("OnEvent", ns.Profiled("Unit frame parts events", function(_, event)
		-- (A fight's end: on the next frame, 2026-12-03 spike hunt. Its whole
		-- apply (0.7-0.8 ms) sat in the fight's end frame with the update
		-- tick's, the CVars' and the ring's (8-9 ms frames, recording
		-- forever-1796346838). Nothing of it is protected once the fight is
		-- over; the focus's target of target's mouse comes a frame later.
		-- ns.perfOld.partsRegenNow: at once, as before.)
		if event == "PLAYER_REGEN_ENABLED" and not (ns.perfOld and ns.perfOld.partsRegenNow) then
			-- (Named: a "Frames.lua timer" of 1.6 ms sat in a fight's end frame
			-- unnamed, q0b0c. Made once.)
			FRAMES.ApplyAfterFight = FRAMES.ApplyAfterFight
				or ns.Profiled("Unit frame parts: after a fight, next frame", function() ns.ApplyUnitFrameParts() end)
			ns.TimedAfter("Frames.lua", 0, FRAMES.ApplyAfterFight)
			return
		end
		-- (The target or focus picking someone else (the mob turning to you as
		-- a fight starts): on the next frame, once however many come in one
		-- frame, and not at all if a whole apply ran since (a target change):
		-- it was 0.94 ms of the fight's first frame, /perf 2026-12-05 q0b0c.
		-- Their parts stay hidden meanwhile (the hide hook, KeepHidden); only
		-- the target's target frames' change, a frame later.
		-- ns.perfOld.partsTargetNow: at once, each time, as before.)
		if event == "UNIT_TARGET" and not (ns.perfOld and ns.perfOld.partsTargetNow) then
			if FRAMES.partsSoonAt == nil then
				FRAMES.partsSoonAt = FRAMES.applies or 0
				FRAMES.ApplySoon = FRAMES.ApplySoon or ns.Profiled("Unit frame parts: UNIT_TARGET, next frame", function()
					local at = FRAMES.partsSoonAt
					FRAMES.partsSoonAt = nil
					if at ~= nil and (FRAMES.applies or 0) == at then ns.ApplyUnitFrameParts() end
				end)
				ns.TimedAfter("Frames.lua", 0, FRAMES.ApplySoon)
			end
			return
		end
		-- (Recording: its time under the event's name, "Unit frame parts:
		-- <event>". 0.7-0.9 ms in a fight's start and end frames with no
		-- event named, /perf 2026-12-05: UNIT_TARGET or PLAYER_TARGET_CHANGED?
		-- Each event's timed call made once.)
		if ns.profiling then
			local timed = FRAMES.partsByEvent[event]
			if not timed then
				timed = ns.Profiled("Unit frame parts: " .. tostring(event), function() ns.ApplyUnitFrameParts() end)
				FRAMES.partsByEvent[event] = timed
			end
			timed()
		else
			ns.ApplyUnitFrameParts()
		end
		if event == "PLAYER_ENTERING_WORLD" then
			ns.TimedAfter("Frames.lua", 0, ns.ApplyUnitFrameParts)
		end
	end))
	-- Parts shown by more than Always (FRAMES.dynamic, as last applied):
	-- applied again when what their rows know changes (a fight, a place, a
	-- group...), checked 4 times a second, and at once for a cast a rule names.
	-- (Runs only while some part's shown by more than Always, or a part's
	-- fading: no loop at all otherwise. Woken as the parts are applied.)
	local lastFacts, since, lastCast = {}, 0, false
	-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
	ns.WakeUnitPartsLoop = ns.FeatureLoop(watcher, ns.Profiled("Unit frame parts loop", function(_, elapsed)
		FRAMES.StepFades(elapsed)
		since = since + elapsed
		local cast = ns.db and FRAMES.dynamic and ns.CastingRuleOn() or false
		if (since < 0.25 and cast == lastCast) or not ns.db then
			return
		end
		since, lastCast = 0, cast
		if not FRAMES.dynamic then
			return
		end
		local changed = false
		for field, value in pairs(ns.RuleFactsNow()) do
			if lastFacts[field] ~= value then
				lastFacts[field] = value
				changed = true
			end
		end
		if changed then
			ns.ApplyUnitFrameParts()
		end
	end), function()
		return FRAMES.dynamic or next(FRAMES.fade) ~= nil
	end)
	do
		local apply = ns.ApplyUnitFrameParts
		ns.ApplyUnitFrameParts = function(...)
			apply(...)
			-- (Counted: a queued UNIT_TARGET apply skips if one ran since.)
			FRAMES.applies = (FRAMES.applies or 0) + 1
			ns.WakeUnitPartsLoop()
		end
	end
end

-- The game's red flash on an action button (Auto Shot, Shoot or Auto Attack
-- while on) is drawn at a fixed size from the button's top-left on the
-- retail-style bars, so on a smaller or scaled button it hangs off its
-- bottom-right. Pinned to the button's edges instead, out of combat (the
-- buttons are secure), on entering the world and after each fight.
do
	-- (Fields, not locals: the file is at Lua's 200. names: the buttons'
	-- names, built once, "ActionButton1" and the rest.)
	local flashes = { names = {} }
	for _, prefix in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
		"MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button",
		"MultiBar7Button", "PetActionButton", "StanceButton" }) do
		for i = 1, 12 do flashes.names[#flashes.names + 1] = prefix .. i end
	end

	-- (Pinned already, to the button's corners: left be. Laid out again each
	-- time, ~120 flashes after every fight, with a new function and two names
	-- built for each: /perf 2026-12-05. ns.perfOld.flashPin: every time, as
	-- before. One function, made once, for the pcall.)
	function flashes.PinFlash(flash, button)
		if not (ns.perfOld and ns.perfOld.flashPin) and ns.NumPoints(flash) == 2 then
			local p1, to1, r1, x1, y1 = flash:GetPoint(1)
			local p2, to2, r2, x2, y2 = flash:GetPoint(2)
			if to1 == button and to2 == button and x1 == 0 and y1 == 0 and x2 == 0 and y2 == 0
				and ((p1 == "TOPLEFT" and r1 == "TOPLEFT" and p2 == "BOTTOMRIGHT" and r2 == "BOTTOMRIGHT")
				or (p1 == "BOTTOMRIGHT" and r1 == "BOTTOMRIGHT" and p2 == "TOPLEFT" and r2 == "TOPLEFT")) then
				return
			end
		end
		flash:ClearAllPoints()
		flash:SetAllPoints(button)
	end
	local function Pin(button)
		if not button or IsForbidden(button) then return end
		local flash = button.Flash
		if not flash and button.GetName then
			local name = button:GetName()
			flash = name and _G[name .. "Flash"]
		end
		if not flash or type(flash.SetAllPoints) ~= "function" then return end
		pcall(flashes.PinFlash, flash, button)
	end

	local function PinAll()
		if InCombatLockdown() then return end
		local names = flashes.names
		for i = 1, #names do
			Pin(_G[names[i]])
		end
		local pad = _G.GamepadMainActionBarFrame
		if pad and type(pad.actionButtons) == "table" then
			for _, button in ipairs(pad.actionButtons) do
				Pin(button)
			end
		end
	end

	local watcher = ns.TimedFrame("Frames.lua")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- (A fight's end: only the second, a second on, not in the fight's end
	-- frame with everything else that waited for it (0.2-0.4 ms, /perf
	-- 2026-12-05). Auto attack's flash is off by then. ns.perfOld.flashPin:
	-- at once too, as before.)
	watcher:SetScript("OnEvent", function(_, event)
		if event ~= "PLAYER_REGEN_ENABLED" or (ns.perfOld and ns.perfOld.flashPin) then PinAll() end
		ns.TimedAfter("Frames.lua", 1, PinAll) -- (bars some addons and Edit Mode build a moment later)
	end)
	ns.PinButtonFlashes = PinAll -- (for Tools/offline/flashpin.lua)
end

-- Hide Keybinds (Standard Frames page, Action bars tab): the key names on the
-- game's action bar buttons (1, a-Q, s-2...) faded out, CineMode or not. Alpha
-- only, nothing hidden or moved: the game shows, hides and recolors them
-- (out of range red) as it likes, and a recolor can bring the alpha back, so
-- it's set again after each.
do
	local BARS = {
		{ "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
		{ "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 },
		{ "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "BonusActionButton", 12 },
		{ "OverrideActionBarButton", 6 }, { "PetActionButton", 10 }, { "StanceButton", 10 },
		{ "ShapeshiftButton", 10 },
	}
	-- Each text: its key on the button, its global name's ending, the setting
	-- that hides it (Hide macro names: the macro's name, TAR...).
	local TEXTS = { { "HotKey", "HotKey", "hideKeybinds" }, { "Name", "Name", "hideMacroText" } }
	local setting = {} -- (each text hooked: the setting that hides it)
	local faded = {} -- (each text we set to 0: given back its alpha once, when unticked)
	-- (Off while another addon's bars draw their own key and macro texts: its
	-- Addon Conflicts row, EllesmereUI's. Ours never reached its buttons, only
	-- the game's pet and stance buttons it keeps, so those alone lost theirs.)
	local function Hidden(key)
		if ns.FeatureYieldedTo and ns.FeatureYieldedTo(key) then return false end
		return ns.db ~= nil and ns.db[key] == true
	end
	local function Fix(text)
		if Hidden(setting[text]) then
			text:SetAlpha(0)
		end
	end
	function ns.ApplyHideKeybinds()
		for _, bar in ipairs(BARS) do
			for i = 1, bar[2] do
				local button = _G[bar[1] .. i]
				for _, kind in ipairs(button and TEXTS or {}) do
					local text = button[kind[1]] or _G[bar[1] .. i .. kind[2]]
					-- (Hooked only once its setting is ticked, and only what we faded
					-- given back: with both off, the buttons are left to the game
					-- and other addons, as if this weren't here.)
					if text and text.SetAlpha then
						if Hidden(kind[3]) then
							if not setting[text] then
								setting[text] = kind[3]
								ns.TimedHook("Frames.lua", text, "SetVertexColor", Fix)
								if text.SetTextColor then
									ns.TimedHook("Frames.lua", text, "SetTextColor", Fix)
								end
							end
							text:SetAlpha(0)
							faded[text] = true
						elseif faded[text] then
							faded[text] = nil
							text:SetAlpha(1)
						end
					end
				end
			end
		end
	end

	local watcher = ns.TimedFrame("Frames.lua")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:SetScript("OnEvent", function()
		ns.ApplyHideKeybinds()
		ns.TimedAfter("Frames.lua", 1, ns.ApplyHideKeybinds) -- (bars built a moment later)
	end)
end

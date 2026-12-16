-- ForeverImmersion (WoW Forever): fades the game's HUD by situation (fight,
-- target, mounted, resting, idle...), the same game frames CineMode fades.
-- It writes its own alpha back on a game frame the moment anything else
-- changes it, so with both fading the UI flickered (a player's report,
-- 2026-12-10; run qd5bc: the minimap and buffs turned 25 and 39 times in 6 s).
-- One Addon Conflicts row, UI fading:
--   Theirs (and unpicked): while its fading is on, CineMode leaves alone each
--     game frame it fades (its parts, and the frames added to it by name or
--     by other addons), and what's inside them. A part set to its own Don't
--     fade stays ours.
--   Ours: its own Don't fade ticked for each part CineMode fades (it's there
--     for "another addon handles it"), and just those unticked again when the
--     pick goes back or our HUD goes off. It drops a frame it had faded only
--     at a reload, so ticking asks for one.
-- Read from ForeverImmersion 1.12.1 (MIT), 2026-12-10: its live settings are
-- the character's, FI_DBC (enabled, leaveAlone, custom); its parts' frames
-- are listed below by name (Tools/addon-kit/addons/ForeverImmersion.md).

local _, ns = ...

local ADDON = "ForeverImmersion"
local LABEL = "Forever Immersion"

-- Its built-in parts (its keys) and the game frames each fades.
local PARTS = {
	actionbars = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
		"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar",
		"ExtraActionBarFrame", "MultiCastActionBarFrame" },
	micromenu = { "MicroMenuContainer", "MicroMenu", "MicroButtonAndBagsBar", "BagsBar" },
	minimap = { "MinimapCluster" },
	player = { "PlayerFrame", "PetFrame" },
	target = { "TargetFrame", "FocusFrame", "TargetFrameToT" },
	party = { "PartyFrame", "CompactRaidFrameContainer", "CompactRaidFrameManager" },
	buffs = { "BuffFrame", "DebuffFrame" },
	tracker = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame" },
	chat = { "ChatFrame1", "ChatFrame1Tab", "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
		"QuickJoinToastButton", "ChatFrame1ButtonFrame" },
	xp = { "StatusTrackingBarManager", "MainMenuExpBar", "ReputationWatchBar" },
	castbar = { "PlayerCastingBarFrame", "CastingBarFrame" },
	zonetext = { "DurabilityFrame", "VehicleSeatIndicator", "TalkingHeadFrame" },
}
for i = 1, 10 do table.insert(PARTS.chat, "ChatFrame" .. i .. "EditBox") end
-- (The Minimap itself: it hides it under a faded cluster, so it's its too.)
table.insert(PARTS.minimap, "Minimap")

local function Settings()
	local db = rawget(_G, "FI_DBC")
	return type(db) == "table" and db or nil
end
local function FadingOn()
	local db = Settings()
	return db ~= nil and db.enabled ~= false
end
-- (A missing list reads as this one empty table: the look once a second makes nothing.)
local EMPTY = {}
local function List(t) return type(t) == "table" and t or EMPTY end

ns.WhenAddonLoads(ADDON, function()
	local row
	-- (Frame names it fades now, worked out again only as its settings or the
	-- pick change: name -> true.)
	local owned = {}
	local function Build()
		wipe(owned)
		local db = Settings()
		if not db or db.enabled == false then return end
		local alone = List(db.leaveAlone)
		local custom = {}
		for _, name in ipairs(List(db.custom)) do
			if type(name) == "string" then
				custom[name] = true
				if not alone["custom:" .. name] then owned[name] = true end
			end
		end
		for key, names in pairs(PARTS) do
			if not alone[key] then
				-- (A frame added on its own leaves its part: its custom row says.)
				for _, name in ipairs(names) do
					if not custom[name] then owned[name] = true end
				end
			end
		end
		-- (Frames other addons hand it: ForeverUI.elements, its public list.)
		local shared = rawget(_G, "ForeverUI")
		for _, each in ipairs(List(type(shared) == "table" and shared.elements)) do
			if type(each) == "table" and type(each.frames) == "table"
				and not (each.key and alone[each.key]) and not (each.extend and alone[each.extend]) then
				for _, name in ipairs(each.frames) do
					if type(name) == "string" then owned[name] = true end
				end
			end
		end
	end

	ns.AddFrameYield(function(frame)
		if not row or ns.ConflictPick(row) ~= "theirs" or not FadingOn() then return nil end
		local name = frame:GetName()
		return name and owned[name] and LABEL or nil
	end)

	-- Ours: its Don't fade ticked for its parts CineMode fades, kept in
	-- CinematicCharDB.fiTicked (its settings are the character's), so just
	-- those are unticked again.
	local function OursOn()
		return ns.db and ns.db.handleFrames and ns.PageOn("handleFrames") and true or false
	end
	local loadedAt = GetTime()
	local function SyncTicks()
		local db = Settings()
		if not db then return end
		local char = CinematicCharDB
		if type(char) ~= "table" then return end
		local want = ns.ConflictPick(row) == "ours" and OursOn()
		local ticked = char.fiTicked
		if want and not ticked then
			if type(db.leaveAlone) ~= "table" then db.leaveAlone = {} end
			ticked = {}
			local keys = {}
			for key in pairs(PARTS) do keys[#keys + 1] = key end
			-- (Frames added to it by name that CineMode fades now: the damage
			-- meter, your resources.)
			for _, name in ipairs(List(db.custom)) do
				local frame = type(name) == "string" and rawget(_G, name)
				if frame and ns.IsManagedFrame(frame) then keys[#keys + 1] = "custom:" .. name end
			end
			local n = 0
			for _, key in ipairs(keys) do
				if not db.leaveAlone[key] then
					db.leaveAlone[key] = true
					ticked[key] = true
					n = n + 1
				end
			end
			char.fiTicked = ticked
			ns.Log("support", ("%s: its Don't fade ticked for %d part(s) (Ours)"):format(LABEL, n))
			-- (It keeps fading a frame it had until a reload; not at login, before it had any.)
			if next(ticked) and GetTime() - loadedAt > 5 and ns.ReloadOrAsk then
				ns.ReloadOrAsk(ns.L["Forever Immersion stops fading the frames Cinematic fades at a reload."])
			end
		elseif not want and ticked then
			local n = 0
			if type(db.leaveAlone) == "table" then
				for key in pairs(ticked) do
					if db.leaveAlone[key] then db.leaveAlone[key] = nil n = n + 1 end
				end
			end
			char.fiTicked = nil
			ns.Log("support", ("%s: its Don't fade unticked again for %d part(s)"):format(LABEL, n))
		end
	end

	-- Its state as last seen: a change rebuilds the list and lets the frames
	-- go or picks them up (ns.frameYieldStamp). Looked at once a second: it
	-- sends no event for /fi toggle or Don't fade. Nothing made each look.
	local was = { alone = {}, custom = {} }
	local function Changed()
		local db = Settings()
		local enabled = db ~= nil and db.enabled ~= false
		local pick = ns.ConflictPick(row)
		local shared = rawget(_G, "ForeverUI")
		local revision = type(shared) == "table" and shared.revision or nil
		local changed = enabled ~= was.enabled or pick ~= was.pick or revision ~= was.revision
		was.enabled, was.pick, was.revision = enabled, pick, revision
		local alone = List(db and db.leaveAlone)
		for key in pairs(alone) do
			if not was.alone[key] then changed = true was.alone[key] = true end
		end
		for key in pairs(was.alone) do
			if not alone[key] then changed = true was.alone[key] = nil end
		end
		local custom = List(db and db.custom)
		if #custom ~= #was.custom then changed = true end
		for i = 1, math.max(#custom, #was.custom) do
			if was.custom[i] ~= custom[i] then changed = true was.custom[i] = custom[i] end
		end
		return changed
	end
	-- (The ticks a look after a change: the frames it gave back are picked up
	-- by then, so the ones it fades by name that CineMode fades too are known.)
	local function Look()
		if Changed() then
			Build()
			ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
		else
			SyncTicks()
		end
	end

	row = ns.AddConflict({ key = "fadeUI", addon = LABEL, label = "UI fading", group = "frames", noBoth = true,
		about = "Fading the action bars, minimap, chat, unit frames and the rest of the HUD: CineMode's Interface page, " ..
			"or Forever Immersion's own fading. Both on one frame, it flickers",
		theirs = FadingOn,
		ours = OursOn,
		tips = {
			theirs = "Forever Immersion fades the HUD, and CineMode leaves alone every frame it fades.",
			ours = "CineMode fades the HUD, and Forever Immersion's Don't fade is ticked for its parts (they come back " ..
				"to it when you pick Theirs). It takes at a reload.",
		},
		onPick = Look })
	Build()
	Look()
	C_Timer.NewTicker(1, Look)
end)

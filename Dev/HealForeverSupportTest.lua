-- HealForever's ready recipe (Tools/addon-kit/addons/HealForever.md) and
-- /cine debug healforever (dev copy only; ledger Tools/tests/healforever.md):
-- what the addon kit can't reach in Support/HealForever.lua.
--   solo    HealForever alone for the run (a Reload click each way)
--   found   its party and pet headers fade by the Party frames row
--   hide    that row hides them, they stay hidden, and come back
--   game    the game's party and raid frames, which it keeps at alpha 0
--           itself: hiding and showing our rows never brings them up
--   vision  Heal Vision's row is there, and its cells are its headers
-- Yours: two Reload clicks. Not covered: a raid, the focus group, extra
-- panels, the loose list (need people or a fight).
-- Into CinematicDB.healforeverSupportTestLog.
local _, ns = ...
local ADDON = "HealForever"
local HEADERS = { "HealForeverPartyHeaderhealer", "HealForeverPartyPetshealer" }
local GAME = { "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" }
-- Its settings that hide the game's frames: on, as it ships.
local WANT = { hideBlizzardParty = true, hideBlizzardRaid = true }

local function Settings()
	return ns.HealForeverSettings and ns.HealForeverSettings() or nil
end
local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function Settle(r, frame, want)
	local alpha
	for _ = 1, 40 do
		alpha = Plain(frame:GetAlpha())
		if alpha and math.abs(alpha - want) < 0.02 then return true, alpha end
		r:Sleep(0.1)
	end
	return false, alpha
end
local function Force(r, key, state)
	local force = ns.db.frameForce
	if not force then
		force = {}
		ns.db.frameForce = force
	end
	r:Keep("force:" .. key, force[key] == nil and "unset" or force[key])
	force[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end

-- (What they were is kept in our saved settings: it outlives the Reload click.)
local function GiveBack()
	local was, db = CinematicDB.healforeverSupportWas, Settings()
	if not (was and db) then return nil end
	for key, value in pairs(was) do
		if value == "unset" then db[key] = nil else db[key] = value end
	end
	CinematicDB.healforeverSupportWas = nil
	return "HealForever's settings (they take after a Reload)"
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its party frame of you up, the game's party and raid frames hidden by it",
	ready = function()
		local header, db = rawget(_G, HEADERS[1]), Settings()
		if type(header) ~= "table" or not db then return false, "its frames aren't made yet" end
		for key, value in pairs(WANT) do
			if (db[key] ~= false) ~= value then return false, "its setting " .. key .. " is off" end
		end
		if not ns.Flag(header:IsShown()) then return false, "its party frames aren't up (a raid, or its grid is off)" end
		return true
	end,
	make = function(r)
		local db = Settings()
		if not db then return r:Abort("HealForever's settings aren't there yet") end
		local changed
		for key, value in pairs(WANT) do
			if (db[key] ~= false) ~= value then
				if not CinematicDB.healforeverSupportWas then CinematicDB.healforeverSupportWas = {} end
				CinematicDB.healforeverSupportWas[key] = db[key] == nil and "unset" or db[key]
				db[key] = value
				changed = true
			end
		end
		-- (Its hide options only take on a Reload, it says so itself.)
		if changed then
			r:WaitFor("Reload, for HealForever's hide options", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end
	end,
	putBack = function()
		return GiveBack()
	end,
	guide = {
		"Leave your raid, if you're in one (a party is fine)",
		"Type /hf grids heal if its frames are down",
	},
})

local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("HealForever isn't loaded") return false end
	if not r:AddonReady(ADDON) then return false end
	return true
end

local function Found(r)
	if not Ready(r) then return end
	ns.BuildManagedList()
	for _, name in ipairs(HEADERS) do
		local frame = rawget(_G, name)
		local entry = type(frame) == "table" and Entry(frame)
		r:Verdict(entry and entry.group == "party", ("%s fades in party (%s)"):format(name,
			entry and tostring(entry.group) or type(frame) == "table" and "not faded" or "not made"))
	end
end

local function Hide(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight: the test can't read its frames") end
	-- (Pets only when there's a pet: its header is a state-driven one.)
	r:Shot("HealForever up", { before = 0.3 })
	Force(r, "party", "hide")
	local header = rawget(_G, HEADERS[1])
	local ok, alpha = Settle(r, header, 0)
	r:Verdict(ok, ("%s hidden by its row (%s)"):format(HEADERS[1], tostring(alpha)))
	r:Shot("HealForever hidden", { before = 0.3 })
	r:Sleep(3)
	alpha = Plain(header:GetAlpha())
	r:Verdict(alpha == 0, ("%s stayed hidden (%s)"):format(HEADERS[1], tostring(alpha)))
	Force(r, "party", "show")
	ok, alpha = Settle(r, header, 1)
	r:Verdict(ok, ("%s back up (%s)"):format(HEADERS[1], tostring(alpha)))
	Force(r, "party", nil)
end

-- It sets the game's frames to alpha 0 every 0.1 s. Ours must follow that,
-- not fight it: with the party row hidden and shown they read 0 throughout.
local function Game(r)
	if not Ready(r) then return end
	local db = Settings()
	Force(r, "party", "hide")
	Force(r, "raidplayers", "hide")
	r:Sleep(1.5)
	for _, name in ipairs(GAME) do
		local frame = rawget(_G, name)
		local alpha = type(frame) == "table" and Plain(frame:GetAlpha())
		if type(frame) == "table" and alpha then
			r:Verdict(alpha == 0 or (db and db.hideBlizzardParty == false), ("%s read %s while its row was hidden"):format(name, tostring(alpha)))
		end
	end
	Force(r, "party", "show")
	Force(r, "raidplayers", "show")
	r:Sleep(1.5)
	for _, name in ipairs(GAME) do
		local frame = rawget(_G, name)
		local alpha = type(frame) == "table" and Plain(frame:GetAlpha())
		if type(frame) == "table" and alpha then
			r:Verdict(alpha == 0 or (db and db.hideBlizzardParty == false), ("%s read %s with its row shown again (it keeps it hidden)"):format(name, tostring(alpha)))
		end
	end
	Force(r, "party", nil)
	Force(r, "raidplayers", nil)
end

local function Vision(r)
	if not Ready(r) then return end
	local row
	for _, each in ipairs(ns.CONFLICTS) do
		if each.addon == ADDON and each.key == "healVisionFrames" then row = each end
	end
	r:Verdict(row ~= nil, "Heal Vision's row for HealForever is listed")
	if not row then return end
	r:Log("its pick: " .. tostring(ns.ConflictPick(row)))
end

ns.TestKit.Define({
	name = "healforever",
	key = "healforeverSupportTest",
	title = "HealForever support",
	about = "its headers fade with the Party frames row, and the game's frames it hides stay hidden",
	needs = "Not in a raid",
	gamepad = false,
	settings = { "mouseover", "mouseoverHold", "hoverGroups", "extraFrames" },
	files = { "Support/HealForever.lua", "Dev/HealForeverSupportTest.lua" },
	context = function() return "HealForever loaded " .. tostring(ns.AddonUp(ADDON)) end,
	putBack = function(extra)
		local said = {}
		local force = ns.db.frameForce
		for key, value in pairs(extra) do
			local row = type(key) == "string" and key:match("^force:(.+)")
			if row and force then
				if value == "unset" then force[row] = nil else force[row] = value end
				if ns.db.frameForceAt then ns.db.frameForceAt[row] = nil end
				said[1] = "its rows"
			end
		end
		ns.BumpSettings()
		ns.BuildManagedList()
		ns.RefreshFrameForce()
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "solo", title = "HealForever alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("HealForever isn't installed on this client") end
			CinematicDB.healforeverSupportSolo = true
			r:WaitFor("Reload, for HealForever alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "found", title = "each header on its row", handsOff = true, run = Found },
		{ key = "hide", title = "hidden by its row, and back", handsOff = true, seconds = 30, run = Hide },
		{ key = "game", title = "the game's frames stay hidden", handsOff = true, seconds = 30, run = Game },
		{ key = "vision", title = "Heal Vision's row", handsOff = true, run = Vision },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.healforeverSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.healforeverSupportSolo = nil
			GiveBack()
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})

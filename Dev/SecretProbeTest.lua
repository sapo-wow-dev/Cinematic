-- /cine debug secretprobe: the ONE in-game run Tools/secret-guard-review.md asked for
-- (Group C and its NOT KNOWN list; the user said yes 2026-12-16). A probe: it
-- changes no setting of Cinematic's player-facing behavior (CineMode and the
-- plate setup are the kit's, put back) and fixes nothing. In a dungeon and in a
-- battleground (steps 1 and 3 for the dungeon, 2 and 3 for the battleground, or all) it counts, per place,
-- and tells what the game gave:
--   Q1 events    issecretvalue of the unit argument of NAME_PLATE_UNIT_ADDED/REMOVED (and the FORBIDDEN_
--                pair: friendly plates in a dungeon), UNIT_FACTION, UNIT_THREAT_SITUATION_UPDATE,
--                UNIT_TARGET, UNIT_HEALTH, UNIT_INVENTORY_CHANGED, UNIT_PET, UNIT_LEVEL, UNIT_AURA; split
--                into player / nameplate / other tokens, and in a fight. Decides the Group B premise
--                (which events send a secret unit) and the RegisterUnitEvent("player") swaps.
--   Q2 casts     castGUID, spellID (and SENT's target) of the player's UNIT_SPELLCAST_* events, plain or
--                secret, in and out of a fight. Decides Frames.lua 6907-6982 and QuestMobs.lua 705/717.
--   Q3 tooltips  every GameTooltip Show: its line texts and colors plain or secret, by what is under the
--                mouse (friendly player, friendly NPC, enemy, chat tab, none). Decides the Chat.lua
--                DropTabHint guard's reach (friendly plate and tab tooltips).
--   Q4 bubbles   each chat bubble: top, text, text left, first point plain or secret, next to Readable(top)
--                as Bubbles.lua asks it. Decides K1/K2 (UI/Bubbles.lua 657-664, 746-754).
--   Q5 loot      C_LootHistory names (rollInfos playerName, winner) plain or secret, usable as a table key.
--                Decides RollWindow.lua 457, 846, 853, 903, 980.
--   Q6 names     UnitName / UnitGUID of the plates' units, friend and enemy, in and out of a fight
--                (a source of secret strings for the battery, and a fact on its own).
--   Q7 battery   one secret string (from any of the above) put through == ~= nil, :find, #, .., a table key
--                read and write, format, tostring, GetNamePlateForUnit, UnitExists..., each in a pcall:
--                which ones error. Decides whether the event unit guards are needed and whether
--                GetNamePlateForUnit(secret) is safe.
--   Q8 cvars     every SetCVar of the restore paths' CVars (a hook reads each back), and one write of
--                each CVar's OWN value (no change) out of a fight and in one: ok, returned, read-back
--                the same, ADDON_ACTION_BLOCKED. Decides CombatSoundRules 112-125, RangeLooks 2913,
--                Camera 646, ShoulderCam 5976.
-- Nothing to do but be in the place and play: fight, cast, hover friendly players and NPCs, /say once if
-- you like. Each place ends by itself after 2:30 once you have fought and cast, or at "Done here".
-- Every answer is a "Q<n>" line at the end of each place, and the battery's at the very end. Into
-- CinematicDB.secretProbeLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Secret(value) return issecretvalue and issecretvalue(value) and true or false end

-- Events with a unit argument, asked of every unit (what the guarded handlers listen to).
local UNIT_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "FORBIDDEN_NAME_PLATE_UNIT_ADDED",
	"FORBIDDEN_NAME_PLATE_UNIT_REMOVED", "UNIT_FACTION", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_TARGET", "UNIT_HEALTH",
	"UNIT_INVENTORY_CHANGED", "UNIT_PET", "UNIT_LEVEL", "UNIT_AURA", "UNIT_DISPLAYPOWER",
	-- (CVAR_UPDATE: its first argument is the CVar NAME, not a unit; counted the same way: secret or plain. Run 4, 2026-12-16.)
	"CVAR_UPDATE" }
-- The player's casts, as Frames.lua's watcher registers them (RegisterUnitEvent "player").
local CAST_EVENTS = { "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED",
	"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_FAILED" }
local LOOT_EVENTS = { "START_LOOT_ROLL", "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER" }
-- The CVars the restore paths write back: CombatSoundRules, RangeLooks.RangeLeanOff, Camera's fishing
-- volumes, ShoulderCam.GiveBackForLogout.
local CVARS = { "Sound_AmbienceVolume", "test_cameraTargetFocusEnemyEnable", "test_cameraTargetFocusEnemyStrengthYaw",
	"test_cameraTargetFocusEnemyStrengthPitch", "Sound_MasterVolume", "Sound_SFXVolume", "Sound_EnableSoundWhenGameIsInBG",
	"CameraKeepCharacterCentered", "CameraReduceUnexpectedMovement" }
local CVAR_SET = {}
for _, name in ipairs(CVARS) do CVAR_SET[name] = true end
-- CineMode's own off switches: any of them true would keep CineMode off in the place (put back by the kit).
local OFF_KEYS = { "offInDungeons", "offInRaids", "offInBGs", "offInParty", "offInRaidGroup" }

local active, place, runRef, secretStr, secretSrc, ownWrite, cineWas
local hooked, frame, ticker
local data = {}

local function Log(text) if runRef then runRef:Log(text) end end

local function Data(p)
	local d = data[p]
	if not d then
		d = { ev = {}, tip = {}, nm = {}, cv = {}, blocked = {}, bub = { seen = 0, topPlain = 0, topSecret = 0, textPlain = 0,
			textSecret = 0, leftPlain = 0, leftSecret = 0, pointPlain = 0, pointSecret = 0, topPlainTextSecret = 0,
			topPlainLeftSecret = 0, topPlainPointSecret = 0, topSecretTextPlain = 0 },
			loot = { sweeps = 0, rolls = 0, plain = 0, secret = 0, nilName = 0, keyOk = 0, keyErr = 0, errs = 0 },
			casts = 0, fightSeen = false, errs = 0,
			-- (Run 4: the unit token READ OFF the plate (plate.namePlateUnitToken, plate.UnitFrame.unit): secret or plain)
			tok = { n = 0, frameSecret = 0, framePlain = 0, frameNil = 0, ufSecret = 0, ufPlain = 0, ufNil = 0 } }
		data[p] = d
	end
	return d
end

local function Remember(value, source)
	if not secretStr and Secret(value) then
		secretStr, secretSrc = value, source
		Log("a secret string captured from " .. source)
	end
end

-- Events ----------------------------------------------------------------------
local function Row(d, event)
	local row = d.ev[event]
	if not row then
		row = { n = 0, secret = 0, secretFight = 0, player = 0, plate = 0, other = 0, nilUnit = 0, nonString = 0,
			cgSecret = 0, cgPlain = 0, spSecret = 0, spPlain = 0, tgSecret = 0, tgPlain = 0, cgSecretFight = 0 }
		d.ev[event] = row
	end
	return row
end

local function OnEvent(_, event, unit, a, b, c)
	if not (active and place) then return end
	local d = data[place]
	if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		-- (unit = the addon, a = the function)
		local key = event .. " " .. (Secret(unit) and "?" or tostring(unit)) .. " " .. (Secret(a) and "?" or tostring(a))
		d.blocked[key] = (d.blocked[key] or 0) + 1
		if d.blocked[key] == 1 then Log("BLOCKED seen: " .. key .. (InCombatLockdown() and " (in a fight)" or "")) end
		return
	end
	if event == "START_LOOT_ROLL" or event == "LOOT_HISTORY_UPDATE_DROP" or event == "LOOT_HISTORY_UPDATE_ENCOUNTER" then
		d.lootEvents = (d.lootEvents or 0) + 1
		d.lootDue = true
		return
	end
	local row = Row(d, event)
	local fight = InCombatLockdown()
	row.n = row.n + 1
	if Secret(unit) then
		row.secret = row.secret + 1
		if fight then row.secretFight = row.secretFight + 1 end
		Remember(unit, "the unit argument of " .. event)
		if not row.said then
			row.said = true
			Log(("%s: a SECRET unit argument (%s)"):format(event, fight and "in a fight" or "out of a fight"))
		end
	elseif event == "CVAR_UPDATE" then
		row.other = row.other + 1 -- (a CVar NAME, plain: not sorted as a unit token)
	elseif type(unit) ~= "string" then
		if unit == nil then row.nilUnit = row.nilUnit + 1 else row.nonString = row.nonString + 1 end
	elseif unit == "player" then
		row.player = row.player + 1
	elseif unit:find("^nameplate") then
		row.plate = row.plate + 1
	else
		row.other = row.other + 1
	end
	if event:find("^UNIT_SPELLCAST_") then
		-- UNIT_SPELLCAST_SENT (unit, target, castGUID, spellID); the rest (unit, castGUID, spellID).
		local guid, spell
		if event == "UNIT_SPELLCAST_SENT" then
			guid, spell = b, c
			if Secret(a) then
				row.tgSecret = row.tgSecret + 1
				Remember(a, "the target of UNIT_SPELLCAST_SENT")
			else
				row.tgPlain = row.tgPlain + 1
			end
		else
			guid, spell = a, b
		end
		if Secret(guid) then
			row.cgSecret = row.cgSecret + 1
			if fight then row.cgSecretFight = row.cgSecretFight + 1 end
			Remember(guid, "castGUID of " .. event)
		else
			row.cgPlain = row.cgPlain + 1
		end
		if Secret(spell) then row.spSecret = row.spSecret + 1 else row.spPlain = row.spPlain + 1 end
		if event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
			d.casts = d.casts + 1
		end
		if not row.saidGuid then
			row.saidGuid = true
			Log(("%s: castGUID %s (type %s), spellID %s, in a fight: %s"):format(event, Secret(guid) and "SECRET" or "plain",
				type(guid), Secret(spell) and "SECRET" or "plain", tostring(fight)))
		end
	end
end

-- Tooltips ----------------------------------------------------------------------
-- Tooltips over a friendly player or NPC that a nameplate owned (the plate hovered, not the model).
local function FriendlyPlateTips(d)
	local n = 0
	for _, kind in ipairs({ "friendlyPlayer", "friendlyNPC" }) do
		if d.tip[kind] then n = n + d.tip[kind].plateOwner end
	end
	return n
end

local function Flag(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok or Secret(value) then return nil end
	return value and true or false
end

-- What is under the mouse, by a name for the tally.
local function TipKind()
	local owner = GameTooltip:GetOwner()
	local name
	if owner and owner.GetName then
		local ok, got = pcall(owner.GetName, owner)
		if ok and type(got) == "string" and not Secret(got) then name = got end
	end
	if name and name:find("^ChatFrame%d+Tab$") then return "chatTab", name end
	local exists = Flag(UnitExists, "mouseover")
	if exists == nil then return "unitFlagsSecret", name end
	if not exists then return "noMouseover", name end
	local friend, player = Flag(UnitIsFriend, "player", "mouseover"), Flag(UnitIsPlayer, "mouseover")
	if friend == nil or player == nil then return "unitFlagsSecret", name end
	if not friend then return player and "enemyPlayer" or "enemyNPC", name end
	return player and "friendlyPlayer" or "friendlyNPC", name
end

local function TipShow()
	if not (active and place) then return end
	local d = data[place]
	local ok, err = pcall(function()
		local kind, ownerName = TipKind()
		local row = d.tip[kind]
		if not row then
			row = { shows = 0, lines = 0, secretLines = 0, plainLines = 0, nilLines = 0, secretColor = 0, plateOwner = 0 }
			d.tip[kind] = row
		end
		row.shows = row.shows + 1
		local owner = GameTooltip:GetOwner()
		if owner and owner.UnitFrame then row.plateOwner = row.plateOwner + 1 end
		local secretHere, plainHere = 0, 0
		for i = 1, GameTooltip:NumLines() do
			local fs = _G["GameTooltipTextLeft" .. i]
			local text = fs and fs:GetText()
			row.lines = row.lines + 1
			if Secret(text) then
				row.secretLines = row.secretLines + 1
				secretHere = secretHere + 1
				Remember(text, "a tooltip line (" .. kind .. ")")
			elseif text == nil then
				row.nilLines = row.nilLines + 1
			else
				row.plainLines = row.plainLines + 1
				plainHere = plainHere + 1
			end
			if fs and fs.GetTextColor then
				local red = fs:GetTextColor()
				if Secret(red) then row.secretColor = row.secretColor + 1 end
			end
		end
		if row.shows <= 2 then
			Log(("tooltip over %s #%d: owner %s, plate owner %s, %d lines: %d plain, %d SECRET"):format(kind, row.shows,
				tostring(ownerName), tostring(owner and owner.UnitFrame ~= nil), GameTooltip:NumLines(), plainHere, secretHere))
		end
	end)
	if not ok then
		d.errs = d.errs + 1
		if d.errs <= 3 then Log("tooltip sampler error: " .. tostring(err)) end
	end
end

-- Bubbles -----------------------------------------------------------------------
local function SampleBubbles(d)
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then return end
	local ok, list = pcall(C_ChatBubbles.GetAllChatBubbles, false)
	if not ok or type(list) ~= "table" then return end
	local b = d.bub
	for _, bubble in ipairs(list) do
		local okc, inside = pcall(bubble.GetChildren, bubble)
		if okc and inside then
			b.seen = b.seen + 1
			local okt, top = pcall(inside.GetTop, inside)
			local topPlain = okt and type(top) == "number" and not Secret(top)
			if topPlain then b.topPlain = b.topPlain + 1 else b.topSecret = b.topSecret + 1 end
			-- (the text: the first FontString of the inside frame, as Bubbles.lua finds it)
			local text
			local okr, regions = pcall(function() return { inside:GetRegions() } end)
			if okr then
				for _, region in ipairs(regions) do
					if region.GetObjectType and region:GetObjectType() == "FontString" then text = region break end
				end
			end
			local textPlain, leftPlain
			if text then
				local okg, said = pcall(text.GetText, text)
				textPlain = okg and not Secret(said)
				if textPlain then
					b.textPlain = b.textPlain + 1
				else
					b.textSecret = b.textSecret + 1
					Remember(said, "a bubble's text")
				end
				local okl, left = pcall(text.GetLeft, text)
				leftPlain = okl and type(left) == "number" and not Secret(left)
				if leftPlain then b.leftPlain = b.leftPlain + 1 else b.leftSecret = b.leftSecret + 1 end
			end
			local okp, _, _, _, x, y = pcall(inside.GetPoint, inside, 1)
			local pointPlain = okp and type(x) == "number" and type(y) == "number" and not Secret(x) and not Secret(y)
			if pointPlain then b.pointPlain = b.pointPlain + 1 else b.pointSecret = b.pointSecret + 1 end
			if topPlain and text and not textPlain then b.topPlainTextSecret = b.topPlainTextSecret + 1 end
			if topPlain and text and not leftPlain then b.topPlainLeftSecret = b.topPlainLeftSecret + 1 end
			if topPlain and not pointPlain then b.topPlainPointSecret = b.topPlainPointSecret + 1 end
			if not topPlain and textPlain then b.topSecretTextPlain = b.topSecretTextPlain + 1 end
			if b.seen == 1 or b.seen == 20 then
				Log(("bubble #%d: top %s, text %s, text left %s, point %s (top plain is Bubbles.lua's Readable(top))"):format(b.seen,
					topPlain and "plain" or "SECRET", text and (textPlain and "plain" or "SECRET") or "none",
					text and (leftPlain and "plain" or "SECRET") or "none", pointPlain and "plain" or "SECRET"))
			end
		end
	end
end

-- Plate names -------------------------------------------------------------------
local function SampleNames(d)
	local fight = InCombatLockdown()
	local plates = C_NamePlate.GetNamePlates() or {}
	for i = 1, math.min(#plates, 8) do
		local tok = d.tok
		tok.n = tok.n + 1
		local okf, frameUnit = pcall(function() return plates[i].namePlateUnitToken end)
		if not okf or frameUnit == nil then tok.frameNil = tok.frameNil + 1
		elseif Secret(frameUnit) then tok.frameSecret = tok.frameSecret + 1
		else tok.framePlain = tok.framePlain + 1 end
		local oku, ufUnit = pcall(function() return plates[i].UnitFrame and plates[i].UnitFrame.unit end)
		if not oku or ufUnit == nil then tok.ufNil = tok.ufNil + 1
		elseif Secret(ufUnit) then tok.ufSecret = tok.ufSecret + 1
		else tok.ufPlain = tok.ufPlain + 1 end
		local unit = Steps.UnitOf(plates[i])
		if unit then
			local attack = Flag(UnitCanAttack, "player", unit)
			local kind = attack == nil and "unknown" or (attack and "enemy" or "friend")
			local row = d.nm[kind]
			if not row then
				row = { nameSecret = 0, namePlain = 0, nameSecretFight = 0, guidSecret = 0, guidPlain = 0, guidSecretFight = 0, errs = 0 }
				d.nm[kind] = row
			end
			local okn, name = pcall(UnitName, unit)
			if not okn then
				row.errs = row.errs + 1
			elseif Secret(name) then
				row.nameSecret = row.nameSecret + 1
				if fight then row.nameSecretFight = row.nameSecretFight + 1 end
				Remember(name, "a " .. kind .. " plate's UnitName")
			else
				row.namePlain = row.namePlain + 1
			end
			local okg, guid = pcall(UnitGUID, unit)
			if not okg then
				row.errs = row.errs + 1
			elseif Secret(guid) then
				row.guidSecret = row.guidSecret + 1
				if fight then row.guidSecretFight = row.guidSecretFight + 1 end
				Remember(guid, "a " .. kind .. " plate's UnitGUID")
			else
				row.guidPlain = row.guidPlain + 1
			end
		end
	end
end

-- Loot names --------------------------------------------------------------------
local function CountName(l, name)
	if Secret(name) then
		l.secret = l.secret + 1
		Remember(name, "a loot history name")
	elseif name == nil then
		l.nilName = l.nilName + 1
	else
		l.plain = l.plain + 1
	end
	-- (as RollWindow uses it: a table key, and tostring)
	local ok = pcall(function()
		local keys = {}
		keys[name or "?"] = 0
		return keys[name or "?"], tostring(name)
	end)
	if ok then l.keyOk = l.keyOk + 1 else l.keyErr = l.keyErr + 1 end
end

local function LootSweep(d, why)
	local H = C_LootHistory
	if not (H and H.GetAllEncounterInfos and H.GetSortedDropsForEncounter and H.GetSortedInfoForDrop) then return end
	local l = d.loot
	l.sweeps = l.sweeps + 1
	local before = l.rolls
	local ok, err = pcall(function()
		for _, enc in ipairs(H.GetAllEncounterInfos() or {}) do
			local id = enc.encounterID
			for _, drop in ipairs(H.GetSortedDropsForEncounter(id) or {}) do
				local info = H.GetSortedInfoForDrop(id, drop.lootListID or drop.lootListKey)
				if info then
					for _, roll in ipairs(info.rollInfos or {}) do
						l.rolls = l.rolls + 1
						CountName(l, roll.playerName)
					end
					if info.winner then
						l.rolls = l.rolls + 1
						CountName(l, info.winner.playerName)
					end
				end
			end
		end
	end)
	if not ok then
		l.errs = l.errs + 1
		if l.errs <= 2 then Log("loot sweep error: " .. tostring(err)) end
	end
	if l.sweeps <= 3 or l.rolls ~= before then
		Log(("loot sweep (%s): %d names so far, %d plain, %d SECRET, %d nil; as a key ok %d, error %d"):format(why,
			l.rolls, l.plain, l.secret, l.nilName, l.keyOk, l.keyErr))
	end
end

-- CVars -------------------------------------------------------------------------
local function SameValue(a, b)
	if a == b then return true end
	local x, y = tonumber(a), tonumber(b)
	return x ~= nil and y ~= nil and math.abs(x - y) < 0.005
end

local function CvarRow(d, name)
	local row = d.cv[name]
	if not row then
		row = { writes = 0, changed = 0, own = 0, ownSame = 0, ownReturned = "-", ownRefused = 0, ownFight = 0,
			ownFightSame = 0, ownFightRefused = 0 }
		d.cv[name] = row
	end
	return row
end

-- Everyone's writes of those CVars (the addon's among them), read back right after.
local function SetCVarHook(name, value)
	if not (active and place) or ownWrite or type(name) ~= "string" or not CVAR_SET[name] then return end
	local row = CvarRow(data[place], name)
	row.writes = row.writes + 1
	local now = GetCVar(name)
	if not SameValue(now, value) then
		row.changed = row.changed + 1
		if row.changed <= 3 then
			Log(("SetCVar %s %s: read back %s (differs), %s"):format(name, tostring(value), tostring(now),
				InCombatLockdown() and "in a fight" or "out of a fight"))
		end
	end
end

-- One write of each CVar's own value (nothing changes), in this state.
local function CvarBattery(d, state)
	for _, name in ipairs(CVARS) do
		local before = GetCVar(name)
		local row = CvarRow(d, name)
		if before == nil then
			Log(("cvar %s: not on this client (GetCVar nil)"):format(name))
		else
			ownWrite = true
			local ok, returned = pcall(SetCVar, name, before)
			ownWrite = false
			local after = GetCVar(name)
			local same = SameValue(after, before)
			row.ownReturned = tostring(returned)
			if state == "fight" then
				row.ownFight = row.ownFight + 1
				if same then row.ownFightSame = row.ownFightSame + 1 end
				if not (ok and same) then row.ownFightRefused = row.ownFightRefused + 1 end
			else
				row.own = row.own + 1
				if same then row.ownSame = row.ownSame + 1 end
				if not (ok and same) then row.ownRefused = row.ownRefused + 1 end
			end
			Log(("own-value write %s = %s (%s): pcall ok %s, returned %s, read back %s%s"):format(name, tostring(before),
				state, tostring(ok), tostring(returned), tostring(after), same and "" or " DIFFERENT"))
		end
	end
end

-- The sampler, twice a second ----------------------------------------------------
local tick = 0
local function Sample()
	if not (active and place) then return end
	local d = data[place]
	tick = tick + 1
	local fight = InCombatLockdown()
	if fight then d.fightSeen = true end
	local ok, err = pcall(function()
		SampleBubbles(d)
		if tick % 2 == 0 then SampleNames(d) end
		if d.lootDue and tick % 2 == 0 then
			d.lootDue = nil
			LootSweep(d, "event")
		end
		if fight and not d.cvFight then
			d.cvFight = true
			CvarBattery(d, "fight")
		elseif not fight and not d.cvOut then
			d.cvOut = true
			CvarBattery(d, "out")
		end
	end)
	if not ok then
		d.errs = d.errs + 1
		if d.errs <= 3 then Log("sampler error: " .. tostring(err)) end
	end
end

local function Install(r)
	runRef = r
	active = true
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", OnEvent)
	end
	for _, event in ipairs(UNIT_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
	for _, event in ipairs(CAST_EVENTS) do pcall(frame.RegisterUnitEvent, frame, event, "player") end
	for _, event in ipairs(LOOT_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
	pcall(frame.RegisterEvent, frame, "ADDON_ACTION_BLOCKED")
	pcall(frame.RegisterEvent, frame, "ADDON_ACTION_FORBIDDEN")
	if not hooked then
		hooked = true
		hooksecurefunc(GameTooltip, "Show", TipShow)
		hooksecurefunc("SetCVar", SetCVarHook)
	end
	if not ticker then ticker = C_Timer.NewTicker(0.5, Sample) end
end

local function Off()
	active = false
	if frame then frame:UnregisterAllEvents() end
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

-- The answers --------------------------------------------------------------------
local function Report(r, p)
	local d = data[p]
	r:Log(("=== %s: answers ==="):format(p))
	-- Q1 unit arguments
	local events = {}
	for event in pairs(d.ev) do
		if not event:find("^UNIT_SPELLCAST_") then events[#events + 1] = event end
	end
	table.sort(events)
	local anyEvents = 0
	for _, event in ipairs(events) do
		local row = d.ev[event]
		anyEvents = anyEvents + row.n
		r:Log(("Q1 unit arg %s: %d events, SECRET %d (%d in a fight); plain: player %d, nameplate %d, other %d; nil %d, not a string %d"):format(
			event, row.n, row.secret, row.secretFight, row.player, row.plate, row.other, row.nilUnit, row.nonString))
	end
	for _, event in ipairs(UNIT_EVENTS) do
		if not d.ev[event] then r:Log(("Q1 unit arg %s: no event came in this place"):format(event)) end
	end
	-- Q9 the unit token read off the plates
	local tk = d.tok
	if tk.n == 0 then
		r:Log("Q9 plate token fields: NOT ANSWERED, no plate was sampled in this place")
	else
		r:Log(("Q9 plate token fields over %d plate samples: plate.namePlateUnitToken plain %d / SECRET %d / nil %d; plate.UnitFrame.unit plain %d / SECRET %d / nil %d"):format(
			tk.n, tk.framePlain, tk.frameSecret, tk.frameNil, tk.ufPlain, tk.ufSecret, tk.ufNil))
	end
	for _, event in ipairs({ "UNIT_DISPLAYPOWER", "UNIT_FACTION", "UNIT_PET", "CVAR_UPDATE" }) do
		if not d.ev[event] then r:Log(("Q10 %s: NOT ANSWERED, none came in this place (shapeshift for DISPLAYPOWER, change the PvP flag for FACTION, summon or dismiss a pet for PET)"):format(event)) end
	end
	-- Q2 casts
	local casts = 0
	for _, event in ipairs(CAST_EVENTS) do
		local row = d.ev[event]
		if row then
			casts = casts + row.n
			r:Log(("Q2 %s: %d events, castGUID plain %d / SECRET %d (%d in a fight), spellID plain %d / SECRET %d%s"):format(event,
				row.n, row.cgPlain, row.cgSecret, row.cgSecretFight, row.spPlain, row.spSecret,
				event == "UNIT_SPELLCAST_SENT" and (", target plain %d / SECRET %d"):format(row.tgPlain, row.tgSecret) or ""))
		end
	end
	if casts == 0 then r:Log("Q2 casts: NOT ANSWERED, no cast of yours in this place") end
	-- Q3 tooltips
	local kinds = {}
	for kind in pairs(d.tip) do kinds[#kinds + 1] = kind end
	table.sort(kinds)
	for _, kind in ipairs(kinds) do
		local row = d.tip[kind]
		r:Log(("Q3 tooltip over %s: %d shown (%d on a plate), %d lines: plain %d, SECRET %d, nil %d; secret color reads %d"):format(
			kind, row.shows, row.plateOwner, row.lines, row.plainLines, row.secretLines, row.nilLines, row.secretColor))
	end
	if not (d.tip.friendlyPlayer or d.tip.friendlyNPC) then
		r:Log("Q3 friendly plate tooltip: NOT ANSWERED, no tooltip over a friendly player or NPC in this place")
	elseif FriendlyPlateTips(d) == 0 then
		r:Log("Q3 friendly plate tooltip: NOT ANSWERED, friendly tooltips came, none owned by a nameplate")
	end
	if not d.tip.chatTab then r:Log("Q3 chat tab tooltip: not seen in this place") end
	-- Q4 bubbles
	local b = d.bub
	if b.seen == 0 then
		r:Log("Q4 bubbles: NOT ANSWERED, no chat bubble in this place")
	else
		r:Log(("Q4 bubbles: %d seen; top plain %d / secret %d; text plain %d / SECRET %d; text left plain %d / SECRET %d; first point plain %d / SECRET %d"):format(
			b.seen, b.topPlain, b.topSecret, b.textPlain, b.textSecret, b.leftPlain, b.leftSecret, b.pointPlain, b.pointSecret))
		r:Log(("Q4 bubbles, the Readable(top) question: top readable AND text secret %d, AND text left secret %d, AND point secret %d; top secret but text plain %d"):format(
			b.topPlainTextSecret, b.topPlainLeftSecret, b.topPlainPointSecret, b.topSecretTextPlain))
	end
	-- Q5 loot
	local l = d.loot
	if l.rolls == 0 then
		r:Log(("Q5 loot names: NOT ANSWERED, no roll in the loot history (%d sweeps, %d loot events, %d errors)"):format(
			l.sweeps, d.lootEvents or 0, l.errs))
	else
		r:Log(("Q5 loot names: %d names (%d sweeps, %d loot events): plain %d, SECRET %d, nil %d; as a table key ok %d, error %d"):format(
			l.rolls, l.sweeps, d.lootEvents or 0, l.plain, l.secret, l.nilName, l.keyOk, l.keyErr))
	end
	-- Q6 names
	for _, kind in ipairs({ "friend", "enemy", "unknown" }) do
		local row = d.nm[kind]
		if row then
			r:Log(("Q6 plate %s: UnitName plain %d / SECRET %d (%d in a fight); UnitGUID plain %d / SECRET %d (%d in a fight); errors %d"):format(
				kind, row.namePlain, row.nameSecret, row.nameSecretFight, row.guidPlain, row.guidSecret, row.guidSecretFight, row.errs))
		end
	end
	-- Q8 cvars
	for _, name in ipairs(CVARS) do
		local row = d.cv[name]
		if row then
			r:Log(("Q8 %s: writes seen %d (read back differing %d); own value out of a fight: %d same of %d, refused %d; in a fight: %d same of %d, refused %d; last return %s"):format(
				name, row.writes, row.changed, row.ownSame, row.own, row.ownRefused, row.ownFightSame, row.ownFight,
				row.ownFightRefused, row.ownReturned))
		end
	end
	if not d.cvFight then r:Log("Q8 cvars in a fight: NOT ANSWERED, no fight in this place") end
	for key, n in pairs(d.blocked) do r:Log(("BLOCKED in this place: %s x%d"):format(key, n)) end
	r:Verdict(anyEvents > 0 and d.errs == 0, ("%s: unit events arrived (%d) and the probe's own code had %d errors"):format(
		p, anyEvents, d.errs))
end

-- One place -----------------------------------------------------------------------
local MIN_SECONDS = 150

local function Watch(r, kind)
	local d = Data(kind)
	for _, key in ipairs(OFF_KEYS) do
		if ns.db[key] then r:Set(key, false) end
	end
	if cineWas == nil then cineWas = ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
	if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
	if not InCombatLockdown() then
		r:PlateSetup("crowd")
	else
		r:Log("plate setup: in a fight at the start, plate settings left as they are")
	end
	place = nil
	Install(r)
	d.began = GetTime()
	place = kind
	r:Log(("%s: collecting. instance type %s, CineMode %s, chatBubbles %s, nameplateShowEnemies %s, nameplateShowFriends %s"):format(
		kind, tostring(select(2, IsInInstance())), tostring(ns.IsCineModeOn()), tostring(GetCVar("chatBubbles")),
		tostring(GetCVar("nameplateShowEnemies")), tostring(GetCVar("nameplateShowFriends"))))
	pcall(LootSweep, d, "start")
	-- (Run 4: which features were ON, so a clean result says what it covered)
	local function On(label, fn, ...)
		local ok, value = pcall(fn, ...)
		return ("%s %s"):format(label, ok and tostring(value) or "?")
	end
	r:Log("Q11 features on: " .. table.concat({
		"fadeInOnHostileCast " .. tostring(ns.db.fadeInOnHostileCast),
		ns.CardOn and On("rare card", ns.CardOn, "rare") or "rare card ?",
		ns.PlateLooksOn and On("plate row looks", ns.PlateLooksOn) or "plate row looks ?",
		ns.HealVisionPlatesOn and On("heal vision plates", ns.HealVisionPlatesOn) or "heal vision plates (no query)",
	}, "; "))
	local function Missing()
		local list = {}
		if not d.fightSeen then list[#list + 1] = "a fight" end
		if d.casts == 0 then list[#list + 1] = "a cast of yours" end
		if not (d.tip.friendlyPlayer or d.tip.friendlyNPC) then list[#list + 1] = "the mouse over a friendly player or NPC"
			elseif FriendlyPlateTips(d) == 0 then list[#list + 1] = "the mouse over a friendly NAMEPLATE (its bar, not the model)" end
		if not d.tip.chatTab then list[#list + 1] = "the mouse over a chat tab" end
		if kind ~= "bg" then -- (no /say and no group roll in a battleground: not asked there)
			if d.loot.rolls == 0 then list[#list + 1] = "a loot roll" end
			if d.bub.seen == 0 then list[#list + 1] = "a chat bubble" end
		end
		return #list > 0 and table.concat(list, ", ") or "everything seen"
	end
	local function Enough()
		return GetTime() - d.began >= MIN_SECONDS and d.fightSeen and d.casts > 0
	end
	local live = C_Timer.NewTicker(1, function()
		if ns.TestKit.Running() ~= r or r.stopped then return end
		r:Sub(("%d s in. Still unseen: %s. Ends by itself after %d s once you fought and cast."):format(
			math.floor(GetTime() - d.began), Missing(), MIN_SECONDS))
	end)
	local ask
	if kind == "bg" then
		-- (A battleground gives fights, casts, friendly plates, shapeshifts and the PvP flag: no /say, no loot roll, no group needed.
		-- UNIT_PET can't fire for a druid, there is no pet to summon.)
		ask = "In this battleground: fight, cast, move about, hold the mouse a few seconds on a friendly nameplate (the bar over a teammate, not the model) and on a chat window tab, shapeshift twice if you can (a druid), toggle your PvP flag once if the class allows. A druid has no pet, so UNIT_PET will not fire: that is expected. The line under it lists what is still unseen. Nothing is changed."
	else
		ask = "In this dungeon: fight, cast, move about, hold the mouse a few seconds on a friendly nameplate (the bar over a party member or NPC) and on a chat window tab, /say once (a talking NPC works too), shapeshift once if you can (a druid), toggle your PvP flag once if you like, roll on loot if any drops. The line under it lists what is still unseen. Nothing is changed."
	end
	r:WaitFor(ask, { check = Enough, buttons = { "Done here" } })
	live:Cancel()
	pcall(LootSweep, d, "end")
	r:Log(("%s: collected for %d s; still unseen at the end: %s"):format(kind, math.floor(GetTime() - d.began), Missing()))
	Report(r, kind)
	place = nil
end

-- The battery: one secret string through every operation ----------------------------
local function Battery(r)
	r:Log("=== battery: a secret string through the operations ===")
	if not secretStr then
		r:Log("Q7 battery: NOT ANSWERED, no secret string came from any source (event unit args, casts, tooltips, bubbles, plate names, loot names)")
		return
	end
	local s = secretStr
	r:Log("Q7 the secret string came from " .. tostring(secretSrc))
	local t = {}
	local plate = C_NamePlate.GetNamePlateForUnit
	local steps = {
		{ "s == \"player\"", function() return s == "player" end },
		{ "s ~= \"player\"", function() return s ~= "player" end },
		{ "s == nil", function() return s == nil end },
		{ "s ~= nil", function() return s ~= nil end },
		{ "s:find(\"x\")", function() return s:find("x") end },
		{ "s:find(\"^nameplate\")", function() return s:find("^nameplate") end },
		{ "string.find(s, \"x\")", function() return string.find(s, "x") end },
		{ "s:lower()", function() return s:lower() end },
		{ "#s", function() return #s end },
		{ "s .. \"x\"", function() return s .. "x" end },
		{ "(\"%s\"):format(s)", function() return ("%s"):format(s) end },
		{ "tostring(s)", function() return tostring(s) end },
		{ "type(s)", function() return type(s) end },
		{ "s < \"a\"", function() return s < "a" end },
		{ "t[s] read", function() return t[s] end },
		{ "t[s] = 1 write", function() t[s] = 1 return true end },
		{ "rawget(t, s)", function() return rawget(t, s) end },
		{ "C_NamePlate.GetNamePlateForUnit(s)", function() return plate(s) end },
		{ "C_NamePlate.GetNamePlateForUnit(s, true)", function() return plate(s, true) end },
		{ "GetNamePlateForUnit(\"target\") (a plain unit, the control)", function() return plate("target") end },
		{ "UnitExists(s)", function() return UnitExists(s) end },
		{ "UnitIsPlayer(s)", function() return UnitIsPlayer(s) end },
		{ "UnitName(s)", function() return UnitName(s) end },
		{ "UnitGUID(s)", function() return UnitGUID(s) end },
		{ "if s then (a boolean test)", function() if s then return true end return false end },
	}
	for _, step in ipairs(steps) do
		local ok, value = pcall(step[2])
		local shown
		if not ok then
			shown = tostring(value)
		elseif Secret(value) then
			shown = "a SECRET result"
		else
			shown = type(value) == "table" and "a table" or tostring(value)
		end
		r:Log(("Q7 %s: %s -> %s"):format(step[1], ok and "ok" or "ERROR", shown))
	end
end

-- A new run starts with nothing counted (steps may be asked one by one: "1 3" the dungeon, "2 3" the battleground).
local lastRun
local function Fresh(r)
	if lastRun == r then return end
	lastRun = r
	wipe(data)
	secretStr, secretSrc, cineWas = nil, nil, nil
end

-- (The offline check, Tools/offline/secretprobe.lua, drives these by hand: hooks never run there.)
ns.SecretProbe = { OnEvent = OnEvent, TipShow = TipShow, SetCVarHook = SetCVarHook, data = data }

-- Test ---------------------------------------------------------------------------
ns.TestKit.Define({
	name = "secretprobe",
	key = "secretProbe",
	title = "Secret values probe: dungeon and battleground",
	about = "which values are secret in a dungeon and a battleground (event units, castGUID, tooltips, bubbles, loot names, CVar writes); counts only, changes nothing",
	needs = "step 1 in a dungeon, step 2 in a battleground (queued as two runs: 1 3 and 2 3): fight, cast, hover friendly players, NPCs and nameplates, a chat tab; 2:30 each",
	gamepad = false,
	cineMode = true, -- (the test turns CineMode on itself and back)
	settings = OFF_KEYS,
	cvars = { "chatBubbles", "nameplateShowEnemies", "nameplateShowFriends", "Sound_AmbienceVolume" },
	files = { "Frames.lua", "Visions/QuestMobs.lua", "UI/Chat.lua", "UI/Bubbles.lua", "Visions/RollWindow.lua",
		"Visions/CombatSoundRules.lua", "Visions/RangeLooks.lua", "Camera/Camera.lua", "Camera/ShoulderCam.lua" },
	putBack = function(extra)
		Off()
		if type(extra) == "table" and type(extra.cineWas) == "boolean" and ns.IsCineModeOn and ns.IsCineModeOn() ~= extra.cineWas
			and _G.Cinematic_ToggleCineMode then
			pcall(_G.Cinematic_ToggleCineMode)
		end
		return "secret probe collectors off, CineMode as it was"
	end,
	context = function()
		return ("secret probe: CineMode %s, instance %s, chatBubbles %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			tostring(select(2, IsInInstance())), tostring(GetCVar("chatBubbles")))
	end,
	steps = {
		{ key = "dungeon", title = "a dungeon", run = function(r)
			if ns.isRetail then return r:Skip("Forever probe: the questions are Forever's") end
			Fresh(r)
			if not Steps.Need(r, "instance", { kind = "dungeon", ask = "Go into a dungeon. It goes on by itself once you are in." }) then
				return r:Skip("you couldn't go into a dungeon")
			end
			Watch(r, "dungeon")
		end },
		{ key = "bg", title = "a battleground", run = function(r)
			if ns.isRetail then return r:Skip("Forever probe: the questions are Forever's") end
			Fresh(r)
			if not Steps.Need(r, "instance", { kind = "bg", ask = "Go into a battleground. It goes on by itself once you are in." }) then
				return r:Skip("you couldn't go into a battleground")
			end
			Watch(r, "bg")
		end },
		{ key = "end", title = "the secret string through every operation, the summary", handsOff = true, run = function(r)
			Off()
			if cineWas ~= nil then Steps.Cine(r, cineWas) end
			Battery(r)
			local watched = {}
			for _, p in ipairs({ "dungeon", "bg" }) do
				if data[p] and data[p].began then watched[#watched + 1] = p end
			end
			r:Log("watched: " .. (#watched > 0 and table.concat(watched, ", ") or "nowhere"))
			r:Verdict(#watched > 0, "at least one place was watched")
		end },
	},
})

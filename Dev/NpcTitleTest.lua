-- /cine debug npctitle: one run on NPC titles going away up close (a player's
-- report, 2026-11-20: walking up to a profession trainer or vendor, the title
-- under its name goes). The guess: up close the game swaps the name over the
-- head for a nameplate, and a friendly NPC's plate carries the name only.
-- Out of a fight, standing 10 to 15 yards from a trainer or vendor in plain
-- view (outdoors), no target. The game's NPC names over heads held on the
-- whole run (as a fresh install has them), so there's a title to lose; your
-- moving closer done by the plate range instead of walking (5 yards: no
-- plate on it yet, 60: a plate).
-- A kit test (Dev/TestKit.lua). Steps, a screenshot each:
--   1 place      stand there (10 s to get set, or click Ready); the game's
--                plate and name settings logged, NPC names held on
--   2 far        friendly NPC plates on, range 5: name and title over the head
--   3 near       the same, range 60: its plate comes (the player's moment)
--   4 near, off  friendly NPC plates off, range 60: the title should stay
--   5 cine far   CineMode on, as 2 (Cinematic's own names rows decide now)
--   6 cine near  CineMode on, as 3 (Cinematic's title line under plates)
--   7 page far   CineMode on, the Nameplates and Names pages on (as a fresh
--                install has them: CineMode's own name-only plates), far
--   8 page near  the same, near: Service NPCs' titles on Cinematic's plates
--   9 service row the Nameplates page's Service NPCs row on, then off (2026-12-11)
--  10 auctioneer in an auction house: an auctioneer by its name, in the three rows (2026-12-11)
--  11 one plate in a place like step 1's: ONE NPC's plate hidden, the rest left up:
--                does the game's own name and title come back over it? (2026-12-14)
--  14 names none  the game's NPC Names None, its friendly NPC plates off, our defaults: the mouse on an NPC, off
--                it, a click; who draws its title; then Respect Blizzard setting off (2026-12-31)
-- (Steps 7 and 8 with your own Names and Nameplates rows: their Service NPCs
-- and Friendly NPCs ones and rules logged at the start. The pages' switches
-- put back by the kit.)
-- Every step's game settings held by sets of ours (ns.CVarSet: put back as
-- they let go, and after a /reload by the leftover pass); CineMode off for
-- steps 2-4, put back as it was at the end. At the start: the game's plate
-- and name settings, which of our sets hold them, your values from before
-- Cinematic wrote them and its own (cvarsBefore / cvarsOurs), and your Names
-- and Nameplates rows for friendly and service NPCs. Each step, settled and
-- at its end: every NPC plate (pets and guardians left out): name, title as
-- read, plate and name drawn, Cinematic's title line. The title the game
-- draws over a head can't be read by addons: the screenshots settle that
-- part. Into CinematicDB.npcTitleLog. Dev copy only (CinematicDev.toc).
local _, ns = ...

local STEP, SETTLE, CINE_SETTLE = 8, 2, 3 -- seconds
local CVARS = { "nameplateShowFriendlyNPCs", "nameplateShowAll", "nameplateMaxDistance",
	"SoftTargetNameplateInteract", "UnitNameNPC", "UnitNameFriendlySpecialNPCName", "UnitNameInteractiveNPC",
	"UnitNameHostleNPC" }

-- The whole run: NPC names over heads on, soft targeting's plates off.
local BASE = ns.CVarSet("NPC title test: names", "/cine debug npctitle: NPC names over heads on for the run",
	{ secure = true, values = { UnitNameNPC = "1", UnitNameFriendlySpecialNPCName = "1",
		UnitNameInteractiveNPC = "1", SoftTargetNameplateInteract = "0" } })
local FAR = ns.CVarSet("NPC title test: far", "/cine debug npctitle: friendly NPC plates on, 5 yards",
	{ secure = true, values = { nameplateShowAll = "1", nameplateShowFriendlyNPCs = "1", nameplateMaxDistance = "5" } })
local NEAR = ns.CVarSet("NPC title test: near", "/cine debug npctitle: friendly NPC plates on, 60 yards",
	{ secure = true, values = { nameplateShowAll = "1", nameplateShowFriendlyNPCs = "1", nameplateMaxDistance = "60" } })
local OFF = ns.CVarSet("NPC title test: plates off", "/cine debug npctitle: friendly NPC plates off, 60 yards",
	{ secure = true, values = { nameplateShowFriendlyNPCs = "0", nameplateMaxDistance = "60" } })
local SETS = { BASE, FAR, NEAR, OFF }

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Ask(fn, ...)
	if not fn then return nil end
	local ok, value = pcall(fn, ...)
	return ok and Plain(value) or nil
end
local function Alpha(region)
	if not region then return "-" end
	local ok, alpha = pcall(region.GetEffectiveAlpha or region.GetAlpha, region)
	alpha = ok and Plain(alpha) or nil
	return type(alpha) == "number" and ("%.2f"):format(alpha) or tostring(alpha)
end

local function CVarLine()
	local parts = {}
	for _, cvar in ipairs(CVARS) do parts[#parts + 1] = cvar .. "=" .. tostring(GetCVar(cvar)) end
	return table.concat(parts, " ")
end

local function CineOn()
	return ns.IsCineModeOn and ns.IsCineModeOn() and true or false
end
local function SetCine(r, on)
	if CineOn() ~= on and _G.Cinematic_ToggleCineMode then
		_G.Cinematic_ToggleCineMode()
		if r then r:Log("CineMode turned " .. (on and "ON" or "OFF") .. " by the test") end
	end
end

-- Who has the game's plate and name settings, and Cinematic's own rows for
-- friendly and service NPCs (the Names grid writes the NPC names settings
-- as yours: an unticked Friendly NPCs row turns them off).
local function SetupLines(r)
	local keep = ns.chardb or ns.db
	local before, ours = ns.db.cvarsBefore or {}, keep.cvarsOurs or {}
	for _, cvar in ipairs(CVARS) do
		local holder = ns.CVarHolder and ns.CVarHolder(cvar)
		r:Log(("%s now %s; held by %s; yours before Cinematic %s, Cinematic's %s; saved %s"):format(cvar,
			tostring(GetCVar(cvar)), holder and tostring(holder.label) or "none", tostring(before[cvar]),
			tostring(ours[cvar]), tostring(ns.db.savedCVars and ns.db.savedCVars[cvar])))
	end
	local rows = {}
	for key, value in pairs(ns.db) do
		if type(key) == "string" and (key:find("FriendlyNPCs$") or key:find("ServiceNPCs$"))
			and (key:find("^name") or key:find("^plate")) and value and value ~= "" then
			rows[#rows + 1] = key .. "=" .. tostring(value)
		end
	end
	table.sort(rows)
	r:Log("rows ticked: " .. (#rows > 0 and table.concat(rows, ", ") or "none"))
	r:Log(("handlePlates %s, handleNames %s, nameServiceShow %s, nameServiceClassOnly %s, questObjectGlow %s,"
		.. " CineMode %s"):format(tostring(ns.db.handlePlates), tostring(ns.db.handleNames),
		tostring(ns.db.nameServiceShow), tostring(ns.db.nameServiceClassOnly), tostring(ns.db.questObjectGlow),
		tostring(CineOn())))
	local kinds = {}
	for _, kind in ipairs(ns.SERVICE_KINDS or {}) do
		kinds[#kinds + 1] = kind.key .. (ns.db["nameService" .. kind.key] and "+" or "-")
	end
	r:Log("Service NPCs kinds: " .. table.concat(kinds, " "))
	local rules = ns.db.frameRules or {}
	r:Log(("rules: name:ServiceNPCs '%s', name:FriendlyNPCs '%s', plate:FriendlyNPCs '%s'"):format(
		tostring(rules["name:ServiceNPCs"]), tostring(rules["name:FriendlyNPCs"]), tostring(rules["plate:FriendlyNPCs"])))
end

-- Every NPC plate now (players, pets and guardians left out), one line each;
-- returns how many are drawn, how many with a title, and how many of those
-- show Cinematic's title line.
local function Dump(r, label)
	local drawn, titled, lined = 0, 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local frame = plate.UnitFrame
		local unit = plate.namePlateUnitToken or (frame and frame.unit)
		local guid = unit and Ask(UnitGUID, unit)
		local skip = not unit or (type(guid) == "string" and guid:find("^Player%-"))
			or Ask(UnitPlayerControlled, unit)
		if not skip then
			local visible = Ask(plate.IsVisible, plate)
			local name = frame and frame.name
			local ours = ns.PlateNameText and ns.PlateNameText(plate)
			local line2 = ns.PlateLine2Text and ns.PlateLine2Text(plate)
			local line2Shown = line2 and Ask(line2.IsVisible, line2) or false
			local okTitle, title = pcall(ns.DescribePlateTitle, plate, unit)
			title = okTitle and tostring(title) or "title unreadable"
			local hasTitle = title:find("^title=<") ~= nil
			if visible then
				drawn = drawn + 1
				if hasTitle then
					titled = titled + 1
					if line2Shown then lined = lined + 1 end
				end
			end
			-- (The user, 2026-12-16, a title 1.5x its name in CineMode, twice: both
			-- texts' font height, drawn height and scales, side by side, and the
			-- name's own size, pixel hold and Min/Max.)
			if visible and ours and line2 and line2Shown then
				local function Measure(fs)
					local okFont, _, height = pcall(fs.GetFont, fs) -- (Ask gives one value)
					height = okFont and Plain(height) or nil
					return ("font %s string %s scale %s effective %s ignore %s"):format(tostring(height),
						tostring(Ask(fs.GetStringHeight, fs)), tostring(Ask(fs.GetScale, fs)),
						tostring(Ask(fs.GetEffectiveScale, fs)), tostring(Ask(fs.IsIgnoringParentScale, fs)))
				end
				local row = ns.NameRowOf and Ask(ns.NameRowOf, frame, unit)
				local function Look(setting) return tostring(ns.NameLookValue and Ask(ns.NameLookValue, row, setting)) end
				r:Log(("%s SIZES %s: name [%s] title [%s] game name [%s] alpha %s; name size %s px %s pxPer %s min %s max %s"
					.. " ratio %s; row %s Size %s Line2Size %s Line2Match %s"):format(
					label, tostring(Ask(UnitName, unit)), Measure(ours), Measure(line2), name and Measure(name) or "none",
					Alpha(name), tostring(ours.size), tostring(ours.px), tostring(ours.pxPer), tostring(ours.minPx),
					tostring(ours.maxPx), tostring(ours.scaleRatio), tostring(row), Look("Size"), Look("Line2Size"),
					Look("Line2Match")))
			end
			r:Log(("%s %s: plate visible %s alpha %s; game name visible %s alpha %s; our name %s; title line %s; %s"
				.. "; target %s"):format(label, tostring(Ask(UnitName, unit)), tostring(visible), Alpha(plate),
				tostring(name and Ask(name.IsVisible, name)), Alpha(name), ours and ("alpha " .. Alpha(ours)) or "none",
				line2 and ("'" .. tostring(Plain(line2:GetText())) .. "' visible " .. tostring(line2Shown) .. " alpha "
				.. Alpha(line2)) or "none", title, tostring(Ask(UnitIsUnit, unit, "target"))))
		end
	end
	r:Log(("%s: %d NPC plates drawn, %d of them with a title, %d showing Cinematic's title line"):format(label, drawn,
		titled, lined))
	return drawn, titled, lined
end

-- One step: the settings applied, settled, a dump and a screenshot, the rest
-- of the step, a dump at its end and its verdict. plates: NPC plates expected
-- drawn (true/false), nil to just report.
local SPECS = {
	{ key = "far", set = FAR, plates = false, say = "FAR: plates on, but only within 5 yards. Stand still." },
	{ key = "near", set = NEAR, plates = true, say = "NEAR: plates on, within 60 yards. Stand still." },
	{ key = "near, off", set = OFF, plates = false, say = "NEAR, plates OFF. Stand still." },
	{ key = "cine far", set = FAR, cine = true, say = "CineMode ON, far (5 yards). Stand still." },
	{ key = "cine near", set = NEAR, cine = true, say = "CineMode ON, near (60 yards). Stand still." },
	{ key = "page far", set = FAR, cine = true, page = true,
		say = "CineMode ON, Nameplates page ON, far (5 yards). Stand still." },
	{ key = "page near", set = NEAR, cine = true, page = true,
		say = "CineMode ON, Nameplates page ON, near (60 yards). Stand still." },
}
local PLAIN, CINE = STEP, STEP + CINE_SETTLE - SETTLE -- (a step's seconds)

local function RunStep(r, index)
	local spec = SPECS[index]
	do
		if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
		if spec.page and not ns.db.handlePlates or spec.page and not ns.db.handleNames then
			-- (CineMode off and on round it, so it's applied afresh with the pages on.)
			SetCine(r, false)
			r:Set("handlePlates", true)
			r:Set("handleNames", true)
			if ns.EnsurePlateRows then ns.EnsurePlateRows() end
		end
		SetCine(r, spec.cine and true or false)
		ns.ApplyCVarSet(BASE, true)
		ns.ApplyCVarSet(spec.set, true)
		r:Log(("CineMode %s, target %s; settings: %s"):format(tostring(CineOn()), tostring(Ask(UnitExists, "target") or false),
			CVarLine()))
		local settle = spec.cine and CINE_SETTLE or SETTLE
		local total = STEP + (spec.cine and CINE_SETTLE - SETTLE or 0)
		r:Prompt("Hands off: " .. spec.say, "Recording.", total, nil, true)
		r:Sleep(settle)
		r:Log("settings settled: " .. CVarLine())
		Dump(r, "settled")
		r:Shot(spec.key)
		r:Sleep(math.max(0, total - settle - 1))
		local drawn, titled, lined = Dump(r, "at end")
		local range = GetCVar("nameplateMaxDistance")
		if spec.plates == false then
			r:Verdict(drawn == 0, ("%s: %d NPC plates drawn, expected none (range %s); its screenshot shows the names and"
				.. " titles over heads"):format(spec.key, drawn, tostring(range)))
		elseif spec.plates then
			r:Verdict(titled > 0, ("%s: %d NPC plates drawn, %d with a title (needed: one with a title to show the"
				.. " moment); compare its screenshot with step 2's"):format(spec.key, drawn, titled))
		else
			r:Log(("RESULT %s: %d NPC plates drawn, %d with a title, %d of those with Cinematic's title line; see its"
				.. " screenshot"):format(spec.key, drawn, titled, lined))
		end
		ns.ApplyCVarSet(spec.set, false)
	end
end

-- Step 9, service row (2026-12-11): the Nameplates page's Service NPCs row.
-- CineMode on, both pages on, Friendly NPCs' plate row off and Service NPCs'
-- Always on, every title kind ticked: each NPC plate with a title of a kind
-- should have its body (bar and all) up, and a friendly NPC with no title
-- (a guard) not. Then the row's own Vendors and Repair unticked (the Names
-- row's ticked): vendors' plates down, the rest still up (own Kinds,
-- 2026-12-11). Then the row off, same place: the titled ones go down too,
-- so it's the row that held them. Each plate's title match, body level and
-- health bar alpha logged; a screenshot each way.
local TITLE_KINDS = { "Vendor", "Repair", "Trainer", "Profession", "Flight", "Inn", "Bank", "Stable" }
local function ServicePlates(r, label)
	local service, serviceUp, plain, plainDown = 0, 0, 0, 0
	local out, outDown = 0, 0 -- (a title, but of no kind the row's own Kinds tick)
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local frame = plate.UnitFrame
		local unit = plate.namePlateUnitToken or (frame and frame.unit)
		local guid = unit and Ask(UnitGUID, unit)
		local npc = unit and not (type(guid) == "string" and guid:find("^Player%-")) and not Ask(UnitPlayerControlled, unit)
		local friendly = npc and (Ask(UnitReaction, unit, "player") or 0) >= 4
		if friendly then
			local match = ns.PlateServiceUnit and ns.PlateServiceUnit(plate, unit) or false
			local body = ns.PlateBodyLevel and ns.PlateBodyLevel(unit, plate) or -1
			local okTitle, title = pcall(ns.DescribePlateTitle, plate, unit)
			if match then
				service = service + 1
				if body > 0.9 then serviceUp = serviceUp + 1 end
			elseif okTitle and tostring(title):find("^title=false") and (Ask(UnitReaction, unit, "player") or 0) >= 5 then
				-- (No title at all, and friendly: a guard. Not a neutral boar, q8432.)
				plain = plain + 1
				if body < 0.1 then plainDown = plainDown + 1 end
			elseif okTitle and tostring(title):find("^title=<") then
				out = out + 1
				if body < 0.1 then outDown = outDown + 1 end
			end
			-- (names: the Names row's own Kinds still take it, apart from the plate row's.)
			local names = ns.PlateServiceMatch and ns.PlateServiceMatch(plate, unit) or false
			r:Log(("%s %s: service %s (names %s), body %.2f, health bar alpha %s, plate alpha %s; %s"):format(label,
				tostring(Ask(UnitName, unit)), tostring(match), tostring(names), body, Alpha(frame and frame.healthBar),
				Alpha(plate), okTitle and tostring(title) or "title unreadable"))
		end
	end
	r:Log(("%s: %d service NPC plates (%d with the body up), %d friendly NPCs with no title (%d with it down),"
		.. " %d with a title the row's Kinds leave out (%d with it down)"):format(label, service, serviceUp, plain,
		plainDown, out, outDown))
	return service, serviceUp, plain, plainDown, out, outDown
end

local function RunServiceRow(r)
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
	SetCine(r, false)
	r:Set("handlePlates", true)
	r:Set("handleNames", true)
	r:Set("tabOn:Nameplates:Friendly", true)
	for _, key in ipairs({ "plateAlwaysFriendlyNPCs", "plateCinematicFriendlyNPCs", "plateInCitiesFriendlyNPCs",
		"plateGroupFriendlyNPCs" }) do
		r:Set(key, false)
	end
	r:Set("plateAlwaysServiceNPCs", true)
	-- (The row's own Kinds, plateService<kind>: every title kind ticked.)
	for _, kind in ipairs(TITLE_KINDS) do r:Set("plateService" .. kind, true) end
	r:Set("plateServiceClassOnly", false)
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	local rules = ns.db.frameRules or {}
	r:Log(("rules: plate:FriendlyNPCs '%s', plate:ServiceNPCs '%s'"):format(tostring(rules["plate:FriendlyNPCs"]),
		tostring(rules["plate:ServiceNPCs"])))
	if ns.EnsurePlateRows then ns.EnsurePlateRows() end
	SetCine(r, true)
	ns.ApplyCVarSet(BASE, true)
	ns.ApplyCVarSet(NEAR, true)
	local fade = math.max(ns.FadeInTime and ns.FadeInTime() or 1, ns.FadeOutTime and ns.FadeOutTime() or 1)
	r:Prompt("Hands off: CineMode ON, the Service NPCs row ON, Friendly NPCs OFF. Stand still.", "Recording.",
		3 * (CINE_SETTLE + fade + 1), nil, true)
	r:Sleep(CINE_SETTLE + fade)
	local service, serviceUp, plain, plainDown = ServicePlates(r, "row on")
	r:Shot("service row on")
	if service == 0 then
		ns.ApplyCVarSet(NEAR, false)
		return r:Skip(("no NPC plate with a title of a ticked kind near (%d plates up, %d friendly NPCs with no"
			.. " title)"):format(#(C_NamePlate.GetNamePlates() or {}), plain))
	end
	r:Verdict(service > 0 and serviceUp == service, ("row on: %d of %d service NPC plates with the body up (needed:"
		.. " all, and at least one)"):format(serviceUp, service))
	if plain > 0 then
		r:Verdict(plainDown == plain, ("row on: %d of %d friendly NPCs with no title kept down"):format(plainDown, plain))
	else
		r:Log("RESULT row on: no friendly NPC without a title near, so none checked staying down")
	end
	-- Its own ticks: Vendors and Repair unticked on the plate row only, the
	-- Names row's ticked. Vendors' plates go down; trainers' and the rest stay.
	r:Set("plateServiceVendor", false)
	r:Set("plateServiceRepair", false)
	r:Set("nameServiceVendor", true)
	r:Set("nameServiceRepair", true)
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	r:Sleep(fade + 1)
	local kept, keptUp, _, _, out, outDown = ServicePlates(r, "vendors unticked")
	r:Shot("service row, vendors unticked")
	if out > 0 then
		r:Verdict(outDown == out and keptUp == kept, ("own Kinds: %d of %d vendors' plates down, %d of %d other service"
			.. " NPCs' still up (needed: all of both)"):format(outDown, out, keptUp, kept))
	else
		r:Log("RESULT own Kinds: no vendor near (titles all of other kinds), so none checked going down")
	end
	r:Set("plateServiceVendor", true)
	r:Set("plateServiceRepair", true)
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	r:Set("plateAlwaysServiceNPCs", false)
	r:Sleep(fade + 1)
	local offService, offUp = ServicePlates(r, "row off")
	r:Shot("service row off")
	r:Verdict(offService > 0 and offUp == 0, ("row off: %d of %d service NPC plates still with the body up (needed:"
		.. " none)"):format(offUp, offService))
	ns.ApplyCVarSet(NEAR, false)
end

-- Step 10, auctioneer (2026-12-11, a French player: the auctioneer's name
-- isn't showing with "Bankers and auctioneers" ticked, bankers' are). Run
-- qf223: an auctioneer has no title, the word's in its name ("Auctioneer
-- Tolon"), so PlateGuild goes by the name for them now. His ticks, Titles
-- only, CineMode on, the player's way: the Names row ticked (its name up, no
-- bar), Bankers and auctioneers unticked (nothing), the Nameplates page's row
-- ticked instead (the whole plate up). Each friendly NPC's tooltip, match,
-- levels and Name Style row logged; NPCs with no title that aren't
-- auctioneers stay down throughout.
local function UnitOf(plate)
	return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
end
local function FriendlyNPC(unit)
	local guid = unit and Ask(UnitGUID, unit)
	return unit and not (type(guid) == "string" and guid:find("^Player%-")) and not Ask(UnitPlayerControlled, unit)
		and (Ask(UnitReaction, unit, "player") or 0) >= 4
end
local function TipLines(unit)
	local data = Ask(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
	local out = {}
	for i, line in ipairs(type(data) == "table" and data.lines or {}) do
		local text = line.leftText
		out[i] = i .. "=" .. ((issecretvalue and issecretvalue(text)) and "(secret)" or tostring(text))
	end
	return out, table.concat(out, " | ")
end
local function IsAuctioneer(unit)
	local name = Ask(UnitName, unit)
	local lines = TipLines(unit)
	local text = (tostring(name) .. " " .. tostring(lines[2])):lower()
	return text:find("auction", 1, true) ~= nil
end
local function Auctioneers(r, label)
	local out = { found = 0, named = 0, body = 0, style = 0, plain = 0, plainUp = 0 }
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = UnitOf(plate)
		if FriendlyNPC(unit) then
			local okTitle, title = pcall(ns.DescribePlateTitle, plate, unit)
			title = okTitle and tostring(title) or "title unreadable"
			local okMatch, match, byName = pcall(ns.PlateServiceMatch, plate, unit)
			local level, text = ns.PlateNameLevel(unit, plate)
			local body = ns.PlateBodyLevel(unit, plate)
			local kind = ns.PlateServiceKind(plate, unit)
			local auction = IsAuctioneer(unit)
			if auction then
				out.found = out.found + 1
				if level > 0.9 and text > 0.9 then out.named = out.named + 1 end
				if body > 0.9 then out.body = out.body + 1 end
				if kind == "Bank" then out.style = out.style + 1 end
			elseif title:find("^title=false") then
				out.plain = out.plain + 1
				if level > 0.1 or body > 0.1 then out.plainUp = out.plainUp + 1 end
			end
			local _, lines = TipLines(unit)
			r:Log(("%s %s%s: tooltip %s; %s; match %s by name %s; name level %.2f (its own text %.2f), body %.2f,"
				.. " Name Style kind %s"):format(label, auction and "AUCTIONEER " or "", tostring(Ask(UnitName, unit)), lines,
				title, okMatch and tostring(match) or "error", tostring(byName), level, text, body, tostring(kind)))
		end
	end
	r:Log(("%s: %d auctioneers, %d with the name up, %d with the whole plate up, %d on Name Style's Bank row; %d others"
		.. " with no title, %d of them up"):format(label, out.found, out.named, out.body, out.style, out.plain, out.plainUp))
	return out
end

-- Asks for a place only when you aren't there already. (The kit takes a check
-- that's true as it asks for a leftover and waits for it to go false first:
-- q2ea4, 2026-12-14, stood by a vendor from the start and waited for good.)
local function AskUnlessNear(r, text, near)
	r:Sleep(2) -- (the plates the range just changed for come up)
	if near() then
		r:Log("already there: not asked")
		return true
	end
	return r:WaitFor(text, { check = near })
end

local function RunAuctioneer(r)
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
	r:Keep("cineWas", CineOn())
	SetupLines(r)
	ns.ApplyCVarSet(BASE, true)
	ns.ApplyCVarSet(NEAR, true)
	AskUnlessNear(r, "Stand INSIDE AN AUCTION HOUSE, 5 to 20 yards from an auctioneer, NO target."
		.. " It goes on by itself once an auctioneer's plate is up.", function()
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = UnitOf(plate)
			if FriendlyNPC(unit) and IsAuctioneer(unit) then return true end
		end
		return false
	end)
	SetCine(r, false)
	for _, key in ipairs({ "handlePlates", "handleNames", "tabOn:Nameplates:Friendly", "tabOn:Nameplates:NamesService",
		"nameAlwaysServiceNPCs", "nameServiceVendor", "nameServiceRepair", "nameServiceFlight", "nameServiceBank",
		"nameServiceOther", "plateServiceBank" }) do
		r:Set(key, true)
	end
	for _, key in ipairs({ "nameAlwaysFriendlyNPCs", "nameGroupFriendlyNPCs", "nameInCitiesFriendlyNPCs",
		"nameServiceTrainer", "nameServiceProfession", "nameServiceInn", "nameServiceStable", "nameServiceQuest",
		"nameServiceIcons", "plateAlwaysFriendlyNPCs", "plateCinematicFriendlyNPCs", "plateInCitiesFriendlyNPCs",
		"plateGroupFriendlyNPCs", "plateAlwaysServiceNPCs", "plateServiceQuest" }) do
		r:Set(key, false)
	end
	r:Set("nameServiceShow", "title")
	ns.ServiceKindsChanged()
	if ns.EnsurePlateRows then ns.EnsurePlateRows() end
	SetCine(r, true)
	local fade = math.max(ns.FadeInTime and ns.FadeInTime() or 1, ns.FadeOutTime and ns.FadeOutTime() or 1)
	r:Prompt("Hands off: CineMode ON, Service NPCs' rows on and off. Stand still.", "Recording.", 3 * (fade + 6), nil, true)
	r:Sleep(CINE_SETTLE + fade)
	local row = ns.NameRowLevel("ServiceNPCs")
	r:Log(("Service NPCs row level %s, Friendly NPCs row level %s"):format(tostring(row),
		tostring(ns.NameRowLevel("FriendlyNPCs"))))
	if row < 0.9 then return r:Skip("the Names page's Service NPCs row isn't up here (level " .. tostring(row) .. ")") end
	local on = Auctioneers(r, "names ticked")
	r:Shot("auctioneer, the Names row ticked")
	r:Verdict(on.found > 0 and on.named == on.found and on.body == 0, ("Names row ticked: %d of %d auctioneers' names up,"
		.. " %d with the bar too (needed: all, none)"):format(on.named, on.found, on.body))
	r:Verdict(on.found > 0 and on.style == on.found, ("Name Style: %d of %d auctioneers on the Bankers and auctioneers"
		.. " row"):format(on.style, on.found))
	r:Set("nameServiceBank", false)
	ns.ServiceKindsChanged()
	r:Sleep(fade + 1)
	local off = Auctioneers(r, "names unticked")
	r:Shot("auctioneer, unticked")
	r:Verdict(off.found > 0 and off.named == 0 and off.body == 0, ("unticked: %d of %d auctioneers still up (needed:"
		.. " none)"):format(math.max(off.named, off.body), off.found))
	r:Set("plateAlwaysServiceNPCs", true)
	if ns.EnsurePlateRows then ns.EnsurePlateRows() end
	SetCine(r, false) -- (off and on, as step 9: the row applied afresh)
	SetCine(r, true)
	r:Sleep(CINE_SETTLE + fade)
	local plates = Auctioneers(r, "nameplates ticked")
	r:Shot("auctioneer, the Nameplates row ticked")
	r:Verdict(plates.found > 0 and plates.body == plates.found, ("Nameplates row ticked: %d of %d auctioneers' whole plates"
		.. " up (needed: all)"):format(plates.body, plates.found))
	local plain, up = on.plain + off.plain + plates.plain, on.plainUp + off.plainUp + plates.plainUp
	if plain > 0 then
		r:Verdict(up == 0, ("others with no title: up %d times of %d (needed: none)"):format(up, plain))
	else
		r:Log("RESULT others with no title: none near, so none checked staying down (proven offline)")
	end
	ns.ApplyCVarSet(NEAR, false)
end

-- Step 11, one plate (2026-12-14, the user: could we take a plate away from
-- just the units whose plate we don't show, so the game draws its own name,
-- instead of drawing ours?). No call or setting does that for one unit (the
-- game's API docs), and a plate faded out keeps the name away. Never tried:
-- the plate's own frame hidden. CineMode off, every NPC plate up, one titled
-- NPC picked: its plate left alone, its unit frame hidden (as PlateSleep
-- does), the plate itself hidden, (only if the game shows it again by itself)
-- the plate put on a hidden frame, given back, then every plate off to
-- compare with. The game's name can't be read: the title under it shows only
-- in the game's own, so the screenshots answer. Each state logs how many
-- frames it held, and whether the unit and its plate can still be read (other
-- features need them).
local onePlate = {} -- what's hidden now: frame, plate, parent
local function GiveBackPlate()
	if onePlate.parent and onePlate.plate then pcall(onePlate.plate.SetParent, onePlate.plate, onePlate.parent) end
	if onePlate.frame then pcall(onePlate.frame.Show, onePlate.frame) end
	if onePlate.watch then onePlate.watch:SetScript("OnUpdate", nil) end
	onePlate.frame, onePlate.plate, onePlate.parent = nil, nil, nil
end
local function RunOnePlate(r)
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
	SetCine(r, false)
	ns.ApplyCVarSet(BASE, true)
	ns.ApplyCVarSet(NEAR, true)
	r:Prompt("Hands off: one NPC's nameplate hidden, the others left up. Stand still, NO target.", "Recording.", 26, nil, true)
	r:Sleep(SETTLE)
	r:Log("settings settled: " .. CVarLine())
	-- (The one picked: titled, close, its plate not dimmed, so in plain view.)
	local plate, unit, best
	for _, one in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local token = UnitOf(one)
		if FriendlyNPC(token) and one.UnitFrame and not Ask(UnitIsUnit, token, "target") then
			local ok, title = pcall(ns.DescribePlateTitle, one, token)
			if ok and tostring(title):find("^title=<") then
				local score = (tonumber(Alpha(one)) or 0) + (Ask(CheckInteractDistance, token, 4) and 1 or 0)
				if not best or score > best then plate, unit, best = one, token, score end
			end
		end
	end
	if not plate then
		ns.ApplyCVarSet(NEAR, false)
		return r:Skip("no NPC plate with a title up near you")
	end
	local guid, name = Ask(UnitGUID, unit), tostring(Ask(UnitName, unit))
	local okTitle, title = pcall(ns.DescribePlateTitle, plate, unit)
	r:Log(("PICKED %s, %s, unit %s, plate protected %s, forbidden %s; look for this name in every screenshot"):format(name,
		okTitle and tostring(title) or "title unreadable", tostring(unit), tostring(Ask(plate.IsProtected, plate)),
		tostring(Ask(plate.IsForbidden, plate))))
	onePlate.watch = onePlate.watch or CreateFrame("Frame")
	-- One state: frames counted with the part still down, a shot, what can be read.
	local function Watch(label, part)
		local frames, up = 0, 0
		onePlate.watch:SetScript("OnUpdate", function()
			frames = frames + 1
			if Ask(part.IsVisible, part) then up = up + 1 end
		end)
		r:Sleep(1)
		r:Shot("one plate, " .. label)
		onePlate.watch:SetScript("OnUpdate", nil)
		local same = Ask(UnitGUID, unit) == guid
		r:Log(("%s: drawn in %d of %d frames; unit still %s's %s, its plate still found %s, %d plates up in all"):format(label,
			up, frames, name, tostring(same), tostring(Ask(C_NamePlate.GetNamePlateForUnit, unit) == plate),
			#(C_NamePlate.GetNamePlates() or {})))
		return up, frames, same
	end
	-- Hides a part; true when the game took the call.
	local function Down(label, frame)
		onePlate.frame = frame
		local ok, err = pcall(frame.Hide, frame)
		r:Log(("%s: Hide() ok %s %s"):format(label, tostring(ok), ok and "" or tostring(err)))
		return ok
	end
	local up, frames, same = Watch("1 left alone", plate)
	r:Verdict(same and up == frames and up > 0, ("%s's plate drawn to start with (%d of %d frames)"):format(name, up, frames))
	if Down("2 unit frame hidden", plate.UnitFrame) then Watch("2 unit frame hidden", plate.UnitFrame) end
	GiveBackPlate()
	local held = false
	if Down("3 plate hidden", plate) then
		up, frames, same = Watch("3 plate hidden", plate)
		held = same and up == 0 and frames > 0
		r:Verdict(same, ("%s still in range with its plate hidden (needed for its screenshot to answer)"):format(name))
	end
	GiveBackPlate()
	if held then
		r:Log("3 held: the game left the plate hidden, so a hidden parent would show nothing new")
	else
		local hidden = onePlate.hidden or CreateFrame("Frame")
		onePlate.hidden = hidden
		hidden:Hide()
		onePlate.plate, onePlate.parent = plate, Ask(plate.GetParent, plate)
		local ok, err = pcall(plate.SetParent, plate, hidden)
		r:Log(("4 on a hidden frame: SetParent() ok %s %s"):format(tostring(ok), ok and "" or tostring(err)))
		if ok then Watch("4 on a hidden frame", plate) end
		GiveBackPlate()
	end
	up, frames = Watch("5 given back", plate)
	r:Verdict(up > 0, ("%s's plate back after (%d of %d frames)"):format(name, up, frames))
	ns.ApplyCVarSet(NEAR, false)
	ns.ApplyCVarSet(OFF, true)
	r:Sleep(SETTLE)
	r:Shot("one plate, 6 every plate off: the game's own names")
	ns.ApplyCVarSet(OFF, false)
	r:Log("RESULT: does " .. name .. "'s name with its title show over its head in shot 3 (or 4) as in shot 6? Read the shots")
end

-- Step 13, pages off (a player, 2026-12-20: "how do I get names to show the
-- standard Blizzard way?", a white outlined NPC name in their shot): CineMode
-- on throughout. Both pages on (their look), then both off: does the game's
-- friendly NPC plate setting come back to yours, and with it off, are the
-- names over heads the game's again? Shots answer the looks.
local function RunPagesOff(r)
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
	r:Keep("cineWas", CineOn())
	SetCine(r, false)
	local yours = GetCVar("nameplateShowFriendlyNPCs")
	r:Log("CineMode off, before: " .. CVarLine())
	SetupLines(r)
	local function NPCPlates()
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit and (Ask(UnitReaction, unit, "player") or 0) >= 4 and not Ask(UnitPlayerControlled, unit) then
				return true
			end
		end
		return false
	end
	ns.ApplyCVarSet(BASE, true)
	r:Set("handlePlates", true)
	r:Set("handleNames", true)
	if ns.EnsurePlateRows then ns.EnsurePlateRows() end
	SetCine(r, true)
	if not AskUnlessNear(r, "Stand OUTDOORS 5 to 15 yards from a friendly NPC (a vendor or guard), in plain view,"
		.. " NO target. It goes on by itself once its nameplate is up.", NPCPlates) then return end
	local function State(label, say)
		r:Prompt("Hands off: " .. say, "Recording.", CINE_SETTLE + 3, nil, true)
		r:Sleep(CINE_SETTLE)
		r:Log(label .. ": " .. CVarLine())
		local drawn = Dump(r, label)
		r:Shot(label)
		return drawn
	end
	local on = State("pages on", "CineMode ON, Nameplates and Names pages ON. Stand still.")
	r:Verdict(on > 0, ("pages on: %d NPC plates drawn (needed: at least one, the player's look)"):format(on))
	SetCine(r, false)
	r:Set("handlePlates", false)
	r:Set("handleNames", false)
	SetCine(r, true)
	local off = State("pages off", "CineMode ON, both pages OFF. Stand still.")
	local now = GetCVar("nameplateShowFriendlyNPCs")
	r:Verdict(now == yours, ("pages off: the game's friendly NPC plates %s, yours before %s (needed: the same)")
		:format(tostring(now), tostring(yours)))
	r:Log(("pages off: %d NPC plates drawn with your own game setting %s"):format(off, tostring(now)))
	ns.ApplyCVarSet(OFF, true)
	local none = State("pages off, game plates off", "both pages OFF, the game's friendly NPC plates OFF. Stand still.")
	r:Verdict(none == 0, ("pages off and game plates off: %d NPC plates drawn (needed: none; the shot shows the game's"
		.. " own names)"):format(none))
	ns.ApplyCVarSet(OFF, false)
end

-- Step 14, names none (a player, 2026-12-31: the game's NPC Names on None and its friendly NPC nameplates off,
-- Cinematic at its defaults. In Stormwind nothing over heads; the mouse on an NPC brings up a gold <Innkeeper> that
-- stays till the NPC is out of view; targeted, no name). His game options written as yours, as the game's window
-- does (not held by a set: ns.follow.Own reads through a hold), every name and plate setting at its default. One NPC:
-- the mouse on it, off it, a click on it. Each moment: its plate, our title line, and every text on screen with its
-- title in it, whoever drew it (none found: the game's own, over the head). Then what should give him what he wants:
-- Respect Blizzard setting off for NPC names. Undo: r:Set, and the options in the step's own Keep.
local NONE_CVARS = { "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC", "UnitNameNPC",
	"ShowQuestUnitCircles", "nameplateShowFriendlyNPCs", "nameplateShowAll" }
local function OwnCVar(cvar)
	local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
	if saved ~= nil then return tostring(saved) end
	return GetCVar(cvar)
end
local function SetOwnCVar(cvar, value)
	if ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil then ns.db.savedCVars[cvar] = value
	else pcall(SetCVar, cvar, value) end
end
-- Every visible text with a word in it, whose frame it is; tooltips left out.
local function TextsWith(word)
	local found, frame = {}, EnumerateFrames()
	while frame do
		local okForbidden, forbidden = pcall(frame.IsForbidden, frame)
		if okForbidden and not forbidden and Ask(frame.IsVisible, frame) and Ask(frame.GetObjectType, frame) ~= "GameTooltip" then
			local regions = { pcall(frame.GetRegions, frame) }
			for i = 2, regions[1] and #regions or 0 do
				local region = regions[i]
				if region.GetText and Ask(region.IsVisible, region) then
					local text = Ask(region.GetText, region)
					if type(text) == "string" and text:find(word, 1, true) then
						local r, g, b = region:GetTextColor()
						found[#found + 1] = ("'%s' alpha %s color %s %s %s, frame %s, made by %s"):format(text, Alpha(region),
							tostring(Plain(r)), tostring(Plain(g)), tostring(Plain(b)), tostring(Ask(frame.GetDebugName, frame)),
							tostring(Ask(region.GetSourceLocation, region)))
					end
				end
			end
		end
		frame = EnumerateFrames(frame)
	end
	return found
end
local function TitleOf(unit)
	local line = select(1, TipLines(unit))[2]
	line = line and line:match("^2=(.+)$")
	if not line or line == "(secret)" or line:find(LEVEL or "Level", 1, true) then return nil end
	return line
end
local function RunNamesNone(r)
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change plate settings then") end
	local Steps = ns.TestSteps
	r:Keep("cineWas", CineOn())
	if not Steps.Cine(r, false) then return end
	local own = {}
	for _, cvar in ipairs(NONE_CVARS) do own[cvar] = OwnCVar(cvar) end
	r:Keep("noneCVars", own)
	for key, value in pairs(ns.DEFAULTS) do
		if type(key) == "string" and type(value) ~= "table" and ns.db[key] ~= value and (key:find("^name") or key:find("^plate")
			or key:find("^hide") and key:find("HeadNames") or key:find("^follow%u%l+N") or key:find("^followFriendly")
			or key:find("^followEnemy") or key == "handlePlates" or key == "handleNames" or key == "namesAlone") then
			r:Set(key, value)
		end
	end
	for key, value in pairs(ns.db) do
		if type(key) == "string" and key:find("^tabOn:Nameplates") and value == false then r:Set(key, true) end
	end
	local rules = {}
	for key, value in pairs(ns.db.frameRules or {}) do
		if not (key:find("^name:") or key:find("^plate:")) then rules[key] = value end
	end
	r:Set("frameRules", rules)
	ns.ServiceKindsChanged()
	ns.follow.SetNPCNames(5)
	SetOwnCVar("nameplateShowFriendlyNPCs", "0")
	SetOwnCVar("nameplateShowAll", "1")
	ns.follow.Changed()
	if not Steps.Cine(r, true) then return end
	local none = true
	for i = 1, 4 do none = none and OwnCVar(NONE_CVARS[i]) == "0" end
	r:Log(("setup: yours NPC Names none %s, friendly NPC plates %s; now %s; names held %s, target names held %s; soft target %s"):format(
		tostring(none), tostring(OwnCVar("nameplateShowFriendlyNPCs")), CVarLine(), tostring(ns.follow.HoldsName("ServiceNPCs")),
		tostring(ns.follow.TargetNameHeld("FriendlyNPCs")), tostring(GetCVar("SoftTargetInteract"))))
	if not (none and OwnCVar("nameplateShowFriendlyNPCs") == "0" and ns.follow.HoldsName("ServiceNPCs")) then
		return r:Fail("setup not met: his game options aren't in place")
	end
	local guid, name, title
	local function Look(label, unit)
		local there = Ask(UnitGUID, unit) == guid
		local plate
		for _, one in ipairs(C_NamePlate.GetNamePlates() or {}) do
			if Ask(UnitGUID, UnitOf(one)) == guid then plate = one end
		end
		local line = plate and ns.PlateLine2Text and ns.PlateLine2Text(plate)
		local token = plate and UnitOf(plate)
		local level, text = 0, 0
		if plate then level, text = ns.PlateNameLevel(token, plate) end
		r:Log(("%s: %s is it %s; plate %s, frame alpha %s, asleep %s; name level %.2f (its own text %.2f); our title line %s"):format(
			label, unit, tostring(there), tostring(plate ~= nil), Alpha(plate and plate.UnitFrame),
			tostring(plate and ns.PlateAsleep(plate)), level, text,
			line and ("'" .. tostring(Plain(line:GetText())) .. "' alpha " .. Alpha(line)) or "none"))
		if plate then r:Log("  " .. ns.DescribePlateNameKept(token, plate)) end
		return level, text
	end
	local function Drawn(label)
		local found = TextsWith(title)
		for _, one in ipairs(found) do r:Log(("  %s TEXT %s"):format(label, one)) end
		if #found == 0 then r:Log(("  %s: no addon or game frame has '%s' in it: if the shot shows it, the game draws it over the head"):format(label, title)) end
		return #found
	end
	r:Shot("none: before, nothing pointed at")
	r:WaitFor("Put the MOUSE on a friendly NPC with a title (innkeeper, vendor, trainer) 5 to 20 yards away. Keep it there.",
		{ check = function()
			if not Ask(UnitExists, "mouseover") or Ask(UnitIsUnit, "mouseover", "target") or not FriendlyNPC("mouseover") then return false end
			title = TitleOf("mouseover")
			guid, name = Ask(UnitGUID, "mouseover"), tostring(Ask(UnitName, "mouseover"))
			return title ~= nil and guid ~= nil
		end })
	r:Log(("PICKED %s, '%s'"):format(name, tostring(title)))
	r:Prompt("Keep the mouse on " .. name .. ".", "Recording.", 4)
	for i = 1, 4 do r:Sleep(0.5) Look("mouse on " .. i, "mouseover") end
	local onTexts = Drawn("mouse on")
	r:Shot("none: mouse on " .. name)
	r:WaitFor("Now move the mouse OFF " .. name .. ", onto the empty ground. Leave them in view.",
		{ check = function() return Ask(UnitGUID, "mouseover") ~= guid end })
	for i = 1, 4 do r:Sleep(1) Look("mouse off " .. i, "mouseover") end
	local offTexts = Drawn("mouse off")
	r:Shot("none: mouse off " .. name)
	r:Verdict(onTexts == 0 and offTexts == 0, ("the title held back by NPC Names None: %d texts with it with the mouse on, %d after"
		.. " (needed: none; his gold title is one of them, or the game's, by the shots)"):format(onTexts, offTexts))
	r:WaitFor("LEFT CLICK " .. name .. " to target them.", { check = function() return Ask(UnitGUID, "target") == guid end })
	r:Sleep(3)
	local level = Look("targeted", "target")
	Drawn("targeted")
	r:Shot("none: targeted " .. name)
	r:Log(("RESULT targeted, Respect ticked: its name level %.2f (his report: no name)"):format(level))
	-- What he wants: titles alone, your target's name too.
	r:Set("followFriendlyNPCNames", false)
	ns.follow.SetBox("followFriendlyNPCNames", false)
	r:Prompt("Hands off: keep " .. name .. " targeted.", "Recording.", 8, nil, true)
	r:Sleep(5)
	local text
	level, text = Look("respect off, targeted", "target")
	Drawn("respect off")
	local titles, names = 0, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = UnitOf(plate)
		if FriendlyNPC(unit) and Ask(UnitGUID, unit) ~= guid and ns.PlateServiceMatch(plate, unit) then
			local up, own = ns.PlateNameLevel(unit, plate)
			if up > 0.9 and own < 0.1 then titles = titles + 1 elseif up > 0.1 then names = names + 1 end
		end
	end
	r:Shot("respect off: titles alone, the target's name")
	r:Verdict(level > 0.9 and text > 0.9, ("respect off: your target's own name shows (%.2f, its text %.2f)"):format(level, text))
	r:Log(("respect off: %d other service NPCs with the title alone, %d with a name"):format(titles, names))
	if titles + names > 0 then r:Verdict(names == 0, "respect off: the others show the title alone") end
end

ns.TestKit.Define({
	name = "npctitle",
	key = "npcTitle",
	title = "NPC titles up close",
	about = "NPC titles going away up close, by plate settings, CineMode and the Nameplates and Names pages",
	needs = "Outdoors, 10 to 15 yards from a trainer or vendor (a title under its name), out of a fight, no target",
	gamepad = false,
	cineMode = true, -- (steps 5-10 turn it on themselves)
	settings = { "handlePlates", "handleNames" },
	cvars = CVARS,
	files = { "Core.lua", "Effects.lua", "Plates/PlateGuild.lua", "Frames.lua" },
	finish = function()
		SetCine(nil, false)
		if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end -- (step 9's kind ticks put back)
	end,
	putBack = function(extra)
		GiveBackPlate()
		if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
		for i = #SETS, 1, -1 do ns.ApplyCVarSet(SETS[i], false) end
		if extra and type(extra.noneCVars) == "table" then
			SetCine(nil, false)
			for cvar, value in pairs(extra.noneCVars) do SetOwnCVar(cvar, value) end
			ns.follow.Changed()
		end
		local was = extra and extra.cineWas
		if was ~= nil and was ~= "<nil>" then SetCine(nil, was) end
		return "the test's plate and name settings let go, CineMode " .. (CineOn() and "on" or "off") .. " as it was"
	end,
	steps = {
		{ key = "place", title = "stand by a trainer or vendor", run = function(r)
			r:Keep("cineWas", CineOn())
			r:Log(("start: %s (game %s), version %s, target %s, plates up %d"):format(ns.isRetail and "retail" or "Forever",
				tostring((select(4, GetBuildInfo()))), tostring(Ask(C_AddOns and C_AddOns.GetAddOnMetadata, "CinematicDev",
				"Version")), tostring(Ask(UnitExists, "target") or false), #(C_NamePlate.GetNamePlates() or {})))
			r:Log("settings at the start:")
			SetupLines(r)
			-- (Goes on only once a plate with a title is up near you, plates on
			-- for the wait: q8432 took Ready in an open field, a boar the only
			-- plate, and step 9 had nothing to check, 2026-12-11.)
			ns.ApplyCVarSet(NEAR, true)
			local function TitledNear()
				for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
					local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
					if unit and (Ask(UnitReaction, unit, "player") or 0) >= 4 and not Ask(UnitPlayerControlled, unit) then
						local ok, title = pcall(ns.DescribePlateTitle, plate, unit)
						if ok and tostring(title):find("^title=<") then return true end
					end
				end
				return false
			end
			local found = AskUnlessNear(r, "Stand OUTDOORS 10 to 15 yards from a TRAINER or VENDOR (a title under its name),"
				.. " in plain view, NO target. The test goes on by itself once one's plate is up near you.",
				TitledNear)
			r:Log(("a titled NPC's plate near: %s (%d plates up)"):format(tostring(found and true or TitledNear()),
				#(C_NamePlate.GetNamePlates() or {})))
			r:Sleep(2) -- (stand still: the rest of the plates come up)
			ns.ApplyCVarSet(NEAR, false)
			SetCine(r, false)
			ns.ApplyCVarSet(BASE, true)
		end },
		{ key = "far", title = "friendly NPC plates on, 5 yards", handsOff = true, seconds = PLAIN,
			run = function(r) RunStep(r, 1) end },
		{ key = "near", title = "friendly NPC plates on, 60 yards", handsOff = true, seconds = PLAIN,
			run = function(r) RunStep(r, 2) end },
		{ key = "near, off", title = "friendly NPC plates off, 60 yards", handsOff = true, seconds = PLAIN,
			run = function(r) RunStep(r, 3) end },
		{ key = "cine far", title = "CineMode on, 5 yards", handsOff = true, seconds = CINE,
			run = function(r) RunStep(r, 4) end },
		{ key = "cine near", title = "CineMode on, 60 yards", handsOff = true, seconds = CINE,
			run = function(r) RunStep(r, 5) end },
		{ key = "page far", title = "CineMode and the Nameplates and Names pages on, 5 yards", handsOff = true,
			seconds = CINE, run = function(r) RunStep(r, 6) end },
		{ key = "page near", title = "CineMode and the Nameplates and Names pages on, 60 yards", handsOff = true,
			seconds = CINE, run = function(r) RunStep(r, 7) end },
		{ key = "service row", title = "the Nameplates page's Service NPCs row on, then off", handsOff = true,
			seconds = 28, run = RunServiceRow },
		-- (The user, 2026-12-16: a title 1.5x its name in play, not in the steps above,
		-- which set their own CVars and stand still. This one changes NOTHING: your
		-- settings, CineMode and CVars as they are, every NPC plate with a title
		-- line measured four times, two seconds apart, a shot at the start.)
		{ key = "mine", title = "your own state: the names and titles measured as they are", handsOff = true,
			seconds = 50, proven = "on request: asks for it by name, changes nothing", run = function(r)
				r:Log(("your state: CineMode %s, target %s, camera zoom %s, UI scale %s, size by %s, plates up %d; settings: %s")
					:format(tostring(CineOn()), tostring(Ask(UnitExists, "target") or false), tostring(Ask(GetCameraZoom)),
					tostring(Ask(UIParent.GetEffectiveScale, UIParent)), tostring(ns.db.plateNameSizeBy),
					#(C_NamePlate.GetNamePlates() or {}), CVarLine()))
				-- (q3aba, 2026-12-16: nothing was drawn over any NPC with no target and nothing
				-- pointed at: our name and title line none. So it waits, up to 40 s, for one
				-- NPC plate with our title line showing: you target or point at the NPC
				-- whose title looks too big, as you do in play, and the step goes on.)
				local function LineUp()
					for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
						local line2 = ns.PlateLine2Text and ns.PlateLine2Text(plate)
						if line2 and Ask(line2.IsVisible, line2) then return true end
					end
					return false
				end
				r:Prompt("TARGET (or point at) the NPC whose title looks too big, as you do in play. Nothing is changed.",
					"Waiting for a title under a name...", 40, nil, true)
				local waited = 0
				while not LineUp() and waited < 40 do
					r:Sleep(0.5)
					waited = waited + 0.5
				end
				r:Log(("a title line showing: %s, after %.1f s"):format(tostring(LineUp()), waited))
				r:Sleep(1) -- (the name and line settle)
				Dump(r, "mine 1")
				r:Shot("mine")
				for n = 2, 4 do
					r:Sleep(2)
					Dump(r, "mine " .. n)
				end
				r:Log("RESULT mine: compare each SIZES line's name and title font and string heights with the shot")
			end },
		{ key = "auctioneer", title = "an auctioneer's name with Bankers and auctioneers ticked",
			proven = "q54bf 2026-12-11 5/5", run = RunAuctioneer },
		{ key = "one plate", title = "one NPC's plate hidden: does the game's own name come back", handsOff = true,
			seconds = 26, proven = "q6c6a 2026-12-14: it doesn't, the plate or its unit frame hidden", run = RunOnePlate },
		{ key = "pages off", title = "Nameplates and Names pages off: the game's own NPC names back", handsOff = true,
			seconds = 20, run = RunPagesOff },
		{ key = "names none", title = "the game's NPC Names on None: a title that stays after the mouse",
			proven = "qf52a 2026-12-31 3/3, Forever: no title by the mouse; Respect off gives titles and the target's name",
			run = RunNamesNone },
	},
})

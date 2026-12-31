-- The test steps library (dev copy only): the pieces tests kept making again,
-- made once, proven once (Tools/offline/teststeps.lua offline, /cine debug
-- kitparts in game), and used by name. A test file says what is its own (how
-- to find its addon's parts on a plate) and takes the rest from here:
--   local Steps = ns.TestSteps
--   Steps.Cine(r, true)                       CineMode on or off, confirmed, settled
--   Steps.Need(r, "crowd", { part = fn })     a place or a state in the world (below)
--   Steps.WatchParts(r, spec, label, secs, want, need, players, only)
--                                             every part on every plate at its bar's strength
--   Steps.FriendRows(r, plate, name)          friendly players: plate and name, name only, or neither
--   Steps.InputScript(r, name)                a camera script only your camera input ends: stood still, 300 s, Walk ignored
--
-- A Need is a wait on the world that always tells what it sees: it names the
-- requirement in the box, shows the live numbers under the words once a
-- second, writes them to the log every 10 s, and has "Can't do it" at once
-- (the step is then skipped, never stuck). Need() returns true when it holds,
-- false when you said you can't. Add one with Steps.DefineNeed(name, {
--   ask = "words in the box", handsOff = false,
--   read = function(opts, info) ... return yes end,  -- fills `info` in place (no garbage per read)
--   line = function(info) return "what it sees now" end }).
-- (The user, 2026-12-16: "half the time a simple thing just does not work":
-- the crowd wait read a target out of the world and sat for ever, twice.)
local _, ns = ...
local Kit = ns.TestKit

local Steps = {}
ns.TestSteps = Steps
Kit.Steps = Steps

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

-- Numbers the game may keep secret (a text's GetPoint / GetBottom, a unit's
-- health): type(v) == "number" is TRUE for a secret one, so a guard written
-- that way lets it through and the first v - w or math.abs(v) errors "attempt
-- to perform arithmetic on a secret number value" (q4400, 2026-12-16: a whole
-- run lost, and the step's position log never appeared).
--   Steps.Num(v)     the number if it is a plain one, else nil: guard with it
--   Steps.Show(v)    any value as words for a log line: "secret", "nil", or tostring
--   Steps.Gap(a, b)  |a - b| if both are plain, else nil (a step then says "unreadable")
-- (Tools/offline/stepslint.py's secret-geometry rule counts the old tests'
-- type(v) == "number" checks beside a geometry getter with none of these.)
Steps.Num = Plain
function Steps.Show(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	return tostring(value)
end
function Steps.Gap(a, b)
	a, b = Plain(a), Plain(b)
	return a and b and math.abs(a - b) or nil
end

-- A wait that names a condition in its words ("TOGETHER", "at once", "the
-- same frame") checks THAT condition with its numbers, not a looser stand-in
-- (qfb48, 2026-12-16: "two combo texts up" matched a pair 1.3 s apart and
-- proved nothing about two born together). items: tables with a time in
-- items[n][key] (default "born"), in any order. Gives i, j, gap for the first
-- pair born less than `seconds` apart; else nil, nil, nil, closest (the
-- smallest gap seen, nil with fewer than two): put it in the log so a run that
-- never matched says how near it came. No tables made: it runs in a WaitFor's
-- poll.
function Steps.Together(items, seconds, key)
	key = key or "born"
	local closest
	for i = 1, #items - 1 do
		local a = Plain(items[i][key])
		for j = i + 1, #items do
			local b = Plain(items[j][key])
			if a and b then
				local gap = math.abs(a - b)
				if gap < seconds then return i, j, gap end
				if not closest or gap < closest then closest = gap end
			end
		end
	end
	return nil, nil, nil, closest
end
-- The log line for it: which pair, how far apart, against what was asked.
function Steps.TogetherLine(i, j, gap, seconds, closest)
	if i then return ("pair %d and %d born %.3f s apart (asked: under %.2f s)"):format(i, j, gap, seconds) end
	return ("no pair born under %.2f s apart (closest %s)"):format(seconds, closest and ("%.3f s"):format(closest) or "none, fewer than 2")
end

-- Nothing of the player's keeps a plate or a name up in CineMode: every such row's Always off, not only the kinds'
-- (Nearby enemies and All names cost runs q5346 and qc4a7). names = true: names up alone, their plates hidden. All
-- names stays on either way: every names row shows only where it does. Needs no target: one keeps its plate up.
function Steps.PlatesDown(r, names)
	local up = {}
	for key, on in pairs(ns.db) do
		if on == true and type(key) == "string" and key ~= "nameAlwaysAllNames"
			and (key:find("^nameAlways") or (key:find("^plateAlways") and not key:find("^plateAlwaysPart"))) then
			up[#up + 1] = key
		end
	end
	table.sort(up)
	for _, key in ipairs(up) do r:Set(key, false) end
	r:Set("nameAlwaysAllNames", true)
	if names then
		for _, kind in ipairs({ "HostileNPCs", "NeutralNPCs", "FriendlyNPCs" }) do r:Set("nameAlways" .. kind, true) end
	end
end

-- CineMode on or off by the switch (ns.IsCineModeOn), then waits till the
-- game's own state (ns.lastCinematic) follows and the fade is over. Fails
-- the step's run with why it didn't. opts: keep = a Keep key for what it was,
-- timeout (8 s), settle (3 s on, 2.5 s off: the fade, and the plates coming in).
function Steps.Cine(r, want, opts)
	opts = opts or {}
	want = want and true or false
	local toggle = rawget(_G, "Cinematic_ToggleCineMode")
	if not (ns.IsCineModeOn and toggle) then
		r:Fail("CineMode can't be switched here (no ns.IsCineModeOn or Cinematic_ToggleCineMode)")
		return false
	end
	r.cineAllowed = want or nil
	if opts.keep then r:Keep(opts.keep, ns.IsCineModeOn() and true or false) end
	if (ns.IsCineModeOn() and true or false) ~= want then toggle() end
	local till = GetTime() + (opts.timeout or 8)
	while (ns.lastCinematic and true or false) ~= want do
		if GetTime() >= till then
			r:Fail(("CineMode never came %s (%s)"):format(want and "on" or "off", tostring(ns.cineOffWhy)))
			return false
		end
		r:Sleep(0.25)
	end
	r:Sleep(opts.settle or (want and 3 or 2.5))
	return true
end

-- Service NPCs' names of ours up, with nothing holding them back; CineMode on after it (Steps.Cine(r, false) at the
-- step's end). False: it ended the step. redraw: called once the settings are set.
-- (Three runs of namestylepage, 2026-12-25, waited for names that couldn't come: q506a had CineMode off, so the
-- game's full plates stood there; qf1ef, on retail, had the game's NPC Names at None with Respect Blizzard's box on.
-- What the game's option was is logged, never changed.)
function Steps.ServiceNames(r, redraw)
	for _, key in ipairs({ "nameAlwaysServiceNPCs", "nameAlwaysAllNames", "namesAlone" }) do r:Set(key, true) end
	for _, key in ipairs({ "plateAlwaysServiceNPCs", "plateAlwaysFriendlyNPCs", "followFriendlyNPCs" }) do r:Set(key, false) end
	for _, kind in ipairs(ns.SERVICE_KINDS) do r:Set("nameService" .. kind.key, true) end
	r:Log(("the game's NPC Names: choice %s (4 all, 5 none), Respect box %s, service names held back %s"):format(
		tostring((ns.follow.NPCChoice())), tostring(ns.db.followFriendlyNPCNames), tostring(ns.follow.HoldsName("ServiceNPCs"))))
	r:Set("followFriendlyNPCNames", false)
	ns.follow.Changed()
	if ns.ServiceKindsChanged then ns.ServiceKindsChanged() end
	if redraw then redraw() end
	return Steps.Cine(r, true)
end

-- A before/after in ONE session: the same state, the same addons, one switch.
-- (2026-12-23, the Dylan.diff runs: the scan fell "355 to 22 ms" across runs 8
-- and 9, but run 8 had 14 addons loaded and run 9 two. A before/after across
-- runs is only as good as the addon set it shares, so it is taken here.)
-- opts: flag = the key of ns.perfOld that restores the OLD way (set while the
-- "off" half measures, put back after), measure = function(label) -> the
-- number to compare (ms; the test does its own recording there), what = the
-- verdict's words, lower = true when a smaller number is better (default).
-- Logs the loaded addons once, so a log read later shows the set both halves
-- shared. Returns off, on, the % saved (nil when off isn't above zero).
function Steps.LoadedAddons()
	local loaded = {}
	for i = 1, (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or 0) do
		if C_AddOns.IsAddOnLoaded(i) then loaded[#loaded + 1] = (C_AddOns.GetAddOnInfo(i)) end
	end
	return loaded
end

function Steps.AB(r, opts)
	local loaded = Steps.LoadedAddons()
	r:Log(("A/B %s: %d addons loaded for both halves: %s"):format(opts.flag, #loaded, table.concat(loaded, ", ")))
	local hadTable, hadValue = ns.perfOld, ns.perfOld and ns.perfOld[opts.flag]
	ns.perfOld = ns.perfOld or {}
	ns.perfOld[opts.flag] = true
	local off = opts.measure("off")
	ns.perfOld[opts.flag] = hadValue
	if not hadTable and next(ns.perfOld) == nil then ns.perfOld = nil end
	local on = opts.measure("on")
	local lower = opts.lower ~= false
	local ok = off and on and off > 0 and ((lower and on < off) or (not lower and on > off)) or false
	r:Log(("A/B %s: %.1f with the old way, %.1f with the new"):format(opts.flag, off or 0, on or 0))
	r:Verdict(ok, opts.what or ("the new way beats the old (" .. opts.flag .. ")"))
	local pct = off and on and off > 0 and 100 * (1 - on / off) or nil
	if pct then r:Log(("A/B %s: %.0f%% less"):format(opts.flag, pct)) end
	return off, on, pct
end

-- The unit a plate shows: plate.namePlateUnitToken is nil on Forever's own
-- plates (the offline stand-in, Tools/offline/blizzthreatplateskit.lua, says
-- so from q0863), the unit frame's .unit is there.
function Steps.UnitOf(plate)
	return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
end

-- A camera script that only YOUR camera input can end: waits till you stand still
-- (the script's Walk rule would end it as you walk), then plays a 300 s zoom with
-- Walk ignored (a short one ran out while the user took 32 s to press: "(done)").
-- Runs qc068 and qdc33, 2026-12-22, were wasted on both. Returns whether it played;
-- the step ends it with ns.StopCameraScript().
function Steps.InputScript(r, name)
	r:WaitFor("Stand still for a moment", { handsOff = true, check = function() return not ns.playerMoving end })
	local zoom = ns.NewCameraScriptStep("zoom")
	zoom.to, zoom.secs = 14, 300
	local played = ns.PlayCameraScript({ id = "stepsInputScript", name = name, steps = { zoom }, ending = {},
		rules = { walk = "ignore" } })
	r:Log("script played: " .. tostring(played))
	return played and true or false
end

-- Needs ------------------------------------------------------------------------
local needs = {}
function Steps.DefineNeed(name, def)
	assert(type(name) == "string" and type(def) == "table" and def.read and def.line and def.ask, "DefineNeed: name, ask, read, line")
	needs[name] = def
end
function Steps.HasNeed(name) return needs[name] ~= nil end

-- What a need sees now, without waiting: yes, its line, its info table.
function Steps.Read(name, opts)
	local def = needs[name]
	assert(def, "no need called " .. tostring(name))
	local info = {}
	local ok, yes = pcall(def.read, opts or {}, info)
	if not ok then return false, "read error: " .. tostring(yes), info end
	return yes and true or false, def.line(info), info
end

local GIVE_UP = "Can't do it"
function Steps.Need(r, name, opts)
	local def = needs[name]
	assert(def, "no need called " .. tostring(name))
	opts = opts or {}
	local info = {}
	local function Read()
		local ok, yes = pcall(def.read, opts, info)
		return ok and yes and true or false
	end
	local function Line()
		local ok, text = pcall(def.line, info)
		return ok and text or ("(line error: " .. tostring(text) .. ")")
	end
	if Read() then
		r:Log(("need %s: already (%s)"):format(name, Line()))
		return true
	end
	r:Log(("need %s: not yet (%s)"):format(name, Line()))
	local handsOff = opts.handsOff
	if handsOff == nil then handsOff = def.handsOff end
	local began, logged = GetTime(), GetTime()
	local ticker
	ticker = C_Timer.NewTicker(1, function()
		if Kit.Running() ~= r or r.stopped then ticker:Cancel() return end
		local line = Line()
		r:Sub(handsOff and line or (line .. ". Your turn. No time limit."))
		if GetTime() - logged >= 10 then
			logged = GetTime()
			r:Log(("need %s: still waiting after %d s (%s)"):format(name, math.floor(GetTime() - began), line))
		end
	end)
	local _, answer = r:WaitFor(opts.ask or def.ask, { check = Read, buttons = { GIVE_UP }, handsOff = handsOff })
	ticker:Cancel()
	if answer == GIVE_UP then
		r:Log(("need %s: you couldn't (%s)"):format(name, Line()))
		return false
	end
	r:Log(("need %s: met after %d s (%s)"):format(name, math.floor(GetTime() - began), Line()))
	return true
end

-- crowd: a friendly or hostile player's plate with opts.part(plate) up (the
-- part the test is about: its addon's target name, say). Counted by the part
-- being shown, not by UnitExists(unit .. "target") (that read no on a plate's
-- unit with 1450 target names up: q0b35, Stormwind, 2026-12-16); that count
-- stays in the line, for the log to compare.
Steps.DefineNeed("crowd", {
	ask = "Stand among players who have someone targeted (a bank or an auction house). It goes on by itself.",
	read = function(opts, info)
		info.plates, info.reach, info.players, info.parts, info.exists = 0, 0, 0, 0, 0
		info.partName = opts.partName or "part"
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			info.plates = info.plates + 1
			local unit = Steps.UnitOf(plate)
			if unit and ns.Reachable(plate) then
				info.reach = info.reach + 1
				local player = ns.Flag(UnitIsPlayer(unit))
				local up = opts.part and opts.part(plate) and true or false
				if player then info.players = info.players + 1 end
				if up then info.parts = info.parts + 1 end
				if ns.Flag(UnitExists(unit .. "target")) then info.exists = info.exists + 1 end
				if player and up then return true end
			end
		end
		return false
	end,
	line = function(info)
		return ("%d plates, %d reachable, %d players, %d with %s up, %d with a target by UnitExists; need a player with %s up"):format(
			info.plates or 0, info.reach or 0, info.players or 0, info.parts or 0, info.partName or "a part",
			info.exists or 0, info.partName or "a part")
	end,
})
-- nameDrawn: names over heads of ours drawn now (opts.count, default 1): a plate with
-- Name Style's own text showing. Counted from PlateParts' own texts, not the game's plates.
Steps.DefineNeed("nameDrawn", {
	ask = "Have a plate with a name up (CineMode on, a unit in view). It goes on by itself.",
	read = function(opts, info)
		info.drawn = 0
		if ns.PlateNameEach then
			ns.PlateNameEach(function(_, text) if text.drawn then info.drawn = info.drawn + 1 end end)
		end
		info.want = opts.count or 1
		return info.drawn >= info.want
	end,
	line = function(info) return ("%d of our names drawn, need %d"):format(info.drawn or 0, info.want or 1) end,
})
Steps.DefineNeed("outOfFight", {
	ask = "Leave the fight first.",
	read = function(_, info) info.fight = InCombatLockdown() and true or false return not info.fight end,
	line = function(info) return info.fight and "in a fight" or "out of a fight" end,
})
-- offFlight: not on a flight path (much of CineMode rests on one: a buff test ran on one and proved nothing, q4940).
Steps.DefineNeed("offFlight", {
	ask = "Land first. It goes on by itself.",
	read = function(_, info) info.taxi = ns.OnTaxi() and true or false return not info.taxi end,
	line = function(info) return info.taxi and "on a flight" or "not on a flight" end,
})
Steps.DefineNeed("fight", {
	ask = "Hit any mob once, then keep fighting about 10 s",
	read = function(_, info) info.fight = InCombatLockdown() and true or false return info.fight end,
	line = function(info) return info.fight and "in a fight" or "not in a fight" end,
})
Steps.DefineNeed("enemyTarget", {
	ask = "Target any enemy (any distance).",
	read = function(_, info)
		info.has = ns.Flag(UnitExists("target")) and true or false
		info.enemy = info.has and ns.Flag(UnitCanAttack("player", "target")) and true or false
		return info.enemy
	end,
	line = function(info) return info.enemy and "an enemy targeted" or (info.has and "a target that isn't an enemy" or "no target") end,
})
-- group: in a party (opts.raid true: a raid group) with another player in it, so
-- party frames have a member to draw. The line says what the group is now.
Steps.DefineNeed("group", {
	ask = "Be in a party with another player (invite one, or join one). It goes on by itself.",
	read = function(opts, info)
		info.party = IsInGroup() and true or false
		info.raid = IsInRaid() and true or false
		info.others = info.party and GetNumGroupMembers() - 1 or 0
		if opts.raid then return info.raid and info.others > 0 end
		return info.party and not info.raid and info.others > 0
	end,
	line = function(info)
		return ("%s, %d other member(s); need %s with another player"):format(
			info.raid and "in a raid group" or (info.party and "in a party" or "not in a group"),
			info.others or 0, "a party")
	end,
})
-- instance: inside a dungeon (party, raid or scenario), a battleground (pvp or
-- arena), or either (opts.kind = "dungeon" | "bg"; nil: either). The line says
-- what you are in now, so the log shows a place that was the wrong kind.
Steps.DefineNeed("instance", {
	ask = "Go into a dungeon or a battleground. It goes on by itself once you are in.",
	read = function(opts, info)
		local inside, kind = IsInInstance()
		info.inside, info.kind, info.want = inside and true or false, kind, opts.kind
		if not info.inside then return false end
		local dungeon = kind == "party" or kind == "raid" or kind == "scenario"
		local bg = kind == "pvp" or kind == "arena"
		if opts.kind == "dungeon" then return dungeon end
		if opts.kind == "bg" then return bg end
		return dungeon or bg
	end,
	line = function(info)
		return ("%s; need %s"):format(info.inside and ("inside a " .. tostring(info.kind)) or "not in an instance",
			info.want == "dungeon" and "a dungeon" or info.want == "bg" and "a battleground" or "a dungeon or a battleground")
	end,
})

-- Plate parts -------------------------------------------------------------------
-- Watches every plate for some seconds. spec: parts = function(plate, fn(kind,
-- part)) (the test's own: how it finds its addon's parts), share = function(plate)
-- (how far the plate's bar shows: 1 full, 0 gone; nil skips it). want: "hidden"
-- or "shown": only plates whose bar is that count; nil: all. need: a kind that
-- must be seen at least once, else nothing was proven. players: players only.
-- only: function(plate) -> bool. Each part must sit at its plate's share times
-- its own alpha (part.cinematicOwnAlpha) at every look.
function Steps.WatchParts(r, spec, label, seconds, want, need, players, only)
	local seen, off, worst, example, plates = {}, 0, 0, nil, 0
	for _ = 1, seconds * 10 do
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = Steps.UnitOf(plate)
			local share = ns.Reachable(plate) and unit and (not players or ns.Flag(UnitIsPlayer(unit)))
				and (not only or only(plate)) and spec.share(plate)
			if share and (not want or (want == "hidden" and share == 0) or (want == "shown" and share == 1)) then
				plates = plates + 1
				spec.parts(plate, function(kind, part)
					local alpha = Plain(part:GetAlpha())
					if not (ns.Flag(part:IsShown()) and alpha) then return end
					seen[kind] = (seen[kind] or 0) + 1
					local wrong = math.abs(alpha - share * (Plain(part.cinematicOwnAlpha) or 1))
					if wrong > 0.02 then
						off = off + 1
						if wrong > worst then
							worst, example = wrong, ("%s at %.2f, its bar at %.2f"):format(kind, alpha, share)
						end
					end
				end)
			end
		end
		r:Sleep(0.1)
	end
	local kinds = {}
	for kind, n in pairs(seen) do kinds[#kinds + 1] = kind .. " " .. n end
	table.sort(kinds)
	local said = ("%s: %d looks at %s plates; parts %s"):format(label, plates, want or "all",
		#kinds > 0 and table.concat(kinds, ", ") or "none")
	if need and not seen[need] then
		r:Fail(said .. "; no " .. need .. " seen on one: nothing proven")
		return false
	end
	return r:Verdict(off == 0, said .. (off > 0 and ("; %d wrong, worst %s"):format(off, example) or "; all with their bar"))
end

-- Friendly players in CineMode: plate and name, or only the name, or neither
-- (the player's own rows set through r:Set, so they're put back).
local FRIEND_ROWS = { "plateAlwaysFriends", "plateKeepFriends", "plateInCitiesFriends", "plateGroupFriends", "nameAlwaysFriends",
	"nameKeepFriends", "nameInCitiesFriends", "nameGroupFriends", "nameAlwaysAllNames" }
Steps.FRIEND_ROWS = FRIEND_ROWS
function Steps.FriendRows(r, plate, name)
	for _, key in ipairs(FRIEND_ROWS) do
		if ns.db[key] ~= nil and ns.db[key] ~= false then r:Set(key, false) end
	end
	if plate then r:Set("plateAlwaysFriends", true) end
	if name then r:Set("nameAlwaysFriends", true) end
	r:Sleep(2.5)
end

-- Collisions: what a screenshot shows and a count of names never does (2026-12-18, the Name Style page:
-- run q7bf2 passed 13 checks while its shots showed names touching and, at another scale, on top of one
-- another). Every visible line of text and every visible control under `root`, as rectangles: a pair that
-- overlaps, text nearer its neighbor than opts.minGap sideways (default 0), text cut short ("..." or wider
-- than its box), and anything outside opts.inside (a frame: its rectangle, opts.slack default 1). A text
-- and the control that holds it never count against each other. Gives a list of lines for the log (empty:
-- clear) and how many things it looked at. Only plain numbers are read (a secret rect is skipped, never
-- an error). Dev-time, allocates freely: call it once per state, never in a loop.
local CONTROL = { Button = true, CheckButton = true, Slider = true, EditBox = true }
function Steps.Collisions(root, opts)
	opts = opts or {}
	local minGap, tol, slack = opts.minGap or 0, opts.tol or 1, opts.slack or 1
	local items = {}
	local function Rect(obj)
		local l, r, t, b = Plain(obj:GetLeft()), Plain(obj:GetRight()), Plain(obj:GetTop()), Plain(obj:GetBottom())
		if not (l and r and t and b and r > l and t > b) then return end
		-- (Each in its own scale: brought to root's, or what's on a frame scaled down reads as far outside.)
		local from = obj.GetEffectiveScale and obj or obj:GetParent()
		local own, to = Plain(from:GetEffectiveScale()), Plain(root:GetEffectiveScale())
		local k = own and to and to > 0 and own / to or 1
		return l * k, r * k, t * k, b * k
	end
	local function Walk(frame, depth)
		if depth > 12 or not frame:IsShown() then return end
		if CONTROL[frame:GetObjectType()] and frame ~= root then
			local l, r, t, b = Rect(frame)
			-- (A button with no words and nothing drawn on it is a hit area, a row-wide one under the labels:
			-- it shows nothing, so nothing can collide with it.)
			local words = frame.GetText and frame:GetText() or ""
			local drawn = words ~= "" or frame:GetObjectType() == "Slider" or frame:GetObjectType() == "EditBox"
				or (frame.GetNormalTexture and frame:GetNormalTexture() ~= nil) or (frame.GetCheckedTexture and frame:GetCheckedTexture() ~= nil)
			if l and (drawn or opts.hitAreas) then
				items[#items + 1] = { obj = frame, l = l, r = r, t = t, b = b, control = true,
					name = ("%s '%s' [%d-%d x %d-%d]"):format(frame:GetObjectType(), tostring(words ~= "" and words or frame:GetName() or ""),
						l, r, b, t) }
			end
		end
		for i = 1, select("#", frame:GetRegions()) do
			local region = select(i, frame:GetRegions())
			if region:GetObjectType() == "FontString" and region:IsShown() and (region:GetText() or "") ~= "" and not (opts.skip and opts.skip(region)) then
				local text = region:GetText()
				local l, r, t, b = Rect(region)
				if l then
					local item = { obj = region, l = l, r = r, t = t, b = b, name = ("text '%s'"):format(text:sub(1, 24)) }
					-- (Its own width is what the text needs when no width was set: only a set width can cut it.)
					local set, need = Plain(region:GetWidth()), Plain(region:GetStringWidth())
					item.cut = (region.IsTruncated and region:IsTruncated()) or (set and need and region:GetWidth() > 0 and need > set + 1 and region.GetWordWrap
						and not region:GetWordWrap())
					items[#items + 1] = item
				end
			end
		end
		for i = 1, select("#", frame:GetChildren()) do Walk((select(i, frame:GetChildren())), depth + 1) end
	end
	Walk(root, 0)
	local function Inside(item, frame)
		local p = item.obj:GetParent()
		while p do
			if p == frame then return true end
			p = p:GetParent()
		end
	end
	local lines = {}
	for i = 1, #items do
		local a = items[i]
		if a.cut then lines[#lines + 1] = a.name .. " is cut short" end
		for j = i + 1, #items do
			local b = items[j]
			local related = (a.control and Inside(b, a.obj)) or (b.control and Inside(a, b.obj))
				or (a.control and b.control and (Inside(a, b.obj) or Inside(b, a.obj)))
			if not related then
				local dx = math.min(a.r, b.r) - math.max(a.l, b.l)
				local dy = math.min(a.t, b.t) - math.max(a.b, b.b)
				if not a.control and not b.control then dx = dx + minGap end
				if dx > tol and dy > tol then
					lines[#lines + 1] = ("%s and %s %s"):format(a.name, b.name,
						(a.control or b.control or dx > minGap + tol) and "overlap" or "are nearer than " .. minGap)
				end
			end
		end
		if opts.inside then
			local l, r, t, b = Rect(opts.inside)
			if l and (a.l < l - slack or a.r > r + slack or a.t > t + slack or a.b < b - slack) then
				lines[#lines + 1] = a.name .. " reaches outside its frame"
			end
		end
	end
	return lines, #items
end

-- Rhythm: what the eye sees in a card that Collisions can't (2026-12-21, "visual inspect layout issues like
-- overlap, placements"): rows that don't keep one step, a hole between two rows, a lone label that sits low
-- in its card, a thing half out of its card. items: { name, l, r, t, b } each (every visible text and control
-- of the page); box: { l, r, t, b } the card. Rows are the items whose middles are within 6 of each other.
-- Gives a list of lines (empty: clear). opts.stepTol (default 3): how far a step may be from the card's usual
-- one; opts.maxGap (default 44): the biggest step between two rows; opts.centerTol (default 3).
function Steps.RhythmOf(name, box, items, opts)
	opts = opts or {}
	local stepTol, maxGap, centerTol = opts.stepTol or 3, opts.maxGap or 44, opts.centerTol or 3
	local lines, inside = {}, {}
	local cx0, cx1 = box.l, box.r
	for _, item in ipairs(items) do
		local mx, my = (item.l + item.r) / 2, (item.t + item.b) / 2
		if mx >= cx0 and mx <= cx1 and my <= box.t and my >= box.b then
			inside[#inside + 1] = item
			if item.t > box.t + 1 or item.b < box.b - 1 or item.l < cx0 - 1 or item.r > cx1 + 1 then
				lines[#lines + 1] = ("%s: %s reaches outside it"):format(name, item.name)
			end
		end
	end
	if #inside == 0 then return lines end
	table.sort(inside, function(a, b) return (a.t + a.b) > (b.t + b.b) end)
	local rows = {}
	for _, item in ipairs(inside) do
		local middle = (item.t + item.b) / 2
		local row = rows[#rows]
		if row and math.abs(row.middle - middle) <= 6 then
			row.n = row.n + 1
			row.sum = row.sum + middle
			row.middle = row.sum / row.n
		else
			rows[#rows + 1] = { middle = middle, sum = middle, n = 1, name = item.name }
		end
	end
	if #rows == 1 and box.t - box.b < 60 then
		local off = math.abs(rows[1].middle - (box.t + box.b) / 2)
		if off > centerTol then
			lines[#lines + 1] = ("%s: its one row sits %.1f off the middle of its card"):format(name, off)
		end
	end
	if #rows >= 3 then
		local steps = {}
		for i = 2, #rows do steps[#steps + 1] = rows[i - 1].middle - rows[i].middle end
		local sorted = { unpack(steps) }
		table.sort(sorted)
		local usual = sorted[math.ceil(#sorted / 2)]
		for i, step in ipairs(steps) do
			if math.abs(step - usual) > stepTol then
				lines[#lines + 1] = ("%s: the step %s -> %s is %.1f, the card's usual is %.1f"):format(name, rows[i].name, rows[i + 1].name,
					step, usual)
			end
		end
	end
	for i = 2, #rows do
		local step = rows[i - 1].middle - rows[i].middle
		if step > maxGap then
			lines[#lines + 1] = ("%s: a hole of %.1f between %s and %s"):format(name, step, rows[i - 1].name, rows[i].name)
		end
	end
	return lines
end

-- Rhythm over a page: every visible text and control under root, against each card in boxes ({ name, frame }).
-- Gives the lines and how many things it looked at. Dev-time, allocates freely: once per state.
function Steps.Rhythm(root, boxes, opts)
	local items = {}
	local function Rect(obj)
		local l, r, t, b = Plain(obj:GetLeft()), Plain(obj:GetRight()), Plain(obj:GetTop()), Plain(obj:GetBottom())
		if l and r and t and b and r > l and t > b then return l, r, t, b end
	end
	local function Walk(frame, depth)
		if depth > 12 or not frame:IsShown() then return end
		if CONTROL[frame:GetObjectType()] and frame ~= root then
			local words = frame.GetText and frame:GetText() or ""
			local l, r, t, b = Rect(frame)
			if l and words ~= "" then
				items[#items + 1] = { name = ("'%s'"):format(tostring(words):sub(1, 18)), l = l, r = r, t = t, b = b }
			end
			-- (A number box's rounded well is drawn bigger than the box: it must sit inside its card too.)
			local well = frame.roundWell
			if well and well:IsShown() then
				local wl, wr, wt, wb = Rect(well)
				if wl then items[#items + 1] = { name = "number box", l = wl, r = wr, t = wt, b = wb } end
			end
		end
		for i = 1, select("#", frame:GetRegions()) do
			local region = select(i, frame:GetRegions())
			if region:GetObjectType() == "FontString" and region:IsShown() and (region:GetText() or "") ~= "" then
				local l, r, t, b = Rect(region)
				if l then items[#items + 1] = { name = ("'%s'"):format(region:GetText():sub(1, 18)), l = l, r = r, t = t, b = b } end
			end
		end
		for i = 1, select("#", frame:GetChildren()) do Walk((select(i, frame:GetChildren())), depth + 1) end
	end
	Walk(root, 0)
	local lines = {}
	for _, each in ipairs(boxes) do
		local frame = each[2]
		if frame and frame:IsShown() then
			-- (A card in opts.loose has no one step to keep: its number is the biggest step allowed.)
			local loose = opts and opts.loose and opts.loose[each[1]]
			local eachOpts = opts
			if loose then
				eachOpts = { stepTol = 1000, maxGap = loose, centerTol = opts.centerTol }
			end
			local l, r, t, b = Rect(frame)
			if l then
				for _, line in ipairs(Steps.RhythmOf(each[1], { l = l, r = r, t = t, b = b }, items, eachOpts)) do lines[#lines + 1] = line end
			end
		end
	end
	return lines, #items
end

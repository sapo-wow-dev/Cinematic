-- /cine debug partyflicker [steps]: one run looking for party frames that
-- flicker (a player's report 2026-11-17, with DaylightUI among their addons).
-- Steps 1 to 6 change no saved settings. Watches every party frame it can find (the game's,
-- the raid-style ones and other addons' such as DaylightUI's) at every frame
-- drawn: its own alpha, its alpha on screen, shown or not, and our fade. Each
-- change goes to the log, and so does every SetAlpha an addon makes on a
-- frame we fade (with the line of code that made it) and every one of ours,
-- the raid aura settings (raidFramesDisplayBuffs...) changing, a screenshot
-- every 5 seconds and a verdict per step: PASS when steady, FAIL when it
-- flickers (gone then back within a second) or its alpha is set back and
-- forth (ours straight after an addon's, over 20 times).
-- (2026-11-19, after a run where DaylightUI dimmed with plain SetAlpha only:
-- its repaints are counted by kind, plain or SetAlphaFromBoolean (secret),
-- an addon's or ours logged only when the value changes, each party unit's
-- dead / ghost / in range logged as it changes, and a step 5 for a member
-- who's dead and far off, the player's clip.)
-- A kit test (Dev/TestKit.lua): the test turns CineMode off or on for each
-- step itself (back as it was after); not in a party = each step SKIPs.
--   1 still  CineMode off, standing still
--   2 cine   CineMode on, standing still
--   3 range  CineMode on, a member walks out of range and back
--   4 fight  CineMode on, a fight with the party close by
--   5 ghost  CineMode on, a member dead far from you (or you, released)
--   6 hidden CineMode on, the raid-style frames hidden: a fight with your group (retail: a follower dungeon)
--   7 join      you join a group: how the game counts it in, and that each step of it is you joining
--   8 changes   in that group, hidden frames: each kind of change with its tick on, off, the page off, a set time
--   9 invite    you invite someone (you start a group), then they invite you (you join one): a second player
--   10 backup   hidden frames come all the way back up: three fade times, then as a fight starts (B228)
-- "partyflicker 3 5": only those. Into CinematicDB.partyFlickerTestLog.
-- Dev copy only (CinematicDev.toc).
local _, ns = ...

local READ = 5          -- seconds to read the step
local SHOT_EVERY = 5    -- seconds between screenshots
local FLICKER_GAP = 1   -- gone and back within this many seconds = a flicker
local MAX_LINES = 400   -- change lines logged per step (counted past that)
local GROUPS = { party = true, raidplayers = true, raidpets = true }
local CVARS = { raidframesdisplaybuffs = true, raidframesdisplaydebuffs = true, usecompactpartyframes = true,
	raidoptiondisplaypets = true }
local ADDONS = { "DaylightUI", "DaylightUI_UnitFrames", "ElvUI", "EllesmereUI", "EllesmereUIUnitFrames", "FlareUI",
	"Grid2", "VuhDo", "Cell", "ShadowedUnitFrames", "PitBull4", "Aptechka" }

local STEPS = {
	{ key = "still", length = 30, cine = false, say = "CINEMODE OFF: in a party, stand still, mouse away " ..
		"from your frames. Watch the party frames: do they blink?" },
	{ key = "cine", length = 30, cine = true, say = "CINEMODE ON: stand still, mouse away from your " ..
		"frames. Watch the party frames: do they blink?" },
	{ key = "range", length = 40, cine = true, say = "OUT OF RANGE: CineMode on, walk far from a party " ..
		"member (or have them walk off), then back. Watch their frame" },
	{ key = "fight", length = 40, cine = true, say = "FIGHT: CineMode on, start a fight with your party " ..
		"close by, keep it going. Watch the party frames" },
	{ key = "ghost", length = 60, cine = true, say = "DEAD: CineMode on, a party member dies far from you " ..
		"(or you die and release). Watch their frames: do they blink?" },
}

local run -- { r, watched, entries, count, scanned, step, oldTrace, unitState, foundAt }
local watcher = CreateFrame("Frame")
local function Log(text) if run and run.r then run.r:Log(text) end end
local function Secret(value) return issecretvalue and issecretvalue(value) or false end
local function Num(value)
	if value == nil then return "nil" end
	if Secret(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Loaded(name)
	local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
	local ok, yes = pcall(isLoaded, name)
	return ok and ns.Flag(yes) and true or false
end
local function Version(name)
	local meta = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
	local ok, version = pcall(meta, name, "Version")
	return ok and version or "?"
end
local function CineOn() return ns.lastCinematic and true or false end

-- The first line of code outside Cinematic (and the game's hook glue) that
-- led here: who set the alpha.
local function Caller()
	local stack = debugstack(3, 12, 0) or ""
	for line in stack:gmatch("[^\n]+") do
		if not line:find("Cinematic", 1, true) and not line:find("%[C%]") and not line:find("hooksecurefunc") then
			return (line:gsub("^%s+", ""):gsub("Interface/AddOns/", ""):sub(1, 140))
		end
	end
	return "?"
end

-- A frame's unit: its key, or the secure attribute (oUF and the like).
local function UnitOf(frame)
	local unit = rawget(frame, "unit") or rawget(frame, "displayedUnit")
	if type(unit) ~= "string" and frame.GetAttribute then
		local ok, value = pcall(frame.GetAttribute, frame, "unit")
		unit = ok and value or nil
	end
	return (type(unit) == "string" and not Secret(unit)) and unit or nil
end

local function Label(frame)
	local ok, name = pcall(frame.GetDebugName, frame)
	return (ok and type(name) == "string") and name or tostring(frame)
end

-- Every party frame: the ones we fade as party or raid members, the game's
-- by name, and any other named frame showing a party unit (an addon's we may
-- not know).
local function AddWatch(frame, entry)
	if type(frame) ~= "table" or type(frame.GetAlpha) ~= "function" or run.watched[frame] then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	run.watched[frame] = { frame = frame, entry = entry, label = Label(frame) }
	run.count = run.count + 1
	if entry then run.entries[entry] = run.watched[frame] end
end

local function FindFrames()
	for _, entry in ipairs(ns.managed or {}) do
		if GROUPS[entry.group] then AddWatch(entry.frame, entry) end
	end
	for i = 1, 4 do AddWatch(_G["PartyMemberFrame" .. i]) end
	for i = 1, 5 do AddWatch(_G["CompactPartyFrameMember" .. i]) end
	local holder = _G.PartyFrame
	if holder and not (holder.IsForbidden and holder:IsForbidden()) then
		for _, child in ipairs({ holder:GetChildren() }) do
			if child ~= _G.CompactPartyFrame and UnitOf(child) then AddWatch(child) end
		end
	end
	if run.scanned then return end
	run.scanned = true
	-- (Once: other addons' party frames, by a party unit on a named frame.)
	for name, value in pairs(_G) do
		if type(name) == "string" and type(value) == "table" and not name:find("^Cinematic")
			and name:lower():find("party", 1, true) and type(value.GetObjectType) == "function" then
			local ok, kind = pcall(value.GetObjectType, value)
			if ok and (kind == "Button" or kind == "Frame") then
				local unit = UnitOf(value)
				if unit and unit:find("^party%d") then AddWatch(value) end
			end
		end
	end
end

-- (Every SetAlpha an addon makes on a frame we fade, and every one of ours:
-- through the alpha trace's hook, which stays as it was.)
local function Trace(entry, what, value)
	local step = run and run.step
	local watch = step and step.recording and run.entries[entry]
	local now = GetTime()
	if not watch then return end
	if what == "ours" then
		step.ours = (step.ours or 0) + 1
	else
		step.theirs = (step.theirs or 0) + 1
		local kind = what == "SetAlphaFromBoolean" and "secret" or "plain"
		step[kind] = (step[kind] or 0) + 1
		watch[kind] = (watch[kind] or 0) + 1
		-- (Ours straight after theirs, again and again: a tug of war.)
		if watch.lastOurs and now - watch.lastOurs < 0.05 then step.tugs = (step.tugs or 0) + 1 end
	end
	if what == "ours" then watch.lastOurs = now end
	-- (Logged when it changes: the same value 5 times a second filled the log.)
	local said = what .. " " .. Num(value)
	if watch["last" .. (what == "ours" and "Ours" or "Theirs")] == said then return end
	watch["last" .. (what == "ours" and "Ours" or "Theirs")] = said
	step.lines = (step.lines or 0) + 1
	if step.lines <= MAX_LINES then
		Log(("%s %.2fs %s %s %s (fade %s, base %s)%s"):format(step.key, now - step.at, watch.label, what,
			Num(value), Num(entry.alpha), Num(entry.baseAlpha), what == "ours" and "" or (" by " .. Caller())))
	end
end

-- Each party unit's state (dead, ghost, connected, in range), logged as it
-- changes; a secret answer says so.
local function Ask(fn, ...)
	if type(fn) ~= "function" then return "?" end
	local ok, a, b = pcall(fn, ...)
	if not ok then return "error" end
	if Secret(a) then return "secret" end
	if b ~= nil and not Secret(b) and b ~= true then return "unchecked" end
	return tostring(a)
end
local function SampleUnits(step, now)
	run.unitState = run.unitState or {}
	for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
		if UnitExists(unit) then
			local state = ("dead %s, ghost %s, connected %s, in range %s"):format(Ask(UnitIsDead, unit),
				Ask(UnitIsGhost, unit), Ask(UnitIsConnected, unit),
				unit == "player" and "-" or Ask(UnitInRange, unit))
			if state ~= run.unitState[unit] then
				run.unitState[unit] = state
				Log(("%s %.2fs unit %s: %s"):format(step.key, now - step.at, unit, state))
			end
		end
	end
end

-- One look at each frame, every frame drawn.
local function Sample(step, now)
	for frame, watch in pairs(run.watched) do
		local okA, alpha = pcall(frame.GetAlpha, frame)
		local okE, drawn = pcall(frame.GetEffectiveAlpha, frame)
		local visible = frame:IsVisible() and true or false
		local entry = watch.entry
		local state = ("%s, alpha %s, drawn %s, unit %s%s"):format(visible and "shown" or "hidden",
			okA and Num(alpha) or "?", okE and Num(drawn) or "?", tostring(UnitOf(frame)),
			entry and (", fade %s, applied %s"):format(Num(entry.alpha), Num(entry.applied)) or ", not faded by us")
		if state ~= watch.last then
			if watch.last then step.changes = (step.changes or 0) + 1 end
			watch.last = state
			step.lines = (step.lines or 0) + 1
			if step.lines <= MAX_LINES then
				Log(("%s %.2fs %s %s"):format(step.key, now - step.at, watch.label, state))
			end
		end
		-- (Up: shown and drawn over a fifth; secret counts as up, and so does
		-- none at all: a frame under a secret alpha gets no effective alpha,
		-- the game's raid-style party frames on Forever. A flicker: gone then
		-- back within FLICKER_GAP.)
		local up = visible and (not okE or type(drawn) ~= "number" or Secret(drawn) or drawn > 0.2)
		if watch.up ~= nil and up ~= watch.up then
			if up and watch.downAt and now - watch.downAt <= FLICKER_GAP then
				step.flickers = (step.flickers or 0) + 1
				watch.flickers = (watch.flickers or 0) + 1
				Log(("%s FLICKER %d: %s back after %.2fs"):format(step.key, step.flickers, watch.label,
					now - watch.downAt))
			elseif not up then
				watch.downAt = now
			end
		end
		watch.up = up
	end
end

-- Each frame drawn while a step records.
local function OnUpdate()
	local step = run and run.step
	if not (step and step.recording) then return end
	local now = GetTime()
	step.fighting = step.fighting or InCombatLockdown()
	-- (New frames as the group changes: a cheap look each second.)
	if now - (run.foundAt or 0) >= 1 then
		run.foundAt = now
		FindFrames()
	end
	Sample(step, now)
	if now - (step.unitsAt or 0) >= 0.25 then
		step.unitsAt = now
		SampleUnits(step, now)
	end
end

local function OnEvent(_, event, name, value)
	if not run then return end
	if event == "CVAR_UPDATE" and type(name) == "string" and CVARS[name:lower()] then
		Log(("setting %s = %s%s"):format(name, tostring(value), run.step and (" (step " .. run.step.key .. ")") or ""))
	elseif event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_ENTERING_WORLD" or event == "GROUP_FORMED"
		or event == "GROUP_JOINED" or event == "PARTY_LEADER_CHANGED" then
		Log(("%s, group of %d, you lead it: %s"):format(event, GetNumGroupMembers(), Ask(UnitIsGroupLeader, "player")))
	elseif event == "GROUP_ROSTER_UPDATE" then
		Log(("group changed: %d members%s"):format(GetNumGroupMembers(), run.step and (" (step " .. run.step.key .. ")") or ""))
	end
end

-- The watch on, the alpha trace hooked (setup); both off (the end).
local function Start(r)
	run = { r = r, watched = {}, entries = {}, count = 0 }
	run.oldTrace = ns.AlphaTrace
	local old = run.oldTrace
	ns.AlphaTrace = function(entry, what, value)
		if old then old(entry, what, value) end
		pcall(Trace, entry, what, value)
	end
	watcher:RegisterEvent("CVAR_UPDATE")
	watcher:RegisterEvent("GROUP_ROSTER_UPDATE")
	for _, each in ipairs({ "GROUP_FORMED", "GROUP_JOINED", "PARTY_LEADER_CHANGED" }) do watcher:RegisterEvent(each) end
	watcher:RegisterEvent("PLAYER_LEAVING_WORLD")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:SetScript("OnEvent", OnEvent)
	watcher:SetScript("OnUpdate", function()
		local ok, err = pcall(OnUpdate)
		if not ok then
			Log("error: " .. tostring(err))
			if run then run.step = nil end
		end
	end)
end
local function Stop()
	watcher:SetScript("OnUpdate", nil)
	watcher:UnregisterAllEvents()
	if not run then return end
	for _, watch in pairs(run.watched) do
		if watch.flickers then Log(("frame %s flickered %d times"):format(watch.label, watch.flickers)) end
		if watch.plain or watch.secret then
			Log(("frame %s repainted by its addon: plain %d, secret %d"):format(watch.label, watch.plain or 0,
				watch.secret or 0))
		end
	end
	ns.AlphaTrace = run.oldTrace
	run = nil
end

local function Verdict(r, step)
	if run.count == 0 then return r:Fail(("%s: no party frames found (in a party?)"):format(step.key)) end
	local fight = step.spec.key ~= "fight" and step.fighting and ", a fight came in" or ""
	local churn = ("addon SetAlpha %d (plain %d, secret %d), ours %d, back to back %d, state changes %d"):format(
		step.theirs or 0, step.plain or 0, step.secret or 0, step.ours or 0, step.tugs or 0, step.changes or 0)
	if (step.flickers or 0) > 0 then
		return r:Fail(("%s: FLICKERED %d times (%s%s)"):format(step.key, step.flickers, churn, fight))
	end
	if (step.tugs or 0) > 20 then
		return r:Fail(("%s: no flicker seen, but alpha set back and forth (%s%s)"):format(step.key, churn, fight))
	end
	r:Pass(("%s: steady (%s%s), %d screenshots"):format(step.key, churn, fight, step.shots or 0))
end

local function Step(spec)
	return function(r)
		if not run then Start(r) end
		run.r = r
		if not IsInGroup() then return r:Skip("not in a party") end
		-- (CineMode as the step wants it: the test switches it.)
		r:Keep("cineWas", CineOn())
		if CineOn() ~= spec.cine and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
		local step = { key = spec.key, spec = spec }
		run.step = step
		r:Sleep(READ)
		FindFrames()
		-- (Each step logs its first values again.)
		for _, watch in pairs(run.watched) do watch.lastTheirs, watch.lastOurs = nil, nil end
		run.unitState = nil
		Log(("%s start: %d frames watched, CineMode %s, party frames %s"):format(step.key, run.count,
			tostring(CineOn()), ns.RaidStyleParty and (ns.RaidStyleParty() and "raid style" or "normal") or "?"))
		step.at, step.recording = GetTime(), true
		local stop = step.at + spec.length
		while GetTime() < stop do
			r:Sleep(math.max(0.1, math.min(SHOT_EVERY - 2.7, stop - GetTime())))
			if GetTime() >= stop then break end
			step.shots = (step.shots or 0) + 1
			r:Shot(("%s %d: the party frames"):format(step.key, step.shots))
		end
		step.recording = false
		run.step = nil
		Verdict(r, step)
	end
end

-- Step 6, "hidden" (a player's report, 2026-12-12, v2.1.55): a raid-style
-- tile CineMode hides shows ~0.3 s while you're out of a fight, mostly when
-- that member is in one. The game's CompactUnitFrame_UpdateCenterStatusIcon
-- ends with frame:SetAlpha(1, or 0.5 out of range) and UNIT_FLAGS calls it (a
-- member starting or ending a fight); ours goes back on only at the next
-- whole frames pass (offline: Tools/offline/raidtileputback.lua, 0.15-3.4 s).
-- Each write that isn't ours on a hidden tile is timed till ours is back, by a
-- hook on the tile's SetAlpha / SetAlphaFromBoolean (its GetAlpha reads secret
-- on Forever). First stand-in writes, then the game's own. In each part's
-- second half the test itself sets 0 straight back (atOnce): does that hold?
local tiles = { hooked = {}, up = {}, done = {}, lastEvent = {}, zeroAt = {}, on = false }
function tiles.Entry(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame and not entry.removed then return entry end
	end
end
function tiles.Find()
	local found = {}
	for i = 1, 5 do
		local frame = _G["CompactPartyFrameMember" .. i]
		if frame and not (frame.IsForbidden and frame:IsForbidden()) and ns.Flag(frame:IsVisible()) and UnitOf(frame)
			and tiles.Entry(frame) then
			found[#found + 1] = frame
		end
	end
	return found
end
-- (Who wrote it: the first line outside Cinematic. The stack can be secret.)
function tiles.Writer()
	local stack = debugstack(4, 12, 0)
	if Secret(stack) then return "a secret stack" end
	for line in (stack or ""):gmatch("[^\n]+") do
		if not line:find("Cinematic", 1, true) and not line:find("[C]", 1, true) then
			return (line:gsub("^%s+", ""):gsub("Interface/AddOns/", ""):sub(1, 110))
		end
	end
	return "the test"
end
function tiles.Wrote(frame, value, bool)
	if not tiles.on then return end
	local entry = tiles.Entry(frame)
	if not entry or entry.alpha > 0 then return end
	local now, unit = GetTime(), UnitOf(frame)
	if not bool and not Secret(value) and value == 0 then
		local up = tiles.up[frame]
		tiles.zeroAt[frame] = now
		if up then
			tiles.up[frame] = nil
			up.shown = now - up.at
			tiles.done[#tiles.done + 1] = up
			Log(("  hidden: %s (%s) back to 0 after %.3f s"):format(Label(frame), tostring(unit), up.shown))
		end
		return
	end
	local up = tiles.up[frame]
	if not up then
		local event = tiles.lastEvent[unit or ""]
		up = { at = now, unit = unit, part = tiles.part,
			theirs = unit and ns.Flag(UnitAffectingCombat(unit)) and true or false, yours = InCombatLockdown() }
		tiles.up[frame] = up
		Log(("  hidden: %s (%s) written %s by %s | their fight %s, yours %s, last event %s"):format(Label(frame),
			tostring(unit), bool and "a secret bool" or Num(value), tiles.Writer(), tostring(up.theirs),
			tostring(up.yours), event and ("%s %.2f s ago"):format(event.name, now - event.at) or "none"))
	end
	-- (Cinematic's own hook runs before this one: its 0 came before the write
	-- it answers is seen here, so the frame itself is read. Secret even then:
	-- our 0 in this same moment says it.)
	local drawn = frame:GetAlpha()
	local how = not Secret(drawn) and drawn == 0 and "read 0" or Secret(drawn) and tiles.zeroAt[frame] == now and "secret, 0 written"
	tiles.zeroAt[frame] = nil -- (each write needs a 0 of its own)
	if how then
		tiles.up[frame] = nil
		up.shown = now - up.at
		tiles.done[#tiles.done + 1] = up
		Log(("  hidden: already back to 0 in the same call (%s)"):format(how))
	end
end
function tiles.Hook(frame)
	if tiles.hooked[frame] then return end
	tiles.hooked[frame] = true
	hooksecurefunc(frame, "SetAlpha", function(self, value) tiles.Wrote(self, value, false) end)
	if type(frame.SetAlphaFromBoolean) == "function" then
		hooksecurefunc(frame, "SetAlphaFromBoolean", function(self) tiles.Wrote(self, nil, true) end)
	end
end
-- (The longest of a part's writes, how many, and how many of those with them in a fight, you out of it.)
function tiles.Sum(part)
	local count, worst, report = 0, 0, 0
	for _, up in ipairs(tiles.done) do
		if up.part == part then
			count, worst = count + 1, math.max(worst, up.shown or 99)
			if up.theirs and not up.yours then report = report + 1 end
		end
	end
	return count, worst, report
end
tiles.events = CreateFrame("Frame")
tiles.events:SetScript("OnEvent", function(_, event, unit)
	if type(unit) == "string" and not Secret(unit) and unit:find("^party%d$") then
		tiles.lastEvent[unit] = { name = event, at = GetTime() }
	end
end)
function tiles.Stop()
	-- (One still up as it ends counts for as long as it has shown.)
	for frame, up in pairs(tiles.up) do
		up.shown = GetTime() - up.at
		tiles.done[#tiles.done + 1] = up
		tiles.up[frame] = nil
	end
	tiles.on = false
	tiles.events:UnregisterAllEvents()
end
function tiles.Settled()
	for _, frame in ipairs(tiles.Find()) do
		local entry = tiles.Entry(frame)
		if entry and entry.alpha > 0 then return false end
	end
	return next(tiles.up) == nil
end

local function HiddenStep(r)
	if not run then Start(r) end
	run.r = r
	if not (ns.db.frameForce and ns.RefreshFrameForce) then return r:Fail("the Players row can't be hidden here") end
	if #tiles.Find() < 2 then
		r:WaitFor("Join a party, raid-style party frames on (on retail, a follower dungeon works). It goes on by itself.",
			{ check = function() return #tiles.Find() >= 2 end, buttons = { "Can't do it" } })
	end
	local members = tiles.Find()
	if #members < 2 then return r:Skip("no party with raid-style frames") end
	r:Keep("cineWas", CineOn())
	if not CineOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r:Keep("force:raidplayers", ns.db.frameForce.raidplayers)
	ns.db.frameForce.raidplayers = "hide"
	if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = GetTime() end
	ns.RefreshFrameForce()
	for _, frame in ipairs(members) do tiles.Hook(frame) end
	tiles.done, tiles.up, tiles.lastEvent = {}, {}, {}
	for _, event in ipairs({ "UNIT_FLAGS", "UNIT_PHASE", "UNIT_IN_RANGE_UPDATE", "UNIT_AURA", "UNIT_CONNECTION" }) do
		pcall(tiles.events.RegisterEvent, tiles.events, event)
	end
	local readable = members[2]:GetAlpha()
	r:Log(("%d tiles, CineMode %s, Heal Vision %s, BetterBlizzFrames %s, a tile's alpha reads %s"):format(#members,
		tostring(CineOn()), tostring(ns.HealVisionActive and ns.HealVisionActive()), tostring(Loaded("BetterBlizzFrames")),
		Num(readable)))
	local till = GetTime() + 8
	r:WaitFor("Hands off, mouse away from the party frames: hiding them", { handsOff = true, seconds = 8,
		check = function() return tiles.Settled() or GetTime() > till end })
	if not tiles.Settled() then return r:Fail("the tiles didn't hide in 8 s") end
	r:Shot("the party frames hidden")
	-- The stand-in writes: one tile, at uneven moments, as the game's SetAlpha(1).
	r:Prompt("Hands off, stand still about 15 s: the test sets a hidden party frame up, as the game does", nil, 15, nil, true)
	tiles.on, tiles.part = true, "stand-in"
	local tile = members[2]
	for try = 1, 6 do
		r:Sleep(1.3 + (try * 0.37) % 1)
		tile:SetAlpha(1)
		local stop = GetTime() + 6
		while tiles.up[tile] and GetTime() < stop do r:Sleep(0.05) end
	end
	local count, worst = tiles.Sum("stand-in")
	r:Verdict(count >= 6 and worst == 0, ("stand-in: a hidden frame set up goes back at once (%d writes, 6 the test's, longest shown %.2f s)")
		:format(count, worst))
	-- The game's own, in a fight. (You may be in it too, as in a follower dungeon: each write's
	-- line says so. A follower's fight can read secret: a write of the game's counts as the start.)
	tiles.part = "game"
	local function Fighting()
		if InCombatLockdown() then return true end
		for _, frame in ipairs(tiles.Find()) do
			local unit = UnitOf(frame)
			if unit and unit ~= "player" and ns.Flag(UnitAffectingCombat(unit)) then return true end
		end
		return false
	end
	local function Writes()
		local n = tiles.Sum("game")
		return n > 0
	end
	local _, label = r:WaitFor("Start a fight with your group. It goes on by itself.",
		{ check = function() return Fighting() or Writes() end, buttons = { "Can't do it" } })
	if label == "Can't do it" then
		tiles.Stop()
		return r:Skip("no fight")
	end
	local last = GetTime() + 60
	r:WaitFor("Fight it to the end. It goes on by itself (a minute at most).", { handsOff = true, seconds = 60,
		check = function() return (Writes() and not Fighting()) or GetTime() > last end })
	r:Sleep(3)
	tiles.Stop()
	local report
	count, worst, report = tiles.Sum("game")
	if count == 0 then
		r:Skip("the game wrote no hidden tile's alpha in the fight")
	else
		r:Verdict(worst == 0, ("in a fight: a hidden frame stays hidden (%d writes, %d with them in a fight and you out of it, longest shown %.2f s)")
			:format(count, report, worst))
	end
	-- Shown again: back up, and the game's again (nothing of ours written over it).
	ns.db.frameForce.raidplayers = "show"
	if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = GetTime() end
	ns.RefreshFrameForce()
	local stop = GetTime() + 6
	local function Up()
		for _, frame in ipairs(tiles.Find()) do
			local entry, alpha = tiles.Entry(frame), frame:GetAlpha()
			if entry.alpha < 1 or (not Secret(alpha) and alpha < 0.45) then return false end
		end
		return #tiles.Find() > 0
	end
	while not Up() and GetTime() < stop do r:Sleep(0.1) end
	r:Sleep(0.5)
	r:Verdict(Up(), ("shown again: all %d frames back up"):format(#tiles.Find()))
	r:Shot("the party frames back up")
end

-- Steps 7 to 9: Party & Raid's Show Advanced (2026-12-13; offline:
-- Tools/offline/grouprevealmatrix.lua). Only joining the group is yours: the
-- other changes are sizes handed to ns.GroupSizeNow, as the game's event does.
local reveal = { TICKS = { "groupRevealYouStart", "groupRevealYouJoin", "groupRevealJoins", "groupRevealLeaves" } }
function reveal.Defaults(r)
	for _, key in ipairs(reveal.TICKS) do r:Set(key, true) end
	r:Set("handleGroupReveal", true)
	r:Set("groupRevealTime", 0)
	r:Set("hoverGroups", nil) -- (the ones Cinematic comes with: the party and raid frames have the event)
end
function reveal.Unticked()
	local groups = ns.CopyHoverGroups()
	for _, group in ipairs(groups) do
		if group.triggers then group.triggers.roster = nil end
	end
	return groups
end
-- (Each call to ns.GroupSizeNow, till reveal.Unwatch.)
function reveal.Watch(r)
	reveal.was = reveal.was or ns.GroupSizeNow
	reveal.calls = {}
	local was, calls = reveal.was, reveal.calls
	ns.GroupSizeNow = function(size)
		local key, shown = was(size)
		calls[#calls + 1] = { at = GetTime(), size = size, key = key, shown = shown }
		if key then
			local leads, queued = UnitIsGroupLeader("player"), IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE or 2)
			r:Log(("the group is %s now: %s, %s (you lead it: %s, a queued one: %s)"):format(tostring(size), key,
				shown and "brings them up" or "nothing", Secret(leads) and "secret" or tostring(leads),
				Secret(queued) and "secret" or tostring(queued)))
		end
		return key, shown
	end
end
function reveal.Unwatch()
	if reveal.was then ns.GroupSizeNow, reveal.was = reveal.was, nil end
end
function reveal.Hide(r)
	r:Keep("cineWas", CineOn())
	if not CineOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	for _, key in ipairs({ "mouseover", "handleFrames", "showInParty", "showInRaid" }) do
		if ns.db[key] ~= true then r:Set(key, true) end
	end
	-- (The raid page's Players row off wherever you are, so CineMode hides the members.)
	for _, list in ipairs({ "cineShow", "groupShow", "instanceShow", "worldShow", "cityShow" }) do
		local copy = {}
		for key, value in pairs(ns.db[list] or {}) do copy[key] = value end
		copy.raidplayers = false
		r:Set(list, copy)
	end
end
function reveal.Join(r)
	reveal.Defaults(r)
	reveal.Hide(r)
	reveal.Watch(r)
	local function In() return GetNumGroupMembers() >= 3 and #tiles.Find() >= 2 end
	if IsInGroup() then
		r:WaitFor("Leave your group first. It goes on by itself.", { check = function() return not IsInGroup() end })
	end
	local _, label = r:WaitFor("Join a follower dungeon (Group Finder). It goes on by itself once you're in.",
		{ check = In, buttons = { "Can't do it" } })
	if label == "Can't do it" then
		reveal.Unwatch()
		return r:Skip("no group joined")
	end
	r:Prompt("Hands off, mouse away from the party frames: the rest of the group may still be counted in", nil, 8, nil, true)
	r:Sleep(8)
	reveal.Unwatch()
	local first, last, joins, others = nil, nil, 0, 0
	for _, call in ipairs(reveal.calls) do
		if call.key then
			first, last = first or call.at, call.at
			if call.key == "groupRevealYouJoin" then joins = joins + 1 else others = others + 1 end
		end
	end
	r:Verdict(joins > 0 and others == 0, ("you joining counts as you joining: %d steps over %.2f s, %d taken for someone else")
		:format(joins + others, (last or 0) - (first or 0), others))
	-- (qe944's shot of the members hidden had one tile up, "Ash": every tile up now, whose, which row's.)
	for _, kind in ipairs({ "Member", "Pet" }) do
		for i = 1, 5 do
			local frame = _G["CompactPartyFrame" .. kind .. i]
			if frame and not (frame.IsForbidden and frame:IsForbidden()) and ns.Flag(frame:IsVisible()) then
				local entry, unit = tiles.Entry(frame), UnitOf(frame)
				local name = unit and UnitName(unit)
				r:Log(("%s%d: %s %s, row %s, fade %s"):format(kind, i, tostring(unit),
					Secret(name) and "secret" or tostring(name), entry and tostring(entry.group) or "not ours",
					entry and Num(entry.alpha) or "-"))
			end
		end
	end
	r:Shot("the party frames after joining")
end
-- Step 10: the same two players, each inviting once. Every step of a group
-- forming must count by who invited; the events the game sends are logged by the watch.
function reveal.Formed(r, asked, want, label)
	if IsInGroup() then
		r:WaitFor(("Leave your group (%s). It goes on by itself."):format(label), { check = function() return not IsInGroup() end })
		r:Sleep(1)
	end
	reveal.Watch(r)
	local _, picked = r:WaitFor(asked, { check = function() return GetNumGroupMembers() >= 2 end,
		buttons = { "Can't do it" } })
	if picked ~= "Can't do it" then r:Sleep(3) end
	reveal.Unwatch()
	if picked == "Can't do it" then r:Skip(label .. ": no second player") return false end
	local right, wrong = 0, 0
	for _, call in ipairs(reveal.calls) do
		if call.key == want then right = right + 1 elseif call.key then wrong = wrong + 1 end
	end
	r:Verdict(right > 0 and wrong == 0, ("%s: %d steps, %d taken for something else"):format(label, right + wrong, wrong))
	return true
end
function reveal.Invite(r)
	reveal.Defaults(r)
	if not reveal.Formed(r, "Invite another player, and have them accept. It goes on by itself.", "groupRevealYouStart",
		"you invite someone: you starting a group") then return end
	reveal.Formed(r, "Now have them invite you, and accept. It goes on by itself.", "groupRevealYouJoin",
		"someone invites you: you joining a group")
end
-- How long the first member's fade is up after a change (our own number: the frame's alpha can read secret).
function reveal.Time(r, size, wait)
	local tile = tiles.Find()[2]
	local entry = tile and tiles.Entry(tile)
	if not entry then return nil end
	local key = ns.GroupSizeNow(size)
	local start, up, peak = GetTime(), 0, 0
	while GetTime() - start < wait do
		r:Sleep(0.05)
		peak = math.max(peak, entry.alpha)
		if entry.alpha > 0.02 then up = GetTime() - start elseif peak > 0.9 then break end
	end
	return peak, up, key
end
function reveal.Changes(r)
	if #tiles.Find() < 2 then return r:Skip("no party with raid-style frames") end
	reveal.Defaults(r)
	reveal.Hide(r)
	r:Prompt("Hands off about a minute, out of fights, mouse away from the party frames", nil, 75, nil, true)
	local size = GetNumGroupMembers()
	local function Settle()
		local stop = GetTime() + 15
		while not tiles.Settled() and GetTime() < stop do r:Sleep(0.1) end
		return tiles.Settled()
	end
	if not Settle() then
		local entry = tiles.Entry(tiles.Find()[2])
		return r:Fail(("the party frames didn't hide in 15 s (fade %s): nothing can be told"):format(
			entry and Num(entry.alpha) or "?"))
	end
	r:Shot("the party frames hidden")
	-- (Each: its name, the size the group goes to, what's set, whether they come up.)
	local base
	local function Try(name, to, want, wait)
		local peak, up, key = reveal.Time(r, to, wait or 12)
		if not peak then return r:Fail(name .. ": no party frame to read") end
		r:Verdict((peak > 0.9) == want, ("%s: %s (%s, fade to %.2f, up %.1f s)"):format(name,
			want and "they come up" or "they stay hidden", tostring(key), peak, up))
		Settle()
		return up
	end
	base = Try("someone leaves", size - 1, true)
	Try("someone joins", size, true)
	r:Set("groupRevealLeaves", false)
	Try("someone leaves, unticked", size - 1, false, 2.5)
	r:Set("groupRevealLeaves", true)
	r:Set("groupRevealJoins", false)
	Try("someone joins, unticked", size, false, 2.5)
	r:Set("groupRevealJoins", true)
	r:Set("handleGroupReveal", false)
	Try("the page off, someone leaves", size - 1, false, 2.5)
	r:Set("handleGroupReveal", true)
	r:Set("groupRevealTime", 8)
	local long = Try("8 seconds set, someone joins", size, true, 20)
	if base and long then
		r:Verdict(long > base + 2, ("the set time holds them longer (%.1f s, %.1f s without)"):format(long, base))
	end
	r:Set("groupRevealTime", 0)
end

-- Step 10, "backup" (B228, a player 2026-12-27: party frames at 25% through a
-- fight): a member whose alpha reads secret kept our last fade step. The last
-- write on each frame is kept by a hook: once up it must be the member's own
-- (secret, a secret bool, or a plain 1, 0.5 or base), never a step of ours.
-- Offline: Tools/offline/raidtilebackup.lua, partybackupkit.lua.
local back = { last = {}, hooked = {}, LISTS = { "cineShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"groupShow", "instanceShow", "worldShow", "cityShow" } }
function back.Hook(frame)
	if back.hooked[frame] then return end
	back.hooked[frame] = true
	back.last[frame] = {}
	hooksecurefunc(frame, "SetAlpha", function(self, value)
		local last = back.last[self]
		last.bool, last.value = false, value
	end)
	if type(frame.SetAlphaFromBoolean) == "function" then
		hooksecurefunc(frame, "SetAlphaFromBoolean", function(self) back.last[self].bool = true end)
	end
end
-- (Whether each frame ended at its own alpha, each one's line in the log.)
function back.Check(r, label)
	local good, count, secrets = 0, 0, 0
	for _, frame in ipairs(tiles.Find()) do
		local entry, last = tiles.Entry(frame), back.last[frame]
		if entry and last then
			count = count + 1
			if Secret(frame:GetAlpha()) then secrets = secrets + 1 end
			local own = last.bool or Secret(last.value)
			if not own and type(last.value) == "number" then
				for _, right in ipairs({ 1, 0.5, entry.baseAlpha or 1 }) do
					own = own or math.abs(last.value - right) < 0.005
				end
			end
			own = own and entry.alpha == 1
			if own then good = good + 1 end
			r:Log(("  %s: %s (%s) fade %s, last set %s, reads %s: %s"):format(label, Label(frame), tostring(UnitOf(frame)),
				Num(entry.alpha), last.bool and "a secret bool" or Num(last.value), Num(frame:GetAlpha()),
				own and "its own" or "NOT its own"))
		end
	end
	r:Verdict(count >= 2 and good == count, ("%s: %d of %d frames all the way up (%d read secret)"):format(label, good,
		count, secrets))
	return secrets
end
function back.Force(state)
	ns.db.frameForce.raidplayers = state
	if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
function back.Wait(r, seconds, check)
	local stop = GetTime() + seconds
	while not check() and GetTime() < stop do r:Sleep(0.05) end
	return check()
end
function back.AllUp()
	local found = tiles.Find()
	for _, frame in ipairs(found) do
		local entry = tiles.Entry(frame)
		if not entry or entry.alpha < 1 then return false end
	end
	return #found >= 2
end
function back.Holder()
	local holder = _G.CompactPartyFrame
	return holder and not (holder.IsForbidden and holder:IsForbidden()) and holder or nil
end
function back.Step(r)
	if not (ns.db.frameForce and ns.RefreshFrameForce) then return r:Fail("the Players row can't be hidden here") end
	if #tiles.Find() < 2 then
		local _, label = r:WaitFor("Join a party, raid-style party frames on (on retail, a follower dungeon works). " ..
			"It goes on by itself.", { check = function() return #tiles.Find() >= 2 end, buttons = { "Can't do it" } })
		if label == "Can't do it" then return r:Skip("no party with raid-style frames") end
	end
	if not ns.TestSteps.Need(r, "outOfFight") then return r:Skip("still in a fight") end
	r:Keep("cineWas", CineOn())
	if not CineOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r:Keep("force:raidplayers", ns.db.frameForce.raidplayers)
	for _, key in ipairs({ "mouseover", "handleFrames", "showInParty", "showInRaid", "raidStylePartySame" }) do
		if ns.db[key] ~= true then r:Set(key, true) end
	end
	r:Set("fadeOutTime", 0.3)
	for _, frame in ipairs(tiles.Find()) do back.Hook(frame) end
	r:Log(("%d frames, CineMode %s, Heal Vision %s, BetterBlizzFrames %s"):format(#tiles.Find(), tostring(CineOn()),
		tostring(ns.HealVisionActive and ns.HealVisionActive()), tostring(Loaded("BetterBlizzFrames"))))
	r:Shot("the party frames before", { behind = back.Holder() })
	r:Prompt("Hands off, mouse away from the party frames: they go and come back a few times", nil, 40, nil, true)
	local secrets = 0
	for _, time in ipairs({ 0.1, 0, 0.2 }) do
		r:Set("fadeInTime", time)
		for try = 1, 2 do
			back.Force("hide")
			if not back.Wait(r, 8, tiles.Settled) then return r:Fail("the frames didn't hide in 8 s") end
			r:Sleep(0.3)
			back.Force("show")
			back.Wait(r, 5, back.AllUp)
			secrets = secrets + back.Check(r, ("fade in %.1f s, time %d"):format(time, try))
		end
		r:Shot(("back up, fade in %.1f s"):format(time), { behind = back.Holder() })
	end
	-- (All plain: the case the player had never came up, so nothing is proven by the checks.)
	if secrets == 0 then r:Skip("no frame's alpha read secret: the player's case didn't come up") end
	-- The player's own case: hidden out of a fight by the rows, up as one starts.
	r:Set("combatFadeInTime", 0.1)
	for _, list in ipairs(back.LISTS) do
		local copy = {}
		for key, value in pairs(ns.db[list] or {}) do copy[key] = value end
		copy.raidplayers = false
		r:Set(list, copy)
	end
	local rules = {}
	for key, value in pairs(ns.db.frameRules or {}) do rules[key] = value end
	rules.raidplayers = nil
	r:Set("frameRules", rules)
	local fight = {}
	for key, value in pairs(ns.db.combatShow or {}) do fight[key] = value end
	fight.raidplayers = true
	r:Set("combatShow", fight)
	back.Force(nil)
	local till = GetTime() + 30
	r:WaitFor("Hands off, mouse away from the party frames: hiding them", { handsOff = true, seconds = 30,
		check = function() return tiles.Settled() or GetTime() > till end })
	if not tiles.Settled() then return r:Fail("the frames didn't hide out of a fight in 30 s: the fight can't tell") end
	r:Shot("hidden before the fight")
	if not ns.TestSteps.Need(r, "fight", { ask = "Start a fight with your group. It goes on by itself." }) then
		return r:Skip("no fight")
	end
	back.Wait(r, 3, back.AllUp)
	back.Check(r, "as the fight starts")
	r:Shot("in the fight", { behind = back.Holder() })
	if InCombatLockdown() then back.Check(r, "later in the fight") end
end

ns.TestKit.Define({
	name = "partyflicker",
	key = "partyFlickerTest",
	title = "Party frames flicker",
	about = "party frames (the game's, raid style, other addons') blinking: CineMode off, on, out of range, fights, dead",
	needs = "In a party (a member who can walk off, fight and die far away for steps 3 to 5)",
	gamepad = false,
	cineMode = true, -- (it switches CineMode for each step itself)
	cvars = { "raidFramesDisplayBuffs", "raidFramesDisplayDebuffs", "useCompactPartyFrames", "raidOptionDisplayPets" },
	files = { "Frames.lua", "Visions/HealVisionFrames.lua", "Support/DaylightUI.lua" },
	context = function()
		local addons = {}
		for _, name in ipairs(ADDONS) do
			if Loaded(name) then addons[#addons + 1] = name .. " " .. Version(name) end
		end
		return ("in group %s (%d); frame addons: %s"):format(tostring(IsInGroup()), GetNumGroupMembers(),
			#addons > 0 and table.concat(addons, ", ") or "none")
	end,
	setup = function(r) Start(r) end,
	finish = function() Stop() reveal.Unwatch() end,
	putBack = function(extra)
		Stop()
		tiles.Stop()
		reveal.Unwatch()
		local force = extra["force:raidplayers"]
		if force ~= nil and ns.db and ns.db.frameForce then
			ns.db.frameForce.raidplayers = force ~= "<nil>" and force or nil
			if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = nil end
			if ns.RefreshFrameForce then ns.RefreshFrameForce() end
		end
		local was = extra.cineWas
		if was ~= nil and was ~= "<nil>" then
			local function Back()
				if CineOn() ~= was and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
			end
			-- (At the login after a cut-off run: once CineMode has settled.)
			if ns.TestKit.Running() then Back() else C_Timer.After(3, Back) end
			return "CineMode " .. (was and "on" or "off") .. " as it was"
		end
		return "the watch stopped"
	end,
	-- (Each step's say is STEPS' words, on the box as it starts: 5 s to read, then recorded.)
	steps = {
		{ key = "still", title = "CineMode off, standing still", say = STEPS[1].say, seconds = READ + STEPS[1].length,
			handsOff = true, run = Step(STEPS[1]) },
		{ key = "cine", title = "CineMode on, standing still", say = STEPS[2].say, seconds = READ + STEPS[2].length,
			handsOff = true, run = Step(STEPS[2]) },
		{ key = "range", title = "a member out of range and back", say = STEPS[3].say,
			seconds = READ + STEPS[3].length, run = Step(STEPS[3]) },
		{ key = "fight", title = "a fight with the party close by", say = STEPS[4].say,
			seconds = READ + STEPS[4].length, run = Step(STEPS[4]) },
		{ key = "ghost", title = "a member dead far from you", say = STEPS[5].say, seconds = READ + STEPS[5].length,
			run = Step(STEPS[5]) },
		{ key = "hidden", title = "hidden raid-style frames, a fight with your group", run = HiddenStep },
		{ key = "join", title = "you join a group", run = function(r) reveal.Join(r) end },
		{ key = "changes", title = "someone joins or leaves, each setting", run = function(r) reveal.Changes(r) end },
		{ key = "invite", title = "you invite someone, then they invite you", run = function(r) reveal.Invite(r) end },
		{ key = "backup", title = "hidden frames come all the way back up",
			proven = "q9133 (retail): 5 of 5 frames full after fades of 0, 0.1 and 0.2 s and as a fight starts", run = back.Step },
	},
})

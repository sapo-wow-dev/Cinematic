-- Party & Raid's Show Advanced (2026-12-13): which changes to your group bring
-- the party and raid frames up in CineMode, and for how long, through the real
-- tick (the audit kit's matrix, Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/grouprevealmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/grouprevealmatrix.lua forever --base <ref>
-- A raid-style member frame CineMode hides (its row off in groups too). held:
-- seconds from the first change till it starts back down, to the nearest half.
-- change: you start one (start: your invite taken; startlead: in it alone from
--   the invite on, or listed, and someone in 20 s later), everyone left but you,
--   then someone joins (refill), your invite out, no one in (invite), it's
--   declined 20 s later (declined), you join (form), the others counted in after you (formsteps: a half
--   second apart), you queued in (queued, queuedlate: counted in alone, the
--   rest 10 s later as the loading screen ends, just before it does or 4 s after:
--   queue qe944; held from that second change; you lead it in queued), someone joins, someone leaves, you leave, or a roster update
--   with no one new (same).
-- ticks (you start, you join, someone joins, leaves): every one on, one off, none, the page off, or the Party page off (Raid
--   on: the reveal stays).
-- time: the page's Override Default Reveal Time, off or 10 s.
-- event: the Hover Groups with Group joins or leaves (as they come), or none.
-- The rule (the user, 2026-12-13): as before with everything as it comes
-- (ticks=all time=off); an unticked change brings nothing up.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local T = { now = 1000, fight = false, timers = {}, size = 0 }

local SECRET = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return T.now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function(unit) return unit == "party1" and T.fight end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	UnitOnTaxi = function() return false end
	UnitExists = function() return false end
	IsModifierKeyDown = function() return false end
	IsFalling = function() return false end
	C_Timer.After = function(delay, fn) T.timers[#T.timers + 1] = { at = T.now + (delay or 0), fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local ticker = {}
		function ticker:Cancel() self.off = true end
		function ticker:IsCancelled() return self.off == true end
		local function Tick()
			if ticker.off then return end
			fn(ticker)
			C_Timer.After(every, Tick)
		end
		C_Timer.After(every, Tick)
		return ticker
	end
	IsInGroup = function(category) return T.size > 0 and (category ~= 2 or T.queued == true) end
	UnitIsGroupLeader = function() return T.leads == true end
	IsInRaid = function() return false end
	debugstack = function() return "[C]: in function 'SetAlpha'\nBlizzard_UnitFrame/Shared/CompactUnitFrame.lua:1518" end
	GetNumGroupMembers = function() return T.size end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	local was = issecretvalue
	issecretvalue = function(v) return v == SECRET or (was and was(v)) or false end
	-- (Real method hooks on the tiles, from the load on: the stand-in's do nothing.)
	local plainHook = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		local name = type(target) == "table" and target.GetName and target:GetName()
		if type(name) == "string" and name:find("^CompactPartyFrameMember") and type(fn) == "function" then
			local old = target[method]
			rawset(target, method, function(...) old(...) fn(...) end)
			return
		end
		return plainHook(target, method, fn)
	end
end)
local function Up(fn, name)
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return end
		if n == name then return v end
	end
end
local idleTick = Up(ns.WakeTick, "idleTick")
local ticker = idleTick and Up(idleTick.Resume, "ticker")
assert(ticker, "Core's tick frame not found")
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
Minimap.GetZoom, Minimap.SetZoom = function() return 0 end, function() end
Minimap.GetZoomLevels = function() return 3 end
wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end
wow.Methods.GetAlpha = function(self)
	if self._secret and (self._alpha or 1) ~= 0 then return SECRET end
	return self._alpha or 1
end

wow.Methods.GetAlpha = function(self) return self._alpha or 1 end
local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
holder:Show()
local tile = CreateFrame("Button", "CompactPartyFrameMember2", holder)
tile.unit, tile.displayedUnit = "party1", "party1"
tile:Show()
rawset(tile, "IsVisible", function() return true end)
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.mouseover = true
db.cineShow = db.cineShow or {}
db.cineShow.raidplayers = false
for _, list in ipairs({ "groupShow", "instanceShow", "bgShow" }) do db[list] = { raidplayers = false } end
ns.IsCineModeOn = function() return true end
if ns.HealVisionHere then ns.HealVisionHere = function() return false end end
ns.BumpSettings()
ns.BuildManagedList()
-- The real tick, CineMode on (what decides it isn't asked here): its own
-- upvalue ShouldBeCinematic, found through its wrappers.
local done = {}
local function SetCine(fn, depth)
	if done[fn] or depth > 6 then return false end
	done[fn] = true
	local found = false
	for i = 1, 80 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == "ShouldBeCinematic" then
			debug.setupvalue(fn, i, function() return true end)
			found = true
		elseif type(v) == "function" then
			found = SetCine(v, depth + 1) or found
		end
	end
	return found
end
if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
assert(SetCine(ticker:GetScript("OnUpdate"), 0), "ShouldBeCinematic not found in the tick")
local function Frame(dt)
	T.now = T.now + dt
	if ns.plates and ns.plates.seen and ns.plates.seen.at == nil then ns.plates.seen.at = T.now end
	if not ticker:GetScript("OnUpdate") then idleTick.Resume("look") end
	local fn = ticker:GetScript("OnUpdate")
	if fn then fn(ticker, dt) end
	for i = #T.timers, 1, -1 do
		if T.timers[i].at <= T.now then pcall(table.remove(T.timers, i).fn) end
	end
end
-- (The frames with the event, as the game sends it.)
local function Send(event)
	for _, frame in ipairs(wow.frames) do
		local handler = frame._events[event] and frame._scripts.OnEvent
		if handler then pcall(handler, frame, event) end
	end
end
local function Roster(size)
	T.size = size
	Send("GROUP_ROSTER_UPDATE")
end
local FROM = { queued = 0, queuedlate = 0, start = 0, startlead = 0, refill = 3, invite = 0, declined = 0, form = 0, formsteps = 0, joins = 3, leaves = 4, leaveall = 4, same = 4 }
local STEPS = { queued = { 5 }, queuedlate = { 5 }, start = { 2 }, startlead = { 2 }, refill = { 2 }, invite = { 1 }, declined = { 0 }, form = { 4 }, formsteps = { 2, 3, 4 }, joins = { 4 }, leaves = { 3 }, leaveall = { 0 }, same = { 4 } }
local OFF = { nostart = "groupRevealYouStart", noyou = "groupRevealYouJoin", nojoins = "groupRevealJoins", noleaves = "groupRevealLeaves" }
local TICKS = { "groupRevealYouStart", "groupRevealYouJoin", "groupRevealJoins", "groupRevealLeaves" }
-- (The change's own tick, by the rule.)
local NEEDS = { queued = "noyou", queuedlate = "noyou", start = "nostart", startlead = "nostart", refill = "nojoins", form = "noyou", formsteps = "noyou", joins = "nojoins", leaves = "noleaves", leaveall = "noleaves" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "group-reveal",
	fixed = { client = client },
	dims = {
		{ "change", { "form", "formsteps", "queued", "queuedlate", "start", "startlead", "refill", "invite", "declined", "joins", "leaves", "leaveall", "same" } },
		{ "ticks", { "all", "nostart", "noyou", "nojoins", "noleaves", "none", "pageoff", "partypageoff" } },
		{ "time", { "off", "ten" } },
		{ "event", { "on", "none" } },
	},
	cell = function(c)
		for _, key in ipairs(TICKS) do db[key] = c.ticks ~= "none" and OFF[c.ticks] ~= key end
		db.handleGroupReveal = c.ticks ~= "pageoff"
		db.showInParty = c.ticks ~= "partypageoff"
		db.groupRevealTime = c.time == "ten" and 10 or 0
		db.hoverGroups = nil
		if c.event == "none" then
			db.hoverGroups = ns.CopyHoverGroups()
			for _, group in ipairs(db.hoverGroups) do group.triggers.roster = nil end
		end
		ns.BumpSettings()
		T.leads = c.change:find("^start") or c.change == "invite" or c.change == "declined" or c.change == "refill" or c.change == "queued"
		T.queued = c.change:find("^queued") and true or false
		T.leads = T.leads and true or false
		Roster(0)
		Roster(FROM[c.change])
		for _ = 1, 400 do Frame(0.05) end
		if c.change == "startlead" or c.change == "refill" or c.change == "declined" then
			Roster(1)
			for _ = 1, 400 do Frame(0.05) end
		end
		if c.change:find("^queued") then
			Roster(1)
			Send("PLAYER_LEAVING_WORLD")
			for _ = 1, 400 do Frame(0.05) end
			if c.change == "queuedlate" then
				Send("PLAYER_ENTERING_WORLD")
				for _ = 1, 80 do Frame(0.05) end
			end
		end
		if tile._alpha ~= 0 then return "not hidden at rest: " .. tostring(tile._alpha) end
		local start, steps, peak, held = T.now, STEPS[c.change], 0, 0
		for i = 1, 300 do
			local step = (i - 1) / 10 + 1
			if steps[step] then Roster(steps[step]) end
			if i == 1 and c.change == "queued" then Send("PLAYER_ENTERING_WORLD") end
			Frame(0.05)
			if tile._alpha > 0 and tile._alpha >= peak then held = T.now - start end
			peak = math.max(peak, tile._alpha)
		end
		if peak == 0 then return "hidden" end
		return ("up to %.1f held %.1f"):format(peak, math.floor(held * 2 + 0.5) / 2)
	end,
	expect = function(c)
		if c.change == "same" or c.change == "invite" or c.change == "declined" or c.event == "none" or c.ticks == "none" or c.ticks == "pageoff"
			or c.ticks == NEEDS[c.change] then
			return "hidden"
		end
		-- (The fade in, 1.5, then the stay: the mouseover time less the fade out, or the page's.)
		local held = (c.time == "ten" and 11.5 or 3) + (c.change == "formsteps" and 1 or 0)
		return ("up to 1.0 held %.1f"):format(held)
	end,
})
-- luacheck: pop

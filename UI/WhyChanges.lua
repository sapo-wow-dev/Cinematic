-- Who changes it: a panel docked beside the Why window (/cine why), as tall as
-- it, with a live log of everything that fades, shows, hides, moves, sizes or
-- reparents the frame of the row you clicked, and whose code did it: another
-- addon, Cinematic, the game, or unknown (no name in the call: an animation,
-- a secret stack). On top, the verdict: an addon and Cinematic undoing each
-- other (a fight), changes the game refused (blocked calls, and the addon it
-- names), or neither. (The user, 2026-12-15, after a player's action bars
-- vanished in fights with another addon's calls blocked: bug list B66.)
-- It stays up and records with the Why window shut, to play with.
--
-- The frame log (the Why window's "Log" link, user 2026-12-16): the same
-- panel on every frame the Why window lists at once (HOOK_MAX), a frame's title
-- over who and what, and moves only when asked for (Filter).
-- Drawn as the Why window is since 2026-12-26 (the user: "what about the log panel?"):
-- the answer in big words, All or Problems, Filter, a red box for a fight. One shared stack budget, so its cost doesn't grow with the
-- frames. And Recent's "Frame fights": a refused call (the first, 10th, 100th,
-- 1000th) and a frame fought over (Conflicts.lua's always-on finder: no hook
-- of ours) are noted there with ns.NoteFight / NoteRefused, from login.
--
-- Cost. Panel never opened: one or two table reads and an addition for each
-- blocked call (Diagnostics.lua's event: they come in hundreds), its name
-- taken apart the first time only, BLOCKED_MAX different ones kept. Panel
-- open: hooks on that row's frames only (FRAMES_MAX), a call that changes
-- nothing costs the compare; one that does reads its stack (a string),
-- STACKS_MAX a second at most; LINES_MAX lines kept; redrawn four times a
-- second, only if something changed. Panel shut: the hooks stay till a
-- /reload (they can't come off), a table read each.
-- A line also reads its context (the fight flag, the Calm Timer, six fields of our own
-- entry) when it is made or takes another write: after a change got past the compare,
-- never per hook call; one small table per line, one more for its end.
-- Event lines (a fight, the Calm Timer, CineMode, a target, a mount, death, drinking, eating):
-- while the panel records, six cheap reads a frame and one before each change line (so an event
-- is above what it caused), plus your Drink and Food buffs looked up by name four times a second
-- (the game makes one small table per buff found). Shut or paused: nothing.
local _, ns = ...
local CreateFrame = ns.TimedFile("UI/WhyChanges.lua")
local L = ns.L

local WIDTH, GAP = 330, 4 -- (the panel; between it and the window)
local HEIGHT = 650 -- (till it's docked: the Why window's)
local FRAMES_MAX, LINES_MAX, BLOCKED_MAX, STACKS_MAX = 8, 60, 200, 40
local HOOK_MAX, LINES_MAX_ALL = 300, 200 -- (the frame log: frames hooked, lines kept)
local MERGE = 1 -- (seconds a line takes more of the same)
local FIGHT_UNDOS, FIGHT_WINDOW = 3, 10 -- (put back so often in so many seconds: a fight)
local SLACK = 0.01
local LINE_HEIGHT, NAME_HEIGHT = 48, 28
local BOX_GAP = 9
local BAD_SHOWN = 3 -- (problems in the red box on top; the older ones stay in their place under it)
-- An opened fold's names are looked up a few a frame, not all on the click (38.5 ms
-- for 156 names in q45c4): at most FILL_MAX of them, or FILL_MS ms of lookups, a
-- frame; each row shows as its name is read.
local FILL_MS, FILL_MAX, FILL_NEW_ROWS = 0.4, 6, 3
local TAIL_MAX = 12 -- (rows after the fold's names moved down as they come; with more, the whole list is drawn)
local OURS, GAME, UNKNOWN = "\1ours", "\1game", "\1unknown" -- (no addon's folder is named so)
local OUR_FOLDERS = { Cinematic = true, CinematicDev = true, CinematicCalibration = true, CinematicRecorder = true }
local EVENT_COLOR = { 0.55, 0.8, 1 }
local RED, GOLD, GREY = { 1, 0.42, 0.35 }, { 1, 0.82, 0 }, { 0.565, 0.565, 0.585 }
local WHITE, SOFT = { 1, 1, 1 }, { 0.78, 0.78, 0.78 }

local function Secret(value)
	return issecretvalue and issecretvalue(value) and true or false
end
local function Known(value)
	return type(value) == "number" and not Secret(value)
end

-- Blocked calls ----------------------------------------------------------------

-- What a blocked call's method does, as the log's kinds.
local KIND = { SetAlpha = "fade", Show = "show", Hide = "show", SetShown = "show", SetPoint = "move",
	ClearAllPoints = "move", SetAllPoints = "move", AdjustPointsOffset = "move", SetScale = "size", SetSize = "size",
	SetWidth = "size", SetHeight = "size", SetParent = "parent" }
local blocked, blockedList = {}, {} -- addon -> "Frame:Method()" -> its record; the records
local version = 0 -- (up with anything new: the panel redraws, the marks are counted again)
local w -- the row being recorded (or, in the frame log, all of them), below
local NoteRefused -- (below: a refused call's line on Recent)

-- One call the game blocked (Diagnostics.lua): whose it says it was, and
-- "MultiBarBottomRight:SetPointBase()".
function ns.NoteBlocked(addon, action)
	if type(addon) ~= "string" or type(action) ~= "string" or Secret(addon) or Secret(action) then return end
	local byAction = blocked[addon]
	if not byAction then
		byAction = {}
		blocked[addon] = byAction
	end
	local record = byAction[action]
	if record == nil then
		local name, method = action:match("^([%w_]+):([%w_]+)")
		local frame = name and _G[name]
		if #blockedList >= BLOCKED_MAX or type(frame) ~= "table" or type(frame.GetParent) ~= "function" then
			byAction[action] = false
			return
		end
		-- (Edit Mode's frames: their SetPoint calls the game's as SetPointBase.)
		method = method:gsub("Base$", "")
		record = { who = OUR_FOLDERS[addon] and OURS or addon, frame = frame, method = method,
			kind = KIND[method] or method, count = 0 }
		byAction[action] = record
		blockedList[#blockedList + 1] = record
	elseif not record then
		return
	end
	record.count, record.at, record.clock = record.count + 1, GetTime(), time()
	version = version + 1
	-- (Recent's line, the first call and again at 10, 100, 1000: a few in a session.)
	local count = record.count
	if NoteRefused and (count == 1 or count == 10 or count == 100 or count == 1000) then NoteRefused(record, action) end
	-- (The hook on the same call still runs after it, as if it had worked.)
	local state = w and w.frames[record.frame]
	if state then state.refused[record.kind] = record.at end
end

-- The faded frame each blocked one is, or is a button of, and its row's key:
-- looked up once each, again every few seconds for one with no row yet.
local PARENTS = 6
local triedAt, triedCount = -math.huge, 0
local function Resolve()
	local now = GetTime()
	if triedCount == #blockedList and now - triedAt < 5 then return end
	triedAt, triedCount = now, #blockedList
	local entryOf
	for _, record in ipairs(blockedList) do
		if not record.root then
			if not entryOf then
				entryOf = {}
				for _, entry in ipairs(ns.managed or {}) do entryOf[entry.frame] = entryOf[entry.frame] or entry end
			end
			local frame = record.frame
			for _ = 1, PARENTS do
				local entry = entryOf[frame]
				if entry then
					record.root, record.key = frame, ns.why.RowKey(entry)
					version = version + 1
					break
				end
				local ok, parent = pcall(frame.GetParent, frame)
				if not ok or type(parent) ~= "table" then break end
				frame = parent
			end
		end
	end
end

-- The marks on the Why window's rows: row key -> how many other addons fight
-- over it or had a change of it refused, since you logged in.
local fights = {} -- row key -> { folder = true }
local marks, marksFor = {}, -1
function ns.ChangeMarks()
	if #blockedList > 0 then Resolve() end
	if marksFor == version then return marks end
	marksFor = version
	local by = {}
	local function Mark(key, who)
		if not key or who == OURS then return end
		by[key] = by[key] or {}
		by[key][who] = true
	end
	for _, record in ipairs(blockedList) do Mark(record.key, record.who) end
	for key, folders in pairs(fights) do
		for folder in pairs(folders) do Mark(key, folder) end
	end
	wipe(marks)
	for key, folders in pairs(by) do
		local count = 0
		for _ in pairs(folders) do count = count + 1 end
		marks[key] = count
	end
	return marks
end

-- The recorder -----------------------------------------------------------------

-- Whose call it is: the nearest addon folder in the stack past the hook's own
-- lines, as the clash finder reads it (Conflicts.lua): ours before the addon
-- that set it off. Only the game's lines: the game. None: unknown.
local HOOK_FILES = { ["Checks.lua"] = true, ["WhyChanges.lua"] = true, ["Profiler.lua"] = true, ["Modules.lua"] = true }
local function WhoOf(stack)
	local leading, game = true, false
	-- (In game a line is "[Interface/AddOns/Cinematic/Checks.lua]:50: ...": the
	-- "]" kept on the file's name made our own hook's lines read as Cinematic's
	-- doing, every change ours. Run q56a1.)
	for folder, path in stack:gmatch("AddOns[\\/]([^\\/]+)[\\/]([^:%]\"\n]+)\"?%]?:") do
		local file = path:match("([^\\/]+)$")
		if not (leading and OUR_FOLDERS[folder] and HOOK_FILES[file]) then
			leading = false
			if folder:find("^Blizzard_") then
				game = true
			else
				return OUR_FOLDERS[folder] and OURS or folder
			end
		end
	end
	return game and GAME or UNKNOWN
end
ns.ChangeWhoOf = WhoOf -- (the offline check)

local function SameValue(a, b)
	if Known(a) and Known(b) then return math.abs(a - b) <= SLACK end
	return a ~= nil and a == b
end

-- Event lines: what happened around the changes (the user, 2026-12-19: "when calm timer
-- starts ends, when you leave combat"). No event is registered: the state is read and a line
-- added where it flipped, so a shut panel costs nothing. A change after one gets its own line
-- (w.markSeq: nothing merges across an event).
local EVENT = "\1event"
local CALM_WORD = { fight = "after a fight", resurrect = "after coming back to life",
	fall = "after a fall", lifetap = "after Life Tap", health = "after losing health" }
-- Drinking and eating: your own buff, by the name a known drink's and food's spell has in the
-- game's language. None in a fight. nil: the game hides buffs now (a PvP match), say nothing.
local DRINK_SPELL, FOOD_SPELL = 430, 433
local NOURISH_EVERY = 0.25
local function HasBuff(spellID)
	if InCombatLockdown() then return false end
	local hidden = C_Secrets and C_Secrets.ShouldAurasBeSecret
	if hidden and hidden() then return nil end
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
	if not (name and C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok then return nil end
	return aura ~= nil
end
local EVENTS = {
	{ "fight", function() return InCombatLockdown() and true or false end, "Fight started", "Fight ended" },
	{ "cine", function() return ns.lastCinematic and true or false end, "CineMode on", "CineMode off" },
	{ "target", function() return UnitExists and ns.Flag(UnitExists("target")) and true or false end,
		"You targeted something", "Target dropped" },
	{ "mount", function() return IsMounted and ns.Flag(IsMounted()) and true or false end, "Mounted", "Dismounted" },
	{ "dead", function() return UnitIsDeadOrGhost and ns.Flag(UnitIsDeadOrGhost("player")) and true or false end,
		"You died", "You're alive again" },
	-- (Walking and jumping, the user 2026-12-22: a scene ends on your walk too, its Walk rule. Moving is
	-- the flag Core.lua keeps from the game's start and stop moving events (set false at load, never nil).
	-- In the air is the game's IsFalling: a jump or a fall. A table read and a call a frame.)
	{ "move", function() if ns.playerMoving == nil then return nil end return ns.playerMoving and true or false end,
		"You started moving", "You stopped moving" },
	{ "air", function() return IsFalling and IsFalling() and true or false end, "You left the ground", "You landed" },
	{ "drink", function() return HasBuff(DRINK_SPELL) end, "Started drinking", "Stopped drinking", slow = true },
	{ "eat", function() return HasBuff(FOOD_SPELL) end, "Started eating", "Stopped eating", slow = true },
}
local function Mark(text)
	local lines, now = w.lines, GetTime()
	local last = lines[#lines]
	if last and last.event and last.text == text then -- (health ticking away restarts the timer each tick)
		last.at, last.clock = now, time()
		version = version + 1
		return
	end
	lines[#lines + 1] = { event = true, who = EVENT, kind = "event", text = text, count = 1, at = now, clock = time(),
		seq = w.seq }
	w.markSeq, w.seq = w.seq, w.seq + 1
	if #lines > (w.all and LINES_MAX_ALL or LINES_MAX) then table.remove(lines, 1) end
	version = version + 1
end
-- quiet: take the state as it is now, say nothing (recording starts or goes on).
local function Poll(quiet)
	if not w or (w.paused and not quiet) then return end
	local seen = w.seen_events
	if not seen then
		seen = {}
		w.seen_events, quiet = seen, true
	end
	local now = GetTime()
	local slow = quiet or now - (seen.slowAt or 0) >= NOURISH_EVERY
	if slow then seen.slowAt = now end
	for _, event in ipairs(EVENTS) do
		if slow or not event.slow then
			local on = event[2]()
			local was = seen[event[1]]
			if on ~= nil and was ~= on then
				seen[event[1]] = on
				-- (Nothing seen yet, buffs hidden till now: taken as it is, no line.)
				if not quiet and was ~= nil then Mark(L[on and event[3] or event[4]]) end
			end
		end
	end
	-- (The Calm Timer is what's left after a fight: in one, its cause reads "fight" too.)
	local cause, ago
	if not seen.fight and ns.AfterFightCause then cause, ago = ns.AfterFightCause() end
	local calm = cause ~= nil
	if seen.calm ~= calm then
		seen.calm = calm
		if calm and not quiet then
			Mark(L["Calm Timer started (%s)"]:format(L[CALM_WORD[cause] or cause]))
		elseif not calm and not quiet and not seen.fight then
			-- (Only the "back to full" exit cuts it short: ns.EndCalm has no other caller.)
			local ran, full = seen.calmAgo or 0, ns.db.calmTime or 0
			Mark((ran < full - 1 and L["Calm Timer ended early, back to full (%d s)"] or L["Calm Timer ended (%d s)"]):format(ran + 0.5))
		end
	elseif calm and not quiet and ago and seen.calmAgo and ago < seen.calmAgo - 0.5 then
		-- (Its seconds went back: a fall, Life Tap or lost health started it over.)
		Mark(L["Calm Timer restarted (%s)"]:format(L[CALM_WORD[cause] or cause]))
	end
	seen.calmAgo = ago
	-- Your camera input (the user, 2026-12-22, after a player's scenes all ended "(camera)" with the
	-- cause unseen): a line when something starts counting as you on the camera, and when it stops. One
	-- more cheap read a frame while recording (Camera.lua's IsMouseOnCamera: a button, mouselook, the
	-- pad read once a frame at most); the words (a short string) only as it flips. Cameras left out: none.
	local onCamera = ns.IsMouseOnCamera and ns.IsMouseOnCamera() and true or false
	if seen.camInput ~= onCamera then
		local was = seen.camInput
		seen.camInput = onCamera
		if not quiet and was ~= nil then
			Mark(onCamera and L["Camera input started (%s)"]:format(ns.CameraInputWhy and ns.CameraInputWhy(true) or "?")
				or L["Camera input stopped"])
		end
	end
end

-- A change on the log: onto the line of the same addon and kind from the last
-- second (a fade is one line, not one a frame), counted again only if someone
-- else changed it in between.
-- (title: the frame's, in the frame log; nil on one row's log. Only a line of
-- the same frame takes it.)
-- What the frame was doing when a line was made (its start, s) and at its last write
-- (its end, e): the plain fields of our own entry for it, the fight flag and the Calm
-- Timer. Read when a line is made or takes another write (a change that got past the
-- compare, after the stack read when there is one), never per hook call. Fields set
-- every time, so a reused table never keeps an old one. Nothing here is secret: the
-- entry's own fade is our number, not the frame's read.
local BURST_GAP = 0.2 -- (seconds: a longer gap between two writes of a line starts another burst)
local function Fill(t, state)
	local entry = state.entry
	t.fight = InCombatLockdown() and true or false
	local cause = ns.AfterFightCause -- (nil: that part isn't loaded, no calm field)
	if cause then t.calm, t.ago = cause() else t.calm, t.ago = nil, nil end
	t.noCalm = cause == nil
	if entry then
		local fade, target = entry.alpha, entry.fadeTarget
		t.fade, t.target = Known(fade) and fade or nil, Known(target) and target or nil
		t.curve, t.share = entry.curveDrawn and true or false, entry.manaSecret ~= nil
		local ease = entry.ease
		t.ease = ease and Known(ease.n) and ease.n or 0
		t.entry = true
	else
		t.fade, t.target, t.curve, t.share, t.ease, t.entry = nil, nil, nil, nil, nil, false
	end
	return t
end

local function AddLine(who, kind, value, title, state)
	local now, lines = GetTime(), w.lines
	local others = false
	-- (A frame being fought over: the same two go on in their lines however slow the undoing is. Retail's takes over
	-- a second, and each one was a new line: q1b10.)
	local had = state and state.had[kind]
	local span = had and (had.undos or 0) > 0 and FIGHT_WINDOW or MERGE
	for i = #lines, math.max(1, #lines - 5), -1 do
		local line = lines[i]
		if line.kind == kind and line.frame == title and line.seq > (w.markSeq or 0) then
			if line.who == who and now - line.at <= span and (kind ~= "show" or line.value == value) then
				if others or line.passed then line.count = line.count + 1 end
				local gap = now - line.at
				if gap > line.gap then line.gap = gap end
				if gap > BURST_GAP then line.bursts = line.bursts + 1 end
				line.writes, line.lastSecret = line.writes + 1, value == nil and kind == "fade"
				if state then
					local e = line.e
					if not e then
						e = {}
						line.e = e
					end
					Fill(e, state)
				end
				line.value, line.at, line.clock, line.passed = value, now, time(), nil
				return line
			end
			others = others or line.who ~= who
		end
	end
	local line = { who = who, kind = kind, value = value, count = 1, at = now, clock = time(), seq = w.seq,
		frame = title, first = now, writes = 1, bursts = 1, gap = 0, lastSecret = value == nil and kind == "fade",
		s = state and Fill({}, state) or nil }
	lines[#lines + 1] = line
	w.seq = w.seq + 1
	if #lines > (w.all and LINES_MAX_ALL or LINES_MAX) then table.remove(lines, 1) end
	return line
end
-- (An older line passed by someone else's newer change: its next is one more.)
local function PassLines(who, kind, title)
	for i = #w.lines, math.max(1, #w.lines - 5), -1 do
		local line = w.lines[i]
		if line.kind == kind and line.frame == title and line.who ~= who then line.passed = true end
	end
end

-- A frame's name on the log: its row's title, read the first time it changes
-- (not for the frames that never do).
local function TitleOf(state)
	if state.title then return state.title end
	local entry = state.entry
	local ok, title = false, nil
	if entry and ns.why and ns.why.Explain then ok, title = pcall(ns.why.Explain, entry) end
	state.title = ok and type(title) == "string" and title ~= "" and title
		or (entry and (entry.name or (entry.frame.GetName and entry.frame:GetName()))) or "?"
	return state.title
end

-- An addon putting back the very value it had set, after Cinematic changed
-- it: an undo. FIGHT_UNDOS of them close together: a fight. (Not one that
-- only follows: a fade of theirs sets a new value each time.)
local function Judge(state, who, kind, value)
	local had = state.had[kind]
	if not had then
		had = { by = {} }
		state.had[kind] = had
	end
	if who ~= OURS and who ~= GAME and who ~= UNKNOWN and had.last == OURS and SameValue(had.by[who], value) then
		local now = GetTime()
		if now - (had.since or -math.huge) > FIGHT_WINDOW then had.since, had.undos = now, 0 end
		had.undos, had.puts = had.undos + 1, (had.puts or 0) + 1
		if had.undos >= FIGHT_UNDOS then
			w.fight, w.fightKind, w.fightTitle, w.fightPuts = who, kind, w.all and TitleOf(state) or nil, had.puts
			if w.all then w.fightFrames[state.key or state], w.fightBy[who] = w.fightTitle, true end
			local key = state.key or w.key
			fights[key] = fights[key] or {}
			fights[key][who] = true
		end
	end
	had.last, had.by[who] = who, value
end

-- The frame log folds Cinematic's own fades of many frames at once (CineMode
-- switching on: ~170 frames in a second) into one line that opens to the frames'
-- names. Ours is known with no stack read: Frames.lua's ApplyAlpha sets
-- entry.applied, then entry.settingAlpha, then the SetAlpha our hook runs after;
-- an addon's hook putting a fade straight back from inside that call sets
-- another value, so it isn't taken for ours.
local FOLD_MIN, FOLD_GAP, FOLD_SPAN = 10, 1, 5 -- (frames; seconds between two, in all)
local function OursFade(state, value)
	local entry = state.entry
	if not (entry and entry.settingAlpha and Known(value)) then return false end
	local applied = entry.applied
	return Known(applied) and math.abs(applied - value) <= SLACK
end
-- True: it joined a fold (no line of its own). The first FOLD_MIN - 1 frames of a
-- burst have lines, which become the fold's once the FOLD_MIN-th comes.
local function Fold(state, value, now)
	local burst = w.burst
	if not burst or now - burst.at > FOLD_GAP or now - burst.start > FOLD_SPAN then
		burst = { start = now, at = now, seen = {}, order = {}, lines = {}, value = value }
		w.burst = burst
	end
	burst.at = now
	if burst.value and not SameValue(burst.value, value) then burst.value = false end
	if not burst.seen[state] then
		burst.seen[state] = true
		burst.order[#burst.order + 1] = state
	end
	local group = burst.group
	if group then
		group.at, group.clock, group.value = now, time(), burst.value or nil
		return true
	end
	if #burst.order < FOLD_MIN then return false end
	local mine, lines, kept = {}, w.lines, 0
	for _, line in ipairs(burst.lines) do mine[line] = true end
	for i = 1, #lines do
		if not mine[lines[i]] then
			kept = kept + 1
			lines[kept] = lines[i]
		end
	end
	for i = #lines, kept + 1, -1 do lines[i] = nil end
	-- (Its context: the burst's first line's, made when it began; the fold has no writes of its own to count.)
	group = { who = OURS, kind = "fade", value = burst.value or nil, count = 1, at = now, clock = time(), seq = w.seq,
		group = true, states = burst.order, open = false, fillAt = 1, s = burst.lines[1] and burst.lines[1].s or nil }
	w.seq = w.seq + 1
	lines[#lines + 1] = group
	burst.group, burst.lines = group, nil
	return true
end

local function Note(state, kind, value)
	local now = GetTime()
	if state.refused[kind] == now then return end -- (the game refused it: the blocked call's line says so)
	-- (A frame that goes by your health or power: our fade's step, then the game's own secret value for it in the
	-- same breath. One change of ours, with no stack to read: qad31, 44 changes "too fast to read". It isn't at our
	-- value then, so its line names none.)
	local entry = state.entry
	if kind == "fade" and value == nil and entry and (entry.settingAlpha or entry.ease and state.oursAt == now) then
		local line, burst = state.oursLine, w.burst
		if line then line.value, line.lastSecret = nil, true end
		if burst and burst.seen[state] then
			burst.value = false
			if burst.group then burst.group.value = nil end
		end
		return
	end
	Poll()
	if w.all and not state.seen then
		state.seen = true
		w.changed = (w.changed or 0) + 1
	end
	local who
	local fade = w.all and kind == "fade"
	if fade and OursFade(state, value) then
		who = OURS
	else
		if now - w.stacksAt >= 1 then w.stacksAt, w.stacks = now, 0 end
		if w.stacks >= STACKS_MAX then
			w.skipped = w.skipped + 1
			version = version + 1
			return
		end
		w.stacks = w.stacks + 1
		who = WhoOf(ns.Stack(1, 24, 0))
	end
	if who == OURS and kind == "fade" then state.oursAt, state.oursValue = now, value end
	local folding = fade and who == OURS
	if folding and Fold(state, value, now) then
		-- (An addon's line on this frame: its next change counts as one more. Its title is known if it has a line.)
		if state.title then PassLines(who, kind, state.title) end
		Judge(state, who, kind, value)
		version = version + 1
		return
	end
	local title = w.all and TitleOf(state) or nil
	PassLines(who, kind, title)
	local line = AddLine(who, kind, value, title, state)
	if who == OURS and kind == "fade" then state.oursLine = line end
	if folding and w.burst and w.burst.lines then
		local mine = w.burst.lines
		if mine[#mine] ~= line then mine[#mine + 1] = line end
	end
	Judge(state, who, kind, value)
	version = version + 1
end

-- The state to write on, or nil: not recorded (any more), or paused.
local function StateOf(frame)
	if not w or w.paused then return nil end
	return w.frames[frame]
end
-- (A change of what it was: calls that set what's there already are no one's doing.)
-- (The alpha asked for, not the frame's own: once set from a secret value that
-- reads secret for good (rule forever.alpha.secret-sticks), and a hook of ours
-- that puts a fade straight back has done so by the time this one runs. One
-- secret after another is the same fade going on.)
local function OnAlpha(frame, alpha)
	local state = StateOf(frame)
	if not state then return end
	if not Known(alpha) then
		if state.alpha ~= "secret" then
			state.alpha = "secret"
			Note(state, "fade", nil)
		end
	elseif not SameValue(state.alpha, alpha) then
		-- (A faded health frame drawn again as it was: our same value, the game's secret one on it each time. No
		-- change: q3e99, the log told 30 times in 2 s that it had one. Anyone else's in between is state.alpha's.)
		local again = state.alpha == "secret" and state.oursAt and SameValue(state.oursValue, alpha) and OursFade(state, alpha)
		state.alpha = alpha
		if again then
			state.oursAt = GetTime()
			return
		end
		Note(state, "fade", alpha)
	end
end
local function OnShown(frame)
	local state = StateOf(frame)
	if not state then return end
	local shown = ns.Flag(frame:IsShown()) and true or false
	if state.shown ~= shown then
		state.shown = shown
		Note(state, "show", shown)
	end
end
local function OnScale(frame)
	local state = StateOf(frame)
	if not state then return end
	local scale = frame:GetScale()
	if Known(scale) and not SameValue(state.scale, scale) then
		state.scale = scale
		Note(state, "size", scale)
	end
end
local function OnParent(frame)
	local state = StateOf(frame)
	if not state then return end
	local parent = frame:GetParent()
	if state.parent ~= parent then
		state.parent = parent
		Note(state, "parent", parent)
	end
end
-- (Its first anchor, read as it is now: cleared and put back the same is no
-- move. The value compared for an undo is its place in numbers.)
local function Place(state, frame)
	local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, 1)
	if not ok or Secret(point) or Secret(relativeTo) or Secret(relativePoint) or not Known(x) or not Known(y) then
		return true, nil
	end
	local same = state.point == point and state.relativeTo == relativeTo and state.relativePoint == relativePoint
		and math.abs((state.x or math.huge) - x) < 0.5 and math.abs((state.y or math.huge) - y) < 0.5
	state.point, state.relativeTo, state.relativePoint, state.x, state.y = point, relativeTo, relativePoint, x, y
	return not same, math.floor(x + 0.5) * 100000 + math.floor(y + 0.5)
end
local function OnPoint(frame)
	local state = StateOf(frame)
	if not state or (w.all and not w.moves) then return end
	local moved, value = Place(state, frame)
	if moved then Note(state, "move", value) end
end

local HOOKS = { SetAlpha = OnAlpha, Show = OnShown, Hide = OnShown, SetShown = OnShown, SetScale = OnScale,
	SetParent = OnParent, SetPoint = OnPoint }
local hooked = setmetatable({}, { __mode = "k" }) -- frame -> method -> true
-- (moves: SetPoint too. The frame log leaves it off till asked: the loudest call there is.)
local function HookFrame(frame, moves)
	local has = hooked[frame]
	if not has then
		has = {}
		hooked[frame] = has
	end
	for method, fn in pairs(HOOKS) do
		if not has[method] and (moves or method ~= "SetPoint") and type(frame[method]) == "function" then
			has[method] = true
			ns.TimedHook("UI/WhyChanges.lua", frame, method, fn)
		end
	end
end

-- The frames of a row: the one on screen first, then its others.
local function FramesOf(item)
	local key = item.parent and item.key:find("^part:") and item.parent.key or item.key
	local list, has = {}, {}
	local function Add(frame)
		if #list >= FRAMES_MAX or type(frame) ~= "table" or has[frame] or not ns.Reachable(frame) then return end
		has[frame] = true
		list[#list + 1] = frame
	end
	Add(item.entry and item.entry.frame)
	for _, entry in ipairs(ns.managed or {}) do
		if ns.why.RowKey(entry) == key then Add(entry.frame) end
	end
	return list, key
end

-- A frame's state as it is now. (The frame log reads its place only once moves
-- are asked for.)
local function StateFor(frame, entry, key, moves)
	local alpha, scale = frame:GetAlpha(), frame:GetScale()
	local state = { refused = {}, had = {}, alpha = Known(alpha) and alpha or nil,
		scale = Known(scale) and scale or nil, shown = ns.Flag(frame:IsShown()) and true or false,
		parent = frame:GetParent(), entry = entry, key = key }
	if moves then Place(state, frame) end
	return state
end

local function Record(item)
	local frames, key = FramesOf(item)
	w = { key = key, title = item.title, frames = {}, lines = {}, seq = 1, stacks = 0, stacksAt = 0, skipped = 0,
		base = {} }
	for _, frame in ipairs(frames) do
		w.frames[frame] = StateFor(frame, item.entry, key, true)
		HookFrame(frame, true)
	end
	Poll(true)
	version = version + 1
end

-- The frame log: every frame the Why window lists, up to HOOK_MAX, hooked the
-- first time it's asked for (a hook can't come off; a frame once hooked costs a
-- table read while nothing records). Fades, shows, scales and parents; moves
-- only once asked for (w.moves).
local function RecordAll()
	w = { all = true, key = "*", title = L["All frames"], frames = {}, lines = {}, seq = 1, stacks = 0, stacksAt = 0,
		skipped = 0, base = {}, fightFrames = {}, fightBy = {}, titleOf = {}, nframes = 0, moves = false, filling = {} }
	for _, entry in ipairs(ns.managed or {}) do
		local frame = entry.frame
		if w.nframes >= HOOK_MAX then break end
		if not entry.removed and type(frame) == "table" and not w.frames[frame] and ns.Reachable(frame) then
			w.frames[frame] = StateFor(frame, entry, ns.why.RowKey(entry), false)
			w.nframes = w.nframes + 1
			HookFrame(frame, false)
		end
	end
	Poll(true)
	version = version + 1
end
-- Moves asked for (or put away again): hooked the first time, read from now on.
local function SetMoves(on)
	if not (w and w.all) then return end
	w.moves = on
	if on then
		for frame, state in pairs(w.frames) do
			HookFrame(frame, true)
			Place(state, frame)
		end
	end
	version = version + 1
end

-- What the panel says ------------------------------------------------------------

local function WhoText(who)
	return who == OURS and "Cinematic" or who == GAME and L["The game"] or who == UNKNOWN and L["Unknown"] or who
end
local REFUSED = { fade = "fading it refused", show = "showing or hiding it refused", move = "placing it refused",
	size = "sizing it refused", parent = "putting it in another frame refused" }
local REFUSED_PART = { fade = "fading a part of it refused", show = "showing or hiding a part of it refused",
	move = "placing a part of it refused", size = "sizing a part of it refused",
	parent = "putting a part of it in another frame refused" }
local function LineText(line)
	if line.event then return line.text end
	local text
	if line.refused then
		local words = (line.part and REFUSED_PART or REFUSED)[line.kind]
		text = words and L[words] or L["%s refused"]:format(line.kind)
	elseif line.group then
		text = line.value and L["faded them to %d%%"]:format(line.value * 100 + 0.5) or L["faded them"]
	elseif line.kind == "fade" then
		text = line.value and L["faded it to %d%%"]:format(line.value * 100 + 0.5) or L["set its opacity"]
	elseif line.kind == "show" then
		text = line.value and L["showed it"] or L["hid it"]
	elseif line.kind == "size" then
		text = L["sized it to %d%%"]:format(line.value * 100 + 0.5)
	else
		text = line.kind == "move" and L["moved it"] or L["put it in another frame"]
	end
	if line.count > 1 then text = L["%s, %d times"]:format(text, line.count) end
	return text
end

-- The context of a line, for Copy log and the row's tooltip (English only, till a release):
-- "fight no, calm fight 3 s, fade 1.00 -> 0.00, ..." (start -> end where they differ), and
-- the burst: "3 writes over 1.50 s, 2 bursts, longest gap 0.50 s, last write secret". Built
-- only when asked for (a copy, a hover), never while recording. The frame's own opacity and
-- health are secret on Forever, so they are not in it.
local function YesNo(v) return v and "yes" or "no" end
local CTX_FIELDS = {
	{ "fight", function(c) return YesNo(c.fight) end },
	{ "calm", function(c)
		if c.noCalm then return nil end
		return c.calm and ("%s %.0f s"):format(c.calm, c.ago or 0) or "none"
	end },
	{ "fade", function(c) return c.entry and (c.fade and ("%.2f"):format(c.fade) or "?") or nil end },
	{ "target", function(c) return c.entry and (c.target and ("%.2f"):format(c.target) or "none") or nil end },
	{ "curve", function(c) return c.entry and YesNo(c.curve) or nil end },
	{ "ease", function(c) return c.entry and tostring(c.ease) or nil end },
	{ "share", function(c) return c.entry and YesNo(c.share) or nil end },
}
local function ContextText(line)
	local s, e = line.s, line.e
	if not s then return nil end
	local out = {}
	for _, field in ipairs(CTX_FIELDS) do
		local a = field[2](s)
		if a then
			local b = e and field[2](e)
			out[#out + 1] = (b and b ~= a) and ("%s %s -> %s"):format(field[1], a, b) or ("%s %s"):format(field[1], a)
		end
	end
	return table.concat(out, ", ")
end
local function BurstText(line)
	if not line.writes or line.group then return nil end
	if line.writes == 1 then return line.lastSecret and "1 write, secret" or "1 write" end
	return ("%d writes over %.2f s, %d burst%s, longest gap %.2f s, last write %s"):format(line.writes,
		line.at - line.first, line.bursts, line.bursts == 1 and "" or "s", line.gap, line.lastSecret and "secret" or "plain")
end

-- Recent's lines (WhyPanel.lua's ns.WhyMoment): a refused call, the first and
-- again at 10, 100 and 1000 of them; and a frame fought over (Conflicts.lua's
-- finder, always on: no hook of ours): found, then named or not. One line each,
-- merged while they come close together.
NoteRefused = function(record, action)
	if not ns.WhyMoment then return end
	local name = action:match("^([%w_]+)") or "?"
	local words = REFUSED[record.kind]
	words = words and L[words] or L["%s refused"]:format(record.kind)
	ns.WhyMoment("fight", "refused:" .. record.who .. ":" .. name, name, L["Refused"], "off",
		L["%s: %s (%d times). It can go missing or out of place until the fight ends."]:format(WhoText(record.who),
			words, record.count))
end
local fightTitles, fightKeys = {}, {}
-- The rows another addon fought over or had a change refused on in the last ten minutes, the newest first: { key, who (its
-- name, nil while it isn't known), none (no addon was found), refused, at }. Asked with the Why window up only, twice a second: a short list, a table each.
local LATELY = 600
local latelyFights = {} -- [row key] = { key, who, at }
function ns.ChangesLately()
	if #blockedList > 0 then Resolve() end
	local now, out, by = GetTime(), {}, {}
	for key, fight in pairs(latelyFights) do
		if now - fight.at < LATELY then
			out[#out + 1] = fight
			by[key] = fight
		end
	end
	for _, record in ipairs(blockedList) do
		if record.key and record.who ~= OURS and now - record.at < LATELY and not by[record.key] then
			local each = { key = record.key, who = record.who, refused = true, at = record.at }
			by[record.key] = each
			out[#out + 1] = each
		end
	end
	table.sort(out, function(a, b) return a.at > b.at or a.at == b.at and tostring(a.key) < tostring(b.key) end)
	return out, by
end
-- entry: given as the fight is found. folder: the addon named, or false: none.
function ns.NoteFight(name, entry, folder)
	if not ns.WhyMoment or type(name) ~= "string" then return end
	local title = fightTitles[name]
	if not title then
		local ok, said = false, nil
		if entry and ns.why and ns.why.Explain then ok, said = pcall(ns.why.Explain, entry) end
		title = ok and type(said) == "string" and said ~= "" and said or name
		fightTitles[name] = title
	end
	-- (Named later by its frame's name alone.)
	if entry and ns.why then fightKeys[name] = ns.why.RowKey(entry) end
	local key = fightKeys[name]
	if key then
		local fight, now = latelyFights[key], GetTime()
		if not fight or now - fight.at >= LATELY then fight = { key = key } end -- (one long over: its addon isn't this one's)
		fight.who, fight.at = folder or fight.who, now
		fight.none = folder == false and not fight.who
		latelyFights[key] = fight
	end
	local text
	if folder then
		text = L["%s keeps putting this frame's fade back. Cinematic left the frame to it."]:format(folder)
	elseif folder == false then
		text = L["Something keeps putting this frame's fade back, and no addon is named (the game's own code, an animation or a secret stack)."]
	else
		text = L["Another addon keeps putting this frame's fade back. Cinematic is finding out which one."]
	end
	ns.WhyMoment("fight", "fight:" .. name, title, L["Fighting"], "off", text,
		ns.conflictsPageMade and "Addon Conflicts" or nil)
end

-- Every line, the newest first: the recorded ones, and the refused calls on
-- its frames and their buttons since you logged in (or cleared it), one line
-- for each addon and kind.
-- (The frame log: a refused call's frame, by its row's title.)
local function RefusedTitle(record)
	local key = record.key
	local cached = key and w.titleOf[key]
	if cached then return cached end
	local title
	if key then
		for _, state in pairs(w.frames) do
			if state.key == key then
				title = TitleOf(state)
				w.titleOf[key] = title
				break
			end
		end
	end
	return title or (record.frame.GetName and record.frame:GetName()) or "?"
end

local function Lines()
	Resolve()
	local list, byKind = {}, {}
	for _, line in ipairs(w.lines) do list[#list + 1] = line end
	for _, record in ipairs(blockedList) do
		local count = record.count - (w.base[record] or 0)
		if count > 0 and (w.all or record.key == w.key) then
			local part = record.root ~= nil and record.frame ~= record.root
			local title = w.all and RefusedTitle(record) or nil
			local id = record.who .. "|" .. record.kind .. (part and "|part" or "") .. (title and ("|" .. title) or "")
			local line = byKind[id]
			if not line then
				line = { who = record.who, kind = record.kind, part = part, refused = true, count = 0, at = 0, seq = 0,
					frame = title }
				byKind[id] = line
				list[#list + 1] = line
			end
			line.count = line.count + count
			if record.at > line.at then line.at, line.clock = record.at, record.clock end
		end
	end
	table.sort(list, function(a, b)
		local ta, tb = math.floor(a.at), math.floor(b.at)
		if ta ~= tb then return ta > tb end
		if a.seq ~= b.seq then return a.seq > b.seq end
		return (a.who .. a.kind .. tostring(a.part) .. tostring(a.frame)) < (b.who .. b.kind .. tostring(b.part) .. tostring(b.frame))
	end)
	return list
end

local function Refusals(count)
	return count == 1 and L["1 change refused"] or L["%d changes refused"]:format(count)
end

-- The verdict: is something wrong, its big words, the line under them, and the page that settles it.
local FOUGHT = { fade = "%s and Cinematic keep undoing each other's fade.",
	show = "%s and Cinematic keep showing and hiding it against each other.",
	move = "%s and Cinematic keep moving it back.", size = "%s and Cinematic keep sizing it back.",
	parent = "%s and Cinematic keep taking it from each other." }
local function VerdictAll(lines)
	local fights, refused = 0, 0
	for _ in pairs(w.fightFrames) do fights = fights + 1 end
	local named, others, namedHas, otherHas = {}, {}, {}, {}
	local framesN = w.changed or 0 -- (each frame once, a fold's too: Note counts them)
	for _, line in ipairs(lines) do
		if line.refused then
			refused = refused + line.count
			if not namedHas[line.who] then
				namedHas[line.who] = true
				named[#named + 1] = WhoText(line.who)
			end
		elseif line.who ~= OURS and line.who ~= GAME and line.who ~= UNKNOWN and not otherHas[line.who] then
			otherHas[line.who] = true
			others[#others + 1] = line.who
		end
	end
	if fights > 0 then
		-- (Its line is the newest fight's: that frame, and how often the addon put it back.)
		local addons = 0
		for _ in pairs(w.fightBy) do addons = addons + 1 end
		local heading = addons > 1 and L["%d addons fight over your frames"]:format(addons)
			or fights == 1 and L["%s fights over 1 frame"]:format(w.fight) or L["%s fights over %d frames"]:format(w.fight, fights)
		local text = L["%s, put back %d times"]:format(tostring(w.fightTitle), w.fightPuts)
		if refused > 0 then text = text .. "\n" .. Refusals(refused) end
		return true, heading, text, w.fightKind == "fade" and ns.conflictsPageMade and "Addon Conflicts" or nil
	end
	if refused > 0 then
		return true, Refusals(refused),
			L["It names %s. The frame can go missing or out of place until the fight ends."]:format(table.concat(named, ", "))
	end
	if #lines == 0 then return false, L["Nothing yet"], L["Keep playing: this fills in by itself."] end
	return false, L["No fights"], (framesN == 1 and L["1 frame changed"] or L["%d frames changed"]:format(framesN))
		.. (#others > 0 and (". " .. L["Also changed by %s."]:format(table.concat(others, ", "))) or "")
end
local function Verdict(all)
	local lines = {} -- (the changes only: an event is no one's)
	for _, line in ipairs(all) do
		if not line.event then lines[#lines + 1] = line end
	end
	if w.all then return VerdictAll(lines) end
	if w.fight then
		return true, L["%s fights over it"]:format(w.fight), L[FOUGHT[w.fightKind]]:format(w.fight),
			w.fightKind == "fade" and ns.conflictsPageMade and "Addon Conflicts" or nil
	end
	local named, others, has, refused = {}, {}, {}, 0
	for _, line in ipairs(lines) do
		if line.refused then refused = refused + line.count end
		local key = (line.refused and "r" or "o") .. line.who
		if not has[key] then
			has[key] = true
			if line.refused then
				named[#named + 1] = WhoText(line.who)
			elseif line.who ~= OURS and line.who ~= GAME and line.who ~= UNKNOWN then
				others[#others + 1] = line.who
			end
		end
	end
	if #named > 0 then
		return true, Refusals(refused),
			L["It names %s. The frame can go missing or out of place until the fight ends."]:format(table.concat(named, ", "))
	end
	if #lines == 0 then return false, L["Nothing yet"], L["Keep playing: this fills in by itself."] end
	return false, L["No fights"], #others > 0
		and L["Also changed by %s."]:format(table.concat(others, ", ")) or L["No other addon has changed it."]
end

-- The panel ----------------------------------------------------------------------

local panel, drawn, shut
local filter = "all"
local kindFilter, onlyProblems = "all", false
local filterOpen, choosing = false, nil -- (the Filter box; which of its lines lists its choices: "who", "kind")
local Draw
local KIND_WORD = { fade = "Fades", show = "Shows and hides", move = "Moves", size = "Sizes", parent = "Reparents" }
local KIND_ORDER = { "fade", "show", "move", "size", "parent" }

local function Clock(at)
	return at and date("%H:%M:%S", at) or ""
end

-- The text Copy log shows (and the dev test reads: ns.WhyCopyText).
local function CopyText()
	if not w then return nil end
	local lines = Lines()
	local _, heading, text = Verdict(lines)
	local out = { ("Cinematic %s, %s"):format(ns.Version and ns.Version() or "?",
		ns.isRetail and "retail" or ("game " .. tostring(select(4, GetBuildInfo())))),
		w.all and "Log" or ("Who changes %s"):format(w.title), heading .. ": " .. text, "" }
	if w.all then
		out[#out + 1] = ("%d frames recorded%s"):format(w.nframes, w.moves and ", moves too" or "")
	else
		for frame in pairs(w.frames) do
			out[#out + 1] = "Frame: " .. tostring(frame.GetName and frame:GetName() or "unnamed")
		end
	end
	if w.skipped > 0 then out[#out + 1] = ("%d changes came too fast to read"):format(w.skipped) end
	out[#out + 1] = ""
	for _, line in ipairs(lines) do
		if line.event then
			out[#out + 1] = ("%s  --- %s ---"):format(Clock(line.clock), line.text)
		elseif line.group then
			out[#out + 1] = ("%s  %s, %s: %s"):format(Clock(line.clock), L["%d frames"]:format(#line.states),
				WhoText(line.who), LineText(line))
			for _, state in ipairs(line.states) do out[#out + 1] = "    " .. TitleOf(state) end
		else
			out[#out + 1] = ("%s  %s%s: %s"):format(Clock(line.clock), line.frame and (line.frame .. ", ") or "",
				WhoText(line.who), LineText(line))
		end
		-- (Two spaces: a fold's names are four, and are counted as names.)
		local context, burst = ContextText(line), BurstText(line)
		if context then out[#out + 1] = "  " .. context end
		if burst and context then out[#out + 1] = "  " .. burst end
	end
	out[#out + 1] = ""
	out[#out + 1] = "(The frame's own opacity and health read secret on this game: not in the log.)"
	return table.concat(out, "\n")
end
ns.WhyCopyText = CopyText
local function CopyLog()
	local text = CopyText()
	if not text then return end
	ns.ShowWhyReport(text)
end

-- A line of the Filter box: what it filters and its value now, or under it one of the choices.
local function Pick(index)
	local pick = panel.picks[index]
	if pick then return pick end
	local D = ns.whyDraw
	pick = CreateFrame("Button", nil, panel.list)
	pick.glow = D.Flat(pick, 1, 1, 1, 0.04, "HIGHLIGHT")
	pick.hair = D.Hair(pick)
	pick.words = D.Text(pick, "GameFontHighlight")
	pick.chev = D.Text(pick, "GameFontNormal", "RIGHT")
	pick.chev:SetPoint("RIGHT", -12, 0)
	pick.value = D.Text(pick, "GameFontHighlightSmall", "RIGHT")
	pick.value:SetPoint("RIGHT", -28, 0)
	pick.value:SetPoint("LEFT", pick.words, "RIGHT", 12, 0)
	pick.value:SetTextColor(GREY[1], GREY[2], GREY[3])
	pick:SetScript("OnClick", function(self) self.click() end)
	panel.picks[index] = pick
	return pick
end

-- A fold wanting its names read (opened, or grown since): the panel's frames do it
-- one at a time, below.
local function QueueFill(group)
	if group.queued or not (w and w.filling) then return end
	group.queued = true
	w.filling[#w.filling + 1] = group
end

-- A frame of a fold, opened: its own "Who changes it" (the Why window at its row).
local function OpenFrame(state)
	local entry = state.entry
	if not entry then return end
	if ns.WhyChangesFor then
		ns.WhyChangesFor(entry)
	else
		ns.ShowChanges({ key = state.key, title = TitleOf(state), entry = entry }, true)
	end
end

local function Line(index)
	local row = panel.rows[index]
	if row then return row end
	row = CreateFrame("Button", nil, panel.list)
	local D = ns.whyDraw
	D.Flat(row, 1, 1, 1, 0.04, "HIGHLIGHT")
	-- (A fold's line opens and shuts; a name in it opens that frame's log.)
	row:SetScript("OnClick", function(self)
		if self.line and self.line.group then
			self.line.open = not self.line.open
			if self.line.open then QueueFill(self.line) end -- (shut: the fill drops it by itself)
			Draw()
		elseif self.state then
			OpenFrame(self.state)
		end
	end)
	-- (What the frame was doing: the line's context, built on the hover only.)
	row:SetScript("OnEnter", function(self)
		local line = self.line
		local context = line and ContextText(line)
		if not (context and GameTooltip) then return end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("What the frame was doing", 1, 0.82, 0)
		GameTooltip:AddLine(context, 1, 1, 1, true)
		local burst = BurstText(line)
		if burst then GameTooltip:AddLine(burst, 0.7, 0.7, 0.7, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		if GameTooltip then GameTooltip:Hide() end
	end)
	row.hair = D.Hair(row)
	row.clock = D.Text(row, "GameFontDisableSmall", "RIGHT")
	row.clock:SetPoint("TOPRIGHT", -12, -9)
	row.who = D.Text(row, "GameFontHighlight")
	row.who:SetPoint("TOPLEFT", 12, -8)
	row.who:SetPoint("TOPRIGHT", -74, -8)
	row.what = D.Text(row, "GameFontHighlightSmall")
	row.what:SetWordWrap(true)
	row.chev = D.Text(row, "GameFontNormal", "RIGHT")
	row.chev:SetPoint("BOTTOMRIGHT", -12, 9)
	panel.rows[index] = row
	return row
end

-- What a row looks like: "line" (who, then what under it), "event" or "name" (one line of its own).
local function Shape(row, shape)
	if row.shape == shape then return end
	row.shape = shape
	row.what:ClearAllPoints()
	local y = shape == "line" and -26 or shape == "event" and -8 or -6
	row.what:SetPoint("TOPLEFT", shape == "name" and 26 or 12, y)
	row.what:SetPoint("TOPRIGHT", shape == "event" and -74 or shape == "line" and -28 or -12, y)
	if shape ~= "line" then
		row.who:SetText("")
		row.chev:SetText("")
	end
end
-- Its text, and how tall that makes it. (Asked of the game only for new words: a redraw mostly brings the same ones.)
local function Words(row, words, above, least)
	if row.words ~= words or row.shapeOf ~= row.shape then
		row.words, row.shapeOf = words, row.shape
		row.what:SetText(words)
		row.tall = tonumber(row.what:GetStringHeight()) or 0
	end
	return math.max(least, math.ceil(above + row.tall + 9))
end

-- A fold's name row: its frame's name, a click opens that frame's log. A row
-- already showing this name is left as it is.
local function NameRow(name, state)
	if name.line or name.state ~= state then
		name.line, name.state = nil, state
		Shape(name, "name")
		name:EnableMouse(true)
		name.clock:SetText("")
		name.hair:Hide()
		name.words = nil
		name.what:SetText(state.title or "?")
		name.what:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
	end
	if not name:IsShown() then name:Show() end
end

-- A row's place and height, under the ones before it.
local function PutRow(row, top, height)
	if row.top == top and row.height == height then return end
	row.top, row.height = top, height
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", 0, -top)
	row:SetPoint("TOPRIGHT", 0, -top)
	row:SetHeight(height)
end
-- A rounded box behind the rows from one height to another; none between them: away.
local function Box(box, from, to)
	box:SetShown(to > from)
	if to <= from or (box.from == from and box.to == to) then return end
	box.from, box.to = from, to
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", 0, -from)
	box:SetPoint("TOPRIGHT", 0, -from)
	box:SetHeight(to - from)
end

-- The Filter box, on top of the list: who and what to list, and moves recorded or not. Returns where it ends.
local function DrawFilter(whos, kinds)
	local top, used = 0, 0
	panel.moves:Hide()
	local function Row(words, value, chev, click, chosen)
		used = used + 1
		local pick = Pick(used)
		local under = chosen ~= nil
		pick.click, pick.id = click, words
		pick.words:SetPoint("LEFT", under and 26 or 12, 0)
		pick.words:SetFontObject(under and "GameFontHighlightSmall" or "GameFontHighlight")
		local color = (chosen == false) and GREY or chosen and GOLD or WHITE
		pick.words:SetTextColor(color[1], color[2], color[3])
		pick.words:SetText(words)
		pick.value:SetText(value)
		pick.chev:SetText(chev)
		pick.hair:SetShown(used > 1 and not under)
		PutRow(pick, top, under and 24 or 32)
		pick:Show()
		top = top + pick.height
		return pick
	end
	-- (id: which filter; now: its value; names: every value it can have, "all" first.)
	local function Choice(id, label, now, names, NameOf, set)
		Row(label, NameOf(now), choosing == id and "v" or ">", function()
			choosing = choosing ~= id and id or nil
			Draw()
		end)
		if choosing ~= id then return end
		for _, name in ipairs(names) do
			Row(NameOf(name), "", "", function()
				set(name)
				choosing = nil
				Draw()
			end, name == now)
		end
	end
	if filterOpen then
		Choice("who", L["Changed by"], filter, whos, function(who) return who == "all" and L["Anyone"] or WhoText(who) end,
			function(who) filter = who end)
		Choice("kind", L["Change"], kindFilter, kinds, function(kind) return kind == "all" and L["Any"] or L[KIND_WORD[kind]] end,
			function(kind) kindFilter = kind end)
		if w.all then -- (one frame's own log always has them)
			local function Turn()
				SetMoves(not w.moves)
				Draw()
			end
			local pick = Row(L["Record moves"], "", "", Turn)
			panel.moves:SetParent(pick)
			panel.moves:ClearAllPoints()
			panel.moves:SetPoint("RIGHT", -12, 0)
			panel.moves:SetScript("OnClick", Turn)
			ns.PaintSwitchLook(panel.moves, w.moves)
			panel.moves:Show()
		end
	end
	for i = used + 1, #panel.picks do panel.picks[i]:Hide() end
	Box(panel.filterBox, 0, top)
	return top > 0 and top + BOX_GAP or 0
end

function Draw()
	if not (panel and w) then return end
	drawn = version
	w.fast = nil
	local lines = Lines()
	local D = ns.whyDraw
	panel.title:SetText(w.all and L["Log"] or L["Log: %s"]:format(w.title or "?"))
	panel.verdict.Say(Verdict(lines))

	-- What's in the log to pick from: each who, and each kind of change.
	local whos, has, kinds = { "all" }, {}, { "all" }
	for _, line in ipairs(lines) do
		has[line.kind] = true
		if not line.event and not has[line.who] then
			has[line.who] = true
			whos[#whos + 1] = line.who
		end
	end
	for _, kind in ipairs(KIND_ORDER) do
		if has[kind] then kinds[#kinds + 1] = kind end
	end
	if not has[filter] then filter = "all" end
	if not has[kindFilter] then kindFilter = "all" end
	ns.PaintSoftChip(panel.showAll, not onlyProblems)
	ns.PaintSoftChip(panel.showProblems, onlyProblems)
	local on = filter ~= "all" and WhoText(filter) or kindFilter ~= "all" and L[KIND_WORD[kindFilter]]
	D.SetLink(panel.filter, (on and L["Filter: %s"]:format(on) or L["Filter"]) .. (filterOpen and " v" or " >"), 150)

	-- The lines that are a problem: a refused call, a change of the addon fighting over that frame. (Cinematic's own
	-- changes to it are listed with them in Problems.)
	local fighting = {}
	if w.all then
		for _, title in pairs(w.fightFrames) do fighting[title] = true end
	end
	local function Fought(line)
		if line.group or line.event or line.who == GAME or line.who == UNKNOWN then return false end
		if w.all then return fighting[line.frame] or false end
		return w.fight ~= nil and line.kind == w.fightKind and (line.who == w.fight or line.who == OURS)
	end
	local bad, rest = {}, {}
	for _, line in ipairs(lines) do
		local fought = Fought(line)
		local problem = line.refused or (fought and line.who ~= OURS)
		local listed = (filter == "all" and kindFilter == "all" and line.event)
			or (not line.event and (filter == "all" or line.who == filter) and (kindFilter == "all" or line.kind == kindFilter))
		if listed and (not onlyProblems or problem or fought) then
			local to = problem and (onlyProblems or #bad < BAD_SHOWN) and bad or rest
			to[#to + 1] = line
		end
	end

	local rows, top = 0, DrawFilter(whos, kinds)
	local openGroup, openRows, openFilled, openTop -- (the last open fold, and where its names end)
	local function DrawLine(line, first)
		rows = rows + 1
		local row = Line(rows)
		row.line, row.state = line, nil
		row.clock:SetText(Clock(line.clock))
		row.hair:SetShown(not first)
		local height
		if line.event then
			Shape(row, "event")
			row:EnableMouse(false)
			height = Words(row, line.text, 8, NAME_HEIGHT)
			row.what:SetTextColor(EVENT_COLOR[1], EVENT_COLOR[2], EVENT_COLOR[3])
		else
			Shape(row, "line")
			row:EnableMouse((line.group or line.s) and true or false)
			local red = line.refused or (Fought(line) and line.who ~= OURS)
			local a, b = red and RED or WHITE, red and RED or GREY
			local who, said = WhoText(line.who), LineText(line)
			row.who:SetText(line.group and L["%d frames"]:format(#line.states) or w.all and (line.frame or "?") or who)
			row.who:SetTextColor(a[1], a[2], a[3])
			height = Words(row, (line.group or w.all) and (line.refused and "%s: %s" or "%s %s"):format(who, said) or said,
				26, LINE_HEIGHT)
			row.what:SetTextColor(b[1], b[2], b[3])
			row.chev:SetText(line.group and (line.open and "v" or ">") or "")
		end
		PutRow(row, top, height)
		top = top + height
		row:Show()
		if not (line.group and line.open) then return end
		-- (Only the names read so far; the rest come a few a frame: FillTick.)
		local states, filled = line.states, (line.fillAt or 1) - 1
		if filled < #states then QueueFill(line) end
		for i = 1, math.min(filled, #states) do
			rows = rows + 1
			local name = Line(rows)
			PutRow(name, top, NAME_HEIGHT)
			NameRow(name, states[i])
			top = top + NAME_HEIGHT
		end
		openGroup, openRows, openFilled, openTop = line, rows, math.min(filled, #states), top
	end
	local from = top
	for i, line in ipairs(bad) do DrawLine(line, i == 1) end
	Box(panel.badBox, from, top)
	if top > from then top = top + BOX_GAP end
	from = top
	for i, line in ipairs(rest) do DrawLine(line, i == 1) end
	Box(panel.box, from, top)
	for i = rows + 1, #panel.rows do panel.rows[i]:Hide() end
	w.rowsUsed = rows
	-- The fill's quick way (FillTick): more names go in under the open fold's last one, and the few
	-- rows after it ("CineMode on" is one whenever CineMode's switch made the fold) move down.
	if openGroup and rows - openRows <= TAIL_MAX then
		w.fast = { group = openGroup, rows = openRows, top = openTop, filled = openFilled, from = from, bottom = top }
	end
	panel.list:SetHeight(math.max(1, top))
	panel.empty:SetShown(rows == 0 and onlyProblems)
	panel.empty:SetPoint("TOP", panel.list, "TOP", 0, -top - 14)
	D.SetLink(panel.pause, w.paused and L["Resume"] or L["Pause"])
end

-- One frame's share of the opened folds' names: the first fold waiting, a few of
-- its names read (TitleOf, cached on the frame), the list drawn with them. A fold
-- shut meanwhile is dropped (its place kept: opened again, it goes on); one with
-- all its names read is done. The time each took is kept on the fold for the test.
local function FillTick()
	local list = w and w.filling
	if not (list and list[1]) then return false end
	local group = list[1]
	local states = group.states
	if not group.open or (group.fillAt or 1) > #states then
		table.remove(list, 1)
		group.queued = false
		return true
	end
	-- (A new row is made once, the first time the list is that long: a few a frame, or the
	-- first frames of the first fill cost most: q6a74's worst frame, 1.60 ms.)
	local most = FILL_MAX
	local pool, used = #panel.rows, w.rowsUsed or 0
	if used + most > pool + FILL_NEW_ROWS then most = math.max(1, pool + FILL_NEW_ROWS - used) end
	local t0 = debugprofilestop()
	local i, took = group.fillAt, 0
	repeat
		TitleOf(states[i])
		i, took = i + 1, took + 1
	until i > #states or took >= most or debugprofilestop() - t0 >= FILL_MS
	group.fillAt = i
	if i > #states then
		table.remove(list, 1)
		group.queued = false
	end
	local t1 = debugprofilestop()
	-- Only the new names' rows when the list is as last drawn and few rows follow the fold's names
	-- (the pace the list's whole redraw costs grows with its rows: qc31a, 0.30 ms at 7 rows,
	-- 0.5 to 0.8 past 90); the whole list otherwise.
	local fast = w.fast
	local how, why = "fast", nil
	if not fast then why = "no fast state"
	elseif fast.group ~= group then why = "another fold"
	elseif drawn ~= version then why = "list changed"
	elseif not panel:IsShown() then why = "panel hidden"
	elseif fast.filled ~= (group.fillAt or 1) - 1 - took then why = "names off"
	end
	if not why then
		local top, rows = fast.top, fast.rows
		for k = fast.filled + 1, i - 1 do
			-- (The next free row, taken in after the last name: the rows stay in the order they're shown.)
			rows, used = rows + 1, used + 1
			local name = Line(used)
			if used > rows then table.insert(panel.rows, rows, table.remove(panel.rows, used)) end
			PutRow(name, top, NAME_HEIGHT)
			NameRow(name, states[k])
			top = top + NAME_HEIGHT
		end
		local down = top - fast.top
		for k = rows + 1, used do
			local row = panel.rows[k]
			PutRow(row, row.top + down, row.height)
		end
		fast.rows, fast.top, fast.filled, fast.bottom = rows, top, i - 1, fast.bottom + down
		Box(panel.box, fast.from, fast.bottom)
		group.fillFast = (group.fillFast or 0) + 1
		w.rowsUsed = used
		panel.list:SetHeight(math.max(1, fast.bottom))
	else
		how = "full"
		Draw()
	end
	local t2 = debugprofilestop()
	group.fillFrames = (group.fillFrames or 0) + 1
	group.fillWorst = math.max(group.fillWorst or 0, t2 - t0)
	group.fillRead = math.max(group.fillRead or 0, t1 - t0)
	group.fillDraw = math.max(group.fillDraw or 0, t2 - t1)
	-- (Only when the dev test asks: one small table a frame, never in play.)
	if ns.profileFill then
		local trace = group.fillTrace or {}
		group.fillTrace = trace
		trace[#trace + 1] = { frame = group.fillFrames, names = took, upto = i - 1, read = t1 - t0, draw = t2 - t1,
			pool = #panel.rows, grew = #panel.rows - pool, how = how, why = why }
	end
	return true
end
ns.FillChanges = FillTick -- (the offline check and the dev test)
function ns.BlockedForTest() return blockedList end -- (the dev test)

-- The panels beside the Why window: this log, and the report (WhyPanel.lua), which covers the log.
local sides = {}
-- Beside the Why window while that's up, its top and bottom level with it, on
-- the right (the left with no room there); else where it was, to be dragged.
-- (With no window, the report goes over the log.)
local function DockSide(panel)
	if not panel:IsShown() then return end
	local window = _G.CinematicWhyWindow
	local log = _G.CinematicWhyChanges
	if window and window:IsShown() then
		local right, left = window:GetRight(), window:GetLeft()
		local onLeft = right and left and right + GAP + WIDTH > UIParent:GetWidth() and left - GAP - WIDTH >= 0
		panel:ClearAllPoints()
		if onLeft then
			panel:SetPoint("TOPRIGHT", window, "TOPLEFT", -GAP, 0)
			panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", -GAP, 0)
		else
			panel:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, 0)
			panel:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", GAP, 0)
		end
		panel.docked = window
	elseif panel ~= log and log and log:IsShown() then
		panel:ClearAllPoints()
		panel:SetAllPoints(log)
		panel.docked = log
	elseif panel.docked then
		local left, top, height = panel:GetLeft(), panel:GetTop(), panel:GetHeight()
		panel.docked = nil
		panel:ClearAllPoints()
		panel:SetSize(WIDTH, height and height > 1 and height or HEIGHT)
		if left and top then
			panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		else
			panel:SetPoint("CENTER")
		end
	end
end
local function Dock()
	for _, side in ipairs(sides) do DockSide(side) end
end
ns.DockChanges = Dock -- (the Why window shown, hidden or dragged: WhyPanel.lua)

-- One of them: the Why window's look, dragged with it while it's docked.
function ns.MakeWhySide(name, words, onClose)
	local side = ns.whyDraw.Shell(name, words, WIDTH, HEIGHT, onClose)
	side:SetScript("OnDragStart", function(self)
		self.dragging = self.docked or self
		self.dragging:StartMoving()
	end)
	side:SetScript("OnDragStop", function(self)
		if self.dragging then self.dragging:StopMovingOrSizing() end
		self.dragging = nil
		Dock()
	end)
	side:SetScript("OnHide", function(self)
		if self.dragging then self.dragging:StopMovingOrSizing() end
		self.dragging = nil
	end)
	side:Hide()
	sides[#sides + 1] = side
	return side
end

local function MakePanel()
	local D = ns.whyDraw
	-- (Shut by its X: not opened again by a row's click, only by its button.)
	panel = ns.MakeWhySide("CinematicWhyChanges", L["Log"], function() shut = true end)
	panel.picks, panel.rows = {}, {}

	-- What's going on; a fade fight's link opens Addon Conflicts.
	local verdict = D.Top(panel, WIDTH - 32, L["Pick whose wins"])
	panel.verdict = verdict

	-- (Side by side under it, however tall it is.)
	local function Chip(words, problems)
		return D.Chip(panel, words, function()
			onlyProblems = problems
			panel.scroll:SetVerticalScroll(0)
			Draw()
		end)
	end
	panel.showAll = Chip(L["All"], false)
	panel.showAll:SetPoint("TOPLEFT", verdict, "BOTTOMLEFT", 0, 0)
	panel.showProblems = Chip(L["Problems"], true)
	panel.showProblems:SetPoint("LEFT", panel.showAll, "RIGHT", 6, 0)
	panel.filter = D.Link(panel, L["Filter"], function()
		filterOpen, choosing = not filterOpen, nil
		panel.scroll:SetVerticalScroll(0)
		Draw()
	end)
	panel.filter:SetPoint("TOPRIGHT", verdict, "BOTTOMRIGHT", 0, -2)
	panel.filter.text:ClearAllPoints() -- (at the right edge, as the list under it)
	panel.filter.text:SetPoint("RIGHT", -2, 0)

	local pause = D.Link(panel, L["Pause"], function()
		if not w then return end
		w.paused = not w.paused
		-- (What changed meanwhile is no one's: read again as it starts.)
		if not w.paused then
			for frame, state in pairs(w.frames) do
				local alpha, scale = frame:GetAlpha(), frame:GetScale()
				state.alpha, state.scale = Known(alpha) and alpha or nil, Known(scale) and scale or nil
				state.shown, state.parent = ns.Flag(frame:IsShown()) and true or false, frame:GetParent()
				if not w.all or w.moves then Place(state, frame) end
			end
			Poll(true)
		end
		Draw()
	end)
	panel.pause = pause
	pause:SetPoint("BOTTOMLEFT", 16, 10)
	local clear = D.Link(panel, L["Clear"], function()
		if not w then return end
		wipe(w.lines)
		w.fight, w.fightKind, w.fightTitle, w.skipped = nil, nil, nil, 0
		if w.fightFrames then
			wipe(w.fightFrames)
			wipe(w.fightBy)
		end
		w.burst, w.changed = nil, 0
		for _, state in pairs(w.frames) do
			state.seen = nil
			for _, had in pairs(state.had) do had.puts = nil end
		end
		for _, record in ipairs(blockedList) do w.base[record] = record.count end
		Draw()
	end)
	panel.clear = clear
	clear:SetPoint("LEFT", pause, "RIGHT", 18, 0)
	panel.copy = D.Link(panel, L["Copy log"], CopyLog)
	panel.copy:SetPoint("LEFT", clear, "RIGHT", 18, 0)

	local scroll = D.Scroll(panel)
	scroll:SetPoint("TOPLEFT", panel.showAll, "BOTTOMLEFT", 0, -10)
	scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 40)
	panel.scroll = scroll
	panel.list = CreateFrame("Frame", nil, scroll)
	panel.list:SetSize(WIDTH - 32, 1)
	scroll:SetScrollChild(panel.list)
	-- The boxes behind its lines.
	local C = ns.CardColors()
	for name, edge in pairs({ box = C.EDGE, filterBox = C.EDGE, badBox = RED }) do
		local box = CreateFrame("Frame", nil, panel.list)
		box:SetFrameLevel(panel.list:GetFrameLevel())
		ns.CardBox(box, C.RAISED, edge)
		box:Hide()
		panel[name] = box
	end
	panel.moves = D.Switch(panel.list)
	panel.empty = D.Text(panel.list, "GameFontDisable", "CENTER")
	panel.empty:SetText(L["No problems"])
	panel.empty:Hide()

	local since = 0
	ns.SetOnUpdate(panel, function(_, elapsed)
		Poll()
		if w and w.filling and w.filling[1] then FillTick() end
		since = since + elapsed
		if since < 0.25 then return end
		since = 0
		if drawn ~= version then Draw() end
	end)
	-- (Away: nothing recorded, the hooks find no row.)
	panel:HookScript("OnHide", function() w = nil end)
end

-- The panel up on a row of the Why window (an item of its list), recording
-- it. asked: by its button; a row's own click leaves it shut once its X was
-- clicked. A row with no frame of its own (a whole page's): nothing.
function ns.ShowChanges(item, asked, all)
	if not all and not (item and item.entry) then return false end
	if asked then shut = nil elseif shut then return false end
	if not panel then MakePanel() end
	local key = all and "*" or (item.parent and item.key:find("^part:") and item.parent.key or item.key)
	if not (w and w.key == key and panel:IsShown()) then
		if all then RecordAll() else Record(item) end
		filter, kindFilter, onlyProblems, filterOpen, choosing = "all", "all", false, false, nil
		panel.scroll:SetVerticalScroll(0)
	end
	ns.HideWhyReport() -- (it would cover the log)
	panel:Show()
	Dock()
	Draw()
	return true
end
function ns.HideChanges()
	if panel then panel:Hide() end
end

-- For the dev copy's test and the offline checks: the lines as the panel has
-- them, its verdict and its frame.
function ns.RedrawChanges()
	if panel and w then Draw() end
end
function ns.ChangeLog()
	if not w then return nil end
	local out, lines = {}, Lines()
	for i, line in ipairs(lines) do
		out[i] = { who = line.event and "" or WhoText(line.who), event = line.event, text = LineText(line), kind = line.kind, count = line.count,
			refused = line.refused, frame = line.frame, group = line.group and #line.states or nil, open = line.open,
			filled = line.group and (line.fillAt or 1) - 1 or nil, fillFrames = line.fillFrames, fillWorst = line.fillWorst,
			fillRead = line.fillRead, fillDraw = line.fillDraw, fillTrace = line.fillTrace,
			fillFast = line.fillFast, context = ContextText(line), burst = BurstText(line), start = line.s, finish = line.e,
			at = line.first, lastAt = line.at, writes = line.writes, bursts = line.bursts, gap = line.gap, lastSecret = line.lastSecret }
	end
	local _, heading, text = Verdict(lines)
	return out, heading, text, panel, w
end

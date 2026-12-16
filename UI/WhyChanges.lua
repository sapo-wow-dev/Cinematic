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
-- Cost. Panel never opened: one or two table reads and an addition for each
-- blocked call (Diagnostics.lua's event: they come in hundreds), its name
-- taken apart the first time only, BLOCKED_MAX different ones kept. Panel
-- open: hooks on that row's frames only (FRAMES_MAX), a call that changes
-- nothing costs the compare; one that does reads its stack (a string),
-- STACKS_MAX a second at most; LINES_MAX lines kept; redrawn four times a
-- second, only if something changed. Panel shut: the hooks stay till a
-- /reload (they can't come off), a table read each.
local _, ns = ...
local CreateFrame = ns.TimedFile("UI/WhyChanges.lua")
local L = ns.L

local WIDTH, GAP = 330, 4 -- (the panel; between it and the window)
local HEIGHT = 650 -- (till it's docked: the Why window's)
local FRAMES_MAX, LINES_MAX, BLOCKED_MAX, STACKS_MAX = 8, 60, 200, 40
local MERGE = 1 -- (seconds a line takes more of the same)
local FIGHT_UNDOS, FIGHT_WINDOW = 3, 10 -- (put back so often in so many seconds: a fight)
local SLACK = 0.01
local LINE_HEIGHT = 32
local OURS, GAME, UNKNOWN = "\1ours", "\1game", "\1unknown" -- (no addon's folder is named so)
local OUR_FOLDERS = { Cinematic = true, CinematicDev = true, CinematicCalibration = true, CinematicRecorder = true }
local PINK, GREEN, GOLD, GREY = { 0.95, 0.64, 0.64 }, { 0.56, 0.89, 0.60 }, { 1, 0.82, 0 }, { 0.55, 0.55, 0.55 }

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
local w -- the row being recorded, below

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

-- A change on the log: onto the line of the same addon and kind from the last
-- second (a fade is one line, not one a frame), counted again only if someone
-- else changed it in between.
local function AddLine(who, kind, value)
	local now, lines = GetTime(), w.lines
	local others = false
	for i = #lines, math.max(1, #lines - 5), -1 do
		local line = lines[i]
		if line.kind == kind then
			if line.who == who and now - line.at <= MERGE and (kind ~= "show" or line.value == value) then
				if others or line.passed then line.count = line.count + 1 end
				line.value, line.at, line.clock, line.passed = value, now, time(), nil
				return
			end
			others = others or line.who ~= who
		end
	end
	lines[#lines + 1] = { who = who, kind = kind, value = value, count = 1, at = now, clock = time(), seq = w.seq }
	w.seq = w.seq + 1
	if #lines > LINES_MAX then table.remove(lines, 1) end
end
-- (An older line passed by someone else's newer change: its next is one more.)
local function PassLines(who, kind)
	for i = #w.lines, math.max(1, #w.lines - 5), -1 do
		local line = w.lines[i]
		if line.kind == kind and line.who ~= who then line.passed = true end
	end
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
		had.undos = had.undos + 1
		if had.undos >= FIGHT_UNDOS then
			w.fight, w.fightKind = who, kind
			fights[w.key] = fights[w.key] or {}
			fights[w.key][who] = true
		end
	end
	had.last, had.by[who] = who, value
end

local function Note(state, kind, value)
	local now = GetTime()
	if state.refused[kind] == now then return end -- (the game refused it: the blocked call's line says so)
	if now - w.stacksAt >= 1 then w.stacksAt, w.stacks = now, 0 end
	if w.stacks >= STACKS_MAX then
		w.skipped = w.skipped + 1
		version = version + 1
		return
	end
	w.stacks = w.stacks + 1
	local who = WhoOf(ns.Stack(1, 24, 0))
	PassLines(who, kind)
	AddLine(who, kind, value)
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
		state.alpha = alpha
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
	if not state then return end
	local moved, value = Place(state, frame)
	if moved then Note(state, "move", value) end
end

local HOOKS = { SetAlpha = OnAlpha, Show = OnShown, Hide = OnShown, SetShown = OnShown, SetScale = OnScale,
	SetParent = OnParent, SetPoint = OnPoint }
local hooked = setmetatable({}, { __mode = "k" })
local function HookFrame(frame)
	if hooked[frame] then return end
	hooked[frame] = true
	for method, fn in pairs(HOOKS) do
		if type(frame[method]) == "function" then ns.TimedHook("UI/WhyChanges.lua", frame, method, fn) end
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

local function Record(item)
	local frames, key = FramesOf(item)
	w = { key = key, title = item.title, frames = {}, lines = {}, seq = 1, stacks = 0, stacksAt = 0, skipped = 0,
		base = {} }
	for _, frame in ipairs(frames) do
		local alpha, scale = frame:GetAlpha(), frame:GetScale()
		local state = { refused = {}, had = {}, alpha = Known(alpha) and alpha or nil,
			scale = Known(scale) and scale or nil, shown = ns.Flag(frame:IsShown()) and true or false,
			parent = frame:GetParent() }
		Place(state, frame)
		w.frames[frame] = state
		HookFrame(frame)
	end
	version = version + 1
end

-- What the panel says ------------------------------------------------------------

local function WhoText(who)
	return who == OURS and "Cinematic" or who == GAME and L["The game"] or who == UNKNOWN and L["Unknown"] or who
end
local function WhoColor(who)
	if who == OURS then return GOLD end
	if who == GAME then return { 1, 1, 1 } end
	return who == UNKNOWN and GREY or PINK
end
local REFUSED = { fade = "fading it refused", show = "showing or hiding it refused", move = "placing it refused",
	size = "sizing it refused", parent = "putting it in another frame refused" }
local REFUSED_PART = { fade = "fading a part of it refused", show = "showing or hiding a part of it refused",
	move = "placing a part of it refused", size = "sizing a part of it refused",
	parent = "putting a part of it in another frame refused" }
local function LineText(line)
	local text
	if line.refused then
		local words = (line.part and REFUSED_PART or REFUSED)[line.kind]
		text = words and L[words] or L["%s refused"]:format(line.kind)
	elseif line.kind == "fade" then
		text = line.value and L["faded it to %d%%"]:format(line.value * 100 + 0.5) or L["set its opacity"]
	elseif line.kind == "show" then
		text = line.value and L["showed it"] or L["hid it"]
	elseif line.kind == "size" then
		text = L["sized it to %d%%"]:format(line.value * 100 + 0.5)
	else
		text = line.kind == "move" and L["moved it"] or L["put it in another frame"]
	end
	if line.count > 1 then text = ("%s  x%d"):format(text, line.count) end
	return text
end

-- Every line, the newest first: the recorded ones, and the refused calls on
-- its frames and their buttons since you logged in (or cleared it), one line
-- for each addon and kind.
local function Lines()
	Resolve()
	local list, byKind = {}, {}
	for _, line in ipairs(w.lines) do list[#list + 1] = line end
	for _, record in ipairs(blockedList) do
		local count = record.count - (w.base[record] or 0)
		if count > 0 and record.key == w.key then
			local part = record.frame ~= record.root
			local id = record.who .. "|" .. record.kind .. (part and "|part" or "")
			local line = byKind[id]
			if not line then
				line = { who = record.who, kind = record.kind, part = part, refused = true, count = 0, at = 0, seq = 0 }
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
		return (a.who .. a.kind .. tostring(a.part)) < (b.who .. b.kind .. tostring(b.part))
	end)
	return list
end

-- The verdict: its color, heading and line, and the page that settles it.
local FOUGHT = { fade = "%s and Cinematic keep undoing each other's fade.",
	show = "%s and Cinematic keep showing and hiding it against each other.",
	move = "%s and Cinematic keep moving it back.", size = "%s and Cinematic keep sizing it back.",
	parent = "%s and Cinematic keep taking it from each other." }
local function Verdict(lines)
	if w.fight then
		return PINK, L["Fighting over it"], L[FOUGHT[w.fightKind]]:format(w.fight),
			w.fightKind == "fade" and ns.conflictsPageMade and "Addon Conflicts" or nil
	end
	local named, others, has = {}, {}, {}
	for _, line in ipairs(lines) do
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
		return PINK, L["Changes refused by the game"],
			L["It names %s. The frame can go missing or out of place until the fight ends."]:format(table.concat(named, ", "))
	end
	if #lines == 0 then
		return GREY, L["Nothing has changed it yet"], L["Keep playing: this fills in by itself."]
	end
	return GREEN, L["No one is fighting over it"], #others > 0
		and L["Also changed by %s."]:format(table.concat(others, ", ")) or L["No other addon has changed it."]
end

-- The panel ----------------------------------------------------------------------

local panel, drawn, shut
local filter = "all"
local Draw

local function Clock(at)
	return at and date("%H:%M:%S", at) or ""
end

local function CopyLog()
	if not w then return end
	local lines = Lines()
	local _, heading, text = Verdict(lines)
	local out = { ("Cinematic %s, %s"):format(ns.Version and ns.Version() or "?",
		ns.isRetail and "retail" or ("game " .. tostring(select(4, GetBuildInfo())))),
		("Who changes %s"):format(w.title), heading .. ": " .. text, "" }
	for frame in pairs(w.frames) do
		out[#out + 1] = "Frame: " .. tostring(frame.GetName and frame:GetName() or "unnamed")
	end
	if w.skipped > 0 then out[#out + 1] = ("%d changes came too fast to read"):format(w.skipped) end
	out[#out + 1] = ""
	for _, line in ipairs(lines) do
		out[#out + 1] = ("%s  %s: %s"):format(Clock(line.clock), WhoText(line.who), LineText(line))
	end
	ns.ShowReportText(L["Who changes it"], L["Press Ctrl+C to copy this, then paste it to us on Discord or in a bug report."],
		table.concat(out, "\n"))
end

local function Chip(index)
	local chip = panel.chips[index]
	if chip then return chip end
	chip = CreateFrame("Button", nil, panel)
	chip:SetHeight(20)
	chip.back = chip:CreateTexture(nil, "BACKGROUND")
	chip.back:SetAllPoints()
	chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	chip.text:SetPoint("CENTER")
	chip:SetScript("OnClick", function(self)
		filter = self.who
		Draw()
	end)
	panel.chips[index] = chip
	return chip
end

local function Line(index)
	local row = panel.rows[index]
	if row then return row end
	row = CreateFrame("Frame", nil, panel.list)
	row:SetHeight(LINE_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * LINE_HEIGHT)
	row:SetPoint("RIGHT", panel.list, "RIGHT")
	local rule = row:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 1, 1, 0.08)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	rule:SetHeight(1)
	row.clock = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.clock:SetPoint("TOPLEFT", 2, -4)
	row.who = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.who:SetPoint("TOPLEFT", 62, -4)
	row.who:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.who:SetJustifyH("LEFT")
	row.who:SetWordWrap(false)
	row.what = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.what:SetPoint("TOPLEFT", row.who, "BOTTOMLEFT", 0, -2)
	row.what:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.what:SetJustifyH("LEFT")
	row.what:SetWordWrap(false)
	panel.rows[index] = row
	return row
end

function Draw()
	if not (panel and w) then return end
	drawn = version
	local lines = Lines()
	local color, heading, text, page = Verdict(lines)
	local verdict = panel.verdict
	verdict.stripe:SetColorTexture(color[1], color[2], color[3])
	verdict.title:SetText(w.title)
	verdict.heading:SetText(heading)
	verdict.heading:SetTextColor(color[1], color[2], color[3])
	verdict.text:SetText(text .. (page and " " .. L["Click to pick whose wins."] or ""))
	verdict.page = page
	verdict:SetHeight(8 + verdict.title:GetStringHeight() + 3 + verdict.heading:GetStringHeight() + 3
		+ verdict.text:GetStringHeight() + 8)

	-- The filters: All, then each who in the log, on as many lines as they need.
	local whos, has = { "all" }, {}
	for _, line in ipairs(lines) do
		if not has[line.who] then
			has[line.who] = true
			whos[#whos + 1] = line.who
		end
	end
	if filter ~= "all" and not has[filter] then filter = "all" end
	local x, y, room = 0, 0, WIDTH - 32
	for i, who in ipairs(whos) do
		local chip = Chip(i)
		chip.who = who
		chip.text:SetText(who == "all" and L["All"] or WhoText(who))
		local width = math.min(room, chip.text:GetStringWidth() + 16)
		if x > 0 and x + width > room then x, y = 0, y + 24 end
		chip:SetWidth(width)
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", verdict, "BOTTOMLEFT", x, -8 - y)
		x = x + width + 4
		local chosen = who == filter
		chip.back:SetColorTexture(1, chosen and 0.82 or 1, chosen and 0 or 1, chosen and 0.16 or 0.05)
		if chosen then chip.text:SetTextColor(1, 0.82, 0) else chip.text:SetTextColor(0.85, 0.82, 0.76) end
		chip:Show()
	end
	for i = #whos + 1, #panel.chips do panel.chips[i]:Hide() end
	panel.scroll:SetPoint("TOPLEFT", verdict, "BOTTOMLEFT", 0, -8 - y - 20 - 8)

	local rows = 0
	for _, line in ipairs(lines) do
		if filter == "all" or line.who == filter then
			rows = rows + 1
			local row = Line(rows)
			local whoColor = WhoColor(line.who)
			row.clock:SetText(Clock(line.clock))
			row.who:SetText(WhoText(line.who))
			row.who:SetTextColor(whoColor[1], whoColor[2], whoColor[3])
			row.what:SetText(LineText(line))
			if line.refused then row.what:SetTextColor(PINK[1], PINK[2], PINK[3]) else row.what:SetTextColor(1, 1, 1) end
			row:Show()
		end
	end
	for i = rows + 1, #panel.rows do panel.rows[i]:Hide() end
	panel.list:SetHeight(math.max(1, rows * LINE_HEIGHT))
	panel.pause:SetText(w.paused and L["Resume"] or L["Pause"])
	panel.hint:SetText((w.paused and L["Paused."])
		or (w.skipped > 0 and L["Recording. %d changes came too fast to read."]:format(w.skipped))
		or L["Recording while this is open."])
end

-- Beside the Why window while that's up, its top and bottom level with it, on
-- the right (the left with no room there); else where it was, to be dragged.
local function Dock()
	if not (panel and panel:IsShown()) then return end
	local window = _G.CinematicWhyWindow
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
ns.DockChanges = Dock -- (the Why window shown, hidden or dragged: WhyPanel.lua)

local function MakePanel()
	panel = CreateFrame("Frame", "CinematicWhyChanges", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("HIGH")
	panel:EnableMouse(true)
	tinsert(UISpecialFrames, "CinematicWhyChanges") -- Escape closes it, as it does the Why window
	panel:SetMovable(true)
	panel:RegisterForDrag("LeftButton")
	-- (Docked, dragging it drags the two.)
	panel:SetScript("OnDragStart", function(self)
		self.dragging = self.docked or self
		self.dragging:StartMoving()
	end)
	panel:SetScript("OnDragStop", function(self)
		if self.dragging then self.dragging:StopMovingOrSizing() end
		self.dragging = nil
		Dock()
	end)
	if panel.SetBackdrop then
		panel:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
	end
	if ns.SkinWindow then ns.SkinWindow(panel) end
	panel.chips, panel.rows = {}, {}

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText(L["Who changes it"])
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	if ns.SkinClose then ns.SkinClose(close) end
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function()
		shut = true -- (not opened again by a row's click, only by its button)
		panel:Hide()
	end)

	-- The verdict: the row, what's going on; a fade fight's click opens Addon Conflicts.
	local verdict = CreateFrame("Button", nil, panel)
	verdict:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	verdict:SetWidth(WIDTH - 32)
	verdict:SetHeight(64)
	local back = verdict:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(1, 1, 1, 0.05)
	verdict.stripe = verdict:CreateTexture(nil, "ARTWORK")
	verdict.stripe:SetPoint("TOPLEFT")
	verdict.stripe:SetPoint("BOTTOMLEFT")
	verdict.stripe:SetWidth(3)
	local above
	for _, info in ipairs({ { "title", "GameFontNormal" }, { "heading", "GameFontHighlight" },
		{ "text", "GameFontHighlightSmall" } }) do
		local text = verdict:CreateFontString(nil, "OVERLAY", info[2])
		if above then text:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -3) else text:SetPoint("TOPLEFT", 12, -8) end
		text:SetWidth(WIDTH - 32 - 20)
		text:SetJustifyH("LEFT")
		verdict[info[1]], above = text, text
	end
	verdict:SetScript("OnClick", function(self)
		if self.page then ns.OpenOptions(self.page) end
	end)
	panel.verdict = verdict

	local pause = ns.PanelButton(panel)
	pause:SetSize(90, 24)
	pause:SetText(L["Pause"])
	pause:SetPoint("BOTTOMLEFT", 16, 14)
	pause:SetScript("OnClick", function()
		if not w then return end
		w.paused = not w.paused
		-- (What changed meanwhile is no one's: read again as it starts.)
		if not w.paused then
			for frame, state in pairs(w.frames) do
				local alpha, scale = frame:GetAlpha(), frame:GetScale()
				state.alpha, state.scale = Known(alpha) and alpha or nil, Known(scale) and scale or nil
				state.shown, state.parent = ns.Flag(frame:IsShown()) and true or false, frame:GetParent()
				Place(state, frame)
			end
		end
		Draw()
	end)
	panel.pause = pause
	local clear = ns.PanelButton(panel)
	clear:SetSize(80, 24)
	clear:SetText(L["Clear"])
	clear:SetPoint("LEFT", pause, "RIGHT", 8, 0)
	clear:SetScript("OnClick", function()
		if not w then return end
		wipe(w.lines)
		w.fight, w.fightKind, w.skipped = nil, nil, 0
		for _, record in ipairs(blockedList) do w.base[record] = record.count end
		Draw()
	end)
	local copy = ns.PanelButton(panel)
	copy:SetSize(100, 24)
	copy:SetText(L["Copy log"])
	copy:SetPoint("LEFT", clear, "RIGHT", 8, 0)
	copy:SetScript("OnClick", CopyLog)
	panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.hint:SetPoint("BOTTOMLEFT", pause, "TOPLEFT", 0, 8)
	panel.hint:SetWidth(WIDTH - 32)
	panel.hint:SetJustifyH("LEFT")
	panel.hint:SetWordWrap(false)

	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	if ns.SkinScroll then ns.SkinScroll(scroll) end
	scroll:SetPoint("TOPLEFT", verdict, "BOTTOMLEFT", 0, -36)
	scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -34, 14 + 24 + 8 + 14 + 8)
	panel.scroll = scroll
	panel.list = CreateFrame("Frame", nil, scroll)
	panel.list:SetSize(WIDTH - 16 - 34, 1)
	scroll:SetScrollChild(panel.list)

	local since = 0
	ns.SetOnUpdate(panel, function(_, elapsed)
		since = since + elapsed
		if since < 0.25 then return end
		since = 0
		if drawn ~= version then Draw() end
	end)
	-- (Away: nothing recorded, the hooks find no row.)
	panel:SetScript("OnHide", function(self)
		if self.dragging then self.dragging:StopMovingOrSizing() end
		self.dragging, w = nil, nil
	end)
	panel:Hide()
end

-- The panel up on a row of the Why window (an item of its list), recording
-- it. asked: by its button; a row's own click leaves it shut once its X was
-- clicked. A row with no frame of its own (a whole page's): nothing.
function ns.ShowChanges(item, asked)
	if not (item and item.entry) then return false end
	if asked then shut = nil elseif shut then return false end
	if not panel then MakePanel() end
	local key = item.parent and item.key:find("^part:") and item.parent.key or item.key
	if not (w and w.key == key and panel:IsShown()) then
		Record(item)
		filter = "all"
		panel.scroll:SetVerticalScroll(0)
	end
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
function ns.ChangeLog()
	if not w then return nil end
	local out, lines = {}, Lines()
	for i, line in ipairs(lines) do
		out[i] = { who = WhoText(line.who), text = LineText(line), kind = line.kind, count = line.count,
			refused = line.refused }
	end
	local _, heading, text = Verdict(lines)
	return out, heading, text, panel, w
end

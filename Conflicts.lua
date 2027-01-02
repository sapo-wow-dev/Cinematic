-- Addon Conflicts: features another addon has its own version of (the rows,
-- picks and gates: AddonSupport.lua's ns.AddConflict and ns.AddFeatureYield;
-- the addons' rows: Support/). Here: holding the other addon's version at
-- alpha 0 while a row's pick is Ours and Cinematic's is on (its settings left
-- be), the Addons > Conflicts page, and the window that comes
-- up at login over everything (the welcome window too) while a conflict with
-- both versions on has no pick yet.

local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("Conflicts.lua")
local L = ns.L

local NONE = {}
-- The page's groups, in order.
local GROUPS = {
	{ key = "scenes", label = "Cards and scenes" },
	{ key = "quest", label = "Quest Vision" },
	{ key = "windows", label = "Windows" },
	{ key = "frames", label = "Frames" },
	{ key = "style", label = "Style" },
}
local PICK_LABELS = { theirs = "Theirs", ours = "Ours", both = "Both" }
local PICK_TIPS = {
	theirs = "%s's version plays, and Cinematic's stands aside while it's on.",
	ours = "Cinematic's version plays, and %s's is hidden while Cinematic's is on. Its settings stay as they are.",
	both = "Both play, Cinematic's and %s's.",
}
local PAGE = "Addon Conflicts"
-- Addons with rows (Support/): the page is listed with one of them loaded.
-- (EllesmereUI: its rows were never on the page with it alone, 2026-11-25.)
-- (ControllerForever: its Loot roll, Quest talk and Shoulder Cam rows, checkup 2026-12-11.)
local ADDONS = { "ControllerForever", "DaylightUI", "DynamicCam", "ElvUI", "EllesmereUI", "FlareUI", "ForeverImmersion",
	"HealKit", "Leatrix_Plus", "NaowhForever_QoL", "RareScanner" }

-- Holding their frames hidden ------------------------------------------------

-- A held frame stays at alpha 0 whatever it sets (its tweens set alpha), and
-- lets mouse and keys through (an AFK screen takes both). Let go, it gets
-- back the alpha it last set itself.
local held = setmetatable({}, { __mode = "k" }) -- frame -> { mouse =, keyboard = } it had
local hooked = setmetatable({}, { __mode = "k" })
local own = setmetatable({}, { __mode = "k" }) -- frame -> the alpha it last set itself
local applying = false
-- Frames a clash row (ApplyClash, method Hold) holds: it has no hide list, so
-- UpdateConflictHolds would let its frame go within half a second. Audit 2026-12-19.
local clashHeld = setmetatable({}, { __mode = "k" })

local function Known(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function Zero(frame)
	applying = true
	frame:SetAlpha(0)
	applying = false
end

local function Hook(frame)
	if hooked[frame] then return end
	hooked[frame] = true
	local alpha = ns.OwnAlpha(frame)
	own[frame] = Known(alpha) and alpha or nil
	hooksecurefunc(frame, "SetAlpha", ns.Profiled("Addon Conflicts hide", function(self, value)
		if applying or ns.DetachedWriting() then return end
		own[self] = Known(value) and value or nil
		if held[self] then Zero(self) end
	end))
	if frame.HookScript then -- (a texture has none: an addon's backdrop pieces)
		frame:HookScript("OnShow", function(self)
			if held[self] then Zero(self) end
		end)
	end
end

local function Hold(frame)
	if held[frame] then return end
	Hook(frame)
	local had = {}
	-- (Mouse and keys of a protected frame can't change in a fight: left alone then,
	-- only its alpha held.)
	local locked = InCombatLockdown and InCombatLockdown() and frame.IsProtected and frame:IsProtected()
	if not locked and frame.IsMouseEnabled and frame:IsMouseEnabled() then
		had.mouse = true
		frame:EnableMouse(false)
	end
	if not locked and frame.IsKeyboardEnabled and frame:IsKeyboardEnabled() then
		had.keyboard = true
		frame:EnableKeyboard(false)
	end
	held[frame] = had
	ns.alphaHolds[frame] = true -- (CineMode's fade: not to be written round, Frames.lua)
	Zero(frame)
end

local function Release(frame)
	local had = held[frame]
	if not had then return end
	held[frame] = nil
	ns.alphaHolds[frame] = false
	if had.mouse then frame:EnableMouse(true) end
	if had.keyboard then frame:EnableKeyboard(true) end
	applying = true
	frame:SetAlpha(own[frame] or 1)
	applying = false
end

local function FramesOf(row)
	local hide = row.hide
	if type(hide) == "function" then
		local ok, list = pcall(hide)
		return ok and type(list) == "table" and list or NONE
	end
	local out = {}
	for _, name in ipairs(hide or NONE) do
		local frame = _G[name]
		if type(frame) == "table" and frame.SetAlpha then out[#out + 1] = frame end
	end
	return out
end

-- Whether a row's other version is held hidden now: its pick Ours, theirs on,
-- and Cinematic's on.
local function Holding(row)
	if not row.hide or ns.ConflictPick(row) ~= "ours" or not ns.ConflictTheirsOn(row) then return false end
	return ns.ConflictOursOn(row)
end

-- Every row's frames held or let go, as their picks and states say.
local want = {}
function ns.UpdateConflictHolds()
	wipe(want)
	for frame in pairs(clashHeld) do want[frame] = true end
	for _, row in ipairs(ns.CONFLICTS) do
		if Holding(row) then
			for _, frame in ipairs(FramesOf(row)) do want[frame] = true end
		end
	end
	for frame in pairs(held) do
		if not want[frame] then Release(frame) end
	end
	for frame in pairs(want) do Hold(frame) end
end

-- Looked at twice a second once there's a row (their frames are made as
-- they're first needed, and their versions switch on and off in their own
-- options), and just after a line that can bring a chat bubble.
-- (Audit 2026-11-25: only while a row that hides frames has Ours picked, or a frame is
-- still held to let go. It ran for good once any row existed, every pick Theirs too.)
local loopFrame
local BUBBLE_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL",
	"CHAT_MSG_PARTY" }
local function Tick()
	ns.UpdateConflictHolds()
end
local function HoldsWanted()
	if next(held) then return true end
	for _, row in ipairs(ns.CONFLICTS) do
		if row.hide and ns.ConflictPick(row) == "ours" then return true end
	end
	return false
end
function ns.OnConflictAdded()
	if loopFrame then return end
	loopFrame = CreateFrame("Frame")
	ns.FeatureLoop(loopFrame, ns.Profiled("Addon Conflicts", Tick), HoldsWanted, 0.5)
	local watcher = CreateFrame("Frame")
	for _, event in ipairs(BUBBLE_EVENTS) do watcher:RegisterEvent(event) end
	watcher:SetScript("OnEvent", function()
		if HoldsWanted() then C_Timer.After(0.05, Tick) end
	end)
end

-- A row's pick, saved; its effects at once.
function ns.SetConflictPick(row, pick)
	ns.GetDB().conflictPicks[row.id] = pick
	if row.onPick then pcall(row.onPick, pick) end
	ns.UpdateConflictHolds()
	if loopFrame then ns.WakeFeatureLoop(loopFrame) end -- (Audit 2026-11-25)
	if ns.ConflictsChanged then ns.ConflictsChanged() end
end

-- Rows, in the page's order (by group, then as added).
local function Ordered(only)
	local list = {}
	for _, group in ipairs(GROUPS) do
		for _, row in ipairs(ns.CONFLICTS) do
			if row.group == group.key and (not only or only(row)) then list[#list + 1] = row end
		end
	end
	for _, row in ipairs(ns.CONFLICTS) do
		local known = false
		for _, group in ipairs(GROUPS) do known = known or row.group == group.key end
		if not known and (not only or only(row)) then list[#list + 1] = row end
	end
	return list
end

-- The ones the window asks about: no pick yet, and both versions on (with
-- Cinematic's off there's nothing to pick between). A clash the finder made
-- (row.found) never is: it picked Theirs and said so in chat, and its row is
-- on the page to change. (Run q22e5: its row had no pick at a reload and
-- the window opened over the game, CineMode on; why it had none isn't known.)
function ns.ConflictUndecided(row)
	if row.found then return false end
	local _, picked = ns.ConflictPick(row)
	return not picked and ns.ConflictTheirsOn(row) and ns.ConflictOursOn(row)
end
local Undecided = ns.ConflictUndecided

-- The row's line for the page and window: what it is, and what Ours does.
-- (row.translated: its about is in the player's words already, a found clash's.)
local function About(row)
	if row.translated and row.about then return row.about .. "." end
	return L[row.about or row.label] .. "."
end

-- /cine why: what an addon's frame under the cursor is to a row, or nil.
function ns.ConflictOfFrame(frame)
	for _, row in ipairs(ns.CONFLICTS) do
		for _, each in ipairs(FramesOf(row)) do
			if each == frame then return row end
		end
	end
	return nil
end
-- (row.labels: a row's own word for a pick, the fight rows' Auto for Both.)
function ns.ConflictPickLabel(pick, row)
	local own = row and row.labels and row.labels[pick]
	return own or L[PICK_LABELS[pick] or pick]
end

-- A tip on hover, beside a flat button's own lighting up.
local function HoverTip(button, text)
	button:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(text, nil, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- The pick buttons -------------------------------------------------------------

-- Theirs / Ours / Both side by side (Both left out for a row with one look),
-- the pick filled in gold; an unpicked row's Theirs only edged in it.
local GOLD_FILL, GOLD_EDGE = { 0.5, 0.38, 0.05 }, { 0.62, 0.48, 0.08 }
local function PickButtons(parent, onPick)
	local F = ns.FlatStyle
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(3 * 58 + 2 * 2, 22)
	holder.buttons = {}
	for i, pick in ipairs({ "theirs", "ours", "both" }) do
		local b = F.Button(holder, L[PICK_LABELS[pick]], "box", function() onPick(holder.row, pick) end)
		b:SetSize(58, 22)
		b:SetPoint("LEFT", (i - 1) * 60, 0)
		b.pick = pick
		b:HookScript("OnEnter", function(self)
			if not holder.row then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(ns.ConflictPickLabel(pick, holder.row), 1, 1, 1)
			-- (A row's own words for a pick, row.tips[pick], where the usual ones
			-- don't fit: ForeverImmersion's Ours ticks its Don't fade.)
			local tip = holder.row.tips and holder.row.tips[pick]
			if tip and not holder.row.translated then tip = L[tip] end
			GameTooltip:AddLine(tip or L[PICK_TIPS[pick]]:format(holder.row.addon), nil, nil, nil, true)
			GameTooltip:Show()
		end)
		b:HookScript("OnLeave", function() GameTooltip:Hide() end)
		holder.buttons[i] = b
	end
	function holder:SetRow(row)
		holder.row = row
		local pick, picked = ns.ConflictPick(row)
		for _, b in ipairs(holder.buttons) do
			b:SetShown(not (b.pick == "both" and row.noBoth))
			b.text:SetText(ns.ConflictPickLabel(b.pick, row))
			local on = b.pick == pick
			F.Flat(b, (on and picked) and GOLD_FILL or F.RAISED, on and GOLD_EDGE or F.EDGE)
			F.Color(b.text, on and F.WHITE or F.SOFT)
		end
	end
	return holder
end

-- Clashes found ----------------------------------------------------------------
-- Another addon setting a frame's alpha back while CineMode fades it: the two
-- put their own back in turn and the frame flashes (many players' "flashing
-- with my other addons"). Frames.lua counts our put-backs (ReapplyIfChanged):
-- CLASH_PUTBACKS in CLASH_WINDOW s calls ns.OnFrameFought. Then, once per frame
-- a session, a hook on its SetAlpha listens a while and reads the callers'
-- stacks (LISTEN_CALLS at most: a string each) for the first addon folder
-- that isn't ours or the game's. Named twice: a row in the Frames group here,
-- picked Theirs (CineMode lets the frame go, a frame yield), one chat line,
-- saved (db.clashesFound, the account's) so the row is back at each login
-- while that addon loads. Ours: CineMode keeps fading it and follows their
-- SetAlpha at once (the same hook), fading relative to what they set, so
-- nothing shows between. No name (the game's own code, an animation, a secret
-- stack): only a log line. (Alpha only: a frame shown again and again isn't
-- counted.)
ns.CLASH_PUTBACKS, ns.CLASH_WINDOW = 6, 10
local LISTEN_FOR, LISTEN_CALLS, NAMED_TWICE = 15, 12, 2
local OWN_FOLDERS = { Cinematic = true, CinematicDev = true, CinematicCalibration = true, CinematicRecorder = true }
local clashes = {} -- frame name -> { name =, folder =, row =, live = }
local clashOf = setmetatable({}, { __mode = "k" }) -- frame -> its clash
local judged = setmetatable({}, { __mode = "k" }) -- frame -> true: listened to this session
local listening = setmetatable({}, { __mode = "k" }) -- frame -> { name =, ends =, calls =, named = {} }
local listenHooked = setmetatable({}, { __mode = "k" })

-- Who called SetAlpha: the first addon folder in the stack past the hook's
-- own lines (ns.Stack's, OnListenedAlpha's, ns.Profiled's wrapper and its
-- Run, the TimedHook wrapper's) and the game's (Blizzard_). Ours there (a
-- Show hook of ours putting the fade back, Frames.lua) names no one: before,
-- the addon whose Show set it off further down was blamed, the frame left to
-- it for good (audit 2026-12-10, card 2026-12-10-clash-owner-ours.md).
local HOOK_FILES = { ["Checks.lua"] = true, ["Conflicts.lua"] = true, ["Profiler.lua"] = true, ["Modules.lua"] = true }
-- (In game a line is "[Interface/AddOns/Cinematic/Checks.lua]:50: ...": the "]"
-- kept on the file's name made the hook's own lines count as our code calling,
-- so no one was ever named, v2.1.51 to v2.1.59.)
local function OwnerOf(stack)
	local leading = true
	for folder, file in stack:gmatch("AddOns[\\/]([^\\/]+)[\\/]([^:%]\"\n]+)\"?%]?:") do
		if not (leading and OWN_FOLDERS[folder] and HOOK_FILES[file]) then
			leading = false
			if not folder:find("^Blizzard_") then
				if OWN_FOLDERS[folder] then return nil end
				return folder
			end
		end
	end
	return nil
end
ns.ClashOwnerOf = OwnerOf -- (the offline check)

local function ClashPick(clash)
	return (ns.ConflictPick(clash.row))
end
-- Still saved (not forgotten: ns.ForgetClash, the dev test's clean-up).
local function Active(clash)
	local found = ns.db and ns.db.clashesFound
	return type(found) == "table" and found[clash.name] == clash.folder
end

-- Its pick put to work: Theirs lets the frame go (the yield below), Ours
-- follows their SetAlpha at once.
-- (The Method, ns.FrameMethod below: how Ours is kept. Auto is what ran before
-- methods: follow their SetAlpha at once. Tick: followed by the pass only, no
-- hook of ours on their frame. Show: Auto, and a frames pass woken when they show
-- the frame again. Hold: alpha 0, mouse and keys off, till released. Leave
-- alone: let go, as Theirs. Hooked ones stay hooked: a hook can't be taken off,
-- see Frames.lua's OnOwnSetAlpha, so an inert one does nothing.)
local Ledger -- (the fight ledger, below)
local showWatched = setmetatable({}, { __mode = "k" })
local function WatchShow(frame)
	if showWatched[frame] ~= nil or not frame.HookScript then return end
	showWatched[frame] = false
	ns.TimedHookScript("Conflicts.lua", frame, "OnShow", function(self)
		if showWatched[self] then
			ns.framesWake = "addon shown again"
			if ns.WakeTick then ns.WakeTick("addon shown again") end
		end
	end)
end
local function ApplyClash(clash)
	local method = ns.FrameMethod(clash.row)
	local ours = Active(clash) and ClashPick(clash) == "ours" and method ~= "leave"
	local frame = _G[clash.name]
	local hold = ours and method == "hold" and type(frame) == "table" and frame.SetAlpha ~= nil
	local want = ours and not hold and (method == "tick" and "tick" or "hook") or false
	if want ~= clash.following then
		if clash.following then ns.FollowOwnAlpha({ clash.name }, true, true) end
		if want then ns.FollowOwnAlpha({ clash.name }, want == "hook", false) end
		clash.following = want
	end
	if hold and not clash.holding then
		Hold(frame)
		clashHeld[frame] = true
		clash.holding = true
	elseif not hold and clash.holding then
		if type(frame) == "table" then
			clashHeld[frame] = nil
			Release(frame)
		end
		clash.holding = false
	end
	if type(frame) == "table" and frame.HookScript then
		WatchShow(frame)
		showWatched[frame] = ours and method == "show" or false
	end
	ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
	-- (The frames pass at once, Core.lua: its SyncSwitches lets the frame go
	-- or picks it up. Without it, it waited for the pass's timer, up to 5 s,
	-- still flashing: run q3b44.)
	ns.framesWake = "addon clash"
	if ns.WakeTick then ns.WakeTick("addon clash") end
end

local function ClashRow(name, folder)
	local clash = clashes[name]
	if clash and clash.folder == folder then return clash end
	clash = { name = name, folder = folder, following = false }
	clash.row = ns.AddConflict({ key = "clash:" .. name, addon = folder, label = name, group = "frames",
		noBoth = true, found = true,
		-- (Translated here, with the addon's name in: translated says the
		-- page and window show about and tips as they are, no L[] again.)
		translated = true,
		about = L["%s sets this frame's fade too. With both fading it, it flashed"]:format(folder),
		theirs = function() return clash.live or ns.AddOnLoaded(folder) end,
		tips = {
			theirs = L["%s fades this frame, and CineMode leaves it alone."]:format(folder),
			ours = L["CineMode fades this frame, on top of what %s sets, so it doesn't flash."]:format(folder),
		},
		onPick = function() ApplyClash(clash) end })
	clashes[name] = clash
	local frame = _G[name]
	if type(frame) == "table" then clashOf[frame] = clash end
	return clash
end

ns.AddFrameYield(function(frame)
	local clash = clashOf[frame]
	if clash and Active(clash) and (ClashPick(clash) == "theirs" or ns.FrameMethod(clash.row) == "leave") then return clash.folder end
	return nil
end)

local function Found(frame, name, folder)
	local db = ns.GetDB()
	db.clashesFound[name] = folder
	db.conflictPicks[folder .. ":clash:" .. name] = "theirs"
	local clash = ClashRow(name, folder)
	clash.live = true
	if ns.NoteFight then ns.NoteFight(name, nil, folder) end
	clashOf[frame] = clash
	ApplyClash(clash)
	ns.Log("support", ("Clash: %s sets %s's alpha against CineMode's fade: left to it (Theirs)"):format(folder, name))
	ns.Print(L["%s also fades %s, and with both fading it, it flashed. Cinematic left it to %s. To change " ..
		"that: Addons > Conflicts%s."]:format(folder, name, folder,
		ns.conflictsPageMade and "" or L[" (after a /reload)"]))
	if ns.ConflictsChanged then ns.ConflictsChanged() end
end

local function StopListening(frame, l, why)
	listening[frame] = nil
	ns.Log("support", ("Clash: %s put back %d times in %d s, %s"):format(l.name, ns.CLASH_PUTBACKS,
		ns.CLASH_WINDOW, why))
	if ns.NoteFight then ns.NoteFight(l.name, nil, false) end
end

-- (ns.clashStats: the dev test's cost count, nil in play: idle hook calls,
-- listened calls and the ms their stacks took, frames flagged.)
local OnListenedAlpha = ns.Profiled("Clash finder hook", function(frame)
	local l = listening[frame]
	local stats = ns.clashStats
	if not l then
		if stats then stats.idle = stats.idle + 1 end
		return
	end
	if GetTime() > l.ends then
		StopListening(frame, l, "no addon named (the game's own code, an animation or a secret stack)")
		return
	end
	l.calls = l.calls + 1
	local t0 = stats and debugprofilestop()
	local folder = OwnerOf(ns.Stack(1, 20, 0))
	if stats then
		stats.listened = stats.listened + 1
		stats.listenMs = stats.listenMs + debugprofilestop() - t0
	end
	if folder then
		l.named[folder] = (l.named[folder] or 0) + 1
		if l.named[folder] >= NAMED_TWICE then
			listening[frame] = nil
			Found(frame, l.name, folder)
			return
		end
	end
	if l.calls >= LISTEN_CALLS then
		StopListening(frame, l, "no addon named twice in " .. LISTEN_CALLS .. " calls")
	end
end)

-- Frames.lua: a faded frame put back CLASH_PUTBACKS times in CLASH_WINDOW s.
function ns.OnFrameFought(entry)
	local frame, name = entry.frame, entry.name
	if judged[frame] or entry.ownAlpha or not name or (clashes[name] and Active(clashes[name]))
		or ns.FrameYieldedTo(frame) then
		return
	end
	judged[frame] = true
	Ledger(frame)
	if ns.NoteFight then ns.NoteFight(name, entry) end -- (Recent's line, Why window)
	local stats = ns.clashStats
	if stats then stats.flagged[#stats.flagged + 1] = name end
	listening[frame] = { name = name, ends = GetTime() + LISTEN_FOR, calls = 0, named = {} }
	if not listenHooked[frame] then
		listenHooked[frame] = true
		ns.TimedHook("Conflicts.lua", frame, "SetAlpha", OnListenedAlpha)
	end
end

-- Methods and the fight ledger ---------------------------------------------------
-- How a fought frame is held (the Method, beside who wins: Theirs / Ours / Both).
-- Saved account-wide in db.frameMethods[row id] (absent = Auto, what ran before
-- methods existed: nothing changes for anyone who doesn't pick one). The Auto
-- row only *says* what it would suggest from what the ledger saw (ns.FightFacts);
-- it never switches to it by itself.
ns.FRAME_METHODS = {
	{ value = "auto", text = "Auto", tip = "What runs without a choice: Cinematic follows the other addon's changes at once once it keeps doing it." },
	{ value = "tick", text = "On the tick", tip = "Cinematic checks in its normal pass only and puts its fade back then. Nothing is hooked on their frame. Cheapest; the frame may show for a moment." },
	{ value = "reactive", text = "Reactive", tip = "Cinematic puts its fade back the moment they set the alpha, however often. A hook on their frame." },
	{ value = "show", text = "Reactive + show", tip = "Reactive, and Cinematic also checks the moment they show the frame again." },
	{ value = "hold", text = "Hold", clash = true, tip = "The frame is kept at alpha 0 with the mouse and keys off, until you pick another." },
	{ value = "leave", text = "Leave alone", tip = "Cinematic stops fading this frame, as Theirs does, for this frame only." },
}
local METHOD_KIND = { pingpong = "reactive", show = "show", fade = "reactive", late = "tick" }
local KIND_TEXT = {
	pingpong = "Ping-pong (it flickers)", show = "Shown again by them", fade = "Their own fade", late = "A late write",
}
function ns.FrameMethodOf(id)
	local db = ns.db
	local methods = db and type(db.frameMethods) == "table" and db.frameMethods
	return methods and methods[id] or "auto"
end
function ns.FrameMethod(row) return ns.FrameMethodOf(row.id) end
-- "clash" (one frame), "fight" (an addon row's frames) or nil: only those hold frames.
function ns.FrameMethodKind(row)
	local key = row and row.key
	if type(key) ~= "string" then return nil end
	if key:find("^clash:") then return "clash" end
	if key:find("^fight:") then return "fight" end
	return nil
end
-- The methods this row offers, each with the reason it can't be picked, or nil.
function ns.FrameMethodChoices(row)
	local kind = ns.FrameMethodKind(row)
	if not kind then return nil end
	local frameName = kind == "clash" and row.key:sub(7) or nil
	local out = {}
	for _, method in ipairs(ns.FRAME_METHODS) do
		if not method.clash or kind == "clash" then
			local off
			if (method.value == "reactive" or method.value == "show" or method.value == "hold")
				and frameName and ns.NO_SECRET_ALPHA and ns.NO_SECRET_ALPHA[frameName] then
				off = L["%s hooks this frame, and an alpha it keeps secret in a fight can't be set over it."]:format(row.addon)
			end
			out[#out + 1] = { value = method.value, text = L[method.text], tip = L[method.tip], off = off }
		end
	end
	return out
end
function ns.SetFrameMethod(row, method)
	local db = ns.GetDB()
	db.frameMethods = db.frameMethods or {}
	db.frameMethods[row.id] = method ~= "auto" and method or nil
	if row.onPick then row.onPick(ns.ConflictPick(row)) end
	if ns.ConflictsChanged then ns.ConflictsChanged() end
end

-- The ledger: what a fought frame was seen doing. Alpha is counted by Frames.lua
-- (the put-backs, ns.NoteAddonFight); here the shows (OnShow, only on a frame
-- already flagged) are counted too, and the kind worked out from the numbers.
-- No table per write: numbers on the entry and one { shows } per flagged frame.
local ledger = setmetatable({}, { __mode = "k" })
function Ledger(frame)
	if ledger[frame] or type(frame) ~= "table" or not frame.HookScript then return end
	local l = { shows = 0 }
	ledger[frame] = l
	-- (pcall: a frame can refuse any new OnShow, "cannot replace a forbidden
	-- script handler" (ControllerForever's proc alerts, 2026-12-19): its shows
	-- just aren't counted, and the rest of the flagging goes on.)
	pcall(ns.TimedHookScript, "Conflicts.lua", frame, "OnShow", function() l.shows = l.shows + 1 end)
end
ns.FightLedger = Ledger

local function EntryOf(frame)
	for _, entry in ipairs(ns.managed or NONE) do
		if entry.frame == frame then return entry end
	end
	return nil
end

-- The kind from the numbers: show-time (they show it again, most of what they do),
-- their own fade, ping-pong (their sets come in a stream), or a late write.
function ns.FightKind(frame, entry)
	local l = ledger[frame]
	local shows = l and l.shows or 0
	local sets = entry and entry.fN or 0
	local minute = entry and ((entry.fC or 0) + (entry.fP or 0)) or 0
	if shows >= 3 and shows * 2 >= sets then return "show", shows, minute end
	if type(rawget(frame, "cinematicFadeEnd")) == "number" then return "fade", shows, minute end
	if (entry and (entry.fSn or 0) >= 5) or minute >= 15 or (entry and (entry.clashN or 0) >= ns.CLASH_PUTBACKS) then
		return "pingpong", shows, minute
	end
	return "late", shows, minute
end

-- What the page shows for a Method row: nil if it holds no frame we know yet.
function ns.FightFacts(row)
	local kind = ns.FrameMethodKind(row)
	local frame, entry
	if kind == "clash" then
		frame = _G[row.key:sub(7)]
		entry = type(frame) == "table" and EntryOf(frame) or nil
	elseif kind == "fight" then
		local key = row.key:sub(7)
		for _, each in ipairs(ns.managed or NONE) do
			if each.addonKey == key and each.fN and (not entry or each.fN > entry.fN) then entry = each end
		end
		frame = entry and entry.frame
	end
	if not frame then return nil end
	local what, shows, minute
	local k
	k, shows, minute = ns.FightKind(frame, entry)
	what = shows > 0 and L["Alpha and shown again"] or L["Alpha"]
	return { frame = frame, entry = entry, kind = k, kindText = L[KIND_TEXT[k]], what = what, shows = shows,
		minute = minute, who = row.addon,
		sure = kind == "fight" and L["its row"] or L["its call stack named it twice"],
		suggest = METHOD_KIND[k], dependents = ns.CensusDependents and ns.CensusDependents(frame) or nil }
end

-- Addons rows' fights ------------------------------------------------------------
-- The frames on the Addons > Loaded rows, counted while they set their own alpha
-- against the fade (Frames.lua calls ns.NoteAddonFight: when a hook sees the
-- addon set it, hooked, or the pass finds it changed, not). Counted on the
-- frame's entry, no table: totals, two 30 s buckets and a per-second count. A
-- row seen doing it FIGHT_FLAG times gets a row of its own on Addons > Conflicts
-- (saved, db.addonFights, so it's back at each login), its pick:
--   Both (the start): Auto. One that keeps doing it (PROMOTE_AT in a minute or
--     so) is followed at once from then on, and from the next login; a frame set
--     more than BACKOFF_PER_S times a second is let be for BACKOFF_FOR s (the
--     pass puts ours back), so the two don't undo each other every frame.
--   Ours: followed at once, never let be.
--   Theirs: the frames are let go (a frame yield), the addon has them.
-- The owner is the row's addon (the support file says whose frames they are):
-- no stack is read. The numbers are in the Loaded row's dot tooltip
-- (ns.AddonFightLines) and the log.
local FIGHT_FLAG, PROMOTE_AT, BACKOFF_PER_S, BACKOFF_FOR, BUCKET = 6, 3, 30, 5, 30
local fightKnown -- row key -> its ns.ADDON_FRAMES entry (made once, at the first fight)
local fightRows, pickIds = {}, {}
local nameKey -- name -> row key, for the Theirs yield (made again when a row is added)
function ns.ForgetFightNames() nameKey, fightKnown = nil, nil end
local fightOf = setmetatable({}, { __mode = "k" }) -- frame -> row key (unnamed frames)

local function KnownOf(key)
	if not fightKnown then
		fightKnown = {}
		for _, known in ipairs(ns.ADDON_FRAMES) do fightKnown[known.key] = known end
	end
	return fightKnown[key]
end

-- "theirs", "ours" or "both" (Auto: the start, and a row with no pick).
local function FightPick(key)
	local db = ns.db
	local folder = db and type(db.addonFights) == "table" and db.addonFights[key]
	if not folder then return "both" end
	-- (Method Leave alone: as Theirs.)
	if type(db.frameMethods) == "table" and db.frameMethods[folder .. ":fight:" .. key] == "leave" then return "theirs" end
	-- (The id kept: a new string each time otherwise.)
	local id = pickIds[key]
	if not id or id.folder ~= folder then
		id = { folder = folder, text = folder .. ":fight:" .. key }
		pickIds[key] = id
	end
	local pick = db.conflictPicks[id.text]
	return (pick == "theirs" or pick == "ours") and pick or "both"
end

-- Frames.lua, as a frame of the row is added: followed at once from the start.
function ns.AddonFightHooked(key)
	local db = ns.db
	if not (db and type(db.addonFights) == "table" and db.addonFights[key]) then return false end
	return FightPick(key) ~= "theirs" and ns.FrameMethodOf(db.addonFights[key] .. ":fight:" .. key) ~= "tick"
end

local function ApplyFight(key)
	local db = ns.db
	local folder = db and type(db.addonFights) == "table" and db.addonFights[key]
	local method = folder and ns.FrameMethodOf(folder .. ":fight:" .. key) or "auto"
	local tick = method == "tick"
	for _, entry in ipairs(ns.managed) do
		if entry.addonKey == key then
			entry.methodTick = tick or nil
			if method == "reactive" or method == "show" then entry.noBackoff = true end
			if method == "auto" then entry.noBackoff = nil end
			if not tick and FightPick(key) ~= "theirs" and not ns.EntryHooked(entry) then ns.HookEntryAlpha(entry) end
			if entry.frame and entry.frame.HookScript and FightPick(key) ~= "theirs" then
				WatchShow(entry.frame)
				showWatched[entry.frame] = method == "show"
			end
		end
	end
	ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
	ns.framesWake = "addon fight"
	if ns.WakeTick then ns.WakeTick("addon fight") end
end

local function FightRow(key, known)
	if fightRows[key] then return fightRows[key] end
	local addon = known.addon
	local row = ns.AddConflict({ key = "fight:" .. key, addon = addon, label = known.label, group = "frames",
		found = true, translated = true, default = "both", labels = { both = L["Auto"] },
		about = L["%s sets %s's alpha while CineMode fades it"]:format(addon, known.label),
		theirs = function() return known.loaded or ns.AddOnLoaded(addon) end,
		tips = {
			theirs = L["CineMode lets these frames go: %s has them, and nothing is put back."]:format(addon),
			ours = L["CineMode puts its fade back each time %s sets the alpha, however often."]:format(addon),
			both = L["Auto: CineMode follows it at once once it keeps doing it, and eases off while it sets it more than 30 times a second."],
		},
		onPick = function() ApplyFight(key) end })
	fightRows[key] = row
	return row
end

local function FlagFight(entry)
	local key = entry.addonKey
	local known = KnownOf(key)
	local db = ns.db
	if not known or not db or type(db.addonFights) ~= "table" then return end
	if db.addonFights[key] ~= known.addon then db.addonFights[key] = known.addon end
	ns.ForgetFightNames()
	FightRow(key, known)
	if not entry.name then fightOf[entry.frame] = key end
	Ledger(entry.frame)
	ns.Log("support", ("Fight: %s's frame %s set its own alpha %d times against the fade (%d at once, %d in the last minute): row on Addons > Conflicts, pick %s"):format(
		known.addon, tostring(entry.name or "(unnamed)"), entry.fN, entry.fH or 0, (entry.fC or 0) + (entry.fP or 0), FightPick(key)))
	if ns.ConflictsChanged then ns.ConflictsChanged() end
end

-- A row with noBackoff (its support file says so: HealKit's cooldown icons set
-- their alpha every frame, on purpose, and letting them be showed them at full
-- while hidden) is never let be, like Ours. Read from the row once, kept on the
-- entry; only asked once a frame is past the rate.
local function NeverLetBe(entry, key)
	local never = entry.noBackoff
	if never == nil then
		local known = KnownOf(key)
		never = known and known.noBackoff or false
		entry.noBackoff = never
	end
	return never
end

-- Frames.lua: a faded addon frame's alpha was set by the addon. hooked: seen by
-- the hook, else found by the pass. Per fight: a few number writes, one GetTime.
function ns.NoteAddonFight(entry, hooked)
	local now = GetTime()
	entry.fN = (entry.fN or 0) + 1
	if hooked then entry.fH = (entry.fH or 0) + 1 end
	entry.fAt = now
	local start = entry.fB
	if not start or now - start >= BUCKET then
		entry.fP = (start and now - start < 2 * BUCKET) and entry.fC or 0
		entry.fB, entry.fC = now, 0
	end
	entry.fC = entry.fC + 1
	if now - (entry.fS or -99) >= 1 then entry.fS, entry.fSn = now, 0 end
	entry.fSn = entry.fSn + 1
	local key = entry.addonKey
	if entry.fSn > BACKOFF_PER_S and not entry.backoff and not NeverLetBe(entry, key) and FightPick(key) ~= "ours" then
		entry.backoff = true
		entry.backoffs = (entry.backoffs or 0) + 1
		C_Timer.After(BACKOFF_FOR, function() entry.backoff = nil end)
		if entry.backoffs == 1 then
			ns.Log("support", ("Fight: %s's frame %s set at more than %d a second: let be for %d s at a time"):format(
				key, tostring(entry.name or "(unnamed)"), BACKOFF_PER_S, BACKOFF_FOR))
		end
	end
	if entry.fN >= FIGHT_FLAG and not entry.fFlagged then
		entry.fFlagged = true
		FlagFight(entry)
	end
	if not hooked and entry.fC + (entry.fP or 0) >= PROMOTE_AT and FightPick(key) ~= "theirs"
		and not entry.methodTick and not ns.EntryHooked(entry) then
		ns.HookEntryAlpha(entry)
		ns.Log("support", ("Fight: %s's frame %s followed at once from now on (set %d times in a minute)"):format(
			key, tostring(entry.name or "(unnamed)"), entry.fC + (entry.fP or 0)))
	end
end

-- The Theirs pick: the row's frames let go (named ones by the row's names and
-- patterns, unnamed by the frame itself, found fighting).
ns.AddFrameYield(function(frame)
	local fights = ns.db and ns.db.addonFights
	if type(fights) ~= "table" or not next(fights) then return nil end
	local key = fightOf[frame]
	local name = frame.GetName and frame:GetName()
	if not key and name then
		if not nameKey then
			nameKey = {}
			for found in pairs(fights) do
				local known = KnownOf(found)
				for _, each in ipairs(known and known.names or NONE) do nameKey[each] = found end
			end
		end
		key = nameKey[name]
		if not key then
			for found in pairs(fights) do
				local known = KnownOf(found)
				for _, pattern in ipairs(known and known.patterns or NONE) do
					if name:find(pattern) then key = found break end
				end
				if key then break end
			end
		end
	end
	if key and fights[key] and FightPick(key) == "theirs" then return fights[key] end
	return nil
end)

-- The Loaded row's dot tooltip lines: what its frames did, or nil.
function ns.AddonFightLines(key)
	local known = KnownOf(key)
	if not known then return nil end
	local now = GetTime()
	local total, hooked, minute, last, backoffs = 0, 0, 0, nil, 0
	for _, entry in ipairs(ns.managed) do
		if entry.addonKey == key and entry.fN then
			total, hooked = total + entry.fN, hooked + (entry.fH or 0)
			backoffs = backoffs + (entry.backoffs or 0)
			if entry.fB and now - entry.fB < 2 * BUCKET then
				minute = minute + (entry.fC or 0) + (now - entry.fB < BUCKET and (entry.fP or 0) or 0)
			end
			if not last or (entry.fAt or 0) > last then last = entry.fAt end
		end
	end
	local lines
	if total > 0 then
		lines = {
			L["Its frames set their own alpha against CineMode's fade %d times this session (%d seen at once)."]:format(total, hooked),
			L["In the last 30 to 60 s: %d. Last: %d s ago."]:format(minute, math.floor(now - (last or now))),
		}
		if backoffs > 0 then
			lines[#lines + 1] = L["Let be for a few seconds %d times, when it set it more than 30 times a second."]:format(backoffs)
		end
		local pick = FightPick(key)
		if fightRows[key] then
			-- (The page is made at login, with an addon of its list loaded or a saved
			-- row: a first fight in a session with neither has none till a reload.)
			lines[#lines + 1] = L["Pick: %s (Addons > Conflicts%s)."]:format(ns.ConflictPickLabel(pick, fightRows[key]),
				ns.conflictsPageMade and "" or L[" (after a /reload)"])
		end
	end
	if known.loaded and known.names then
		local missing
		for _, name in ipairs(known.names) do
			-- (rawget: a plain read, so a stand-in's auto-made globals can't answer.)
			if rawget(_G, name) == nil then missing = (missing and missing .. ", " or "") .. name end
		end
		if missing then
			lines = lines or {}
			lines[#lines + 1] = L["Not there now: %s. It may be made only when used, or an update renamed it."]:format(missing)
		end
	end
	return lines
end

-- A row's fights forgotten (the dev test's clean-up; its row stays on the page
-- till a /reload, as a clash's): saved entry and pick gone, its frames let go
-- or taken up as the pick now says.
function ns.ForgetAddonFight(key)
	local db = ns.db
	local folder = db and type(db.addonFights) == "table" and db.addonFights[key]
	if folder then
		db.conflictPicks[folder .. ":fight:" .. key] = nil
		db.addonFights[key] = nil
	end
	pickIds[key] = nil
	ns.ForgetFightNames()
	ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
	for _, entry in ipairs(ns.managed) do
		if entry.addonKey == key then
			entry.fN, entry.fH, entry.fB, entry.fC, entry.fP, entry.fS, entry.fSn = nil, nil, nil, nil, nil, nil, nil
			entry.fFlagged, entry.backoff, entry.backoffs = nil, nil, nil
		end
	end
end

-- The rows saved before, for addons loaded now; their picks put to work.
local function RestoreFights()
	local db = ns.db
	if not (db and type(db.addonFights) == "table") then return end
	for key, folder in pairs(db.addonFights) do
		local known = type(key) == "string" and KnownOf(key)
		if known and type(folder) == "string" and ns.AddOnLoaded(folder) then
			FightRow(key, known)
			ApplyFight(key)
		end
	end
	nameKey = nil
end

-- The rows saved before, for addons loaded now; their picks put to work.
local function RestoreClashes()
	local db = ns.db
	if not (db and type(db.clashesFound) == "table") then return end
	for name, folder in pairs(db.clashesFound) do
		if type(name) == "string" and type(folder) == "string" and ns.AddOnLoaded(folder) then
			ApplyClash(ClashRow(name, folder))
		end
	end
end
-- (Their frames may be made after login: matched by name again as you enter
-- the world.)
local clashWatcher = CreateFrame("Frame")
clashWatcher:RegisterEvent("PLAYER_LOGIN")
clashWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
clashWatcher:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		RestoreClashes()
		RestoreFights()
		return
	end
	for name, clash in pairs(clashes) do
		local frame = _G[name]
		if type(frame) == "table" and not clashOf[frame] then
			clashOf[frame] = clash
			ns.frameYieldStamp = (ns.frameYieldStamp or 0) + 1
		end
	end
end)

-- A clash forgotten (the dev test's clean-up; its row stays on the page till
-- a /reload): CineMode fades the frame again, and it can be found again.
function ns.ForgetClash(name)
	local clash = clashes[name]
	local db = ns.db
	if clash and type(db.clashesFound) == "table" and db.clashesFound[name] == clash.folder then
		db.clashesFound[name] = nil
		db.conflictPicks[clash.row.id] = nil
	end
	local frame = _G[name]
	if type(frame) == "table" then judged[frame], listening[frame] = nil, nil end
	if clash then ApplyClash(clash) end
end

-- The settings page ------------------------------------------------------------

local function SavedClashLoads()
	-- (The rows seen fighting too: db.addonFights.)
	for _, list in ipairs({ ns.db and ns.db.clashesFound or NONE, ns.db and ns.db.addonFights or NONE }) do
		if type(list) == "table" then
			for _, folder in pairs(list) do
				if type(folder) == "string" and ns.AddOnWillLoad(folder) then return true end
			end
		end
	end
	return false
end

function ns.CreateConflictsPanel(kit)
	local any = SavedClashLoads()
	for _, addon in ipairs(ADDONS) do any = any or ns.AddOnWillLoad(addon) end
	if not any then return end
	ns.conflictsPageMade = true
	local F = ns.FlatStyle
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Addon Conflicts"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title, L["Pick whose version plays for features your other addons also have."])
	local Build -- (made with the body, below)

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03, Tools/lazy-pages-plan.md. Not indented a
	-- step more, to keep the change small.)
	local function MakeBody()
	local rows, headers = {}, {}
	ns.conflictPageRows = rows -- (the page's row frames, for the dev test)
	local function Pick(row, pick)
		ns.SetConflictPick(row, pick)
		Build()
	end
	local function All(pick)
		for _, row in ipairs(ns.CONFLICTS) do
			local _, picked = ns.ConflictPick(row)
			if pick == "ours" or picked then ns.SetConflictPick(row, pick) end
		end
		Build()
	end
	local allTheirs = F.Button(content, L["All theirs"], "box", function() All("theirs") end)
	allTheirs:SetSize(110, 24)
	allTheirs:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
	HoverTip(allTheirs, L["Every row to Theirs: the other addons' versions play."])
	local allOurs = F.Button(content, L["All ours"], "box", function() All("ours") end)
	allOurs:SetSize(110, 24)
	allOurs:SetPoint("LEFT", allTheirs, "RIGHT", 8, 0)
	HoverTip(allOurs, L["Every row to Ours: Cinematic's versions play, the other addons' hidden while they do."])

	-- Column heads: Feature, Addon, Theirs (its version on now), Plays.
	local COLUMNS = { 0, 230, 340, 420 }
	local heads = CreateFrame("Frame", nil, content)
	heads:SetSize(600, 16)
	heads:SetPoint("TOPLEFT", allTheirs, "BOTTOMLEFT", 0, -14)
	for i, text in ipairs({ "Feature", "Addon", "Theirs now", "Plays" }) do
		local head = kit.Label(heads, "GameFontDisableSmall", L[text])
		head:SetPoint("LEFT", COLUMNS[i], 0)
	end
	local empty = kit.Label(content, "GameFontDisable", L["None of your loaded addons has its own version " ..
		"of a Cinematic feature switched on right now."])
	empty:SetPoint("TOPLEFT", heads, "BOTTOMLEFT", 0, -10)
	local note = kit.Label(content, "GameFontDisableSmall", L["Style rows have no Both option, since only one look can win. A row you haven't picked uses " ..
		"theirs, like Theirs does."])
	note:SetWidth(600)
	-- (The fight rows' own word: they have Both, called Auto, and start at it.)
	local fightNote = kit.Label(content, "GameFontDisableSmall", L["A row for an addon setting its frames' alpha has Auto in place of Both, and starts at Auto."])
	fightNote:SetWidth(600)

	local function Row(i)
		local row = rows[i]
		if row then return row end
		row = CreateFrame("Frame", nil, content)
		row:SetSize(600, 26)
		row:EnableMouse(true)
		row.name = kit.Label(row, "GameFontHighlight")
		row.name:SetPoint("LEFT", COLUMNS[1], 0)
		row.name:SetWidth(COLUMNS[2] - 8)
		row.name:SetWordWrap(false)
		row.addon = kit.Label(row, "GameFontHighlightSmall")
		row.addon:SetPoint("LEFT", COLUMNS[2], 0)
		row.dot = row:CreateTexture(nil, "ARTWORK")
		row.dot:SetTexture("Interface\\Buttons\\WHITE8x8")
		row.dot:SetSize(7, 7)
		row.dot:SetPoint("LEFT", COLUMNS[3], 0)
		row.state = kit.Label(row, "GameFontHighlightSmall")
		row.state:SetPoint("LEFT", row.dot, "RIGHT", 5, 0)
		row.picks = PickButtons(row, Pick)
		row.picks:SetPoint("LEFT", COLUMNS[4], 0)
		-- (A frame we hold, a clash or a fight row: a second line, what the ledger saw
		-- of it and the Method it's held by. ns.FightFacts, ns.FrameMethodChoices.)
		row.facts = kit.Label(row, "GameFontDisableSmall")
		row.facts:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 3)
		row.facts:SetWidth(380)
		row.facts:SetJustifyH("LEFT")
		row.facts:SetWordWrap(false)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
			GameTooltip:SetText(L[self.conflict.label], 1, 1, 1)
			GameTooltip:AddLine(About(self.conflict), nil, nil, nil, true)
			local facts = self.facts.full
			if facts then GameTooltip:AddLine(facts, 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		rows[i] = row
		return row
	end
	-- The Method dropdown of a row that holds a frame (made when first needed).
	local function MethodDropdown(row)
		if row.method ~= nil then return row.method or nil end
		local ok, dd = ns.MenuDropdown(row)
		if not (ok and dd and dd.SetupMenu) then
			row.method = false
			return nil
		end
		dd:SetWidth(160)
		dd:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 410, 0)
		dd:SetupMenu(function(_, root)
			local conflict = row.conflict
			for _, choice in ipairs(ns.FrameMethodChoices(conflict) or {}) do
				local radio = root:CreateRadio(choice.text, function() return ns.FrameMethod(conflict) == choice.value end,
					function()
						ns.SetFrameMethod(conflict, choice.value)
						Build()
					end)
				radio:SetTooltip(function(tooltip)
					tooltip:SetText(choice.text, 1, 1, 1)
					tooltip:AddLine(choice.tip, nil, nil, nil, true)
					if choice.off then tooltip:AddLine(choice.off, 1, 0.6, 0.3, true) end
				end)
				-- (A method that can't work here is shown, greyed, with why in its tip.)
				if choice.off and radio.SetEnabled then radio:SetEnabled(false) end
			end
		end)
		row.method = dd
		return dd
	end
	local function FactsText(facts, method)
		local text = L["Fought: %s. %s. %d in the last minute. By %s (%s)."]:format(facts.what, facts.kindText,
			facts.minute, facts.who, facts.sure)
		if method == "auto" and facts.suggest then
			local name
			for _, each in ipairs(ns.FRAME_METHODS) do if each.value == facts.suggest then name = L[each.text] end end
			if name then text = text .. " " .. L["Suggested: %s."]:format(name) end
		end
		local count = facts.dependents and #facts.dependents or 0
		if count > 0 then text = text .. " " .. L["%d frames hang on it."]:format(count) end
		return text
	end
	-- What the mouse on the row outlines: the frame, and what hangs on it.
	local function RowRefs(row)
		local out = {}
		local facts = ns.FightFacts(row.conflict)
		if not facts then return out end
		out[1] = { frame = facts.frame, look = "on", word = facts.kindText, keep = false }
		for _, dep in ipairs(facts.dependents or NONE) do
			if #out >= 6 then break end
			out[#out + 1] = { frame = dep.frame, look = "dep" }
		end
		return out
	end
	local function Header(i, text)
		local header = headers[i]
		if not header then
			header = kit.Label(content, "GameFontNormal")
			headers[i] = header
		end
		header:SetText(text)
		header:Show()
		return header
	end

	function Build()
		local anchor, used, groupsUsed = heads, 0, 0
		local list = Ordered()
		local lastGroup
		for _, conflict in ipairs(list) do
			if conflict.group ~= lastGroup then
				lastGroup = conflict.group
				local label = conflict.group
				for _, group in ipairs(GROUPS) do
					if group.key == conflict.group then label = group.label end
				end
				groupsUsed = groupsUsed + 1
				local header = Header(groupsUsed, L[label])
				header:ClearAllPoints()
				header:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
				anchor = header
			end
			used = used + 1
			local row = Row(used)
			row.conflict = conflict
			row.name:SetText(L[conflict.label])
			row.addon:SetText(conflict.addon)
			local on = ns.ConflictTheirsOn(conflict)
			row.dot:SetVertexColor(on and 0.3 or 0.4, on and 0.7 or 0.4, on and 0.3 or 0.4)
			row.state:SetText(on and L["On"] or L["Off"])
			row.picks:SetRow(conflict)
			local holds = ns.FrameMethodKind(conflict) ~= nil
			row:SetHeight(holds and 46 or 26)
			if holds then
				local facts = ns.FightFacts(conflict)
				local method = ns.FrameMethod(conflict)
				row.facts.full = facts and FactsText(facts, method) or nil
				row.facts:SetText(facts and FactsText(facts, method) or L["Not seen fighting this session."])
				row.facts:Show()
				local dd = MethodDropdown(row)
				if dd then
					dd:Show()
					if dd.GenerateMenu then dd:GenerateMenu() end
				end
				ns.PeekRegisterRefs(row, function() return RowRefs(row) end, "conflict")
			else
				row.facts.full = nil
				row.facts:Hide()
				if row.method then row.method:Hide() end
				ns.PeekForget(row)
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
			row:Show()
			anchor = row
		end
		for i = used + 1, #rows do rows[i]:Hide() end
		for i = groupsUsed + 1, #headers do headers[i]:Hide() end
		empty:SetShown(used == 0)
		heads:SetShown(used > 0)
		note:ClearAllPoints()
		note:SetPoint("TOPLEFT", used > 0 and anchor or empty, "BOTTOMLEFT", 0, -14)
		local anyFight = false
		for _, conflict in ipairs(list) do if conflict.labels then anyFight = true end end
		fightNote:ClearAllPoints()
		fightNote:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -6)
		fightNote:SetShown(anyFight)
	end

	-- (Built afresh as it shows: rows come as their addons load, after the
	-- pages are made, and their versions switch on and off.)
	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
		Build()
	end, content))
	end
	ns.LazyPageBody(canvas, PAGE, MakeBody)
	ns.ConflictsChanged = function()
		if Build and canvas:IsVisible() then Build() end
	end
	canvas:Hide()
	kit.RegisterSubpage(canvas, PAGE)
end

-- The window -----------------------------------------------------------------

-- Drawn flat as the welcome window is (ns.FlatStyle), a strata higher (at
-- login it waits for that to close, not over it). A card a row: what it is and its pick buttons, three a page; Next
-- through them, Done on the last. Theirs for the rest picks Theirs for every
-- unpicked one; Decide later, the X or Escape leave them unpicked (theirs plays)
-- and it comes back at the next login.
local WIDTH, PAD, GAP, PER_PAGE = 560, 22, 8, 4
local CARD_W = WIDTH - 2 * PAD
local PICKS_W = 3 * 58 + 2 * 2 -- (PickButtons' width)
-- A card's words: left of its pick buttons, never under them.
local TEXT_W = CARD_W - 12 - PICKS_W - 20
local window, cards, list, page
local ShowCards

local function Unpicked()
	local n = 0
	for _, row in ipairs(list or NONE) do
		local _, picked = ns.ConflictPick(row)
		if not picked then n = n + 1 end
	end
	return n
end

local function Card(i)
	local F = ns.FlatStyle
	local card = cards[i]
	if card then return card end
	card = CreateFrame("Frame", nil, window, BackdropTemplateMixin and "BackdropTemplate")
	card:SetWidth(CARD_W)
	F.Flat(card, F.RAISED, F.EDGE)
	card.name = F.Text(card, "GameFontHighlight", "", F.WHITE, TEXT_W)
	card.name:SetPoint("TOPLEFT", 12, -10)
	card.picks = PickButtons(card, function(row, pick)
		ns.SetConflictPick(row, pick)
		ShowCards()
	end)
	card.picks:SetPoint("TOPRIGHT", -10, -9)
	card.about = F.Text(card, "GameFontHighlightSmall", "", F.DIM, TEXT_W)
	card.about:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
	card.about:SetSpacing(2)
	cards[i] = card
	return card
end

-- A card as tall as its words (at least its buttons' row).
local function Fit(card)
	local text = 10 + card.name:GetStringHeight() + 5 + card.about:GetStringHeight() + 11
	card:SetHeight(math.max(40, math.ceil(text)))
end

function ShowCards()
	local F = ns.FlatStyle
	local first = (page - 1) * PER_PAGE
	local pages = math.max(1, math.ceil(#list / PER_PAGE))
	local anchor, height = window.sub, 0
	for i = 1, PER_PAGE do
		local row = list[first + i]
		local card = Card(i)
		if row then
			card.name:SetText(L[row.label])
			card.about:SetText(About(row))
			card.picks:SetRow(row)
			local _, picked = ns.ConflictPick(row)
			card:SetBackdropBorderColor(unpack(picked and GOLD_EDGE or F.EDGE))
			Fit(card)
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, anchor == window.sub and -16 or -GAP)
			card:Show()
			height = height + card:GetHeight() + (anchor == window.sub and 16 or GAP)
			anchor = card
		else
			card:Hide()
		end
	end
	window.count:ClearAllPoints()
	window.count:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 2, -12)
	-- (Cinematic, title, intro, the cards, the count line, the buttons.)
	window:SetHeight(math.ceil(PAD + window.brand:GetStringHeight() + 4 + window.title:GetStringHeight() + 6 + window.sub:GetStringHeight()
		+ height + 12 + 14 + 18 + 30 + PAD))
	window.count:SetText(L["%d of %d picked"]:format(#list - Unpicked(), #list)
		.. (pages > 1 and ("   " .. L["page %d of %d"]:format(page, pages)) or ""))
	window.next:SetLabel(page < pages and L["Next"] or L["Done"])
	window.rest:SetShown(Unpicked() > 0)
end

local function CreateWindow()
	local F = ns.FlatStyle
	window = CreateFrame("Frame", "CinematicConflicts", UIParent, BackdropTemplateMixin and "BackdropTemplate")
	window:SetWidth(WIDTH)
	window:SetPoint("CENTER", 0, 80)
	window:SetFrameStrata("FULLSCREEN_DIALOG") -- (over the welcome window: DIALOG)
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	F.Flat(window, F.BG)
	tinsert(UISpecialFrames, "CinematicConflicts")
	cards = {}

	local close = F.Button(window, "x", nil, function() window:Hide() end)
	close.text:SetFontObject("GameFontHighlightLarge")
	close:SetSize(28, 28)
	close:SetPoint("TOPRIGHT", -6, -6)
	-- (It pops up at login over the game: say whose window it is.)
	-- (As the welcome window's title: GameFontNormalHuge's font 1.4 times as
	-- big, gold, the user 2026-12-10.)
	window.brand = F.Text(window, "GameFontNormalHuge", "Cinematic", F.GOLD)
	window.brand:SetPoint("TOPLEFT", PAD, -PAD)
	local font, size, flags = window.brand:GetFont()
	if font and size then window.brand:SetFont(font, math.floor(size * 1.4 + 0.5), flags) end
	-- (White: only Cinematic is gold, the user 2026-12-10.)
	window.title = F.Text(window, "GameFontNormalHuge", L["Two versions of the same thing"], F.WHITE)
	window.title:SetPoint("TOPLEFT", window.brand, "BOTTOMLEFT", 0, -4)
	window.sub = F.Text(window, "GameFontHighlight", "", F.SOFT, WIDTH - 2 * PAD)
	window.sub:SetPoint("TOPLEFT", window.title, "BOTTOMLEFT", 0, -6)

	window.count = F.Text(window, "GameFontHighlightSmall", "", F.DIM)
	window.count:SetPoint("BOTTOMLEFT", PAD, PAD + 40)
	window.later = F.Button(window, L["Decide later"], nil, function() window:Hide() end)
	window.later:SetPoint("BOTTOMLEFT", PAD - 3, PAD + 5)
	-- the same as /cine conflicts: the Addons page on its Conflicts filter
	window.open = F.Button(window, L["Open Addons"], "box", function()
		window:Hide()
		ns.OpenConflicts()
	end)
	window.open:SetSize(110, 30)
	window.open:SetPoint("LEFT", window.later, "RIGHT", 8, 0)
	window.next = F.Button(window, L["Next"], "main", function()
		if page < math.ceil(#list / PER_PAGE) then
			page = page + 1
			ShowCards()
		else
			window:Hide()
		end
	end)
	window.next:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	window.rest = F.Button(window, L["Theirs for the rest"], "box", function()
		for _, row in ipairs(list) do
			local _, picked = ns.ConflictPick(row)
			if not picked then ns.SetConflictPick(row, "theirs") end
		end
		window:Hide()
	end)
	window.rest:SetSize(150, 30)
	window.rest:SetPoint("RIGHT", window.next, "LEFT", -8, 0)
	window:SetScript("OnHide", function()
		if Unpicked() > 0 then
			ns.Print(L["Addon Conflicts: any you haven't picked use the other addon's version. This shows again next " ..
				"login unless you pick on Addons, Conflicts filter (/cine conflicts)."])
		end
	end)
end

-- /cine conflicts: the Addons page on its Conflicts filter (loaded addons, no search), so a pick is
-- changed where the addon's other settings are. Nothing to show (no loaded addon has a row): the chat line.
function ns.OpenConflicts()
	local any = false
	for _, row in ipairs(ns.CONFLICTS or NONE) do
		if ns.AddOnLoaded(row.addon) then any = true break end
	end
	local AP = ns.AddonsPage
	if not (any and AP and AP.SetFilter and AP.Show) then
		ns.Print(L["No addon conflicts: none of your loaded addons has its own version of a " ..
			"Cinematic feature."])
		return false
	end
	AP.SetFilter("loaded", "conflicts", "")
	AP.Show()
	return true
end

-- all: every row (/cine conflicts), not just the unpicked ones with both versions on.
function ns.ShowConflicts(all)
	local rows = Ordered(not all and Undecided or nil)
	if #rows == 0 then
		if all then ns.Print(L["No addon conflicts: none of your loaded addons has its own version of a " ..
			"Cinematic feature."]) end
		return false
	end
	if not window then CreateWindow() end
	list, page = rows, 1
	local addons, seen = {}, {}
	for _, row in ipairs(rows) do
		if not seen[row.addon] then
			seen[row.addon] = true
			addons[#addons + 1] = row.addon
		end
	end
	-- (One row: "1 thing", not "1 things": run q22e5's shot.)
	local who = table.concat(addons, ", ")
	window.sub:SetText(#rows == 1
		and L["%s has its own version of 1 thing Cinematic does. Pick whose plays. You can change it any " ..
			"time on Addons, Conflicts filter."]:format(who)
		or L["%s has its own version of %d things Cinematic does. Pick whose plays. You can " ..
			"change it any time on Addons, Conflicts filter."]:format(who, #rows))
	window:Show()
	ShowCards()
	return true
end

-- At login (and /reload): after the welcome window's (1 s). With that open,
-- not over it: once it's closed (its Customize page done too).
local function LoginShow()
	if InCombatLockdown() or not (ns.db and ns.db.enabled) then return end
	ns.ShowConflicts()
end
local loginWatcher = CreateFrame("Frame")
loginWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
loginWatcher:SetScript("OnEvent", function(_, _, isLogin, isReload)
	if (isLogin or isReload) and ns.db and ns.db.enabled then
		C_Timer.After(2, function()
			if not (ns.AfterWelcome and ns.AfterWelcome(LoginShow)) then LoginShow() end
		end)
	end
end)

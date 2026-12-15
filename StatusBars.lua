-- Cinematic: the game's XP and reputation bars, a Menus & Info row each
-- (Experience bar, Reputation bar; on the Gamepad page too), and the Show
-- Advanced page's "show it for a moment every N%".
--
-- The game has two slots for its bars (MainStatusTrackingBarContainer,
-- SecondaryStatusTrackingBarContainer) and fills them by priority: on WoW
-- Forever rep ranks above XP, so watching a faction puts rep in the main slot
-- and moves XP up to the second (probes q09ac, q7525, 2026-12-06). A slot
-- isn't XP or rep for good: it fades with the row of the bar it shows now
-- (container.shownBarIndex), moved from row to row as the game swaps them.
-- (Honor, artifact, azerite and house favor go with Reputation: the user,
-- 2026-12-06.) Their parent, StatusTrackingBarManager, isn't faded any more:
-- faded, it took both slots with it (they were nested in it, drawn at full
-- alpha), so one couldn't stay up while the other went.
-- Nor are the slots' own alphas set: the game reads them to swap its bars
-- (SetShownBar: a slot at alpha 0 skips its fade-out, and the swap that
-- waits for that fade never ends: both slots sat empty, run q7010). A stand-in
-- of ours over each slot (CinematicStatusSlot1, 2) is what fades, and hands
-- its alpha to the slot's insides (its bars, its frame art), the slot's own
-- alpha left to the game.
--
-- Cost: the slots' rows change only when the game swaps its bars (a hook on
-- ApplyPendingBarToShow, a few times a session). A stand-in's alpha change
-- (each fade step) sets ~10 alphas, no garbage. The N% check runs on
-- PLAYER_XP_UPDATE and UPDATE_FACTION only, and reads nothing with the setting
-- off: two reads and some arithmetic; the rep read makes one table
-- (GetWatchedFactionData, a few per rep gain). The
-- frames pass asks ns.StatusBarPeekShown once per list it makes: two number
-- compares while no reveal is up. No OnUpdate.
local _, ns = ...

local SB = {}
ns.StatusBars = SB

local SLOTS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
SB.SLOTS = SLOTS
-- Each slot's stand-in (what the rows list and Cinematic fades).
local STAND_INS = { "CinematicStatusSlot1", "CinematicStatusSlot2" }
SB.STAND_INS = STAND_INS
-- (Each kind's rows: the Menus & Info one and the Gamepad page's.)
SB.ROW_KEYS = { xp = { "xp", "gamepadxp" }, rep = { "rep", "gamepadrep" } }
-- stand-in name -> "xp" or "rep" (ns.HoverRowFor reads it too).
SB.slotKind = {}
ns.statusSlotRow = SB.slotKind
-- Each kind's reveal: up till then (GetTime seconds).
SB.peekUntil = { xp = 0, rep = 0 }
-- Last reading per kind: { step, level or faction, reaction, bucket }.
SB.last = { xp = {}, rep = {} }

local function Experience()
	local info = _G.StatusTrackingBarInfo
	return info and info.BarsEnum and info.BarsEnum.Experience or 4
end

-- (Rows found once by key.)
local rowsByKey
local function Row(key)
	if not rowsByKey then
		rowsByKey = {}
		for _, item in ipairs(ns.COMBAT_SHOW or {}) do rowsByKey[item.key] = item end
	end
	return rowsByKey[key]
end
SB.Row = Row

local function Without(list, name)
	for i = #list, 1, -1 do
		if list[i] == name then table.remove(list, i) end
	end
end
local function With(list, name)
	for _, each in ipairs(list) do
		if each == name then return end
	end
	list[#list + 1] = name
end

-- Which kind a slot holds: XP only for the experience bar; everything else
-- (rep, honor, artifact, azerite, house favor, none) is the Reputation row's.
function SB.KindOf(container)
	if container and container.shownBarIndex == Experience() then return "xp" end
	return "rep"
end

-- Each slot into its kind's rows (out of the other kind's). true: one moved.
function SB.Sort()
	local moved = false
	for i, name in ipairs(STAND_INS) do
		local container = _G[SLOTS[i]]
		local kind = container and SB.KindOf(container) or (i == 1 and "xp" or "rep")
		if SB.slotKind[name] ~= kind then
			SB.slotKind[name] = kind
			moved = true
			for each, keys in pairs(SB.ROW_KEYS) do
				for _, key in ipairs(keys) do
					local row = Row(key)
					if row then
						row.frames = row.frames or {}
						if each == kind then With(row.frames, name) else Without(row.frames, name) end
					end
				end
			end
		end
	end
	if moved then
		SB.PlaceRows()
		-- (The pass's list kept for seconds when nothing it compares changed:
		-- worked out again, q7010.)
		if ns.ForgetCombatShown then ns.ForgetCombatShown() end
		ns.framesWake = "xp/rep bar moved" -- (the frames' pass at once: Core.lua)
		if ns.WakeTick then ns.WakeTick("xp/rep bar moved") end
	end
	return moved
end

-- The frames pass's list (Frames.lua's GetCombatShownFrames): a kind's rows'
-- frames while its reveal is up.
function ns.StatusBarPeekShown(shown, now)
	local peek = SB.peekUntil
	if peek.xp <= now and peek.rep <= now then return end
	for kind, keys in pairs(SB.ROW_KEYS) do
		if peek[kind] > now then
			for _, key in ipairs(keys) do
				local row = Row(key)
				for _, name in ipairs(row and row.frames or STAND_INS) do
					shown[name] = true
				end
			end
		end
	end
end
-- Which reveals are up (0 none, 1 XP, 2 rep, 3 both): Frames.lua's kept
-- list is worked out again when this changes (it was kept for seconds and
-- the reveal never showed, q7010).
function ns.StatusBarPeekState(now)
	local peek = SB.peekUntil
	return (peek.xp > now and 1 or 0) + (peek.rep > now and 2 or 0)
end
-- The soonest a reveal ends (0: none up), for the pass's wake.
function SB.NextEnd(now)
	local soonest = 0
	for _, t in pairs(SB.peekUntil) do
		if t > now and (soonest == 0 or t < soonest) then soonest = t end
	end
	return soonest
end

-- Settings, per kind: xpPeek / repPeek (on), xpPeekStep / repPeekStep (%),
-- xpPeekTime / repPeekTime (seconds). Under the Show Advanced page's switch.
-- (ns.Setting walks its tab's and page's switches once the page is made;
-- PageOn for the page's before that: lazyPages.)
function SB.On(kind)
	return ns.db and ns.Setting(kind .. "Peek") and ns.PageOn("handleInfoBars") and true or false
end

local function Secret(value) return issecretvalue and issecretvalue(value) end

-- One reading: whole (the level or the faction's rank), value, top; nil when
-- there's none to read (top level, no faction watched, Exalted, secret).
-- (Pure, for the offline check: reads come in as arguments.)
function SB.Bucket(value, top, step)
	if type(value) ~= "number" or type(top) ~= "number" or top <= 0 then return nil end
	step = math.max(1, math.min(50, step or 5))
	local share = math.max(0, math.min(value, top)) / top * 100
	return math.floor(share / step + 1e-9)
end

-- Did it cross a step since the last reading? last: what was read before
-- (kept, changed here). whole: the level (XP) or the faction id (rep);
-- rank: the faction's reaction (rep; XP: none). Up a level or a rank counts;
-- another faction, a new step size, or the first reading, don't.
function SB.Crossed(last, step, whole, rank, bucket)
	local crossed = false
	if last.step == step and last.whole ~= nil and bucket then
		if rank == nil then -- (XP: whole is the level)
			crossed = whole > last.whole or (whole == last.whole and bucket > last.bucket)
		elseif whole == last.whole then -- (rep: the same faction)
			crossed = rank > last.rank or (rank == last.rank and bucket > last.bucket)
		end
	end
	last.step, last.whole, last.rank, last.bucket = step, whole, rank, bucket
	return crossed
end

function SB.Peek(kind)
	local db = ns.db
	local hold = math.max(1, (db and db[kind .. "PeekTime"]) or 4)
	SB.peekUntil[kind] = GetTime() + hold
	if ns.ForgetCombatShown then ns.ForgetCombatShown() end
	ns.framesWake = "xp/rep step" -- (the frames' pass at once: Core.lua)
	if ns.WakeTick then ns.WakeTick("xp/rep step") end
	if ns.WakeFramesAt then ns.WakeFramesAt(SB.peekUntil[kind], "end: xp/rep step") end
end

local function ReadXP()
	local value, top, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
	if Secret(value) or Secret(top) or Secret(level) then return nil end
	if IsXPUserDisabled and IsXPUserDisabled() then return nil end
	return level, value, top
end

-- (rank: the faction's reaction; value and top: how far into it.)
local function ReadRep()
	local api = C_Reputation
	local data = api and api.GetWatchedFactionData and api.GetWatchedFactionData()
	if type(data) ~= "table" or not data.factionID or data.factionID == 0 then return nil end
	local standing, low, high = data.currentStanding, data.currentReactionThreshold, data.nextReactionThreshold
	if Secret(standing) or Secret(low) or Secret(high) or Secret(data.factionID) or Secret(data.reaction) then
		return nil
	end
	if type(standing) ~= "number" or type(low) ~= "number" or type(high) ~= "number" then return nil end
	return data.factionID, data.reaction or 0, standing - low, high - low
end
SB.ReadXP, SB.ReadRep = ReadXP, ReadRep

-- A reading, kept; the reveal when it crossed (and the setting's on).
function SB.Check(kind)
	local db = ns.db
	if not db then return false end
	-- (Off: nothing read, nothing kept; turned on, the next reading starts it.)
	if not SB.On(kind) then
		SB.last[kind].whole = nil
		return false
	end
	local step = math.max(1, math.min(50, db[kind .. "PeekStep"] or 5))
	local whole, rank, value, top
	if kind == "xp" then
		whole, value, top = ReadXP()
	else
		whole, rank, value, top = ReadRep()
	end
	if whole == nil then return false end
	local crossed = SB.Crossed(SB.last[kind], step, whole, rank, SB.Bucket(value, top, step))
	if crossed then
		SB.Peek(kind)
		return true
	end
	return false
end

-- The stand-ins: over their slot, shown with it; the alpha Cinematic gives one
-- goes onto its slot's child frames (its bars, the dividers) and frame art.
-- (The children kept in a list, made again only when their count changes:
-- the dividers come from a pool. No table per fade step.)
SB.alpha = { 1, 1 }
local kids = { {}, {} }
local kidCount = { -1, -1 }
-- (A report 2026-12-06, run q8c0a: in CineMode after a /reload the XP slot's
-- stand-in at 0, SB.alpha 0, and every child of the slot and its frame art at
-- 1: the bar on screen, the Why window saying HIDDEN. So what's on them is
-- held: each child and the frame art hooked once, and any other alpha put on
-- them (whoever does it) set back to ours at once. Ours are told apart by
-- applying. Cost: a compare per SetAlpha on a slot's insides; ours ~20 a fade
-- step, anyone else's rare. Dev copy: who did it, ns.statusBarTrace.)
local applying = false
local held = {} -- (hooked child or texture -> its slot)
local trace = ns.isDev and {} or nil
SB.trace = trace
ns.statusBarTrace = trace
local function Note(text)
	if trace and #trace < 40 then trace[#trace + 1] = ("%.2f %s"):format(GetTime(), text) end
end
SB.held = held
-- (A held part's SetAlpha, after it ran: anyone's but ours set back.)
function SB.Held(self, alpha)
	if applying or (issecretvalue and issecretvalue(alpha)) then return end
	local want = SB.alpha[held[self]]
	if want and alpha ~= want then
		if trace then
			Note(("slot %d: %s set to %.2f by %s, back to %.2f"):format(held[self], tostring(self.GetDebugName
				and self:GetDebugName()), alpha, (debugstack(3, 1, 0):gsub("Interface[/\\]AddOns[/\\]", "")
				:gsub("%s+$", "")), want))
		end
		applying = true
		self:SetAlpha(want)
		applying = false
	end
end
local function Hold(part, i)
	if held[part] then return end
	held[part] = i
	hooksecurefunc(part, "SetAlpha", SB.Held)
end
function SB.ApplyAlpha(i)
	local row = SB.rowOf[i]
	if row then row:SetAlpha(SB.alpha[i]) end
	local container = _G[SLOTS[i]]
	if not container then
		Note(("slot %d: apply %.2f, no slot yet"):format(i, SB.alpha[i]))
		return
	end
	local alpha = SB.alpha[i]
	local n = container:GetNumChildren()
	if n ~= kidCount[i] then
		kidCount[i] = n
		local list = kids[i]
		wipe(list)
		for j = 1, n do
			list[j] = select(j, container:GetChildren())
			Hold(list[j], i)
		end
	end
	applying = true
	for _, child in ipairs(kids[i]) do child:SetAlpha(alpha) end
	if container.BarFrameTexture then
		Hold(container.BarFrameTexture, i)
		container.BarFrameTexture:SetAlpha(alpha)
	end
	applying = false
	if trace and alpha == 0 then
		-- (Read back: did it take?)
		local first = kids[i][1]
		Note(("slot %d: apply 0 to %d children, shown %s, first reads %s"):format(i, n, tostring(container:IsShown()),
			tostring(first and first:GetAlpha())))
	end
end
-- The slot's insides as they really are, against ours: one read (its first
-- child's alpha). Off: ours put on again; true. Run q272b: put on at load
-- (read back 0), then read 1.00, and later 0.20, with no SetAlpha on them
-- seen by any hook. Frames.lua asks it of each faded stand-in as it checks
-- faded frames (ReapplyIfChanged), and every WATCH seconds once one drifted.
function SB.Drift(i)
	local first = kids[i][1]
	if not first then return false end
	local alpha = first:GetAlpha()
	if (issecretvalue and issecretvalue(alpha)) or math.abs(alpha - SB.alpha[i]) < 0.01 then return false end
	Note(("slot %d: insides read %.2f, ours %.2f: put back"):format(i, alpha, SB.alpha[i]))
	SB.ApplyAlpha(i)
	return true
end
local standIns = {}
SB.standIns = standIns
for i, name in ipairs(STAND_INS) do
	local standIn = CreateFrame("Frame", name, UIParent)
	standIn:SetSize(1, 1)
	standIn:Hide()
	standIn.CinematicDrift = function() return SB.Drift(i) end
	standIns[i] = standIn
	hooksecurefunc(standIn, "SetAlpha", function(_, alpha)
		if issecretvalue and issecretvalue(alpha) then return end
		if SB.alpha[i] ~= alpha then
			SB.alpha[i] = alpha
			SB.ApplyAlpha(i)
		end
	end)
end

-- Another addon's bars in place of the game's (Leatrix Plus's Enhance XP bar,
-- Support/LeatrixPlus.lua): its frame for each slot's bar fades with that
-- slot's stand-in, which sits over it for the mouse. rows: its two frames, XP
-- in the first whichever slot the game has it in, the other bar in the second.
-- Cost: one SetAlpha more a fade step; placed again only as the slots swap.
SB.rowOf = {} -- slot -> its frame
function SB.ReplaceRows(rows)
	SB.theirRows = rows
	for _, name in ipairs(STAND_INS) do ns.HOVER_BY_RECT[name] = true end -- (its frames can let the mouse through)
	SB.PlaceRows()
end
function SB.PlaceRows()
	local rows = SB.theirRows
	if not rows then return end
	local swapped = SB.slotKind[STAND_INS[2]] == "xp"
	ns.hoverStandIn = ns.hoverStandIn or setmetatable({}, { __mode = "k" })
	for i, row in ipairs(rows) do
		local slot = swapped and 3 - i or i
		local standIn = standIns[slot]
		SB.rowOf[slot] = row
		ns.hoverStandIn[row] = standIn
		standIn:ClearAllPoints()
		standIn:SetAllPoints(row)
		row:SetAlpha(SB.alpha[slot])
	end
	ns.hoverStandInVersion = (ns.hoverStandInVersion or 0) + 1
end

local events = CreateFrame("Frame")
SB.events = events
local hooked = false
local function HookSlots()
	if hooked then return end
	for i, name in ipairs(SLOTS) do
		local container = _G[name]
		if container and container.ApplyPendingBarToShow then
			hooked = true
			hooksecurefunc(container, "ApplyPendingBarToShow", SB.Sort)
			local standIn = standIns[i]
			standIn:ClearAllPoints()
			standIn:SetAllPoints(container)
			standIn:SetShown(container:IsShown())
			-- (The mouse on the slot's bar counts as on the stand-in, the frame
			-- Cinematic fades: the bar isn't its child, so hovering it never
			-- brought the faded bar up. Frames.lua's IsInside walks this.)
			ns.hoverStandIn = ns.hoverStandIn or setmetatable({}, { __mode = "k" })
			ns.hoverStandIn[container] = standIn
			container:HookScript("OnShow", function()
				standIn:Show()
				SB.ApplyAlpha(i) -- (shown later than load: ours on it as it comes)
			end)
			SB.ApplyAlpha(i)
			container:HookScript("OnHide", function() standIn:Hide() end)
			-- (New dividers from the pool, or a bar made later: given the alpha too.)
			if container.UpdateDividers then
				hooksecurefunc(container, "UpdateDividers", function() SB.ApplyAlpha(i) end)
			end
		end
	end
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("UPDATE_FACTION")
events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_ENTERING_WORLD" then
		HookSlots()
		SB.Sort()
		SB.PlaceRows() -- (HookSlots put the stand-ins over the game's slots)
		-- (The first readings: what later ones are compared with.)
		SB.Check("xp")
		SB.Check("rep")
	elseif event == "PLAYER_XP_UPDATE" then
		SB.Check("xp")
	else
		SB.Check("rep")
	end
end)

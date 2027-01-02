-- Checks before calling: what the game and this client allow, asked ahead,
-- so the code calls only what can work instead of trying it in a pcall and
-- seeing (Tools/pcall-plan.md). Loaded first; needs nothing else.
--
-- What each client has (Tools/pcall-plan.md, /cine debug checks, 2026-11-19):
-- Forever and retail have every check used here. Older clients may have none
-- of them; a missing check means there's nothing to check there (no secret
-- values, no forbidden plates), never an error.
local _, ns = ...
local CreateFrame = ns.TimedFile("Checks.lua")

local Check = {}
ns.Check = Check

local issecretvalue = _G.issecretvalue
local InCombatLockdown = _G.InCombatLockdown

-- Values ------------------------------------------------------------------------

-- A secret value (fights, Forever and retail): may be passed on to the game
-- (SetText, SetValue...) but not compared, added or tested for truth.
function Check.Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

-- Not nil and not secret: safe to compare and test.
function Check.Known(value)
	return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- The number, if it's a number and not secret; else nil.
function Check.Number(value)
	if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end

-- True only for a true that isn't secret.
function Check.True(value)
	if issecretvalue and issecretvalue(value) then return false end
	return value and true or false
end

-- The call stack as a string we may read, "" when the game won't say. Inside a
-- hook on the game's secret work (another addon's SetIgnoreParentAlpha from a
-- range check, the game's combat text) debugstack() itself is a secret string:
-- matching it errors "a secret string value, while execution tainted" (rule
-- forever.debugstack.secret-in-hook; BetterBlizzFrames party range alpha,
-- 2026-11-28). Use this, never debugstack() straight, for anything read.
function Check.Stack(...)
	local stack = _G.debugstack and _G.debugstack(...)
	if type(stack) ~= "string" or (issecretvalue and issecretvalue(stack)) then return "" end
	return stack
end
ns.Stack = Check.Stack

-- Frames and regions ------------------------------------------------------------

-- Whether our code may call its methods: not forbidden (forbidden ones, like
-- nameplates in instances, error on almost any call), and in a fight not
-- refusing tainted code either. On WoW Forever a frame can say it isn't
-- forbidden and still refuse in a fight: "calling '?' on bad self (Attempt to
-- access forbidden object from code tainted by an AddOn)" on GetParent,
-- IsShown, GetText (issue #7, d88eb23). CanBeAccessedInContext() tells ahead:
-- false on exactly the ones that refuse (6710 of 129411 with EllesmereUI's
-- suite, never a miss or false alarm, never secret, never erroring; rule
-- forever.frame.not-forbidden-still-refuses). With no restriction on none
-- refuse, so it's asked only while one is (a fight, or a PvP match, an
-- encounter, a Mythic+ run: Restricted() above), once per frame until the
-- state changes. A client without it
-- probes one cheap read instead. Use this, never IsForbidden() alone
-- (Tools/errors/known.lua: region-refuses-tainted-code).
local inFight = {} -- frame -> true / false, this fight's answers
setmetatable(inFight, { __mode = "k" })
-- Whether the game is limiting addons now, fight or not. A PvP match, an
-- encounter and a Mythic+ run limit them with no InCombatLockdown(): forced on
-- by CVar out of a fight, each made 15780 of 103726 parts refuse (a player's
-- FadeDetached.lua:58 errors in a PvP match, Forever; run qc879, rule
-- forever.restrictions.refuse-out-of-fight). Map doesn't. Read from
-- C_RestrictedActions once, after each change: it answers false while its own
-- event is being dispatched (QoL/Reload.lua), so the event only marks it
-- unknown and a timer marks it again the next frame.
local KINDS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch" }
local restrictedNow -- nil: ask again
local function Restricted()
	if InCombatLockdown and InCombatLockdown() then return true end
	if restrictedNow == nil then
		restrictedNow = false
		local active = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
		local types = Enum and Enum.AddOnRestrictionType
		if active and types then
			for i = 1, #KINDS do
				local kind = types[KINDS[i]]
				if kind ~= nil then
					local ok, on = pcall(active, kind)
					if ok and on == true and not (issecretvalue and issecretvalue(on)) then
						restrictedNow = true
						break
					end
				end
			end
		end
	end
	return restrictedNow
end
function Check.Reachable(object)
	if type(object) ~= "table" then return false end
	-- (A secret answer counts as forbidden: it can't be tested for truth.)
	local forbidden = object.IsForbidden and object:IsForbidden()
	if issecretvalue and issecretvalue(forbidden) then return false end
	if forbidden then return false end
	if not Restricted() then return true end
	local known = inFight[object]
	if known ~= nil then return known end
	if type(object.CanBeAccessedInContext) == "function" then
		local can = object:CanBeAccessedInContext()
		if issecretvalue and issecretvalue(can) then
			known = false -- (never seen; a secret can't be tested for truth)
		else
			known = can ~= false
		end
	else
		-- pcall: no check to ask on this client, so one cheap read tells.
		known = type(object.GetParent) ~= "function" or (pcall(object.GetParent, object))
	end
	inFight[object] = known
	return known
end
ns.Reachable = Check.Reachable
if CreateFrame then
	-- (A new fight asks afresh: a frame refusing in one may not in the next.)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	pcall(watcher.RegisterEvent, watcher, "ADDON_RESTRICTION_STATE_CHANGED") -- (not on every client)
	-- (ns.ReachEpoch: one number for the restriction state, up with every change:
	-- FadeDetached.lua's cheap fade steps trust a part's last full look only under it.)
	ns.ReachEpoch = 0
	local function Forget() restrictedNow = nil; wipe(inFight); ns.ReachEpoch = ns.ReachEpoch + 1 end
	watcher:SetScript("OnEvent", function(_, event)
		Forget()
		-- (Asked again a frame on: it answers false while the event is dispatched.)
		if event == "ADDON_RESTRICTION_STATE_CHANGED" and C_Timer and C_Timer.After then C_Timer.After(0, Forget) end
	end)
end

-- A frame's or region's name, whoever's it is. The game can keep it secret
-- (a player's log, v2.1.67: comparing one stopped Cinematic): then nil, and a
-- second answer true, for callers that leave such a frame alone. Every name
-- read off a frame that isn't ours goes through these (secretlint.py).
local function ReadName(object, method)
	local get = object[method]
	if not get then return nil end
	local name = get(object)
	if issecretvalue and issecretvalue(name) then return nil, true end
	return name
end
function Check.Name(object) return ReadName(object, "GetName") end
function Check.DebugName(object) return ReadName(object, "GetDebugName") end
ns.Name, ns.DebugName = Check.Name, Check.DebugName

-- A frame's place, whoever's frame it is: left, bottom, width, height in its own units.
-- nil when the game hasn't placed it, keeps a number secret, or refuses ("Can't measure
-- restricted regions": what hangs on a nameplate errors when asked). One guarded call,
-- nothing made. (The mouse on it: ns.MouseOver, Frames.lua.)
function Check.FrameRect(frame)
	local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
	if not ok or type(left) ~= "number" or type(bottom) ~= "number" or type(width) ~= "number" or type(height) ~= "number"
		or (issecretvalue and (issecretvalue(left) or issecretvalue(bottom) or issecretvalue(width) or issecretvalue(height))) then
		return nil
	end
	return left, bottom, width, height
end
ns.FrameRect = Check.FrameRect

-- A frame's name to show or log, whoever's frame it is (what ns.MouseFocus
-- gives can be any: while you ping, the game's forbidden PingListenerFrame is
-- over the whole screen). Always text; nil for no frame.
function Check.FrameName(frame)
	if frame == nil then return nil end
	if not Check.Reachable(frame) then return "a locked frame" end
	local name, hidden = Check.DebugName(frame)
	if not (name or hidden) then name, hidden = Check.Name(frame) end
	if hidden then return "a frame with a secret name" end
	return name or "a frame with no name"
end
ns.FrameName = Check.FrameName

-- A frame or region we may call methods on: a widget we can reach.
function Check.Usable(object)
	if type(object) ~= "table" or type(object.GetObjectType) ~= "function" then return false end
	return Check.Reachable(object)
end

-- Whether moving, showing or hiding it works now: a protected frame can't be
-- in a fight.
function Check.Movable(frame)
	if not Check.Usable(frame) then return false end
	if not (InCombatLockdown and InCombatLockdown()) then return true end
	return not (frame.IsProtected and frame:IsProtected())
end

-- Whether its place reads as plain numbers (GetPoint, GetLeft, GetCenter...).
-- A secret place can't be compared, and moving it ourselves taints the game's
-- own reads of it (the combat text error, 2026-11-19).
function Check.PlaceKnown(region)
	if not Check.Usable(region) then return false end
	return not (region.IsAnchoringSecret and region:IsAnchoringSecret())
end

-- Whether any value it gives back may be secret (its size, value, text...).
function Check.ValuesKnown(region)
	if not Check.Usable(region) then return false end
	return not (region.HasSecretValues and region:HasSecretValues())
end

-- The client ---------------------------------------------------------------------

-- A function by its path ("C_Secrets.ShouldAurasBeSecret", "GetUnitPitch"),
-- or nil where this client hasn't got it.
local found = {}
function Check.Api(path)
	local fn = found[path]
	if fn ~= nil then return fn or nil end
	local value = _G
	for name in path:gmatch("[^.]+") do
		value = type(value) == "table" and value[name] or nil
	end
	found[path] = type(value) == "function" and value or false
	return found[path] or nil
end

-- Whether this client has the event. IsEventValid (Forever, retail: agreed
-- with registering every time) where there is one; else one try, kept.
local events = {}
local probe
function Check.Event(event)
	local known = events[event]
	if known ~= nil then return known end
	local IsEventValid = Check.Api("C_EventUtils.IsEventValid")
	if IsEventValid then
		known = IsEventValid(event) and true or false
	else
		probe = probe or CreateFrame("Frame")
		-- pcall: older clients have no way to ask, so it's tried once here.
		known = pcall(probe.RegisterEvent, probe, event) and true or false
		probe:UnregisterAllEvents()
	end
	events[event] = known
	return known
end

-- frame:RegisterEvent(event) where the client has it; whether it did.
function Check.RegisterEvent(frame, event)
	if not Check.Event(event) then return false end
	frame:RegisterEvent(event)
	return true
end

-- frame:RegisterUnitEvent(event, ...) where the client has it; whether it did.
function Check.RegisterUnitEvent(frame, event, ...)
	if not Check.Event(event) then return false end
	frame:RegisterUnitEvent(event, ...)
	return true
end

-- Whether this client has the template. GetTemplateInfo (Forever, retail:
-- agreed with CreateFrame every time) where there is one; else one try, kept.
local templates = {}
function Check.Template(template, kind)
	local known = templates[template]
	if known ~= nil then return known end
	local GetTemplateInfo = Check.Api("C_XMLUtil.GetTemplateInfo")
	if GetTemplateInfo then
		known = GetTemplateInfo(template) ~= nil
	else
		-- pcall: older clients have no way to ask, so it's tried once here.
		local made, frame = pcall(CreateFrame, kind or "Frame", nil, nil, template)
		if made and frame and frame.Hide then frame:Hide() end
		known = made and true or false
	end
	templates[template] = known
	return known
end

-- The quest at a quest log index: its ID, nil on a header (or none). By
-- GetQuestIDForLogIndex where the client has it: GetInfo makes a table of
-- ~30 fields each time, and a walk of the log asked it for every entry
-- (~50 KB a loot for Quest Vision's names, ~15 KB a quest focus scan, /perf
-- 2026-12-05). ns.perfOld.questLogInfo: by GetInfo, the old way.
function ns.LogQuestID(index)
	local log = C_QuestLog
	local id
	if log.GetQuestIDForLogIndex and not (ns.perfOld and ns.perfOld.questLogInfo) then
		id = log.GetQuestIDForLogIndex(index)
	else
		local info = log.GetInfo(index)
		id = info and not info.isHeader and info.questID
	end
	return type(id) == "number" and id > 0 and id or nil
end
-- Its title too (a quest's only, never a header's), the same way.
function ns.LogQuestTitle(index)
	local log = C_QuestLog
	if log.GetQuestIDForLogIndex and log.GetTitleForQuestID and not (ns.perfOld and ns.perfOld.questLogInfo) then
		local id = log.GetQuestIDForLogIndex(index)
		if type(id) ~= "number" or id <= 0 then return nil end
		return log.GetTitleForQuestID(id), id
	end
	local info = log.GetInfo(index)
	if not info or info.isHeader then return nil end
	return info.title, info.questID
end

-- Cinematic: Heal Vision on the game's own party and raid frames (the
-- Vision page). Members (pets too) show only while below full health, or as
-- the page's options say tanks and those with a debuff (you can dispel, or
-- any), and the group titles ("Group 1", "Party") hide. The mouse over the
-- frames fades everyone back in while it's there, out of combat.
--
-- As in HealerFrame.lua, the addon never knows anyone's health: their health
-- percent goes through a curve (1 below full, 0 at full) straight into
-- SetAlpha. (The mouse fading them in: a curve whose value at full health
-- goes up in steps, as the fade goes.) The game's frames can't be moved by addons in a fight, so a
-- hidden member leaves a gap rather than the others closing up.
--
-- Raid-style frames (raid, and raid-style party): the fade goes on the member
-- frame itself, so the aura icons inside it go too (on WoW Forever they're
-- forbidden frames, out of reach on their own). The game dims members out of
-- range with that same alpha, so the dimming moves to its parts instead, and
-- the game's own setting is followed straight away by ours (script hooks, as
-- Frames.lua does for the party frames). The plain party frames keep their
-- own alpha: the fade goes on their parts. Either way, parts that ignore the
-- frame's alpha are skipped (your target's outline gets the member's alpha
-- itself: Outline), and so is anything CineMode is fading right now (a row
-- unticked), so nothing fights.
local _, ns = ...
local CreateFrame, hooksecurefunc, C_Timer = ns.TimedFile("Visions/HealVisionFrames.lua")
ns.Module("visions", function() -- (the rest of this file: only with Visions loaded, Modules.lua)

local RESCAN_EVERY = 5   -- seconds between finding each member's parts again
local UPDATE_EVERY = 0.5 -- and between going over every member (health changes come by event)
local RANGE_DIM = 0.55   -- the game's own for members out of range
local STEPS = 20         -- the mouse's fade, in this many steps

local members = {}  -- member frame -> { unit, parts, whole, alpha }, the ones faded now
local byUnit = {}   -- unit -> { member frames showing it }
local managed = {}  -- frame -> its CineMode entry (Frames.lua's ns.managed)
local titles = {}   -- group titles hidden now
local touched = {}  -- frame or part -> true: its alpha was set here (put back to 1 once let go)
local hooked = {}   -- member frames whose scripts are followed
local curves = {}   -- kind (TANKS...) -> { below, floor, [step] = its curve (false: none on this client) }
local hovered = false
local reveal, revealStep = 0, 0 -- the mouse's fade: how far in (0-1), and as a step
local hoverFrame = nil -- the member frame the mouse is over now (in fights too)
local hoverIn = {}     -- member frame -> how far its own mouseover fade is in (0-1), while it's above 0
local sinceScan, sinceUpdate = RESCAN_EVERY, 0

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

local function Forbidden(frame)
	return not ns.Reachable(frame)
end

-- Each kind of member's health and opacity settings (Vision section).
-- (Damage, and anyone without a role: the group titles go by their opacity too.)
local TANKS = { below = "healVisionTankBelow", alpha = "healVisionTankAlpha" }
local HEALERS = { below = "healVisionHealerBelow", alpha = "healVisionHealerAlpha" }
local OTHERS = { below = "healVisionShowBelow", alpha = "healVisionMinAlpha" }
local PETS = { below = "healVisionPetBelow", alpha = "healVisionPetAlpha" }
local DEAD = { alpha = "healVisionDeadAlpha" } -- (no health setting for these two)
local OFFLINE = { alpha = "healVisionOfflineAlpha" }
local FAR = { alpha = "healVisionFarAlpha" } -- (100%: off)

-- Your target: their kind's settings, but hidden no fainter than the target
-- opacity (raise).
-- (A setting as your role has it: see ns.HealVisionSetting.)
local function Setting(key)
	return ns.HealVisionSetting(key)
end

-- Nameplates' own (the Nameplates tab's "Their own settings", on to start
-- with, 2026-11-19): plates are mostly strangers, who have no role, and the
-- frames' numbers (Damage < 100%: always) put a bar over everyone. By who
-- they are instead: your group, other players, pets and minions. No settings
-- of their own for the rest (the user's call): your target's plate always
-- shows (targetRaise), the mouse changes nothing (hoverKey false), the
-- dead's stay hidden (PLATE_KINDS.dead: 0). Numbers in place of setting
-- keys: Floor reads either.
local PLATE_KINDS = {}
do
	local function Kind(below, alpha)
		return { below = below, alpha = alpha, targetRaise = 1, hoverKey = false }
	end
	PLATE_KINDS.group = Kind("healVisionPlateGroupBelow", "healVisionPlateGroupAlpha")
	PLATE_KINDS.others = Kind("healVisionPlateOthersBelow", "healVisionPlateOthersAlpha")
	PLATE_KINDS.pets = Kind("healVisionPlatePetBelow", "healVisionPlatePetAlpha")
	PLATE_KINDS.dead = { alpha = 0 }
	local D = ns.DEFAULTS
	D.healVisionPlateGroupBelow, D.healVisionPlateGroupAlpha = 0.7, 0
	D.healVisionPlateOthersBelow, D.healVisionPlateOthersAlpha = 0.5, 0
	D.healVisionPlatePetBelow, D.healVisionPlatePetAlpha = 0.35, 0
end

local targetKinds = {}
local function TargetOf(kind)
	local made = targetKinds[kind]
	if not made then
		made = { below = kind.below, alpha = kind.alpha, raise = kind.targetRaise or "healVisionTargetAlpha",
			hoverKey = kind.hoverKey }
		targetKinds[kind] = made
	end
	return made
end

-- A kind's opacity setting (your target's: see TargetOf).
-- (A setting's key, or a number standing for one: the plates' own kinds.)
local function Value(key, default)
	if type(key) == "number" then return key end
	return tonumber(Setting(key)) or default
end
local function Floor(kind)
	local floor = Value(kind.alpha, 0)
	if kind.raise then floor = math.max(floor, Value(kind.raise, 1)) end
	-- (The plate under the mouse: Mouseover, at least. See the plates' HoverOf.)
	if kind.raiseHover then floor = math.max(floor, Value(kind.raiseHover, 0)) end
	return floor
end

-- The alpha a hidden member of this kind has at this step of the mouse's
-- fade: its opacity setting at 0, full at STEPS.
local function Shown(step, kind)
	local floor = Floor(kind)
	floor = math.max(0, math.min(floor, 1))
	return floor + (1 - floor) * step / STEPS
end

-- The Fade range setting (0-1): how much health above a kind's line its
-- members fade in over.
local function FadeRange()
	return math.max(0, math.min(tonumber(Setting("healVisionFadeRange")) or 0, 1))
end

-- A curve's points: shown (full) below the line, hidden (faded) from the
-- line plus the fade range up, a straight blend in between (Linear, as
-- LowHealth.lua's curves, proven in game; range 0: a hard switch, Step). The
-- game works it out with the health it keeps from us, so nothing here reads it.
-- (below: a share of health, 0-1, as the settings keep it.)
-- The points themselves, apart from the game's curve (2026-12-11): the page's
-- preview reads the same ones (ns.HealVisionCurveAt), so it fades as the
-- frames do. Gives smooth (Linear, else Step), then up to three x, y pairs.
local function CurvePoints(below, range, shown, hidden)
	if below >= 1 then return false, 0, shown end -- (100%: always shown, at full health too, on every line)
	if below <= 0 then return false, 0, hidden end -- (0%: never by health)
	if range > 0 then return true, 0, shown, below, shown, math.min(below + range, 1), hidden end
	return false, 0, shown, below, hidden
end
local function FadePoints(curve, below, shown, hidden)
	local smooth, x1, y1, x2, y2, x3, y3 = CurvePoints(below, FadeRange(), shown, hidden)
	local types = Enum.LuaCurveType
	curve:SetType(smooth and types.Linear or types.Step)
	curve:AddPoint(x1, y1)
	if x2 then curve:AddPoint(x2, y2) end
	if x3 then curve:AddPoint(x3, y3) end
end
ns.HealVisionCurvePoints = CurvePoints -- (/cine debug hvpreview: the game's curve from them against ours)
-- What that curve gives at a health share (0-1), worked out here as the game
-- does with its own (Step: the last point at or before it; Linear: a straight
-- blend between points, the last one's past it). For the page's preview only:
-- the real frames' health is secret, it goes through the game's curve.
function ns.HealVisionCurveAt(health, below, range, hidden)
	local smooth, _, y1, x2, y2, x3, y3 = CurvePoints(below, range, 1, hidden)
	if smooth then
		if health <= x2 then return y2 end
		if health >= x3 then return y3 end
		return y2 + (y3 - y2) * (health - x2) / (x3 - x2)
	end
	if x2 and health >= x2 then return y2 end
	return y1
end

-- Health percent to alpha: 1 below the kind's health setting; at or above
-- it (and past the fade range), Shown(step). 100% there means always (full
-- health too), on every line, as tanks' always did; 99.9% (shown < 100%) is any damage. 0% never.
local function Curve(step, kind)
	local floor = Floor(kind)
	local below = Setting(kind.below)
	local range = FadeRange()
	local made = curves[kind]
	if not made or made.floor ~= floor or made.below ~= below or made.range ~= range then
		made = { floor = floor, below = below, range = range }
		curves[kind] = made
	end
	if made[step] ~= nil then return made[step] end
	made[step] = false
	if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType and UnitHealthPercent) then
		return false
	end
	local ok, curve = pcall(C_CurveUtil.CreateCurve)
	if ok and curve then
		FadePoints(curve, tonumber(below) or 0.95, 1, Shown(step, kind))
		made[step] = curve
	end
	return made[step]
end

local function Plain(value)
	if Secret(value) then return nil end
	return value
end

-- The group's tanks (by role, or main tank in a raid): their own health setting.
local function Tank(unit)
	if Plain(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)) == "TANK" then return true end
	return IsInRaid() and GetPartyAssignment and Plain(GetPartyAssignment("MAINTANK", unit)) == true
end

-- The settings a member goes by: pets', tanks', healers' or everyone else's.
local function KindOf(unit)
	if unit:find("pet") then return PETS end
	if Tank(unit) then return TANKS end
	if Plain(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)) == "HEALER" then return HEALERS end
	return OTHERS
end

-- A debuff on them that the game's filters find: ones you can dispel
-- (newer filter first, the older one if this client doesn't know it), or any.
-- Long ones (over LONG_DEBUFF, or for good: seasonal and other hour-long
-- ones) don't count, nothing on the frame needs a heal or a dispel. A secret
-- answer is yes: only a debuff comes back secret (nothing is nil). No answer,
-- or an error (WoW Forever won't let addons see members' auras while they're
-- secret: in fights, battlegrounds): no, they go by their health.
local LONG_DEBUFF = 120 -- seconds
local DISPEL_FILTERS = { "HARMFUL|RAID_PLAYER_DISPELLABLE", "HARMFUL|RAID" }
local ANY_FILTERS = { "HARMFUL" }
local function Counts(duration)
	if Secret(duration) then return true end
	return type(duration) == "number" and duration > 0 and duration <= LONG_DEBUFF
end
local function Debuffed(unit, filters, oldFilter)
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		for _, filter in ipairs(filters) do
			local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, 1, filter)
			if ok then
				for i = 1, 40 do
					if i > 1 then
						ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
						if not ok then return false end
					end
					if Secret(data) then return true end
					if type(data) ~= "table" then return false end
					local okDuration, duration = pcall(function() return data.duration end)
					if okDuration and Counts(duration) then return true end
				end
				return false
			end
		end
		return false
	end
	if UnitDebuff then
		for i = 1, 40 do
			local ok, name, _, _, _, duration = pcall(UnitDebuff, unit, i, oldFilter)
			if not ok then return false end
			if Secret(name) then return true end
			if type(name) ~= "string" then return false end
			if Counts(duration) then return true end
		end
	end
	return false
end

-- What the debuff options would make of a member (for /cine debug auras),
-- on WoW Forever too, where they're hidden for now.
function ns.HealVisionDebuffs(unit)
	return ("dispellable %s, any %s"):format(tostring(Debuffed(unit, DISPEL_FILTERS, "RAID")),
		tostring(Debuffed(unit, ANY_FILTERS, nil)))
end

-- Shown whatever their health, as the Vision page's options say: tanks at
-- 100%, and those with a debuff. (Your target goes before everything, in Rule.)
-- The debuff ones are off for now, their options hidden (the choices kept):
-- neither client lets addons see members' auras in fights in instances or
-- battlegrounds (C_Secrets.ShouldAurasBeSecret says so then, see /cine debug
-- auras), only out of combat.
ns.HEAL_VISION_DEBUFFS = false
local function ShownAnyway(unit)
	local debuffs = ns.HEAL_VISION_DEBUFFS
	return ((tonumber(Setting("healVisionTankBelow")) or 1) >= 1 and Tank(unit)) -- (100%: always)
		or (debuffs and Setting("healVisionAnyDebuff") and Debuffed(unit, ANY_FILTERS, nil))
		or (debuffs and Setting("healVisionDispel") and Debuffed(unit, DISPEL_FILTERS, "RAID"))
end

-- (kind: its setting, as the Vision grid's row has it: on here, see ns.HealVisionHere.)
local function Wanted(kind)
	local db = ns.db
	return db and kind == "healVision" and ns.HealVisionHere(db) and not ns.IsSuspended()
end

-- Not while CineMode is fading it (it fades it its own way, back to full once shown).
local function Free(frame)
	local entry = managed[frame]
	return not (entry and entry.alpha < 1)
end

-- The game set a raid-style member's alpha (out of range dimming): ours back.
local function Reassert(frame)
	local member = members[frame]
	if member and member.whole and type(member.alpha) ~= "nil" and Free(frame) then
		pcall(frame.SetAlpha, frame, member.alpha)
	end
end
if ns.Profiled then Reassert = ns.Profiled("Heal Vision frame alpha hook", Reassert) end

local function Hook(frame)
	if hooked[frame] or not frame.HookScript then return end
	hooked[frame] = true
	frame:HookScript("OnEvent", Reassert)
	frame:HookScript("OnShow", Reassert)
	ns.HookOnUpdate(frame, Reassert)
end

-- The mouse onto a member: it fades in (Mouseover, at least), and out from
-- the moment the mouse is off it. (Off: asked each frame while it's there,
-- so a buff icon on it, taking the mouse, still counts as on.)
local entering = {}
local function Entered(frame)
	if members[frame] then hoverFrame = frame end
end
local function HookEnter(frame)
	if entering[frame] or not frame.HookScript then return end
	entering[frame] = true
	frame:HookScript("OnEnter", Entered)
end

-- (A main tank's target beside them is refreshed every frame from another
-- frame's OnUpdate (the game's onUpdateFrame), which the script hooks above
-- miss: the game's alpha won there between our updates, a flicker. Followed
-- where the game sets it instead: its range, and on WoW Forever its centre
-- status icon too, after the range (seen with /cine debug healwatch).)
-- (Set the first time a member is faded, Scan: never with Heal Vision off,
-- or on with nothing to fade, where they ran on every group frame update
-- for nothing (the user, 2026-12-03, Tools/inert-plan.md).)
local unitFrameHooks = false
local function HookUnitFrameUpdates()
	if unitFrameHooks then return end
	unitFrameHooks = true
	for _, name in ipairs({ "CompactUnitFrame_UpdateInRange", "CompactUnitFrame_UpdateCenterStatusIcon",
		"CompactUnitFrame_UpdateAll" }) do
		if type(_G[name]) == "function" then hooksecurefunc(name, Reassert) end
	end
end

-- The plain party frames' parts: the game setting one's alpha (a texture's
-- colour carries it: the portrait, recoloured as health changes, flashed on
-- its own) gets ours back straight away.
local partOf = {}   -- part -> its member frame, for the parts faded now
local hookedParts = {}
local settingPart = false
local function ReassertPart(part)
	if settingPart then return end
	local member = members[partOf[part]]
	if member and not member.whole and type(member.alpha) ~= "nil" and Free(part) then
		settingPart = true
		pcall(part.SetAlpha, part, member.alpha)
		settingPart = false
	end
end
if ns.Profiled then ReassertPart = ns.Profiled("Heal Vision part alpha hook", ReassertPart) end

local function HookPart(part)
	if hookedParts[part] then return end
	hookedParts[part] = true
	for _, method in ipairs({ "SetAlpha", "SetAlphaFromBoolean", "SetVertexColor" }) do
		if type(part[method]) == "function" then hooksecurefunc(part, method, ReassertPart) end
	end
end

-- Debuffs: Show while hidden (the Unit Frames tab, off to start with,
-- 2026-11-23): a raid-style member is faded by its parts too, not as a
-- whole, so its aura icons and dispel glow (forbidden or drawn by the game,
-- out of our reach) keep the frame's full alpha: a healthy member shows only
-- those. The game's own range dimming stays on the frame then (nothing
-- reasserts it). Proven on retail (rule retail.compactunitframe.auras-keep-
-- frame-alpha); Forever assumed the same (no aura frames reachable there either).
local function KeepAuras()
	return Setting("healVisionKeepAuras") == true
end
ns.HealVisionKeepAuras = KeepAuras

-- A member's aura icons and dispel glow we can reach (fields as the game's
-- CompactUnitFrame names them): never faded with Keep auras shown.
local AURA_LISTS = { "debuffFrames", "dispelDebuffFrames", "buffFrames" }
local AURA_FIELDS = { "DispelOverlay", "CenterDefensiveBuff", "PrivateAuraAnchors" }
local function AuraParts(frame)
	local set = {}
	for _, key in ipairs(AURA_LISTS) do
		local list = rawget(frame, key)
		if type(list) == "table" then
			for _, icon in pairs(list) do if type(icon) == "table" then set[icon] = key end end
		end
	end
	for _, key in ipairs(AURA_FIELDS) do
		local value = rawget(frame, key)
		if type(value) == "table" then set[value] = key end
	end
	return set
end
ns.HealVisionAuraParts = AuraParts

-- A member's parts: its regions and child frames, less the ones that ignore
-- its alpha (and, with Keep auras shown, its aura icons).
local function Parts(frame)
	local parts = {}
	local auras = KeepAuras() and AuraParts(frame) or {}
	local function Add(part)
		if auras[part] or Forbidden(part) or not part.SetAlpha then return end
		local ignoring = part.IsIgnoringParentAlpha and part:IsIgnoringParentAlpha()
		if not Secret(ignoring) and ignoring then return end
		parts[#parts + 1] = part
	end
	for _, region in ipairs({ frame:GetRegions() }) do Add(region) end
	for _, child in ipairs({ frame:GetChildren() }) do Add(child) end
	return parts
end

-- (A main tank's target, as the raid frames show beside them ("raid3target"):
-- goes by its tank, else it would go by the mob's health. The second value:
-- true for these.)
local function Unit(frame)
	local unit = frame.displayedUnit or frame.unit
	if Secret(unit) or type(unit) ~= "string" then return nil end
	-- (Its target's target too, beside that: "raid3targettarget".)
	local tank = unit:match("^(.-)target")
	if tank and tank ~= "" then return tank, true end
	return unit, false
end

-- (whole: a raid-style frame, faded itself.)
local function AddMember(frame, kind, found, whole)
	if not frame or Forbidden(frame) or not Wanted(kind) then return end
	local unit, beside = Unit(frame)
	if not unit then return end
	local raid = whole -- (a raid-style frame, however it's faded: see GlowSpot)
	if whole and KeepAuras() then whole = nil end -- (by its parts: see KeepAuras)
	-- (Found afresh each time: the game adds parts as it needs them.)
	-- (mark: its ready check mark, raid-style frames: see ReadyMark.)
	local mark = whole and ns.RaidReadyCheckIcon and ns.RaidReadyCheckIcon(frame)
	if mark and (Forbidden(mark) or not mark.SetAlpha) then mark = nil end
	-- (outline: your target's outline, raid-style frames: see Outline.)
	local outline = rawget(frame, "selectionHighlight")
	if outline and (Forbidden(outline) or not outline.SetAlpha or not outline.IsIgnoringParentAlpha
		or Plain(outline:IsIgnoringParentAlpha()) ~= true) then
		outline = nil -- (one that follows its frame's alpha is one of the parts already)
	end
	found[frame] = { unit = unit, parts = Parts(frame), whole = whole, beside = beside, mark = mark or nil,
		outline = outline or nil, raid = raid }
	if whole then Hook(frame) end
	HookEnter(frame)
end

-- An addon's own member frame (ns.AddHealVisionCells: HealKit's cells): faded
-- whole by its member's health, like a raid-style frame, but with no part
-- pass (the addon dims its own parts for range and opacity: ours would undo
-- that), no script hooks (it never sets the frame's alpha) and no range dim.
local function AddCell(frame, found)
	if Forbidden(frame) or not Wanted("healVision") then return end
	local unit = rawget(frame, "unit")
	if type(unit) ~= "string" or Secret(unit) or rawget(frame, "fake") then return end
	found[frame] = { unit = unit, parts = {}, whole = true, cell = true }
	HookEnter(frame)
end

-- A group's title ("Group 1", "Party"): hidden while its kind is on, as the
-- members under it come and go.
local function GroupTitle(group)
	local name = group:GetName()
	return group.title or (name and _G[name .. "Title"])
end

local function AddTitle(group, kind, list)
	if not Wanted(kind) then return end
	local title = GroupTitle(group)
	if title and not Forbidden(title) and title.SetAlpha then list[#list + 1] = title end
end

-- The frames the members are in: the mouse over any brings everyone back,
-- out of combat only (in a fight, the hurt stay the only ones shown).
local HOLDERS = { "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer",
	"PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4" }

local function Hovered()
	if InCombatLockdown() then return false end
	for _, name in ipairs(HOLDERS) do
		local holder = _G[name]
		if holder and not Forbidden(holder) then
			local okVisible, visible = pcall(holder.IsVisible, holder)
			local okOver, over = pcall(holder.IsMouseOver, holder)
			if okVisible and okOver and not Secret(visible) and not Secret(over) and visible and over then
				return true
			end
		end
	end
	-- An addon's own frames: their holders are 1x1, so the mouse is asked of
	-- each member (one call each, out of combat only, and only with some).
	for frame, member in pairs(members) do
		if member.cell then
			local okVisible, visible = pcall(frame.IsVisible, frame)
			local okOver, over = pcall(frame.IsMouseOver, frame)
			if okVisible and okOver and not Secret(visible) and not Secret(over) and visible and over then
				return true
			end
		end
	end
	return false
end

-- (Its events on or off as members come and go: set below, with the events.)
local SyncEvents
-- Every party and raid member's frame now up (pets too), with its parts.
local function Scan()
	local found, foundTitles = {}, {}
	-- Party frames: Classic's, retail's (in PartyFrame) and the raid-style ones.
	for i = 1, 4 do AddMember(_G["PartyMemberFrame" .. i], "healVision", found) end
	local holder = _G.PartyFrame
	if holder and not Forbidden(holder) then
		for _, child in ipairs({ holder:GetChildren() }) do
			if child ~= _G.CompactPartyFrame then AddMember(child, "healVision", found) end
		end
	end
	holder = _G.CompactPartyFrame
	if holder and not Forbidden(holder) then
		AddTitle(holder, "healVision", foundTitles)
		for _, child in ipairs({ holder:GetChildren() }) do
			if child ~= GroupTitle(holder) then AddMember(child, "healVision", found, true) end
		end
	end
	-- Raid frames: members on their own, or in their groups' frames.
	holder = _G.CompactRaidFrameContainer
	if holder and not Forbidden(holder) then
		for _, child in ipairs({ holder:GetChildren() }) do
			local name = not Forbidden(child) and child:GetName()
			if name and name:find("^CompactRaidGroup%d+$") then
				AddTitle(child, "healVision", foundTitles)
				for _, member in ipairs({ child:GetChildren() }) do
					if member ~= GroupTitle(child) then AddMember(member, "healVision", found, true) end
				end
			else
				AddMember(child, "healVision", found, true)
			end
		end
	end
	-- An addon's own frames (HealKit's), where its Addon Conflicts pick says.
	for _, holders in ipairs(ns.HEAL_VISION_CELLS) do
		local ok, names = pcall(holders)
		if ok and type(names) == "table" then
			for _, name in ipairs(names) do
				holder = _G[name]
				if holder and not Forbidden(holder) then
					for _, child in ipairs({ holder:GetChildren() }) do AddCell(child, found) end
				end
			end
		end
	end
	wipe(managed)
	for _, entry in ipairs(ns.managed or {}) do
		if not entry.removed then managed[entry.frame] = entry end
	end
	-- What's no longer faded here: back to full.
	local still = {}
	for frame, member in pairs(found) do
		if member.whole then still[frame] = true end
		for _, part in ipairs(member.parts) do still[part] = true end
		if member.mark then still[member.mark] = true end
		if member.outline then still[member.outline] = true end
	end
	for _, title in ipairs(foundTitles) do still[title] = true end
	settingPart = true -- (not put back by ReassertPart)
	for frame in pairs(touched) do
		if not still[frame] then
			if Free(frame) then pcall(frame.SetAlpha, frame, 1) end
			touched[frame] = nil
		end
	end
	settingPart = false
	members, titles = found, foundTitles
	if ns.HealVisionGlows then -- (let go: its glow off)
		for frame, glow in pairs(ns.HealVisionGlows) do
			if glow and not found[frame] then glow:Hide() end
		end
	end
	wipe(partOf)
	for frame, member in pairs(members) do
		if not member.whole then
			for _, part in ipairs(member.parts) do
				partOf[part] = frame
				HookPart(part)
			end
		end
	end
	wipe(byUnit)
	for frame, member in pairs(members) do
		byUnit[member.unit] = byUnit[member.unit] or {}
		table.insert(byUnit[member.unit], frame)
	end
	if next(members) then HookUnitFrameUpdates() end
	if SyncEvents then SyncEvents() end
end

-- Whether a member is in range, for the parts' dimming: a boolean (maybe
-- secret, straight to the game), or nil when there's nothing to dim.
local function InRange(unit)
	if not UnitInRange or unit == "player" then return nil end
	local isYou = UnitIsUnit(unit, "player")
	if not Secret(isYou) and isYou then return nil end
	local inRange, checked = UnitInRange(unit)
	if not Secret(checked) and not checked then return nil end
	return inRange
end

-- How far a member is from you in yards (math.huge: another instance), or
-- nil when the game won't say (secret, or hidden in dungeons and raids).
function ns.HealVisionDistance(unit)
	if UnitDistanceSquared then
		local ok, squared, checked = pcall(UnitDistanceSquared, unit)
		if ok and Plain(checked) == true and type(Plain(squared)) == "number" then
			return math.sqrt(squared)
		end
	end
	local okYou, y, x, _, instance = pcall(UnitPosition, "player")
	local okThem, theirY, theirX, _, theirInstance = pcall(UnitPosition, unit)
	if not (okYou and okThem) then return nil end
	y, x, theirY, theirX = Plain(y), Plain(x), Plain(theirY), Plain(theirX)
	instance, theirInstance = Plain(instance), Plain(theirInstance)
	if type(instance) == "number" and type(theirInstance) == "number" and instance ~= theirInstance then
		return math.huge
	end
	if type(y) ~= "number" or type(x) ~= "number" or type(theirY) ~= "number" or type(theirX) ~= "number" then
		return nil
	end
	return math.sqrt((y - theirY) ^ 2 + (x - theirX) ^ 2)
end

-- Where you are: "pvp" and "arena" (battlegrounds), "party", "raid" and
-- "scenario" (instances), or "none" (the open world).
local function PlaceType()
	local ok, inside, kind = pcall(IsInInstance)
	if not ok or Plain(inside) ~= true then return "none" end
	return Plain(kind) or "none"
end

-- A map as a zone: up through the small maps inside it (caves, city
-- districts) to the zone or dungeon map they're in. (Kept by map: maps don't
-- move, and GetMapInfo makes a table each time, every frame for each member.)
local zoneMaps = {} -- [map] = its zone map
local function ZoneMap(map)
	local kept = zoneMaps[map]
	if kept then return kept end
	local start = map
	for _ = 1, 5 do
		local ok, info = pcall(C_Map.GetMapInfo, map)
		-- (Unreadable: not kept, asked again next time.)
		if not ok or type(Plain(info)) ~= "table" then return map end
		local mapType, parent = Plain(info.mapType), Plain(info.parentMapID)
		if type(mapType) ~= "number" or mapType <= Enum.UIMapType.Dungeon
			or type(parent) ~= "number" or parent == 0 then
			break
		end
		map = parent
	end
	zoneMaps[start] = map
	return map
end

local function UnitMap(unit)
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and Enum and Enum.UIMapType) then return nil end
	local ok, map = pcall(C_Map.GetBestMapForUnit, unit)
	map = ok and Plain(map)
	if type(map) ~= "number" then return nil end
	return ZoneMap(map)
end

-- A raid member's zone by the raid list (pets: their owner's), or nil.
local function RosterZone(unit)
	local index = unit:match("^raid(%d+)$") or unit:match("^raidpet(%d+)$")
	if not index or not GetRaidRosterInfo then return nil end
	local ok, _, _, _, _, _, _, zone = pcall(GetRaidRosterInfo, tonumber(index))
	zone = ok and Plain(zone)
	if type(zone) ~= "string" or zone == "" then return nil end
	return zone
end

-- Whether a member's in another zone than you: true, false, or nil (the game
-- won't say). The raid list's zone names first, then the maps (the floors
-- of one dungeon are one zone: the same map group).
function ns.HealVisionOtherZone(unit)
	local theirs = RosterZone(unit)
	local ok, yours = pcall(GetRealZoneText)
	yours = ok and Plain(yours)
	if theirs and type(yours) == "string" and yours ~= "" then return theirs ~= yours end
	local myMap, theirMap = UnitMap("player"), UnitMap(unit)
	if not (myMap and theirMap) then return nil end
	if myMap == theirMap then return false end
	if C_Map.GetMapGroupID then
		local okMine, myGroup = pcall(C_Map.GetMapGroupID, myMap)
		local okTheirs, theirGroup = pcall(C_Map.GetMapGroupID, theirMap)
		myGroup, theirGroup = okMine and Plain(myGroup), okTheirs and Plain(theirGroup)
		if type(myGroup) == "number" and myGroup ~= 0 and myGroup == theirGroup then return false end
	end
	return true
end

-- Far away: in battlegrounds by distance only (more than 100 yards); in
-- dungeons and raids, out of your zone (the instance), else by distance; in
-- the open world by distance, else by zone. Unknown: not far.
local FAR_YARDS = 100
local function Far(unit)
	local place = PlaceType()
	if place == "pvp" or place == "arena" then
		local yards = ns.HealVisionDistance(unit)
		return yards ~= nil and yards > FAR_YARDS
	end
	if place ~= "none" and ns.HealVisionOtherZone(unit) == true then return true end
	local yards = ns.HealVisionDistance(unit)
	if yards ~= nil then return yards > FAR_YARDS end
	return place == "none" and ns.HealVisionOtherZone(unit) == true
end

-- Which rule a member goes by, first that fits (unknown, secret: it doesn't):
-- your target (shown, its opacity at 100%), you (You, always shown), offline, dead (or a ghost), far
-- away (its slider below 100%), shown anyway (tanks at 100%, debuffs), else
-- their health (your target's hidden no fainter than its opacity: see
-- TargetOf). The second value: the opacity setting the hidden ones go by (DEAD...).
local function IsTarget(unit)
	return Plain(UnitIsUnit(unit, "target")) == true
end
-- (beside: a tank's target beside them, not kept up with the tank: their
-- health, as everyone else's.)
local function Rule(unit, beside)
	if (tonumber(Setting("healVisionTargetAlpha")) or 1) >= 1 and IsTarget(unit) then return "target" end
	if not beside and Setting("healVisionYou") == true and Plain(UnitIsUnit(unit, "player")) == true then return "you" end
	if UnitIsConnected and Plain(UnitIsConnected(unit)) == false then return "offline", OFFLINE end
	if UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost(unit)) == true then return "dead", DEAD end
	if (tonumber(Setting("healVisionFarAlpha")) or 1) < 1 and Far(unit) then return "far", FAR end
	if not beside and ShownAnyway(unit) then return "shown" end
	return "health"
end

-- In battlegrounds where the game won't say how far anyone is (WoW Forever),
-- out of range of your heals stands in for far away: the game's own range
-- dimming goes to the Far away opacity instead (raid-style frames). The
-- addon never knows who's out of range (secret), so it's on top of the
-- rules that show members (health, tanks, debuffs), not one of them.
local function RangeFar(unit, rule)
	if rule ~= "health" and rule ~= "shown" then return false end
	if (tonumber(Setting("healVisionFarAlpha")) or 1) >= 1 then return false end
	local place = PlaceType()
	return (place == "pvp" or place == "arena") and ns.HealVisionDistance(unit) == nil
end

-- What Heal Vision makes of a member, for /cine debug health.
function ns.HealVisionDebug(unit)
	local db = ns.db
	if not db then return "no settings" end
	local frames = byUnit[unit] or {}
	local alpha = frames[1] and members[frames[1]] and members[frames[1]].alpha
	local otherZone = ns.HealVisionOtherZone(unit)
	-- (Off: why, as ns.HealVisionHere goes.)
	local on = Wanted("healVision") and "true"
	if not on then
		on = ns.IsSuspended() and "false (stopped for this session)"
			or (db.handleHealVision == false and "false (Heal Vision page switched off)")
			or "false (Show in grid: not ticked here)"
	end
	local rule = Rule(unit)
	if RangeFar(unit, rule) then rule = rule .. " (out of range: far away opacity)" end
	-- Each frame: its name, shown or not, faded whole (raid-style) or by
	-- parts, held by CineMode (not free), and the opacity it really has.
	local function Show(value)
		if Secret(value) then return "secret" end
		if type(value) == "number" then return ("%.2f"):format(value) end
		return tostring(value)
	end
	local list = {}
	for _, frame in ipairs(frames) do
		local okShown, shown = pcall(frame.IsShown, frame)
		local okAlpha, frameAlpha = pcall(frame.GetAlpha, frame)
		local okEffective, effective = pcall(frame.GetEffectiveAlpha, frame)
		list[#list + 1] = ("%s shown %s %s free %s alpha %s effective %s"):format(
			tostring(frame:GetName()), okShown and Show(shown) or "?", members[frame].whole and "whole" or "parts",
			tostring(Free(frame)), okAlpha and Show(frameAlpha) or "?", okEffective and Show(effective) or "?")
	end
	return ("on %s, %d frame(s), rule %s, place %s, other zone %s, far slider %s, hover step %d/%d, alpha %s [%s]"):format(
		on, #frames, rule, PlaceType(),
		tostring(otherZone), tostring(Setting("healVisionFarAlpha")), revealStep, STEPS,
		Secret(alpha) and "secret" or tostring(alpha), table.concat(list, "; "))
end

-- A member's step of the fade: the mouse over all the frames' (out of
-- combat), or its own mouseover's, as far in as that goes (its opacity:
-- the step where Shown reaches it), whichever is further.
local function HoverStep(frame, kind)
	local hover = hoverIn[frame]
	if not hover then return revealStep end
	local floor = math.max(0, math.min(Floor(kind), 1))
	local most = tonumber(Setting("healVisionMouseoverAlpha")) or 0
	if most <= floor or floor >= 1 then return revealStep end
	local top = math.min(STEPS, math.ceil((most - floor) / (1 - floor) * STEPS - 0.001))
	return math.max(revealStep, math.floor(hover * top + 0.5))
end

-- A raid-style member's ready check mark: the game's shows through the
-- member's fade (seen on WoW Forever), so with the page's Ready check
-- unticked it gets the member's alpha itself; ticked (the default), it's
-- left to the game, put back to full if it was faded here.
local function ReadyMark(member, alpha)
	local mark = member.mark
	if not mark or not Free(mark) then return end
	if Setting("healVisionReadyCheck") == false then
		if not pcall(mark.SetAlpha, mark, alpha) then pcall(mark.SetAlpha, mark, 1) end
		touched[mark] = true
	elseif touched[mark] then
		pcall(mark.SetAlpha, mark, 1)
		touched[mark] = nil
	end
end

-- Your target's outline (CompactUnitFrame's selectionHighlight, the game's
-- XML: ignoreParentAlpha): it ignores its frame's alpha, so a member faded
-- out left it up alone, an empty gold box where the frame was (a player,
-- 2026-12-11). It gets the member's alpha itself; the game only shows,
-- hides and colors it, so nothing sets it back. (Not while CineMode's Target
-- highlight row is fading it: Free.)
local function Outline(member, alpha)
	local outline = member.outline
	if not outline or not Free(outline) then return end
	if not pcall(outline.SetAlpha, outline, alpha) then pcall(outline.SetAlpha, outline, 1) end
	touched[outline] = true
end

-- Count heals on the way (2026-12-25): a member a heal being cast will take
-- past their line hides at once. UnitHealthPercent's own usePredicted doesn't
-- count casts (rule forever.unithealthpercent.predicted-no-casts), the game's
-- heal calculator does: its overflow set to the line, "clamped" says they'd be
-- past it. That answer and the alpha are both secret: the game picks. One
-- calculator a line, kept; about 4 us a member, nothing made.
local calculators = {} -- a line (0-1) -> its calculator (false: none on this client)
local function Calculator(below)
	local made = calculators[below]
	if made == nil then
		made = false
		if CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction and C_CurveUtil
			and C_CurveUtil.EvaluateColorValueFromBoolean and Enum.UnitIncomingHealClampMode then
			local ok, calculator = pcall(CreateUnitHealPredictionCalculator)
			if ok and calculator and pcall(calculator.SetIncomingHealClampMode, calculator,
					Enum.UnitIncomingHealClampMode.MissingHealth)
				and pcall(calculator.SetIncomingHealOverflowPercent, calculator, below) then
				made = calculator
			end
		end
		calculators[below] = made
	end
	return made
end
local function HealedPast(unit, calculator, hidden, value)
	UnitGetDetailedHealPrediction(unit, nil, calculator)
	local _, _, _, past = calculator:GetIncomingHeals()
	return C_CurveUtil.EvaluateColorValueFromBoolean(past, hidden, value)
end
local function CountHeals(unit, kind, step, value)
	local below = tonumber(Setting(kind.below))
	if not below or below <= 0 or below >= 1 then return value end -- (never, or always: heals change nothing)
	local calculator = Calculator(below)
	if not calculator then return value end
	local ok, counted = pcall(HealedPast, unit, calculator, Shown(step, kind), value)
	if ok and type(counted) ~= "nil" then return counted end -- (secret: never tested for truth)
	return value
end

-- Critical glow (2026-12-25): a red wash and edge pulsing over a member below
-- its line, a hidden one too: its health as it is, whatever heals are coming.
-- A wash, not only an edge: the game's own threat outline is the same shape in
-- orange-red (run qfa2d's shot). The secret alpha goes on the outer frame, the
-- pulse on the one in it. Made the first time a member needs one, on
-- raid-style frames, else over the member's health bar (none found: no glow).
local glows = {} -- member frame -> its glow
local critical = {} -- the line's curve: { below, curve }
local function CriticalCurve()
	local below = math.max(0.01, math.min(tonumber(Setting("healVisionCriticalBelow")) or 0.35, 0.99))
	if critical.below ~= below then
		critical.below, critical.curve = below, nil
		if C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType and UnitHealthPercent then
			local ok, curve = pcall(C_CurveUtil.CreateCurve)
			if ok and curve then
				curve:SetType(Enum.LuaCurveType.Step)
				curve:AddPoint(0, 1)
				curve:AddPoint(below, 0)
				critical.curve = curve
			end
		end
	end
	return critical.curve
end
-- (The look, for the page's picture too: ns.MakeCriticalGlow.)
local function MakeGlow(parent, over)
	local glow = CreateFrame("Frame", nil, parent)
	glow:SetAllPoints(over or parent)
	glow:SetIgnoreParentAlpha(true)
	glow:SetFrameLevel(parent:GetFrameLevel() + 6)
	local face = CreateFrame("Frame", nil, glow)
	face:SetAllPoints()
	local wash = face:CreateTexture(nil, "ARTWORK")
	wash:SetPoint("TOPLEFT", 1, -1)
	wash:SetPoint("BOTTOMRIGHT", -1, 1)
	wash:SetColorTexture(0.85, 0.05, 0.04, 0.38)
	local edge = face:CreateTexture(nil, "OVERLAY")
	edge:SetAllPoints()
	edge:SetTexture("Interface\\RaidFrame\\Raid-FrameHighlights")
	edge:SetTexCoord(0.0078125, 0.5546875, 0.0078125, 0.2734375)
	edge:SetVertexColor(1, 0.24, 0.18)
	glow.pulse = face:CreateAnimationGroup()
	glow.pulse:SetLooping("BOUNCE")
	local fade = glow.pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.45)
	fade:SetDuration(0.6)
	glow.pulse:Play()
	glow.face = face
	return glow
end
ns.MakeCriticalGlow = MakeGlow
local function GlowSpot(frame, member) -- (what it covers: the frame, or a plain party frame's health bar)
	if member.raid then return frame end
	local holder = rawget(frame, "HealthBarContainer")
	local bar = rawget(frame, "healthBar") or rawget(frame, "HealthBar") or rawget(frame, "healthbar")
		or (type(holder) == "table" and ns.Reachable(holder) and rawget(holder, "HealthBar"))
	return type(bar) == "table" and ns.Reachable(bar) and bar or nil
end
local function Critical(frame, member, unit, rule)
	local glow = glows[frame]
	local value
	if Setting("healVisionCritical") == true and not member.cell and not member.beside and Free(frame)
		and UnitExists(unit) then
		rule = rule or Rule(unit, member.beside) -- (everyone up under the mouse: not asked yet)
		local curve = rule ~= "dead" and rule ~= "offline" and rule ~= "far" and CriticalCurve()
		if curve then
			local ok, got = pcall(UnitHealthPercent, unit, true, curve)
			if ok then value = got end
		end
	end
	if type(value) == "nil" then
		if glow then glow:Hide() end
		return
	end
	if glow == nil then
		local spot = GlowSpot(frame, member)
		local ok, made = false, nil
		if spot then ok, made = pcall(MakeGlow, frame, spot) end
		glow = ok and made or false
		glows[frame] = glow
	end
	if glow then
		glow:SetAlpha(value)
		glow:Show()
	end
end
ns.HealVisionGlows = glows -- (for /cine debug healglow)

local function Update(frame)
	local member = members[frame]
	if not member then return end
	local unit = member.unit
	-- (A tank's target: everyone else's settings, by the tank's health.)
	local kind = member.beside and OTHERS or KindOf(unit)
	local fade = Curve(revealStep, kind)
	if not fade then return end
	local alpha, gone, rule = 1, nil, nil
	if revealStep < STEPS and UnitExists(unit) then
		rule, gone = Rule(unit, member.beside)
		if rule == "health" and IsTarget(unit) then kind = TargetOf(kind) end
		local step = HoverStep(frame, gone or kind)
		fade = Curve(step, kind) or fade
		if gone then
			alpha = Shown(step, gone)
		elseif rule == "health" then
			-- (Predicted health (true), as the game's own bar reads it: without, it was still the old health as
			-- UNIT_HEALTH came, a full bar left glowing, run qb5de. Heals being cast: CountHeals. Secret.)
			local ok, value = pcall(UnitHealthPercent, unit, true, fade)
			if ok and type(value) ~= "nil" then
				alpha = value
				if Setting("healVisionCountHeals") == true then alpha = CountHeals(unit, kind, step, alpha) end
			end
		end
	end
	Critical(frame, member, unit, rule)
	member.alpha = alpha
	if member.whole then
		if Free(frame) then
			if not pcall(frame.SetAlpha, frame, alpha) then frame:SetAlpha(1) end
			touched[frame] = true
		end
		-- (The dead, offline and far count as out of range: no dimming on top
		-- of their slider's opacity, it's theirs as set.)
		-- (Battlegrounds: out of range dims to Far away, see RangeFar.)
		local inRange = nil
		if not gone and not member.cell then inRange = InRange(unit) end
		local dim = RangeFar(unit, rule) and Shown(revealStep, FAR) or RANGE_DIM
		for _, part in ipairs(member.parts) do
			if Free(part) then
				if type(inRange) == "nil" or not part.SetAlphaFromBoolean
					or not pcall(part.SetAlphaFromBoolean, part, inRange, 1, dim) then
					part:SetAlpha(1)
				end
				touched[part] = true
			end
		end
		ReadyMark(member, alpha) -- (after the parts: it may be one of them)
	else
		settingPart = true
		for _, part in ipairs(member.parts) do
			if Free(part) then
				if not pcall(part.SetAlpha, part, alpha) then pcall(part.SetAlpha, part, 1) end
				touched[part] = true
			end
		end
		settingPart = false
	end
	Outline(member, alpha)
end

local function UpdateAll()
	for frame in pairs(members) do Update(frame) end
	for _, title in ipairs(titles) do
		if Free(title) then
			title:SetAlpha(Shown(revealStep, OTHERS))
			touched[title] = true
		end
	end
end

-- After a setting changes (Options.lua's Heal Vision page).
function ns.ApplyHealVisionFrames()
	sinceScan = RESCAN_EVERY
	Scan() -- (its events on or off too: SyncEvents)
	UpdateAll()
	-- (Its loop on or off at once: the page's switch, CineMode's start. With
	-- nothing found, its once-a-second look in a group: below.)
	if ns.HealVisionIdleLook and not next(members) then ns.HealVisionIdleLook() end
	if ns.WakeHealVisionLoop then ns.WakeHealVisionLoop() end
	if ns.ApplyHealVisionPlates then ns.ApplyHealVisionPlates() end -- (the plates go by the same settings: below)
end

-- Whether it's handling any frames now (the minimap button's glow).
function ns.HealVisionActive()
	return next(members) ~= nil
end

-- The members faded now (frame -> { unit, parts, whole, alpha }), for tests.
function ns.HealVisionMembers()
	return members
end

-- Inspect (UI/Why.lua): what Heal Vision does to a frame, a member's or one
-- of its parts (its target outline too), or nil when it isn't fading it.
-- Returns its rule (as Rule has it: target, you, offline, dead, far, shown,
-- health; "all" while the mouse fade shows everyone), the opacity it gives
-- (nil: unreadable, a secret health curve) and whether CineMode holds this
-- frame or its member (Free: Heal Vision leaves it alone then). Only the
-- frames it really fades (release audit, 2026-12-11: any child was claimed,
-- so a debuff icon kept up by Keep auras read "hidden"): the member frame,
-- a part (partOf), the outline, the ready check mark with Ready check
-- unticked, or a child of a whole member that follows its alpha. Only while
-- Inspect's card is up, 4 times a second: a few lookups, a GetParent and
-- Rule (its distance and zone reads), no tables.
local function Claims(frame, owner, member)
	if frame == owner or partOf[frame] == owner or frame == member.outline then return true end
	if frame == member.mark then return Setting("healVisionReadyCheck") == false end
	if not member.whole then return false end -- (by parts: partOf has them all)
	local ok, ignoring = pcall(frame.IsIgnoringParentAlpha, frame)
	return not (frame.IsIgnoringParentAlpha and ok and (Secret(ignoring) or ignoring))
end
function ns.HealVisionWhy(frame)
	if type(frame) ~= "table" then return nil end
	local owner, member = frame, members[frame]
	if not member and frame.GetParent then
		local ok, parent = pcall(frame.GetParent, frame)
		if ok and parent then owner, member = parent, members[parent] end
	end
	if not member or not Claims(frame, owner, member) then return nil end
	local rule = "all"
	if revealStep < STEPS and UnitExists(member.unit) then rule = Rule(member.unit, member.beside) end
	local held = not Free(frame) or (member.whole and not Free(owner)) or false
	return rule, Plain(member.alpha), held
end

local applyPending = false
local watcher = CreateFrame("Frame")
-- (Listened to only while they can matter (the user, 2026-12-03: a page on
-- with nothing picked costs what it off does, Tools/inert-plan.md): the
-- members' own while there are members (UNIT_HEALTH and UNIT_AURA come for
-- every unit near), the rest while a Heal Vision row is ticked or it still
-- holds frames. SyncEvents, below.)
local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_IN_RANGE_UPDATE", "UNIT_AURA" }
local GROUP_EVENTS = { "PLAYER_SPECIALIZATION_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
	"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_TARGET_CHANGED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", -- (dying, releasing, back: its rule may read dead)
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" } -- (a fight starting or ending: In combat, its rule's combat)
local HEAL_EVENTS = { "UNIT_HEAL_PREDICTION" } -- (only with Count heals on the way ticked)
local listening = { unit = false, group = false, heals = false }
local function ListenTo(list, on)
	for _, event in ipairs(list) do
		-- (not every client has every event)
		if on then pcall(watcher.RegisterEvent, watcher, event) else pcall(watcher.UnregisterEvent, watcher, event) end
	end
end
watcher:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_CONNECTION"
		or event == "UNIT_IN_RANGE_UPDATE" or event == "UNIT_AURA" or event == "UNIT_HEAL_PREDICTION" then
		if Secret(unit) or not byUnit[unit] then return end
		for _, frame in ipairs(byUnit[unit]) do Update(frame) end
	elseif event == "PLAYER_TARGET_CHANGED" then
		UpdateAll()
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		-- (At once, in a group: In combat comes on with the fight, not at the
		-- next rescan up to 5 s in. Solo there's nothing to find. The Calm
		-- Timer after it: again as it runs out (and as it's cut short: OnCalmEnd).)
		if IsInGroup() then ns.ApplyHealVisionFrames() end
		if event == "PLAYER_REGEN_ENABLED" and ns.db then
			C_Timer.After((ns.db.calmTime or 0) + 0.1, function()
				if IsInGroup() and not InCombatLockdown() then ns.ApplyHealVisionFrames() end
			end)
		end
	else
		-- (After the game has set its frames up for the new group, or place:
		-- the Vision grid may say otherwise there. Once for a burst: joining
		-- a raid sends dozens.)
		if not applyPending then
			applyPending = true
			C_Timer.After(0.5, function()
				applyPending = false
				ns.ApplyHealVisionFrames()
			end)
		end
	end
end)
-- (The Calm Timer cut short, back to full health: its Vision goes as it ends.)
if ns.OnCalmEnd then
	ns.OnCalmEnd(function()
		if not listening.group then return end -- (nothing ticked, nothing held: no timer made)
		C_Timer.After(0, function() if IsInGroup() then ns.ApplyHealVisionFrames() end end)
	end)
end
-- A Heal Vision row ticked, with its page on (ns.HealVisionAny reads only
-- the rows and its rule: with the page off it kept this loop going every
-- frame, 2026-11-20).
local function VisionWanted()
	return ns.Setting("handleHealVision") and ns.HealVisionAny() and true or false
end
-- (Its events on or off: after each Scan, a setting (ApplyHealVisionFrames,
-- a profile or the settings window shut), and the feature loops' look each
-- second (CineMode starting or ending changes VisionWanted). wanted: VisionWanted's
-- answer, when the caller has it.)
function SyncEvents(wanted)
	local held = next(members) ~= nil
	if held ~= listening.unit then
		listening.unit = held
		ListenTo(UNIT_EVENTS, held)
	end
	local heals = held and Setting("healVisionCountHeals") == true
	if heals ~= listening.heals then
		listening.heals = heals
		ListenTo(HEAL_EVENTS, heals)
	end
	local group = held or next(touched) ~= nil
	if not group then
		if wanted == nil then wanted = VisionWanted() end
		group = wanted
	end
	if group ~= listening.group then
		listening.group = group
		ListenTo(GROUP_EVENTS, group)
	end
end
ns.Listen("SETTINGS_CHANGED", function() SyncEvents() end)
-- (For tests: which of its event sets are listened to now.)
function ns.HealVisionListening()
	return listening.unit, listening.group
end
-- (Runs only while a Heal Vision is on or still has frames: no loop at all
-- otherwise.)
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
-- No member to fade and nothing to put back: the loop asleep. Solo, nothing
-- at all (no member frames; joining a group rescans by event). In a group,
-- the cheap question every WANT_EVERY: is a Vision wanted here now? Scanned
-- as the answer changes (a rule's fact with no event of its own: an enemy
-- near, night, weather), and every RESCAN_EVERY while it's wanted with no
-- member found, as before. A fight starting or ending and the Calm Timer's
-- end rescan at once (events below). (Solo with a row ticked it ran every
-- frame doing nothing, then a rescan every 5 s: the replay bench's engine
-- map, 2026-12-01.)
local WANT_EVERY = 1 -- seconds
local idle = { sleeping = false, timer = false, wanted = nil, scannedAt = -math.huge }
local function IdleLook()
	idle.timer = false
	if next(members) or next(touched) or not VisionWanted() or not IsInGroup() then return end
	local want = Wanted("healVision") and true or false
	if want ~= idle.wanted or (want and GetTime() - idle.scannedAt >= RESCAN_EVERY) then
		idle.wanted, idle.scannedAt = want, GetTime()
		Scan()
		UpdateAll()
		if next(members) or next(touched) then
			idle.sleeping = false
			ns.WakeFeatureLoop(watcher)
			return
		end
	end
	idle.timer = true
	C_Timer.After(WANT_EVERY, IdleLook)
end
-- (After a group or place change, or a setting: the look starts again, in a group.)
function ns.HealVisionIdleLook()
	idle.sleeping = false
	if not idle.timer and IsInGroup() then
		idle.timer = true
		C_Timer.After(WANT_EVERY, IdleLook)
	end
end
ns.WakeHealVisionLoop = ns.FeatureLoop(watcher, ns.Profiled("Heal Vision loop", function(_, elapsed)
	if not next(members) and not next(touched) and not VisionWanted() then
		return
	end
	if not next(members) and not next(touched) then
		if not idle.sleeping then
			idle.sleeping = true
			idle.wanted = Wanted("healVision") and true or false
			ns.WakeFeatureLoop(watcher)
			ns.HealVisionIdleLook()
			idle.sleeping = true -- (HealVisionIdleLook clears it for the events' wakes)
		end
		return
	end
	-- The mouse over the frames: everyone fades in (as fast as CineMode's
	-- frames), and out again once it's gone.
	if next(members) then
		hovered = Hovered()
		local target = hovered and 1 or 0
		if reveal ~= target then
			reveal = ns.Approach(reveal, target, elapsed, hovered and ns.FadeInTime() or ns.FadeOutTime())
			local step = math.floor(reveal * STEPS + 0.5)
			if step ~= revealStep then
				revealStep = step
				UpdateAll()
			end
		end
	end
	-- One member's mouseover: in while the mouse is on it, out the moment it's off.
	if hoverFrame then
		local ok, over = pcall(hoverFrame.IsMouseOver, hoverFrame)
		if not members[hoverFrame] or not ok or Secret(over) or not over then hoverFrame = nil end
	end
	if hoverFrame and not hoverIn[hoverFrame] then hoverIn[hoverFrame] = 0 end
	for frame, value in pairs(hoverIn) do
		local on = frame == hoverFrame
		local now = ns.Approach(value, on and 1 or 0, elapsed, on and ns.FadeInTime() or ns.FadeOutTime())
		if now <= 0 and not on then now = nil end
		hoverIn[frame] = now
		-- (Again only as it moves a step: STEPS of the way at most.)
		if math.floor((now or 0) * STEPS + 0.5) ~= math.floor(value * STEPS + 0.5) and members[frame] then
			Update(frame)
		end
	end
	sinceScan, sinceUpdate = sinceScan + elapsed, sinceUpdate + elapsed
	if sinceUpdate < UPDATE_EVERY then return end
	sinceUpdate = 0
	if sinceScan >= RESCAN_EVERY then
		sinceScan = 0
		Scan()
	end
	UpdateAll()
end), function()
	if next(members) ~= nil or next(touched) ~= nil then
		SyncEvents(nil)
		return true
	end
	local wanted = VisionWanted()
	SyncEvents(wanted)
	return wanted and not idle.sleeping
end)

-- /cine debug healwatch [seconds]: logs every frame, for a while, each raid
-- and party member frame's alpha when it changes (and its health bar's),
-- with who set it (a SetAlpha hook on each, so /reload afterwards: that also
-- writes the log). To find a member frame flickering.
local watching
function ns.HealWatchDebug(seconds)
	if watching then
		ns.Print("healwatch: already running")
		return
	end
	seconds = tonumber(seconds) or 5
	local start = GetTime()
	local last, hookedSet, lastSet = {}, {}, {}
	local function Show(value)
		if Secret(value) then return "secret" end
		if type(value) == "number" then return ("%.2f"):format(value) end
		return tostring(value)
	end
	local function Describe(frame)
		local unit = frame.displayedUnit or frame.unit
		return ("%s (%s)"):format(tostring(frame:GetName()), Secret(unit) and "secret unit" or tostring(unit))
	end
	local function Log(text)
		ns.Log("healwatch", ("%.3f %s"):format(GetTime() - start, text))
	end
	local function Frames()
		local list = {}
		for frame in pairs(members) do list[frame] = true end
		local container = _G.CompactRaidFrameContainer
		if container and not Forbidden(container) then
			for _, child in ipairs({ container:GetChildren() }) do
				if not Forbidden(child) then
					local name = child:GetName()
					if name and name:find("^CompactRaidGroup%d+$") then
						for _, member in ipairs({ child:GetChildren() }) do
							if not Forbidden(member) then list[member] = true end
						end
					else
						list[child] = true
					end
				end
			end
		end
		return list
	end
	local function Watch(frame)
		if hookedSet[frame] then return end
		hookedSet[frame] = true
		hooksecurefunc(frame, "SetAlpha", function(self, alpha)
			if not watching then return end
			-- (The stack can come back secret, from code the game ran with secrets.)
			local stack = debugstack(3, 2, 0)
			if Secret(stack) or type(stack) ~= "string" then
				stack = "a secret stack"
			else
				stack = stack:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")
			end
			-- (Only when the value or the caller changes: the log keeps 500 lines.)
			local call = Show(alpha) .. " from " .. stack
			local seen = lastSet[self]
			if seen and seen.call == call then
				seen.count = seen.count + 1
				return
			end
			Log(("SetAlpha %s on %s%s"):format(call, Describe(self),
				seen and (" (the one before %d times)"):format(seen.count) or ""))
			lastSet[self] = { call = call, count = 1 }
		end)
	end
	watching = CreateFrame("Frame")
	Log(("start, %d seconds, %d heal vision members, hover step %d"):format(seconds, (function()
		local n = 0
		for _ in pairs(members) do n = n + 1 end
		return n
	end)(), revealStep))
	ns.SetOnUpdate(watching, function(self)
		if GetTime() - start > seconds then
			ns.SetOnUpdate(self, nil)
			watching = nil
			Log("stop")
			ns.Print("healwatch: done, /reload to write the log")
			return
		end
		for frame in pairs(Frames()) do
			Watch(frame)
			local member = members[frame]
			local okShown, shown = pcall(frame.IsVisible, frame)
			local okAlpha, alpha = pcall(frame.GetAlpha, frame)
			local bar = frame.healthBar or frame.HealthBar
			local okBar, barAlpha = false, nil
			if bar and bar.GetAlpha then okBar, barAlpha = pcall(bar.GetAlpha, bar) end
			local state = ("shown %s alpha %s bar %s ours %s%s"):format(okShown and Show(shown) or "?",
				okAlpha and Show(alpha) or "?", okBar and Show(barAlpha) or "-",
				member and Show(member.alpha) or "not a member",
				member and (" unit " .. member.unit .. " free " .. tostring(Free(frame))) or "")
			if last[frame] ~= state then
				last[frame] = state
				Log(Describe(frame) .. ": " .. state)
			end
		end
	end)
	ns.Print(("healwatch: logging the raid frames' alpha for %d seconds"):format(seconds))
end

-- Heal Vision on nameplates (the page's Nameplates tick): a friendly
-- player's or minion's plate (yours too: your pet) shows only while they need
-- healing, by the same health and opacity settings as the frames (their
-- role's: tanks, healers, damage, pets), your target's raise and the dead's
-- opacity. Its parts fade but those ticked in Don't fade (the name, to start
-- with). As on the frames, the addon never knows anyone's health: it goes
-- through the kind's curve straight into each layer's alpha.
-- The Plate parts grid sets its own alpha on each part's frame (PlateParts.lua
-- PART_FRAMES), and a secret alpha can't be multiplied with it here, so the
-- fade goes one layer down: the textures, texts and frames inside each part's
-- frame (a part that is a texture or text itself: that). Each layer's own
-- alpha is noted the first time and the curve scaled by it, so a faint one
-- (a highlight) never comes back brighter, and given back when let go.
-- Plates the game locks (friendly ones in dungeons and raids) aren't reachable.
-- In CineMode or not: it's for healing. In CineMode it keeps every friendly
-- plate on and up (Effects.lua's FriendWants and PlateAlpha), where Heal
-- Vision's row says (PlatesOn).
-- Its on switch: the Nameplates tab's own (right-click, off to start with,
-- 2026-11-20, the user's call; before, the picker's Off, healVisionPlates,
-- gone: Migrations.lua's healVisionPlatesTabV1).
local function PlatesSwitch()
	return ns.Setting(ns.HEAL_VISION_TABS.PLATES) and true or false
end
-- The parts it can fade (as the Plate parts grid names them). Which stay up:
-- KeptPart, by the picker (no menu of its own since 2026-11-19).
-- (Icons: Cinematic's own class and role icons, PlateParts.lua's: their
-- pictures, the frames' own alpha left to the Icons rows. They stayed up on
-- hidden plates, a player's report, tested 2026-11-20.)
ns.HEAL_PLATE_PARTS = { "Health", "Name", "CastBar", "Buffs", "Debuffs", "RaidMarker", "Level", "Highlight",
	"Widgets", "Icons" }
-- Show only while hurt (2026-11-19: one picker in place of the tick):
-- "names" (the name alone comes and goes, the rest as CineMode has it) or
-- "plates" (the whole plate comes and goes, as the nameplate style has it).
-- Off is the tab's switch since 2026-11-20 (PlatesSwitch): "off" gives "off".
ns.DEFAULTS.healVisionPlatesShow = "plates"
local function PlatesShow()
	if not PlatesSwitch() then return "off" end
	local show = ns.Setting("healVisionPlatesShow")
	return show == "names" and "names" or "plates"
end
ns.HealVisionPlatesShow = PlatesShow
-- Whether a part stays up (not faded by health) on the plates.
local function KeptPart(part)
	local show = PlatesShow()
	if show == "names" then return part ~= "Name" end
	return false
end
-- On here: the tick, where Heal Vision's own row says (its rule to start
-- with, "not city and not dead": in a city crowd every friendly plate would
-- be built and kept up, in CineMode switched on just for this, Effects.lua's
-- FriendWants, the lag CineMode stopped in v2.1.14). A player who takes
-- "not city" out gets it in cities too.
-- (Asked for every plate in each plate pass: worked out once a frame.)
local platesOnAt, platesOnNow
local function PlatesOn()
	local now = GetTime()
	if platesOnAt ~= now then
		platesOnAt = now
		platesOnNow = PlatesSwitch() and ns.HealVisionHere and ns.HealVisionHere(nil, true) and true or false
	end
	return platesOnNow
end
ns.HealVisionPlatesOn = PlatesOn
local plateLayers = {} -- [nameplate unit] = { [layer] = its own alpha }, the layers faded on its plate
local plateParts = {} -- [nameplate unit] = { [part] = layers faded } (for /cine debug healplates)
local plateSeen = {} -- [nameplate unit] = { wanted = [layer] = part, kept = [layer] = true } (ns.HealVisionPlateInfo)

local function Reachable(region)
	if type(region) ~= "table" or not region.SetAlpha then return false end
	local forbidden = Forbidden(region)
	return not (Secret(forbidden) or forbidden)
end

-- A plate's unit frame, if the game lets addons at it.
local function PlateFrame(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
	local unitFrame = plate and plate.UnitFrame
	return Reachable(unitFrame) and unitFrame or nil
end

-- The layers to fade on a plate, by part: [layer] = its part; how many each
-- part has; and, keptToo, the Don't fade parts' layers as well, in kept
-- ([layer] = true: given CineMode's level, not the curve).
-- (Made garbage-free, 2026-12-03: its lists are each plate's own, emptied and
-- filled again (plateScratch), and no closure or {...} a call. It runs for
-- every friendly player's plate on each health change and twice a second:
-- 664 KB/s on the replay bench in a WoW Forever city, Tools/inert-plan.md.
-- A list in use (rec.busy: a plate updated again from inside its own update)
-- isn't reused: a fresh one then, as before.)
local plateScratch = {} -- [nameplate unit] = { wanted = [layer] = part, byPart = [part] = n, kept = [layer] = true }
local adding = { found = nil, byPart = nil, kept = nil, keeping = false }
local function Add(layer, part)
	if Reachable(layer) and not adding.found[layer] then
		adding.found[layer] = part
		if adding.keeping then
			adding.kept[layer] = true
		else
			adding.byPart[part] = (adding.byPart[part] or 0) + 1
		end
	end
end
local function AddEach(part, ...)
	for i = 1, select("#", ...) do Add((select(i, ...)), part) end
end
local function PlateLayersOf(unitFrame, keptToo, unit)
	if not ns.PlatePartFrames then return nil end
	local rec = plateScratch[unit]
	if not rec or rec.busy then
		rec = { wanted = {}, byPart = {}, kept = {} }
		if not plateScratch[unit] then plateScratch[unit] = rec end
	else
		wipe(rec.wanted)
		wipe(rec.byPart)
		wipe(rec.kept)
	end
	adding.found, adding.byPart, adding.kept = rec.wanted, rec.byPart, rec.kept
	-- (KeptPart's answer, asked once a plate, not once a part.)
	local namesOnly = PlatesShow() == "names"
	for _, part in ipairs(ns.HEAL_PLATE_PARTS) do
		local keeping = namesOnly and part ~= "Name"
		adding.keeping = keeping
		if part == "Icons" then
			if (keptToo or not keeping) and ns.PlateIconFrames and unitFrame.GetParent then
				local class, role = ns.PlateIconFrames(unitFrame:GetParent())
				if class and class.texture then Add(class.texture, part) end
				if role and role.texture then Add(role.texture, part) end
			end
		elseif keptToo or not keeping then
			for _, frame in ipairs(ns.PlatePartFrames(unitFrame, part)) do
				-- (The cast bar: its part frame itself, the game's container, not
				-- the bar inside: the game plays the bar's own fade and its
				-- "Interrupted" flash on it, over any alpha set there. Seen in a
				-- player's fights; Forever's container: CastBarsContainer, 2026-11-20.
				-- PlateParts.lua leaves this container to Heal Vision on its plates.)
				if part == "CastBar" then
					Add(frame, part)
				elseif frame.IsObjectType and frame:IsObjectType("Frame") then
					AddEach(part, frame:GetRegions())
					AddEach(part, frame:GetChildren())
				else
					Add(frame, part)
				end
			end
		end
	end
	adding.found, adding.byPart, adding.kept = nil, nil, nil
	return rec.wanted, rec.byPart, rec.kept, rec
end

-- The level the Nameplates page gives a plate Heal Vision holds up (Effects.lua's
-- PlateAlpha, as it changes): its Don't fade parts get it, so in CineMode
-- their name still shows only as the Names rows say. [unit] = level.
local keptLevels = {}
local function KeptLevel(unit)
	local level = ns.db and ns.db.handlePlates and keptLevels[unit]
	return type(level) == "number" and level < 0.999 and level or nil
end

-- The settings a plate's unit goes by (nil: not one it fades): pets', or a
-- player's by role (anyone not in your group has none: Damage's).
local function PlateKindOf(unit)
	if Plain(UnitIsUnit(unit, "player")) ~= false then return nil end
	local kind = ns.PlateKind and ns.PlateKind(unit)
	-- (Always the plates' own kinds, by who, since 2026-11-19: the role tabs'
	-- are the frames'.)
	if kind == "FriendlyMinions" then return PLATE_KINDS.pets end
	-- (A friendly NPC only in your group: follower dungeon and delve
	-- companions, healed like players. Guards, vendors and the rest: not.)
	local grouped = (UnitInParty and Plain(UnitInParty(unit)) == true)
		or (UnitInRaid and type(Plain(UnitInRaid(unit))) == "number")
	if kind == "FriendlyNPCs" then
		if not grouped then return nil end
	elseif kind ~= "Friends" then
		return nil
	end
	return grouped and PLATE_KINDS.group or PLATE_KINDS.others
end

-- Whether this plate's unit is one Heal Vision fades here: CineMode then
-- keeps its whole plate up, and the fade alone decides what shows
-- (Effects.lua's PlateAlpha).
function ns.HealVisionPlateUnit(unit)
	if issecretvalue and issecretvalue(unit) then ns.NoteSecretSkip("Heal Vision plate unit") return false end
	return PlatesOn() and type(unit) == "string" and PlateKindOf(unit) ~= nil and PlateFrame(unit) ~= nil
end

-- A kind's curve as Curve makes it (step 0), its values times a layer's own
-- alpha. [kind] = { below, floor, [own] = curve (false: none) }.
local scaledCurves = {}
local function ScaledCurve(kind, own)
	local below, floor, range = Setting(kind.below), Shown(0, kind), FadeRange()
	local made = scaledCurves[kind]
	if not made or made.below ~= below or made.floor ~= floor or made.range ~= range then
		made = { below = below, floor = floor, range = range }
		scaledCurves[kind] = made
	end
	own = math.floor(own * 100 + 0.5) / 100
	if made[own] ~= nil then return made[own] end
	made[own] = false
	if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType and UnitHealthPercent) then return false end
	local ok, curve = pcall(C_CurveUtil.CreateCurve)
	if ok and curve then
		FadePoints(curve, tonumber(below) or 0.95, own, floor * own)
		made[own] = curve
	end
	return made[own]
end

-- The plate under the mouse shows no fainter than Mouseover, at least (the
-- frames' setting too; 0%: off; not the dead): [kind] = that kind with it.
-- hoverUnit: that plate's unit (nil: none), found on UPDATE_MOUSEOVER_UNIT
-- and let go once the mouse is off it (polled: the game says nothing then).
local hoverKinds = {}
local hoverUnit
local function HoverOf(kind)
	if kind.hoverKey == false then return kind end -- (the plates' own kinds: the mouse changes nothing)
	local made = hoverKinds[kind]
	if not made then
		made = { below = kind.below, alpha = kind.alpha, raise = kind.raise,
			raiseHover = kind.hoverKey or "healVisionMouseoverAlpha" }
		hoverKinds[kind] = made
	end
	return made
end

-- Gives a plate's faded layers back their own alpha: all, or those not in keep.
local function ReleasePlate(unit, keep)
	local layers = plateLayers[unit]
	if not layers then return end
	for layer, own in pairs(layers) do
		if not (keep and keep[layer]) then
			pcall(layer.SetAlpha, layer, own)
			layers[layer] = nil
		end
	end
	if not next(layers) then plateLayers[unit] = nil end
end

local function UpdatePlate(unit)
	local unitFrame = PlateFrame(unit)
	local kind = unitFrame and PlatesOn() and PlateKindOf(unit)
	local wanted, byPart, kept, rec
	local level = KeptLevel(unit)
	if kind then wanted, byPart, kept, rec = PlateLayersOf(unitFrame, level ~= nil, unit) end
	ReleasePlate(unit, wanted)
	plateParts[unit] = byPart
	local wasHeld = plateSeen[unit] ~= nil
	-- (rec: { wanted, kept, ... }, this plate's own, kept for the next update.)
	plateSeen[unit] = wanted and rec or nil
	-- (In use till this update ends: an update of it from inside, below, gets
	-- fresh lists rather than emptying these mid-walk.)
	if rec then rec.busy = true end
	-- (Held or let go: the Plate parts grid's levels on it again, full while
	-- held. PlateParts.lua's ApplyPlate.)
	if (plateSeen[unit] ~= nil) ~= wasHeld and ns.ApplyPlateNow and C_NamePlate.GetNamePlateForUnit then
		local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
		if ok and plate then pcall(ns.ApplyPlateNow, plate) end
	end
	if not (wanted and next(wanted)) then
		if rec then rec.busy = nil end
		return
	end
	local dead = UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost(unit)) == true
	if not dead and IsTarget(unit) then kind = TargetOf(kind) end
	if unit == hoverUnit then kind = HoverOf(kind) end
	local layers = plateLayers[unit] or {}
	plateLayers[unit] = layers
	for layer in pairs(wanted) do
		local own = layers[layer]
		if not own then
			-- (Its own alpha, the first time: a secret one counts as full. The
			-- cast bar's always full: the game fades it out after each cast, and
			-- read then, it would stay that faint.)
			local ok, alpha = pcall(layer.GetAlpha, layer)
			own = wanted[layer] ~= "CastBar" and ok and type(alpha) == "number" and not Secret(alpha) and alpha or 1
			layers[layer] = own
		end
		local alpha = own
		if kept[layer] then
			alpha = (level or 1) * own
		elseif dead then
			alpha = Shown(0, PLATE_KINDS.dead) * own
		else
			local fade = ScaledCurve(kind, own)
			if fade then
				local ok, value = pcall(UnitHealthPercent, unit, true, fade)
				if ok and type(value) ~= "nil" then alpha = value end
			end
		end
		if not pcall(layer.SetAlpha, layer, alpha) then pcall(layer.SetAlpha, layer, own) end
	end
	rec.busy = nil
end

-- (Effects.lua's PlateAlpha, each pass on a plate this holds up: faded again
-- only when its level moves.)
function ns.SetHealVisionKeptLevel(unit, level)
	level = tonumber(level) or 1
	local was = keptLevels[unit] or 1
	keptLevels[unit] = level < 0.999 and level or nil
	if math.abs(was - level) > 0.001 then UpdatePlate(unit) end
end

local plateWatch = CreateFrame("Frame")
local PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_HEALTH", "UNIT_MAXHEALTH",
	"PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UNIT_FLAGS", "UPDATE_MOUSEOVER_UNIT",
	-- (Each cast shows the cast bar afresh at full: faded again at once, and
	-- the next frame, after the game has set it up. Seen blinking per cast
	-- with only the half-second pass.)
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP" }
local CAST_EVENTS = {}
for _, event in ipairs(PLATE_EVENTS) do
	if event:find("^UNIT_SPELLCAST_") then CAST_EVENTS[event] = true end
end
-- A cast ending: the game flashes its cast bar and fades it out itself,
-- setting its alpha every frame for a moment (it lit up at the end of each
-- cast, seen on video), so that plate is faded again every frame meanwhile.
-- Polled, not a hook on the game's cast bar. [unit] = until when.
local CAST_ENDS = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true,
	UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_EMPOWER_STOP = true }
local CAST_END_HOLD = 1 -- seconds
local castEnding = {}
local castAgain = {} -- [nameplate unit] = a function updating its plate (a cast's next-frame look)
local castHolder = CreateFrame("Frame")
castHolder:Hide()

local function UpdateAllPlates()
	for unit in pairs(plateLayers) do UpdatePlate(unit) end
	if not PlatesOn() then return end
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if type(unit) == "string" and not Secret(unit) then UpdatePlate(unit) end
	end
end

-- Parts come and go on a plate (auras, a cast) and the game sets some
-- layers' alpha itself: every plate again twice a second while it's on.
local plateTicker

-- After the tick or a Heal Vision setting changes: listened to only while
-- it's on (UNIT_HEALTH comes for every unit), every plate faded let go when off.
function ns.ApplyHealVisionPlates()
	local on = PlatesSwitch()
	-- (Names drawn again when their health fill comes or goes: its tick, under
	-- the tab, PlateParts.lua's Fill.On. Off, the grey name took its color back
	-- only at its next look change.)
	local fill = ns.Setting("healVisionNameFill") and true or false
	if fill ~= ns.healVisionFillWas then
		ns.healVisionFillWas = fill
		if ns.RefreshPlateNameStyle then ns.Guard(ns.RefreshPlateNameStyle) end
	end
	for _, event in ipairs(PLATE_EVENTS) do
		if on then
			pcall(plateWatch.RegisterEvent, plateWatch, event)
		else
			pcall(plateWatch.UnregisterEvent, plateWatch, event)
		end
	end
	if on and not plateTicker then
		plateTicker = C_Timer.NewTicker(0.5, ns.Profiled("Heal Vision plates tick", function() UpdateAllPlates() end))
	elseif not on and plateTicker then
		plateTicker:Cancel()
		plateTicker = nil
	end
	UpdateAllPlates()
end

plateWatch:SetScript("OnEvent", function(_, event, unit)
	if event == "NAME_PLATE_UNIT_REMOVED" then
		-- (A secret unit can't key the plate tables: left, as an error left it; the 0.5 s tick redoes the plates. 2026-12-16.)
		if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Heal Vision plate events") end
		ReleasePlate(unit) -- (the plate goes back to the game for another unit)
		plateParts[unit] = nil
		plateSeen[unit] = nil
		keptLevels[unit] = nil
		if hoverUnit == unit then hoverUnit = nil end
	elseif event == "PLAYER_TARGET_CHANGED" or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
		UpdateAllPlates()
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		-- (Which plate's unit the mouse is on: none of them, nothing to do.)
		local was = hoverUnit
		hoverUnit = nil
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local each = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if type(each) == "string" and not Secret(each) and Plain(UnitIsUnit(each, "mouseover")) == true then
				hoverUnit = each
				break
			end
		end
		if was and was ~= hoverUnit then UpdatePlate(was) end
		if hoverUnit then
			UpdatePlate(hoverUnit)
			castHolder:Show() -- (watches for the mouse leaving it)
		end
	elseif type(unit) == "string" and not Secret(unit) and unit:find("^nameplate") then
		UpdatePlate(unit)
		if CAST_EVENTS[event] then
			-- (One function a plate unit, made once: not a closure per cast.)
			local again = castAgain[unit]
			if not again then
				again = function() UpdatePlate(unit) end
				castAgain[unit] = again
			end
			C_Timer.After(0, again)
		end
		if CAST_ENDS[event] and plateLayers[unit] then
			castEnding[unit] = GetTime() + CAST_END_HOLD
			castHolder:Show()
		end
	end
end)

-- (A plate event as the game sends it, for the dev copy's tests: a cast
-- ended the test played on a plate itself.)
function ns.HealVisionTestEvent(event, unit)
	local handler = plateWatch:GetScript("OnEvent")
	if handler then handler(plateWatch, event, unit) end
end

ns.SetOnUpdate(castHolder, function(self)
	-- (The mouse off the plate it was on: that plate goes back to its fade.)
	if hoverUnit and Plain(UnitIsUnit(hoverUnit, "mouseover")) ~= true then
		local was = hoverUnit
		hoverUnit = nil
		UpdatePlate(was)
	end
	local now = GetTime()
	for unit, untilWhen in pairs(castEnding) do
		if now > untilWhen or not plateLayers[unit] then
			castEnding[unit] = nil
		else
			UpdatePlate(unit)
		end
	end
	if not next(castEnding) and not hoverUnit then self:Hide() end
end)

-- Set up at login with the saved tick (the frames' Apply comes later too).
plateWatch:RegisterEvent("PLAYER_LOGIN")
plateWatch:HookScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		ns.ApplyHealVisionPlates()
	end
end)

-- What it holds on a plate now, for tests (Dev/HealPlatesTest.lua): whether
-- it fades this unit, the kept parts' level, and per part "faded" or "kept"
-- with each layer's alpha now ("secret" when the game hides it).
function ns.HealVisionPlateInfo(unit)
	local info = { on = PlatesOn(), unit = ns.HealVisionPlateUnit(unit), keptLevel = keptLevels[unit], parts = {} }
	-- (Its kind, and what that kind's curve gives at full and half health:
	-- plain numbers, where the layers' alphas are secret.)
	local kind = PlatesOn() and PlateKindOf(unit)
	info.kind = kind == TANKS and "tanks" or kind == HEALERS and "healers" or kind == OTHERS and "damage"
		or kind == PETS and "pets" or kind == PLATE_KINDS.group and "plates: your group"
		or kind == PLATE_KINDS.others and "plates: other players" or kind == PLATE_KINDS.pets and "plates: pets"
		or tostring(kind)
	local curve = kind and ScaledCurve(kind, 1)
	if curve and curve.Evaluate then
		local okFull, full = pcall(curve.Evaluate, curve, 1)
		local okHalf, half = pcall(curve.Evaluate, curve, 0.5)
		info.curve = ("full %s, half %s, line %s"):format(okFull and tostring(full) or "error",
			okHalf and tostring(half) or "error", tostring(Setting(kind.below)))
	end
	local okHealth, health = pcall(UnitHealthPercent, unit)
	info.health = okHealth and (Secret(health) and "secret" or tostring(health)) or "error"
	local seen = plateSeen[unit]
	if not seen then return info end
	for layer, part in pairs(seen.wanted) do
		local entry = info.parts[part] or { kept = seen.kept[layer] and true or false, alphas = {}, layers = {} }
		info.parts[part] = entry
		entry.layers[#entry.layers + 1] = layer
		local ok, alpha = pcall(layer.GetAlpha, layer)
		local okShown, visible = pcall(layer.IsVisible, layer)
		visible = okShown and Plain(visible) == true
		entry.alphas[#entry.alphas + 1] = (not ok or Secret(alpha)) and "secret"
			or ("%.2f%s"):format(tonumber(alpha) or -1, visible and "" or "h")
	end
	return info
end

-- /cine debug healplates: each plate it fades, its parts and how many layers
-- each, and what each kind's curve gives at full health (a plain number: 1.0
-- in, so it can be read).
function ns.HealVisionPlatesDebug()
	for _, pair in ipairs({ { "tanks", TANKS }, { "healers", HEALERS }, { "damage", OTHERS }, { "pets", PETS },
		{ "plates: your group", PLATE_KINDS.group }, { "plates: other players", PLATE_KINDS.others },
		{ "plates: pets", PLATE_KINDS.pets } }) do
		local curve = Curve(0, pair[2])
		local ok, value = false, nil
		if curve and curve.Evaluate then ok, value = pcall(curve.Evaluate, curve, 1) end
		ns.Print(("  curve %s: below %s, opacity %s, at full health gives %s"):format(pair[1],
			tostring(Setting(pair[2].below)), tostring(Setting(pair[2].alpha)),
			curve and (ok and tostring(value) or "error") or "no curve"))
	end
	local kept = {}
	for _, part in ipairs(ns.HEAL_PLATE_PARTS) do
		if KeptPart(part) then kept[#kept + 1] = part end
	end
	ns.Print(("heal vision plates: Nameplates tab on %s, show only while hurt %s, their own settings %s, page %s, don't fade: %s, "
		.. "fade range %s (Linear curve type %s)"):format(
		tostring(PlatesSwitch()), PlatesShow(), "always",
		tostring(ns.Setting("handleHealVision")),
		#kept > 0 and table.concat(kept, ", ") or "nothing", tostring(FadeRange()),
		tostring(Enum.LuaCurveType and Enum.LuaCurveType.Linear)))
	-- (Plates the game locks from addons, friendly ones in dungeons and raids:
	-- listed only when asked for, and then only counted.)
	local okAll, all = pcall(C_NamePlate.GetNamePlates, true)
	local okOpen, open = pcall(C_NamePlate.GetNamePlates)
	local locked = 0
	if okAll and type(all) == "table" then
		for _, plate in ipairs(all) do
			local forbidden = Forbidden(plate)
			if Secret(forbidden) or forbidden then locked = locked + 1 end
		end
	end
	local inInstance, instanceType = IsInInstance()
	ns.Print(("  plates: %s open to addons, %s locked (in instance %s, %s)"):format(
		okOpen and type(open) == "table" and tostring(#open) or "?", okAll and tostring(locked) or "?",
		tostring(inInstance), tostring(instanceType)))
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if type(unit) == "string" then
			local okName, who = pcall(UnitName, unit)
			local kind = PlateKindOf(unit)
			local parts = {}
			for _, part in ipairs(ns.HEAL_PLATE_PARTS) do
				local count = plateParts[unit] and plateParts[unit][part]
				if count then parts[#parts + 1] = ("%s %d"):format(part, count) end
			end
			ns.Print(("  %s (%s): plate kind %s, settings %s, reachable %s, layers faded: %s"):format(
				okName and not Secret(who) and tostring(who) or "?", unit, tostring(ns.PlateKind and ns.PlateKind(unit)),
				kind == TANKS and "tanks" or kind == HEALERS and "healers" or kind == PETS and "pets"
					or kind == OTHERS and "damage" or "none",
				tostring(PlateFrame(unit) ~= nil), #parts > 0 and table.concat(parts, ", ") or "none"))
		end
	end
end

-- /cine debug platefont: does the game's shared nameplate font reach the
-- plates it locks (friendly ones in dungeons and raids)? Those can't be read,
-- so the player looks: three timed steps in the test box (ns.PadTestBox), the
-- middle one with every nameplate font object set to a big fancy font, then
-- put back. Open plates' names are read before and during as the control:
-- whether the game's plates follow the font object at all. Friendly plates
-- switched on for the run when off (out of fights), put back after. Typed
-- again while running: stops and puts everything back.
function ns.PlateFontTest()
	local test = ns.plateFontTest
	if test then
		test.Finish("stopped")
		return
	end
	local FONT, SIZE, FLAGS = "Fonts\\MORPHEUS.TTF", 26, "THICKOUTLINE"
	local OBJECTS = { "SystemFont_NamePlate", "SystemFont_NamePlateFixed", "SystemFont_LargeNamePlate",
		"SystemFont_LargeNamePlateFixed", "SystemFont_NamePlateCastBar", "SystemFont_NamePlate_Outlined",
		"SystemFont_LargeNamePlate_Outlined", "GameFontNormalSmall" }
	local STEPS = {
		{ length = 8, say = "1/3: LOOK at your GROUP's names over their heads. Remember how they look." },
		{ length = 14, say = "2/3: WATCH your GROUP's names. Do they turn into BIG FANCY letters?", swap = true },
		{ length = 5, say = "3/3: Fonts going back to normal. Just wait." },
	}
	test = { run = (ns.padTestRun or 0) + 1, saved = {} }
	ns.padTestRun = test.run
	ns.plateFontTest = test
	local function Say(text)
		ns.Print(text)
		ns.Log("platefont", text)
	end
	local function FontOf(region)
		local ok, file, size, flags = pcall(region.GetFont, region)
		if not ok then return "error" end
		if file == nil then return "none" end
		return ("%s %s %s"):format(tostring(file), tostring(size and math.floor(size + 0.5)), tostring(flags))
	end
	-- Plates: open ones (unit, name's font object, name's font) and how many locked.
	local function Plates(label)
		local okAll, all = pcall(C_NamePlate.GetNamePlates, true)
		local locked, open = 0, {}
		for _, plate in ipairs(okAll and type(all) == "table" and all or {}) do
			local forbidden = Forbidden(plate)
			if Secret(forbidden) or forbidden then
				locked = locked + 1
			else
				local unitFrame = plate.UnitFrame
				local name = unitFrame and unitFrame.name
				if type(name) == "table" and name.GetFont and not Forbidden(name) then
					local unit = plate.namePlateUnitToken or unitFrame.unit
					local okObj, object = pcall(name.GetFontObject, name)
					object = okObj and object and object.GetName and object:GetName() or "none"
					local okKind, kind = pcall(function() return ns.PlateKind and ns.PlateKind(unit) end)
					open[#open + 1] = { name = name, line = ("%s (%s): object %s, font %s"):format(tostring(unit),
						okKind and tostring(kind) or "?", tostring(object), FontOf(name)) }
				end
			end
		end
		local lines = {}
		for _, each in ipairs(open) do lines[#lines + 1] = each.line end
		Say(("%s: %d locked plates, %d open; %s"):format(label, locked, #open,
			#lines > 0 and table.concat(lines, "; ") or "no open plates"))
		return locked, open
	end
	local function Swap(on)
		for _, objectName in ipairs(OBJECTS) do
			local object = _G[objectName]
			if type(object) == "table" and object.SetFont then
				if on and not test.saved[objectName] then
					local file, size, flags = object:GetFont()
					test.saved[objectName] = { file, size, flags }
					pcall(object.SetFont, object, FONT, SIZE, FLAGS)
				elseif not on and test.saved[objectName] then
					local was = test.saved[objectName]
					if was[1] then pcall(object.SetFont, object, was[1], was[2], was[3] or "") end
					test.saved[objectName] = nil
				end
			end
		end
	end
	function test.Finish(why, extra)
		if test.ticker then test.ticker:Cancel() end
		Swap(false)
		-- (Yours back as the set lets go; in a fight, once it ends.)
		local cvarSet = ns.plateFontCVars
		if cvarSet and cvarSet.active then
			ns.ApplyCVarSet(cvarSet, false)
			if cvarSet.active then
				local wait = CreateFrame("Frame")
				wait:RegisterEvent("PLAYER_REGEN_ENABLED")
				wait:SetScript("OnEvent", function(self)
					self:UnregisterAllEvents()
					if not ns.plateFontTest then ns.ApplyCVarSet(cvarSet, false) end
				end)
			end
		end
		ns.plateFontTest = nil
		Say("plate font test " .. why .. (extra and (": " .. extra) or ""))
		local run = test.run
		C_Timer.After(why == "done" and 25 or 10, function() ns.PadTestBoxHide(run) end)
	end
	-- Setup: where we are and what the game has.
	local inInstance, instanceType = IsInInstance()
	local objects = {}
	for _, objectName in ipairs(OBJECTS) do
		local object = _G[objectName]
		objects[#objects + 1] = objectName .. "=" .. (type(object) == "table" and object.GetFont and FontOf(object) or "missing")
	end
	Say(("start: client %s, in instance %s (%s), in group %s, in combat %s, CineMode %s, nameplateShowFriends %s, "
		.. "nameplateShowAll %s"):format(ns.isRetail and "retail" or "forever", tostring(inInstance), tostring(instanceType),
		tostring(IsInGroup()), tostring(InCombatLockdown()), tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
		tostring(GetCVar("nameplateShowFriends")), tostring(GetCVar("nameplateShowAll"))))
	Say("font objects: " .. table.concat(objects, "; "))
	-- (Friendly plates on for the run, if off and we may: a held set, so a
	-- set of ours holding them off meanwhile keeps your value, and a /reload
	-- mid-run puts yours back at the next login (savedCVars). A plain
	-- SetCVar looked like your own change: yours dropped, and the run's end
	-- wrote back the "0" it found. Audit 2026-11-23,
	-- Tools/audits/2026-11-23-platefont-friendly-plates.md.)
	if not InCombatLockdown() and GetCVar("nameplateShowFriends") == "0" then
		ns.plateFontCVars = ns.plateFontCVars or ns.CVarSet("Plate font test: friendly plates",
			"/cine debug platefont's run", { secure = true, values = { nameplateShowFriends = "1" } })
		ns.ApplyCVarSet(ns.plateFontCVars, true)
		Say("switched friendly nameplates on for the test")
	end
	local started, at = GetTime(), 0
	local results = {}
	local function Tick()
		local elapsed, from = GetTime() - started, 0
		local index
		for i, step in ipairs(STEPS) do
			if elapsed < from + step.length then
				index = i
				break
			end
			from = from + step.length
		end
		if not index then
			-- Verdicts: locked plates there to look at, and the control.
			local before, during = results[1], results[2]
			local lockedSeen = math.max(before and before.locked or 0, during and during.locked or 0)
			local followed, readable = 0, 0
			for name, font in pairs(before and before.fonts or {}) do
				local now = during and during.fonts[name]
				if now then
					readable = readable + 1
					if now ~= font and now:find("MORPHEUS", 1, true) then followed = followed + 1 end
				end
			end
			local control = readable == 0 and "no open plate to check against"
				or ("%d of %d open plates' names took the font"):format(followed, readable)
			Say(("verdict: locked plates seen %d; control: %s"):format(lockedSeen, control))
			test.Finish("done")
			local ask = lockedSeen > 0 and "Did your GROUP's names turn into BIG FANCY letters in step 2? Tell me yes or no."
				or "No locked plates were found: be in a dungeon with your group's nameplates showing (out of CineMode)."
			-- (Putting the fonts back loses the size the game gave each plate's
			-- name on retail (15 back as 9, seen 2026-11-12): /reload gives it back.)
			ns.PadTestBox("Test done. " .. ask, control .. "  Then /reload (names may be smaller till then), "
				.. "and say \"check log\".", 1, 0.82, 0)
			return
		end
		local step = STEPS[index]
		if index ~= at then
			at = index
			Swap(step.swap and true or false)
			Say(step.say)
		end
		local into = elapsed - from
		-- (Read the plates once a step, a second in: the swap has landed by then.)
		if into >= 1 and not results[index] then
			local locked, open = Plates(("step %d"):format(index))
			local fonts = {}
			for _, each in ipairs(open) do fonts[each.name] = FontOf(each.name) end
			results[index] = { locked = locked, fonts = fonts }
		end
		ns.PadTestBox(step.say, ("%d sec left"):format(math.ceil(step.length - into)),
			step.swap and 0.3 or 0.8, step.swap and 1 or 0.8, step.swap and 0.3 or 0.8)
	end
	test.ticker = C_Timer.NewTicker(0.1, function()
		local ok, err = pcall(Tick)
		if not ok then
			test.Finish("error", tostring(err))
			pcall(ns.PadTestBox, "Test stopped by an error", "say \"check log\"", 1, 0.35, 0.35)
		end
	end)
end

-- The page's preview (Options.lua's Heal Vision page; the user, 2026-12-11:
-- "helps people understand it better", the mock approved that day): a raid of
-- made-up members whose health drifts, each faded by the page's settings as
-- the frames above are (ns.HealVisionCurveAt, the same curve points, and Rule's
-- order: target, offline, dead, far, tanks at 100%, then health); on the
-- Nameplates tab a few friendly plates (UpdatePlate's: the dead's hidden, your
-- target's shown, the mouse changes nothing). Pointing at a row of the page
-- outlines who it covers; pointing at a member tries Mouseover. Cost: one OnUpdate, only while the page shows (a hidden frame
-- gets none), ten times a second: 15 bars and alphas, ~30 IsMouseOver checks,
-- nothing made; the settings read and the texts written twice a second, a
-- text only when it changed.
do
local L = ns.L
local TICK, READ_EVERY = 0.1, 0.5
local NONE = {}
local FILL = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"
-- (Lore names, as the Raid Style preview's: the user's pick 2026-12-08.)
local MEMBERS = {
	{ "Varian", "WARRIOR", "tank" }, { "Uther", "PALADIN", "healer", "you" },
	{ "Jaina", "MAGE", "dps", "target" }, { "Valeera", "ROGUE", "dps" }, { "Sylvanas", "HUNTER", "dps" },
	{ "Darion", "DEATHKNIGHT", "tank", "debuff" }, { "Malfurion", "DRUID", "healer" }, { "Thrall", "SHAMAN", "dps" },
	{ "Gul'dan", "WARLOCK", "dps" }, { "Chen", "MONK", "dps" },
	{ "Misha", "HUNTER", "pet" }, { "Rexxar", "HUNTER", "dps", "dead" }, { "Khadgar", "MAGE", "dps", "far" },
	{ "Tyrande", "PRIEST", "healer", "offline" }, { "Garona", "ROGUE", "dps" },
}
local START = { 0.92, 0.62, 1, 0.86, 0.74, 0.97, 0.9, 0.55, 1, 0.88, 0.3, 0, 0.8, 0.7, 0.95 }
local PLATES = {
	{ "Uther", "PALADIN", "group" }, { "Jaina", "MAGE", "group", "target" }, { "Valeera", "ROGUE", "group" },
	{ "Tyrande", "PRIEST", "others" }, { "Khadgar", "MAGE", "others" }, { "Misha", "HUNTER", "pets" },
	{ "Rexxar", "HUNTER", "group", "dead" },
}
local PLATE_START = { 0.6, 0.85, 1, 0.45, 0.95, 0.3, 0 }
-- Each kind's two settings (the page's rows), frames' then plates'.
local KEYS = {
	tank = { "healVisionTankBelow", "healVisionTankAlpha" },
	healer = { "healVisionHealerBelow", "healVisionHealerAlpha" },
	dps = { "healVisionShowBelow", "healVisionMinAlpha" },
	pet = { "healVisionPetBelow", "healVisionPetAlpha" },
	group = { "healVisionPlateGroupBelow", "healVisionPlateGroupAlpha" },
	others = { "healVisionPlateOthersBelow", "healVisionPlateOthersAlpha" },
	pets = { "healVisionPlatePetBelow", "healVisionPlatePetAlpha" },
}
local READ = { "healVisionTankBelow", "healVisionTankAlpha", "healVisionHealerBelow", "healVisionHealerAlpha",
	"healVisionShowBelow", "healVisionMinAlpha", "healVisionPetBelow", "healVisionPetAlpha", "healVisionFadeRange",
	"healVisionTargetAlpha", "healVisionMouseoverAlpha", "healVisionDeadAlpha", "healVisionOfflineAlpha",
	"healVisionFarAlpha", "healVisionYou", "healVisionCritical", "healVisionCriticalBelow", "healVisionCountHeals",
	"healVisionReadyCheck", "healVisionKeepAuras" }
local PLATE_READ = { "healVisionPlateGroupBelow", "healVisionPlateGroupAlpha", "healVisionPlateOthersBelow",
	"healVisionPlateOthersAlpha", "healVisionPlatePetBelow", "healVisionPlatePetAlpha", "healVisionPlatesShow", "healVisionNameFill", "healVisionFadeRange" }

local function ClassColor(class)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
	if class == "DEATHKNIGHT" then return 0.77, 0.12, 0.23 end -- (Forever has neither class, nor their colors)
	if class == "MONK" then return 0, 1, 0.6 end
	return 0, 0.8, 0
end
local function Text(parent, font, size)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	if size then
		local path, _, flags = text:GetFont()
		if path then text:SetFont(path, size, flags) end
	end
	text.searchSkip = true -- (the settings search goes by the page's own rows)
	return text
end
-- A gold outline round a frame, hidden: pointing at its row shows it.
local function Outline(frame)
	local list = {}
	for i, points in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
		{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = frame:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(1, 0.82, 0, 1)
		edge:SetPoint(points[1], frame, points[1], 0, 0)
		edge:SetPoint(points[2], frame, points[2], 0, 0)
		if i <= 2 then edge:SetHeight(2) else edge:SetWidth(2) end
		edge:Hide()
		list[i] = edge
	end
	return list
end

-- Whether another frame is on top of a row where the mouse is (an open
-- dropdown or look popup over it): IsMouseOver is the row's box only. The
-- frame under the mouse counts as on top when it isn't the row or in it and
-- is drawn above it (higher strata, or the same and a higher level).
-- Used by this preview's loop and by ns.MakeVisionPreview's (made here, at load,
-- not inside the second one: Heal Vision's page can be the first one opened).
-- Called only while the mouse is inside a watched row, ten times a second at
-- most: GetMouseFoci's one small table.
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function CoveredRow(row)
	local focus = ns.MouseFocus()
	if not focus or not focus.GetFrameStrata then return false end
	local f = focus
	while f do
		if f == row then return false end
		f = f.GetParent and f:GetParent() or nil
	end
	local above, below = STRATA[focus:GetFrameStrata()] or 0, STRATA[row:GetFrameStrata()] or 0
	if above ~= below then return above > below end
	return focus:GetFrameLevel() > row:GetFrameLevel()
end
ns.VisionPreviewCoveredRow = CoveredRow

-- get(key, plates): the setting as the page shows it (the role picked: HealVisionPage.lua).
-- The picture (2026-12-25, one page): a raid at the game's own tile, 72 x 36, a
-- quarter bigger, five across; no words. A click on a member hurts them, the eye
-- stops and starts the health. A tile holds its face (faded as the settings say),
-- its glow and the outline of the row pointed at.
function ns.MakeHealVisionPreview(parent, width, get)
	local HEIGHT, TILE_W, TILE_H = 176, 90, 45
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, HEIGHT)
	preview.fixedHeight, preview.noAutoFit = HEIGHT, true -- (StylePages.lua: its width the page's, its height its own)
	local back = CreateFrame("Frame", nil, preview)
	back:SetAllPoints()
	back:SetFrameLevel(preview:GetFrameLevel())
	if ns.RoundBox then
		ns.RoundBox(back, { 0.085, 0.1, 0.115 }, { 1, 1, 1, 0.07 }, 14)
	else
		local flat = back:CreateTexture(nil, "BACKGROUND", nil, -8)
		flat:SetAllPoints()
		flat:SetColorTexture(0.085, 0.1, 0.115, 1)
	end
	preview.back = back
	local plates, paused, hover, mouseAt = false, false, nil, nil
	local forced -- (the test's: a row taken as pointed at, preview:ForcePoint)
	local set = {} -- key -> its value, read twice a second
	local watch = {} -- { frame, id, plates } rows of the page
	local health, plateHealth, coming = {}, {}, {} -- (coming: a heal on its way to a member)
	for i, value in ipairs(START) do health[i], coming[i] = value, 0 end
	for i, value in ipairs(PLATE_START) do plateHealth[i] = value end
	local looks, states = {}, {} -- (the last tick's: preview:Look(i))

	local function Stage()
		local stage = CreateFrame("Frame", nil, preview) -- (in the middle, however wide the preview is made)
		stage:SetSize(5 * TILE_W + 4 * 6, HEIGHT)
		stage:SetPoint("TOP")
		stage.zoomSkip = true
		return stage
	end
	local function Hurt(list, i)
		return function()
			if list[i] > 0 then list[i] = math.max(0.06, list[i] - 0.3) end
			preview:Refresh()
		end
	end
	local function Icon(tile, texture)
		local icon = tile:CreateTexture(nil, "OVERLAY", nil, 6)
		icon:SetSize(15, 15)
		icon:SetPoint("BOTTOMRIGHT", -4, 4)
		icon:SetTexture(texture)
		icon:SetAlpha(0)
		return icon
	end
	local function Bar(holder, r, g, b)
		local bar = CreateFrame("StatusBar", nil, holder)
		bar:SetPoint("TOPLEFT", 1, -1)
		bar:SetPoint("BOTTOMRIGHT", -1, 1)
		bar:SetStatusBarTexture(FILL)
		bar:SetMinMaxValues(0, 1)
		bar:SetStatusBarColor(r, g, b)
		return bar
	end
	local stage = Stage()
	local tiles = {}
	local TAGS = { you = L["You"], target = L["Target"], far = L["Far away"], dead = L["Dead"], offline = L["Offline"] }
	for i, member in ipairs(MEMBERS) do
		local row, col = math.floor((i - 1) / 5), (i - 1) % 5
		local gone = member[4] == "dead" or member[4] == "offline"
		local tile = CreateFrame("Button", nil, stage)
		tile:SetSize(TILE_W, TILE_H)
		tile:SetPoint("TOPLEFT", col * (TILE_W + 6), -14 - row * (TILE_H + 6))
		if not gone then tile:SetScript("OnClick", Hurt(health, i)) end
		local face = CreateFrame("Frame", nil, tile)
		face:SetAllPoints()
		local ground = face:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints()
		ground:SetColorTexture(0.08, 0.08, 0.08, 0.95)
		tile.heal = Bar(face, 0.18, 0.5, 0.28)
		if gone then tile.bar = Bar(face, 0.3, 0.3, 0.3) else tile.bar = Bar(face, ClassColor(member[2])) end
		tile.heal:SetFrameLevel(face:GetFrameLevel() + 1)
		tile.bar:SetFrameLevel(face:GetFrameLevel() + 2)
		tile.bar:SetValue(1)
		local name = Text(tile.bar, "GameFontHighlightSmall")
		name:SetPoint("TOPLEFT", 4, -3)
		name:SetText(member[1])
		local tag = TAGS[member[4]]
		if tag then
			local text = Text(tile.bar, "GameFontNormalSmall", 9)
			text:SetPoint("BOTTOMLEFT", 4, 4)
			text:SetText(tag)
		end
		local top = CreateFrame("Frame", nil, tile) -- (over the glow: the outline and icons)
		top:SetAllPoints()
		top:SetFrameLevel(tile:GetFrameLevel() + 12)
		if member[4] == "debuff" then tile.debuff = Icon(top, "Interface\\RaidFrame\\Raid-Icon-DebuffMagic") end
		if not gone then tile.ready = Icon(top, "Interface\\RaidFrame\\ReadyCheck-Ready") end
		tile.face, tile.edges = face, Outline(top)
		tiles[i] = tile
	end

	local plateStage = Stage() -- (the Nameplates page's)
	plateStage:Hide()
	local plateFrames = {}
	for i, member in ipairs(PLATES) do
		local row, col = math.floor((i - 1) / 4), (i - 1) % 4
		local plate = CreateFrame("Button", nil, plateStage)
		plate:SetSize(102, 34)
		plate:SetPoint("TOPLEFT", (row == 0 and 12 or 70) + col * 116, -38 - row * 62)
		if member[4] ~= "dead" then plate:SetScript("OnClick", Hurt(plateHealth, i)) end
		local face = CreateFrame("Frame", nil, plate)
		face:SetAllPoints()
		local r, g, b = ClassColor(member[2])
		plate.name = Text(face, "GameFontNormal")
		plate.name:SetText(member[1])
		plate.nameW = math.max(1, tonumber(plate.name:GetStringWidth()) or 50)
		plate.name:SetPoint("TOPLEFT", (102 - plate.nameW) / 2, -2) -- (from its left: the lit name lies exactly on it)
		plate.name:SetTextColor(0.5, 0.5, 0.5)
		-- (Names drain with health: the name again in its color, cut at its health.)
		local cut = CreateFrame("Frame", nil, face)
		cut:SetPoint("TOPLEFT", plate.name, "TOPLEFT", 0, 1)
		cut:SetPoint("BOTTOM", plate.name, "BOTTOM", 0, -1)
		if cut.SetClipsChildren then cut:SetClipsChildren(true) end
		local lit = Text(cut, "GameFontNormal")
		lit:SetPoint("TOPLEFT", plate.name, "TOPLEFT")
		lit:SetText(member[1])
		lit:SetTextColor(r, g, b)
		plate.cut = cut
		local bar = Bar(face, r, g, b)
		bar:ClearAllPoints()
		bar:SetSize(102, 8)
		bar:SetPoint("TOP", face, "TOP", 0, -20)
		local ground = bar:CreateTexture(nil, "BACKGROUND")
		ground:SetAllPoints()
		ground:SetColorTexture(0, 0, 0, 0.8)
		plate.face, plate.bar, plate.edges = face, bar, Outline(plate)
		plateFrames[i] = plate
	end

	-- The eye: stops and starts the health.
	local pause = CreateFrame("Button", nil, preview)
	pause:SetSize(26, 26)
	pause:SetPoint("TOPRIGHT", -8, -8)
	pause:SetFrameLevel(preview:GetFrameLevel() + 30)
	pause.zoomSkip = true
	local eye = pause:CreateTexture(nil, "ARTWORK")
	eye:SetAllPoints()
	if not (eye.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ns.DEMO_EYE and ns.DEMO_EYE.atlas or "")
		and pcall(eye.SetAtlas, eye, ns.DEMO_EYE.atlas)) then
		eye:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
	end
	pause:SetScript("OnClick", function() preview:Pause(not paused) end)
	pause:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Stops or starts the health moving."], 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	pause:SetScript("OnLeave", function() GameTooltip:Hide() end)
	preview.pauseButton = pause

	local function Num(key, default)
		local value = tonumber(set[key])
		if value == nil then return default end
		return value
	end
	local function Read()
		for _, key in ipairs(plates and PLATE_READ or READ) do
			local value = get(key, plates)
			if value == nil then value = ns.DEFAULTS[key] end
			set[key] = value
		end
	end
	local function Range() return math.max(0, math.min(Num("healVisionFadeRange", 0), 1)) end
	-- A member's alpha and state ("shown", "fading" or "hidden"), Rule's order.
	local function Look(member, h, mouse, heal)
		local tag, kind = member[4], member[3]
		local most = mouse and Num("healVisionMouseoverAlpha", 0) or 0
		local target = Num("healVisionTargetAlpha", 1)
		if tag == "target" and target >= 1 or tag == "you" and set.healVisionYou then return 1, "shown" end
		local gone = (tag == "offline" and "healVisionOfflineAlpha") or (tag == "dead" and "healVisionDeadAlpha")
			or (tag == "far" and Num("healVisionFarAlpha", 1) < 1 and "healVisionFarAlpha")
		if gone then
			local alpha = math.max(Num(gone, 0), most)
			return alpha, alpha >= 1 and "shown" or "hidden"
		end
		local below = Num(KEYS[kind][1], 0.95)
		if kind == "tank" and below >= 1 then return 1, "shown" end
		local floor = Num(KEYS[kind][2], 0)
		if tag == "target" then floor = math.max(floor, target) end
		floor = math.max(0, math.min(math.max(floor, most), 1))
		if set.healVisionCountHeals and heal > 0 and below > 0 and below < 1 and h + heal > below then return floor, "hidden" end
		local alpha = ns.HealVisionCurveAt(h, below, Range(), floor)
		return alpha, (alpha >= 0.999 and "shown") or (alpha <= floor + 0.001 and "hidden") or "fading"
	end
	local function PlateLook(member, h)
		if member[4] == "dead" then return 0, "hidden" end
		if member[4] == "target" then return 1, "shown" end
		local floor = math.max(0, math.min(Num(KEYS[member[3]][2], 0), 1))
		local alpha = ns.HealVisionCurveAt(h, Num(KEYS[member[3]][1], 0.5), Range(), floor)
		return alpha, (alpha >= 0.999 and "shown") or (alpha <= floor + 0.001 and "hidden") or "fading"
	end
	-- Whether a member's shown by their health (not the dead, offline or far).
	local function Plain(member)
		local tag = member[4]
		return tag ~= "dead" and tag ~= "offline" and tag ~= "far"
	end
	-- Whether the row pointed at covers this member.
	local function Covers(member, i)
		if not hover then return false end
		if hover == member[4] then return true end
		if hover == "mouse" then return i == mouseAt end
		if hover == "fade" or hover == "ready" then return Plain(member) end
		return hover == member[3] and Plain(member)
	end

	local function Paint()
		if plates then
			local names, drain = set.healVisionPlatesShow == "names", set.healVisionNameFill
			for i, plate in ipairs(plateFrames) do
				local alpha, state = PlateLook(PLATES[i], plateHealth[i])
				looks[i], states[i] = alpha, state
				plate.bar:SetValue(plateHealth[i])
				plate.bar:SetShown(not names)
				plate.cut:SetWidth(math.max(0.01, plate.nameW * (drain and plateHealth[i] or 1) + 1))
				plate.face:SetAlpha(alpha)
				local on = Covers(PLATES[i], i)
				for _, edge in ipairs(plate.edges) do edge:SetShown(on) end
			end
		else
			local line = Num("healVisionCriticalBelow", 0.35)
			for i, tile in ipairs(tiles) do
				local member = MEMBERS[i]
				local alpha, state = Look(member, health[i], i == mouseAt, coming[i])
				looks[i], states[i] = alpha, state
				if Plain(member) or member[4] == "far" then
					tile.bar:SetValue(health[i])
					tile.heal:SetValue(math.min(1, health[i] + coming[i]))
				end
				tile.face:SetAlpha(alpha)
				local glowing = set.healVisionCritical and Plain(member) and health[i] < line or false
				if glowing and not tile.glow and ns.MakeCriticalGlow then tile.glow = ns.MakeCriticalGlow(tile) end
				if tile.glow then tile.glow:SetShown(glowing) end
				local ready = hover == "ready"
				if tile.ready then tile.ready:SetAlpha(ready and (set.healVisionReadyCheck == false and alpha or 1) or 0) end
				if tile.debuff then tile.debuff:SetAlpha(ready and 0 or set.healVisionKeepAuras and 1 or alpha) end
				local on = Covers(member, i)
				for _, edge in ipairs(tile.edges) do edge:SetShown(on) end
			end
		end
		if preview.OnPaint then preview.OnPaint() end
	end
	-- Health drifting: a little back each tick, now and then a hit (tanks more often), and a heal cast on some.
	local function Drift()
		local list, who = plates and plateHealth or health, plates and PLATES or MEMBERS
		for i, value in ipairs(list) do
			local member = who[i]
			if member[4] ~= "dead" and member[4] ~= "offline" then
				value = value + 0.002
				if math.random() < (member[3] == "tank" and 0.02 or 0.008) then
					value = value - 0.08 - math.random() * 0.22
				end
				if not plates then
					if coming[i] > 0 then
						if math.random() < 0.06 then value, coming[i] = value + coming[i], 0 end
					elseif value < 0.75 and math.random() < 0.02 then
						coming[i] = 0.25
					end
				end
				list[i] = math.max(0.06, math.min(1, value))
			end
		end
	end
	local sinceTick, sinceRead = 0, READ_EVERY
	-- (ns.SetOnUpdate: a bad setting's error caught and reported, the loop
	-- stopped if it repeats, not thrown every tick while the page is open.)
	ns.SetOnUpdate(preview, function(_, elapsed)
		sinceTick, sinceRead = sinceTick + elapsed, sinceRead + elapsed
		if sinceTick < TICK then return end
		sinceTick = 0
		-- What's pointed at: a row of the page, then a member.
		hover = forced
		for _, each in ipairs(forced and NONE or watch) do
			if each[3] == plates and each[1]:IsVisible() and each[1]:IsMouseOver()
				and not ns.VisionPreviewCoveredRow(each[1]) then hover = each[2] break end
		end
		mouseAt = nil
		if not plates then
			for i, tile in ipairs(tiles) do
				if tile:IsMouseOver() and not ns.VisionPreviewCoveredRow(tile) then mouseAt = i break end
			end
		end
		if sinceRead >= READ_EVERY then
			sinceRead = 0
			Read()
		end
		if not paused then Drift() end
		Paint()
	end)

	-- The page's own: a row that, pointed at, outlines who it covers.
	function preview:Watch(frame, id, onPlates)
		watch[#watch + 1] = { frame, id, onPlates and true or false }
	end
	-- Frames (false) or the Nameplates page's plates (true).
	function preview:SetMode(onPlates)
		plates = onPlates and true or false
		stage:SetShown(not plates)
		plateStage:SetShown(plates)
		self:Refresh()
	end
	function preview:Refresh()
		Read()
		Paint()
	end
	function preview:Pause(on)
		paused = on and true or false
		eye:SetAlpha(paused and 0.4 or 1)
	end
	-- (The members a health bar of the page stands for, as dots on it.)
	function preview:Kind(kind)
		local list = {}
		for i, member in ipairs((kind == "group" or kind == "others" or kind == "pets") and PLATES or MEMBERS) do
			if member[3] == kind and Plain(member) then list[#list + 1] = i end
		end
		return list
	end
	function preview:Health(i, onPlates) return (onPlates and plateHealth or health)[i] end
	function preview:OnPlates() return plates end
	-- (The test's: Dev/HealAurasTest.lua's hvpreview.)
	function preview:SetHealth(i, value) if plates then plateHealth[i] = value else health[i] = value end end
	function preview:SetComing(i, value) coming[i] = value end
	function preview:Look(i) return looks[i], states[i] end
	function preview:Pointed() return hover, mouseAt end
	function preview:ForcePoint(id) forced = id end
	-- (The page row watched for an id, the first on the page showing.)
	function preview:WatchedRow(id)
		for _, each in ipairs(watch) do
			if each[2] == id and each[3] == plates then return each[1] end
		end
	end
	function preview:Tile(i) return plates and plateFrames[i] or tiles[i] end
	function preview:Members() return plates and PLATES or MEMBERS end
	return preview
end
end

-- Every other Vision page's preview, on the same frame as Heal Vision's above
-- (the user, 2026-12-11: a live "what it does" preview on Vitals, Roll, Quest,
-- Range, Emote, Damage and Duel Vision's main tabs too): a stage on the left
-- where the made-up scene plays, the words on the right, a status line and the
-- buttons (Pause first) under them. Each Vision's own file draws the scene:
--   spec.width, spec.height   its size (its height fixed: StylePages.lua)
--   spec.textLeft             where the words start (the stage is left of it)
--   spec.keys                 the settings read (get(key), else ns.DEFAULTS)
--   spec.Step(p, dt)          moves the scene on (not while paused)
--   spec.Paint(p)             draws it from p.set, each tick
--   spec.Explain(p, hover)    the words: for the row pointed at (hover), else
--                             what the Vision does
--   spec.OnRead(p), spec.OnMode(p, mode)   optional
--   spec.buttons              { { text, tip, onClick(p) }, ... } left of Pause
-- p:Watch(row, id, mode): a page row that, pointed at, sets p.hover = id (only
-- while p.mode == mode, when it has one). Cost: one OnUpdate while the page
-- shows (a hidden frame gets none), ten times a second: the rows' IsMouseOver
-- and the scene's Paint; the settings read and the words checked twice a
-- second (and when what's pointed at changes), a text set only when it
-- changed. Nothing made per tick here: each Vision's Paint must keep to that.
do
local L = ns.L
local TICK, READ_EVERY = 0.1, 0.5
local NONE = {}

-- A font string the settings search skips (it goes by the page's own rows).
function ns.VisionPreviewText(parent, font, size, layer)
	local text = parent:CreateFontString(nil, layer or "OVERLAY", font or "GameFontHighlightSmall")
	if size then
		local path, _, flags = text:GetFont()
		if path then text:SetFont(path, size, flags) end
	end
	text.searchSkip = true
	return text
end
-- A gold outline round a frame, hidden: ns.VisionPreviewLight(list, on) shows it.
function ns.VisionPreviewOutline(frame, r, g, b)
	local list = {}
	for i, points in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
		{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local edge = frame:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(r or 1, g or 0.82, b or 0, 1)
		edge:SetPoint(points[1], frame, points[1], 0, 0)
		edge:SetPoint(points[2], frame, points[2], 0, 0)
		if i <= 2 then edge:SetHeight(2) else edge:SetWidth(2) end
		edge:Hide()
		list[i] = edge
	end
	return list
end
function ns.VisionPreviewLight(list, on)
	on = on and true or false
	if list.on == on then return end
	list.on = on
	for i = 1, 4 do list[i]:SetShown(on) end
end
-- A unit standing on a preview's stage: its round portrait (an icon's art,
-- or "player": your own), a ring in its reaction color (r, g, b), its shadow
-- on the ground under it. size: the portrait's. (Made once, as the page is
-- built: nothing set again after.)
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- (a round mask every client has)
function ns.VisionPreviewUnit(parent, art, size, r, g, b)
	local unit = CreateFrame("Frame", nil, parent)
	unit:SetSize(size, size)
	local shadow = unit:CreateTexture(nil, "BACKGROUND")
	shadow:SetTexture(ROUND)
	shadow:SetVertexColor(0, 0, 0, 0.6)
	shadow:SetSize(size * 1.4, size * 0.4)
	shadow:SetPoint("CENTER", unit, "BOTTOM", 0, -2)
	local ring = unit:CreateTexture(nil, "BORDER")
	ring:SetTexture(ROUND)
	ring:SetAllPoints()
	ring:SetVertexColor(r or 1, g or 1, b or 1, 1)
	local face = unit:CreateTexture(nil, "ARTWORK")
	face:SetPoint("TOPLEFT", unit, "TOPLEFT", 2, -2)
	face:SetPoint("BOTTOMRIGHT", unit, "BOTTOMRIGHT", -2, 2)
	function unit:Face()
		if art == "player" then
			pcall(SetPortraitTexture, face, "player")
		else
			face:SetTexture(art)
			face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end
	unit:Face()
	if unit.CreateMaskTexture then
		local mask = unit:CreateMaskTexture()
		mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(face)
		face:AddMaskTexture(mask)
	end
	unit.face, unit.ring, unit.shadow = face, ring, shadow
	return unit
end

function ns.MakeVisionPreview(parent, get, spec)
	local width, height = spec.width or 560, spec.height or 220
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, height)
	preview.fixedHeight, preview.noAutoFit = height, true -- (StylePages.lua: its width the page's, its height its own)
	local back = preview:CreateTexture(nil, "BACKGROUND", nil, -8)
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.06, 0.055, 0.92)
	preview.back = back
	local stage = CreateFrame("Frame", nil, preview)
	stage:SetAllPoints(preview) -- (named: Mend sets it again the same way)
	stage.zoomSkip = true
	preview.stage = stage
	preview.set = {} -- key -> the setting, read twice a second
	preview.paused, preview.hover, preview.mode = false, nil, nil
	local forced -- (the test's: a row taken as pointed at, preview:ForcePoint)
	local watch = {} -- { frame, id, mode } rows of the page

	local textLeft = spec.textLeft or math.floor(width * 0.62)
	local say = ns.VisionPreviewText(preview, "GameFontHighlight")
	say:SetPoint("TOPLEFT", preview, "TOPLEFT", textLeft, -14)
	-- (Clear of the pop-out button in the top right corner: Heal Vision's run qfb85.)
	say:SetPoint("RIGHT", preview, "RIGHT", -36, 0)
	say:SetJustifyH("LEFT")
	say:SetJustifyV("TOP")
	if say.SetWordWrap then say:SetWordWrap(true) end
	local status = ns.VisionPreviewText(preview, "GameFontNormalSmall")
	status:SetPoint("BOTTOMLEFT", preview, "BOTTOMLEFT", textLeft, 38)
	status:SetPoint("RIGHT", preview, "RIGHT", -10, 0)
	status:SetJustifyH("LEFT")
	preview.say, preview.status = say, status

	local function Button(text, tip, onClick)
		local button = CreateFrame("Button", nil, preview, "UIPanelButtonTemplate")
		button:SetSize(96, 22)
		button:SetText(text)
		button.zoomSkip = true
		button:SetScript("OnClick", function() onClick(preview) end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return button
	end
	local pause = Button(L["Pause"], L["Stops or starts the preview moving."], function(self) self:Pause(not self.paused) end)
	pause:SetPoint("BOTTOMRIGHT", preview, "BOTTOMRIGHT", -10, 10)
	preview.pauseButton, preview.buttons = pause, {}
	local last = pause
	for i, each in ipairs(spec.buttons or NONE) do
		local button = Button(each[1], each[2], each[3])
		button:SetPoint("RIGHT", last, "LEFT", -6, 0)
		preview.buttons[i], last = button, button
	end

	local set = preview.set
	function preview:Num(key, default)
		local value = tonumber(set[key])
		if value == nil then return default end
		return value
	end
	-- (true unless the setting is false or nil: a tick's state)
	function preview:On(key) return set[key] and true or false end
	-- (A stage part shown, with its points, but no spot on screen: its points
	-- set again, counted. Runs q682c/qcab2 had Emote's card so, q737f Range's
	-- whole scene, each after another came up fine; why is not known. Read
	-- twice a second: a GetLeft a part, its list kept till the count changes.)
	-- (Run qfe9a: parts on the preview came back so, parts on the stage did not
	-- (Roll's, Duel's): the stage itself had lost its spot. It first.)
	local parts, partCount = NONE, -1
	local function Mend()
		if preview:GetLeft() and not stage:GetLeft() then
			stage:ClearAllPoints()
			stage:SetAllPoints(preview)
			preview.stageFixes = (preview.stageFixes or 0) + 1
			preview.stageFixedOk = stage:GetLeft() ~= nil
		end
		local count = stage:GetNumChildren()
		if count ~= partCount then partCount, parts = count, { stage:GetChildren() } end
		for i = 1, #parts do
			local part = parts[i]
			local n = ns.NumPoints(part)
			if n > 0 and part:IsShown() and not part:GetLeft() then
				local points = {}
				for j = 1, n do points[j] = { part:GetPoint(j) } end
				part:ClearAllPoints()
				for j = 1, n do
					local each = points[j]
					part:SetPoint(each[1], each[2] or stage, each[3], each[4], each[5])
				end
				preview.rectFixes = (preview.rectFixes or 0) + 1
				preview.rectFixedOk = part:GetLeft() ~= nil
			end
		end
	end
	local function Read()
		Mend()
		for _, key in ipairs(spec.keys or NONE) do
			local value = get(key, preview.mode)
			if value == nil then value = ns.DEFAULTS[key] end
			set[key] = value
		end
		if spec.OnRead then spec.OnRead(preview) end
	end
	local function Say()
		local words = spec.Explain(preview, preview.hover) or ""
		if say:GetText() ~= words then say:SetText(words) end
	end
	-- (A status line set only when it changed.)
	function preview:SetStatus(text)
		if self.statusText ~= text then
			self.statusText = text
			status:SetText(text)
		end
	end

	-- (Whether another frame is on top of a row where the mouse is: made above, at
	-- load, with the Heal plates preview, which uses it too.)
	local CoveredRow = ns.VisionPreviewCoveredRow

	local sinceTick, sinceRead = 0, READ_EVERY
	local function Tick(_, elapsed)
		sinceTick, sinceRead = sinceTick + elapsed, sinceRead + elapsed
		if sinceTick < TICK then return end
		local dt = sinceTick
		sinceTick = 0
		local was = preview.hover
		local hover = forced
		local mode = preview.mode
		for _, each in ipairs(forced and NONE or watch) do
			if (each[3] == nil or each[3] == mode) and each[1]:IsVisible() and each[1]:IsMouseOver()
				and not CoveredRow(each[1]) then
				hover = each[2]
				break
			end
		end
		preview.hover = hover
		if sinceRead >= READ_EVERY then
			sinceRead = 0
			Read()
			Say()
		elseif hover ~= was then
			Say()
		end
		if not preview.paused and spec.Step then spec.Step(preview, dt) end
		spec.Paint(preview)
	end
	preview:SetScript("OnUpdate", Tick)

	-- The page's own: a row that, pointed at, lights what it covers.
	function preview:Watch(frame, id, onMode)
		if frame then watch[#watch + 1] = { frame, id, onMode } end
	end
	-- A tab's mode (the rows watched and what the scene shows go by it).
	function preview:SetMode(onMode)
		self.mode = onMode
		if spec.OnMode then spec.OnMode(self, onMode) end
		self:Refresh()
	end
	function preview:Refresh()
		-- (Style's backdrop when it's loaded, the dark panel or the world scene; else ours.)
		if ns.StyleScene then ns.StyleScene(self, 0.4, 0.85) end
		back:SetShown(not ns.StyleScene)
		Read()
		Say()
		spec.Paint(self)
	end
	-- (The test's: Dev/HealAurasTest.lua's vispreview.)
	function preview:Pause(on)
		self.paused = on and true or false
		pause:SetText(self.paused and L["Play"] or L["Pause"])
	end
	function preview:ForcePoint(id)
		forced = id
		self.hover = id
		Say()
		spec.Paint(self)
	end
	function preview:Pointed() return self.hover end
	-- (The page row watched for an id, the first for the mode showing.)
	function preview:WatchedRow(id)
		for _, each in ipairs(watch) do
			if each[2] == id and (each[3] == nil or each[3] == self.mode) then return each[1] end
		end
	end
	-- (Every page row watched for an id, the mode showing: the test's, made per call.)
	function preview:WatchedRows(id)
		local list = {}
		for _, each in ipairs(watch) do
			if each[2] == id and (each[3] == nil or each[3] == self.mode) then list[#list + 1] = each[1] end
		end
		return list
	end
	function preview:Step(dt) if spec.Step then spec.Step(self, dt) end end
	return preview
end

-- On its page: a Style page's preview when Style's loaded (pops out, its
-- backdrop, held under the path bar as you scroll), else it just sits there.
-- Gives what the page's rows hang under (its spot on the page once pinned).
function ns.AttachVisionPreview(preview, title)
	if ns.StylePopout then
		ns.StylePopout(preview, nil, title)
		-- (Its OnShow hooks start the pinning: made while the page shows, it
		-- was already shown, so they never ran. Heal Vision's run qfb85.)
		if preview:IsShown() then
			preview:Hide()
			preview:Show()
		end
	end
	return preview.stackSpot or preview
end

-- For /cine debug vispreview (Dev/HealAurasTest.lua): id -> { preview, page
-- (the name ns.OpenOptions takes), Main (picks the tab the preview is for) }.
-- Each preview hides with its page's off card up (the page off): held at the
-- page's top as you scroll, it sat over the card (Damage Vision's, run qb077).
-- Its own Gated if it has one (Damage: the game's Damage Meter too), else the
-- card's own rule (ns.PageOffCardWanted). One hook for them all, as the page
-- switches paint (a click, a Refresh): ~8 entries, no garbage. Checkup
-- 2026-12-11, card Tools/audits/2026-12-11-vision-preview-gate.md.
ns.visionPreviews = ns.visionPreviews or {}
local function PreviewGated(entry)
	if entry.Gated then return entry.Gated() end
	return entry.page and ns.PageOffCardWanted and ns.PageOffCardWanted(entry.page) and true or nil
end
local function FollowGates()
	for _, entry in pairs(ns.visionPreviews) do
		if entry.preview then entry.preview:SetShown(not PreviewGated(entry)) end
	end
end
local gateHooked
function ns.RegisterVisionPreview(id, entry)
	ns.visionPreviews[id] = entry
	if not gateHooked and ns.PaintPageSwitches then
		gateHooked = true
		hooksecurefunc(ns, "PaintPageSwitches", FollowGates)
	end
	if entry.preview then entry.preview:SetShown(not PreviewGated(entry)) end
end
end
end) -- (ns.Module "visions")

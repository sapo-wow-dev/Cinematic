-- Cinematic: the Nameplates page's Plate parts grid. In CineMode each part of
-- the game's nameplates (health bar, name, cast bar, auras...) shows as its
-- row says, fading like the plates themselves. Outside CineMode, or with the
-- page's master switch off, the parts are left to the game.
local ADDON_NAME, ns = ...

-- Each part's frame on a plate's unit frame: the first of these it has, or
-- (all) every one of them, for parts drawn by several textures. The
-- containers (health and cast bars with their borders) go first. WoW
-- Forever's level is the PlayerLevelDiffFrame box (its LevelFrame stays hidden);
-- Classic Era has both too but shows LevelFrame, so each is faded.
-- A dotted field is one on a frame on the unit frame.
local PART_FRAMES = {
	Health = { "HealthBarsContainer", "healthBar" },
	Name = { "name" },
	CastBar = { "CastBarsContainer", "castBar", "CastBar" },
	-- (Clients whose plates keep buffs and debuffs in one frame, BuffFrame,
	-- mostly show your debuffs there: it goes with Debuffs.)
	Buffs = { "AurasFrame.BuffListFrame" },
	Debuffs = { "AurasFrame.DebuffListFrame", "AurasFrame.CrowdControlListFrame", all = true,
		fallback = { "BuffFrame" } },
	-- (Crowd control shown or hidden apart from Debuffs: styleOver_platePartCrowd, ApplyPlate.)
	DebuffsAlone = { "AurasFrame.DebuffListFrame", fallback = { "BuffFrame" } },
	Crowd = { "AurasFrame.CrowdControlListFrame" },
	-- (On the plates that are up. Over the rest, the Names grid's Raid marker
	-- row keeps one of Effects' own.)
	RaidMarker = { "RaidTargetFrame" },
	Classification = { "ClassificationFrame", "classificationIndicator", all = true },
	Level = { "PlayerLevelDiffFrame", "LevelFrame", "levelText", all = true },
	Threat = { "aggroHighlight", "aggroHighlightBase", "aggroHighlightAdditive", "aggroFlash", all = true },
	-- (Forever's is the health bar's gold border, on your target.)
	Highlight = { "selectionHighlight", "healthBar.selectedBorder", all = true },
	Widgets = { "WidgetContainer" },
}

-- How far each part shows, 0 to 1, faded at the UI's fade speeds.
local levels = {}
-- Kinds with parts of their own (the Nameplates page's kind rows, opened,
-- Use custom parts ticked: plateOwnParts<kind>): levels[kind][part] as
-- levels', and each plate's kind (ns.PlateKindOf) as it's first asked.
local kindParts = { levels = {}, kinds = {}, overKeys = {} }
for _, part in ipairs(ns.PLATE_PARTS or {}) do kindParts.overKeys[part] = "styleOver_platePart" .. part end
-- A part's level on a plate of a kind with values of its own (Nameplates > Style, a part's type
-- picker; PlateTypes.lua): hidden or shown on that kind alone, the name at its own opacity.
function kindParts.TypeLevel(kind, part, level)
	local over = kindParts.oversOn and ns.PlateTypeOwn(kind, kindParts.overKeys[part]) or nil
	if over == "hide" then return 0 end
	if over == "show" then level = 1 end
	if part == "Name" then
		local all = ns.PlateNameAlpha()
		local alpha = tonumber((ns.PlateTypeOwn(kind, "plateNameAlpha"))) or (over == "show" and all) or nil
		if alpha then level = math.min(1, (over == "show" and 1 or all > 0 and level / all or level) * alpha) end
	end
	return level
end
-- Crowd control's own Shown on a plate ("hide" / "show"; nil: it goes with Debuffs).
function kindParts.CrowdOver(kind)
	local own = kind and kindParts.oversOn and ns.PlateTypeOwn(kind, "styleOver_platePartCrowd") or nil
	return own or kindParts.crowd or nil
end

-- A plate held up only for its name (see ns.SetPlateBody): how much of its
-- alpha the rest of it gets ([plate] = 0 to 1, nil for all of it), and the
-- name ([plate] = 0 to 1, nil for none of its own). And one held up for a
-- quest mark alone (Quest Vision's ! only): the mark's ([plate] = 0 to 1).
local bodyShare, nameShare, markShare = {}, {}, {}
-- [plate] = how much of a name shown alone its own text gets (nil: all): less
-- with the Service NPCs row showing titles alone (PlateGuild's line stays).
local textShare = {}

local function Usable(frame)
	return type(frame) == "table" and frame.SetAlpha and ns.Reachable(frame)
end

-- (Each path split once, kept: a gmatch per call made an iterator and its
-- strings every time, most of the keeper's 197 KB a second with plates up
-- on the replay bench, 2026-12-02. A path's parts: paths[field].)
local Field
do
	local paths = {}
	function Field(unitFrame, field)
		local path = paths[field]
		if not path then
			path = {}
			for name in field:gmatch("[^.]+") do path[#path + 1] = name end
			paths[field] = path
		end
		local value = unitFrame
		for i = 1, #path do
			if type(value) ~= "table" then
				return nil
			end
			value = value[path[i]]
		end
		return value
	end
end

-- Calls fn(frame, ...) for each of a part's frames on a unit frame (or its
-- fallback's, when it has none of them).
local function EachPartFrame(unitFrame, part, fn, ...)
	local fields = PART_FRAMES[part]
	local found = false
	for _, field in ipairs(fields) do
		local frame = Field(unitFrame, field)
		if Usable(frame) then
			found = true
			fn(frame, ...)
			if not fields.all then
				return
			end
		end
	end
	if not found and fields.fallback then
		for _, field in ipairs(fields.fallback) do
			local frame = Field(unitFrame, field)
			if Usable(frame) then
				fn(frame, ...)
				return
			end
		end
	end
end

-- A part's frames on a unit frame, as a list (Heal Vision's plates fade the
-- layers inside them: HealVisionFrames.lua).
function ns.PlatePartFrames(unitFrame, part)
	local list = {}
	if PART_FRAMES[part] then
		EachPartFrame(unitFrame, part, function(frame) list[#list + 1] = frame end)
	end
	return list
end

-- The parts faded: [part frame] = our alpha. The game sets a few of these
-- parts' alpha itself, so those are put back to ours every frame (polled:
-- [part frame] = true): the threat glows (their fade animations), and the cast
-- bar where a client has no CastBarsContainer (the game fades the bar inside
-- it, not the container; read in the Forever source, 2026-11-23). The rest are
-- only checked every SWEEP seconds, in case: all ~17 parts of 15 plates every
-- frame were 0.134 ms a frame (Tools/perf/ledger.md 2026-11-23).
-- (The file's main chunk is at Lua's 200 locals: the keeper's own are in a
-- do block.)
local held, polled = {}, {}
local keeper = ns.TimedFrame("Plates/PlateParts.lua")
keeper:Hide()
-- (For Tools/offline/platekeeper.lua.)
-- (heldOn: [part frame] = the unit frame it was faded on, Fade's 4th
-- argument; the sweep lets go parts whose unit frame isn't on a plate now.)
ns.platePartsKept = { held = held, polled = polled, keeper = keeper, heldOn = {} }
-- The threat glows on WoW Forever: polled only while the game fades them.
-- Its source (Blizzard_NamePlates.xml, NamePlateUnitFrameMixin:UpdateAggroHighlight,
-- CompactUnitFrame_UpdateAggroFlash) sets a glow's alpha only by three
-- animations: the highlight's fade in or out (2 s) and the flash (0.5 s),
-- each started from CompactUnitFrame_UpdateAggroHighlight or _UpdateAggroFlash.
-- So a glow is polled from either of those (hooked) for GLOW_WINDOW, and from
-- its first hold while one of them plays; the rest of the time only the 0.5 s
-- sweep looks. Before (fa84ae5b), every frame while any glow was held: 0.011
-- ms a frame (q8ac9, 4 glows), 29% of frames walking a city street (replay).
-- polled[frame] = "glow" for those, true for a part polled every frame (other
-- clients, the cast bar where there's no container, ns.perfOld.glowPoll).
-- (pollAlways: the true ones, so Sync needn't walk polled. glowUntil: [unit
-- frame] = till when its glows are polled; glowLatest: the last of those.)
ns.platePartsKept.pollAlways = {}
ns.platePartsKept.glowUntil = setmetatable({}, { __mode = "k" })
ns.platePartsKept.glowLatest = 0
-- (The longest animation, 2 s, and a margin for the frame it ends on.)
ns.platePartsKept.GLOW_WINDOW = 2.3
ns.platePartsKept.glowWindowed = not ns.isRetail and not ns.isClassicEra
	and type(_G.CompactUnitFrame_UpdateAggroHighlight) == "function"
	and type(_G.CompactUnitFrame_UpdateAggroFlash) == "function"
do
local pollAlways = ns.platePartsKept.pollAlways
local SWEEP = 0.5
-- (The whole walk, every plate's every part's fields, only every FULL_WALK
-- seconds as a backstop (a part's frame swapped on its unit frame, a part
-- faded with no unit frame named): ~0.86 ms a sweep at 40 plates, /perf
-- 2026-12-03. Between, each held part's unit frame looked up among the plates.)
local FULL_WALK = 10
ns.platePartsKept.FULL_WALK = FULL_WALK
local sweepAt, fullAt = 0, 0
local onPlate = {}
local function PutBack(frame, wanted)
	-- (A secret alpha can't be compared: set ours again.)
	local alpha = frame:GetAlpha()
	if (issecretvalue and issecretvalue(alpha)) or alpha ~= wanted then
		frame:SetAlpha(wanted)
		return true
	end
end
-- A held part no shown plate has (its plate gone, or the part's frame changed)
-- let go, as a plate's removal does (LetGo): the in-game gating test's run 7
-- found 54 parts held at 0 on plates no longer up, the keeper running on for
-- them with every switch off, and a pooled plate coming back with them hidden.
-- (Every part is faded through EachPartFrame on a plate: so one not found there
-- now is no plate's.) Audit 2026-11-25.
-- (One table and one function for every sweep: a closure per part per plate
-- and a fresh table each 0.5 s before, 2026-12-02.)
local up = {}
local function MarkUp(frame) up[frame] = true end
local function LetGoOrphans(now)
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return end
	local fade, heldOn = ns.platePartsKept.Fade, ns.platePartsKept.heldOn
	now = now or GetTime()
	-- (ns.perfOld.keeper: the whole walk every sweep, as before, for the bench.)
	local full = now >= fullAt or (ns.perfOld and ns.perfOld.keeper)
	if not full then
		for _, plate in ipairs(plates) do
			local unitFrame = plate.UnitFrame
			if unitFrame then onPlate[unitFrame] = true end
		end
		for frame in pairs(held) do
			local unitFrame = heldOn[frame]
			if unitFrame == nil then
				full = true -- (no unit frame named: the whole walk finds it)
			elseif not onPlate[unitFrame] then
				fade(frame, 1)
				ns.ProfileCount("plate parts: let go, no plate")
				-- (Whose: your own plate's, a unit frame with no unit (a pooled
				-- one), or another plate GetNamePlates didn't list. The in-game
				-- idle check reads these.)
				if ns.profiling then
					local personal = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
					ns.ProfileCount(personal and personal.UnitFrame == unitFrame and "plate parts: let go, your own plate's"
						or unitFrame.unit == nil and "plate parts: let go, a unit frame with no unit"
						or "plate parts: let go, a plate not listed")
				end
			end
		end
		wipe(onPlate)
		if not full then return end
	end
	fullAt = now + FULL_WALK
	if ns.profiling then ns.ProfileCount("plate parts: the whole walk") end
	wipe(up)
	for _, plate in ipairs(plates) do
		local unitFrame = plate.UnitFrame
		if unitFrame then
			for part in pairs(PART_FRAMES) do
				EachPartFrame(unitFrame, part, MarkUp)
			end
		end
	end
	for frame in pairs(held) do
		if not up[frame] then
			fade(frame, 1)
			ns.ProfileCount("plate parts: let go, no plate")
		end
	end
	wipe(up) -- (no plate's frames kept between sweeps)
end
ns.platePartsKept.LetGoOrphans = LetGoOrphans -- (Tools/offline/platekeeper.lua)
-- (Profiling: the sweep's and the poll's time apart, and how many parts
-- each goes over and puts back: /cine debug perf 12 in a city, 2026-12-02.)
local function Sweep(now)
	local started = ns.profiling and debugprofilestop()
	LetGoOrphans(now)
	for frame, wanted in pairs(held) do
		if started then ns.ProfileCount("plate parts: held, by the sweep") end
		if PutBack(frame, wanted) and not polled[frame] then
			ns.ProfileCount("plate parts: put back by the sweep")
		end
	end
	if started then ns.ProfileAdd("plate parts: the sweep", debugprofilestop() - started) end
end
-- (Gives whether any part was due: none, the loop sleeps till a glow's
-- window opens.)
local glowUntil, heldOn = ns.platePartsKept.glowUntil, ns.platePartsKept.heldOn
local function Poll()
	local started = ns.profiling and debugprofilestop()
	local now, due = GetTime(), false
	for frame, kind in pairs(polled) do
		if kind == true or (glowUntil[heldOn[frame] or false] or 0) > now then
			due = true
			if PutBack(frame, held[frame]) and started then ns.ProfileCount("plate parts: put back by the poll") end
			if started then ns.ProfileCount("plate parts: polled") end
		end
	end
	if started then ns.ProfileAdd("plate parts: the poll", debugprofilestop() - started) end
	return due
end
-- The old keeper (ns.perfOld.keeperTimer, and the offline tests' clock): one
-- update loop doing both, every frame while any part is held.
function ns.platePartsKept.Tick(self)
	local now = GetTime()
	if now >= sweepAt then
		sweepAt = now + SWEEP
		Sweep(now)
	else
		Poll()
	end
	if not next(held) then
		self:Hide()
	end
end
-- Now (2026-12-06): the sweep on a game timer, every SWEEP seconds while any
-- part is held (asleep in between, no frame counting time); the update loop
-- only while a part is polled (a threat glow, a cast bar the game fades
-- itself). Run q265b (Forever, 9 plates, CineMode off): 18 parts held, all a
-- plate look's hidden level, none polled, the keeper every frame for them,
-- 0.005 ms a frame for nothing; CineMode on, 42 held, 8 polled.
local function OldWay() return ns.perfOld and ns.perfOld.keeperTimer end
local sweeper = CreateFrame("Frame")
ns.platePartsKept.sweeper = sweeper
-- (The sweep gate's last answer: asked again only when what's held says
-- otherwise. ApplyPlate calls Sync for every plate each plates pass.)
local sweepOn = false
local function SweepWanted()
	sweepOn = next(held) ~= nil and not OldWay()
	return sweepOn
end
-- Keeper and sweep on or off as what's held now asks (after an apply, a let
-- go, a sweep).
function ns.platePartsKept.Sync()
	if (next(held) ~= nil and not OldWay()) ~= sweepOn and ns.WakeFeatureLoop then ns.WakeFeatureLoop(sweeper) end
	if next(held) and (next(pollAlways) or (next(polled) and GetTime() < ns.platePartsKept.glowLatest) or OldWay()) then
		keeper:Show()
	else
		keeper:Hide()
	end
end
-- A unit frame's glows polled for the next GLOW_WINDOW (the game started, or
-- may have started, a fade on them).
local function OpenGlow(unitFrame)
	local kept = ns.platePartsKept
	local untilAt = GetTime() + kept.GLOW_WINDOW
	glowUntil[unitFrame] = untilAt
	if untilAt > kept.glowLatest then kept.glowLatest = untilAt end
	if next(held) then keeper:Show() end
end
ns.platePartsKept.OpenGlow = OpenGlow
-- (Run for every compact unit frame, raid frames too: two field reads and a
-- lookup unless a glow of that frame is held. Opened only with a fade playing
-- after the call: the game calls both from CompactUnitFrame_UpdateAll too, each
-- plate added or refreshed, so every call opening one kept the loop on every
-- frame among 40 plates in Stormwind (q3a80, 100% of frames). counts: for the
-- perf step, calls and windows opened.)
ns.platePartsKept.glowCounts = { calls = 0, opened = 0 }
local function GlowStarted(frame)
	if type(frame) ~= "table" then return end
	local base, flash = frame.aggroHighlightBase, frame.aggroFlash
	if (base and polled[base] == "glow") or (flash and polled[flash] == "glow") then
		local counts = ns.platePartsKept.glowCounts
		counts.calls = counts.calls + 1
		if ns.perfOld and ns.perfOld.glowAnyCall or ns.platePartsKept.GlowFading(frame) then
			counts.opened = counts.opened + 1
			OpenGlow(frame)
		end
	end
end
ns.platePartsKept.GlowStarted = GlowStarted
if ns.platePartsKept.glowWindowed then
	hooksecurefunc("CompactUnitFrame_UpdateAggroHighlight", GlowStarted)
	hooksecurefunc("CompactUnitFrame_UpdateAggroFlash", GlowStarted)
end
-- A glow first held while the game is fading it: its window opened.
local GLOW_ANIMS = { "AggroHighlightFadeInAnim", "AggroHighlightFadeOutAnim", "LoseAggroAnim" }
function ns.platePartsKept.GlowFading(unitFrame)
	for i = 1, #GLOW_ANIMS do
		local anim = unitFrame[GLOW_ANIMS[i]]
		if type(anim) == "table" and anim.IsPlaying and anim:IsPlaying() then return true end
	end
	return false
end
function ns.platePartsKept.SweepNow()
	Sweep(GetTime())
	ns.platePartsKept.Sync()
end
function ns.platePartsKept.PollTick(self)
	if OldWay() then return ns.platePartsKept.Tick(self) end
	if not Poll() then self:Hide() end
end
if ns.FeatureLoop then
	ns.FeatureLoop(sweeper, ns.Profiled("Plate parts sweep", function() ns.platePartsKept.SweepNow() end), SweepWanted,
		SWEEP)
end
end
ns.SetOnUpdate(keeper, ns.Profiled("Plate parts keeper", ns.platePartsKept.PollTick))

-- Every part held now, and where (/cine debug gating's probe: the keeper ran on
-- with every switch off, held parts unexplained offline). Gives the count and
-- up to 12 "name want= now= at=<unit>:<part> | no plate". Audit 2026-11-25.
function ns.platePartsKept.Describe()
	local where = {}
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		local unitFrame = plate.UnitFrame
		if unitFrame then
			for part in pairs(PART_FRAMES) do
				EachPartFrame(unitFrame, part, function(frame)
					where[frame] = tostring(unitFrame.unit or plate.namePlateUnitToken or "?") .. ":" .. part
				end)
			end
		end
	end
	local lines, count = {}, 0
	for frame, wanted in pairs(held) do
		count = count + 1
		if count <= 12 then
			local name = frame.GetDebugName and frame:GetDebugName() or tostring(frame)
			local alpha = frame:GetAlpha()
			if issecretvalue and issecretvalue(alpha) then alpha = "secret" end
			lines[#lines + 1] = ("%s want=%s now=%s at=%s%s"):format(tostring(name), tostring(wanted), tostring(alpha),
				where[frame] or "no plate", polled[frame] and " polled" or "")
		end
	end
	return count, table.concat(lines, "; ")
end

-- WoW Forever's personal resource bars are a plate too: theirs are left alone.
local function PersonalPlate()
	return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("player")
end

-- The game's own alpha for a part, from before it was first held: some aren't
-- at full (Classic Era's target highlight, a faint white over the bar, went
-- solid white when let go at 1). [part frame] = alpha.
local own = {}
ns.platePartsKept.own = own -- (Support/BlackthornesFarmer.lua)

-- (unitFrame: the one it's a part of, for the keeper's sweep; nil: found by
-- its whole walk, every FULL_WALK seconds.)
local function Fade(frame, alpha, poll, unitFrame)
	local kept = ns.platePartsKept
	if alpha < 1 then
		local first = not held[frame]
		if first then
			local base = frame:GetAlpha()
			own[frame] = type(base) == "number" and not (issecretvalue and issecretvalue(base)) and base or 1
		end
		held[frame] = alpha * own[frame]
		polled[frame] = poll or nil
		kept.pollAlways[frame] = poll == true or nil
		kept.heldOn[frame] = unitFrame
		frame:SetAlpha(held[frame])
		-- (A glow first held mid-fade: polled till that fade is done.)
		if first and poll == "glow" and unitFrame and kept.GlowFading(unitFrame) then kept.OpenGlow(unitFrame) end
	elseif held[frame] then
		held[frame], polled[frame] = nil, nil -- (let go: back to the game's own, then the game's again)
		kept.pollAlways[frame] = nil
		kept.heldOn[frame] = nil
		local base = own[frame] or 1
		frame:SetAlpha(base)
		own[frame] = nil
		-- Total RP 3 keeps the name's color, alpha too, each time the game sets
		-- it, and puts it back whenever its plate data changes: kept while we had
		-- the name faded, that brought names back see-through or gone, at random
		-- as plates were reused. Its kept alpha is put back to the game's own.
		local trp = rawget(frame, "TRP3_originalColor")
		if type(trp) == "table" then
			trp.a = base
		end
	end
end

ns.platePartsKept.Fade = Fade

-- Whether a part's frames are put back every frame (see polled): true, or
-- "glow" for only while the game fades it (ns.platePartsKept.glowWindowed;
-- ns.perfOld.glowPoll: every frame, as before).
function ns.platePartsKept.Polled(unitFrame, part)
	if part == "Threat" then
		return ns.platePartsKept.glowWindowed and not (ns.perfOld and (ns.perfOld.glowPoll or ns.perfOld.keeperTimer))
			and "glow" or true
	end
	return part == "CastBar" and not Usable(unitFrame.CastBarsContainer)
end

-- A plate gone: its parts let go (back to the game's own alpha), so the keeper
-- no longer checks a pooled plate nobody sees. A new unit on it is faded again
-- at once (NAME_PLATE_UNIT_ADDED's ApplyPlate).
-- (Held asked first, the frame's reach only for a held one: EachPartFrame
-- asked IsForbidden and InCombatLockdown of every part's every field, ~18 of
-- each a removal, ~390 game calls a second walking a city street (replay
-- bench, 2026-12-06). Every held field let go, not just a part's first: a
-- held one a plate gone has is no plate's. ns.perfOld.letGo: as before.)
do
local function LetGoHeld(frame)
	if held[frame] then Fade(frame, 1) end
end
local function LetGoFields(unitFrame, fields)
	if not fields then return end
	for i = 1, #fields do
		local frame = Field(unitFrame, fields[i])
		if frame ~= nil and held[frame] and Usable(frame) then Fade(frame, 1) end
	end
end
function ns.platePartsKept.LetGo(unitFrame)
	if ns.perfOld and ns.perfOld.letGo then
		for _, part in ipairs(ns.PLATE_PARTS) do
			EachPartFrame(unitFrame, part, LetGoHeld)
		end
		return
	end
	if type(unitFrame) ~= "table" then return end
	for _, part in ipairs(ns.PLATE_PARTS) do
		local fields = PART_FRAMES[part]
		if fields then
			LetGoFields(unitFrame, fields)
			LetGoFields(unitFrame, fields.fallback)
		end
	end
end
end

-- A plate showing its name alone has it centred over where the health bar
-- was (retail's sits at the bar's left end): its own justification is put
-- back once the rest of the plate shows. [name text] = the game's justification.
local centred = {}

local function CentreName(unitFrame, on)
	local name = unitFrame.name
	if not (Usable(name) and name.SetJustifyH and name.GetJustifyH) then
		return
	end
	if on then
		if not centred[name] then
			centred[name] = name:GetJustifyH() or "LEFT"
		end
		if name:GetJustifyH() ~= "CENTER" then
			name:SetJustifyH("CENTER")
		end
	elseif centred[name] then
		name:SetJustifyH(centred[name])
		centred[name] = nil
	end
end
-- A gone plate's text let go of (its removal, below): hidden, its plate
-- forgotten (kept, the plate's next removal found this frame again, another
-- plate's by then: release review), and with the plate's unit frame given
-- back already (had nil), its parts let go here.
function ns.platePartsKept.TextGone(unitFrame, text, had)
	ns.HidePlateOwnName(unitFrame)
	text.size, text.px, text.plate = nil, nil, nil
	if not had and Usable(unitFrame) then
		CentreName(unitFrame, false)
		ns.platePartsKept.LetGo(unitFrame)
	end
end
-- (Whether a name is centered here now: Layout's name alignment leaves it so. PlateLayout.lua.)
function ns.PlateNameCentred(name) return centred[name] ~= nil end

-- Names on plates showing just the name are drawn by a text of our own (with
-- the Nameplates page's tick), the game's name faded to nothing behind it:
-- the game keeps setting its own name's colour, font and place (and on WoW
-- Forever won't even say where it is), ours it leaves alone. Ours sits on the
-- game's name, moved up or down as the Name Style page says, coloured as the
-- game colours names over heads: red hostile, yellow neutral, green friendly,
-- friendly players blue, white or in the class colours their plates give
-- them (plateNameFriends). WoW Forever's colours and names can be secret: they
-- go straight from the game to our text. [unit frame] = our text.
local texts = {}
-- [plate] = the unit frame whose text was last drawn for it (text.plate):
-- a plate's removal finds it here, not by a walk of every text. (Its claim
-- checked there: text.plate still that plate.)
ns.plateTextOf = setmetatable({}, { __mode = "k" })

-- Marked plates' colors (the Target Indicator page's Also color column: see
-- TintTarget, below), [unit frame] = how far it's in (level, the rows'),
-- and each part's color ({ r, g, b }, nil for the game's: name, bar, border).
local tints = {}

-- A color blended into a part's (name, bar or border), as far as it's in.
local function Blend(r, g, b, tint, part)
	-- (A part's own level first: Default's colors go by their Show in row's, the
	-- rows' parts by the marks'. 2026-11-26.)
	local colour = tint[part]
	local level = colour.level or tint.level
	return r + (colour[1] - r) * level, g + (colour[2] - g) * level, b + (colour[3] - b) * level
end

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end

local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Known(value) and value and true or false
end

-- A name style setting (the Name Style page's, see Core's DEFAULTS).
local function Style(key)
	local value = ns.db and ns.db[key]
	if value == nil then
		return ns.DEFAULTS[key]
	end
	return value
end

-- A Name Style setting as a name's row has it (row -> All names -> the
-- game's: NameRowLook.lua). row nil: All names'.
-- (The value alone, in parentheses: its second value, where it's from, went
-- into tonumber() as a number base and errored on every name, 2026-11-14.)
local function NameStyle(row, setting)
	return (ns.NameLookValue(row, setting))
end

-- Whether a unit's name takes a colour of ours: true for the game's colour
-- for it over heads, a friendly player's colour of our own ("blue",
-- "white", "custom"), or false for the plate's own (class colours). An enemy player's:
-- false where its row has them in class colours.
local function TintUnit(unit, row)
	local okGuid, guid = pcall(UnitGUID, unit)
	if okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-") then
		local mode = NameStyle(row, "Colour")
		if mode == "class" or mode == "game" then return false end
		if Ask(UnitCanAttack, "player", unit) then
			return NameStyle(row, "Enemies") ~= "class"
		end
		local friends = NameStyle(row, "Friends")
		return friends ~= "class" and friends
	end
	-- A friendly player's pet or minion: its owner's colour (the row's
	-- Friends). The game's colour for it, UnitSelectionColor, is a pure dark
	-- blue (0, 0, 1) that barely shows over a dark street (the user,
	-- 2026-12-07, /cine debug petname run q0509: "GreenTony"). Class colours:
	-- the game's, as before (a pet's class isn't its owner's).
	if Ask(UnitPlayerControlled, unit) and not Ask(UnitCanAttack, "player", unit) then
		local friends = NameStyle(row, "Friends")
		if friends ~= "class" and friends then return friends end
	end
	return true
end

-- Color by "The game's" (Colour = "game"): a friendly player's name takes its
-- class color while the game's own Use Class Color for Names is on, and the
-- game's own name color while it's off; every other name as "The plate's".
-- The setting read once, kept, and read again when its CVAR_UPDATE says it
-- changed (then the plates' names drawn again). Not a local: the main chunk
-- is at Lua's 200.
do
	local CVAR = "nameplateUseClassColorForFriendlyPlayerUnitNames"
	local on -- nil: not read yet
	function ns.GameClassNames()
		if on == nil then
			local ok, value = pcall(GetCVar, CVAR)
			on = ok and value == "1" or false
		end
		return on
	end
	-- Whether this unit's name goes by its class under "The game's": every
	-- unit but a friendly player, which follows the game's setting.
	function ns.GameNamesClass(unit)
		if Ask(UnitIsPlayer, unit) and Ask(UnitCanAttack, "player", unit) == false then
			return ns.GameClassNames()
		end
		return true
	end
	local watch = ns.TimedFrame("Plates/PlateParts.lua")
	watch:RegisterEvent("CVAR_UPDATE")
	watch:SetScript("OnEvent", function(_, _, name, value)
		if name ~= CVAR then return end
		local now = value == "1"
		if now == on then return end
		on = now
		if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			ns.DirtyPlateName(plate)
			ns.ApplyPlateNow(plate)
		end
	end)
end

-- Friendly players' colours of our own. Blue as the game's names over their
-- heads (read off a screenshot: the game's colour for them on plates is a
-- far darker pure blue); green, its own, while they're PvP flagged, as
-- there too.
-- (ally: the game's own light blue for recent allies' names, its
-- RECENT_ALLY_FONT_COLOR, read 0.325, 0.788, 1 on Forever: probe q9349. The
-- Name Style page's Recent allies row, NameRowLook.lua. No local for it:
-- this file's main chunk is at Lua's 200.)
local FRIEND_COLOURS = { blue = { 0.4, 0.4, 1 }, white = { 1, 1, 1 }, ally = { 0.325, 0.788, 1 } }
if type(_G.RECENT_ALLY_FONT_COLOR) == "table" and _G.RECENT_ALLY_FONT_COLOR.r then
	FRIEND_COLOURS.ally = { _G.RECENT_ALLY_FONT_COLOR.r, _G.RECENT_ALLY_FONT_COLOR.g, _G.RECENT_ALLY_FONT_COLOR.b }
end
ns.PLATE_FRIEND_COLOURS = FRIEND_COLOURS -- (the Name Style page's preview)

-- (An NPC's reaction in a color of the row's own, where it has one: Hostile,
-- Neutral, Friendly. Gives whether it painted.)
local function PaintReaction(text, unit, row)
	local okReaction, reaction = pcall(UnitReaction, unit, "player")
	if not (okReaction and Known(reaction) and type(reaction) == "number") then return false end
	local setting = reaction <= 3 and "Hostile" or reaction == 4 and "Neutral" or "Friendly"
	if NameStyle(row, setting) ~= "custom" then return false end
	text:SetTextColor(ns.NameLookColor(row, setting))
	return true
end

-- A friendly player's name in the game's own color for them: UnitSelectionColor with the extended
-- colors, as the game draws the names over their heads (Cinematic off, shots 2026-12-22, run q9eb1):
-- 0.667, 0.667, 1 (a pale lavender) for a party member, 0.376, 0.376, 1 for another friendly player,
-- green while PvP flagged. Rule forever.unit.party-selection-type. Forever only (not read on retail or Classic Era) and
-- not a pet or minion (theirs is the dark 0, 0, 1 above). One GUID read and one color read, per draw.
function ns.PaintGameFriend(text, unit) -- (on ns: this file's main chunk is at Lua's 200 locals)
	if not ns.isForever or not UnitSelectionColor then return false end -- (the rule is Forever's: Classic Era's read untested, B130)
	local okGuid, guid = pcall(UnitGUID, unit)
	if not (okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-")) then return false end
	local ok, r, g, b = pcall(UnitSelectionColor, unit, true)
	if not (ok and Known(r) and Known(g) and Known(b) and type(r) == "number") then return false end
	text:SetTextColor(r, g, b)
	return true
end

-- Which color of its own a name theme gives an enemy player: Hostile, or Neutral for one you can attack who can't
-- attack you (PvP flagged while you aren't), as the game's own red and yellow. A Hostile color you picked goes for
-- both. One cheap read per name drawn. (On ns: this file's main chunk is at Lua's 200 locals.)
function ns.NameFoeColor(unit, row)
	local _, from = ns.NameLookValue(row, "Hostile")
	if from ~= "theme" then return "Hostile" end
	local ok, theirs = pcall(UnitCanAttack, unit, "player")
	return ok and Known(theirs) and not theirs and "Neutral" or "Hostile"
end

local function PaintName(text, unit, own, row)
	local colour = FRIEND_COLOURS[own or ""]
	-- (Custom: a friendly player's color of the row's own, or its name theme's.)
	if own == "custom" then
		text:SetTextColor(ns.NameLookColor(row, "Friends"))
	elseif own == "blue" and ns.PaintGameFriend(text, unit) then
		return
	elseif colour and not (own == "blue" and Ask(UnitIsPVP, unit)) then
		text:SetTextColor(colour[1], colour[2], colour[3])
	elseif not Ask(UnitIsPlayer, unit) and PaintReaction(text, unit, row) then
		return
	elseif not own and NameStyle(row, "Enemies") == "custom" and Ask(UnitIsPlayer, unit) then
		-- (An enemy player on a name theme that colors them: its own red or yellow. NameThemes.lua.)
		text:SetTextColor(ns.NameLookColor(row, ns.NameFoeColor(unit, row)))
	elseif UnitSelectionColor then
		pcall(function() text:SetTextColor(UnitSelectionColor(unit)) end)
	else
		local reaction = Ask(UnitReaction, unit, "player") and UnitReaction(unit, "player")
		local color = reaction and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
		if color then
			text:SetTextColor(color.r, color.g, color.b)
		end
	end
end

-- (Names' fonts, to SetNameFont. In a do block, its helpers out of the main
-- chunk: it's at Lua's 200 locals. Tools/local-room.py.)
local Outlined, SetNameFont
do
local OUTLINES = { [0] = "", "OUTLINE", "THICKOUTLINE" }

-- (Flag by flag: a font's own can come back spaced, "MONOCHROME, OUTLINE",
-- and SetFont won't take a blank one between commas.)
function Outlined(flags, outline)
	local kept = {}
	for flag in tostring(flags or ""):gmatch("[^,%s]+") do
		if flag ~= "OUTLINE" and flag ~= "THICKOUTLINE" then kept[#kept + 1] = flag end
	end
	if OUTLINES[outline] and OUTLINES[outline] ~= "" then
		kept[#kept + 1] = OUTLINES[outline]
	end
	return table.concat(kept, ",")
end
ns.OutlinedFlags = Outlined -- (the Name Style page's preview)

-- A font file holds one alphabet: a name set in the plate's file shows
-- Cyrillic (or Korean, Chinese) letters as boxes. So names get a font family
-- of our own, like the game's plate font: its font for each alphabet, at our
-- size and outline. (From the game's font object where it can say which font
-- each alphabet has; else the game's usual ones.) Kept by size and flags.
-- nil on clients without font families.
local ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }
local ALPHABET_FILES = { russian = "Fonts\\FRIZQT___CYR.TTF", korean = "Fonts\\2002.TTF",
	simplifiedchinese = "Fonts\\ARKai_T.ttf", traditionalchinese = "Fonts\\blei00d.TTF" }
local families, familyCount = {}, 0
-- Read back off a name, our own sized font isn't the game's: the user 2026-12-02, Name size 80% "after combat
-- it got smaller and then after a reset it stayed small" (each pass took the last one's 80% for the game's
-- size and sized it again). [our family] = true; [a name] = what was on it as we first sized it, { object,
-- file, size, flags, set = the size we put on }, kept while ours is on it. (Per name, not per family: names of
-- other sizes share one; run q328a read the game's object's own 9 for a name the game had at 17.5.)
-- (On ns, not locals: this file's main chunk is at Lua's 200 locals.)
ns.plateFamilyBase = setmetatable({}, { __mode = "k" })
ns.plateNameOwn = setmetatable({}, { __mode = "k" })
-- Whether what's on a name now is ours: one of our families, or the size we last set by hand.
function ns.PlateNameOursOn(name)
	local own = ns.plateNameOwn[name]
	if not own then return false end
	local object = name.GetFontObject and name:GetFontObject()
	if object and ns.plateFamilyBase[object] then return true end
	local _, size = name:GetFont()
	return own.set ~= nil and size ~= nil and math.abs(size - own.set) < 0.05
end
-- The game's own font for a plate's name: Nameplate Style's Look keeps what it found (PlateRowLook.lua's
-- ns.PlateNameBefore), else what was on it before ours, else what's on it.
function ns.PlateNameOwnFont(name)
	local before = ns.PlateNameBefore and ns.PlateNameBefore(name)
	if before and before.file and before.size then
		return before.object, before.file, before.size, before.flags
	end
	local own = ns.plateNameOwn[name]
	if own and ns.PlateNameOursOn(name) then return own.object, own.file, own.size, own.flags end
	local object = name.GetFontObject and name:GetFontObject()
	local file, size, flags = name:GetFont()
	return object, file, size, flags
end

-- object: the game's font object for the name (its other alphabets' fonts);
-- file, size: its roman font as it is; scale: times that size.
local function NameFamily(object, file, size, scale, flags)
	if not CreateFontFamily or not (file and size) then
		return nil
	end
	local key = tostring(object) .. "|" .. file .. "|" .. ("%.1f"):format(size * scale) .. "|" .. (flags or "")
	local family = families[key]
	if family == nil then
		local members = {}
		-- (Each alphabet's own height scaled as the roman one is: the object's
		-- roman height to size. Taken as it was, Russian drew at the object's
		-- own height whatever the size: GameFontNormalHuge's 20 for 14 and 34,
		-- /cine debug cyrillic run q28a9.)
		local okRoman, roman = pcall(function() return object:GetFontObjectForAlphabet("roman") end)
		local base = okRoman and roman or object
		local baseHeight = base and select(2, base:GetFont())
		local ratio = (baseHeight and baseHeight > 0) and size / baseHeight or 1
		for _, alphabet in ipairs(ALPHABETS) do
			local memberFile, memberSize = file, size
			if alphabet ~= "roman" then
				memberFile = ALPHABET_FILES[alphabet]
				local ok, member = pcall(function() return object:GetFontObjectForAlphabet(alphabet) end)
				local memberFont, height = nil, nil
				if ok and member then
					memberFont, height = member:GetFont()
				end
				if memberFont then
					memberFile, memberSize = memberFont, height and height * ratio or size
				end
			end
			members[#members + 1] = { alphabet = alphabet, file = memberFile, height = memberSize * scale,
				flags = flags or "" }
		end
		familyCount = familyCount + 1
		local ok, made = pcall(CreateFontFamily, "CinematicPlateName" .. familyCount, members)
		family = ok and made or false
		families[key] = family
		if family then ns.plateFamilyBase[family] = true end -- (ours: SetNameFont keeps each name's own under it)
	end
	return family or nil
end
ns.PlateNameFamily = NameFamily

-- Sets a text's font, every alphabet's letters drawn (a family where the
-- client has them), its words set again so they take it.
-- (Without families, a client whose letters aren't roman keeps the game's
-- file: ours would show its names as boxes.)
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
function SetNameFont(text, object, file, size, scale, flags)
	-- (What's on it as we first size it, kept while ours stays on: ns.PlateNameOwnFont.)
	if not ns.PlateNameOursOn(text) then
		local okO, nowObject = pcall(function() return text.GetFontObject and text:GetFontObject() end)
		local okF, nowFile, nowSize, nowFlags = pcall(text.GetFont, text)
		ns.plateNameOwn[text] = { object = okO and nowObject or nil, file = okF and nowFile or nil,
			size = okF and nowSize or nil, flags = okF and nowFlags or nil }
	end
	ns.plateNameOwn[text].set = size * scale
	local family = NameFamily(object, file, size, scale, flags)
	if family then
		text:SetFontObject(family)
		-- (A size set on the name itself wins over its object: once a name's own font was put back by size
		-- (PlateRowLook.lua's NameBack), our family left it at 17.5 for 80%, run q6bb8. Read back, set too.)
		local okF, _, nowSize = pcall(text.GetFont, text)
		-- (ns.perfOld.nameFont: not read back, as before c0d28d6: Dev/PerfTest.lua step 18 weighs it.)
		if not (okF and nowSize and math.abs(nowSize - size * scale) < 0.05) and not (ns.perfOld and ns.perfOld.nameFont) then
			-- (The size alone, as the game sizes its plate names, not SetFont(file):
			-- once a text has had a file, the family no longer draws its other
			-- alphabets, Russian as boxes (/cine debug cyrillic runs q6557, q010b:
			-- Card Vision's card).)
			if text.SetTextHeight then
				pcall(text.SetTextHeight, text, size * scale)
			else
				pcall(text.SetFont, text, file, size * scale, flags or "")
			end
		end
	else
		if not ROMAN and object and object.GetFont then
			local own = object:GetFont()
			if own then file = own end
		end
		pcall(text.SetFont, text, file, size * scale, flags)
	end
	-- (Cleared first: the same words set again don't pick the family's alphabet,
	-- /cine debug cyrillic run q6968. A secret name: set again as before.)
	local okWords, words = pcall(text.GetText, text)
	if okWords and words then
		if issecretvalue and issecretvalue(words) then
			pcall(text.SetText, text, words)
		else
			text:SetText("")
			text:SetText(words)
		end
	end
end
ns.SetPlateNameFont = SetNameFont
end

-- Further in, bigger: the game's names over heads are drawn in the world, so
-- they shrink with their distance from the camera. WoW Forever's plates
-- don't scale, so ours are sized by the camera's zoom plus a fixed guess at
-- the unit's distance from you (UNIT_YARDS), the size following the game's
-- own names, measured (/cine debug namescale, 2026-11-23, Tools/tests/name-
-- scale.md): one over (camera to unit + PAD yards), through the Name Style
-- page's two points (close and far, never past close). Every name the same
-- size at a zoom: walking never resizes one. (Sizing each by its own distance
-- was built and dropped the same day, the user: "if I have to see the text go
-- from font size to font size every second I will throw this out". The game
-- draws whole-pixel heights only, so each change pops; a crossfade of two
-- heights showed doubled.) Zooming changes the size a whole pixel at a time,
-- held past the half way so it doesn't flicker (UpdateLook). The height:
-- through the same points (nearly the same at any distance, run 3). Both
-- measured at UI scale REF_SCALE, kept the same on screen at any other (the
-- game's names don't follow the UI scale, plates do: run 3). Not on retail,
-- whose plates scale with distance themselves.
local FAR_USED = not ns.isRetail
local FAR_CHECK, FAR_SWAP = 0.25, 0.6 -- seconds
-- (8, the user 2026-11-23: at 16, the game's own size there, names felt "a
-- lot smaller than before": 0.48 at zoom 10 against 0.85 before; 8 gives ~0.69.)
local UNIT_YARDS = 8 -- the distance names are sized for: the game's own name that far off
-- (The page's two points, from the camera: close is the camera right in,
-- far about 34 yards out, so both can be reached.)
local FAR_YARDS = 50
local SIZE_STEP = 0.04 -- size changes in steps of 4% (text sized smoothly wobbles)
local bandOf = {} -- (unused: left from the old bands, no band is set)
-- The size's curve (yards; size close: SIZE_CLOSE from you, camera right in;
-- far: FAR_YARDS from the camera), the UI scale it was measured at, and the
-- pixel hold. (On ns: this file's main chunk is at Lua's cap of 200 locals.)
-- (FIXED_ZOOM: the camera distance a Fixed size is taken at. 4 since
-- 2026-11-24, size ~0.96: v2.1.27's names at a usual zoom of 5-7. It was 8,
-- 0.76, 10-30% smaller than v2.1.27's at those zooms: the user, "the default
-- too small".)
ns.PLATE_NAME_REACH = { PAD = 3.4, SIZE_CLOSE = 8, REF_SCALE = 0.64, PIXEL_HOLD = 0.35, FIXED_ZOOM = 4, FLOOR = 0.5, SIZE_HOLD = 0.3 }
local swaps = {} -- [plate] = when its name began fading out to come back at its other size (near.Turn)
local zoom = 0 -- the camera's distance from you, this frame

-- Out of sight, gone: the game's names over heads hide behind walls, a
-- plate shows through them. The game dims a plate whose unit is out of
-- sight (nameplateOccludedAlphaMult, the plate's own alpha: WoW Forever
-- does this much), so a name shown alone fades out while its plate is
-- dimmed, and back as its unit comes into sight. The game's names stay up
-- through short gaps the plate dims for (the edge of a stair, seen on
-- video), so a name showing only goes once its plate has stayed dimmed a
-- while (the Name Style page's Hide delay). That wait is for names already
-- up: a new plate's name starts hidden and shows once its plate is clear,
-- so units behind a wall as you walk up never show. The game's dimming
-- flickers (1.00 to 0.5 and back in under half a second, logged), so only
-- SIGHT_CLEAR of clear counts as clear. Full plates are left dimmed as the
-- game has them. [plate] = how far it shows (nil: all).
local sight = {}
-- (How much of a name shows past its distance and walls fade: PlateClicks.lua.)
function ns.PlateSightOf(plate) return sight[plate] or 1 end
local dimSince = {} -- [plate] = when its plate was first seen dimmed
local clearSince = {} -- [plate] = when its plate was last seen go clear
local SIGHT_CLEAR = 0.2 -- seconds (the fade itself: the page's Fade time)
-- Only within 28 yards (CheckInteractDistance 4, out of fights): further
-- out WoW Forever dims plates of units in plain view down the street to 0.40
-- (the names test, Stormwind 2026-11-15: 25 of 40, nearly all past 28
-- yards, while the game's own names over their heads showed). Hidden, they
-- had no name at all: a plate takes the game's away. Further out, and in
-- fights, a name stays up dimmed or not. [plate] = near, and when to ask again.
-- (On ns: this file's main chunk is near Lua's 200 locals.)
-- left: [guid] = when its plate went with its name showing. Its plate back
-- within RETURN seconds (the camera turned away and back, 2026-11-18: vendors'
-- titles blank ~0.5 s on each return) shows its name at once, no wait for
-- clear sight: it was in sight a moment ago. (Each a table here, not a local:
-- this file is near Lua's cap of locals.)
-- back: [plate] = true while its name showed at once that way (for
-- /cine debug npcnames).
-- service: [plate] = true while the Service NPCs row is what keeps its name.
-- Past 28 yards those alone fade while dimmed, to the Friendly NPCs tab's
-- "Far, behind walls" (nameServiceFarDim, 0 hides them): a knowing hack, the
-- far dim is often wrong (a vendor in plain view can lose its title too), but
-- titles showing through a whole building were worse (the user, 2026-11-23).
-- far: [plate] = true while faded that way (for /cine debug npcnames).
ns.plateSightNear = { is = {}, at = {}, left = {}, back = {}, service = {}, far = {}, RETURN = 1.5, pruneAt = 0 }
-- Far names (the Name Style page): past FAR_AT yards from the CAMERA a name is
-- a step smaller, ns.plates.FarStep (1: no step), about where the game's own
-- names, which shrink with that distance, get that small (retail run q5dc4,
-- 2026-12-25; the user: "a system more like the default game"). It fades out at
-- one size and in at the other, never sized in view (near.Turn). Till then a
-- step at 28 yards from YOU, in view, WoW Forever only.
-- The distance is read off the plate's own scale (near.FarLines, near.Far).
-- out: [plate] = true far, false near (nil: not known yet: taken at once);
-- outAt: [plate] = since when a change has been seen, applied after OUT_HOLD (a
-- unit walking on the line doesn't flip); turn: [plate] = the out it takes once
-- its name has faded out. Out of fights only: in a fight a name keeps its size.
-- (OUT_HOLD 1 till 2026-12-25: at a run that came 7 yards late; FAR_SLACK keeps it still now.)
ns.plateSightNear.out, ns.plateSightNear.outAt, ns.plateSightNear.OUT_HOLD = {}, {}, ns.isClassicEra and 1 or 0.5
ns.plateSightNear.turn = {}
-- (A new plate grows to its scale on retail, and passes far's on the way: a chest 12
-- yards off came up small, then faded to its size, q1ddc 2026-12-25. So a first reading
-- counts once two of them, SETTLE seconds apart, agree. seen: [plate] = the scale last
-- read; since: when first asked, its name kept hidden till then, SETTLE_MAX at most.
-- leftOut: [unit id] = out, for a plate back within RETURN.)
ns.plateSightNear.seen, ns.plateSightNear.since, ns.plateSightNear.leftOut = {}, {}, {}
ns.plateSightNear.SETTLE, ns.plateSightNear.SETTLE_MAX = 0.05, 0.8
ns.plateSightNear.FAR_AT, ns.plateSightNear.FAR_SLACK = 18, 2 -- yards, and as far either side to change it
-- The plate scales (the UI's taken out) FAR_AT is at, out and back, from the
-- game's settings now: a plate's scale falls evenly from MaxScale, MaxScaleDistance
-- yards from the camera, to MinScale, MinScaleDistance short of the farthest
-- (rules forever / retail.plate.scale-gives-camera-distance). Yours and another
-- addon's are read the same way. None (nil): plates held at one size, no distance.
-- Farthest: ~46 yards on Forever; retail nameplateMaxDistance and ~3 (62-64 at 60).
-- Cost: five settings read every FAR_CHECK, for all plates together.
function ns.plateSightNear.FarLines()
	local near = ns.plateSightNear
	near.farOut, near.farBack = nil, nil
	if not ns.PLATE_NAME_ON_EDGE then return end -- (Classic Era: by the 28 yard check, as before)
	local low, high = tonumber(GetCVar("nameplateMinScale")), tonumber(GetCVar("nameplateMaxScale"))
	near.oneSize = low and high and low >= 0.97 and high <= 1.001 or false
	if not (low and high) or high - low < 0.01 then return end
	local from = tonumber(GetCVar("nameplateMaxScaleDistance")) or 0
	local to = (ns.isRetail and (tonumber(GetCVar("nameplateMaxDistance")) or 60) + 3 or 46)
		- (tonumber(GetCVar("nameplateMinScaleDistance")) or 0)
	-- (All of the slack inside the part that falls, or the line can't be told.)
	if from > near.FAR_AT - near.FAR_SLACK or to < near.FAR_AT + near.FAR_SLACK then return end
	local per = (high - low) / (to - from)
	near.farLow, near.farHigh = low - 0.002, high + 0.002
	near.farOut = high - per * (near.FAR_AT + near.FAR_SLACK - from)
	near.farBack = high - per * (near.FAR_AT - near.FAR_SLACK - from)
	near.settle = per * 4 -- (4 yards: more than a camera or a run moves in SETTLE)
end
-- Whether a plate is far now: true, false, or nil when it can't be told (your
-- target's plate, which the game never shrinks; one still scaling in). was: its
-- answer so far, kept between the two lines. One scale read, no garbage.
function ns.plateSightNear.Far(plate, was, ui)
	local near = ns.plateSightNear
	if not near.farOut then return nil end
	local ok, scale = pcall(plate.GetScale, plate)
	if not (ok and Known(scale) and type(scale) == "number" and Known(ui) and ui > 0) then return nil end
	scale = scale / ui
	if scale < near.farLow or scale > near.farHigh then
		near.seen[plate] = nil
		return nil
	end
	if was == nil then
		local before = near.seen[plate]
		near.seen[plate] = scale
		if not before or math.abs(scale - before) > near.settle then return nil end
	end
	if scale < near.farOut then return true end
	if scale > near.farBack then return false end
	if was == nil then return scale < (near.farOut + near.farBack) / 2 end
	return was
end
ns.plateSightNear.FADES = { "nameplateMinAlpha", "nameplateMaxAlpha", "nameplateNotSelectedAlpha",
	"nameplateSelectedAlpha" }
-- A reading (out: far) for a plate at now: the first taken at
-- once, a change once it has held OUT_HOLD. True when a known one changed
-- (its name to size again). (Tools/offline/namescale.lua.)
function ns.plateSightNear.Decide(plate, out, now)
	local near = ns.plateSightNear
	local was = near.out[plate]
	if was == out then
		near.outAt[plate] = nil
		return false
	end
	if was == nil then
		near.out[plate], near.outAt[plate] = out, nil
		return false
	end
	near.outAt[plate] = near.outAt[plate] or now
	if now - near.outAt[plate] < near.OUT_HOLD then return false end
	near.out[plate], near.outAt[plate] = out, nil
	return true
end

-- How far down a plate's name fades while its plate is dimmed: 0 within 28
-- yards; past them only a Service NPCs name (out of fights), to its setting;
-- nil for none (shown dimmed or not). nearBy: plateSightNear.is[plate].
function ns.PlateSightFloor(nearBy, service, fighting, setting)
	if nearBy then return 0 end
	if not service or fighting then return nil end
	local value = tonumber(setting) or 0
	return math.min(1, math.max(0, value / 100))
end

-- A name's size (times the plate's) and height at the camera's distance
-- now, for a unit away yards from you (nil: UNIT_YARDS); retail's, as the
-- page says. smooth: the size as it is (eased in UpdateLook), else in steps.
-- what (nil in the game: only the Name Sizing dev page, Dev/NameSizingPage.lua):
-- inputs to try instead, { zoom, sizeBy, ui }. trace (nil in the game): a table
-- each stage writes its value into, for that page; read only, nothing is kept.
local function Look(away, smooth, what, trace)
	if not FAR_USED then
		return 1, Style("plateNameY") -- (the size: the row's, in DrawName)
	end
	-- (Size by Fixed, the Name Style page: one size, as at FIXED_ZOOM.)
	local sizeBy = what and what.sizeBy or Style("plateNameSizeBy")
	-- (Flat pixels: its size is worked out in Solve; here it takes Fixed's, and Fixed's Raise.)
	local cameraZoom = (sizeBy == "fixed" or sizeBy == "flat") and ns.PLATE_NAME_REACH.FIXED_ZOOM or (what and what.zoom or zoom)
	local camera = math.max(1, cameraZoom + (away or UNIT_YARDS)) + ns.PLATE_NAME_REACH.PAD
	local far = FAR_YARDS + ns.PLATE_NAME_REACH.PAD
	-- (No bigger or higher than the close point: with the camera pushed in by
	-- a wall, perspective past it grew names to the size cap, seen on video.)
	local t = math.min(1, (1 / camera - 1 / far) / (1 / (ns.PLATE_NAME_REACH.SIZE_CLOSE + ns.PLATE_NAME_REACH.PAD) - 1 / far))
	local size = Style("plateNameFarSize") + t * (Style("plateNameCloseSize") - Style("plateNameFarSize"))
	local closeY, farY = Style("plateNameCloseY"), Style("plateNameFarY")
	-- (WoW Forever: up from the plate's bottom edge, ns.PlacePlateName, so the settings to start
	-- with are 0 there and yours count by how far you moved them. No migration needed.)
	if ns.isForever then
		closeY, farY = closeY - ns.DEFAULTS.plateNameCloseY, farY - ns.DEFAULTS.plateNameFarY
	end
	local y = farY + t * (closeY - farY)
	if trace then
		trace.zoomUsed, trace.camera, trace.far, trace.t, trace.s0, trace.y0 = cameraZoom, camera, far, t, size, y
	end
	-- (The same on screen at any UI scale: see above.)
	local ui = what and what.ui or UIParent:GetEffectiveScale()
	if ns.plateNameNoUiFix or not (Known(ui) and ui > 0) then ui = ns.PLATE_NAME_REACH.REF_SCALE end
	size = size * ns.PLATE_NAME_REACH.REF_SCALE / ui
	y = y * ns.PLATE_NAME_REACH.REF_SCALE / ui
	if trace then trace.ui, trace.s1, trace.y1 = ui, size, y end
	-- (No smaller than half: a name at the old 0.2 floor was too small to
	-- read, the user's screenshot 2026-12-15. Zoomed far out, or a low
	-- Far size, now stops here.)
	-- (Corrected for the UI's scale too once a size control was moved: see Solve.)
	local floor = ns.PLATE_NAME_REACH.FLOOR
	if ui > ns.PLATE_NAME_REACH.REF_SCALE and Style("plateNameSizeFree") then floor = floor * ns.PLATE_NAME_REACH.REF_SCALE / ui end
	size = math.min(3, math.max(floor, size))
	if trace then trace.s2 = size end
	-- (Steps even in proportion: 4% at any size.)
	if not smooth then size = math.exp(math.floor(math.log(size) / SIZE_STEP + 0.5) * SIZE_STEP) end
	local outSize, outY = math.floor(size * 1000 + 0.5) / 1000, math.floor(math.min(150, math.max(-150, y)) + 0.5)
	if trace then trace.s3, trace.size, trace.y = size, outSize, outY end
	return outSize, outY
end

-- A plate's name as sized now: its band, eased yards, size and height (for
-- /cine debug namescale, NameScaleTest.lua).
function ns.PlateNameState(plate)
	local text = plate and plate.UnitFrame and texts[plate.UnitFrame]
	return bandOf[plate], text and text.yards, text and text.size, text and text.y, text
end

ns.PlateNameSizeAt = Look -- (for /cine debug namescale, NameScaleTest.lua)

-- How much of a plate's name shows while it goes to its other size: out over
-- the first half of FAR_SWAP, in over the second (1: not on its way). Never quite
-- 0, so the name stays ours: nothing of the game's comes up for that frame.
local function SwapShare(plate)
	local started = swaps[plate]
	if not started then return 1 end
	return math.min(1, math.max(0.01, math.abs(1 - 2 * (GetTime() - started) / FAR_SWAP)))
end

local function UnitOf(plate)
	return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
end

-- Health fill (the Heal Vision page's Health fill tick; idea and first code by
-- pkecerski): our text is drawn grey, and a colored copy of it goes over it,
-- clipped to the filled part of a see-through status bar laid over the text.
-- A StatusBar takes the game's health as it is (secret values too), so no
-- numbers are read or compared here.
-- Fill.texts[our text] = { bar = StatusBar, clip = clipping frame, lit = colored copy }.
-- (All in one table: this file is near Lua's limit of 200 locals.)
local Fill = { texts = {}, GREY = { 0.45, 0.45, 0.45 } } -- (GREY: the missing health's part of the name)

function Fill.On()
	-- (Heal Vision's Nameplates tab's Health fill tick, 2026-11-20, the user's
	-- call; ns.Setting: off with that tab or its page off. Always on
	-- 2026-11-19 to 20.)
	return ns.Setting("healVisionNameFill") and true or false
end
ns.PlateNameFillOn = Fill.On -- (Tools/offline/healtworules.lua)

-- A text's fill, made the first time it's needed.
function Fill.Of(text)
	local fill = Fill.texts[text]
	if fill then
		return fill
	end
	local unitFrame = text:GetParent()
	local bar = CreateFrame("StatusBar", nil, unitFrame)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0, 0, 0, 0) -- (only its filled part's size is used)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	bar:SetAllPoints(text)
	bar:SetFrameLevel((unitFrame.GetFrameLevel and unitFrame:GetFrameLevel() or 0) + 10)
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(bar:GetStatusBarTexture())
	local lit = clip:CreateFontString(nil, "OVERLAY")
	lit:SetPoint("CENTER", text, "CENTER", 0, 0)
	fill = { bar = bar, clip = clip, lit = lit }
	Fill.texts[text] = fill
	-- (Its copy gets its font with the text's look: drawn anew now, or the copy
	-- has none and shows nothing till that look next changes.)
	text.dirty = true
	return fill
end

-- How far a fill's bar is filled: the unit's health. Its share of the most
-- where the client has one (others' max health is secret on WoW Forever),
-- else health of the most.
function Fill.Health(fill, unit)
	if UnitHealthPercent then
		local ok = pcall(function()
			fill.bar:SetMinMaxValues(0, 1)
			fill.bar:SetValue(UnitHealthPercent(unit))
		end)
		if ok then return end
	end
	pcall(function()
		fill.bar:SetMinMaxValues(0, UnitHealthMax(unit))
		fill.bar:SetValue(UnitHealth(unit))
	end)
end

-- Colors our text: with the fill on, its colored copy takes the color and
-- the text itself goes grey (the part of the name past the unit's health).
function Fill.Colour(text, r, g, b)
	local fill = Fill.texts[text]
	if fill and fill.bar:IsShown() then
		fill.lit:SetTextColor(r, g, b)
		text:SetTextColor(Fill.GREY[1], Fill.GREY[2], Fill.GREY[3])
	else
		text:SetTextColor(r, g, b)
	end
end

-- Our text's colored copy while it's drawn with its health fill (nil: none),
-- for its title line's color (PlateGuild.lua).
function ns.PlateNameLit(text)
	local fill = text and Fill.texts[text]
	return fill and fill.bar:IsShown() and fill.lit or nil
end

-- Draws our text over the game's name: its look when that changed (dirty),
-- then its words and colour, which the game may change at any time.
-- A name's glow and the band behind it (Name Style's Glow and Background
-- tabs): made once per text, hidden while unused. Sized to the name where
-- its width can be read; one width for every name where it can't (secret).
ns.NAME_GLOW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\SoftGlow"
-- How big a text on a plate is drawn, in its unit frame's own units (the glow's and band's). Not its GetScale alone:
-- a name that ignores its plate's scale (Forever, ns.plateNameCounter) has one of its own, 0.66 on a plate it's drawn
-- just as big as, and the band came out a third short of the name (2026-12-25, qc80e's shots).
function ns.PlateTextScale(text)
	local okText, drawn = pcall(text.GetEffectiveScale, text)
	local okOwner, owner = pcall(function() return text:GetParent():GetEffectiveScale() end)
	if okText and okOwner and Known(drawn) and Known(owner) and type(drawn) == "number" and type(owner) == "number"
		and drawn > 0 and owner > 0 then
		return drawn / owner
	end
	local ok, scale = pcall(text.GetScale, text)
	return ok and Known(scale) and type(scale) == "number" and scale or 1
end
local function DressName(text, row)
	local glow, back = NameStyle(row, "Glow"), NameStyle(row, "Back")
	local dress = text.cineDress
	if glow == "none" and back == "none" then
		if dress then
			dress.on = false
			dress.glow:Hide()
			if dress.glow2 then dress.glow2:Hide() end
			dress.back:Hide()
			for _, edge in ipairs(dress.edges or {}) do edge:Hide() end
		end
		return
	end
	local owner = text:GetParent()
	if not dress then
		dress = { glow = owner:CreateTexture(nil, "BACKGROUND", nil, 1), back = owner:CreateTexture(nil, "BACKGROUND", nil, 2) }
		dress.glow:SetTexture(ns.NAME_GLOW)
		dress.glow:SetBlendMode("ADD")
		text.cineDress = dress
	end
	dress.on = true
	local ok, width = pcall(text.GetStringWidth, text)
	if not (ok and type(width) == "number" and Known(width) and width > 0) then width = 90 end
	local _, height = text:GetFont()
	height = tonumber(height) or 12
	local scale = ns.PlateTextScale(text)
	dress.scale = scale
	width, height = width * scale, height * scale
	-- (Glow, band and its border: NameRowLook's, as the Name Style preview's.
	-- Round the second line too while it shows: PlateGuild.lua, 2026-11-17.)
	local below = ns.PlateLine2Box and ns.PlateLine2Box(owner)
	ns.DressNameParts(owner, dress, text, width, height, function(setting) return NameStyle(row, setting) end,
		function(setting) return ns.NameLookColor(row, setting) end, below, ns.NameIconsBox(owner))
end
-- (The glow and band again for a plate whose second line came, went or
-- changed: PlateGuild.lua.)
function ns.RedressPlateName(unitFrame)
	local text = unitFrame and texts[unitFrame]
	if text and text.cineDress and text.cineDress.on and text.drawn then DressName(text, text.nameRow) end
end
-- (The dress follows its name: shown and faded with it. A piece round the
-- second line alone (its title shown without the name: NameRowLook's
-- followsLine) fades with the line instead, lineAlpha. 2026-11-17.)
local function DressShown(text, alpha, lineAlpha)
	local dress = text and text.cineDress
	if not (dress and dress.on) then return end
	local pieces = { dress.glow, dress.back }
	if dress.glow2 and dress.glow2:IsShown() then pieces[#pieces + 1] = dress.glow2 end
	for _, edge in ipairs(dress.edges or {}) do pieces[#pieces + 1] = edge end
	for _, piece in ipairs(pieces) do
		if not alpha then
			piece:Hide()
		elseif piece.followsLine and lineAlpha then
			piece:SetAlpha(lineAlpha)
		else
			piece:SetAlpha(alpha)
		end
	end
end

-- Our name in its place, y up. WoW Forever and retail: from the plate's bottom edge,
-- the point the game holds a plate over its unit's head by and its own names stand
-- on, whatever the plate's size and style (rules forever / retail.plate.pinned-by-bottom).
-- Till 2026-12-25 it hung a fixed drop under the game's plate name, right for
-- Large Thin plates only: on the unit's face at the game's own Small. (The unit
-- frame is all of its plate, and the text's own parent, so it's never another
-- plate's.) text.rise: a title or guild under it (PlateGuild.lua), which has
-- the edge then; a number, not an anchor to that line, so the two can't hang on
-- each other. Classic Era: from the game's name, as it was.
-- Cost: one anchor set, only as the name is sized anew or its rise changes.
ns.PLATE_NAME_ON_EDGE = ns.isForever or ns.isRetail or false
function ns.PlacePlateName(text, name, y)
	text:ClearAllPoints()
	if ns.PLATE_NAME_ON_EDGE then
		text:SetPoint("BOTTOM", text:GetParent(), "BOTTOM", 0, y + (text.rise or 0))
	else
		text:SetPoint("BOTTOM", name, "BOTTOM", 0, y)
	end
end
-- How far a plate's name is lifted for the line under it (0: none).
function ns.LiftPlateName(unitFrame, rise)
	local text = unitFrame and texts[unitFrame]
	if not text or (text.rise or 0) == rise then return end
	text.rise = rise
	if text.y and Usable(unitFrame.name) then ns.PlacePlateName(text, unitFrame.name, text.y) end
end

-- Returns true when its font was set anew (its size can have changed).
local function DrawName(text, name, unit)
	local filled = Fill.On() and texts[text:GetParent()] == text
	-- (The name's row on Name Style: your target's, a group member's...)
	local row = ns.NameRowOf(text:GetParent(), unit)
	if text.nameRow ~= row then
		text.nameRow, text.dirty = row, true
	end
	local fill = filled and Fill.Of(text) or Fill.texts[text]
	if fill then
		fill.bar:SetShown(filled) -- (hidden with the text: OwnName)
		if filled then Fill.Watch() end -- (again after the tick's been off)
	end
	local resized, rebased = text.dirty, false
	if resized then
		text.dirty = nil
		-- (The game's, not a size of ours on it: ns.PlateNameOwnFont.)
		local object, file, size, flags = ns.PlateNameOwnFont(name)
		if not file then
			object = _G.SystemFont_NamePlate or _G.GameFontNormal
			file, size, flags = object:GetFont()
		end
		-- (Its font: its row's, else All names', else the usual: the Style
		-- hub's General font, a style theme's. The family keeps the game's for
		-- other alphabets.)
		local font = NameStyle(row, "Font")
		if font == "usual" then
			file = ns.NamesUsualFont() or file -- (Enable Style off too; not Style left out)
		elseif font ~= "game" then
			file = ns.StyleFontFile(font) or file
		end
		-- (Its Nameplate Style row's Look over the Name Style page's: font,
		-- size, outline and shadow. PlateRowLook.lua.)
		local owner = text:GetParent()
		local look = ns.PlateLookNow and owner and owner.GetParent and ns.PlateLookNow(owner:GetParent())
		file = look and look.font or file
		local outline = look and look.outline and look.outline >= 0 and look.outline or tonumber(NameStyle(row, "Outline"))
			or 0
		-- (An outline in a color of its own: copies of the name round it, the
		-- name itself unoutlined. ns.SetTextRim.)
		local rim = outline > 0 and NameStyle(row, "OutlineColor") == "custom"
		-- (Its row's Min and Max size, read before the size is used: UpdateLook ran
		-- before them. A changed one works the size out again now, not a layout
		-- later (the user, 2026-12-16). Only when they changed: no extra pass.)
		local minPx, from = ns.NameLookValue(row, "MinPx")
		minPx = tonumber(minPx) or 0
		local minSoft, maxPx = from == "game", tonumber(NameStyle(row, "MaxPx")) or 0
		if (minPx ~= text.minPx or maxPx ~= text.maxPx or minSoft ~= text.minSoft) and text.pxPer and ns.PlateNameUpdateLook then
			text.minPx, text.maxPx, text.minSoft = minPx, maxPx, minSoft
			ns.PlateNameUpdateLook(text)
			text.dirty = nil -- (this draw takes the new size)
		end
		text.minPx, text.maxPx, text.minSoft = minPx, maxPx, minSoft
		local scale = text.size * (tonumber(NameStyle(row, "Size")) or 1) * (look and look.size or 1)
		SetNameFont(text, object, file, size, scale, Outlined(flags, rim and 0 or outline))
		-- (Its font's height per unit of text.size, for pxPer below.)
		local base = text.pxBase
		text.pxBase = text.size > 0 and size * (scale / text.size) or nil -- (0: no NaN measure)
		-- (Another Size, font or row while it shows: the measure was of the old letters. Kept, as a plate's drifting
		-- scale is (ns.PlateNamePxPer), it sized the name wrong till its plate went: 8 px, not 12, run qe65e,
		-- 2026-12-29. Taken afresh below, and the size worked out again with it.)
		if base and text.pxBase and text.pxPer and math.abs(text.pxBase / base - 1) > 0.001 then
			text.pxPer, text.px, text.scaleRatio, text.pxAt = nil, nil, nil, nil
			rebased = true
		end
		text.rowMul = text.size > 0 and scale / text.size or nil -- (its row's Size and Look size, for /cine why)
		if text.SetTextScale then text:SetTextScale(1) end
		if rim then
			ns.SetTextRim(text, outline, ns.NameLookColor(row, "OutlineColor"))
		elseif text.cineRim then
			ns.SetTextRim(text, nil)
		end
		local shadow = NameStyle(row, "Shadow")
		if look and look.shadow then shadow = look.shadow == "on" end
		if shadow then
			text:SetShadowOffset(Style("plateNameShadowX"), Style("plateNameShadowY"))
			text:SetShadowColor(0, 0, 0, tonumber(NameStyle(row, "ShadowAlpha")) or 1)
		else
			text:SetShadowOffset(0, 0)
		end
		-- (The fill's colored copy in the same look, so its letters sit
		-- exactly on the grey ones. Its shadow is left off: the grey text's
		-- shows under both.)
		if fill then
			SetNameFont(fill.lit, object, file, size, scale, Outlined(flags, rim and 0 or outline))
			if fill.lit.SetTextScale then fill.lit:SetTextScale(1) end
			fill.lit:SetShadowOffset(0, 0)
		end
		ns.PlacePlateName(text, name, text.y)
	end
	-- (Pixels of letter height per unit of text.size: the game draws
	-- whole-pixel heights only, UpdateLook. Measured every draw, not only as
	-- the font is set: taken once while a plate was still scaling in, its
	-- tiny scale stuck, and the name (and its title) drew many times its size,
	-- 2026-11-24. ns.PlateNamePxPer.)
	-- (Forever: the counter sets the text's scale first, so the measure sees the
	-- scale it draws at. Measured at the scale it read before (1.0, the UI's 0.64
	-- not yet set) it came out 1.56x and every height rule read it: the user's run
	-- q3b87, 2026-12-15. Once per draw as before: Apply returns early when nothing
	-- changed. Retail sets its scale after the measure, its own rule: below.)
	if FAR_USED then ns.plateNameCounter.Apply(text) end
	ns.PlateNamePxPer(text)
	if rebased and text.pxPer then
		ns.PlateNameUpdateLook(text)
		if text.dirty then DrawName(text, name, unit) return true end -- (once: its letters are the same the second time)
	end
	-- (The game's own words: a secret name shows all the same.)
	local ok, words = pcall(name.GetText, name)
	if not ok then
		ok, words = pcall(UnitName, unit)
	end
	if ok then
		pcall(text.SetText, text, words)
		if fill then
			pcall(fill.lit.SetText, fill.lit, words)
		end
	end
	-- (Colour only: on WoW Forever a FontString's colour carries its alpha, and
	-- the game's name is faded out under ours, so its alpha is 0, tested.)
	local alpha = text:GetAlpha()
	local mode = NameStyle(row, "Colour")
	-- ("The game's": as The plate's, but a friendly player by class only while
	-- the game's own setting is on.)
	local follow = mode == "game"
	if follow then mode = false end
	local tint = mode and TintUnit(unit, row)
	if mode == "one" then
		-- (One color for every name of the row.)
		text:SetTextColor(ns.NameLookColor(row, "Colour"))
	elseif tint then
		PaintName(text, unit, tint ~= true and tint or nil, row)
	else
		-- (A player's class colour from their class, not the game's name, which
		-- it can turn white.)
		local okClass, _, class = pcall(UnitClass, unit)
		local colour = okClass and Known(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if follow and not ns.GameNamesClass(unit) then colour = nil end
		if colour then
			text:SetTextColor(colour.r, colour.g, colour.b)
		else
			pcall(function()
				local r, g, b = name:GetTextColor()
				text:SetTextColor(r, g, b)
			end)
		end
	end
	-- (Kept, for your target's color going in and out over it: see TintTarget.
	-- A colour read back secret, as the game's can be when it redraws its name
	-- on mouseover, keeps the last one: blending nothing in showed the plain
	-- name for a frame, a flash.)
	local okColour, r, g, b = pcall(text.GetTextColor, text)
	if okColour and type(r) == "number" and Known(r) and Known(g) and Known(b) then
		text.baseR, text.baseG, text.baseB = r, g, b
	end
	local targetTint = tints[text:GetParent()]
	if targetTint and targetTint.name and text.baseR then
		text:SetTextColor(Blend(text.baseR, text.baseG, text.baseB, targetTint, "name"))
	end
	-- (With the fill on: the color just painted goes to the colored copy,
	-- straight from text to text so a secret color passes too, and the text
	-- itself goes grey.)
	if fill and filled then
		pcall(function() fill.lit:SetTextColor(text:GetTextColor()) end)
		fill.lit:SetAlpha(1)
		text:SetTextColor(Fill.GREY[1], Fill.GREY[2], Fill.GREY[3])
		Fill.Health(fill, unit)
	end
	text:SetAlpha(alpha)
	-- Retail's plates grow as their units come nearer: undone, for one size.
	if ns.isRetail and text.SetScale then
		local scale = 1
		local parent = text:GetParent()
		if Style("plateNameFixedSize") and parent and parent.GetEffectiveScale then
			local plateScale, uiScale = parent:GetEffectiveScale(), UIParent:GetEffectiveScale()
			if Known(plateScale) and Known(uiScale) and plateScale > 0 then
				scale = uiScale / plateScale
			end
		end
		text:SetScale(scale)
		if fill then
			fill.lit:SetScale(scale)
		end
	end
	-- (Its glow and band, sized by its scale just set.)
	if filled or texts[text:GetParent()] == text then DressName(text, row) end
	return resized
end
-- The same from the per-frame watch, which lays out no plate: a name sized
-- anew takes the title or guild under it along (PlateGuild.lua copies the
-- name's font). Left out, the title kept its old size past 28 yards from you,
-- bigger than its name, or smaller coming back (the user, 2026-12-15).
-- (Its color too, which the line can take from the name: a reputation gone up
-- turned the name green, its title still yellow, 2026-12-29.)
-- (On ns: this file's main chunk is near Lua's 200 locals.)
function ns.platePartsDrawLines(text, name, unit)
	local r, g, b = text.baseR, text.baseG, text.baseB
	local resized = DrawName(text, name, unit)
	if text.plate and (resized or text.baseR ~= r or text.baseG ~= g or text.baseB ~= b) then
		ns.RefreshPlateGuild(text.plate)
	end
end

-- Your target's name one size, targeted or not (the user, 2026-12-01: a
-- vendor's name grew as it was clicked). The game grows your target's plate
-- (nameplateSelectedScale, 1.2 by default, eased over a few frames, then
-- back: Tools/tests/name-scale.md runs 13-15) and our name and title on it
-- with it, a size change on a click. A name on a plate at the UI's scale or
-- over it ignores its plate's scale (SetIgnoreParentScale), at the UI's own:
-- the plate grows under it and it draws as every other name does, no frame
-- behind the game's ease. (Undoing the growth by a scale read each frame was
-- tried first, 2026-12-01 namesize run q67eb: a frame behind, 1.5% off, a
-- letter a pixel taller for a moment.) A plate the game makes smaller (its own
-- distance step) keeps that, the name following it. Forever only: retail's
-- undo is Fixed size, above. A watch sets it every frame for a moment after
-- each change of target (Watch), for a plate coming up from smaller. Not in
-- fights (a plate may be locked then): set once one ends.
-- ns.plateNameNoCounter: the old way (tests). (On ns: this file's main chunk
-- is near Lua's 200 locals.)
-- (What an ignoring text draws at isn't its own scale alone: 0.96 and 0.66 of
-- it on two plates, namesize run q59b5, while not following the plate's
-- growth at all. So it's measured: its scale set to 1, read, and set to give
-- the UI's.)
ns.plateNameCounter = { STILL = 1, frame = ns.TimedFrame("Plates/PlateParts.lua") }
-- Whether our text should ignore its plate's scale now.
function ns.plateNameCounter.Wanted(text)
	if ns.plateNameNoCounter then return false end
	local parent = text:GetParent()
	local okPlate, plateScale = pcall(parent.GetEffectiveScale, parent)
	local ui = UIParent:GetEffectiveScale()
	-- (0.97: a far plate is up to 2% smaller, how its distance is read. Effects.lua's FAR_NAME_CVARS.)
	return okPlate and Known(plateScale) and Known(ui) and ui > 0 and plateScale >= ui * 0.97 or false
end
-- Sets it on the text, its health fill's copy and its title line. True when
-- it changed.
function ns.plateNameCounter.Apply(text)
	if not (text.SetScale and text.SetIgnoreParentScale) then return false end
	local counter = ns.plateNameCounter
	local ignore = counter.Wanted(text)
	local ui = UIParent:GetEffectiveScale()
	if ignore then
		-- (Already drawn at the UI's scale: nothing to do.)
		local okNow, now = pcall(text.GetEffectiveScale, text)
		if text.counterIgnore and okNow and Known(now) and Known(ui) and math.abs(now / ui - 1) < 0.0005 then return false end
	elseif not text.counterIgnore then
		return false
	end
	if InCombatLockdown() then
		counter.owed = true
		return false
	end
	text.counterIgnore = ignore
	local fill = Fill.texts[text]
	-- (The title line takes the name's as it's drawn too: PlateGuild's Dress.)
	local line = text.plate and ns.PlateLine2Text and ns.PlateLine2Text(text.plate)
	local icons = text.plate and ns.PlateNameIconText and ns.PlateNameIconText(text.plate)
	for _, region in pairs({ text, fill and fill.lit or false, line or false, icons or false }) do
		counter.Set(region, ignore, ui)
	end
	return true
end
-- One text set to ignore its plate's scale or not, at the UI's own scale when it does.
function ns.plateNameCounter.Set(region, ignore, ui)
	if region and region.SetIgnoreParentScale then
		region:SetIgnoreParentScale(ignore)
		region:SetScale(1)
		if ignore then
			local okUnit, unit = pcall(region.GetEffectiveScale, region)
			if okUnit and Known(unit) and Known(ui) and unit > 0 then region:SetScale(ui / unit) end
		end
	end
end
-- Every frame till the plates' scales have held STILL seconds.
function ns.plateNameCounter.Watch()
	local counter = ns.plateNameCounter
	counter.movedAt = GetTime()
	-- (No name text of ours on any plate: nothing to scale, no loop for STILL
	-- seconds. A text made later is drawn at its scale as it's made. 2026-12-03,
	-- the rest sleep; ns.perfOld.nameScaleEmpty: shown as before.)
	if next(texts) == nil and not (ns.perfOld and ns.perfOld.nameScaleEmpty) then return end
	counter.frame:Show()
end
ns.plateNameCounter.frame:Hide()
ns.SetOnUpdate(ns.plateNameCounter.frame, ns.Profiled("Plate names target scale", function(self)
	local counter, now = ns.plateNameCounter, GetTime()
	for _, text in pairs(texts) do
		if (text.drawn or text.counterIgnore) and counter.Apply(text) then
			counter.movedAt = now
		end
		-- (The glow and band are the plate's and grow with it, the name doesn't: sized again as it eases.)
		local dress = text.cineDress
		if dress and dress.on and text.drawn and math.abs(ns.PlateTextScale(text) - (dress.scale or 1)) > 0.005 then
			ns.RedressPlateName(text:GetParent())
		end
	end
	if now - (counter.movedAt or 0) >= counter.STILL then self:Hide() end
end))
-- (The setting itself changed, from the game's options or another addon:
-- the target's plate eases to it the same way.)
-- (And a fight over with a change owed: set now. The UI's scale changed: the
-- names' own scale with it.)
if FAR_USED then
	ns.plateNameCounter.frame:RegisterEvent("CVAR_UPDATE")
	ns.plateNameCounter.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	ns.plateNameCounter.frame:RegisterEvent("UI_SCALE_CHANGED")
	ns.plateNameCounter.frame:SetScript("OnEvent", function(_, event, name)
		local counter = ns.plateNameCounter
		if event == "PLAYER_REGEN_ENABLED" then
			if counter.owed then
				counter.owed = nil
				counter.Watch()
			end
		elseif event == "UI_SCALE_CHANGED" or (type(name) == "string" and name:lower() == "nameplateselectedscale") then
			counter.Watch()
		end
	end)
end

-- A text's size, height and held pixel height as the camera's zoom has them
-- now: every stage after Look, WRITING NOTHING (UpdateLook does the writes).
-- Also what the Name Sizing dev page calls, with a trace table (each stage's
-- value, kept in it) and what (Look's what; out, farStep: past 28 yards and the
-- step to try). In the game trace and what are nil: no table, no extra work.
function ns.PlateNameSolve(text, smooth, trace, what)
	local size, y = Look(nil, smooth, what, trace)
	if ns.plateNameSizeTest then size = ns.plateNameSizeTest(text, smooth) or size end
	if trace then trace.sizeLook = size end
	-- (Far names: far from the camera, a step smaller. See plateSightNear.out.)
	local out = what and what.out
	if out == nil then out = text.plate and ns.plateSightNear.out[text.plate] end
	-- Exact pixels (Size by "flat", 2026-12-18): the letters are the row's Size in pixels (its rowMul x 20),
	-- whatever the zoom, UI scale or distance, so no Far step, no floor on screen and no Min or Max (greyed on
	-- the page). Not before the first pixel measure: Fixed's size till then (the first frames of a plate).
	local per0 = text.pxPer
	local flat = FAR_USED and (what and what.sizeBy or Style("plateNameSizeBy")) == "flat" and per0 and per0 > 0
	-- (Retail with Grow with nameplates on: the plates shrink them already.)
	local stepped = FAR_USED or Style("plateNameFixedSize")
	local step = stepped and not flat and out and (what and what.farStep or ns.plates and ns.plates.FarStep and ns.plates.FarStep())
	if trace then trace.flat = flat and true or false end
	if flat then
		local px = ns.NAME_PX_BASE or 20 -- (the row's Size is its pixels over this: rowMul)
		size = px * (text.rowMul or 1) / per0
		if trace then trace.flatPx = size * per0 end
	end
	local near = size -- (before the far step: Min size's start holds no name bigger than this)
	-- (A size control moved since 2026-12-29, plateNameSizeFree: Min size alone is the floor, in pixels. FLOOR isn't
	-- corrected for the UI's scale or the screen: at scale 1 it stopped Far names at 82%, whatever you picked. Names
	-- nobody resized since keep it, and the size they had.)
	local floor = Style("plateNameSizeFree") and per0 and per0 > 0 and 0 or ns.PLATE_NAME_REACH.FLOOR
	if step then
		-- (Not under the floor Look holds: the step on a name near it made 0.4
		-- and 0.33, the user, 2026-12-15, names too small.)
		size = math.max(size * step, floor)
	end
	if trace then trace.farOut, trace.farStep, trace.sizeFar = out and stepped and not flat or false, step, size end
	-- On screen too (the user, 2026-12-15, a player's names "really tiny" until
	-- targeted: an untargeted plate the game scales down, our name on it): the
	-- size times how much smaller than the UI's scale the name is drawn at
	-- (text.scaleRatio, measured with pxPer) never goes under the floor. The
	-- size grows to make up for the plate, so the name holds one size on screen.
	local ratio = not flat and text.scaleRatio
	if ratio and ratio > 0 and size * ratio < floor then
		size = math.min(3, floor / ratio)
	end
	if trace then trace.ratio, trace.sizeRatio = ratio, size end
	-- The Max size setting (the user, 2026-12-15, a name drawn 1.5x its size for
	-- a frame): no name over this many pixels of letter height, whatever grew
	-- it. 0: off (the default). Before the Min size, so Min wins if the two cross.
	local minPx, per, maxPx = text.minPx, text.pxPer, text.maxPx
	local maxHeld = false
	if not flat and maxPx and maxPx > 0 and per and per > 0 and size * per > maxPx then
		size = math.max(floor, maxPx / per)
		maxHeld = true
	end
	if trace then trace.maxPx, trace.pxPer, trace.maxHeld, trace.sizeMax = maxPx, per, maxHeld, size end
	-- The Min size setting (pixels of letter height on screen, the user,
	-- 2026-12-15): no name under it, whatever shrank it. pxPer is the measure
	-- taken already (none yet or too small: no pixel floor, the two above hold).
	local minHeld = false
	if text.minSoft and per then minPx = ns.NameMinPx(minPx, true, near * per, maxPx) end
	if not flat and minPx and minPx > 0 and per and per > 0 and size * per < minPx then
		size = math.min(3, minPx / per)
		minHeld = true
	end
	if trace then trace.minPx, trace.minHeld, trace.sizeMin = minPx, minHeld, size end
	-- Whole pixels: the game draws letters at whole-pixel heights only (rule
	-- all.fontstring.scale-steps-by-font-size, /cine debug fontstep), so the
	-- size is set on one (every font set is one that shows) and held there
	-- till the size is PIXEL_HOLD past the half way to the next, so a size
	-- hovering at the line doesn't flip between two heights. (A crossfade of
	-- two heights a pixel apart was tried, 2026-11-23: the taller is ~5%
	-- wider too, so the name showed doubled.)
	if trace then trace.pxDropped = false end
	local px = smooth and per and per > 0 and size * per
	local keptPx
	if px then
		local held = text.px
		local kept = held and math.abs(px - held) < 0.5 + ns.PLATE_NAME_REACH.PIXEL_HOLD
		if trace then trace.pxRaw, trace.pxBefore, trace.pxKept = px, held, kept and true or false end
		if not kept then
			held = math.max(1, math.floor(px + 0.5))
		end
		-- (Never far from the zoom's size: a whole pixel is a few percent of
		-- a name. A wrong measure (a name a pixel high, raised to 1) drew
		-- names many times their size: the zoom's size as it is then.)
		if math.abs(held / px - 1) > 0.25 then
			keptPx = nil
			if trace then trace.pxDropped = true end
		else
			keptPx = held
			size = held / per
		end
	elseif trace then
		trace.pxRaw, trace.pxBefore, trace.pxKept = nil, text.px, nil
	end
	if trace then trace.px, trace.finalSize, trace.finalY = keptPx, size, y end
	return size, y, keptPx
end

-- A text's size and height as the camera's zoom has them now (dirty when
-- they changed), on whole-pixel heights (see Solve). ns.plateNameSteps: the
-- old 4% steps; ns.plateNameSizeTest(text): a size forced (tests).
local function UpdateLook(text)
	local smooth = FAR_USED and not ns.plateNameSteps
	local size, y, px = ns.PlateNameSolve(text, smooth)
	text.px = px
	if text.size == size and text.y == y then return end
	text.size, text.y, text.dirty = size, y, true
end
ns.PlateNameUpdateLook = UpdateLook -- (Tools/offline/namescale.lua)
-- Each of our names over heads: f(plate, text). Read only, no table made (the
-- Name Sizing dev page's list of plates).
function ns.PlateNameEach(f)
	for _, text in pairs(texts) do
		if text.plate then f(text.plate, text) end
	end
end

-- What a Default name measures now, for the Name Style Size tab's line (2026-12-18): { exact = px } under
-- Exact pixels (no plate needed); else { near, far, held = "max" | "min" | nil, raw = the px before it was
-- held } worked out through ns.PlateNameSolve on a copy of a plate on screen's measure (its pixels per unit and
-- scale), with Default's own Size, Min and Max, near and past 28 yd; nil with no plate to measure. One table
-- and one trace kept and filled again: asked twice a second while the page shows, never per frame.
local sizeNow, sizeText, sizeTrace, sizeWhat = {}, {}, {}, {}
-- (measure: { pxPer =, scaleRatio = } handed in by a test that has no plate on screen to measure.)
function ns.NameSizeNow(measure)
	if not FAR_USED then return nil end
	local mul = ns.NameLookValue("all", "Size")
	if Style("plateNameSizeBy") == "flat" then
		sizeNow.exact, sizeNow.near, sizeNow.far, sizeNow.held, sizeNow.raw = math.floor(mul * ns.NAME_PX_BASE + 0.5), nil, nil, nil, nil
		return sizeNow
	end
	local from = measure
	if not from then
		for _, text in pairs(texts) do
			if text.plate and text.pxPer and text.pxPer > 0 then from = text break end
		end
	end
	if not from then return nil end
	sizeText.plate, sizeText.pxPer, sizeText.scaleRatio, sizeText.rowMul, sizeText.px = from.plate, from.pxPer, from.scaleRatio, mul, nil
	local minPx, minFrom = ns.NameLookValue("all", "MinPx")
	sizeText.minPx, sizeText.maxPx = tonumber(minPx) or 0, tonumber((ns.NameLookValue("all", "MaxPx"))) or 0
	sizeText.minSoft = minFrom == "game"
	sizeNow.exact, sizeNow.held, sizeNow.raw = nil, nil, nil
	for _, far in ipairs({ false, true }) do
		sizeWhat.out = far
		local _, _, px = ns.PlateNameSolve(sizeText, true, sizeTrace, sizeWhat)
		sizeNow[far and "far" or "near"] = px or math.floor((sizeTrace.finalSize or 0) * sizeText.pxPer + 0.5)
		local held = sizeTrace.maxHeld and "max" or sizeTrace.minHeld and "min" or nil
		if held and not sizeNow.held then
			sizeNow.held = held
			sizeNow.raw = math.floor((sizeTrace.sizeRatio or 0) * sizeText.pxPer + 0.5)
		end
	end
	return sizeNow
end
-- The Size tab's line: what the names are now, in words ("" while there is nothing to say).
function ns.NameSizeLine(measure)
	if not FAR_USED then return "" end
	local L = ns.L
	local now = ns.NameSizeNow(measure)
	if not now then return L["Names show their size here once a nameplate is on screen."] end
	if now.exact then return L["Names are %d px high at any zoom or distance."]:format(now.exact) end
	local line = now.far ~= now.near and L["Names are %d px high near, %d px far away."]:format(now.near, now.far)
		or L["Names are %d px high."]:format(now.near)
	if now.held == "max" then
		line = line .. " " .. L["Max size holds them (they would be %d px)."]:format(now.raw)
	elseif now.held == "min" then
		line = line .. " " .. L["Min size holds them (they would be %d px)."]:format(now.raw)
	end
	return line
end

-- The lines /cine why gives for a name over a head: its size now and each
-- thing that made it (Effects.lua's ns.PlateUnitWhy calls this with the text, only
-- when you point at one). Not on any per-frame path.
function ns.PlateNameWhyLines(text)
	local L = ns.L
	local out = {}
	local size = tonumber(text.size) or 0
	out[#out + 1] = L["Its size is %.2f of normal (%s pixels high)"]:format(size, tostring(text.px or "?"))
	-- (Both clients: the plate's own scale and the Min size hold names on retail too.)
	if text.scaleRatio and text.scaleRatio < 0.95 then
		out[#out + 1] = L["Its plate is drawn at %.2f of your UI's scale (the game shrinks it): the name shows at %.2f of normal"]
			:format(text.scaleRatio, size * text.scaleRatio)
	end
	-- (The Min in force: the start's holds only what distance takes off, ns.NameMinPx.)
	local worked = {}
	if text.pxPer then ns.PlateNameSolve(text, false, worked) end
	if worked.minHeld then
		out[#out + 1] = L["Held at %d pixels: your Min size"]:format(worked.minPx + 0.5)
	end
	if text.maxPx and text.maxPx > 0 and text.pxPer and size * text.pxPer >= text.maxPx - 0.51
		and not (worked.minPx and worked.minPx >= text.maxPx) then
		out[#out + 1] = L["Held at %d pixels: your Max size"]:format(text.maxPx)
	end
	-- (Its Far names step: where it applies at all.)
	if text.plate and ns.plateSightNear.out[text.plate] and ns.plates and ns.plates.FarStep and ns.plates.FarStep() < 1
		and (not FAR_USED and Style("plateNameFixedSize") or FAR_USED and Style("plateNameSizeBy") ~= "flat") then
		out[#out + 1] = L["Far names: far from the camera, %d%% of its near size"]:format(ns.plates.FarStep() * 100 + 0.5)
	end
	if not FAR_USED then
		if not Style("plateNameFixedSize") then
			out[#out + 1] = L["The game's own nameplates set its size (not WoW Forever)"]
		end
		return out
	end
	if Style("plateNameSizeBy") == "flat" then
		out[#out + 1] = L["Names are Exact pixels: %d px high at any zoom"]:format(tonumber(text.px) or 0)
	elseif Style("plateNameSizeBy") == "fixed" then
		out[#out + 1] = L["Size by Fixed: one size at any zoom, as at zoom %d"]:format(ns.PLATE_NAME_REACH.FIXED_ZOOM)
	else
		out[#out + 1] = L["Size by Zoom: the camera is %.1f yards from you"]:format(zoom)
	end
	local ui = UIParent:GetEffectiveScale()
	if Known(ui) and ui > 0 then
		out[#out + 1] = L["Your UI scale is %.2f: names are %.2f times the size at 0.64"]:format(ui,
			ns.PLATE_NAME_REACH.REF_SCALE / ui)
	end
	if text.rowMul and math.abs(text.rowMul - 1) > 0.01 then
		out[#out + 1] = L["Its row's Size and Look size make it %.2f times"]:format(text.rowMul)
	end
	if size <= ns.PLATE_NAME_REACH.FLOOR + 0.001 then
		out[#out + 1] = L["Held at %.1f: the smallest a name goes"]:format(ns.PLATE_NAME_REACH.FLOOR)
	end
	return out
end

-- A text's pixels of letter height per unit of size (pxPer), from its font
-- (pxBase, set with it) and its scale on screen now. A new measure drops the
-- held pixel height, so the next UpdateLook snaps afresh. A measure too small
-- to be a name (its plate scaling in from nothing): none, no snapping.
function ns.PlateNamePxPer(text)
	local base = text.pxBase
	if not base then return end
	local _, screenHigh = GetPhysicalScreenSize()
	local ok, effective
	if ns.isRetail and Style("plateNameFixedSize") then
		-- (One size: DrawName puts it at the UI's scale right after this. Measured on a plate still growing in it
		-- read half as high, and Min size drew a far name bigger for its first frame: q74fa, 2026-12-25.)
		ok, effective = true, UIParent:GetEffectiveScale()
	elseif FAR_USED and (text.counterIgnore or ns.plateSightNear.oneSize) then
		-- (Forever: a name ignoring its plate's scale draws at the UI's (ns.plateNameCounter), and so does one not
		-- ignoring yet where plates are held within 3% of it (oneSize). Read off the text, some measures were 0.64 of
		-- what was drawn, likely taken as the plate grew in, and stayed, so Min size held far names at 82%: q5aee.)
		ok, effective = true, UIParent:GetEffectiveScale()
	else
		ok, effective = pcall(text.GetEffectiveScale, text)
	end
	local pxPer = ok and Known(effective) and screenHigh and base * effective * screenHigh / 768 or nil
	if pxPer and pxPer < 2 then pxPer = nil end
	-- (How the name is drawn against the UI's scale, for UpdateLook's floor on
	-- screen: 1 on a plate at the UI's scale or a name ignoring it.)
	-- (Taken with pxPer and held with it, below: a plate drifting as a unit
	-- walks sets no new size, so the floor on screen doesn't step names either.
	-- Retail with Same size at any distance: its text is scaled to the UI's
	-- right after this measure, so it is at the UI's: no ratio.)
	local ui = UIParent:GetEffectiveScale()
	local ratio = pxPer and Known(ui) and ui > 0 and effective / ui or nil
	if ratio and ns.isRetail and Style("plateNameFixedSize") then ratio = nil end
	local old = text.pxPer
	if pxPer == old or (pxPer and old and math.abs(pxPer / old - 1) < 0.01) then return end
	-- (A measure replacing one: at most one per SIZE_HOLD seconds, the user,
	-- 2026-12-15, "the sudden change is unnatural". The first measure of a
	-- showing, and the one correcting it, come at once; a plate scaling in
	-- then steps the name a few times a second, not every frame.)
	if old then
		local now = GetTime()
		if text.pxAt and now - text.pxAt < ns.PLATE_NAME_REACH.SIZE_HOLD then return end
		text.pxAt = now
	else
		text.pxAt = nil
	end
	-- (Settled on a whole pixel (text.px): kept unless the measure is off by
	-- 2x or more, the wrong one taken while scaling in (10x). A plate's scale
	-- drifting as a unit walks, plates not held at one size, set no new size:
	-- no steps while walking, the user's rule 2026-11-23. Release review
	-- 2026-11-24, Tools/offline/namescale.lua's walking case.)
	if pxPer and old and text.px and pxPer / old > 0.5 and pxPer / old < 2 then return end
	text.pxPer, text.px, text.scaleRatio = pxPer, nil, ratio
end
function ns.PlateNameZoom(yards) zoom = yards end -- (the same: the camera's zoom, which farWatch reads in game)

-- A plate now near or far (to), its name fading out at the size it has and in at
-- the other (the frame loop below, swaps): never sized in view, as growing letters
-- look like a worm (the user, 2026-12-25). At once where nothing would be seen of
-- it: no name of ours up, one still hidden or only just up (first: the plate's first
-- frame), or the same size either way (Far names at 100%, Exact pixels, held by Min
-- size). One size worked out per change.
function ns.plateSightNear.Turn(plate, to, now, first)
	local near = ns.plateSightNear
	local text = plate.UnitFrame and texts[plate.UnitFrame]
	near.out[plate], near.turn[plate], swaps[plate] = to, nil, nil
	if not (text and text.drawn and text.size and Usable(plate.UnitFrame.name)) then return end
	if ns.PlateNameSolve(text, FAR_USED and not ns.plateNameSteps) == text.size then return end
	if first or sight[plate] == 0 or (bodyShare[plate] or 1) >= 0.5 then
		ns.PlateNameUpdateLook(text)
		if text.dirty then ns.platePartsDrawLines(text, plate.UnitFrame.name, UnitOf(plate)) end
		return
	end
	near.out[plate], near.turn[plate], swaps[plate] = not to, to, now
end

-- Shows or hides our text for a plate, at alpha (nil: hidden).
-- (lineAlpha: how far its second line shows, for a glow or band round the
-- line alone: DressShown.)
-- Our text on a unit frame hidden, with its health fill, glow
-- and band. (On ns: this file is near Lua's limit of 200 locals.)
function ns.HidePlateOwnName(unitFrame)
	local text = texts[unitFrame]
	if text then
		-- (Parked, not hidden: shown at alpha 0, so appearing later is an alpha
		-- change and the game has no first frame after a Show to draw at the
		-- wrong scale, 1.56x. The user's plan 2026-12-16. Drawn: text.drawn, an
		-- explicit flag; nothing reads IsShown for it. ns.plateNameParkOff: the
		-- old way (tests).)
		text.drawn = false
		if ns.plateNameParkOff then text:Hide() else text:SetAlpha(ns.plateNameParkAlpha or 0) end
		DressShown(text, nil)
		if Fill.texts[text] then
			Fill.texts[text].bar:Hide()
		end
	end
end
local function OwnName(plate, alpha, lineAlpha)
	local unitFrame = plate.UnitFrame
	local text = texts[unitFrame]
	local name = unitFrame.name
	local unit = UnitOf(plate)
	-- (The names test's trail of what each plate's name went through: nil
	-- outside it. Dev/NpcNamesTest.lua's stray names.)
	if ns.plateNameTrail then
		ns.plateNameTrail(plate, alpha and ("own name at %.2f"):format(alpha) or "own name hidden")
	end
	if not (alpha and alpha >= 0 and unit and Usable(name)) then
		-- (Why, for the names test's trail: run qf415 had "own name at 1.00" and our name never
		-- drawn on 8 of 8 titled targets, no word of why.)
		if ns.plateNameTrail then
			ns.plateNameTrail(plate, ("own name not drawn: alpha %s, unit %s, game name usable %s"):format(
				tostring(alpha), tostring(unit and true or false), tostring(Usable(name) and true or false)))
		end
		-- (Our text made now, parked, where it may be asked for: a name drawn later
		-- is an alpha change, not a first frame after a Show. A plate the game
		-- draws its own name on, a target with its bar up, has one waiting.
		-- Whether ours should is Name Style's switch; the object is one a plate.)
		if not text and unit and Usable(name) and not ns.plateNameParkOff and ns.NameStyleOn() then
			text = unitFrame:CreateFontString(nil, "OVERLAY")
			text.dirty = true
			texts[unitFrame] = text
			text:SetAlpha(ns.plateNameParkAlpha or 0)
			text:Show()
			text.drawn = false
		end
		ns.HidePlateOwnName(unitFrame)
		return
	end
	if not text then
		text = unitFrame:CreateFontString(nil, "OVERLAY")
		text.dirty = true
		texts[unitFrame] = text
	end
	-- (Measured again on reveal, a parked text from alpha 0 to seen: the plate's
	-- scale is another by now. The user's video 2026-12-15: a name drawn 1.5x for
	-- its first frame back. Once per reveal.)
	if not text.drawn and text.pxPer then text.pxPer, text.px, text.scaleRatio, text.pxAt = nil, nil, nil, nil end
	text.plate = plate -- (its plate: UpdateLook's far step, plateSightNear.out)
	-- (Whose text claims it, for the plate's removal. Another text claiming it
	-- still (its unit frame moved plates with no removal between): that removal
	-- walks every text, as before.)
	local was = ns.plateTextOf[plate]
	if was and was ~= unitFrame and texts[was] and texts[was].plate == plate then ns.plateTextDouble = true end
	ns.plateTextOf[plate] = unitFrame
	-- (A first draw: the measures (pxPer, the plate's scale ratio, the row's Min
	-- size) are taken in DrawName, after UpdateLook, so the size is worked out
	-- again once with them: no name shown small for a moment and then jumping.
	-- Once per text; release review 2026-12-15.)
	local measured = text.pxPer ~= nil
	UpdateLook(text)
	DrawName(text, name, unit)
	if not measured and text.pxPer then
		UpdateLook(text)
		if text.dirty then DrawName(text, name, unit) end
	end
	-- (No hold: a parked text has no first frame after a Show, drawn by an alpha change, q17cc.
	-- A text made this very call is drawn at once. The holds were deleted 2026-12-16.)
	text:SetAlpha(alpha)
	text.drawn = true
	if not text:IsShown() then text:Show() end
	DressShown(text, alpha, lineAlpha)
	local fill = Fill.texts[text]
	if fill and fill.bar:IsShown() then
		fill.bar:SetAlpha(alpha) -- (the colored copy fades with the text)
	end
end

-- Our text for a plate while it shows (the guild line goes under it).
function ns.PlateNameText(plate)
	local text = plate and plate.UnitFrame and texts[plate.UnitFrame]
	return text and text.drawn and text or nil
end

local RefreshQuestIcon -- (below: its quest mark goes by the name shown alone)
local questieIcons = {} -- [plate] = Questie's icon frame on it (see RefreshQuestIcon)

local function ApplyPlate(plate, personal)
	local unitFrame = plate and plate.UnitFrame
	local trail = ns.plateNameTrail -- (the names test's: see OwnName)
	if not Usable(unitFrame) or not ns.Reachable(plate) then
		if trail and plate then trail(plate, "apply skipped: unit frame not usable or plate not reachable") end
		return
	end
	-- (Showing nothing: done as it wakes. PlateSleep.lua.)
	if ns.PlateAsleep(plate) then
		if trail then trail(plate, "apply skipped: asleep") end
		return
	end
	if trail then
		trail(plate, ("apply: body %s name %s text %s sight %s swap %s"):format(tostring(bodyShare[plate]),
			tostring(nameShare[plate]), tostring(textShare[plate]), tostring(sight[plate]), tostring(swaps[plate] ~= nil)))
	end
	local body = bodyShare[plate] or 1
	local kept = nameShare[plate]
	-- A plate filling in round a name kept up (your target clicked) or
	-- emptying back to it: the name crossfades, so its look never jumps.
	-- Its name-only look fades out over the first half of the rest coming in,
	-- the plate's own look fades in over the second half (and back).
	local crossfading = kept ~= nil and body < 1
	local nameOnly = crossfading and body < 0.5
	local nameFade = crossfading and (nameOnly and 1 - 2 * body or 2 * body - 1) or 1
	-- (Its way to its other size too: the title, icons and glow under it go with it.)
	local nameAlpha = nameOnly and kept * nameFade * (sight[plate] or 1) * SwapShare(plate) or 0
	-- (The name's own text, less of it for a title shown alone. Ours stays
	-- shown at nothing then, for the title line to sit where it is.)
	local textAlpha = nameAlpha * (textShare[plate] or 1)
	-- (Our own text in its place, with the Nameplates page's tick: see texts.)
	-- (Not on an object's plate the game brought up itself: QuestGlow.lua.)
	-- (Name Style's own switch, not Style's since 2026-12-06: Core.lua's ns.NameStyleOn.)
	local ours = nameOnly and plate ~= personal and ns.NameStyleOn()
		and not (ns.GameOwnsObjectPlate and ns.GameOwnsObjectPlate(plate.namePlateUnitToken
			or unitFrame.unit))
	CentreName(unitFrame, nameOnly and not ours)
	-- (Name in bar and the rest of Layout's name leave a name-only plate's name the game's: PlateLayout.lua.)
	if ns.PlateLayoutNameOnly then ns.PlateLayoutNameOnly(plate, nameOnly) end
	-- (Its Name Style row's opacity: NameRowLook.lua.)
	local nameOpacity = 1
	if ours and nameAlpha > 0 then
		nameOpacity = tonumber(NameStyle(ns.NameRowOf(unitFrame, plate.namePlateUnitToken or unitFrame.unit),
			"Alpha")) or 1
	end
	-- (Why ours is not asked for, for the names test: the game's name draws then.)
	if trail and not (ours and nameAlpha > 0) then
		trail(plate, ("game name drawn: nameOnly %s (kept %s, body %.2f) ours %s nameAlpha %.2f"):format(
			tostring(nameOnly), tostring(kept), body, tostring(ours and true or false), nameAlpha))
	end
	OwnName(plate, ours and nameAlpha > 0 and textAlpha * nameOpacity or nil, nameAlpha)
	-- (A kind with parts of its own: its levels in place of the default ones.)
	local mine
	if plate ~= personal and next(kindParts.levels) then
		local kind = kindParts.kinds[plate]
		if not kind then
			local unit = plate.namePlateUnitToken or unitFrame.unit
			kind = unit and ns.PlateKindOf and ns.PlateKindOf(unit)
			kindParts.kinds[plate] = kind -- (nil when the game won't say yet: asked again)
		end
		mine = kind and kindParts.levels[kind]
	end
	-- (Its Nameplate Style row's Look: the level box shown or hidden. PlateRowLook.lua.)
	local look = plate ~= personal and ns.PlateLookNow and ns.PlateLookNow(plate)
	-- (A plate Heal Vision holds up: every part at full here, its own fade
	-- deciding them, one layer down. Else CineMode's column hid the health bar
	-- of the hurt too, tested 2026-11-19. HealVisionFrames.lua.)
	local healHeld = plate ~= personal and ns.HealVisionPlateUnit
		and ns.HealVisionPlateUnit(plate.namePlateUnitToken or unitFrame.unit)
	-- (Its kind's own values, while any kind has some: PlateTypes.lua.)
	local typed = plate ~= personal and not healHeld and ns.PlateTypeOf and ns.PlateTypeOf(plate) or nil
	local crowd = plate ~= personal and not healHeld and kindParts.CrowdOver(typed) or nil
	local levelBox = 1
	for _, part in ipairs(ns.PLATE_PARTS) do
		local level = (healHeld or plate == personal) and 1 or (mine and mine[part] or levels[part]) or 1
		if typed then level = kindParts.TypeLevel(typed, part, level) end
		if part == "Level" and look and look.level ~= nil then level = look.level and 1 or 0 end
		if part == "Level" then levelBox = level end
		if part == "Name" then
			if ours then
				level = 0
			elseif nameOnly then
				level = textAlpha
			elseif crossfading then
				level = math.max(level, kept) * nameFade
			else
				level = math.max(level * body, kept or 0)
			end
		else
			level = level * body
		end
		-- (Your own plate's parts left alone, its share too: Forever's personal
		-- resource bars fade whole, as the Standard Frames row says (Effects'
		-- SetPersonalPlateAlpha). Held at its body share, a part of it is one
		-- the keeper's sweep can't find if C_NamePlate.GetNamePlates leaves your
		-- plate out: /perf 2026-12-03, "held, by the sweep" ~2 a sweep with 0
		-- plates listed, the keeper never asleep. (Whether those were your
		-- plate's: /cine debug perf idlekeepers.) ns.perfOld.personalParts: as before.)
		if plate == personal and not (ns.perfOld and ns.perfOld.personalParts) then level = 1 end
		-- (The cast bar's container on a plate Heal Vision holds: its, the fade
		-- going on it, HealVisionFrames.lua's PlateLayersOf; let go of here
		-- without touching its alpha, or the keeper put ours back over it.)
		if healHeld and part == "CastBar" then
			EachPartFrame(unitFrame, part, function(frame)
				held[frame], own[frame], polled[frame] = nil, nil, nil
				ns.platePartsKept.pollAlways[frame] = nil
				ns.platePartsKept.heldOn[frame] = nil
			end)
		elseif crowd and part == "Debuffs" then
			EachPartFrame(unitFrame, "DebuffsAlone", Fade, level, ns.platePartsKept.Polled(unitFrame, part), unitFrame)
			EachPartFrame(unitFrame, "Crowd", Fade, crowd == "hide" and 0 or body,
				ns.platePartsKept.Polled(unitFrame, part), unitFrame)
		else
			EachPartFrame(unitFrame, part, Fade, level, ns.platePartsKept.Polled(unitFrame, part), unitFrame)
		end
	end
	-- (A level box faded away: the layout moves crowd control in beside the bar,
	-- where the game puts it with no box, and leaves the box out of Balanced.
	-- PlateLayout.lua, Style loaded. Audit 2026-11-25.)
	if ns.PlateLayoutLevelHidden then ns.PlateLayoutLevelHidden(plate, plate ~= personal and levelBox < 0.05) end
	-- (And the guild line under a name shown alone: PlateGuild.lua. It sits
	-- under our text, so it fades in with its new look.)
	ns.SetPlateGuild(plate, plate ~= personal and nameAlpha or 0, nameOnly and textShare[plate] or nil)
	if nameOnly or crossfading or questieIcons[plate] or (ns.plateQuestMarks.up and ns.plateQuestMarks.Held(plate)) then
		RefreshQuestIcon(plate)
	end
	-- (Better Blizz Plates' other icons: Support/BetterBlizzPlates.lua; nil without it.)
	if ns.RefreshPlateExtras then ns.RefreshPlateExtras(plate) end
	if next(held) then
		ns.platePartsKept.Sync()
	end
end

local function ApplyAll()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then
		return
	end
	local personal = PersonalPlate()
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		ApplyPlate(plate, personal)
	end
end
ApplyAll = ns.Profiled("Plate parts", ApplyAll)
function ns.ApplyAllPlates() ApplyAll() end -- (a kind's own values changed: PlateTypes.lua)
-- (One plate's parts again: its row's Look just changed. PlateRowLook.lua.)
function ns.ApplyPlateNow(plate)
	if plate then ApplyPlate(plate, PersonalPlate()) end
end
-- (Our own name on it drawn again in its new look.)
function ns.DirtyPlateName(plate)
	local text = plate and plate.UnitFrame and texts[plate.UnitFrame]
	if text then text.dirty = true end
end

-- Friendly players in Class colors: the game's own Use Class Color for Names
-- (Options > Nameplates) held on too, so the plates we don't fade to the name
-- show them in class colors as well. Held like any game setting of ours: yours
-- saved and put back, a change of yours in its Options wins. Only while Style
-- and the Name Style page's colors are on; tried again as a fight ends.
local HoldClassNames
do
	local CLASS_NAMES_SET = ns.CVarSet("Class color names", "Name Style page: friendly players in Class colors",
		{ secure = true, playerWins = true, values = { nameplateUseClassColorForFriendlyPlayerUnitNames = "1" } })
	local known
	HoldClassNames = function()
		if not ns.db then return end
		if known == nil then
			local ok, value = pcall(GetCVar, "nameplateUseClassColorForFriendlyPlayerUnitNames")
			known = ok and value ~= nil
		end
		if not known then return end
		local want = ns.NameStyleOn() and NameStyle(nil, "Colour") == true
			and NameStyle(nil, "Friends") == "class" and true or false
		ns.ApplyCVarSet(CLASS_NAMES_SET, want)
	end
	local holder = ns.TimedFrame("Plates/PlateParts.lua")
	holder:RegisterEvent("PLAYER_ENTERING_WORLD")
	holder:RegisterEvent("PLAYER_REGEN_ENABLED")
	holder:SetScript("OnEvent", function() HoldClassNames() end)
end

-- After a name style change (the Name Style page): our texts drawn anew.
function ns.RefreshPlateNameStyle()
	HoldClassNames()
	for _, text in pairs(texts) do
		text.dirty = true
	end
	ApplyAll()
end

-- Whether any part is faded (or still held from being faded).
local function AnyFaded()
	for _, part in ipairs(ns.PLATE_PARTS) do
		if (levels[part] or 1) < 1 then
			return true
		end
	end
	return next(held) ~= nil or next(bodyShare) ~= nil or next(kindParts.levels) ~= nil or kindParts.crowd ~= nil
		or (ns.PlateTypesOn and ns.PlateTypesOn()) or false
end

-- The class icon rows (ns.PLATE_CLASS_PARTS): our own icon left of a player's
-- health bar, where Duel Vision's badge goes (and giving way to it), friendly
-- and enemy players apart. Hidden unless ticked: in CineMode as its row says,
-- outside it only with Always ticked.
local CLASS_TEXTURE = "Interface\\TargetingFrame\\UI-Classes-Circles"
local plateClass = {} -- [plate] = { part = row, class = file name }, or false for no icon
local icons = {} -- [plate] = icon frame

-- What icon a plate's unit has, if any: players' only. (Players that can't be
-- attacked count as friendly.) nil: the game won't say (hidden from addons), so asked again next time.
local function ReadClass(plate)
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	if not unit or not Ask(UnitIsPlayer, unit) then
		return false
	end
	local ok, _, class = pcall(UnitClass, unit)
	if ok and not Known(class) then return nil end
	if not (ok and type(class) == "string" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) then
		return false
	end
	return { part = Ask(UnitCanAttack, "player", unit) and "ClassEnemy" or "ClassFriendly", class = class }
end

-- Our icon or mark for a plate, on the unit frame the plate has now. WoW Forever hands
-- unit frames from plate to plate (a pool), so one left on the frame it was made on drew
-- over another unit, and its own plate had none (Tools/offline/plateiconpoolmatrix.lua).
-- nil: the plate has no frame to put it on. Else the icon, and the new frame's bar when it
-- moved: its caller puts it on that bar. (One compare while nothing moved; an ns function,
-- as this file's main chunk is at Lua's 200 locals.)
function ns.PlateIconHome(plate, icon)
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return nil end
	if icon:GetParent() == unitFrame then return icon end
	local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
	icon:SetParent(unitFrame)
	icon:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
	return icon, bar
end

local function ClassIcon(plate)
	local icon = icons[plate]
	if icon then
		local was = icon:GetParent()
		local home, moved = ns.PlateIconHome(plate, icon)
		if moved then
			icon.bar, icon.spSize = moved, nil -- (placed again)
			if was.cinematicClassIcon == icon then was.cinematicClassIcon = nil end
			plate.UnitFrame.cinematicClassIcon = icon
			ns.PlacePlateIcons(plate)
		end
		return home
	end
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return nil end
	local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
	icon = CreateFrame("Frame", nil, unitFrame)
	icon.bar = bar
	icon:Hide() -- (its refresh shows it; made for a role icon to sit by, it stays hidden)
	icon:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
	icon.texture = icon:CreateTexture(nil, "OVERLAY")
	icon.texture:SetAllPoints()
	icon.texture:SetTexture(CLASS_TEXTURE)
	icons[plate] = icon
	-- (On the unit frame by name too: Plate Layout's Class icon part finds it there, PlateLayout.lua.)
	unitFrame.cinematicClassIcon = icon
	ns.PlacePlateIcons(plate)
	return icon
end

-- A plate's player's class and role, kept with the plate's (names' icons: NameIcons.lua); nil for none.
function ns.PlateUnitClass(plate)
	if plateClass[plate] == nil then plateClass[plate] = ReadClass(plate) end
	return plateClass[plate] and plateClass[plate].class or nil
end
-- How much of a plate's icons beside its bar show: as the rest of it; with icons beside its name, as the bar's own
-- name does, over the second half, once the name's have gone.
function ns.PlateIconShare(plate)
	local body = bodyShare[plate] or 1
	if body < 1 and nameShare[plate] and ns.NameHasIcons(plate) then return math.max(0, 2 * body - 1) end
	return body
end

-- Shows or hides a plate's class icon as its row and its unit say.
local function RefreshClass(plate)
	if not plate or not ns.Reachable(plate) then
		return
	end
	if plateClass[plate] == nil then
		plateClass[plate] = ReadClass(plate)
	end
	local info = plateClass[plate]
	local level = info and plate ~= PersonalPlate() and not ns.DuelBadgeShown(plate)
		and (levels[info.part] or 0) * ns.PlateIconShare(plate) or 0
	local icon = icons[plate]
	if level <= 0 then
		if icon then
			icon:Hide()
		end
		return
	end
	icon = ClassIcon(plate)
	if icon then
		ns.PlacePlateIcons(plate) -- (its spot and size: by its unit's kind, so asked each time)
		icon.texture:SetTexCoord(unpack(CLASS_ICON_TCOORDS[info.class]))
		icon:SetAlpha(level)
		icon:Show()
	end
end

-- The role icon rows (ns.PLATE_ROLE_PARTS): the game's role icon left of a
-- group member's health bar (the level box is on the right), further out
-- while the class icon or Duel Vision's badge is there. A row per role,
-- shown like the class icons. Only players with a role set have one.
local ROLE_TEXTURE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLES = {
	TANK = { role = "TANK", part = "RoleTank", coords = { 0, 19 / 64, 22 / 64, 41 / 64 } },
	HEALER = { role = "HEALER", part = "RoleHealer", coords = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 } },
	DAMAGER = { role = "DAMAGER", part = "RoleDamager", coords = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 } },
}
local plateRole = {} -- [plate] = an entry of ROLES, or false for no icon
local roleIcons = {} -- [plate] = icon frame
-- (A plate's class and role icon frames, if made: Heal Vision's tests.)
function ns.PlateIconFrames(plate) return icons[plate], roleIcons[plate] end

-- Where a plate's class icon sits, and how big it and the role icon are: just left
-- of the bar, or as Nameplate Layout's Class icon part says (ns.PlateLayoutIconSpot,
-- Forever with Style). The role icon sits by the class icon (RefreshRoleIcon), so it
-- goes with it. Set again only when it changed. Plate Layout calls it after a change.
-- (An ns function, not a local: this file's main chunk is at Lua's 200 locals.)
function ns.PlacePlateIcons(plate)
	local icon = plate and icons[plate]
	if not (icon and ns.db) then
		return
	end
	local spot, scale
	if ns.PlateLayoutIconSpot then
		spot, scale = ns.PlateLayoutIconSpot(plate)
	end
	scale = scale or 1
	local size = (ns.db.plateIconSize or 1) * scale -- (the Icons page's Size, times the part's)
	-- (Compared field by field, icon.sp1-sp5 and spSize: a key string made each time was garbage on every
	-- player's plate laid out. spot is Layout's one table, filled again each call: read now, not kept.)
	local p1, p2, p3, p4, p5
	if spot then p1, p2, p3, p4, p5 = spot[1], spot[2], spot[3], spot[4], spot[5] else p1 = "own" end
	if not (icon.spSize == size and icon.sp1 == p1 and icon.sp2 == p2 and icon.sp3 == p3 and icon.sp4 == p4
		and icon.sp5 == p5) then
		icon.sp1, icon.sp2, icon.sp3, icon.sp4, icon.sp5, icon.spSize = p1, p2, p3, p4, p5, size
		icon:SetSize(22 * size, 22 * size)
		icon:ClearAllPoints()
		if spot then
			icon:SetPoint(spot[1], spot[2], spot[3], spot[4], spot[5])
		else
			icon:SetPoint("RIGHT", icon.bar, "LEFT", -3, 0)
		end
	end
	icon.size = size
	local role = roleIcons[plate]
	if role then
		role:SetSize(18 * size, 18 * size)
	end
end

-- A plate's unit's role in your group, if it's a player with one. nil: the game won't say, as ReadClass.
local function ReadRole(plate)
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	if not unit or not UnitGroupRolesAssigned or not Ask(UnitIsPlayer, unit) then
		return false
	end
	local ok, role = pcall(UnitGroupRolesAssigned, unit)
	if ok and not Known(role) then return nil end
	return ok and ROLES[role] or false
end
function ns.PlateUnitRole(plate)
	if plateRole[plate] == nil then plateRole[plate] = ReadRole(plate) end
	return plateRole[plate] and plateRole[plate].role or nil
end

local function RoleIcon(plate)
	local icon = roleIcons[plate]
	if icon then
		local home, moved = ns.PlateIconHome(plate, icon)
		if moved then
			icon.bar = moved -- (its refresh places it each time)
		end
		return home
	end
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return nil end
	local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
	icon = CreateFrame("Frame", nil, unitFrame)
	icon:SetSize(18, 18)
	icon.bar = bar
	icon:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
	icon.texture = icon:CreateTexture(nil, "OVERLAY")
	icon.texture:SetAllPoints()
	icon.texture:SetTexture(ROLE_TEXTURE)
	roleIcons[plate] = icon
	return icon
end

-- Shows or hides a plate's role icon as its row and its unit say.
local function RefreshRoleIcon(plate)
	if not plate or not ns.Reachable(plate) then
		return
	end
	if plateRole[plate] == nil then
		plateRole[plate] = ReadRole(plate)
	end
	local role = plateRole[plate]
	local level = role and plate ~= PersonalPlate() and (levels[role.part] or 0) * ns.PlateIconShare(plate) or 0
	local icon = roleIcons[plate]
	if level <= 0 then
		if icon then
			icon:Hide()
		end
		return
	end
	icon = RoleIcon(plate)
	if icon then
		-- (By the class icon's spot, wherever Plate Layout puts it: left of it while it or Duel
		-- Vision's badge is up, else in its place. Its frame made, hidden, to sit by.)
		local classIcon = ClassIcon(plate)
		local beside = ns.DuelBadgeShown(plate) or (classIcon and classIcon:IsShown())
		local scale = ns.db.plateIconSize or 1 -- (the Icons page's Size)
		icon:ClearAllPoints()
		if classIcon then
			ns.PlacePlateIcons(plate) -- (its size with the class icon's)
			if beside then
				icon:SetPoint("RIGHT", classIcon, "LEFT", -3, 0)
			else
				icon:SetPoint("RIGHT", classIcon, "RIGHT", 0, 0)
			end
		else
			icon:SetSize(18 * scale, 18 * scale)
			icon:SetPoint("RIGHT", icon.bar, "LEFT", beside and -(22 * scale + 6) or -3, 0)
		end
		icon.texture:SetTexCoord(unpack(role.coords))
		icon:SetAlpha(level)
		icon:Show()
	end
end

-- The Quest Icon row: a golden exclamation mark left of the health bar of a
-- unit for a quest objective you haven't finished (ns.IsQuestMob), where
-- players' class icons go (quest mobs aren't players). Shown like the class
-- icons, its one box (Always) ticked on the Vision page's Quest Vision, whose
-- Enable and page switch it follows. On a plate showing just its name (Quest
-- Vision's Name), it's left of the name instead, fading with it. Quest
-- Vision's ! only shows it whatever the row says, and alone (no plate or
-- name to go by) on the middle of where the plate is.
local questIcons = {} -- [plate] = icon frame

local function QuestIcon(plate)
	local icon = questIcons[plate]
	if icon then
		local home, moved = ns.PlateIconHome(plate, icon)
		if moved then
			-- (Placed anew, with no glide from the last unit's spot.)
			icon.bar, icon.anchor, icon.x, icon.y, icon.glideX, icon.glideY = moved, nil, nil, nil, nil, nil
			ns.SetOnUpdate(icon, nil)
		end
		return home
	end
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return nil end
	local bar = unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame
	icon = CreateFrame("Frame", nil, unitFrame)
	icon:SetSize(20, 20)
	icon.bar = bar
	icon:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
	icon.texture = icon:CreateTexture(nil, "OVERLAY")
	icon.texture:SetAllPoints()
	ns.SetQuestMark(icon.texture)
	-- (Hidden mid-glide: put on its spot, so a reused plate's mark never glides from the last unit's.)
	ns.TimedSetScript("Plates/PlateParts.lua", icon, "OnHide", function(self)
		if self.glideX and type(self.x) == "number" then
			self.glideX, self.glideY = nil, nil
			ns.SetOnUpdate(self, nil)
			self:ClearAllPoints()
			self:SetPoint("CENTER", self.bar, "CENTER", self.x, self.y)
		end
	end)
	questIcons[plate] = icon
	return icon
end

-- A number a frame's method gives, if the game will say.
local function Measure(frame, method)
	local ok, a, b = pcall(frame[method], frame)
	if ok and type(a) == "number" and Known(a) and (b == nil or (type(b) == "number" and Known(b))) then
		return a, b
	end
end

-- Where a quest mark goes, its middle from the health bar's middle. Left of
-- the bar; left of the name shown alone (ours, else the game's: its middle
-- less half its words' width); alone, the bar's middle. Moving between them
-- as the plate does: with a kept name, from the name's spot to the bar's as
-- the rest of the plate (body) fills in; with a mark alone, from the middle
-- as the plate or name (shown, of mark) fades in. Each move takes the first
-- QUEST_MOVE of the fade (half: of 1.5 seconds, 0.75), eased, the
-- plate still fading in round it after. nil when the game won't say where
-- the bar or the name is.
local QUEST_MOVE = 0.5

local function QuestMove(share)
	local t = math.min(1, math.max(0, share / QUEST_MOVE))
	return t * t * (3 - 2 * t)
end

-- The game's icons that can sit left of the health bar (a rare or elite's
-- dragon, the raid marker): the quest mark goes left of any showing there.
local SIDE_ICONS = { "ClassificationFrame", "classificationIndicator", "RaidTargetFrame" }

-- (The quest mark's spot, to PlaceQuestIcon. In a do block, its helpers out
-- of the main chunk: it's at Lua's 200 locals. Tools/local-room.py.)
local PlaceQuestIcon
do
-- The quest mark's middle from the bar's middle, left of the bar and of any
-- side icon showing in its way (x, the start, is left of the bar alone).
-- Where the game won't say where things are (retail's plates: sizes, but no
-- spots): a side icon showing is taken to sit left of the bar where it's
-- anchored (its RIGHT to the bar's LEFT, offset as its anchor says, if the
-- game will say), the classification's dragon there even if it won't. Less
-- SIDE_ICON_TRIM: the clear edges round the dragon and the thin ! (tested on
-- retail: none left a wide gap, 16 overlapped).
local SIDE_ICON_TRIM = 9

-- Half the mark's width, as we set it (ns.SizeQuestMark; 20 till then, QuestIcon). Never
-- icon:GetWidth(): on a plate the game can keep that secret, and math on it stopped the
-- addon (a player on v2.1.74, B189).
local function HalfMark(icon)
	return (icon.markSize or 20) / 2
end

local function PastSideIconsBySize(icon, unitFrame, x)
	local barWidth = Measure(icon.bar, "GetWidth")
	if not barWidth then
		return x
	end
	for i, field in ipairs(SIDE_ICONS) do
		local frame = unitFrame[field]
		if Usable(frame) and Ask(frame.IsVisible, frame) and (Measure(frame, "GetAlpha") or 0) > 0 then
			local width = Measure(frame, "GetWidth")
			local ok, point, _, relative, offset = pcall(frame.GetPoint, frame, 1)
			local known = ok and Known(point) and Known(relative) and Known(offset)
			local left = known and type(point) == "string" and point:find("RIGHT")
				and type(relative) == "string" and relative:find("LEFT")
			if width and (left or (not known and i <= 2)) then
				offset = (left and type(offset) == "number") and offset or 0
				x = math.min(x, -(barWidth / 2 - offset + width + 2 + HalfMark(icon) - SIDE_ICON_TRIM))
			end
		end
	end
	return x
end

local function PastSideIcons(icon, unitFrame, x)
	local bar = icon.bar
	local barX = Measure(bar, "GetCenter")
	local barScale, scale = Measure(bar, "GetEffectiveScale"), Measure(icon, "GetEffectiveScale")
	if not (barX and barScale and scale) then
		return PastSideIconsBySize(icon, unitFrame, x)
	end
	barX = barX * barScale
	local reach = barX + (x - HalfMark(icon)) * scale -- (the mark's left, on screen)
	for _, field in ipairs(SIDE_ICONS) do
		local frame = unitFrame[field]
		if Usable(frame) and Ask(frame.IsVisible, frame) and (Measure(frame, "GetAlpha") or 0) > 0 then
			local left, right = Measure(frame, "GetLeft"), Measure(frame, "GetRight")
			local own = Measure(frame, "GetEffectiveScale")
			if left and right and own then
				left, right = left * own, right * own
				-- (In the mark's way: from its left to the bar's middle.)
				if right > reach and left < barX then
					x = math.min(x, (left - barX) / scale - 2 - HalfMark(icon))
				end
			end
		end
	end
	return x
end

-- The line the mark goes by instead of the name: a title shown alone (its
-- name there, see-through: the mark sat up and left of the title, by a name
-- nobody saw, run qf554 2026-12-26), or a service icon in front of the name.
local function LineForMark(plate, body, kept)
	if not kept or body >= 0.5 or not ns.PlateLine2Text then return nil end
	local line = ns.PlateLine2Text(plate)
	return line and ((textShare[plate] or 1) < 0.5 or line.iconFront) and line or nil
end

local function QuestIconSpot(icon, plate, body, kept, shown, mark)
	if LineForMark(plate, body, kept) then return nil, nil, true end
	local half = HalfMark(icon)
	local width = Measure(icon.bar, "GetWidth")
	if not width then
		icon.spotMiss = "bar width unreadable"
		return nil
	end
	local x, y = PastSideIcons(icon, plate.UnitFrame, -(width / 2 + 3 + half)), 0
	if kept and body < 1 then
		local barX, barY = Measure(icon.bar, "GetCenter")
		local unitFrame = plate.UnitFrame
		local text = texts[unitFrame]
		local left, nameY, nameFrame
		if text and text.drawn then
			left = Measure(text, "GetLeft")
			nameY = select(2, Measure(text, "GetCenter"))
			nameFrame = text
		elseif Usable(unitFrame.name) then
			local nameX, centreY = Measure(unitFrame.name, "GetCenter")
			local words = Measure(unitFrame.name, "GetStringWidth")
			left, nameY = nameX and words and nameX - words / 2, centreY
			nameFrame = unitFrame.name
		end
		-- (The name is drawn at its own scale: Fixed size and the name's
		-- counter set one other than the bar's. Its spot taken to the mark's
		-- scale, or the mark sat far off the name (the user, 2026-12-23, a name
		-- shown alone). Scales unreadable: as they were.)
		if left and nameFrame and barX then
			local nameScale = Measure(nameFrame, "GetEffectiveScale")
			local barScale, iconScale = Measure(icon.bar, "GetEffectiveScale"), Measure(icon, "GetEffectiveScale")
			if nameScale and barScale and iconScale and iconScale > 0 then
				left = (left * nameScale - barX * barScale) / iconScale + barX
				if nameY and barY then
					nameY = (nameY * nameScale - barY * barScale) / iconScale + barY
				end
			end
		end
		-- (A name the game won't measure (a secret one on Forever): its part
		-- of the move left out, the bar's spot kept, so the mark still slides
		-- from the middle. Giving up here dropped it to the fallback anchors,
		-- in the middle until it jumped left of the bar.)
		if barX and left and nameY then
			local nameX = left - 2 - half - barX
			local t = QuestMove(body)
			x, y = nameX + (x - nameX) * t, (nameY - barY) * (1 - t)
		else
			icon.spotMiss = ("bar=%s nameLeft=%s nameY=%s textShown=%s"):format(tostring(barX), tostring(left),
				tostring(nameY), tostring(text and text.drawn))
			-- (Forever's plate regions can't be measured, our name included
			-- (rule forever.plate.region-restricted): with just the name showing
			-- the bar's spot is far from it, the mark up and left of the name
			-- (the user, 2026-12-23, run qc6bf: bar centre unreadable, spot
			-- -116, name elsewhere). Anchored to our name instead, which the
			-- game allows: PlaceQuestIcon's third answer.)
			if body < 0.5 and text and text.drawn then
				return nil, nil, true
			end
		end
	end
	if mark > 0 then
		local t = QuestMove(shown / mark)
		x, y = x * t, y * t
	end
	return x, y
end

ns.QuestIconSpot = QuestIconSpot -- (Tools/offline/questiconscale.lua, Dev/QuestMarkSpotTest.lua)

-- Each frame while a quest mark glides: closes in on its spot (icon.x, .y)
-- from where it's drawn (glideX, glideY), eased out: about 95% of the way in
-- half a second (rate 6 a second); there, its loop stops. (On ns: this
-- file's main chunk is near Lua's 200 locals.)
function ns.GlideQuestIcon(icon, elapsed)
	local goalX, goalY = icon.x, icon.y
	local x, y = icon.glideX, icon.glideY
	if type(goalX) ~= "number" or type(x) ~= "number" or not icon:IsShown() then
		icon.glideX, icon.glideY = nil, nil
		ns.SetOnUpdate(icon, nil)
		return
	end
	local step = 1 - math.exp(-6 * math.min(elapsed, 0.1))
	x, y = x + (goalX - x) * step, y + (goalY - y) * step
	if math.abs(goalX - x) < 0.5 and math.abs(goalY - y) < 0.5 then
		x, y = goalX, goalY
		icon.glideX, icon.glideY = nil, nil
		ns.SetOnUpdate(icon, nil)
	else
		icon.glideX, icon.glideY = x, y
	end
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", icon.bar, "CENTER", x, y)
end

-- Puts a quest mark in its spot. (Where the game won't say where things
-- are: anchored to them, so it jumps between them.)
function PlaceQuestIcon(icon, plate, body, kept, shown, mark)
	local x, y, byName = QuestIconSpot(icon, plate, body, kept, shown, mark)
	local anchor
	if x then
		x, y, anchor = math.floor(x + 0.5), math.floor(y + 0.5), icon.bar
	elseif not byName and type(icon.x) == "number" and icon.anchor == icon.bar and icon:IsShown() then
		return -- (unreadable for a moment: kept where it was, not jumped to the fallback spots)
	else
		local text = kept and body < 0.5 and texts[plate.UnitFrame]
		anchor = LineForMark(plate, body, kept) or (text and text.drawn) and text or icon.bar
		x, y = mark > shown and "alone" or "left", 0
	end
	if icon.anchor == anchor and icon.x == x and icon.y == y then
		return
	end
	-- (A measured spot, the mark already showing at one: it glides there, so
	-- a spot that jumps (the name popping in, a fade too quick for its share
	-- of it) is still one smooth move. See GlideQuestIcon.)
	local glide = type(x) == "number" and type(icon.x) == "number" and icon.anchor == icon.bar and icon:IsShown()
	local fromX, fromY = icon.x, icon.y
	icon.anchor, icon.x, icon.y = anchor, x, y
	if glide then
		icon.glideX, icon.glideY = icon.glideX or fromX, icon.glideY or fromY
		ns.SetOnUpdate(icon, ns.GlideQuestIcon)
		return
	end
	icon.glideX, icon.glideY = nil, nil
	ns.SetOnUpdate(icon, nil)
	icon:ClearAllPoints()
	if x == "alone" then
		icon:SetPoint("CENTER", icon.bar, "CENTER")
	elseif x == "left" then
		icon:SetPoint("RIGHT", anchor, "LEFT", anchor == icon.bar and -3 or -2, 0)
	else
		icon:SetPoint("CENTER", anchor, "CENTER", x, y)
	end
end
ns.PlaceQuestIcon = PlaceQuestIcon -- (Dev/QuestMarkSpotTest.lua)
end

-- Whether the game's own icon shows over the unit: soft targeting's (speech
-- bubbles over someone to talk to, a gear...), on the plate's SoftTargetFrame
-- or, for the soft interact pick with its icon setting on, drawn in the world.
-- Our mark steps aside for it. Unreadable counts as no. (The frame stays
-- shown on every plate: it's its Icon the game shows or hides.)
-- (Retail's speech bubbles over a campaign NPC with something to say for a
-- quest can't be read, from the plate or the cursor (tested): both show.)
local function GameIconShows(plate, unit)
	local frame = plate.UnitFrame and plate.UnitFrame.SoftTargetFrame
	if type(frame) == "table" and ns.Reachable(frame) then
		frame = type(frame.Icon) == "table" and frame.Icon or frame
	end
	if type(frame) == "table" and frame.IsVisible and ns.Reachable(frame) then
		local okShown, shown = pcall(frame.IsVisible, frame)
		local okAlpha, alpha = pcall(frame.GetEffectiveAlpha, frame)
		if okShown and Known(shown) and shown and okAlpha and type(alpha) == "number" and Known(alpha)
			and alpha > 0.05 then
			return true
		end
	end
	if not (UnitIsUnit and Ask(UnitIsUnit, unit, "softinteract")) or GetCVar("SoftTargetIconInteract") ~= "1" then
		return false
	end
	local mode = tonumber(GetCVar("SoftTargetInteract")) or 0
	local pad = ns.IsGamePadOn and ns.IsGamePadOn() or false
	return mode == 3 or (mode == 1 and pad) or (mode == 2 and not pad)
end

-- For /cine debug questmob: what GameIconShows sees on the unit's plate.
function ns.DescribeGameIcon(unit)
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not (ok and plate) then
		return "game icon: no plate"
	end
	local function State(frame)
		if type(frame) ~= "table" or not ns.Reachable(frame) then
			return tostring(frame and "forbidden" or nil)
		end
		local okS, shown = pcall(frame.IsShown, frame)
		local okV, visible = pcall(frame.IsVisible, frame)
		local okA, alpha = pcall(frame.GetEffectiveAlpha, frame)
		local okT, atlas = pcall(function() return frame.GetAtlas and frame:GetAtlas() end)
		local okF, file = pcall(function() return frame.GetTexture and frame:GetTexture() end)
		local function V(good, value)
			return good and Known(value) and tostring(value) or (good and "secret" or "err")
		end
		return ("shown=%s visible=%s alpha=%s atlas=%s file=%s"):format(V(okS, shown), V(okV, visible),
			V(okA, alpha), V(okT, atlas), V(okF, file))
	end
	local frame = plate.UnitFrame and plate.UnitFrame.SoftTargetFrame
	local icon = type(frame) == "table" and ns.Reachable(frame) and frame.Icon
	local icons = questIcons[plate]
	return ("game icon: shows=%s | SoftTargetFrame %s | its Icon %s | softinteract=%s softfriend=%s"
		.. " | SoftTargetInteract=%s SoftTargetIconInteract=%s SoftTargetIconFriend=%s | questie icon=%s"
		.. " | our mark shown=%s alpha=%s"):format(
		tostring(GameIconShows(plate, unit)), State(frame), State(icon),
		tostring(Ask(UnitIsUnit, unit, "softinteract")), tostring(Ask(UnitIsUnit, unit, "softfriend")),
		tostring(GetCVar("SoftTargetInteract")), tostring(GetCVar("SoftTargetIconInteract")),
		tostring(GetCVar("SoftTargetIconFriend")), tostring(ns.QuestieMarks(unit)), tostring(icons and icons:IsShown()),
		tostring(icons and icons:GetAlpha()))
end

-- Questie's objective icon on a plate: a frame of its own on the plate, held
-- by the plate's LEFT edge (its nameplateX/Y), so far left of a name shown
-- alone, or floating by itself where the plate is faded out. We place it
-- instead, whatever our own quest mark settings: where our mark would go
-- (left of the bar, or of the name shown alone), drifting to the middle of
-- where the plate is as the plate fades out. Where our mark shows too, Quest
-- Vision's Questie's icons picks: ours (Questie's made see-through under it)
-- or both (Questie's beside ours); with Questie's winning ours stays off.
-- Otherwise its fade stays its own. Found among the plate's children (its frame has
-- .Icon and .lastIcon) a frame after the plate comes (Questie makes it then);
-- it goes back on its own anchor as it hides (Questie reuses its frames).
local function QuestieIcon(plate)
	local frame = questieIcons[plate]
	if frame and frame:GetParent() == plate and frame:IsShown() and frame.lastIcon then
		return frame
	end
	questieIcons[plate] = nil
end
-- (The children as arguments, not a table, and no closure: made per plate
-- per look, 40 plates twice a second, ~14 KB/s. Tools/perf/ledger.md.)
local function PickQuestieIcon(plate, ok, ...)
	if not ok then return nil end
	for i = 1, select("#", ...) do
		local child = select(i, ...)
		if ns.Reachable(child) and rawget(child, "lastIcon") and rawget(child, "Icon")
			and child:IsShown() then
			questieIcons[plate] = child
			return child
		end
	end
end
local function FindQuestieIcon(plate)
	return PickQuestieIcon(plate, pcall(plate.GetChildren, plate))
end
ns.FindQuestieIconNow = FindQuestieIcon -- (tests: Tools/offline/questieicon.lua)
-- (anchorOnly: back on its own anchor, its alpha left as it is.)
local function ReleaseQuestieIcon(frame, anchorOnly)
	if not frame then
		return
	end
	if frame.cineHidden and anchorOnly ~= true then
		frame.cineHidden = nil
		frame:SetAlpha(1)
	end
	if not frame.cineMoved then
		return
	end
	frame.cineMoved, frame.cinePoint = nil, nil
	local profile = _G.Questie and _G.Questie.db and _G.Questie.db.profile
	frame:ClearAllPoints()
	frame:SetPoint("LEFT", profile and profile.nameplateX or -17, profile and profile.nameplateY or -7)
end
-- (stay: Addon Support's Move Questie's nameplate icons off: left on its own
-- anchor, only made see-through under ours.)
local function PinQuestieIcon(frame, icon, beside, hidden, stay)
	if not frame.cineHooked then
		frame.cineHooked = true
		frame:HookScript("OnHide", function(self) ReleaseQuestieIcon(self) end)
	end
	if (hidden or nil) ~= frame.cineHidden then
		frame.cineHidden = hidden or nil
		frame:SetAlpha(hidden and 0 or 1)
	end
	if stay then
		ReleaseQuestieIcon(frame, true)
		return
	end
	local point = beside and "RIGHT" or "CENTER"
	if frame.cineMoved == icon and frame.cinePoint == point then
		return
	end
	frame.cineMoved, frame.cinePoint = icon, point
	frame:ClearAllPoints()
	if beside then
		frame:SetPoint("RIGHT", icon, "LEFT", -2, 0)
	else
		frame:SetPoint("CENTER", icon, "CENTER")
	end
end

-- For /cine debug questmob: Questie's icon on the unit's plate and where it is.
function ns.DescribeQuestieIcon(unit)
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not (ok and plate) then
		return "questie: no plate", ""
	end
	local found = {}
	local okKids, children = pcall(function() return { plate:GetChildren() } end)
	for _, child in ipairs(okKids and children or {}) do
		if ns.Reachable(child) and rawget(child, "lastIcon") ~= nil then
			local okPoint, point, rel, relPoint, x, y = pcall(child.GetPoint, child, 1)
			found[#found + 1] = ("shown=%s alpha=%s ours=%s pinned=%s point=%s %s %s %s %s"):format(
				tostring(child:IsShown()), tostring(child:GetAlpha()), tostring(questieIcons[plate] == child),
				tostring(child.cinePoint), tostring(okPoint and point),
				tostring(rel == plate and "plate" or rel == questIcons[plate] and "ourMark" or rel),
				tostring(relPoint), tostring(x), tostring(y))
		end
	end
	local icon = questIcons[plate]
	return "questie: " .. (#found > 0 and table.concat(found, " ; ") or "no Questie icon on the plate"),
		("questie plate: body=%s name=%s mark=%s, our mark shown=%s alpha=%s spot=%s,%s last miss=%s, questie wins=%s"):format(
			tostring(bodyShare[plate]), tostring(nameShare[plate]), tostring(markShare[plate]),
			tostring(icon and icon:IsShown()), tostring(icon and icon:GetAlpha()), tostring(icon and icon.x),
			tostring(icon and icon.y), tostring(icon and icon.spotMiss), tostring(ns.QuestieMarks(unit)))
end

function RefreshQuestIcon(plate)
	if not plate or not ns.Reachable(plate) then
		return
	end
	-- (Showing just its name: as far as the name shows. See ApplyPlate.)
	local body, kept = bodyShare[plate] or 1, nameShare[plate]
	local nameOnly = kept ~= nil and body < 0.5
	local share = nameOnly and kept * (1 - 2 * body) * (sight[plate] or 1) or body
	local mark = markShare[plate] or 0
	local level = math.max(levels.QuestIcon or 0, ns.QuestMarkLevel and ns.QuestMarkLevel() or 0)
		* math.max(share, mark)
	local icon = questIcons[plate]
	local personal = plate == PersonalPlate()
	local unit = not personal and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)) or nil
	-- (Questie's parts only with it in: ns.AddonUp.)
	local questieUp = ns.AddonUp("Questie")
	local questie = not personal and questieUp and QuestieIcon(plate)
	local stay = questie and ns.Setting("questieMoveIcons") == false
	-- (EnhanceQoL's or Better Blizz Plates' quest mark: held while Addon
	-- Support moves it. floats: it stays up with the plate faded out.)
	local theirs, floats = false, false
	if not personal and ns.plateQuestMarks.up then theirs, floats = ns.plateQuestMarks.Showing(plate) end
	-- (Its strength: the name's while that shows alone, then the bar's, from
	-- nothing at the change so it never jumps from one spot to the other.)
	local theirShare = (nameOnly or kept == nil) and share or math.max(0, 2 * body - 1)
	-- (OneMoreQuest's lines on the plate, its Addon Conflicts row picked
	-- theirs: Support/OneMoreQuest.lua. Only with it in.)
	if level > 0 and (not (unit and ns.IsQuestMob(unit)) or GameIconShows(plate, unit)
		or (questieUp and ns.QuestieMarks(unit))
		or (ns.OneMoreQuestMarks and ns.AddonUp("OneMoreQuest") and ns.OneMoreQuestMarks(unit))) then
		level = 0
	end
	if level <= 0 and (not questie or stay) and not (theirs and (floats or nameOnly)) then
		-- (The bar's there: on the addon's own spot, by its own settings.)
		if theirs then ns.plateQuestMarks.Pin(plate, nil, false, theirShare, false) end
		-- (Not moved: left as Questie has it, ours not needed to hold it.)
		if stay then
			ReleaseQuestieIcon(questie)
		end
		if icon then
			icon:Hide()
		end
		return
	end
	icon = QuestIcon(plate)
	if not icon then
		return
	end
	-- (Its look by the unit: enemy, friendly, or the "in progress" mark. See QuestMobs. Its size by the look and the
	-- page's Size: the spot below goes by the icon's width.)
	ns.SizeQuestMark(icon.texture, icon)
	ns.SetQuestMark(icon.texture, unit)
	-- (Theirs by a name shown alone goes just where ours would, ours at nothing there.)
	if level > 0 or (theirs and not floats and (not questie or stay)) then
		-- (What shows of the plate for the slide from the middle: the name alone's
		-- share drops as the bar fills in, so the bar's own counts too, or the
		-- mark slid back to the middle and jumped out again at the switch.)
		PlaceQuestIcon(icon, plate, body, kept, nameOnly and math.max(share, body) or share, mark)
		icon:SetAlpha(level)
	else
		-- (Only there to hold Questie's icon: to the middle as the bar goes,
		-- faded by its Health row or the plate's fade, and there at once on a
		-- plate with nothing drawn, its bar hidden by the game, as with enemy
		-- plates turned off: the plate's still made. A name shown alone keeps
		-- it left of the name.)
		if not nameOnly then
			share = (levels.Health or 1) * body
		end
		-- (And the plate's own fade: Effects' SetPlateAlpha fades its unit
		-- frame, which Questie's icon isn't on, so a faded-out plate left it
		-- floating left of a bar no one sees. Out: over the unit; in: left.)
		share = share * (plate.UnitFrame and plate.UnitFrame.cinematicAlpha or 1)
		if ns.Flag(icon.bar:IsVisible()) == false then
			share = 0
		end
		PlaceQuestIcon(icon, plate, body, kept, share, math.max(mark, 1 - share))
		icon:SetAlpha(ns.questiePinView and 1 or 0)
	end
	icon:Show()
	if questie then
		local both = level > 0 and ns.QuestieIconsMode and ns.QuestieIconsMode() == "both"
		PinQuestieIcon(questie, icon, both, level > 0 and not both, stay)
	end
	if theirs then
		-- (Under our own mark where that shows: two "!" marks in one spot.)
		ns.plateQuestMarks.Pin(plate, icon, level > 0, theirShare, nameOnly)
	end
end

-- For another addon's icon on a plate: how much of the bar shows, how strong
-- an icon by the bar or the name is (the name's while that shows alone, then
-- the bar's, from nothing at the change, as a quest mark's above), and, with
-- only the name showing, the text you see (nil with the bar there).
function ns.PlateExtraShares(plate)
	local body, kept = bodyShare[plate] or 1, nameShare[plate]
	if kept == nil then return body, body, nil end
	if body >= 0.5 then return body, 2 * body - 1, nil end
	local unitFrame = plate.UnitFrame
	local text = texts[unitFrame]
	local line = (textShare[plate] or 1) < 0.5 and ns.PlateLine2Text and ns.PlateLine2Text(plate)
	return body, kept * (1 - 2 * body) * (sight[plate] or 1), line or text and text.drawn and text or unitFrame.name
end

-- Other addons' quest marks on plates (EnhanceQoL's, Better Blizz Plates'):
-- held on our spot by Plates/PlateQuestMarks.lua, refreshed from there too.
ns.RefreshPlateQuestMark = RefreshQuestIcon

-- /cine debug questiepin: shows the spot Questie's icon is pinned to as a
-- quest mark (again to hide it), and what each Questie icon we hold is on.
function ns.ToggleQuestiePinView()
	ns.questiePinView = not ns.questiePinView
	local lines = {}
	for plate, frame in pairs(questieIcons) do
		RefreshQuestIcon(plate)
		local okN, count = pcall(frame.GetNumPoints, frame)
		local okP, _, rel = pcall(frame.GetPoint, frame, 1)
		local spot = questIcons[plate]
		lines[#lines + 1] = ("pinned=%s shown=%s points=%s on=%s plateFade=%s body=%s spot=%s,%s move=%s"):format(
			tostring(frame.cinePoint), tostring(frame:IsShown()), okN and tostring(count) or "restricted",
			okP and (rel == questIcons[plate] and "our spot" or rel == plate and "plate" or tostring(rel)) or "restricted",
			tostring(plate.UnitFrame and plate.UnitFrame.cinematicAlpha or 1), tostring(bodyShare[plate] or 1),
			tostring(spot and spot.x), tostring(spot and spot.y), tostring(ns.Setting("questieMoveIcons")))
	end
	return (ns.questiePinView and "our spot shown as a quest mark" or "our spot hidden again") .. "; "
		.. (#lines > 0 and table.concat(lines, " | ") or "no Questie icons held")
end

-- A plate's fade changed (Effects' SetPlateAlpha): Questie's icon on it slides
-- with it, from over the unit (faded out) to left of the bar (shown).
function ns.QuestiePlateFaded(plate, alpha)
	local frame = questieIcons[plate]
	if frame and frame.cinePlateAlpha ~= alpha then
		frame.cinePlateAlpha = alpha
		RefreshQuestIcon(plate)
	elseif not frame and ns.plateQuestMarks.up then
		ns.plateQuestMarks.PlateFaded(plate, alpha)
	end
end

-- A new plate: Questie puts its icon on as it comes, so looked for a frame on.
function ns.FindQuestieIconSoon(plate)
	ns.TimedAfter("Plates/PlateParts.lua", 0, function()
		if FindQuestieIcon(plate) then
			RefreshQuestIcon(plate)
		end
	end)
end

-- The Target Arrow row: a mark on your target's plate, for when no target
-- frame shows what you've targeted (Pure Cinema), and on your focus's and
-- the one under the mouse. Shown like the class icons, but not faded with
-- the plate: one faded right out, or showing just its name, still has it. It
-- hides with the plate. Its look is the Style hub's Target Indicator page's,
-- a row for each kind: an arrow, chevron or diamond over the plate (clear of
-- the name), a glow behind its health bar, brackets, carets or corners round
-- it, or a line under it; colored, sized, raised and moving as that page says.
-- (Media/make_target_arrow.py and make_target_marks.py)
local ARROW_ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\"
local ARROW_OVER = { arrow = "TargetArrow", chevron = "TargetChevron", diamond = "TargetDiamond" }
local ARROW_SIDES = { brackets = "TargetBracket", carets = "TargetCaret" }
-- The corners' texture coordinates: top left as drawn, the others mirrored.
local CORNERS = {
	{ "TOPLEFT", -1, 1, 0, 1, 0, 1 }, { "TOPRIGHT", 1, 1, 1, 0, 0, 1 },
	{ "BOTTOMLEFT", -1, -1, 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, -1, 1, 0, 1, 0 },
}
local GOLD = { 1, 0.82, 0 }
local arrows = {} -- [plate] = arrow frame

-- A mark setting for a row (the Style hub's Nameplates page, see Core's
-- DEFAULTS): your target's are targetArrow<key>, the others' <id>Mark<key>,
-- but for Also color's, <id>Color<part> for every row.
-- Aggro on you (and its other rows) goes by your target's height, its look
-- too while its own style is "same", and its color while its color is.
-- A setting a row hasn't got: the same row's without its number, then
-- without its Distance, then its kind's (targetEnemyPast402,
-- targetEnemyPast40, targetEnemy, target: Core's MarkRowBase).
local AGGRO_COLOR_KEYS = { Color = true, R = true, G = true, B = true }
local function MarkParent(kind)
	local base, reaction, copy, distance = ns.MarkRowBase(kind)
	if copy then
		return base .. (reaction or "") .. (distance or "")
	end
	if distance then
		return base .. (reaction or "")
	end
	return reaction and base or nil
end
local function OwnSetting(key, kind)
	local value
	-- (Its Also color ticks: <id>ColorName, ColorBar and ColorBorder.)
	if key == "ColorName" or key == "ColorBar" or key == "ColorBorder" then
		value = Style(kind .. key)
	elseif kind == "target" then
		value = Style("targetArrow" .. key)
	else
		value = Style(kind .. "Mark" .. key)
	end
	if value == nil then
		local parent = MarkParent(kind)
		if parent then return OwnSetting(key, parent) end
	end
	return value
end
local function ArrowSetting(key, kind)
	kind = kind or "target"
	local base = ns.MarkRowBase(kind)
	if base == "aggro" and (key == "Y" or key == "BareY"
		or AGGRO_COLOR_KEYS[key] and OwnSetting("Color", kind) == "same") then
		kind, base = "target", "target"
	end
	local value = OwnSetting(key, kind)
	if base == "aggro" and key == "Style" and value == "same" then
		return Style("targetArrowStyle")
	end
	-- (The unit under the mouse: just the marks over its plate. Round it or
	-- under it, they hang in the air where its plate is hidden.)
	if base == "mouseover" and key == "Style" and not (ARROW_OVER[value] or value == "none") then
		return ns.DEFAULTS.mouseoverMarkStyle
	end
	return value
end
ns.TargetMarkSetting = ArrowSetting
ns.TargetMarkOwn = OwnSetting -- (as set, "same" and all: for copying a row)

-- Whose Also color a row's plate takes: its own, or an aggro row's while
-- it's your target's (AlsoSame), your target's ticks in your target's color.
local function TintKind(kind)
	if ns.MarkRowBase(kind) == "aggro" and OwnSetting("AlsoSame", kind) then
		return "target"
	end
	return kind
end
ns.TargetMarkTintKind = TintKind

-- A row's plate color (PlateColor): "-" none, the next fitting row's
-- (PlateLook); "game" the game's, whatever the rows below say; "same" its
-- mark's; "gold", "reaction", "class" or "custom" (PlateR, G, B).
local function PlateHow(kind)
	-- (The Default row paints nothing, 2026-11-16: under every row, one color
	-- would take each plate's own away, hostile, neutral or friendly.)
	if kind == "others" then return "-" end
	return ArrowSetting("PlateColor", kind) or "-"
end
local PLATE_PASS = { ["-"] = true, game = true }
-- Whether a row's plate color ticks a part (ColorName, ColorBar, ColorBorder)
-- and colors it: not on "-" or the game's (the page hides the ticks then).
local function AlsoOn(key, kind)
	return ArrowSetting(key, kind) and not PLATE_PASS[PlateHow(kind)] or false
end
ns.TargetMarkAlso = AlsoOn
ns.TargetPlateHow = PlateHow

-- Red, yellow or green by how a unit sees you (hostile: no unit, the preview).
local function ReactionColour(unit)
	local ok, reaction = pcall(UnitReaction, unit or "", "player")
	reaction = ok and Known(reaction) and type(reaction) == "number" and reaction or 2
	if reaction >= 5 then
		return 0, 1, 0
	elseif reaction == 4 then
		return 1, 1, 0
	end
	return 1, 0.1, 0.1
end

-- A colour for a unit (nil: the preview's, a hostile NPC) by how (gold,
-- reaction, class or custom: r, g, b).
local function ColourBy(how, unit, r, g, b)
	if how == "custom" then
		return r, g, b
	elseif how == "class" and unit then
		-- (By GUID: Forever's UnitIsPlayer can say no for a player.)
		local okGuid, guid = pcall(UnitGUID, unit)
		local ok, _, class = pcall(UnitClass, unit)
		local colour = okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-")
			and ok and Known(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if colour then
			return colour.r, colour.g, colour.b
		end
	end
	if how == "reaction" or how == "class" then
		return ReactionColour(unit)
	end
	return unpack(GOLD)
end
-- Default's colors, one per kind of unit (Nameplate Style's Colors part, the mock,
-- 2026-11-25: "how does picking class make sense when you still have NPCs out there?"):
-- plateKindColor_<kind> "game" (left alone), "class" (players), "theme" (the main
-- theme's accent) or "custom" (its R, G, B); and the name's, plateNameColor "game",
-- "same" (its bar's) or "custom". Under every row: a plate no row colors takes these.
ns.PLATE_UNIT_KINDS = { "enemyPlayers", "friendlyPlayers", "hostileNpcs", "neutralNpcs", "friendlyNpcs", "tapped" }
-- (Which kind a unit is: not your kill first, then players by side, NPCs by reaction.)
-- (On ns, not a local: this file's main chunk is at Lua's 200 locals.)
ns.PlateKinds = {}
function ns.PlateKinds.Unit(unit)
	if not unit then return "hostileNpcs" end
	if Ask(UnitIsTapDenied, unit) then return "tapped" end
	local okGuid, guid = pcall(UnitGUID, unit)
	if okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-") then
		return Ask(UnitCanAttack, "player", unit) and "enemyPlayers" or "friendlyPlayers"
	end
	local ok, reaction = pcall(UnitReaction, unit, "player")
	reaction = ok and Known(reaction) and type(reaction) == "number" and reaction or 2
	if reaction >= 5 then return "friendlyNpcs" elseif reaction == 4 then return "neutralNpcs" end
	return "hostileNpcs"
end
ns.PlateUnitKind = ns.PlateKinds.Unit
-- A kind's color (nil: the game's). kind: a unit's, or given (the preview's sample).
-- (class: a preview's player with no unit, its class given: PlateRowLook.lua's samples.)
function ns.PlateKinds.Colour(unit, kind, givenClass)
	kind = kind or ns.PlateKinds.Unit(unit)
	local key = "plateKindColor_" .. kind
	local how = Style(key) or "game"
	if how == "class" then
		if givenClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[givenClass] then
			local c = RAID_CLASS_COLORS[givenClass]
			return c.r, c.g, c.b
		end
		local ok, _, class = pcall(UnitClass, unit or "")
		local colour = ok and Known(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if colour then return colour.r, colour.g, colour.b end
		return nil
	elseif how == "theme" then
		local theme = ns.ActiveStyleTheme and ns.ActiveStyleTheme()
		local accent = theme and theme.menu and theme.menu.accent
		if accent then return accent[1], accent[2], accent[3] end
		return nil
	elseif how == "custom" then
		return Style(key .. "R") or 1, Style(key .. "G") or 1, Style(key .. "B") or 1
	end
	return nil
end
ns.PlateKindColour = ns.PlateKinds.Colour
-- (A kind of plate's own name color first, while any has one: PlateTypes.lua.)
ns.PlateKinds.TYPES = { hostileNpcs = "hostile", neutralNpcs = "neutral", friendlyNpcs = "friendly",
	enemyPlayers = "player", friendlyPlayers = "player" }
function ns.PlateKinds.NameValue(own, key)
	local value = own and ns.PlateTypeOwn(own, key)
	if value == nil then value = Style(key) end
	return value
end
function ns.PlateKinds.Name(unit, kind, givenClass)
	local Value, own = ns.PlateKinds.NameValue, nil
	if ns.PlateTypesOn and ns.PlateTypesOn() then
		own = ns.PlateKinds.TYPES[kind or ""] or (unit and ns.PlateLayoutKindOf and ns.PlateLayoutKindOf(unit)) or nil
	end
	local how = Value(own, "plateNameColor") or "game"
	if how == "same" then return ns.PlateKinds.Colour(unit, kind, givenClass) end
	if how == "custom" then
		return Value(own, "plateNameColorR") or 1, Value(own, "plateNameColorG") or 1, Value(own, "plateNameColorB") or 1
	end
	return nil
end
ns.PlateNameColour = ns.PlateKinds.Name
-- (Whether any of them is set: none, and nothing of this runs.)
function ns.PlateKinds.On()
	if not ns.db or not ns.StyleOn or not ns.StyleOn("handlePlateStyle") then return false end
	if (Style("plateNameColor") or "game") ~= "game" then return true end
	if ns.PlateTypeAny and ns.PlateTypeAny("plateNameColor") then return true end
	for _, kind in ipairs(ns.PLATE_UNIT_KINDS) do
		if (Style("plateKindColor_" .. kind) or "game") ~= "game" then return true end
	end
	return false
end
ns.PlateDefaultColoursOn = ns.PlateKinds.On
-- A kind's Fade (nil: none): { r, g, b } it fades into, or { mode = "darker"/"lighter" }.
function ns.PlateKindFade(unit, kind)
	if not (ns.db and ns.StyleOn and ns.StyleOn("handlePlateStyle")) then return nil end
	kind = kind or ns.PlateKinds.Unit(unit)
	local key = "plateKindFade_" .. kind
	local how = Style(key) or "none"
	if how == "darker" or how == "lighter" then return { mode = how } end
	if how == "custom" then return { Style(key .. "R") or 0.1, Style(key .. "G") or 0.1, Style(key .. "B") or 0.1 } end
	return nil
end

-- The arrow's colour for a unit, by its kind's row (nil: your target's).
local function ArrowColour(unit, kind)
	return ColourBy(ArrowSetting("Color", kind), unit, ArrowSetting("R", kind), ArrowSetting("G", kind),
		ArrowSetting("B", kind))
end
-- The colour a row's plate color gives a unit's parts (its mark's on "same").
-- ("@kind" / "@name": Default's colors for the unit, its bar's or its name's.)
local function PlateColour(unit, kind)
	if kind == "@kind" then return ns.PlateKinds.Colour(unit) end
	if kind == "@name" then return ns.PlateKinds.Name(unit) end
	local how = PlateHow(kind)
	if how == "same" then
		return ArrowColour(unit, kind)
	end
	if how == "default" then
		-- (A row's "Default's colors": the unit's kind's, else its reaction's.)
		local r, g, b = ns.PlateKinds.Colour(unit)
		if r then return r, g, b end
		return ReactionColour(unit)
	end
	return ColourBy(how, unit, ArrowSetting("PlateR", kind) or 1, ArrowSetting("PlateG", kind) or 1,
		ArrowSetting("PlateB", kind) or 1)
end
ns.TargetPlateColour = PlateColour

-- Moving (the Target Indicator page's Moving ticks): the arrow, chevron and
-- diamond bob, the brackets, carets and corners close in, the glow and line
-- pulse, out and back every BOB_TIME seconds. Worked out each frame: an
-- animation group's BOUNCE looping jumped a few pixels for a frame as it
-- turned, at the top of each bob (seen frame by frame in a capture).
local BOB_TIME = 1.2

-- Whether a region shows, as far as the game will say: nil when it won't.
local function Seen(region)
	if not (region and region.IsVisible) then
		return nil
	end
	local ok, shown = pcall(region.IsVisible, region)
	if not ok or not Known(shown) then
		return nil
	end
	return shown and true or false
end

-- Whether the plate draws its health bar or name at all: the game hides
-- them itself on some plates (the alpha stays 1). Can't tell: it does.
local function PlateDrawn(plate)
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then
		return true
	end
	local text = texts[unitFrame]
	if text and text.drawn then
		return true
	end
	local bar = Seen(unitFrame.HealthBarsContainer or unitFrame.healthBar)
	local name = Seen(unitFrame.name)
	if bar == nil and name == nil then
		return true
	end
	return bar or name or false
end

-- A frame's alpha with all it's in (effective), 0 to 1: 1 when the game won't say.
local function Opacity(frame)
	local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
	return ok and type(alpha) == "number" and Known(alpha) and alpha or 1
end

-- How much of a plate shows, 0 to 1: its alpha (its unit frame's with all
-- it's in: the game fades that one too, a unit out of sight, and we never
-- do) times the most of its health bar or name (shown alone or not); none
-- while the game draws neither. Unknown alpha (secret): all of it.
local function PlateShowing(plate)
	if not PlateDrawn(plate) then
		return 0
	end
	local alpha = Opacity(Usable(plate.UnitFrame) and plate.UnitFrame or plate)
	local body = bodyShare[plate] or 1
	local shown = math.max((levels.Health or 1) * body, (levels.Name or 1) * body,
		(nameShare[plate] or 0) * (sight[plate] or 1))
	return alpha * shown
end

-- An arrow's pieces where they go, out (t) from 0 (at rest) to 1. The marks
-- over the plate sit over its name, raised by the Height setting; with
-- nothing of the plate showing, on the plate itself, centred on its health
-- bar (no name to clear: hung up there, they'd point at empty air), raised
-- by the no-plate Height. Between: moved as the quest mark is (QuestMove),
-- in the first part of the plate's fade, eased; and never faster than
-- MARK_MOVE seconds the whole way (the game showing or hiding a plate's bar
-- and name at once would jump it).
local MARK_MOVE = 0.4
local function PlaceArrow(arrow, t)
	local size = arrow.size
	local overY = arrow.overY
	if arrow.plate then
		local showing = QuestMove(PlateShowing(arrow.plate))
		local now = GetTime()
		local was = arrow.showing
		if was and arrow.placedAt then
			local step = (now - arrow.placedAt) / MARK_MOVE
			showing = math.max(was - step, math.min(was + step, showing))
		end
		arrow.showing, arrow.placedAt = showing, now
		if showing < 1 then
			local ok, high = pcall(arrow.GetHeight, arrow)
			high = ok and type(high) == "number" and Known(high) and high or 9
			-- (The mark's height as StyleArrow set it: read back, the game can keep it secret, as B189's.)
			local bare = -high / 2 - (arrow.overHigh or 0) / 2 + arrow.bareRaise
			overY = bare + (overY - bare) * showing
		end
	end
	arrow.over:SetPoint("BOTTOM", arrow, "TOP", 0, overY + 4 * size * t)
	arrow.left:SetPoint("RIGHT", arrow, "LEFT", -3 + 3 * size * t, 0)
	arrow.right:SetPoint("LEFT", arrow, "RIGHT", 3 - 3 * size * t, 0)
	local out = 6 * size - 3 * size * t
	for i, corner in ipairs(arrow.corners) do
		local spec = CORNERS[i]
		corner:SetPoint(spec[1], arrow, spec[1], spec[2] * out, spec[3] * out)
	end
	arrow.glow:SetAlpha(1 - 0.45 * t)
	arrow.under:SetAlpha(1 - 0.45 * t)
end

-- Each frame while it shows: moving, and (on a plate) down onto it as the
-- plate's name and bar fade out.
local function ArrowMoves(arrow)
	PlaceArrow(arrow, arrow.bob and (1 - math.cos(GetTime() * 2 * math.pi / BOB_TIME)) / 2 or 0)
end

-- Makes a target arrow on a frame, over bar (a plate's health bar, or the
-- page's preview's): its pieces for every style, styled by StyleArrow.
local function MakeArrow(parent, bar)
	local arrow = CreateFrame("Frame", nil, parent)
	arrow:SetAllPoints(bar)
	arrow:SetFrameLevel((bar.GetFrameLevel and bar:GetFrameLevel() or 0) + 5)
	arrow.over = arrow:CreateTexture(nil, "OVERLAY")
	-- (The glow behind the bar, on a frame of its own below it.)
	arrow.glowFrame = CreateFrame("Frame", nil, arrow)
	arrow.glowFrame:SetAllPoints()
	arrow.glowFrame:SetFrameLevel(math.max(0, arrow:GetFrameLevel() - 6))
	arrow.glow = arrow.glowFrame:CreateTexture(nil, "BACKGROUND")
	arrow.glow:SetTexture(ARROW_ART .. "TargetGlow")
	arrow.left = arrow:CreateTexture(nil, "OVERLAY")
	arrow.right = arrow:CreateTexture(nil, "OVERLAY")
	arrow.corners = {}
	for i, spec in ipairs(CORNERS) do
		local corner = arrow:CreateTexture(nil, "OVERLAY")
		corner:SetTexture(ARROW_ART .. "TargetCorner")
		corner:SetTexCoord(spec[4], spec[5], spec[6], spec[7])
		arrow.corners[i] = corner
	end
	arrow.under = arrow:CreateTexture(nil, "OVERLAY")
	arrow.under:SetTexture(ARROW_ART .. "TargetUnderline")
	return arrow
end

-- Gives an arrow its look for a unit, as the Target Indicator page's row for
-- its kind says (nil: your target's).
local function StyleArrow(arrow, unit, kind)
	local style, size = ArrowSetting("Style", kind), ArrowSetting("Size", kind)
	local r, g, b = ArrowColour(unit, kind)
	local over = ARROW_OVER[style]
	arrow.over:SetShown(over ~= nil)
	if over then
		arrow.over:SetTexture(ARROW_ART .. over)
		arrow.overHigh = (style == "diamond" and 16 or 20) * size
		arrow.over:SetSize(arrow.overHigh, arrow.overHigh)
	end
	arrow.glow:SetShown(style == "glow")
	arrow.glow:ClearAllPoints()
	arrow.glow:SetPoint("TOPLEFT", arrow, "TOPLEFT", -24 * size, 14 * size)
	arrow.glow:SetPoint("BOTTOMRIGHT", arrow, "BOTTOMRIGHT", 24 * size, -14 * size)
	local sides = ARROW_SIDES[style]
	arrow.left:SetShown(sides ~= nil)
	arrow.right:SetShown(sides ~= nil)
	if sides then
		for _, side in ipairs({ arrow.left, arrow.right }) do
			side:SetTexture(ARROW_ART .. sides)
			if style == "carets" then
				side:SetSize(12 * size, 12 * size)
			else
				side:SetSize(11 * size, 24 * size)
			end
		end
		arrow.left:SetTexCoord(0, 1, 0, 1)
		arrow.right:SetTexCoord(1, 0, 0, 1)
	end
	for _, corner in ipairs(arrow.corners) do
		corner:SetShown(style == "corners")
		corner:SetSize(10 * size, 10 * size)
	end
	arrow.under:SetShown(style == "underline")
	arrow.under:ClearAllPoints()
	arrow.under:SetPoint("TOPLEFT", arrow, "BOTTOMLEFT", 6, -3)
	arrow.under:SetPoint("TOPRIGHT", arrow, "BOTTOMRIGHT", -6, -3)
	arrow.under:SetHeight(6 * size)
	for _, piece in ipairs({ arrow.over, arrow.glow, arrow.left, arrow.right, arrow.under, unpack(arrow.corners) }) do
		piece:SetVertexColor(r, g, b)
	end
	-- (Placed at rest, then moving each frame while it shows, if it moves.)
	arrow.raise, arrow.bareRaise = ArrowSetting("Y"), ArrowSetting("BareY")
	arrow.size, arrow.overY = size, 18 + arrow.raise
	for _, piece in ipairs({ arrow.over, arrow.left, arrow.right, unpack(arrow.corners) }) do
		piece:ClearAllPoints()
	end
	PlaceArrow(arrow, 0)
	arrow.bob = ArrowSetting("Bob", kind)
	ns.SetOnUpdate(arrow, (arrow.bob or arrow.plate) and ArrowMoves or nil)
	arrow.styled = kind or "target"
end

-- For the Target Indicator page's preview.
function ns.MakeTargetArrow(parent, bar)
	return MakeArrow(parent, bar)
end
ns.StyleTargetArrow = StyleArrow
ns.TargetArrowColour = ArrowColour

local function TargetArrow(plate)
	local arrow = arrows[plate]
	if arrow then
		local home, moved = ns.PlateIconHome(plate, arrow)
		if moved then
			arrow:ClearAllPoints()
			arrow:SetAllPoints(moved)
			arrow.glowFrame:SetFrameLevel(math.max(0, arrow:GetFrameLevel() - 6))
		end
		return home
	end
	local unitFrame = plate.UnitFrame
	if not Usable(unitFrame) then return nil end
	arrow = MakeArrow(unitFrame, unitFrame.HealthBarsContainer or unitFrame.healthBar or unitFrame)
	arrow:SetIgnoreParentAlpha(true)
	arrow.plate = plate
	arrows[plate] = arrow
	return arrow
end

-- Mark colors (the Target Indicator page's Also color column): a marked
-- plate's name, health bar and border each in the color of the first row
-- that fits it and colors that part, blended in as far as the row shows. The
-- game paints these again whenever it likes, so they're painted every frame
-- while a plate is tinted, then given back the colors they had. (Our own
-- name text: DrawName keeps its color.)
-- TintTarget(plate, level, unit, kinds): kinds = { name, bar, border }, each
-- the row (kind) whose color it takes, or nil for the game's; level 0 or no
-- kinds lets the plate go, if it's tinted.
local TintTarget
do
	local BORDER_FIELDS = { "selectionHighlight", "healthBar.selectedBorder" }
	-- [region] = { r, g, b, getter, setter, unit frame, part }: the color it had first
	local saved = {}

	-- The game colors a plate's bar again (its own function: it works the color out, and writes nothing on the frame),
	-- so a color hook hears the true one. Without it a kind's color and Fades to taken off together left the bars white
	-- till the game's next (run q3924's shots, 2026-12-25; gone in qd035). Once per bar, as we first color it.
	function ns.GameColorsPlateBar(unitFrame)
		local unit, colour = unitFrame and unitFrame.unit, _G.CompactUnitFrame_UpdateHealthColor
		if not (colour and Known(unit) and type(unit) == "string" and unit:find("^nameplate")) then return false end
		return (pcall(colour, unitFrame))
	end

	-- A region's color, if the game will say: r, g, b and its alpha (or nil).
	local function ReadColour(region, getter)
		local ok, r, g, b, a = pcall(region[getter], region)
		if ok and type(r) == "number" and Known(r) and Known(g) and Known(b) then
			return r, g, b, type(a) == "number" and Known(a) and a or nil
		end
	end

	-- (Alpha kept: on WoW Forever a text's or texture's color carries it.)
	local function SetColour(region, setter, r, g, b, a)
		if a then
			pcall(region[setter], region, r, g, b, a)
		else
			pcall(region[setter], region, r, g, b)
		end
	end

	-- The game paints a part's color again whenever it likes, and once a
	-- frame wasn't enough: its color flickered through on frames it painted
	-- after us. So each part's setter is hooked, once: whatever color the game
	-- sets is kept as the one to give back, and ours goes straight back over
	-- it. (painting: our own calls, which the hook lets be.)
	local painting = false
	local hooked = {}
	local Paint
	-- [region] = the color we last gave it, { r, g, b }: the pass below skips
	-- a region still that color. (Not read back: WoW Forever reads a plate
	-- bar's color as white, so it never matched and every tinted plate was
	-- painted again each frame, 0.85 ms and 7 MB of garbage a second with 40,
	-- 2026-11-14.) Cleared when the game paints it (the hooks), and every
	-- 0.5 s for anything the hooks miss.
	local done = setmetatable({}, { __mode = "k" })
	local doneAt = 0

	local function Hook(region, setter)
		if hooked[region] then
			return
		end
		hooked[region] = true
		ns.TimedHook("Plates/PlateParts.lua", region, setter, function(self, r, g, b)
			local first = saved[self]
			if painting or not first or not tints[first[6]] then
				return
			end
			done[self] = nil
			if type(r) == "number" and Known(r) and Known(g) and Known(b) then
				first[1], first[2], first[3] = r, g, b
			end
			Paint(self, first[4], first[5], first[6], first[7])
		end)
		-- (Retail's name went white for a frame or two as the mouse came onto
		-- your target, logged, with no SetTextColor: a new font or vertex color
		-- resets a text's. Ours goes back over those too, as they happen.)
		if region:GetObjectType() == "FontString" then
			for _, other in ipairs({ "SetVertexColor", "SetFontObject", "SetFont" }) do
				if region[other] then
					ns.TimedHook("Plates/PlateParts.lua", region, other, function(self)
						local first = saved[self]
						if not painting and first and tints[first[6]] then
							done[self] = nil
							Paint(self, first[4], first[5], first[6], first[7])
						end
					end)
				end
			end
		end
	end

	function Paint(region, getter, setter, unitFrame, part)
		if not (region[getter] and region[setter]) then
			return
		end
		local first = saved[region]
		-- (Still the color we last gave it: left alone, before even reading it
		-- back. See done.)
		local last = done[region]
		if first and last then
			local tint = tints[unitFrame]
			if tint and tint[part] then
				local br, bg, bb = Blend(first[1], first[2], first[3], tint, part)
				if last[1] == br and last[2] == bg and last[3] == bb then return end
			end
		end
		local r, g, b, a = ReadColour(region, getter)
		if not r then
			-- (Read back secret, as retail's name is after the game paints it on
			-- mouseover: ours goes over it all the same, at its last alpha known;
			-- leaving it showed the game's white name till it painted again.)
			if not first then
				return
			end
			a = first[8]
		elseif not first then
			first = { r, g, b, getter, setter, unitFrame, part, a }
			saved[region] = first
			Hook(region, setter)
			if part == "bar" then ns.GameColorsPlateBar(unitFrame) end -- (the hook keeps what it sets)
		elseif a then
			first[8] = a
		end
		local tint = tints[unitFrame]
		if not (tint and tint[part]) then
			return
		end
		local br, bg, bb = Blend(first[1], first[2], first[3], tint, part)
		painting = true
		SetColour(region, setter, br, bg, bb, a)
		painting = false
		if last then
			last[1], last[2], last[3] = br, bg, bb
		else
			done[region] = { br, bg, bb }
		end
	end

	-- A frame's textures, from its GetRegions (no table: this runs each frame).
	local function PaintRegions(unitFrame, child, ...)
		if not child then
			return
		end
		if child:GetObjectType() == "Texture" then
			Paint(child, "GetVertexColor", "SetVertexColor", unitFrame, "border")
		end
		return PaintRegions(unitFrame, ...)
	end

	-- The border's textures (Forever's is a frame of them round the bar).
	local function PaintBorder(unitFrame)
		for _, field in ipairs(BORDER_FIELDS) do
			local region = Field(unitFrame, field)
			if Usable(region) and region.GetObjectType then
				if region:GetObjectType() == "Texture" then
					Paint(region, "GetVertexColor", "SetVertexColor", unitFrame, "border")
				elseif region.GetRegions then
					PaintRegions(unitFrame, region:GetRegions())
				end
			end
		end
	end

	local painter = ns.TimedFrame("Plates/PlateParts.lua")
	painter:Hide()
	-- (A pass PAINT_EVERY apart, and on the next frame after a tint is set
	-- (paintSoon, TintTarget): the game painting a part over ours is caught
	-- at once by its setter's hook, and our own name text blends the tint in
	-- as it paints itself. Every frame it was 0.015 ms a frame in a fight
	-- (bench perf otherloops, run qa69e 2026-12-03). ns.perfOld.targetPaint:
	-- every frame as before, for the bench.)
	local PAINT_EVERY = 0.1
	local paintAt, paintSoon = 0, true
	-- (Since 2026-12-03, the rest sleep: no OnUpdate counting the tenth of a
	-- second every frame (the painter shown) but a game timer PAINT_EVERY
	-- apart while a plate is tinted, and one on the next frame after a tint is
	-- set; plates not shown skipped, painted at the next pass after they show.
	-- ns.perfOld.targetPaint: every frame as before; targetTimer: the
	-- OnUpdate's tenth of a second, as 4a06b56e had it.)
	local PaintAll = ns.Profiled("Target colors", function()
		-- (Everything painted again now and then, for changes no hook sees.)
		local now = GetTime()
		local old = ns.perfOld and (ns.perfOld.targetPaint or ns.perfOld.targetTimer)
		if old and not paintSoon and now - paintAt < PAINT_EVERY and not ns.perfOld.targetPaint then return end
		paintAt, paintSoon = now, false
		if now - doneAt > 0.5 then
			doneAt = now
			wipe(done)
		end
		for unitFrame, tint in pairs(tints) do
			if Usable(unitFrame) and (old or unitFrame:IsVisible()) then
				if tint.name then
					if Usable(unitFrame.name) then
						Paint(unitFrame.name, "GetTextColor", "SetTextColor", unitFrame, "name")
					end
					local text = texts[unitFrame]
					if text and text.baseR then
						local alpha = text:GetAlpha()
						Fill.Colour(text, Blend(text.baseR, text.baseG, text.baseB, tint, "name"))
						text:SetAlpha(alpha)
					end
				end
				if tint.bar and Usable(unitFrame.healthBar) then
					Paint(unitFrame.healthBar, "GetStatusBarColor", "SetStatusBarColor", unitFrame, "bar")
				end
				if tint.border then
					PaintBorder(unitFrame)
				end
			end
		end
	end)
	ns.SetOnUpdate(painter, PaintAll)
	-- (The timer's own: one function made once; pending: one chain at a time.)
	local paintTimer = { pending = false }
	function paintTimer.Tick()
		paintTimer.pending = false
		if not next(tints) or (ns.perfOld and (ns.perfOld.targetPaint or ns.perfOld.targetTimer)) then return end
		-- (The old way's every-frame painter left shown (a bench's old window
		-- ended with a plate tinted): it painted every frame, unthrottled, on
		-- top of this timer. Run q866c's new fight window, 2026-12-03: 0.018 ms
		-- a frame, every frame.)
		if painter:IsShown() then painter:Hide() end
		PaintAll()
		paintTimer.pending = true
		ns.TimedAfter("Plates/PlateParts.lua", PAINT_EVERY, paintTimer.Tick)
	end
	-- A tint set: painted on the next frame, the timer started if it wasn't.
	function paintTimer.Soon()
		if ns.perfOld and (ns.perfOld.targetPaint or ns.perfOld.targetTimer) then
			painter:Show()
			return
		end
		if paintTimer.pending then
			ns.TimedAfter("Plates/PlateParts.lua", 0, paintTimer.Once)
		else
			paintTimer.pending = true
			ns.TimedAfter("Plates/PlateParts.lua", 0, paintTimer.Tick)
		end
	end
	function paintTimer.Once()
		if paintSoon and next(tints) then PaintAll() end
	end
	function paintTimer.PainterShown() return painter:IsShown() end -- (the offline test)
	ns.plateTargetPaint = paintTimer -- (the offline test)

	-- A plate's colors given back as they were.
	local function Untint(unitFrame)
		painting = true
		for region, first in pairs(saved) do
			if first[6] == unitFrame then
				local _, _, _, a = ReadColour(region, first[4])
				SetColour(region, first[5], first[1], first[2], first[3], a)
				saved[region] = nil
				done[region] = nil
			end
		end
		painting = false
		local text = texts[unitFrame]
		if text and text.baseR then
			local alpha = text:GetAlpha()
			Fill.Colour(text, text.baseR, text.baseG, text.baseB)
			text:SetAlpha(alpha)
		end
		tints[unitFrame] = nil
		if not next(tints) then
			painter:Hide()
		end
	end

	local TINT_PARTS = { "name", "bar", "border" }
	-- (kindLevel: Default's colors' own ("@kind", "@name"), their Show in row's; the
	-- rows' parts go by level, the marks'. A part at 0 is the game's. 2026-11-26.)
	function TintTarget(plate, level, unit, kinds, kindLevel)
		local unitFrame = plate.UnitFrame
		if not Usable(unitFrame) then
			return
		end
		level, kindLevel = level or 0, kindLevel or 0
		if kinds then
			for _, part in ipairs(TINT_PARTS) do
				local kind = kinds[part]
				if kind and ((kind == "@kind" or kind == "@name") and kindLevel or level) <= 0 then
					kinds[part] = nil
				end
			end
		else
			kinds = ns.plateNoKinds -- (none: one empty table, read only, not one a call)
		end
		local tint = tints[unitFrame]
		if not (kinds.name or kinds.bar or kinds.border) then
			if tint then
				Untint(unitFrame)
			end
			return
		end
		-- (A part going back to the game's: the old colors back first.)
		if tint then
			for _, part in ipairs(TINT_PARTS) do
				if tint[part] and not kinds[part] then
					Untint(unitFrame)
					tint = nil
					break
				end
			end
		end
		tint = tint or {}
		tints[unitFrame] = tint
		tint.plate = plate -- (whose it is: ns.PlateTintLeft)
		tint.level = level
		-- (Each part's color filled in place: a new table a part each refresh was garbage on every plate
		-- the marks looked at. Paint and Blend read the numbers, never the table's identity. 2026-12-03.)
		for _, part in ipairs(TINT_PARTS) do
			local kind = kinds[part]
			if kind then
				local colour = tint[part] or {}
				colour[1], colour[2], colour[3], colour[4] = PlateColour(unit, kind)
				colour.kind = kind
				colour.level = (kind == "@kind" or kind == "@name") and kindLevel or level
				tint[part] = colour
			else
				tint[part] = nil
			end
		end
		paintSoon = true
		paintTimer.Soon()
	end

	-- Colors left on a pooled unit frame given back (WoW Forever: see the
	-- removal in the watcher). With a unit frame: its tint if it was another
	-- plate's (the frame's new plate arriving). Without: the tint of the
	-- plate's last frame (the plate let go of, its frame already gone). Left,
	-- the painter kept the target's colors on the frame's next plate.
	function ns.PlateTintLeft(plate, unitFrame)
		for frame, tint in pairs(tints) do
			if (unitFrame and frame == unitFrame and tint.plate ~= plate) or (not unitFrame and tint.plate == plate) then
				Untint(frame)
			end
		end
	end
	-- (For Tools/offline/platepool.lua: a plate tinted, and a frame's tint.)
	ns.platePartsTint = { Set = function(...) TintTarget(...) end, Of = function(frame) return tints[frame] end }
end

-- Whether a unit is after you: you have its aggro, or it's fighting you and
-- has you targeted (no threat list: a player, say).
local function OnYou(unit)
	local ok, status = pcall(UnitThreatSituation, "player", unit)
	if ok and Known(status) and type(status) == "number" then
		return status >= 2
	end
	return Ask(UnitCanAttack, "player", unit) and Ask(UnitAffectingCombat, unit)
		and Ask(UnitIsUnit, unit .. "target", "player")
end

-- The aggro rows, on any enemy plate in a fight, by their letters (Core's
-- MARK_AGGRO_FLAGS): who it's after, y you (aggro: Aggro on you) or o someone
-- friendly that isn't you (a group member, a pet or another player: its
-- target), and that one's role, t tank, h healer or d DPS (a player with
-- none set: DPS; a pet just with all three ticked).
local function AggroFits(flags, unit)
	if not (unit and Ask(UnitCanAttack, "player", unit)) then
		return false
	end
	local victim = OnYou(unit) and "player" or nil
	if not victim and flags:find("o", 1, true) and Ask(UnitAffectingCombat, unit) then
		local target = unit .. "target"
		if Ask(UnitExists, target) and Ask(UnitIsFriend, "player", target) and not Ask(UnitIsUnit, target, "player") then
			victim = target
		end
	end
	if not victim or not flags:find(victim == "player" and "y" or "o", 1, true) then
		return false
	end
	if flags:find("t", 1, true) and flags:find("h", 1, true) and flags:find("d", 1, true) then
		return true
	end
	local role
	if victim == "player" then
		role = ns.PlayerRole()
	elseif Ask(UnitIsPlayer, victim) then
		local ok, assigned = pcall(UnitGroupRolesAssigned, victim)
		role = ok and Known(assigned) and assigned or nil
	else
		return false -- (a pet)
	end
	return flags:find(role == "TANK" and "t" or role == "HEALER" and "h" or "d", 1, true) ~= nil
end
local AGGRO_ROWS = ns.MARK_AGGRO_FLAGS

-- Whether a plate is a unit's (pcall: a token a client lacks).
local function PlateOf(token, plate)
	local ok, found = pcall(C_NamePlate.GetNamePlateForUnit, token)
	return ok and found ~= nil and found == plate
end

-- The Style hub's Nameplates page's rows in the order a plate tries them:
-- the markOrder setting, each row once (Core's MarkRowValid), Default's added
-- rows after the rest. Default's own, always last, isn't in it.
local markOrderText, markOrder
local function MarkOrder()
	local text = Style("markOrder")
	if text ~= markOrderText or not markOrder then
		markOrderText, markOrder = text, {}
		local seen, last = {}, {}
		for kind in tostring(text or ""):gmatch("[^,]+") do
			if ns.MarkRowValid(kind) and not seen[kind] then
				seen[kind] = true
				if ns.MarkRowBase(kind) == "others" then
					last[#last + 1] = kind
				else
					markOrder[#markOrder + 1] = kind
				end
			end
		end
		for _, kind in ipairs(last) do markOrder[#markOrder + 1] = kind end
	end
	return markOrder
end
ns.TargetMarkOrder = MarkOrder

-- Whether each row fits now, as the page's When grid says (see Core's
-- MARK_WHEN_WORDS): kind -> false while it doesn't, worked out by UpdateWhen
-- (twice a second, and as settings change), facts asked only for a row set
-- to more than Always.
local whenNow = {}
-- (Your soft target's row: its plate now, and its watch. Below RefreshTargetArrow.)
ns.softMark = { HOLD = 1.5 }
-- (A row's When setting: as its other settings, its kind's while it hasn't one.)
local function WhenStyle(kind, suffix)
	local value = Style(kind .. "When" .. suffix)
	if value == nil then
		local parent = MarkParent(kind)
		if parent then return WhenStyle(parent, suffix) end
	end
	return value
end
local function WhenSet(kind)
	local key, db = kind .. "When", ns.db
	return not WhenStyle(kind, "") or (db.frameRules and db.frameRules[key]) and true or false
end
local function WhenFits(kind, facts)
	local rule = ns.RuleShows(kind .. "When", facts)
	if rule ~= nil then
		return rule
	end
	if WhenStyle(kind, "") then
		return true
	end
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do
		-- (Enemy and Friend targeted: out of fights only, as every row's ticks. Cities and Inns: not on a flight path.)
		if WhenStyle(kind, word[2]) and facts[ns.RULE_WORDS[word[1]]]
			and not (facts.combat and (word[1] == "enemy" or word[1] == "friendly"))
			and not (facts.taxi and (word[1] == "city" or word[1] == "inn")) then return true end
	end
	return false
end
-- (A row's When ticks as a rule, for the old Roles column's going over: Frames.lua.)
ns.TICKS_RULE["When$"] = function(key)
	local kind = key:sub(1, -5)
	if WhenStyle(kind, "") then return "always" end
	local words = {}
	for _, word in ipairs(ns.MARK_WHEN_WORDS) do
		if WhenStyle(kind, word[2]) then words[#words + 1] = word[1] end
	end
	return #words > 0 and ns.TicksText(words, true) or "never"
end
-- (Gives whether any row's changed.)
local function UpdateWhen()
	if not ns.db then
		return false
	end
	-- (No closure: a Look made each call, twice a second, was garbage,
	-- 2026-12-04. The facts asked for once, at the first row with a When.)
	local facts, asked, changed, soft = nil, false, false, false
	local order = MarkOrder()
	for i = 1, #order + 1 do
		local kind = order[i] or "others"
		local fits = true
		if not soft and ns.MarkRowBase(kind) == "softtarget" and ArrowSetting("Show", kind) then soft = true end
		if WhenSet(kind) then
			if not asked then asked, facts = true, ns.RuleFactsNow and ns.RuleFactsNow() end
			fits = not facts or WhenFits(kind, facts)
		end
		if (whenNow[kind] ~= false) ~= fits then changed = true end
		whenNow[kind] = fits
	end
	ns.softMark.Listen(soft)
	return changed
end
-- Which plate sizes each client takes: retail both; WoW Forever the width
-- (its cast bar container held in, as retail's: tested 2026-11-13 with
-- /cine debug platewidth, the whole bar narrowed, the name cut to fit),
-- and since 2026-12-02 the height (the user: "size could use width and
-- height?"; the same health bar container SetHeight as retail's, platematch
-- step 9's Height check on your target's plate); Classic Era neither (untried).
ns.plateSizes = { width = ns.isRetail or not ns.isClassicEra, height = ns.isRetail or not ns.isClassicEra }

-- Whether Default's row changes every other plate from the game's
-- look: shown, with a mark, an Also color or an opacity.
local function OthersOn(kind)
	kind = kind or "others"
	return ArrowSetting("Show", kind) and (ArrowSetting("Style", kind) ~= "none"
		or AlsoOn("ColorName", kind) or AlsoOn("ColorBar", kind)
		or (ArrowSetting("Alpha", kind) or 1) < 1
		or ns.plateSizes.width and math.abs((ArrowSetting("PlateWidth", kind) or 1) - 1) > 0.001
		or ns.plateSizes.height and math.abs((ArrowSetting("PlateHeight", kind) or 1) - 1) > 0.001
		or ns.PlateRowHasLook and ns.PlateRowHasLook(kind)) and true or false -- (its Look: PlateRowLook.lua)
end

-- How a unit stands with you, for the rows added for one reaction: "Enemy",
-- "Neutral" or "Friendly"; nil when the game won't say.
local function UnitStanding(unit)
	local ok, reaction = pcall(UnitReaction, unit or "", "player")
	if not (ok and Known(reaction) and type(reaction) == "number") then
		return nil
	end
	return reaction >= 5 and "Friendly" or reaction == 4 and "Neutral" or "Enemy"
end

-- The Style hub's Nameplates page's row a plate goes by now: the first, in
-- their order, that's on, its When saying now, and the plate its: your
-- target's, focus's or mouseover's; any enemy's after you or the rest (the
-- aggro rows); a living NPC's by rank (Normal NPC, Elite NPC) or any (NPC);
-- a player's or minion's as the Nameplates page sorts them (Effects'
-- PlateKind); any unit's (Any unit); and for a row with a Who or a
-- Distance, only those units. The rows below it aren't asked. None
-- fitting: Default's while it's changed from the game's (a mark, an Also
-- color or an opacity); else nil, the game's look.
local mouseoverPlate -- (the plate with the mouseover mark: see mouseoverWatch)
local RANK_LETTERS = { normal = "n", elite = "e" }
local PLATE_KIND_ROWS = { Enemies = { "p", "Enemy" }, Friends = { "p", "Friendly" },
	EnemyMinions = { "m", "Enemy" }, FriendlyMinions = { "m", "Friendly" } }
-- The rows shown and fitting now (When), the same for every plate: worked
-- out once a frame, not for each plate (a busy city's plates asked every
-- row's settings ~40 times a frame, 2026-11-17), and again as the marks
-- refresh (settings changed, target changed: RefreshMarks). (On ns: this
-- file's main chunk is at Lua's 200 locals.)
ns.shownMarkRows = { n = 0, kinds = {}, spots = {}, others = false }
function ns.ShownMarkRows()
	local shownRows = ns.shownMarkRows
	local order, now = MarkOrder(), GetTime()
	if shownRows.at ~= now or shownRows.order ~= order then
		shownRows.at, shownRows.order = now, order
		local n, kinds, spots = 0, shownRows.kinds, shownRows.spots
		for i, kind in ipairs(order) do
			if whenNow[kind] ~= false and ArrowSetting("Show", kind) then
				n = n + 1
				kinds[n], spots[n] = kind, i
			end
		end
		shownRows.n = n
		shownRows.others = whenNow.others ~= false and OthersOn() and true or false
	end
	return shownRows
end
-- (From the row at start on, for the rows below one: returns the row and
-- its place in the order, none for Default's own.)
local function FittingRow(plate, unit, start)
	local standing, asked, plateKind, kindAsked, rank, rankAsked
	local rows = ns.ShownMarkRows()
	for r = 1, rows.n do
		local kind, i = rows.kinds[r], rows.spots[r]
		local base, reaction, _, distance = ns.MarkRowBase(kind)
		if i >= (start or 1) then
			local fits
			if AGGRO_ROWS[base] then
				fits = AggroFits(AGGRO_ROWS[base], unit)
			elseif base == "tapped" then
				-- (Tagged by someone outside your group: no loot or credit for you.)
				fits = unit ~= nil and UnitIsTapDenied ~= nil and Ask(UnitIsTapDenied, unit)
			elseif base == "others" then
				fits = OthersOn(kind)
			elseif base == "all" then
				fits = unit ~= nil
			elseif base == "softtarget" then
				-- (Not on your target: soft and hard are the same unit then, and the Target row is its mark.)
				fits = plate ~= nil and ns.softMark.plate == plate and not PlateOf("target", plate)
			elseif ns.MARK_UNIT_FLAGS[base] then
				-- (Living NPCs by rank, players and minions as the Nameplates
				-- page sorts them: friend or foe as it has them, just now.)
				local flags = ns.MARK_UNIT_FLAGS[base]
				fits = false
				if flags:find("[ne]") then
					if not rankAsked then
						rank, rankAsked = ns.NPCRank and ns.NPCRank(unit), true
					end
					fits = rank ~= nil and flags:find(RANK_LETTERS[rank] or "-", 1, true) ~= nil
				end
				if not fits and flags:find("[pm]") then
					if not kindAsked then
						plateKind, kindAsked = unit and ns.PlateKindOf and ns.PlateKindOf(unit), true
					end
					local sort = PLATE_KIND_ROWS[plateKind or ""]
					fits = sort ~= nil and flags:find(sort[1], 1, true) ~= nil
						and (not reaction or reaction:find(sort[2], 1, true) ~= nil)
					if fits then reaction = nil end
				end
			else
				fits = PlateOf(base, plate)
				-- (The Nameplates page's Mouseover row fading a plate back down
				-- after the mouse left: it keeps its mouseover look till it's
				-- gone, not the plain one popping in for the fade. Effects.lua.)
				if not fits and base == "mouseover" and plate and ns.plates and ns.plates.hover
					and ns.plates.hover.leaving[plate] then
					fits = true
				end
			end
			if fits and reaction then
				if not asked then
					standing, asked = UnitStanding(unit), true
				end
				fits = standing ~= nil and reaction:find(standing, 1, true) ~= nil
			end
			if fits and distance then
				fits = unit ~= nil and ns.UnitInBand and ns.UnitInBand(unit, distance) == true
			end
			if fits then return kind, i end
		end
	end
	if rows.others then
		return "others"
	end
end

-- A plate's look from the row it goes by (all of it, that row's): the row
-- its mark is (nil for none), each part's (name, bar, border: as TintKind
-- has it, while its plate color ticks it: kinds), whether it's the mouseover
-- row's, its opacity (below 100%) and its size (not 100%). Its plate color
-- "-": the parts as the next row that fits says, and so on down (Default's
-- own last); the game's: none.
local partKinds = {}
local PART_KEYS = { name = "ColorName", bar = "ColorBar", border = "ColorBorder" }
-- (The page's own Width and Height, every plate's: 1, 1 for none, and for
-- a size this client doesn't take.)
-- (plate: its kind's own first, PlateTypes.lua.)
local function MasterSize(plate)
	local width, height
	if plate and ns.PlateTypeValue then
		width, height = ns.PlateTypeValue(plate, "plateStyleWidth"), ns.PlateTypeValue(plate, "plateStyleHeight")
	end
	return ns.plateSizes.width and (width or Style("plateStyleWidth")) or 1,
		ns.plateSizes.height and (height or Style("plateStyleHeight")) or 1
end
local function MasterSizeOn(plate)
	local width, height = MasterSize(plate)
	return math.abs(width - 1) > 0.001 or math.abs(height - 1) > 0.001
end
-- (/cine debug plates: the row a unit's plate goes by now, and its place.)
function ns.PlateRowNow(plate, unit)
	return FittingRow(plate, unit)
end
-- Default's colors on the parts no row colored: the bar in its kind's, the name in
-- the name's (Nameplate Style's Colors, the mock 2026-11-25).
function ns.PlateKinds.Parts(unit)
	if not ns.PlateKinds.On() then return end
	if partKinds.bar == nil and ns.PlateKinds.Colour(unit) then partKinds.bar = "@kind" end
	if partKinds.name == nil and ns.PlateKinds.Name(unit) then partKinds.name = "@name" end
end
-- (Smart's rows off, Default's colors on: those alone. RefreshTargetArrow.)
function ns.PlateKinds.Only(unit)
	wipe(partKinds)
	ns.PlateKinds.Parts(unit)
	return partKinds
end
-- (The size PlateLook hands back: one table filled again, read at once by SetPlateSize, nothing keeps it.
-- A new one each plate refreshed was garbage. On ns: this main chunk is at Lua's 200 locals.)
ns.plateLookSize = {}
ns.plateNoKinds = {}
-- Overlapping rules combined (Your own rules, When rules overlap: Combine, plateSmartCombine): the
-- mark, each part's color, the opacity, the width and the height each from the first fitting row that
-- sets it, so a far target keeps its arrow and fades. Each row is asked once, down the order, and no
-- further than it takes. (First one wins: PlateLook's own, one row for all but the color.)
local function CombinedLook(plate, unit, kind, at)
	local mark, alpha, width, height
	local hovered, colored = false, false
	while kind do
		if ns.MarkRowBase(kind) == "mouseover" then hovered = true end
		if not mark and ArrowSetting("Style", kind) ~= "none" then mark = kind end
		local own = ArrowSetting("Alpha", kind) or 1
		if not alpha and own < 1 then alpha = own end
		own = ns.plateSizes.width and ArrowSetting("PlateWidth", kind) or 1
		if not width and math.abs(own - 1) > 0.001 then width = own end
		own = ns.plateSizes.height and ArrowSetting("PlateHeight", kind) or 1
		if not height and math.abs(own - 1) > 0.001 then height = own end
		if not colored then
			local tintKind = TintKind(kind)
			local how = PlateHow(tintKind)
			if how == "game" then
				colored = true -- (the game's from here down, Default's colors too)
			elseif how ~= "-" then
				for part, key in pairs(PART_KEYS) do
					if partKinds[part] == nil and ArrowSetting(key, tintKind) then partKinds[part] = tintKind end
				end
			end
		end
		if not at or (mark and alpha and width and height and (colored or partKinds.bar and partKinds.name
			and partKinds.border)) then break end
		kind, at = FittingRow(plate, unit, at + 1)
	end
	if not colored then ns.PlateKinds.Parts(unit) end
	local masterWidth, masterHeight = MasterSize(plate)
	width, height = (width or 1) * masterWidth, (height or 1) * masterHeight
	local size = ns.plateLookSize
	size.width, size.height = width, height
	return mark, partKinds, hovered, alpha, (math.abs(width - 1) > 0.001 or math.abs(height - 1) > 0.001) and size or nil
end
-- (The row whose Look a plate takes: the first that fits; combined, the first that has one.)
local function LookRow(plate, unit)
	local first, at = FittingRow(plate, unit)
	if not first or not Style("plateSmartCombine") then return first or false end
	local kind = first
	while kind do
		if kind == "others" or ns.PlateRowHasLook(kind) then return kind end
		if not at then break end
		kind, at = FittingRow(plate, unit, at + 1)
	end
	return first
end
local function PlateLook(plate, unit)
	wipe(partKinds)
	local kind, at = FittingRow(plate, unit)
	if kind and Style("plateSmartCombine") then return CombinedLook(plate, unit, kind, at) end
	local masterWidth, masterHeight = MasterSize(plate)
	if not kind then
		ns.PlateKinds.Parts(unit)
		local size = ns.plateLookSize
		size.width, size.height = masterWidth, masterHeight
		return nil, partKinds, false, nil, MasterSizeOn(plate) and size or nil
	end
	local mark = ArrowSetting("Style", kind) ~= "none" and kind or nil
	-- (Not your kill with no mark of its own: the next fitting row's mark,
	-- so a tagged target keeps its arrow under the grey.)
	if not mark and at and ns.MarkRowBase(kind) == "tapped" then
		local below = FittingRow(plate, unit, at + 1)
		mark = below and below ~= "others" and ArrowSetting("Style", below) ~= "none" and below or nil
	end
	local alpha = ArrowSetting("Alpha", kind) or 1
	local width = (ns.plateSizes.width and ArrowSetting("PlateWidth", kind) or 1) * masterWidth
	local height = (ns.plateSizes.height and ArrowSetting("PlateHeight", kind) or 1) * masterHeight
	local colorRow = kind
	local decided = false
	while colorRow do
		local tintKind = TintKind(colorRow)
		local how = PlateHow(tintKind)
		if how ~= "-" then
			-- (2026-11-26: a row overrides only the parts it colors, Default's colors
			-- the rest; The game's still the game's look whole. Every row that colored
			-- nothing (mouseover's, aggro's "same" with no ticks) took Default's away.)
			decided = how == "game"
			if how ~= "game" then
				for part, key in pairs(PART_KEYS) do
					if ArrowSetting(key, tintKind) then
						partKinds[part] = tintKind
					end
				end
			end
			break
		end
		if not at then break end
		colorRow, at = FittingRow(plate, unit, at + 1)
	end
	-- (Default's colors under the row's, the bottom of them all: the parts no row colored.)
	if not decided then ns.PlateKinds.Parts(unit) end
	local size = ns.plateLookSize
	size.width, size.height = width, height
	return mark, partKinds, ns.MarkRowBase(mark or kind) == "mouseover", alpha < 1 and alpha or nil,
		(math.abs(width - 1) > 0.001 or math.abs(height - 1) > 0.001) and size or nil
end

-- Each plate's opacity from its rows (below 1 only), for Effects' plate
-- alpha: CineMode's fade times this. Eased in and out with the Target
-- Indicator row (level); a change has Effects set the plate's alpha again.
local opacities = {}
function ns.PlateStyleOpacity(plate)
	return plate and opacities[plate] or 1
end
-- (Whether a row that fits plates by what they are, not one unit's (your
-- target's, focus's, mouseover's), is on: a new plate is looked at for it.)
local UNIT_ROWS = { target = true, focus = true, mouseover = true, softtarget = true }
local function TypeRowsOn()
	for _, kind in ipairs(MarkOrder()) do
		local base = ns.MarkRowBase(kind)
		if base == "others" and OthersOn(kind) or not UNIT_ROWS[base] and base ~= "others"
			and ArrowSetting("Show", kind) then
			return true
		end
	end
	return false
end
-- (Whether an aggro row is on the grid and shown: plates looked at as
-- enemies change who they're after. Not your kill too: a mob tagged after
-- its plate came up.)
local function AggroRowsOn()
	for _, kind in ipairs(MarkOrder()) do
		local base = ns.MarkRowBase(kind)
		if (AGGRO_ROWS[base] or base == "tapped") and ArrowSetting("Show", kind) and whenNow[kind] ~= false then
			return true
		end
	end
	return false
end
-- (Whether a row with a Distance is: plates looked at again as units come
-- and go.)
local function DistanceRowsOn()
	for _, kind in ipairs(MarkOrder()) do
		if select(4, ns.MarkRowBase(kind)) and ArrowSetting("Show", kind) and whenNow[kind] ~= false then
			return true
		end
	end
	return false
end
-- Each plate's size from its rows (ns.plateSizes: what each client takes):
-- its own width and height times the row's Width and Height. Retail's
-- plates won't say where their parts are, but Blizzard's layout is known
-- (NamePlateUnitFrameMixin:UpdateAnchors): the cast bar container's held
-- in from the unit frame's bottom corners by the plate's inset, the health
-- bar container sits on it as wide, its height set, and the name, debuffs,
-- raid mark, level and border hang off that. So the width's the cast bar
-- container's inset (more in, narrower; less, wider, about its middle),
-- the height the health bar container's (growing up off the cast bar, the
-- name and debuffs riding on top), and everything follows. Its own put
-- back after: the inset from the widths (they can be read), the height.
-- [health bar container] = { inset, width, height, cast bar container,
-- unit frame, plate } while ours is on; nows.width/height[plate] = ours on
-- it now (nil: its own).
local ownSizes, nows = {}, { width = {}, height = {} }
-- The name's opacity on every plate (Nameplate Quick's Name list: Shown, 75%, 50%, 25%; Hidden is the
-- Style override's), with Nameplate Style on; 1 for none.
if ns.DEFAULTS then ns.DEFAULTS.plateNameAlpha = 1 end -- (none in some offline harnesses: nil reads as 1)
function ns.PlateNameAlpha()
	local db = ns.db
	if not (db and ns.StyleOn and ns.StyleOn("handlePlateStyle")) then return 1 end
	local alpha = tonumber(db.plateNameAlpha) or 1
	return math.max(0, math.min(1, alpha))
end
-- (A plate's bar width now, times its own: 1 for none. Layout's name width works out its share of the bar
-- by it: a real plate's bar can't be measured, "Can't measure restricted regions". PlateLayout.lua.)
function ns.PlateWidthNow(plate) return plate and nows.width[plate] or 1 end
local function Number(ok, value)
	return ok and type(value) == "number" and Known(value) and value or nil
end
-- (Plates' size and opacity, to SetPlateSize, SetPlateOpacity and
-- ForgetPlateLook. In a do block, its helpers out of the main chunk: it's
-- at Lua's 200 locals. Tools/local-room.py.)
local sizeSkipped, settled, SetPlateSize, SetPlateOpacity, ForgetPlateLook
do
-- (reanchoring: while we lay it out, our UpdateAnchors hook leaves it be.)
local reanchoring, reanchorHooked = false, {}
-- (Why a plate isn't sized, for /cine debug marks: [plate] = reason.)
sizeSkipped = {}
local function SetInset(cast, unitFrame, inset)
	pcall(cast.ClearAllPoints, cast)
	pcall(cast.SetPoint, cast, "BOTTOMLEFT", unitFrame, "BOTTOMLEFT", inset, 0)
	pcall(cast.SetPoint, cast, "BOTTOMRIGHT", unitFrame, "BOTTOMRIGHT", -inset, 0)
end
local function ReanchorSized(bar, own, width, height)
	reanchoring = true
	SetInset(own.cast, own.frame, own.inset + own.width * (1 - width) / 2)
	pcall(bar.SetHeight, bar, own.height * height)
	reanchoring = false
end
local function RestoreSize(bar, own)
	reanchoring = true
	SetInset(own.cast, own.frame, own.inset)
	pcall(bar.SetHeight, bar, own.height)
	reanchoring = false
end
-- (Its own: the widths and height now, the inset from them; nil and why
-- while it's not laid out yet or isn't retail's layout.)
local function SizeOwn(plate, unitFrame, bar)
	local cast = unitFrame.CastBarsContainer
	if not Usable(cast) then
		return nil, "no cast bar container"
	end
	local frameWidth = Number(pcall(unitFrame.GetWidth, unitFrame))
	local castWidth = Number(pcall(cast.GetWidth, cast))
	local ownWidth, ownHeight = Number(pcall(bar.GetWidth, bar)), Number(pcall(bar.GetHeight, bar))
	if not (frameWidth and castWidth and ownWidth and ownHeight and ownWidth > 0 and ownHeight > 0) then
		return nil, "no size yet"
	end
	if math.abs(castWidth - ownWidth) > 0.5 then
		return nil, ("health bar %s wide, cast bar %s: not the layout we know"):format(ownWidth, castWidth)
	end
	return { inset = (frameWidth - castWidth) / 2, width = ownWidth, height = ownHeight, cast = cast,
		frame = unitFrame, plate = plate }
end
-- (The quest mark's spot goes by the bar's width, not its edge: put in it
-- again as the bar changes, each step of the way. The class and role icons
-- hang off the bar's left edge and go with it.)
local function FollowSize(plate)
	local icon = questIcons[plate]
	if icon and icon:IsShown() then
		RefreshQuestIcon(plate)
	end
end
local function ApplySize(plate)
	local unitFrame = plate and plate.UnitFrame
	local bar = unitFrame and unitFrame.HealthBarsContainer
	if not (Usable(unitFrame) and Usable(bar)) then
		return
	end
	local width, height = nows.width[plate] or 1, nows.height[plate] or 1
	local own = ownSizes[bar]
	if math.abs(width - 1) < 0.001 and math.abs(height - 1) < 0.001 then
		nows.width[plate], nows.height[plate], sizeSkipped[plate] = nil, nil, nil
		if own then
			ownSizes[bar] = nil
			RestoreSize(bar, own)
			FollowSize(plate)
		end
		return
	end
	if not own then
		-- (Not laid out yet, or no way to: left as it is, tried again on the
		-- next look.)
		local why
		own, why = SizeOwn(plate, unitFrame, bar)
		sizeSkipped[plate] = why
		if not own then
			return
		end
		ownSizes[bar] = own
	end
	ReanchorSized(bar, own, width, height)
	FollowSize(plate)
	-- (The game laying the plate out again (its options changed): its own
	-- taken again from what it just set, then ours on it.)
	if not reanchorHooked[unitFrame] and unitFrame.UpdateAnchors then
		reanchorHooked[unitFrame] = true
		pcall(hooksecurefunc, unitFrame, "UpdateAnchors", function(self)
			local container = self.HealthBarsContainer
			local mine = container and ownSizes[container]
			if mine and not reanchoring then
				local fresh = SizeOwn(mine.plate, self, container)
				if fresh then
					ownSizes[container] = fresh
					mine = fresh
				end
				ReanchorSized(container, mine, nows.width[mine.plate] or 1, nows.height[mine.plate] or 1)
			end
		end)
	end
end
local function ApplyOpacity(plate, opacity)
	if opacity and opacity >= 0.999 then
		opacity = nil
	end
	if opacities[plate] ~= opacity then
		opacities[plate] = opacity
		if ns.RefreshPlateAlpha then ns.RefreshPlateAlpha(plate) end
	end
end

-- How long a plate takes to change its opacity or size a whole 100%: CineMode's Fading
-- (the mock, 2026-11-25: "why not just use the base cinemode setting that the user sets?"),
-- Combat fade in time in a fight, else Fade in time. (Its own Change time slider, gone.)
function ns.PlateChangeTime()
	local db = ns.db or {}
	if InCombatLockdown and InCombatLockdown() == true then
		return tonumber(db.combatFadeInTime) or ns.DEFAULTS.combatFadeInTime or 0.2
	end
	return tonumber(db.fadeInTime) or ns.DEFAULTS.fadeInTime or 1.5
end
-- A plate's opacity and size don't jump to a new row's: they move toward
-- it, a whole 100% in ns.PlateChangeTime, turning
-- back from wherever they are if it changes again (the elite rules, a
-- camera turned from the elite and back). A plate just come starts at its
-- own (settled: [plate] = true once it has).
local goals = { opacity = {}, width = {}, height = {} }
settled = {}
-- The When check's view of each plate: the rows that fit it as it last
-- looked (sig[plate] = { kinds..., n = how many }), and a count of every
-- refresh of the plate's mark from anywhere (stamp[plate]), so a refresh
-- by an event between checks makes the next check refresh it again.
-- (On ns: this file's main chunk is at Lua's 200 locals.)
ns.plateMarkCheck = { sig = setmetatable({}, { __mode = "k" }), stamp = setmetatable({}, { __mode = "k" }) }
ns.plateMarkCheck.levels = levels -- (for Tools/offline/platemarkskip.lua: the parts' levels)
local easer = ns.TimedFrame("Plates/PlateParts.lua")
easer:Hide()
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
ns.SetOnUpdate(easer, ns.Profiled("Plate parts easer", function(self, elapsed)
	local time = ns.PlateChangeTime()
	local step = time > 0 and elapsed / time or 1
	for plate, goal in pairs(goals.opacity) do
		local now = opacities[plate] or 1
		local value = now < goal and math.min(goal, now + step) or math.max(goal, now - step)
		ApplyOpacity(plate, value)
		if value == goal then goals.opacity[plate] = nil end
	end
	for what, list in pairs(nows) do
		for plate, goal in pairs(goals[what]) do
			local now = list[plate] or 1
			local value = now < goal and math.min(goal, now + step) or math.max(goal, now - step)
			list[plate] = value
			ApplySize(plate)
			if value == goal then goals[what][plate] = nil end
		end
	end
	if not (next(goals.opacity) or next(goals.width) or next(goals.height)) then
		self:Hide()
	end
end))
-- (What, its value now and the goal, 1 for none; jump: there at once.)
local function MoveTo(what, plate, now, goal, jump)
	if jump or math.abs(now - goal) < 0.001 then
		goals[what][plate] = nil
		if what == "opacity" then
			ApplyOpacity(plate, goal)
		else
			nows[what][plate] = goal
			ApplySize(plate)
		end
		return
	end
	goals[what][plate] = goal
	easer:Show()
end
function SetPlateSize(plate, size, level, jump)
	if not (ns.plateSizes.width or ns.plateSizes.height) then
		return
	end
	for what, list in pairs(nows) do
		local goal = size and size[what]
		MoveTo(what, plate, list[plate] or 1, goal and level > 0 and 1 - level * (1 - goal) or 1, jump)
	end
end
function SetPlateOpacity(plate, opacity, level, jump)
	MoveTo("opacity", plate, opacities[plate] or 1, opacity and level > 0 and 1 - level * (1 - opacity) or 1, jump)
end
-- (A plate gone: its own size back, nothing left moving.)
function ForgetPlateLook(plate)
	goals.opacity[plate], goals.width[plate], goals.height[plate], settled[plate] = nil, nil, nil, nil
	nows.width[plate], nows.height[plate] = nil, nil
	ApplySize(plate)
	opacities[plate] = nil
end
end

-- The mouse leaving a unit has no event: while a plate has the mouseover
-- mark, looked at now and then to see it's still the mouse's.
local MOUSEOVER_CHECK = 0.1
local mouseoverWatch = ns.TimedFrame("Plates/PlateParts.lua")
mouseoverWatch:Hide()

-- Shows or hides a plate's mark and colors as the rows that fit it say.
local function RefreshTargetArrow(plate)
	if not plate or not ns.Reachable(plate) then
		return
	end
	local stamp = ns.plateMarkCheck.stamp
	stamp[plate] = (stamp[plate] or 0) + 1
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	-- (None while the Style hub's Nameplates page is switched off.)
	-- (Smart's rows, their own switch since 2026-11-17, under Default's.)
	local notMine = plate ~= PersonalPlate() -- (asked once a refresh)
	local level = notMine and ns.StyleOn("plateMarks") and levels.TargetArrow or 0
	local kind, kinds, hovered, opacity, size
	if level > 0 then
		kind, kinds, hovered, opacity, size = PlateLook(plate, unit)
		-- (No mark over a plate only our hold keeps up, invisible: your game
		-- settings show none there. Plates/FollowGame.lua.)
		if kind and ns.plates.HeldBack(unit) then kind = nil end
	end
	-- (Its row's Look: bar, border, name and level box. PlateRowLook.lua.)
	if ns.ApplyPlateRowLook and ((level > 0 and ns.PlateLooksOn()) or ns.PlateLookNow(plate)) then
		-- (false: no row fits, the name still Name Style's All names'.)
		local row
		if level > 0 and unit then row = LookRow(plate, unit) end
		ns.ApplyPlateRowLook(plate, row)
	end
	local jump = not settled[plate]
	settled[plate] = true
	SetPlateOpacity(plate, opacity, level, jump)
	SetPlateSize(plate, size, level, jump)
	if hovered then
		mouseoverPlate = plate
		mouseoverWatch:Show()
	elseif mouseoverPlate == plate then
		mouseoverPlate = nil
	end
	local arrow = arrows[plate]
	-- (Its own colors, each part in its row's, as their Also colors say. Smart's rows off:
	-- Default's colors alone, while Nameplate Style's on and any is set.)
	-- (2026-11-26: Default's colors at their own level, the Show in row's eased in and
	-- out at CineMode's fade times (UpdatePlateParts): they painted at full outside it
	-- and snapped as CineMode came and went.)
	local kindLevel = notMine and levels.KindColors or 0
	if level <= 0 and kindLevel > 0 then
		kinds = ns.PlateKinds.Only(unit)
	end
	TintTarget(plate, level, unit, kinds, kindLevel)
	if not kind then
		level = 0
	end
	if level <= 0 then
		if arrow then
			arrow:Hide()
			arrow.styled = false -- (styled again for its next unit)
		end
		return
	end
	arrow = TargetArrow(plate)
	if arrow then
		if arrow.styled ~= kind then
			StyleArrow(arrow, unit, kind)
		end
		-- (At its own opacity: Opacity, the mark's; Alpha is the plate's.)
		arrow:SetAlpha(level * (ArrowSetting("Opacity", kind) or 1))
		arrow:Show()
	end
end

-- /cine debug marks: each plate's mark now, and why it sits where it does
-- (the Height setting, how much of the plate shows and from what, where the
-- mark over the plate ended up).
-- (A plate's mark frame, if one's made: for /cine debug platerange.)
function ns.PlateMarkFrame(plate) return arrows[plate] end

function ns.ReportTargetMarks()
	local function Num(value)
		if type(value) ~= "number" then return tostring(value) end
		return Known(value) and ("%.2f"):format(value) or "secret"
	end
	ns.Print(("marks: client %s, combat %s, page %s, Target Indicator row %s, Height %s (no plate %s), target %s"):format(
		ns.isRetail and "retail" or "forever", tostring(InCombatLockdown()),
		ns.StyleOn("plateMarks") and "on" or "off", Num(levels.TargetArrow),
		tostring(Style("targetArrowY")), tostring(Style("targetArrowBareY")), tostring(UnitExists("target"))))
	-- (The game's Show Offscreen Nameplates: the elite rules see only plates.)
	local on, off = ns.OFFSCREEN_PLATE_CVARS, ns.NO_OFFSCREEN_PLATE_CVARS
	ns.Print(("  offscreen plates: game setting %s, held by CineMode %s, Allow offscreen %s, yours saved %s"):format(
		tostring(GetCVar("nameplateShowOffscreen")),
		on and on.active and "on" or off and off.active and "off" or "no", tostring(ns.db.plateOffscreen),
		tostring(ns.db.savedCVars and ns.db.savedCVars.nameplateShowOffscreen)))
	-- (Each row's When now, top to bottom.)
	local when = {}
	for _, kind in ipairs(MarkOrder()) do
		when[#when + 1] = kind .. (whenNow[kind] == false and " no" or " yes")
	end
	ns.Print("  order and fits now: " .. table.concat(when, ", ") .. ", others "
		.. (whenNow.others == false and "no" or "yes") .. (OthersOn() and " (changed)" or " (the game's)"))
	local any = false
	for plate, arrow in pairs(arrows) do
		if arrow:IsShown() then
			any = true
			local okAlpha, alpha = pcall(plate.GetAlpha, plate)
			local okHigh, high = pcall(arrow.GetHeight, arrow)
			-- (Where it ended up can't be asked on retail: its plate is restricted.)
			local okPoint, _, _, _, x, y = pcall(arrow.over.GetPoint, arrow.over, 1)
			if not okPoint then
				x, y = "restricted", ""
			end
			local okTop, top = pcall(arrow.over.GetTop, arrow.over)
			local okBarTop, barTop = pcall(arrow.GetTop, arrow)
			-- (Any frame it's in that cuts off what's drawn outside it: a mark
			-- moved below the plate went missing.)
			local clips, frame = {}, arrow
			while frame do
				local okClip, clip = pcall(frame.DoesClipChildren, frame)
				if okClip and clip then
					local okName, name = pcall(frame.GetDebugName, frame)
					clips[#clips + 1] = okName and tostring(name) or "?"
				end
				frame = frame:GetParent()
			end
			ns.Print("    clipped by: " .. (#clips > 0 and table.concat(clips, ", ") or "nothing"))
			local unitFrame = plate.UnitFrame
			local bar = unitFrame and (unitFrame.HealthBarsContainer or unitFrame.healthBar)
			local function Alpha(frame)
				if not frame then return "none" end
				local okOwn, own = pcall(frame.GetAlpha, frame)
				return Num(okOwn and own or nil) .. "/" .. Num(Opacity(frame))
			end
			ns.Print(("    game draws: bar %s, name %s; eased showing %s; alpha own/effective: plate %s, " ..
				"unit frame %s, bar %s, name %s"):format(
				tostring(unitFrame and Seen(bar)), tostring(unitFrame and Seen(unitFrame.name)), Num(arrow.showing),
				Alpha(plate), Alpha(unitFrame), Alpha(bar), Alpha(unitFrame and unitFrame.name)))
			ns.Print(("  %s (%s): style %s, overY %s, showing %s = alpha %s x max(health %s, name %s) x body %s; " ..
				"name alone %s, sight %s; bar height %s; mark at %s, %s; mark top %s over bar top %s"):format(
				tostring(arrow.styled), tostring(plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)),
				tostring(ArrowSetting("Style", arrow.styled)),
				Num(arrow.overY), Num(PlateShowing(plate)), okAlpha and Num(alpha) or "error",
				Num(levels.Health), Num(levels.Name), Num(bodyShare[plate] or 1), Num(nameShare[plate]),
				Num(sight[plate]), okHigh and Num(high) or "error",
				Num(x), Num(y), okTop and Num(top) or "error", okBarTop and Num(barTop) or "error"))
		end
	end
	if not any then
		ns.Print("  no mark showing: target, focus or hover a unit first")
	end
	-- (Each plate's size: the row it goes by and its Width and Height, the
	-- health bar container's size now and its own, the cast bar container's
	-- width and its inset now (own: the game's), or why it's not sized.)
	ns.Print(("  page Width %s Height %s (every plate's)"):format(Num(Style("plateStyleWidth")),
		Num(Style("plateStyleHeight"))))
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unitFrame = plate.UnitFrame
		local unit = plate.namePlateUnitToken or (unitFrame and unitFrame.unit)
		local row = (levels.TargetArrow or 0) > 0 and unit and FittingRow(plate, unit)
		local bar = unitFrame and unitFrame.HealthBarsContainer
		local cast = unitFrame and unitFrame.CastBarsContainer
		local own = bar and ownSizes[bar]
		local width, height = Number(pcall(bar and bar.GetWidth or error, bar)), Number(pcall(bar and bar.GetHeight or error, bar))
		local frameWidth = Number(pcall(unitFrame and unitFrame.GetWidth or error, unitFrame))
		local castWidth = Number(pcall(cast and cast.GetWidth or error, cast))
		ns.Print(("  size %s: row %s, its Width %s Height %s; bar %sx%s, own %s, cast bar %s inset %s (own %s), ours %s/%s%s%s"):format(
			tostring(unit), tostring(row), row and Num(ArrowSetting("PlateWidth", row)) or "-",
			row and Num(ArrowSetting("PlateHeight", row)) or "-", Num(width), Num(height),
			own and (Num(own.width) .. "x" .. Num(own.height)) or "-", Num(castWidth),
			frameWidth and castWidth and Num((frameWidth - castWidth) / 2) or "-", own and Num(own.inset) or "-",
			Num(nows.width[plate]), Num(nows.height[plate]),
			sizeSkipped[plate] and ", not sized: " .. sizeSkipped[plate] or "",
			ns.plateSizes.width and (ns.plateSizes.height and "" or " (this client: width only)")
				or " (this client: not sized)"))
	end
end

-- The Soft target row's watch: which plate has it. The game drops the soft target again and again as you
-- turn, mostly back on the same enemy a moment later (rule forever.softtarget.enemy-event-and-flicker), so
-- its plate keeps the row HOLD seconds after it's gone; a new one takes it at once. Events only while the
-- row is on (Listen, from UpdateWhen), one timer at a time, and only the old and new plates drawn again.
do
	local soft = ns.softMark
	local frame = ns.TimedFrame("Plates/PlateParts.lua")
	local function Give(plate, unit)
		local was = soft.plate
		soft.plate, soft.unit, soft.gone = plate, unit, nil
		if was == plate or (levels.TargetArrow or 0) <= 0 then return end
		if was then RefreshTargetArrow(was) end
		if plate then RefreshTargetArrow(plate) end
	end
	local waiting = false
	local function Over()
		waiting = false
		if not soft.gone then return end
		local left = soft.gone + soft.HOLD - GetTime()
		if left > 0.01 then
			waiting = true
			ns.TimedAfter("Plates/PlateParts.lua", left, Over)
		else
			Give(nil)
		end
	end
	local function Look()
		local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "softenemy")
		plate = ok and plate or nil
		if plate then
			return Give(plate, plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
		end
		if not soft.plate then return end
		-- (Another one with no plate, or the old one dead: let go at once.)
		if Ask(UnitExists, "softenemy") or soft.unit and Ask(UnitIsDead, soft.unit) then return Give(nil) end
		if soft.gone then return end
		soft.gone = GetTime()
		if not waiting then
			waiting = true
			ns.TimedAfter("Plates/PlateParts.lua", soft.HOLD, Over)
		end
	end
	frame:SetScript("OnEvent", ns.Profiled("Plate soft target mark", function(_, event, unit)
		if event == "PLAYER_SOFT_ENEMY_CHANGED" then return Look() end
		if not Known(unit) then return ns.NoteSecretSkip("Plate soft target mark") end
		if event == "NAME_PLATE_UNIT_ADDED" then
			if not soft.plate then Look() end
		elseif unit == soft.unit then
			-- (The plate goes back to the game's pool: the watcher below clears what's on it.)
			soft.plate, soft.unit, soft.gone = nil, nil, nil
		end
	end))
	function soft.Listen(on)
		if (soft.on or false) == on then return end
		soft.on = on
		for _, event in ipairs({ "PLAYER_SOFT_ENEMY_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
			-- (pcall: a client without soft targeting.)
			pcall(on and frame.RegisterEvent or frame.UnregisterEvent, frame, event)
		end
		if on then Look() else Give(nil) end
	end
end

-- Every plate's mark looked at again (a new target, focus or mouseover).
local function RefreshMarks()
	ns.shownMarkRows.at = nil -- (settings or When may have changed: rows looked at again)
	if (levels.TargetArrow or 0) > 0 or next(arrows) or next(tints) or next(opacities) or next(ownSizes)
		or ns.PlateKinds.On() then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			RefreshTargetArrow(plate)
		end
	end
end

-- The When grid's rows looked at twice a second, the marks again as one
-- starts or stops fitting (a fight starting, a zone changing...).
local WHEN_CHECK = 0.5
-- (Runs only while the marks are on: no loop at all otherwise.)
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
-- Whether the rows that fit a plate changed since the check last looked (or
-- something else refreshed its mark since): sig and stamp, markCheck.
function ns.plateMarkCheck.Changed(plate)
	local markCheck = ns.plateMarkCheck
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	local sig = markCheck.sig[plate]
	local changed = sig == nil or sig.stamp ~= markCheck.stamp[plate]
	if not sig then
		sig = {}
		markCheck.sig[plate] = sig
	end
	local n, kind, at = 0, nil, nil -- luacheck: ignore 311 (kind: set by the first FittingRow)
	repeat
		kind, at = FittingRow(plate, unit, at and at + 1 or nil)
		if kind then
			n = n + 1
			if sig[n] ~= kind then sig[n], changed = kind, true end
		end
	until not kind or not at
	if sig.n ~= n then
		for i = n + 1, sig.n or 0 do sig[i] = nil end
		sig.n, changed = n, true
	end
	return changed
end
-- Whether a plate's unit plainly can't attack you (the game says no, not
-- secret) and its last rows had no aggro or tapped row: the When check
-- leaves it while only those rows can change. Test: Tools/offline/platemarkskip.lua.
function ns.plateMarkCheck.PlainlyFriend(plate)
	local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
	if unit == nil then return false end
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok or not Known(can) or can ~= false then return false end
	local sig = ns.plateMarkCheck.sig[plate]
	for i = 1, sig and sig.n or 0 do
		local base = ns.MarkRowBase(sig[i])
		if AGGRO_ROWS[base] or base == "tapped" then return false end
	end
	return true
end
-- (On ns too, Dev/PerfTest.lua step 14 weighs one call.)
function ns.plateMarkCheck.WhenTick()
	if (levels.TargetArrow or 0) <= 0 then return end
	-- (The When grid's rows changed: every plate. The aggro rows too: an enemy
	-- joining a fight has no event of its own; and the rows with a Distance:
	-- none for moving either. For those, only the plates whose fitting rows
	-- changed: every plate's mark redone twice a second was 1.5 ms and 5 KB a
	-- check with 40 plates in Stormwind, run q2b27 2026-12-02.)
	-- (ns.perfOld.markCheck: as before f772b3c, every plate each check:
	-- Dev/PerfTest.lua's turn step weighs it against today's.)
	local markCheck = ns.plateMarkCheck
	if UpdateWhen() or (ns.perfOld and ns.perfOld.markCheck and (AggroRowsOn() or DistanceRowsOn())) then
		markCheck.walk = nil -- (every plate now: a walk under way has nothing left to do)
		RefreshMarks()
	elseif AggroRowsOn() or DistanceRowsOn() then
		ns.shownMarkRows.at = nil -- (as RefreshMarks: rows looked at again)
		-- (With no Distance row, only the aggro and tapped rows can change here,
		-- and neither fits a unit that can't attack you: those plates are left,
		-- unless their last rows had one (it stopped being an enemy). Every
		-- plate's rows worked out was most of the check in a city, ~40 friendly
		-- plates, /perf 2026-12-03. ns.perfOld.markAggro: every plate, as before.)
		markCheck.skipFriends = not DistanceRowsOn() and not (ns.perfOld and ns.perfOld.markAggro)
		-- (The plates walked WALK_STEP a frame, not all in one: 0.9-2.7 ms in
		-- one frame twice a second with 40 plates, /perf 2026-12-03. A row
		-- changing shows a few frames later, well inside the half second.
		-- ns.perfOld.markWalk: all in one frame, as before.)
		markCheck.walk, markCheck.walkAt = markCheck.PlatesUp(), 0
		if markCheck.WalkStep() then markCheck.walker:Show() end
	end
end
-- The plates up now, for the walk: the kept units' plates in one kept list.
-- (ns.perfOld.markList: the game's new list, as before.)
function ns.plateMarkCheck.PlatesUp()
	local markCheck = ns.plateMarkCheck
	if ns.perfOld and ns.perfOld.markList then return C_NamePlate.GetNamePlates() end
	local list = wipe(markCheck.list)
	for unit in pairs(markCheck.units) do
		local plate = C_NamePlate.GetNamePlateForUnit(unit)
		if plate then list[#list + 1] = plate end
	end
	return list
end
-- One frame's share of the walk: whether any plates are left.
ns.plateMarkCheck.WALK_STEP = 8
function ns.plateMarkCheck.WalkStep()
	local markCheck = ns.plateMarkCheck
	local list = markCheck.walk
	if not list then return false end
	local from = markCheck.walkAt
	local to = (ns.perfOld and ns.perfOld.markWalk) and #list or math.min(#list, from + markCheck.WALK_STEP)
	for i = from + 1, to do
		local plate = list[i]
		-- (A plate let go since the walk began: no unit, nothing to mark. One
		-- given another unit: worked out for the one it has now.)
		if ns.Reachable(plate) and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
			and not (markCheck.skipFriends and markCheck.PlainlyFriend(plate)) and markCheck.Changed(plate) then
			RefreshTargetArrow(plate)
			markCheck.sig[plate].stamp = markCheck.stamp[plate]
		end
	end
	if to >= #list then
		markCheck.walk = nil
		return false
	end
	markCheck.walkAt = to
	return true
end
-- (Tests and benches: one check and every step of its walk at once, the
-- whole check's work as before the walk was spread.)
function ns.plateMarkCheck.WhenTickAll()
	ns.plateMarkCheck.WhenTick()
	while ns.plateMarkCheck.WalkStep() do end
end
ns.plateMarkCheck.walker = ns.TimedFrame("Plates/PlateParts.lua")
ns.plateMarkCheck.walker:Hide()
ns.SetOnUpdate(ns.plateMarkCheck.walker, ns.Profiled("Plate marks When check step", function(self)
	if not ns.plateMarkCheck.WalkStep() then self:Hide() end
end))
-- (With no plate up, asleep till one's added: nothing to mark, and a When
-- row changing then is worked out as the first one comes (UpdateWhen at its
-- first check). The plates up counted by their events, put right from the
-- game's list at each loading screen. 2026-12-03, the rest sleep;
-- ns.perfOld.markSleep: checking on, as before.)
ns.plateMarkCheck.loop = ns.TimedFrame("Plates/PlateParts.lua")
ns.plateMarkCheck.up = 0
ns.FeatureLoop(ns.plateMarkCheck.loop, ns.Profiled("Plate marks When check", function()
	ns.plateMarkCheck.WhenTick()
end), function()
	return (levels.TargetArrow or 0) > 0
		and (ns.plateMarkCheck.up > 0 or (ns.perfOld and ns.perfOld.markSleep) or false)
end, WHEN_CHECK)
ns.plateMarkCheck.counter = ns.TimedFrame("Plates/PlateParts.lua")
for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD" }) do
	ns.plateMarkCheck.counter:RegisterEvent(event)
end
-- (The units with a plate up, kept from the same events: the walk's list is
-- made from them into one kept table (PlatesUp), not a new one from
-- C_NamePlate.GetNamePlates() each check, 2026-12-04. Put right from the
-- game's list at each loading screen.)
ns.plateMarkCheck.units = {}
ns.plateMarkCheck.list = {}
ns.plateMarkCheck.counter:SetScript("OnEvent", function(_, event, unit)
	local markCheck = ns.plateMarkCheck
	local was = markCheck.up
	if event == "NAME_PLATE_UNIT_ADDED" then
		markCheck.up = was + 1
		-- (A secret unit can't key the list: counted, left out of it, and the rest left as an error left it. 2026-12-16.)
		if not Known(unit) then return ns.NoteSecretSkip("Plate marks counter") end
		if type(unit) == "string" then markCheck.units[unit] = true end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		markCheck.up = math.max(0, was - 1)
		if not Known(unit) then return ns.NoteSecretSkip("Plate marks counter") end
		if type(unit) == "string" then markCheck.units[unit] = nil end
	elseif C_NamePlate and C_NamePlate.GetNamePlates then
		local plates = C_NamePlate.GetNamePlates()
		markCheck.up = #plates
		wipe(markCheck.units)
		for _, plate in ipairs(plates) do
			local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if type(token) == "string" then markCheck.units[token] = true end
		end
	end
	if (was == 0) ~= (markCheck.up == 0) then
		if markCheck.up > 0 then ns.NoteLoopWake("Plate marks When check", event) end
		ns.WakeFeatureLoop(markCheck.loop)
	end
end)

local mouseoverAt = 0
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
ns.SetOnUpdate(mouseoverWatch, ns.Profiled("Plate parts mouseover watch", function(self)
	local now = GetTime()
	if now < mouseoverAt then
		return
	end
	mouseoverAt = now + MOUSEOVER_CHECK
	if not mouseoverPlate then
		self:Hide()
	elseif not PlateOf("mouseover", mouseoverPlate) then
		RefreshTargetArrow(mouseoverPlate)
	end
end))

-- After a change on the Target Indicator page: the arrows styled anew.
function ns.RefreshTargetArrows()
	-- (Rows' looks worked out again: a setting changed. PlateRowLook.lua.)
	if ns.PlateLooksChanged then ns.PlateLooksChanged() end
	UpdateWhen()
	for _, arrow in pairs(arrows) do
		arrow.styled = false
	end
	RefreshMarks()
end

-- A plate's icons (class, role, quest), its mark and its row's look (the role icon goes by where the class icon is).
function ns.RefreshPlateLook(plate)
	-- (Showing nothing: done as it wakes. PlateSleep.lua.)
	if ns.PlateAsleep(plate) then
		return
	end
	RefreshClass(plate)
	RefreshRoleIcon(plate)
	RefreshQuestIcon(plate)
	if ns.RefreshPlateExtras then ns.RefreshPlateExtras(plate) end
	RefreshTargetArrow(plate)
end
-- (A plate woken: its parts, our name on it and its icons drawn again.)
ns.plateSleep.OnWake(function(plate)
	ApplyPlate(plate, PersonalPlate())
	ns.DirtyPlateName(plate)
	ns.RefreshPlateLook(plate)
end)

local function RefreshPlateLooks()
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			ns.RefreshPlateLook(plate)
		end
	end
end
ns.RefreshPlateIcons = RefreshPlateLooks -- (the Icons page's settings: PlateIcons.lua)

local function AnyClassIcons()
	for _, part in ipairs(ns.PLATE_ICON_PARTS) do
		if (levels[part] or 0) > 0 then
			return true
		end
	end
	return false
end

-- A plate given a new unit takes the parts' alphas (or lets go of its last
-- unit's), and its class and role icons. One whose player changes sides (a
-- duel starting) swaps icon rows; roles are read again when the group changes.
local SELF_UNITS = { player = true, target = true, focus = true, mouseover = true }
local watcher = ns.TimedFrame("Plates/PlateParts.lua")
watcher:RegisterEvent("NAME_PLATE_UNIT_ADDED")
watcher:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
watcher:RegisterEvent("UNIT_FACTION")
watcher:RegisterEvent("GROUP_ROSTER_UPDATE")
watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
watcher:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
watcher:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
watcher:RegisterEvent("UNIT_TARGET")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
-- (Not every client has these.)
pcall(watcher.RegisterEvent, watcher, "PLAYER_ROLES_ASSIGNED")
pcall(watcher.RegisterEvent, watcher, "PLAYER_FOCUS_CHANGED")
-- (Timed: 2026-11-28 profiler audit, untimed hot code.)
watcher:SetScript("OnEvent", ns.Profiled("Plate parts events", function(_, event, unit)
	if not (ns.db and C_NamePlate and C_NamePlate.GetNamePlateForUnit) then
		return
	end
	-- (A fight over: a class or role hidden in it, asked again.)
	if event == "PLAYER_REGEN_ENABLED" then
		if AnyClassIcons() then RefreshPlateLooks() end
		ns.RefreshAllNameIcons()
		return
	end
	if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
		wipe(plateRole)
		ns.RefreshAllNameIcons()
		if (levels.TargetArrow or 0) > 0 and AggroRowsOn() then
			RefreshMarks() -- (Aggro on non-tank: who's the tank)
		end
		if AnyClassIcons() or next(roleIcons) then
			RefreshPlateLooks()
		end
		return
	end
	-- (The old target's plate and the new one's ease their scales: our names on
	-- them kept one size through it. See ns.plateNameCounter.)
	if FAR_USED and event == "PLAYER_TARGET_CHANGED" then ns.plateNameCounter.Watch() end
	-- (Your new target's name still fading in: shown at once. One plate lookup a
	-- target change, an apply only when it was fading.)
	if event == "PLAYER_TARGET_CHANGED" and not ns.plateTargetFadeOld then
		local okPlate, targetPlate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
		if okPlate and targetPlate and sight[targetPlate] then
			sight[targetPlate] = nil
			ApplyPlate(targetPlate, PersonalPlate())
		end
	end
	-- (The marks move to the new target's, focus's or mouseover's plate.)
	-- (The mouse on a new unit: only the plates it left and reached. Mouseover enters a plate's mark only
	-- through its own plate (FittingRow's PlateOf("mouseover"), Effects' hover.leaving, which refreshes the
	-- plates it lets go itself). Every plate's mark redone was ~1.4 ms and 3.4 KB an event, 3-5 events a
	-- second turning in a crowd, and stamped every plate for the When check to redo again: the turning
	-- bench, 2026-12-03.)
	if event == "UPDATE_MOUSEOVER_UNIT" then
		ns.shownMarkRows.at = nil -- (as RefreshMarks: rows looked at again)
		local check = ns.plateMarkCheck
		if (levels.TargetArrow or 0) > 0 or next(arrows) or next(tints) or next(opacities) or next(ownSizes)
			or ns.PlateKinds.On() then
			local ok, now = pcall(C_NamePlate.GetNamePlateForUnit, "mouseover")
			now = ok and now or nil
			local was, marked = check.hoverWas, mouseoverPlate
			check.hoverWas = now
			if now then RefreshTargetArrow(now) end
			if was and was ~= now then RefreshTargetArrow(was) end
			if marked and marked ~= now and marked ~= was then RefreshTargetArrow(marked) end
		else
			check.hoverWas = nil
		end
		return
	end
	if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
		RefreshMarks()
		return
	end
	-- (Your target coming after you, or leaving off: its mark to aggro's and back.)
	-- (Who an enemy's after changing: the aggro rows' plates looked at again,
	-- an enemy's own when it picks a new target, every plate when threat moves.)
	if event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_TARGET" then
		if (levels.TargetArrow or 0) > 0 and AggroRowsOn() and type(unit) == "string" then
			if not Known(unit) then return ns.NoteSecretSkip("Plate parts threat and target events") end
			if unit:find("^nameplate") then
				RefreshTargetArrow(C_NamePlate.GetNamePlateForUnit(unit))
			elseif SELF_UNITS[unit] then
				RefreshMarks()
			end
			-- (A group member's own: not every plate for each, dozens a second
			-- in a raid. Aggro goes by the enemy's target, its plate's event,
			-- and the When check's twice a second catches the rest.)
		end
		return
	end
	if event == "UNIT_FACTION" and not (type(unit) == "string" and Known(unit) and unit:find("^nameplate")) then
		if not Known(unit) then return ns.NoteSecretSkip("Plate parts faction events") end
		-- (Your own PvP flag on or off: enemy players' names go red or yellow.)
		if unit == "player" and AnyFaded() then ApplyAll() end
		return
	end
	if issecretvalue and issecretvalue(unit) then return ns.NoteSecretSkip("Plate parts plate events") end
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	if not plate then
		-- (The names test's trail: a plate event with no plate found for it.)
		if ns.plateNameTrail then ns.plateNameTrail(nil, ("%s %s: no plate for it"):format(event, tostring(unit))) end
		return
	end
	if ns.plateNameTrail then ns.plateNameTrail(plate, ("%s %s"):format(event, tostring(unit))) end
	-- (A new plate's name starts hidden: see sight.)
	if event == "NAME_PLATE_UNIT_ADDED" then
		-- (Your target's plate coming into range grows to its scale: our name kept
		-- one size through it. See ns.plateNameCounter.)
		-- (And no sight fade for it: its name shows at once, decided 2026-12-16.
		-- One UnitIsUnit a plate added.)
		local okTarget, isTarget = pcall(UnitIsUnit, unit, "target")
		local isYourTarget = okTarget and Known(isTarget) and isTarget and true or false
		if FAR_USED and isYourTarget then ns.plateNameCounter.Watch() end
		-- (The unit frame the game gave it from its pool: our text from the plate
		-- that had it before, hidden, should a removal ever have missed it. One
		-- drawn for this plate already is kept. See the removal below.)
		local fresh = Usable(plate.UnitFrame) and texts[plate.UnitFrame]
		if fresh and fresh.plate ~= plate and not ns.plateGoneFrameOld then
			ns.HidePlateOwnName(plate.UnitFrame)
			fresh.plate = nil
		end
		-- (The same for target colors another plate left on it.)
		if Usable(plate.UnitFrame) and not ns.plateGoneFrameOld then ns.PlateTintLeft(plate, plate.UnitFrame) end
		sight[plate] = not ns.namesTestNoSight and not (isYourTarget and not ns.plateTargetFadeOld) and 0 or nil -- (the names test's no sight check step: shown)
		local near = ns.plateSightNear
		near.is[plate], near.at[plate], near.back[plate] = nil, nil, nil -- (a new unit: asked again)
		-- (Back from a moment out of view with its name showing: shown at once.)
		local okGuid, guid = pcall(UnitGUID, unit)
		if okGuid and type(guid) == "string" and Known(guid) and near.left[guid] then
			if GetTime() - near.left[guid] <= near.RETURN then
				sight[plate] = nil
				near.back[plate] = true
				near.out[plate] = near.leftOut[guid]
			end
			near.left[guid], near.leftOut[guid] = nil, nil
		end
		if ns.AddonUp("Questie") then
			ns.FindQuestieIconSoon(plate)
		end
		-- (Other addons make their quest mark as the plate comes, after us or
		-- before: one it has from another unit held at once, a new one a frame on.)
		if ns.plateQuestMarks.up then
			ns.plateQuestMarks.Find(plate)
			ns.TimedAfter("Plates/PlateParts.lua", 0, function()
				if ns.plateQuestMarks.Find(plate) or ns.plateQuestMarks.Held(plate) then RefreshQuestIcon(plate) end
			end)
		end
	end
	if event == "NAME_PLATE_UNIT_REMOVED" then
		-- (Its name showing as it goes: kept a moment for its return. See plateSightNear.)
		local near, now = ns.plateSightNear, GetTime()
		if nameShare[plate] and (sight[plate] or 1) > 0.5 then
			local okGuid, guid = pcall(UnitGUID, unit)
			if okGuid and type(guid) == "string" and Known(guid) then near.left[guid], near.leftOut[guid] = now, near.out[plate] end
		end
		if now >= near.pruneAt then
			near.pruneAt = now + 10
			for guid, at in pairs(near.left) do
				if now - at > near.RETURN then near.left[guid], near.leftOut[guid] = nil, nil end
			end
		end
		plateClass[plate], plateRole[plate] = nil, nil
		kindParts.kinds[plate] = nil
		if ns.PlateTypeForget then ns.PlateTypeForget(plate) end
		bodyShare[plate], nameShare[plate], markShare[plate], textShare[plate] = nil, nil, nil, nil
		bandOf[plate], swaps[plate] = nil, nil
		sight[plate], dimSince[plate], clearSince[plate] = nil, nil, nil
		ns.plateSightNear.is[plate], ns.plateSightNear.at[plate] = nil, nil
		ns.plateSightNear.service[plate], ns.plateSightNear.far[plate] = nil, nil
		ns.plateSightNear.out[plate], ns.plateSightNear.outAt[plate], ns.plateSightNear.turn[plate] = nil, nil, nil
		ns.plateSightNear.seen[plate], ns.plateSightNear.since[plate] = nil, nil
		-- The unit frame it had, let go of. On WoW Forever a plate's unit frame
		-- comes from a pool: the game gives it back before this runs
		-- (plate.UnitFrame nil here, Blizzard_NamePlateBase's ReleaseUnitFrame)
		-- and hands it to the next plate that comes, with whatever of ours is still
		-- on it. Our text left showing drew under an enemy plate's bar, in another
		-- unit's name or color (Discord, 2026-11-30). Found by the plate our
		-- text was last drawn for (text.plate). (ns.plateGoneFrameOld: the old
		-- way, for the names test's before/after, Dev/NpcNamesTest.lua.)
		local had = Usable(plate.UnitFrame) and plate.UnitFrame or nil
		if not ns.plateGoneFrameOld then
			local Gone = ns.platePartsKept.TextGone
			-- (The one text that claims it, by ns.plateTextOf: a walk of every
			-- text a removal before, ~40-80 texts at 11 removals a second walking
			-- a city street. ns.perfOld.textWalk, or two claims seen: the walk.)
			local claimer = ns.plateTextOf[plate]
			ns.plateTextOf[plate] = nil
			if ns.plateTextDouble or (ns.perfOld and ns.perfOld.textWalk) then
				ns.plateTextDouble = nil
				for unitFrame, text in pairs(texts) do
					if text.plate == plate then Gone(unitFrame, text, had) end
				end
			elseif claimer and texts[claimer] and texts[claimer].plate == plate then
				Gone(claimer, texts[claimer], had)
			end
		end
		local gone = had and texts[had]
		if gone then gone.size, gone.px = nil, nil end
		if had then
			CentreName(had, false)
			OwnName(plate, nil)
			if ns.PlateLayoutNameOnly then ns.PlateLayoutNameOnly(plate, nil) end
			ns.platePartsKept.LetGo(had)
		end
		if icons[plate] then
			icons[plate]:Hide()
		end
		if roleIcons[plate] then
			roleIcons[plate]:Hide()
		end
		if questIcons[plate] then
			questIcons[plate]:Hide()
		end
		questieIcons[plate] = nil
		if ns.plateQuestMarks.up then ns.plateQuestMarks.Gone(plate) end
		if arrows[plate] then
			arrows[plate]:Hide()
			arrows[plate].styled = false
		end
		TintTarget(plate, 0)
		-- (Its frame gone already, its target colors on it too: see had above.)
		if not had and not ns.plateGoneFrameOld then ns.PlateTintLeft(plate) end
		ForgetPlateLook(plate)
		return
	end
	plateClass[plate], plateRole[plate] = nil, nil
	kindParts.kinds[plate] = nil
	if ns.PlateTypeForget then ns.PlateTypeForget(plate) end
	if AnyClassIcons() or icons[plate] or roleIcons[plate] or questIcons[plate] or arrows[plate]
		or opacities[plate] or nows.width[plate] or nows.height[plate]
		or ((levels.TargetArrow or 0) > 0 and (OthersOn() or TypeRowsOn() or MasterSizeOn()
			or (ns.PlateTypesOn and ns.PlateTypesOn())))
		or (levels.KindColors or 0) > 0 then -- (Default's colors on every plate they show on. 2026-11-26)
		ns.RefreshPlateLook(plate)
	end
	-- (Looked at or not, a plate's settled now: from here on it moves.)
	settled[plate] = true
	-- (Its side or PvP flag changed: its name's color with it.)
	if (event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_FACTION") and AnyFaded() then
		ApplyPlate(plate, PersonalPlate())
	end
end))

-- From Effects, with each plate's alpha: how much of it the plate's parts
-- other than the name get (body, 0 to 1) and the name at least (name), for a
-- plate held up for its name alone (Names rows: see Effects' nameLevel).
function ns.SetPlateBody(plate, body, name, mark, text, service)
	if not plate then
		return
	end
	body = body < 1 and body or nil
	name = name > 0 and name or nil
	mark = mark and mark > 0 and mark or nil
	text = name and text and text < 1 and text or nil
	-- (Kept by the Service NPCs row: see plateSightNear.service.)
	ns.plateSightNear.service[plate] = name and service == 1 or nil
	if bodyShare[plate] == body and nameShare[plate] == name and markShare[plate] == mark and textShare[plate] == text then
		return
	end
	if ns.plateNameTrail then
		ns.plateNameTrail(plate, ("shares: body %s -> %s, name %s -> %s, text %s -> %s"):format(
			tostring(bodyShare[plate]), tostring(body), tostring(nameShare[plate]), tostring(name),
			tostring(textShare[plate]), tostring(text)))
	end
	bodyShare[plate], nameShare[plate], markShare[plate], textShare[plate] = body, name, mark, text
	if name then
		ns.WatchFarNames()
	end
	ApplyPlate(plate, PersonalPlate())
	if AnyClassIcons() or icons[plate] or roleIcons[plate] or questIcons[plate] or mark
		or (ns.QuestMarkLevel and ns.QuestMarkLevel() > 0) then
		ns.RefreshPlateLook(plate)
	end
end

-- Each frame while names show alone: names out of sight faded, swaps
-- under way faded, names sized anew as the camera zooms (Forever), and every
-- FAR_CHECK our texts' words and colours looked at again (a unit changing
-- sides, a name read late).
-- Only plates showing nothing but the name (a target's filling in has its
-- own crossfade).
local farWatch = ns.TimedFrame("Plates/PlateParts.lua")
farWatch:Hide()
local farCheckAt = 0
-- (Performance mode's Plate names lever, PerfMode.lua: at most every 25 ms, the
-- skipped frames' time added to the fade's step.)
ns.SetOnUpdate(farWatch, ns.PerfPaced(ns.Profiled("Plate names", function(self, elapsed)
	local now = GetTime()
	local personal
	-- (The camera moved in or out: see Look.)
	local nowZoom = FAR_USED and GetCameraZoom and GetCameraZoom() or 0
	if type(nowZoom) == "number" and Known(nowZoom) and nowZoom ~= zoom then
		zoom = nowZoom
		-- (Flat pixels: nothing about a name depends on the zoom, so none is sized again for it.)
		if Style("plateNameSizeBy") ~= "flat" then
			for unitFrame, text in pairs(texts) do
				if text.drawn and Usable(unitFrame.name) and unitFrame.unit then
					UpdateLook(text)
					if text.dirty then
						ns.platePartsDrawLines(text, unitFrame.name, unitFrame.unit)
					end
				end
			end
		end
	end
	-- (In sight or not: see sight. Plates showing just a name.)
	local near = ns.plateSightNear
	local fighting = InCombatLockdown()
	-- (Out of sight: fainter than any plate in view can be. The game also
	-- fades units in plain view, by distance and, with a target, the others:
	-- under the lowest of those is a wall. Not the wall fade's own value: at 1
	-- every distance fade read as a wall, qc2c0. Where the two overlap the
	-- name shows. -1: that fade is off.)
	if (near.wallAt or 0) <= now then
		local low = 1
		for _, cvar in ipairs(near.FADES) do
			local value = tonumber(GetCVar(cvar))
			if value and value >= 0 and value < low then low = value end
		end
		near.wall, near.wallAt = low - 0.05, now + FAR_CHECK
		-- (Far names' lines, and whose plate is your target's: it tells no distance.)
		near.FarLines()
		near.targetPlate = near.farOut and C_NamePlate.GetNamePlateForUnit("target") or nil
	end
	local ui = near.farOut and UIParent:GetEffectiveScale()
	for plate in pairs(nameShare) do
		local level = sight[plate] or 1
		local okAlpha, alpha = pcall(plate.GetAlpha, plate)
		-- (Within 28 yards, asked every FAR_CHECK: see plateSightNear.)
		if (near.at[plate] or 0) <= now then
			local unit, close, first = UnitOf(plate), false, near.at[plate] == nil
			if unit and not fighting then
				local okNear, answer = pcall(CheckInteractDistance, unit, 4)
				close = okNear and Known(answer) and answer == true or false
			end
			near.is[plate], near.at[plate] = close, now + FAR_CHECK
			-- Far names' step (from the camera, out of fights): a change held OUT_HOLD
			-- first, the first reading at once. None while it's on its way already.
			if unit and not fighting and not swaps[plate] then
				local was, far = near.out[plate], nil
				if not ns.PLATE_NAME_ON_EDGE then
					far = not close -- (Classic Era: 28 yards from you, as before)
				elseif plate ~= near.targetPlate then
					far = near.Far(plate, was, ui)
				end
				if far == nil then
					near.outAt[plate] = nil
					-- (Not told yet, a plate still coming up: asked again before its name shows.)
					if was == nil and near.farOut and plate ~= near.targetPlate then
						near.since[plate] = near.since[plate] or now
						near.at[plate] = now + near.SETTLE
					end
				elseif near.Decide(plate, far, now) or was == nil then
					near.Turn(plate, far, now, first)
				end
			end
		end
		-- (The names test's no sight check step: never dimmed. NamesTest.lua.)
		-- (floor: how far down it fades, nil for not at all: past 28 yards only
		-- Service NPCs names. See plateSightNear.service.)
		local floor = ns.PlateSightFloor(near.is[plate], near.service[plate], fighting, ns.db.nameServiceFarDim)
		local dimmed = not ns.namesTestNoSight and floor and (bodyShare[plate] or 1) < 0.5 and okAlpha
			and Known(alpha) and alpha < near.wall
		near.far[plate] = dimmed and not near.is[plate] or nil
		if dimmed then
			dimSince[plate], clearSince[plate] = dimSince[plate] or now, nil
		else
			clearSince[plate] = clearSince[plate] or now
			if now - clearSince[plate] >= SIGHT_CLEAR then
				dimSince[plate] = nil
			end
		end
		local since = dimSince[plate]
		local low = floor or 0
		local target = (since and (level < 1 or now - since >= Style("plateNameHideDelay"))) and low or 1
		-- (Near or far not told yet: a new name stays hidden, so it is never sized in view.)
		if level == 0 and near.since[plate] and near.out[plate] == nil and near.farOut and not fighting
			and plate ~= near.targetPlate and now - near.since[plate] < near.SETTLE_MAX then target = 0 end
		if level ~= target then
			level = ns.Approach(level, target, elapsed, Style("plateNameFadeTime"))
			sight[plate] = level < 1 and level or nil
			personal = personal or PersonalPlate()
			ApplyPlate(plate, personal)
			if ns.PlateClicks then ns.PlateClicks.Sight(plate) end
		end
	end
	-- (Names on their way to their other size: near.Turn. Sized at the half way, unseen.)
	for plate, started in pairs(swaps) do
		personal = personal or PersonalPlate()
		if near.turn[plate] ~= nil and now - started >= FAR_SWAP / 2 then
			near.out[plate], near.turn[plate] = near.turn[plate], nil
		end
		if now - started >= FAR_SWAP then
			swaps[plate] = nil
		end
		ApplyPlate(plate, personal)
	end
	if now >= farCheckAt then
		farCheckAt = now + FAR_CHECK
		for unitFrame, text in pairs(texts) do
			if text.drawn and Usable(unitFrame.name) and unitFrame.unit then
				if ns.plateNameTrail and text.plate then
					ns.plateNameTrail(text.plate, "words redrawn (far check)")
				end
				ns.platePartsDrawLines(text, unitFrame.name, unitFrame.unit)
			end
		end
	end
	if not (next(nameShare) or next(swaps)) then
		self:Hide()
	end
end), "perfPlateNames"))

function ns.WatchFarNames()
	farWatch:Show()
end

-- For the names test's stray names (Dev/NpcNamesTest.lua): what of ours is
-- drawn on a plate's name (our text, its health fill), and
-- whether the plate is showing its name alone as ApplyPlate works it out
-- (anything of ours drawn on a plate that isn't: a stray). nil: none of ours.
function ns.PlateNameOurs(plate)
	local unitFrame = plate and plate.UnitFrame
	if not unitFrame then return nil end
	local text = texts[unitFrame]
	local fill = text and Fill.texts[text]
	local function On(region)
		if not region or region.drawn == false then return false end -- (a parked text: shown at alpha 0, not drawn)
		local okShown, shown = pcall(region.IsVisible, region)
		local okAlpha, alpha = pcall(region.GetAlpha, region)
		return okShown and shown == true and okAlpha and Known(alpha) and alpha > 0.05 or false
	end
	local drawn = { text = On(text), fill = fill and On(fill.bar) and On(fill.lit) or false }
	if not (drawn.text or drawn.fill) then return nil end
	local body = bodyShare[plate] or 1
	local nameOnly = nameShare[plate] ~= nil and body < 0.5
	local okWords, words = pcall(text and text.GetText or function() end, text)
	return {
		nameOnly = nameOnly,
		line = ("ours drawn: text %s fill %s, words %s, text alpha %s, y %s; name only %s (body %s name %s text %s"
			.. " sight %s swap %s), asleep %s, reachable %s, plate visible %s alpha %s"):format(
			tostring(drawn.text), tostring(drawn.fill),
			okWords and Known(words) and tostring(words) or "secret", text and ("%.2f"):format(text:GetAlpha()) or "-",
			tostring(text and text.y), tostring(nameOnly), tostring(bodyShare[plate]), tostring(nameShare[plate]),
			tostring(textShare[plate]), tostring(sight[plate]), tostring(swaps[plate] ~= nil),
			tostring(ns.PlateAsleep(plate)), tostring(ns.Reachable(plate)), tostring(plate:IsVisible()),
			tostring(Known(plate:GetAlpha()) and ("%.2f"):format(plate:GetAlpha()) or "secret")),
	}
end

-- For the names test (NamesTest.lua): a plate's own alpha as the game has it
-- (dimmed: out of sight, or so the sight check takes it), how far its name
-- shows by that check, how long it's been dimmed, and our own name text;
-- and whether that text shows.
function ns.DescribePlateSight(plate)
	local okAlpha, alpha = pcall(plate.GetAlpha, plate)
	local text = plate.UnitFrame and texts[plate.UnitFrame]
	local since = dimSince[plate]
	return ("plateAlpha %s, sight %s, near %s, service %s, far fade %s, dimmed for %s, name share %s, body share %s, our text %s"):format(
		okAlpha and Known(alpha) and ("%.2f"):format(alpha) or "?", tostring(sight[plate] or "clear"),
		tostring(ns.plateSightNear.is[plate]), tostring(ns.plateSightNear.service[plate] or false),
		tostring(ns.plateSightNear.far[plate] or false), since and ("%.1fs"):format(GetTime() - since) or "no",
		tostring(nameShare[plate]), tostring(bodyShare[plate]),
		text and (text.drawn and ("a%.2f"):format(text:GetAlpha()) or "hidden") or "none"),
		-- (Not GetEffectiveAlpha: it errored on our text, 2026-11-15 run.)
		text and text:IsVisible() and text:GetAlpha() > 0.05 or false
end

-- Health fill: a plate's fill follows its unit's health as it changes.
-- Listened to only once a fill's been made, and dropped while the tick's off
-- (UNIT_HEALTH comes for every unit). UNIT_HEALTH_FREQUENT only on clients
-- that still have it.
do
	local healthWatch = ns.TimedFrame("Plates/PlateParts.lua")
	local watching = false
	function Fill.Watch()
		if watching then return end
		watching = true
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT" }) do
			pcall(healthWatch.RegisterEvent, healthWatch, event)
		end
	end
	healthWatch:SetScript("OnEvent", function(self, _, unit)
		if not Fill.On() then
			self:UnregisterAllEvents()
			watching = false
			return
		end
		if type(unit) ~= "string" or not Known(unit) or not unit:find("^nameplate") then
			if not Known(unit) then ns.NoteSecretSkip("Plate health fill events") end
			return
		end
		local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
		local text = plate and plate.UnitFrame and texts[plate.UnitFrame]
		local fill = text and Fill.texts[text]
		if fill and fill.bar:IsShown() then
			Fill.Health(fill, unit)
		end
	end)
end

do -- (Its locals out of the main chunk: it's at Lua's 200 locals. Tools/local-room.py.)
-- /cine debug names: every 0.1 s, each player's plate's name state, logged
-- when it changes, to see why a name blinks on and off.
local namesTicker
local namesLast = {}
-- (And every frame, your target's name colors, logged as they change: a
-- flash of the wrong color lasts a frame or so, under the ticker's 0.1 s.)
local namesColours = ns.TimedFrame("Plates/PlateParts.lua")
namesColours:Hide()
ns.SetOnUpdate(namesColours, function()
	local function Colour(region)
		if not region then return "none" end
		local ok, r, g, b, a = pcall(region.GetTextColor, region)
		if not ok then return "error" end
		if not (Known(r) and Known(g) and Known(b)) then return "secret" end
		local okAlpha, alpha = pcall(region.GetAlpha, region)
		-- (Retail's vertex color tints a text on top of its own: white there too?)
		local okVertex, vr, vg, vb = pcall(region.GetVertexColor, region)
		local vertex = okVertex and type(vr) == "number" and (Known(vr) and Known(vg) and Known(vb)
			and ("%.2f/%.2f/%.2f"):format(vr, vg, vb) or "secret") or "none"
		return ("%.2f/%.2f/%.2f a%s vertex %s alpha %s shown %s"):format(r, g, b,
			Known(a) and ("%.2f"):format(a or -1) or "secret", vertex,
			okAlpha and Known(alpha) and ("%.2f"):format(alpha) or "secret", tostring(Seen(region)))
	end
	-- (Every other text showing on the plate, with its words: a second name
	-- the game shows on mouseover would be the white one.)
	local function Others(unitFrame)
		local found = {}
		local function Scan(frame, depth)
			for _, region in ipairs({ frame:GetRegions() }) do
				if region ~= unitFrame.name and region ~= texts[unitFrame] and region:GetObjectType() == "FontString"
					and Seen(region) ~= false then
					local okText, words = pcall(region.GetText, region)
					words = okText and Known(words) and words or "?"
					if words ~= "" and words ~= "?" then
						local okName, name = pcall(region.GetDebugName, region)
						found[#found + 1] = ("%s '%s' %s"):format(okName and tostring(name) or "?", words, Colour(region))
					end
				end
			end
			if depth < 3 then
				for _, child in ipairs({ frame:GetChildren() }) do
					if ns.Reachable(child) and Seen(child) ~= false then
						Scan(child, depth + 1)
					end
				end
			end
		end
		pcall(Scan, unitFrame, 0)
		return #found > 0 and table.concat(found, "; ") or "none"
	end
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local unitFrame = plate and plate.UnitFrame
	local line = "no target plate"
	if unitFrame then
		local tint = tints[unitFrame]
		local okOver, over = pcall(UnitIsUnit, "mouseover", "target")
		line = ("target colours: game's %s | ours %s | other texts %s | tint %s | mouseover %s"):format(
			Colour(Usable(unitFrame.name) and unitFrame.name or nil), Colour(texts[unitFrame]), Others(unitFrame),
			tint and (("level %.2f name %s"):format(tint.level or -1,
				tint.name and ("%.2f/%.2f/%.2f"):format(tint.name[1], tint.name[2], tint.name[3]) or "game's")) or "none",
			okOver and Known(over) and (over and "on target" or (UnitExists("mouseover") and "other" or "none")) or "?")
	end
	if namesLast.colours ~= line then
		namesLast.colours = line
		ns.Log("names", line)
	end
end)
-- (For tests: our name text on a plate, as drawn: shown, alpha, words, font
-- size, look size and height, pixel measure, scales and the game's name under it.)
function ns.DescribePlateNameText(plate)
	local unitFrame = plate and plate.UnitFrame
	local text = unitFrame and texts[unitFrame]
	if not text then return "no text of ours" end
	local function Read(object, method, ...)
		local ok, a, b, c = pcall(object[method], object, ...)
		if not ok then return "err" end
		local parts = {}
		for _, v in ipairs({ a, b, c }) do
			parts[#parts + 1] = (issecretvalue and issecretvalue(v)) and "secret"
				or type(v) == "number" and ("%.3g"):format(v) or tostring(v)
		end
		return table.concat(parts, ",")
	end
	local name = unitFrame.name
	return ("shown %s visible %s alpha %s words %s font %s size %s y %s px %s pxPer %s height %s scale %s/%s plate %s/%s/%s " ..
		"| game name shown %s alpha %s font %s"):format(
		Read(text, "IsShown"), Read(text, "IsVisible"), Read(text, "GetAlpha"), Read(text, "GetText"), Read(text, "GetFont"),
		tostring(text.size), tostring(text.y), tostring(text.px), tostring(text.pxPer), Read(text, "GetStringHeight"),
		Read(text, "GetEffectiveScale"), Read(text, "GetTextScale"), Read(plate, "IsVisible"), Read(plate, "GetAlpha"),
		Read(unitFrame, "GetAlpha"), name and Read(name, "IsShown") or "-", name and Read(name, "GetAlpha") or "-",
		name and Read(name, "GetFont") or "-")
end
function ns.ToggleNamesDebug()
	if namesTicker then
		namesTicker:Cancel()
		namesTicker = nil
		namesColours:Hide()
		wipe(namesLast)
		return false
	end
	namesColours:Show()
	namesTicker = ns.TimedTicker("Plates/PlateParts.lua", 0.1, function()
		-- (A target with no plate at all says so.)
		local targetLine = UnitExists("target") and not C_NamePlate.GetNamePlateForUnit("target")
			and ("target: no plate (row %s)"):format(tostring(ns.TargetNameRow("target"))) or nil
		if targetLine and namesLast.target ~= targetLine then
			ns.Log("names", targetLine)
		end
		namesLast.target = targetLine
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			local unit = UnitOf(plate)
			local okGuid, guid = pcall(UnitGUID, unit)
			local okTarget, isTarget = pcall(UnitIsUnit, unit, "target")
			if unit and ((okGuid and Known(guid) and type(guid) == "string" and guid:find("^Player%-"))
				or (okTarget and Known(isTarget) and isTarget)) then
				local okName, who = pcall(UnitName, unit)
				local okAlpha, alpha = pcall(plate.GetAlpha, plate)
				local text = texts[plate.UnitFrame]
				local line = ("%s: %s | name=%s body=%s plateAlpha=%s sight=%s band=%s swap=%s text=%s"):format(
					okName and Known(who) and tostring(who) or unit, ns.DescribePlateNameKept(unit, plate),
					tostring(nameShare[plate]), tostring(bodyShare[plate]),
					okAlpha and Known(alpha) and ("%.2f"):format(alpha) or "?", tostring(sight[plate]),
					tostring(bandOf[plate]), tostring(ns.plateSightNear.turn[plate]),
					text and (text.drawn and ("%.2f"):format(text:GetAlpha()) or "hidden") or "none")
				if namesLast[unit] ~= line then
					namesLast[unit] = line
					ns.Log("names", line)
				end
			end
		end
	end)
	return true
end
end

local QUEST_ICONS_EVERY = 0.5
local questIconsAt = 0

-- Each tick, from ns.UpdatePlates: active while the Nameplates page steers
-- plates (CineMode, its master switch on).
function ns.UpdatePlateParts(active, elapsed, cinematic)
	local changed = false
	-- (The Style hub's Overrides tab over the rows, read once a tick, not once
	-- a kind. With the Nameplates page off, no override set and every part
	-- settled at the last pass, nothing below the quest icons can change but
	-- the target marks' own row: those loops wait. Audit 2026-11-25)
	local overs, anyOver = kindParts.overs or {}, false
	kindParts.overs = overs
	for _, part in ipairs(ns.PLATE_PARTS) do
		overs[part] = ns.StyleOverride("platePart" .. part) or false
		anyOver = anyOver or overs[part] ~= false
	end
	-- (Crowd control's own, "hide" or "show" over going with Debuffs: ApplyPlate. A change is every plate's
	-- parts again; no fade. Its gate asked only while it's set, or a kind has values of its own.)
	local crowd = ns.db.styleOver_platePartCrowd
	crowd = (crowd == "hide" or crowd == "show") and ns.StyleOverride("platePartCrowd") or nil
	if crowd ~= kindParts.crowd then kindParts.crowd, changed = crowd, true end
	if ns.PlateTypesOn and ns.PlateTypesOn() then
		local on = not ns.StyleOverrideOn or ns.StyleOverrideOn("platePartCrowd")
		if on ~= kindParts.oversOn then kindParts.oversOn, changed = on, true end
	end
	-- (The name's opacity (Nameplate Quick's Name), as an override: these loops run while it's under 100%
	-- or the name hasn't faded back up from it yet.)
	local nameAlpha = ns.PlateNameAlpha()
	anyOver = anyOver or nameAlpha < 1 or (levels.Name ~= nil and levels.Name > 0 and levels.Name < 1)
	local pageOff = not ns.db.handlePlates
	local arrow = pageOff and ns.PlateIconWanted("TargetArrow", cinematic) and 1 or 0
	local idle = pageOff and not anyOver and kindParts.idle and levels.TargetArrow == arrow
	kindParts.none = kindParts.none or {}
	for _, part in ipairs(idle and kindParts.none or ns.PLATE_PARTS) do
		local target = (not active or ns.PlateRowWanted("Part" .. part)) and 1 or 0
		-- (The Style hub's Overrides tab over the row, in CineMode or out of it.)
		local over = overs[part]
		if over then target = over == "show" and 1 or 0 end
		if part == "Name" then target = target * nameAlpha end
		local level = levels[part]
		if level == nil then
			levels[part] = target -- logging in: no fade
			changed = changed or target < 1
		elseif level ~= target then
			levels[part] = ns.Approach(level, target, elapsed, target > level and ns.FadeInTime() or ns.FadeOutTime())
			changed = true
		end
	end
	-- Kinds with parts of their own likewise, each part starting from the
	-- default one's level as Use custom parts is ticked (no jump).
	for _, kind in ipairs(idle and kindParts.none or ns.PLATE_OWN_PART_KINDS) do -- (Audit 2026-11-25)
		local mine = kindParts.levels[kind]
		if ns.db["plateOwnParts" .. kind] then
			if not mine then
				mine = {}
				kindParts.levels[kind] = mine
			end
			for _, part in ipairs(ns.PLATE_PARTS) do
				local target = (not active or ns.PlateRowWanted("Part" .. kind .. part)) and 1 or 0
				local over = overs[part] -- (read once above. Audit 2026-11-25)
				if over then target = over == "show" and 1 or 0 end
				if part == "Name" then target = target * nameAlpha end
				local level = mine[part] or levels[part] or target
				if level ~= target then
					level = ns.Approach(level, target, elapsed, target > level and ns.FadeInTime() or ns.FadeOutTime())
					changed = true
				end
				if mine[part] ~= level then changed = true end
				mine[part] = level
			end
		elseif mine then
			kindParts.levels[kind] = nil
			changed = true
		end
	end
	if changed then
		ApplyAll()
	end
	-- The class and role icons and the target marks: by their When (the
	-- Icons and Nameplate Style pages: PlateIcons.lua). The quest icon: shown
	-- nowhere with the Nameplates page's master switch off, else by its row.
	local iconsChanged = false
	for _, part in ipairs(idle and kindParts.none or ns.PLATE_ICON_PARTS) do -- (Audit 2026-11-25)
		local wanted = ns.PlateIconWanted(part, cinematic)
		if wanted == nil then
			if not ns.db.handlePlates or (part == "QuestIcon" and not ns.QuestIconRowOn()) then
				wanted = false
			elseif active then
				wanted = ns.PlateRowWanted("Part" .. part)
			else
				wanted = ns.db["plateAlwaysPart" .. part]
			end
		end
		local target = wanted and 1 or 0
		local level = levels[part]
		if level == nil then
			levels[part] = target
			iconsChanged = iconsChanged or target > 0
		elseif level ~= target then
			levels[part] = ns.Approach(level, target, elapsed, target > level and ns.FadeInTime() or ns.FadeOutTime())
			iconsChanged = true
		end
	end
	-- Default's colors (Nameplate Style's Colors): by the same Show in row as the marks,
	-- eased at CineMode's fade times like them, never a snap. (2026-11-26: they
	-- painted at full strength wherever the marks' level was 0.)
	local colours = ns.PlateKindColoursWanted and ns.PlateKindColoursWanted(cinematic) and 1 or 0
	local coloursLevel = levels.KindColors
	if coloursLevel == nil then
		levels.KindColors = colours -- (logging in: no fade)
		coloursLevel = colours > 0 and -1 or colours
	elseif coloursLevel ~= colours then
		levels.KindColors = ns.Approach(coloursLevel, colours, elapsed,
			colours > coloursLevel and ns.FadeInTime() or ns.FadeOutTime())
		-- (Fading: the plates' pass keeps running for it (Effects.lua's plates.quiet),
		-- as for the parts above. It stopped part way, the pass resting on a quiet
		-- frame. Audit 2026-12-03, F4.)
		changed = true
	end
	if coloursLevel ~= levels.KindColors and not iconsChanged then
		RefreshMarks()
	end
	-- (Settled with the page off: the next passes may skip the loops above. Audit 2026-11-25)
	kindParts.idle = pageOff and not anyOver and not changed and not iconsChanged
	-- (The three looks below, each every QUEST_ICONS_EVERY: one plate list for
	-- all that are due (the game makes a new one each ask, ~1.5 KB with 40
	-- plates), and once one runs the others' next is set with it, so they keep
	-- coming due together. Each asked for its own: up to 3 lists a look turning
	-- in a city with Questie, /perf 2026-12-06. ns.perfOld.questLooksApart: as before.)
	local plates
	local apart = ns.perfOld and ns.perfOld.questLooksApart
	local now = GetTime()
	-- (Marks starting or stopping to show (Quest Sense, Marks show only then): looked at at once, and one last
	-- time as they stop, or the ones up stayed up. q3967, 2026-12-25.)
	local marksUp = (levels.QuestIcon or 0) > 0 or ns.QuestMarkLevel() > 0 or next(markShare) ~= nil
	local flipped = marksUp ~= (kindParts.marksUp or false)
	kindParts.marksUp = marksUp
	if iconsChanged then
		RefreshPlateLooks()
	elseif flipped or marksUp and now >= questIconsAt then
		-- (Quest progress comes and goes without the row changing: looked at again now and then.)
		questIconsAt = now + QUEST_ICONS_EVERY
		if not apart then
			plates = C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
			ns.plateQuestMarksAt, ns.questieIconsAt = math.min(ns.plateQuestMarksAt or 0, now), math.min(ns.questieIconsAt or 0, now)
		end
		for _, plate in ipairs(plates or C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			RefreshQuestIcon(plate)
		end
	end
	-- (Questie's icon can come after its plate, or hide and come back (quest
	-- taken, objective updated, its own timer): looked for again now and then,
	-- or it stayed on Questie's anchor, the faded plate's left edge.)
	-- (Its timer on ns: this file's near the 200 locals cap.)
	-- (Not with Addon Support's page or its Questie switch off: ns.Setting reads both.)
	-- (Other addons' quest marks, the same: EnhanceQoL asked for once you're
	-- in; with none of those addons in, nothing more is done.)
	if not ns.plateQuestMarks.asked and _G.IsLoggedIn and _G.IsLoggedIn() then
		ns.plateQuestMarks.AskEnhanceQoL()
	end
	if ns.plateQuestMarks.up and now >= (ns.plateQuestMarksAt or 0) then
		ns.plateQuestMarksAt = now + QUEST_ICONS_EVERY
		if not apart then
			plates = plates or C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
			ns.questieIconsAt = math.min(ns.questieIconsAt or 0, now)
		end
		for _, plate in ipairs(plates or C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			-- (One held already too: a title read late moves its spot.)
			if ns.plateQuestMarks.Find(plate) or ns.plateQuestMarks.Held(plate) then
				RefreshQuestIcon(plate)
			end
		end
	end
	if ns.AddonUp("Questie") and now >= (ns.questieIconsAt or 0) and ns.Setting("questieMoveIcons") ~= false then
		ns.questieIconsAt = now + QUEST_ICONS_EVERY
		for _, plate in ipairs(plates or C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			if ns.Reachable(plate) and not QuestieIcon(plate) and FindQuestieIcon(plate) then
				RefreshQuestIcon(plate)
			end
		end
	end
	-- (Still fading: the plates' pass keeps running, Effects.lua.)
	return changed or iconsChanged
end

do -- (Its locals out of the main chunk: it's at Lua's 200 locals. Tools/local-room.py.)
-- For /cine debug plates: which of each part's frames the plate has, then
-- every frame and text on it, for finding parts a client names otherwise.
-- One frame or texture for the debug listing: its type, whether it's shown,
-- a text's words and a texture's colour. (Not everything can say:
-- animations, say. Anything that errors is listed bare.)
local function Entry(name, value)
	local okType, kind = pcall(function() return value:GetObjectType() end)
	local okShown, shown = pcall(function() return value:IsShown() end)
	local okText, text = pcall(function() return kind == "FontString" and value:GetText() or nil end)
	if okText and issecretvalue and issecretvalue(text) then
		text = "(secret)"
	end
	local okColor, color = pcall(function()
		if kind ~= "Texture" then
			return nil
		end
		local r, g, b = value:GetVertexColor()
		if not (Known(r) and Known(g) and Known(b)) then
			return "secret"
		end
		return ("%.2f/%.2f/%.2f"):format(r, g, b)
	end)
	return name .. ":" .. (okType and tostring(kind) or "?")
		.. ((okShown and not ns.Flag(shown)) and "(hidden)" or "")
		.. ((okText and text) and (' "' .. text .. '"') or "")
		.. ((okColor and color) and (" " .. color) or "")
end

-- Every frame and texture on a frame: by its field, then its textures and
-- texts that have none (numbered).
local function ListFields(frame)
	local children, named = {}, {}
	for field, value in pairs(frame) do
		-- (Some tables can't even be looked into: a locked one on a group member's plate.)
		if type(field) == "string" and type(value) == "table" and Known(value)
			and select(2, pcall(function() return value.GetObjectType ~= nil end)) == true then
			named[value] = true
			children[#children + 1] = Entry(field, value)
		end
	end
	table.sort(children)
	local ok, regions = pcall(function() return { frame:GetRegions() } end)
	for i, region in ipairs(ok and regions or {}) do
		if not named[region] then
			children[#children + 1] = Entry("#" .. i, region)
		end
	end
	return table.concat(children, ", ")
end

-- For /cine debug plates: the plate's name colour (text, then vertex), the
-- game's colour for its unit, and why ours is on it or not.
local function Rgb(r, g, b)
	if not (Known(r) and Known(g) and Known(b)) then
		return "secret"
	end
	return ("%.2f/%.2f/%.2f"):format(r or -1, g or -1, b or -1)
end

function ns.DescribePlateName(unitFrame)
	local name = unitFrame and unitFrame.name
	if not Usable(name) then
		return "no name text"
	end
	local plate = unitFrame:GetParent()
	local unit = unitFrame.unit
	local text = texts[unitFrame]
	local ok, colours = pcall(function()
		return "game's text " .. Rgb(name:GetTextColor())
			.. (text and (", ours " .. Rgb(text:GetTextColor())) or "")
	end)
	local okGame, game = pcall(function()
		return UnitSelectionColor and Rgb(UnitSelectionColor(unit)) or "no UnitSelectionColor"
	end)
	return ("%s, game %s, ours=%s band=%s size=%s height=%s unit=%s tint unit=%s body=%s name=%s"):format(
		ok and colours or ("error " .. tostring(colours)), okGame and game or ("error " .. tostring(game)),
		tostring(text ~= nil and text.drawn), tostring(bandOf[plate] or 2), tostring(text and text.size),
		tostring(text and text.y), tostring(unit),
		tostring(unit and TintUnit(unit)), tostring(bodyShare[plate]), tostring(nameShare[plate]))
end

function ns.DescribePlateParts(unitFrame)
	local found = {}
	for _, part in ipairs(ns.PLATE_PARTS) do
		local names = {}
		EachPartFrame(unitFrame, part, function(frame)
			-- (With its alpha now, and @ ours while held.)
			-- (A secret alpha or name formats to a secret string, which concat refuses.)
			local ok, alpha = pcall(frame.GetAlpha, frame)
			local wanted = held[frame]
			local okName, name = pcall(frame.GetDebugName, frame)
			names[#names + 1] = (okName and Known(name) and tostring(name):match("[^.]*%.?[^.]+$") or "?") .. " "
				.. (ok and (Known(alpha) and ("%.2f"):format(alpha) or "secret") or "?")
				.. (wanted and ("@" .. ("%.2f"):format(wanted)) or "")
		end)
		found[#found + 1] = part .. "=" .. (#names > 0 and table.concat(names, "+") or "NONE")
	end
	-- The role the game gives the plate's unit, and whether our role icon shows.
	local unit = unitFrame.unit
	local okRole, role = pcall(function() return unit and UnitGroupRolesAssigned(unit) end)
	if okRole and issecretvalue and issecretvalue(role) then
		role = "(secret)"
	end
	local roleIcon = roleIcons[unitFrame:GetParent()]
	found[#found + 1] = "Role=" .. (okRole and tostring(role) or "?") .. " icon="
		.. (roleIcon and (roleIcon:IsShown() and "shown" or "hidden") or "none")
	if unit and ns.DescribeQuestMob then
		local questIcon = questIcons[unitFrame:GetParent()]
		found[#found + 1] = ns.DescribeQuestMob(unit) .. " icon="
			.. (questIcon and (questIcon:IsShown() and "shown" or "hidden") or "none")
	end
	-- What the quest mark goes left of: each side icon (visible, alpha, left
	-- and right on screen), then anything else drawn left of the bar's middle.
	local function Spot(frame)
		local okVisible, visible = pcall(frame.IsVisible, frame)
		local alpha = Measure(frame, "GetAlpha")
		local left, right = Measure(frame, "GetLeft"), Measure(frame, "GetRight")
		local scale = Measure(frame, "GetEffectiveScale")
		local width = Measure(frame, "GetWidth")
		local okPoint, point, _, relative, offset = pcall(frame.GetPoint, frame, 1)
		local anchor = "?"
		if okPoint and Known(point) and Known(relative) and Known(offset) then
			anchor = ("%s>%s %s"):format(tostring(point), tostring(relative), tostring(offset))
		end
		return ("%s a=%s %s-%s w=%s at %s"):format(okVisible and (Known(visible) and tostring(visible) or "secret") or "?",
			alpha and ("%.2f"):format(alpha) or "?", left and scale and ("%.0f"):format(left * scale) or "?",
			right and scale and ("%.0f"):format(right * scale) or "?", width and ("%.0f"):format(width) or "?", anchor)
	end
	local sides = {}
	local barFrame = unitFrame.HealthBarsContainer or unitFrame.healthBar
	local barX = Usable(barFrame) and Measure(barFrame, "GetCenter")
	local barScale = Usable(barFrame) and Measure(barFrame, "GetEffectiveScale")
	sides[#sides + 1] = "bar middle " .. (barX and barScale and ("%.0f"):format(barX * barScale) or "?")
	local seen = {}
	for _, field in ipairs(SIDE_ICONS) do
		local frame = unitFrame[field]
		if not Known(frame) then
			frame = nil
		end
		seen[frame or field] = true
		sides[#sides + 1] = field .. " " .. (Usable(frame) and Spot(frame) or "none")
	end
	if barX and barScale then
		for _, owner in ipairs({ unitFrame, unitFrame.HealthBarsContainer }) do
			if type(owner) == "table" and owner.GetObjectType then
				for field, value in pairs(owner) do
					-- (Some fields hold secret values, which can't be a table's key.)
					if type(field) == "string" and type(value) == "table" and Known(value) and not seen[value]
						and Usable(value) and value.GetLeft then
						seen[value] = true
						local left, scale = Measure(value, "GetLeft"), Measure(value, "GetEffectiveScale")
						local okVisible, visible = pcall(value.IsVisible, value)
						if left and scale and left * scale < barX * barScale - 20
							and okVisible and Known(visible) and visible then
							sides[#sides + 1] = field .. " " .. Spot(value)
						end
					end
				end
			end
		end
	end
	local questIcon = questIcons[unitFrame:GetParent()]
	if questIcon then
		sides[#sides + 1] = "quest mark at " .. tostring(questIcon.x) .. " " .. Spot(questIcon)
	end
	found[#found + 1] = "left of bar: " .. table.concat(sides, "; ")
	-- The health bar's container, the bar, and any frame on the bar (its border).
	local healthFields = {}
	local container, bar = unitFrame.HealthBarsContainer, unitFrame.healthBar
	if type(container) == "table" and container.GetObjectType then
		healthFields[#healthFields + 1] = "container: " .. ListFields(container)
	end
	if type(bar) == "table" and bar.GetObjectType then
		healthFields[#healthFields + 1] = "healthBar: " .. ListFields(bar)
		for field, value in pairs(bar) do
			if type(field) == "string" and type(value) == "table"
				and select(2, pcall(function() return value.GetRegions ~= nil end)) == true then
				healthFields[#healthFields + 1] = "healthBar." .. field .. ": " .. ListFields(value)
			end
		end
	end
	-- And the auras' frame, whose lists are the Buffs and Debuffs parts.
	local auras = unitFrame.AurasFrame
	if type(auras) == "table" and auras.GetObjectType then
		healthFields[#healthFields + 1] = "AurasFrame: " .. ListFields(auras)
	end
	healthFields = #healthFields > 0 and table.concat(healthFields, " | ") or "NONE"
	return table.concat(found, ", "), ListFields(unitFrame), healthFields
end
end

-- /cine debug range: what the game says about how far a unit is, for sizing
-- names on name-only plates like the game's names over heads (which shrink
-- with distance). Your target, the unit under the mouse, then the plates
-- showing just a name: each check's answer (true, false, nil, secret, error).
local function Answer(ok, value)
	if not ok then
		return "error"
	elseif issecretvalue and issecretvalue(value) then
		return "secret"
	end
	return tostring(value)
end

function ns.PrintRangeDebug()
	local function Describe(unit)
		local parts = {}
		for i = 1, 4 do
			parts[#parts + 1] = "interact" .. i .. "=" .. Answer(pcall(CheckInteractDistance, unit, i))
		end
		parts[#parts + 1] = "distance=" .. Answer(pcall(function()
			local squared, checked = UnitDistanceSquared(unit)
			return checked and squared and ("%.0f"):format(math.sqrt(squared)) or nil
		end))
		local isItem = C_Item and C_Item.IsItemInRange or IsItemInRange
		parts[#parts + 1] = "bandage=" .. Answer(pcall(isItem, 1251, unit))
		local isSpell = C_Spell and C_Spell.IsSpellInRange or IsSpellInRange
		parts[#parts + 1] = "autoattack=" .. Answer(pcall(isSpell, 6603, unit))
		return table.concat(parts, " ")
	end
	ns.Print(("client: %s; in combat: %s; target's plate: %s"):format(ns.isRetail and "retail" or "Forever",
		tostring(InCombatLockdown() and true or false),
		C_NamePlate and C_NamePlate.GetNamePlateForUnit("target") and "on screen" or "none"))
	for _, unit in ipairs({ "target", "mouseover" }) do
		if UnitExists(unit) then
			ns.Print(unit .. " " .. tostring(UnitName(unit)) .. ": " .. Describe(unit))
		end
	end
	for plate in pairs(nameShare) do
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		if unit and (bodyShare[plate] or 1) < 1 then
			local okName, name = pcall(UnitName, unit)
			ns.Print(unit .. " " .. Answer(okName, name) .. ": " .. Describe(unit))
		end
	end
end

-- /cine debug platedebuffs: whether the game keeps auras secret now, and
-- your debuffs on your target as each read answers (name, spell ID and
-- whether the game's plate shows it; secret or error). In fights on retail
-- an addon can't read them at all (tested 2026-10-28), so which debuffs a
-- plate shows is the game's alone.
function ns.PrintPlateDebuffsDebug()
	local secrets, secret = _G.C_Secrets, "no such check"
	if secrets and secrets.ShouldAurasBeSecret then
		secret = Answer(pcall(secrets.ShouldAurasBeSecret))
	end
	ns.Print(("client: %s; in combat: %s; auras secret: %s"):format(ns.isRetail and "retail" or "Forever",
		tostring(InCombatLockdown() and true or false), secret))
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
		ns.Print("C_UnitAuras.GetAuraDataByIndex: missing on this client")
		return
	elseif not UnitExists("target") then
		ns.Print("no target: target an enemy with your debuffs on it")
		return
	end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", i, "HARMFUL|PLAYER")
		if not ok then
			ns.Print(("debuff %d: error %s"):format(i, tostring(aura)))
			return
		elseif type(aura) ~= "table" then
			if i == 1 then
				ns.Print("none of your debuffs on it")
			end
			return
		end
		ns.Print(("debuff %d: %s (%s), shows on game plate: %s"):format(i, Answer(true, aura.name),
			Answer(true, aura.spellId), Answer(true, aura.nameplateShowPersonal)))
	end
end

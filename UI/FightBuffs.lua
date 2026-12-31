-- Cinematic: a fight's new buffs on WoW Forever, drawn by the game itself.
--
-- With Just the new one (Buffs/debuffs page) a new buff comes up alone. In a
-- fight the game keeps everything about your buffs secret, so Frames.lua had
-- to work out which icon was the new one from how many there are and which
-- show a timer. A cast that also drops a form (Rejuvenation from cat form)
-- comes as one change, with fewer buffs after it than before: nothing showed.
--
-- The game has a frame made for this, the AuraContainer: it's told which buffs
-- to show and draws them, timer and stacks, without saying what it drew. Here
-- one sits at the buff row's start and is asked for, in this order:
--  * "short": your casts' buffs up till they run out (a heal over time);
--  * "casts": the buffs of the spells you just cast, by their spell IDs;
--  * "procs": as many of your newest other buffs as you just gained (a proc,
--    another player's).
-- Before those, "ending": Buff running out's (UI/BuffEnding.lua), the ones about
-- to end, by their spell IDs, and what's on your weapons, which it draws too.
-- Each of those buffs has a group of its own (OWN), where the game takes it off
-- by itself once it has more time left than it's shown at: a friend cast it
-- again, which nothing else tells. Its picture and timer are one text there, by
-- the time left (rule forever.auracontainer.duration-text-rule).
-- It lays them out side by side and closes the gaps itself. Frames.lua still
-- tells when to show it and for how long; a client without it (retail), or a
-- call that fails, leaves the old way.
--
-- Its buttons can't be touched in a fight (rule
-- forever.aurabutton.forbidden-in-fights), so they're dressed as they're made;
-- the groups' filters and the holder's opacity can.
local _, ns = ...
if not ns.isForever then return end

local MOST = 8 -- the most of each kind up at once
local LONG = 300 -- seconds: a buff you had before the fight lasting longer isn't a proc's
local CAST_WINDOW = 0.5 -- seconds after a cast in which a change can be its buff
local KINDS = { "ending", "short", "casts", "procs" } -- (in the row's order; the ones of their own come before them)
local OWN = 6 -- the most buffs with a group of their own (each is ten buttons, made once: the game's batch)

local holder, container, failed
local groups = {} -- kind -> { spells, filters (both reused), on, changed }
local entries = {} -- the casts' buffs asked for, oldest first: { spell, icon, longAt, untilAt, short }
local procs = {} -- when each newest one's time is up
local procsStrict = false -- none of them may be one from before the fight
local recent = {} -- your last casts that may be buffs: { spell, icon, at, counted }
local seen = {} -- spell ID -> the full time (0: none) of a buff of yours that had it
local buffOf = {} -- a cast's spell ID -> its buff's, where they differ
local before = {} -- spell ID -> its full time (0: none): your buffs as the fight began
local casts = {} -- spell ID -> true: your casts' buffs shown this fight
local ending = {} -- Buff running out's: the spell IDs up now
local weapons = { false, false } -- ...and your main and off hand's
local weaponsOff = true -- the game's display can't draw what's on a weapon
local owns = {} -- the groups of one buff each: { kind, spell, under, icon, use }
local handPictures, handShown = {}, {} -- your main and off hand's enchants' own pictures, and which they are now
local ownsOff = false -- the game's display can't
local function EndingOn() return #ending > 0 or weapons[1] or weapons[2] end
local nextAt = math.huge -- when something asked for next changes

local function IsSecret(value) return issecretvalue and issecretvalue(value) or false end

local function Say(text)
	if ns.auraDebug then ns.AuraSay("game's buff display: " .. text) end
end

-- A call the game refused: off till a /reload, the old way takes over.
local function Failed(problem)
	failed = true
	wipe(entries)
	wipe(procs)
	if holder then holder:Hide() end
	ns.Log("fightbuffs", "the game's buff display failed, off till a reload: "
		.. (IsSecret(problem) and "secret error" or tostring(problem)))
end

-- The game's own timer colors: white under 90 seconds, gold over.
local function TimerColor()
	local curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, HIGHLIGHT_FONT_COLOR)
	curve:AddPoint(_G.BUFF_DURATION_WARNING_TIME or 90, NORMAL_FONT_COLOR)
	return { textColor = { curve = curve, property = Enum.DurationTextBindingProperty.RemainingDuration } }
end

-- How the buff row runs (Edit Mode): across or down, and from which corner.
local function Row()
	local row = _G.BuffFrame.AuraContainer or {}
	local right, top = row.addIconsToRight and true or false, row.addIconsToTop and true or false
	return row.isHorizontal ~= false, right, top, (top and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT"),
		row.iconPadding or 5
end

-- A button's picture and timer on the sides the row has them, as big as the
-- game's icons. (Out of fights.)
local function DressButton(button)
	local across, right, top = Row()
	local picture, timer = button.CinematicIcon, button.CinematicTimer
	local iconPoint, timerTo
	if across then
		button:SetSize(30, 40)
		iconPoint, timerTo = top and "BOTTOM" or "TOP", top and "TOP" or "BOTTOM"
	else
		button:SetSize(60, 30)
		iconPoint, timerTo = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT"
	end
	picture:ClearAllPoints()
	picture:SetPoint(iconPoint, button, iconPoint)
	timer:ClearAllPoints()
	timer:SetPoint(iconPoint, picture, timerTo)
end

local function MakeButton(button)
	button:EnableMouse(false)
	local picture = button:CreateTexture(nil, "BACKGROUND")
	picture:SetSize(30, 30)
	local timer = button:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	count:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", -2, 2)
	button.CinematicIcon, button.CinematicTimer = picture, timer
	DressButton(button)
	button:SetIcon(picture)
	if GetCVar("buffDurations") ~= "0" then
		local ok, color = pcall(TimerColor)
		if not (ok and pcall(button.SetDurationText, button, timer, color)) then
			button:SetDurationText(timer)
		end
	end
	button:SetApplicationCount(count)
end

-- How big to ask for a picture in the timer's text, to be 30 as the row's: the game scales it with the text's font, by
-- its height over 13 (run qff76: 27 pixels of 30, qc76b: 33 of 37, the row's 35). Its own GetStringWidth says a bit more.
local pictureSize
local function PictureSize()
	if not pictureSize then
		local _, height = GameFontNormalSmall:GetFont()
		pictureSize = math.floor(30 * 13 / (type(height) == "number" and height > 0 and height or 10) + 0.5)
	end
	return pictureSize
end
-- One buff's text by the time it has left: its picture and timer up to under seconds, nothing over it.
local function OwnRule(icon, under)
	local across, right, top = Row()
	local size = PictureSize()
	local picture, timer = ("|T%d:%d:%d|t"):format(icon, size, size), GetCVar("buffDurations") ~= "0"
	local function Format(words)
		if not timer then return picture end
		if across then return top and words .. "\n" .. picture or picture .. "\n" .. words end
		return right and picture .. " " .. words or words .. " " .. picture
	end
	-- (The game's own words and steps: seconds up to 90, then whole minutes, up.)
	local up, list = Enum.NumericRuleFormatRounding.Up, {}
	local function At(from, words, div)
		if from > under then return end
		list[#list + 1] = { threshold = from, format = Format(words),
			components = timer and { { div = div, step = 1, rounding = up } } or nil }
	end
	At(0, _G.SECOND_ONELETTER_ABBR, 1)
	At(91, _G.MINUTE_ONELETTER_ABBR, 60)
	At(5401, _G.HOUR_ONELETTER_ABBR, 3600)
	list[#list + 1] = { threshold = under + 1, format = "" }
	local rule = _G.C_StringUtil.CreateNumericRuleFormatter()
	rule:SetBreakpoints(list)
	return rule
end
local function MakeOwnButton(button)
	button:EnableMouse(false)
	button.CinematicOwn = button:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
end
-- Every button of its group, dressed for its buff. (Out of fights: they can't be touched in one.)
local function DressOwn(own)
	local across, right, top = Row()
	local point = across and (top and "BOTTOM" or "TOP") or right and "LEFT" or "RIGHT"
	local rule = OwnRule(own.icon, own.under)
	local okColor, options = pcall(TimerColor)
	options = okColor and options or {}
	options.textFormatter = rule
	for index = 1, container:GetAuraGroupFrameCount(own.kind) do
		local button = container:GetAuraGroupFrame(own.kind, index)
		button:SetSize(across and 30 or 60, across and 40 or 30)
		button.CinematicOwn:ClearAllPoints()
		button.CinematicOwn:SetPoint(point, button, point)
		button:SetDurationText(button.CinematicOwn, options)
	end
end

-- The holder follows the buff frame's opacity, every frame it's up: none while
-- an addon with a bar of its own hides that frame (ns.BuffRowHidden, Frames.lua).
local Step
local function OnUpdate(self)
	local frame = _G.BuffFrame
	local ok, alpha = pcall(frame.GetEffectiveAlpha, frame)
	if ns.BuffRowHidden() then
		self:SetAlpha(0)
	elseif ok and not IsSecret(alpha) then
		self:SetAlpha(alpha / UIParent:GetEffectiveAlpha())
	end
	if GetTime() >= nextAt then Step() end
end

local function PlaceHolder()
	local frame = _G.BuffFrame
	holder:SetFrameStrata(frame:GetFrameStrata())
	holder:SetFrameLevel(frame:GetFrameLevel() + 20)
	holder:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		* (frame.AuraContainer and frame.AuraContainer.iconScale or 1))
end

-- The display on the row's first icon, running as the row does.
local function LayOut(kinds)
	local across, right, top, corner, padding = Row()
	container:ClearAllPoints()
	container:SetPoint(corner, _G.BuffFrame.auraFrames[1], corner)
	container:SetFlowLayoutAxis(across and AnchorUtil.FlowLayoutAxis.Horizontal or AnchorUtil.FlowLayoutAxis.Vertical)
	container:SetFlowLayoutAnchorPoint(corner)
	container:SetFlowLayoutGrowthDirection(right and AnchorUtil.FlowDirection.Right or AnchorUtil.FlowDirection.Left,
		top and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
	for index, kind in ipairs(kinds) do
		container:SetAuraGroupLayout(kind, { elementSpacing = padding, layoutIndex = index,
			elementWidth = across and 30 or 60, elementHeight = across and 40 or 30 })
	end
	if not weaponsOff then
		container:SetItemEnchantmentLayout({ elementSpacing = padding, groupSpacing = padding,
			elementWidth = across and 30 or 60, elementHeight = across and 40 or 30 })
	end
end

local function Build()
	holder = CreateFrame("Frame", nil, UIParent)
	holder:Hide()
	holder:SetSize(1, 1)
	holder:SetPoint("CENTER")
	PlaceHolder()
	ns.SetOnUpdate(holder, OnUpdate)
	container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	container:SetUnit("player")
	for _, kind in ipairs(KINDS) do
		groups[kind] = { spells = {}, filters = {} }
		container:AddAuraGroup(kind, "HELPFUL", {
			maxFrameCount = MOST,
			-- (By when they came: yours the oldest first, so none moves as
			-- another comes; the newest of the rest.)
			sortMethod = AuraContainerSortMethod.AuraInstanceIDOnly,
			sortDirection = kind == "procs" and AuraContainerSortDirection.Reverse or AuraContainerSortDirection.Normal,
			initializeFrame = MakeButton,
		})
		container:SetAuraGroupEnabled(kind, false)
	end
	-- (On their own: without them the buffs still work.)
	weaponsOff = not pcall(function()
		for hand = 0, 1 do -- (AuraContainerItemEnchantmentSlot's MainHand and OffHand)
			container:AddItemEnchantment(hand, { initializeFrame = function(button)
				MakeButton(button)
				-- (The enchant's own picture, as the row has it, over the weapon's: ns.FightHandsKnown.)
				local own = button:CreateTexture(nil, "BORDER")
				own:SetAllPoints(button.CinematicIcon)
				own:Hide()
				handPictures[hand + 1] = own
			end, hidePermanent = true })
			container:SetItemEnchantmentEnabled(hand, false)
		end
	end)
	LayOut(KINDS)
	container:SetEnabled(true)
end

local function NewWanted()
	local db = ns.db
	return db and db.buffPeek and db.buffPeekOnlyNew and not db.buffPeekAfterCombat and ns.PageOn("handleBuffs")
end

local function Wanted()
	local db = ns.db
	return NewWanted() or db and db.buffEnding and db.buffEndingInFights and ns.PageOn("handleBuffs")
end

-- Made out of fights only, once something would use it.
local function Ready()
	if failed then return false end
	if container then return true end
	local frame = _G.BuffFrame
	if InCombatLockdown() or not (frame and type(frame.auraFrames) == "table" and frame.auraFrames[1])
		or not (AuraContainerSortMethod and AuraContainerSortDirection and AnchorUtil) then
		return false
	end
	local ok, problem = pcall(Build)
	if not ok then Failed(problem) end
	return ok
end

-- On the player's ignore list, by its ID or its name?
local function IsIgnored(spell)
	local ids, names = ns.BuffIgnoreLists()
	if ids[spell] then return true end
	local name = next(names) and C_Spell.GetSpellName(spell)
	return type(name) == "string" and names[name:lower()] or false
end

local function AddSpell(spells, spell)
	spells[spell] = true
	if buffOf[spell] then spells[buffOf[spell]] = true end
end

-- What a group asks the game for; false: nothing. (The tables are the group's
-- own, reused: the game copies them.)
local function Ask(kind, group)
	local spells, filters = wipe(group.spells), wipe(group.filters)
	if kind == "ending" or group.own then
		for _, id in ipairs(ending) do spells[id] = true end
		if group.own then
			local id = group.own.use and group.own.spell
			id = id and spells[id] and id
			wipe(spells)
			if id then spells[id] = true end
		else
			for _, own in ipairs(owns) do if own.use then spells[own.spell] = nil end end
		end
		-- (Just cast: it's up as that already.)
		for _, entry in ipairs(entries) do
			spells[entry.spell] = nil
			if buffOf[entry.spell] then spells[buffOf[entry.spell]] = nil end
		end
		if next(spells) == nil then return false end
		filters.includeSpellIDs = spells
		return filters
	end
	if kind ~= "procs" then
		for _, entry in ipairs(entries) do
			if (entry.short or false) == (kind == "short") then AddSpell(spells, entry.spell) end
		end
		if next(spells) == nil then return false end
		filters.includeSpellIDs = spells
		-- (Past the usual time only a short buff stays, till it runs out.)
		if kind == "short" then filters.maxDuration = ns.db.buffPeekShortSeconds or 30 end
		return filters
	end
	if #procs == 0 then return false end
	local ids, names = ns.BuffIgnoreLists()
	for id in pairs(ids) do spells[id] = true end
	if next(names) then
		for id in pairs(seen) do
			if IsIgnored(id) then spells[id] = true end
		end
	end
	for id in pairs(casts) do spells[id] = true end
	for _, id in ipairs(ending) do spells[id] = true end
	-- (Never one that's simply always there. With the new one maybe gone, none
	-- from before the fight, or an old one would come up in its place.)
	for id, lasts in pairs(before) do
		if procsStrict or lasts <= 0 or lasts > LONG then spells[id] = true end
	end
	filters.excludeSpellIDs = spells
	if ns.db.buffPeekIgnoreSelf then filters.isFromPlayerOrPlayerPet = false end
	return filters
end

-- The groups that changed, told to the game (each costs about 0.1 ms).
local function Apply()
	if #ending > 0 and (groups.short.changed or groups.casts.changed) then
		groups.ending.changed = true
		for _, own in ipairs(owns) do groups[own.kind].changed = true end
	end
	for _, kind in ipairs(KINDS) do
		local group = groups[kind]
		if group.changed then
			group.changed = nil
			local filters = Ask(kind, group)
			if filters then
				container:SetAuraGroupCandidateFilters(kind, filters)
				if kind == "procs" then container:SetAuraGroupMaxFrameCount(kind, #procs) end
			end
			if (filters and true or false) ~= (group.on or false) then
				group.on = filters and true or false
				container:SetAuraGroupEnabled(kind, group.on)
			end
		end
	end
end

local function Set()
	local ok, problem = pcall(Apply)
	if not ok then Failed(problem) end
	return ok
end

local function Changed(kind) groups[kind].changed = true end

-- What's up goes as its time is up. (Not the last ones: they fade out with the
-- buff frame, ns.FightBuffsShow. Unless one running out keeps it up.)
function Step()
	local now, left = GetTime(), false
	nextAt = math.huge
	for _, entry in ipairs(entries) do left = left or entry.untilAt > now end
	for _, untilAt in ipairs(procs) do left = left or untilAt > now end
	if not (left or EndingOn()) then return end
	for i = #entries, 1, -1 do
		local entry = entries[i]
		if entry.untilAt <= now then
			Changed(entry.short and "short" or "casts")
			table.remove(entries, i)
		else
			if not entry.short and entry.longAt <= now then
				entry.short = true
				Changed("short")
				Changed("casts")
			end
			nextAt = math.min(nextAt, entry.short and entry.untilAt or entry.longAt)
		end
	end
	for i = #procs, 1, -1 do
		if procs[i] <= now then
			table.remove(procs, i)
			Changed("procs")
		else
			nextAt = math.min(nextAt, procs[i])
		end
	end
	Set()
end

-- A cast's buff asked for: till longAt whatever it is, and till untilAt if
-- it's a short one (short: known to be, so it never changes group).
local function Add(spell, icon, longAt, untilAt, short)
	local entry
	for i, each in ipairs(entries) do
		if each.spell == spell then entry = table.remove(entries, i) break end
	end
	entry = entry or { spell = spell }
	if entry.short ~= nil and entry.short ~= short then Changed(entry.short and "short" or "casts") end
	entry.icon, entry.longAt, entry.untilAt, entry.short = icon, longAt, untilAt, short or false
	entries[#entries + 1] = entry
	Changed(short and "short" or "casts")
	if not casts[spell] then
		AddSpell(casts, spell)
		Changed("procs")
	end
	nextAt = 0
end

-- Could this cast be a buff on you? (Only an attack is a sure no.)
local function MayBuff(spell)
	local okHarm, harmful = pcall(C_Spell.IsSpellHarmful, spell)
	local okHelp, helpful = pcall(C_Spell.IsSpellHelpful, spell)
	return not (okHarm and harmful == true and okHelp and helpful == false)
end

-- A cast of yours in a fight. (Each kept a moment: one right after another,
-- Regrowth then cat form, had only the last one's buff known as a cast's.)
function ns.FightBuffCast(spell)
	if IsSecret(spell) or not spell or not MayBuff(spell) then return end
	local now = GetTime()
	for i = #recent, 1, -1 do
		if now - recent[i].at > CAST_WINDOW then table.remove(recent, i) end
	end
	recent[#recent + 1] = { spell = spell, icon = C_Spell.GetSpellTexture(spell), at = now }
end

-- Frames.lua, a moment after your auras changed in a fight in which a new buff
-- may show. grew: how many buffs more than before (nil: not known). added,
-- updated: the change had some. True when it's dealt with here.
function ns.FightBuffChange(grew, added, updated)
	if not Ready() then return false end
	grew = grew or 0
	local now, peek = GetTime(), ns.HoldTime("buffPeekTime")
	local shortest = ns.db.buffPeekShortFull and (ns.db.buffPeekShortSeconds or 30) or 0
	local hold, unseen
	for _, cast in ipairs(recent) do
		local spell = cast.spell
		if now - cast.at <= CAST_WINDOW and (added or updated) then
			local ignored = ns.db.buffPeekIgnoreSelf or IsIgnored(spell)
			local known = buffOf[spell] or seen[spell] and spell
			if not ignored then
				-- How long it stays: the usual time, a short one till it ends.
				-- (The game drops it as it ends, so one whose full time isn't
				-- known yet is asked for as long as a short one may last.)
				local lasts = known and seen[known] or ns.buffDurations[cast.icon]
				local short = lasts and lasts > peek and lasts <= shortest or false
				local full = short and lasts or not lasts and shortest or 0
				Add(spell, cast.icon, cast.at + peek, cast.at + math.max(peek, full), short)
				hold = math.max(hold or 0, peek, full)
			end
			-- (One of the new buffs is this cast's.)
			if (known or ignored) and grew > 0 and not cast.counted then
				grew, cast.counted = grew - 1, true
			elseif not (known or ignored) then
				unseen = true
			end
		end
	end
	if grew > 0 then
		-- (A cast not seen as a buff yet is asked for by its own ID above,
		-- nearly always its buff's. In case it goes by another, the newest too,
		-- but nothing you had already.)
		for _ = 1, math.min(grew, MOST - #procs) do procs[#procs + 1] = now + peek end
		procsStrict = unseen or false
		Changed("procs")
		nextAt = 0
		hold = math.max(hold or 0, peek)
	elseif grew < 0 and #procs > 0 and not procsStrict then
		-- (Something ended, maybe one of them: nothing older in its place.)
		procsStrict = true
		Changed("procs")
	end
	if not hold then
		Set()
		return not failed
	end
	Say(("%d cast(s)' buffs, %d of the newest, %.1f s"):format(#entries, #procs, hold))
	Step()
	if failed then return false end
	ns.StartBuffPeek(hold, wipe(ns.foundBuffIcons), nil, true)
	return true
end

-- Everything asked for dropped.
local function Drop()
	wipe(entries)
	wipe(procs)
	for _, kind in ipairs(KINDS) do Changed(kind) end
	Set()
end

-- The new buffs are the game's display's now: the row's own icons all fade.
-- (any: Buff running out's too.)
function ns.FightBuffsOn(any)
	return #entries + #procs > 0 or any and EndingOn() or false
end

-- A group for one buff more. (Out of fights.)
local function MakeOwn()
	local kind = "own" .. #owns + 1
	groups[kind] = { spells = {}, filters = {} }
	container:AddAuraGroup(kind, "HELPFUL", { maxFrameCount = 1, initializeFrame = MakeOwnButton })
	container:SetAuraGroupEnabled(kind, false)
	local own = { kind = kind }
	groups[kind].own = own
	owns[#owns + 1] = own
	table.insert(KINDS, #owns, kind)
	LayOut(KINDS)
	return own
end
-- Buff running out's, out of a fight: the buffs that may run low in one, the soonest first: { spell, icon, under }, under
-- the seconds left it's shown at. Each gets its group; only what changed is dressed. (The entries are the caller's.)
local taken = {}
function ns.FightEndingKnown(list, count)
	if ownsOff or InCombatLockdown() or not Ready() then return end
	count = math.min(count, OWN)
	wipe(taken)
	for _, own in ipairs(owns) do
		for i = 1, count do
			local one = list[i]
			if own.spell and one.spell == own.spell and one.icon == own.icon and math.abs(one.under - own.under) < 0.5 then
				taken[own], taken[one] = true, true
			end
		end
	end
	local ok, problem = pcall(function()
		for i = 1, count do
			local one, free = list[i], nil
			if not taken[one] then
				for _, own in ipairs(owns) do if not taken[own] then free = own break end end
				free = free or MakeOwn()
				taken[free], free.spell = true, nil
				free.icon, free.under = one.icon, one.under
				DressOwn(free)
				free.spell = one.spell
			end
		end
	end)
	if not ok then
		ownsOff = true
		for _, own in ipairs(owns) do own.spell, own.use = nil, false end
		ns.Log("fightbuffs", "the game's buff display refused a buff's own time, off till a reload: "
			.. (IsSecret(problem) and "secret error" or tostring(problem)))
	end
end

-- What's on your main and off hand, as the row draws it (nil: nothing, the weapon's own then). Out of fights only: the
-- buttons can't be touched in one.
function ns.FightHandsKnown(main, off)
	if weaponsOff or InCombatLockdown() or not container or main == handShown[1] and off == handShown[2] then return end
	handShown[1], handShown[2] = main, off
	for hand = 1, 2 do
		local own, icon = handPictures[hand], handShown[hand]
		if own and icon then own:SetTexture(icon) end
		if own then own:SetShown(icon ~= nil) end
	end
end

-- Buff running out's in a fight: these spells' buffs, and what's on your main
-- and off hand. False: the display can't. (list is the caller's. The game is
-- told only as they change.) under: spell ID -> the seconds left it's shown at;
-- a group made for fewer (the slider moved in the fight) would hide it.
function ns.FightEnding(list, main, off, under)
	for _, own in ipairs(owns) do
		local at = own.spell and under and under[own.spell]
		local use = at and own.under > at - 0.5 or false
		if use ~= (own.use or false) then
			own.use = use
			Changed("ending")
			Changed(own.kind)
			nextAt = 0
		end
	end
	local same = #list == #ending and main == weapons[1] and off == weapons[2]
	for i = 1, same and #list or 0 do same = same and list[i] == ending[i] end
	if same then return not failed end
	if not Ready() then return false end
	wipe(ending)
	for i, id in ipairs(list) do ending[i] = id end
	if not weaponsOff and (main ~= weapons[1] or off ~= weapons[2]) then
		local ok = pcall(function()
			if main ~= weapons[1] then container:SetItemEnchantmentEnabled(0, main) end
			if off ~= weapons[2] then container:SetItemEnchantmentEnabled(1, off) end
		end)
		if not ok then
			weaponsOff = true
			ns.Log("fightbuffs", "the game's buff display refused a weapon's enchant, off till a reload")
		end
	end
	weapons[1], weapons[2] = not weaponsOff and main, not weaponsOff and off
	Changed("ending")
	for _, own in ipairs(owns) do Changed(own.kind) end
	nextAt = 0 -- (any whose time is up already: off it now)
	if #procs > 0 then Changed("procs") end
	return Set() and (EndingOn() or #list == 0 and not (main or off))
end

-- With ns.ShowOnlyNewBuffs (every pass of a peek): up with it. Let go, the
-- ones whose time is up are forgotten.
function ns.FightBuffsShow(on)
	if not holder then return end
	local new = #entries + #procs > 0
	if not (new or EndingOn()) then
		if holder:IsShown() then holder:Hide() end
		return
	end
	if on then
		if not holder:IsShown() then
			local ok, problem = pcall(PlaceHolder)
			if not ok then return Failed(problem) end
			OnUpdate(holder)
			holder:Show()
		end
		return
	end
	if holder:IsShown() then holder:Hide() end
	if not new then return end
	local now = GetTime()
	for _, entry in ipairs(entries) do if entry.untilAt > now then return end end
	for _, untilAt in ipairs(procs) do if untilAt > now then return end end
	Drop()
end

-- A peek out of fights starts while some are still up: theirs go on as
-- pictures, which can be read again, beside its own.
function ns.FightBuffsBack()
	if #entries + #procs == 0 then return end
	local now = GetTime()
	for _, entry in ipairs(entries) do
		if entry.icon and entry.untilAt > now then
			ns.newBuffIcons[entry.icon] = math.max(ns.newBuffIcons[entry.icon] or 0, entry.untilAt)
		end
	end
	holder:Hide()
	Drop()
end

-- A buff gained where it can be read: its spell ID and full time, for the next
-- fight.
function ns.FightBuffLearn(aura)
	local id, name = aura.spellId, aura.name
	if IsSecret(id) or IsSecret(name) or IsSecret(aura.duration) or not id then return end
	seen[id] = aura.duration or 0
	local cast = ns.ownCastSpell
	if cast and cast ~= id and GetTime() - (ns.ownCastAt or 0) < CAST_WINDOW
		and C_Spell.GetSpellName(cast) == name then
		buffOf[cast] = id
	end
end

-- For the test: what's asked for now.
function ns.FightBuffsState()
	return { container = container, holder = holder, failed = failed, entries = entries,
		procs = procs, recent = recent, seen = seen, Drop = Drop, buffOf = buffOf, before = before, Ready = Ready,
		ending = ending, weapons = weapons, weaponsOff = weaponsOff, owns = owns, ownsOff = ownsOff,
		pictureSize = pictureSize, handShown = handShown }
end

-- Made now, if it isn't and can be (Buff running out, just switched on).
ns.FightBuffsReady = Ready

local watcher = ns.TimedFrame("UI/FightBuffs.lua")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(watcher.RegisterEvent, watcher, "EDIT_MODE_LAYOUTS_UPDATED")
watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
watcher:SetScript("OnEvent", function(_, event, _, _, spell)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- (A battleground's match hides buffs out of a fight too.)
		if container and NewWanted() and (InCombatLockdown() or ns.AurasHidden()) then ns.FightBuffCast(spell) end
		return
	end
	if not Wanted() then return end
	if event ~= "PLAYER_REGEN_DISABLED" then
		-- (The buff row laid out first. Its buttons move only out of fights.)
		ns.TimedAfter("UI/FightBuffs.lua", 1, function()
			if InCombatLockdown() or not Ready() then return end
			pcall(LayOut, KINDS)
			for _, kind in ipairs(KINDS) do
				local own = groups[kind].own
				if own then
					if own.spell then pcall(DressOwn, own) end
				else
					for index = 1, container:GetAuraGroupFrameCount(kind) do
						pcall(DressButton, container:GetAuraGroupFrame(kind, index))
					end
				end
			end
		end)
		return
	end
	if not NewWanted() then return end
	-- A fight starts: what you have, readable one last time (rule
	-- forever.auras.caster-readable-at-fight-start).
	Ready()
	wipe(before)
	wipe(casts)
	wipe(recent)
	local now = GetTime()
	local can = container and not failed
	local justBefore = now - (ns.buffPeekStartedAt or -math.huge) < 1
	local shortest = ns.db.buffPeekShortFull and (ns.db.buffPeekShortSeconds or 30) or 0
	for index = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok or type(aura) ~= "table" or IsSecret(aura) or IsSecret(aura.spellId) or IsSecret(aura.duration)
			or IsSecret(aura.icon) then
			break
		end
		local id = aura.spellId
		seen[id], before[id] = aura.duration or 0, aura.duration or 0
		-- (Gained in the fight's first moment, or a short one still up from
		-- before it, Regrowth on the way to the pull: its peek goes on in the
		-- fight, where its picture can't be read. Frames.lua keeps that peek.)
		local short = before[id] > 0 and before[id] <= shortest
		local untilAt = can and (justBefore or short) and ns.newBuffIcons[aura.icon]
		if untilAt and untilAt > now then Add(id, aura.icon, untilAt, untilAt, short) end
	end
	if #entries > 0 then Set() end
end)

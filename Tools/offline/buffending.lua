-- Buff running out (UI/BuffEnding.lua, Buffs & Debuffs page) through the real
-- frames pass, on made-up buffs:
--   python -I Tools/offline/run.py Tools/offline/buffending.lua [forever|retail] [kit] < /dev/null
-- Off by default and then no events; a long buff alone comes up as it goes
-- under the time picked, at that moment (the pass's own wake, no polling);
-- goes with a recast, a cancel or its end; short ones, not twice the time,
-- Never and debuffs don't count; the least length, Always (a short one from half
-- its time), only the list, and what each list suggests; hidden in a fight, on a flight and
-- out of CineMode, and right after a fight it's read again; a /reload with one
-- low; secret buffs out of a fight; weapon enchants; beside a new buff's peek;
-- one's own time, and When missing's gray icons: which, where, and never by mistake; groups, any one of them enough,
-- with the last used gray or the one picked; a weapon on Always; in fights, by the game's own display, and a weapon in a
-- match with your buffs hidden; only if you can cast it.
-- kit: the in-game test (Dev/BuffEndingTest.lua) rehearsed, pretend time.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client, KIT = arg and arg[1] or "forever", arg and arg[2] == "kit"
local W = { now = 1000, fighting = false, taxi = false, secret = false, timers = {}, buffs = {}, lastID = 10, looks = 0 }
local fails, checks = 0, 0
local function Check(ok, what, detail)
	checks = checks + 1
	if not ok then
		fails = fails + 1
		print("  FAIL " .. what .. (detail ~= nil and " (" .. tostring(detail) .. ")" or ""))
	end
end
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
local function Data(b)
	if not b then return nil end
	W.looks = W.looks + 1
	if W.secret then
		return { auraInstanceID = SECRET, name = SECRET, icon = SECRET, spellId = SECRET, duration = SECRET,
			expirationTime = SECRET, isHarmful = SECRET }
	end
	return { auraInstanceID = b.id, name = b.name, icon = b.icon, spellId = b.spell, duration = b.lasts,
		expirationTime = b.ends, applications = 0, isHarmful = b.harmful or false, sourceUnit = "player" }
end
local ns, wow = dofile("Tools/offline/load.lua")(client, KIT and "CinematicDev.toc" or nil, function()
	GetTime = function() return W.now end
	InCombatLockdown = function() return W.fighting end
	UnitAffectingCombat = function() return W.fighting end
	UnitOnTaxi = function() return W.taxi end
	UnitIsUnit = function(a, b) return a == b end
	GetCursorPosition = function() return 900, 100 end
	IsMouselooking = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead, UnitIsGhost = UnitIsDeadOrGhost, UnitIsDeadOrGhost
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
	ChatEdit_GetActiveWindow = function() return nil end
	issecretvalue = function(v) return rawequal(v, SECRET) end
	C_Timer.After = function(delay, fn) W.timers[#W.timers + 1] = { at = W.now + delay, fn = fn } end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	C_UnitAuras = C_UnitAuras or {}
	-- (A battleground's match: hidden with no fight on, rule forever.pvpmatch.auras-secret.)
	C_Secrets = { ShouldAurasBeSecret = function() return W.hidden or W.fighting or false end }
	C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
		if W.hidden then W.failed = (W.failed or 0) + 1 end
		if W.fighting or W.hidden then error("Auras cannot be accessed when secret while tainted") end
		local at = 0
		for _, b in ipairs(W.buffs) do
			if (b.harmful and "HARMFUL" or "HELPFUL") == filter then
				at = at + 1
				if at == i then return Data(b) end
			end
		end
	end
	C_UnitAuras.GetAuraDataByAuraInstanceID = function(_, id)
		if W.fighting or W.hidden then error("Auras cannot be accessed when secret while tainted") end
		for _, b in ipairs(W.buffs) do if b.id == id then return Data(b) end end
	end
	GetWeaponEnchantInfo = function()
		local left = W.enchant and (W.enchant - W.now) * 1000
		if left and left <= 0 then left = nil end
		return left ~= nil, left, 0, 1, false, nil, 0, 0
	end
	-- (Forever's: an oil's entry, then an imbue's, each there with or without one: q49c6, a Rockbiter in the second. Retail's
	-- stand-in goes by the older call.)
	C_Item = C_Item or {}
	C_Item.GetWeaponEnchantInfo = client == "forever" and function(slot)
		local left = slot == 0 and W.enchant and (W.enchant - W.now) * 1000 or 0
		local one = { hasEnchant = left > 0, enchantType = W.oil and 2 or 3, timeLeft = math.max(left, 0), enchantIconID = W.poison or 0 }
		local none = { hasEnchant = false, enchantType = W.oil and 3 or 2, timeLeft = 0, enchantIconID = 0 }
		if W.weaponError then error("a weapon can't be read") end
		return W.oil and { one, none } or { none, one }
	end or false -- (false, not nil: the stand-in makes up a call it lacks)
	GetCVarBool = function(name) return name == "displayTemporaryEnchantIcon" and W.ownIcon or false end
	GetInventoryItemTexture = function(_, slot) return slot == 16 and 777 or nil end
end)
local db = ns.db

-- The buff row: nine icons, drawn from the buffs (the weapon enchant last).
local buttons = {}
for i = 1, 9 do
	local b = { buttonInfo = { auraType = "Buff", index = i } }
	b.IsShown = function() return b.shown or false end
	b.GetAlpha = function() return 1 end
	b.GetName = function() end
	b.GetRegions, b.GetChildren = b.GetName, b.GetName
	-- (Hidden ones stand in their places too, as the game lays them out: for the test's step missing.)
	b.GetRect = function() return 1000 - i * 35, 700, 30, 40 end
	b.GetNumPoints, b.Icon = function() return 1 end, CreateFrame("Frame"):CreateTexture()
	buttons[i] = b
end
local function Draw()
	local n = 0
	for _, b in ipairs(buttons) do b.shown, b.buttonInfo.texture = false, nil end
	for _, buff in ipairs(W.buffs) do
		if not buff.harmful then
			n = n + 1
			buttons[n].shown, buttons[n].buttonInfo.texture = true, W.fighting and SECRET or buff.icon
			buttons[n].icon = buff.icon
		end
	end
	if W.enchant and W.enchant > W.now then
		n = n + 1
		local icon = W.ownIcon and W.poison or 777
		buttons[n].shown, buttons[n].buttonInfo.texture, buttons[n].icon = true, icon, icon
	end
end
local function Managed(name)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.IsVisible = function() return true end
	frame.IsShown = frame.IsVisible
	frame.GetRect = function() return 10, 50, 20, 20 end
	frame.IsMouseOver = function() return false end
	return { frame = frame, name = name, group = "buffs", alpha = 0 }
end
wipe(ns.managed)
local buffEntry, debuffEntry = Managed("BuffFrame"), Managed("DebuffFrame")
ns.managed[1], ns.managed[2] = buffEntry, debuffEntry
buffEntry.frame.auraFrames = buttons
BuffFrame, DebuffFrame = buffEntry.frame, debuffEntry.frame
ns.managedVersion = (ns.managedVersion or 0) + 1
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.SpellbookOpen = function() return false end
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow", "bgShow",
	"worldShow", "cityShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	db[list].buffs = false
end
Check(ns.DEFAULTS.buffEnding == false and ns.DEFAULTS.buffEndingSeconds == 120, "off by default, at 2 minutes")
Check(ns.DEFAULTS.buffEndingLongMinutes == 10 and ns.DEFAULTS.buffEndingAlways == "" and ns.DEFAULTS.buffEndingNever == "",
	"10 minutes or longer, both lists empty to start")
db.handleFrames, db.handleBuffs, db.showInBuffs, db.debuffPeek = true, true, true, false
db.buffPeek, db.buffPeekCollapse, db.buffPeekOnlyNew = false, false, true
db.mouseover, db.mouseoverHold = true, 0
ns.RedrawMinimapNow = function() end
db.buffPeekIgnore, db.fadeOutTime = "Fortitude", 0 -- (New buff's Except: not this one's any more)
db.hoverGroups = { { preset = "buffs", name = "Buffs", members = { "buffs" }, triggers = { aura = true } } }

-- The pass as the game runs it: when something wakes it, or at the time it
-- asked for. Never just because time went by.
local wakeAt, passes, anyWake = nil, 0, false -- (anyWake: every wake counts, for Frames)
ns.WakeFramesAt = function(t, why)
	if t > W.now and (anyWake or why == "buff running out") and (not wakeAt or t < wakeAt) then wakeAt = t end
end
local cine = true
local function Pass()
	passes, wakeAt = passes + 1, nil
	ns.framesWake = nil
	Draw()
	ns.UpdateFrames(cine, 0.2)
	ns.UpdateFrames(cine, 5) -- (the fade done)
end
local function Timers()
	local due = {}
	for i = #W.timers, 1, -1 do
		if W.timers[i].at <= W.now then due[#due + 1] = table.remove(W.timers, i) end
	end
	for _, timer in ipairs(due) do pcall(timer.fn) end
end
local function Change(info)
	wow.Fire("UNIT_AURA", "player", info)
	Pass()
end
local function Wait(seconds)
	local stop = W.now + seconds
	while true do
		local nextTime = stop
		if wakeAt and wakeAt < nextTime then nextTime = wakeAt end
		for _, timer in ipairs(W.timers) do nextTime = math.max(W.now, math.min(nextTime, timer.at)) end
		W.now = nextTime
		Timers()
		for i = #W.buffs, 1, -1 do
			local b = W.buffs[i]
			if b.ends > 0 and b.ends <= W.now then
				table.remove(W.buffs, i)
				wow.Fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { b.id } })
			end
		end
		if (wakeAt and W.now >= wakeAt) or ns.framesWake then Pass() end
		if W.now >= stop then break end
	end
end
local function Gain(name, lasts, left, more)
	W.lastID = W.lastID + 1
	local b = { id = W.lastID, name = name, icon = W.lastID * 100, spell = W.lastID, lasts = lasts,
		ends = lasts > 0 and W.now + (left or lasts) or 0 }
	for key, value in pairs(more or {}) do b[key] = value end
	W.buffs[#W.buffs + 1] = b
	Change({ addedAuras = { Data(b) } })
	return b
end
local function Recast(b)
	b.ends = W.now + b.lasts
	Change({ updatedAuraInstanceIDs = { b.id } })
end
local function Cancel(b)
	for i, each in ipairs(W.buffs) do if each == b then table.remove(W.buffs, i) end end
	Change({ removedAuraInstanceIDs = { b.id } })
end
local function Fight(on)
	if on then
		W.fighting = true
		wow.Fire("PLAYER_REGEN_DISABLED")
	else
		W.fighting = false
		wow.Fire("PLAYER_REGEN_ENABLED")
	end
	Pass()
end
-- The game hides your buffs, or stops, with no fight on. (Its answer is still the old one as the event comes.)
local function Match(on)
	wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", 3, on and 2 or 0)
	W.hidden = on or false
end
-- The buffs on screen, by name.
local function Up()
	if buffEntry.alpha <= 0 then return "none" end
	local out = {}
	for i, buff in ipairs(W.buffs) do
		if not buff.harmful then out[#out + 1] = buttons[i] and buff.name end
	end
	if W.enchant and W.enchant > W.now then out[#out + 1] = "Enchant" end
	local seen = {}
	for i, name in ipairs(out) do
		if (ns.newBuffFadeLevel[buttons[i]] or 1) > 0 then seen[#seen + 1] = name end
	end
	return #seen > 0 and table.concat(seen, ", ") or "frame up, all faded"
end
-- Real frames: the pass only when it's woken or a frame of ours still fades, the timers and our redraw as time goes by.
local function Frames(seconds)
	local stop, seen = W.now + seconds, {}
	anyWake = true
	while W.now < stop do
		W.now = W.now + 0.05
		Timers()
		Draw()
		if ns.framesWake or wakeAt and W.now >= wakeAt or not ns.framesSettled then
			wakeAt, ns.framesWake = nil, nil
			ns.UpdateFrames(cine, 0.05)
		end
		local redraw = ns.newBuffRedraw
		if redraw and redraw:IsShown() then redraw:GetScript("OnUpdate")(redraw, 0.05) end
		for i, buff in ipairs(W.buffs) do
			local level = buttons[i] and (ns.newBuffFadeLevel[buttons[i]] or 1) or 0
			if level > 0 and level < 1 then seen[buff.name] = true end
		end
	end
	anyWake = false
	return seen
end
local function Is(want, what) local got = Up() Check(got == want, what .. ": " .. want, "got " .. got) end
local function Clear()
	W.enchant, cine, W.taxi, W.secret, W.hidden = nil, true, false, false, false
	db.buffEnding = false
	Pass()
	wipe(W.buffs)
	db.buffEnding, db.buffEndingSeconds, db.buffPeek = true, 120, false
	db.buffEndingLongMinutes, db.buffEndingAlways, db.buffEndingNever = 1, "", "4242, Ignored By Name"
	ns.BumpSettings()
	Pass()
	W.now = W.now + 100
end

wow.Fire("PLAYER_ENTERING_WORLD", true, false)
W.now = W.now + 10
Timers()

-- The row up for one, another's time over or come: that icon goes or comes at once, not at the next whole look (the user's
-- run qcc55: Thorns still there 3 s into a match, beside the gray weapon).
do
	db.fadeOutTime, db.fadeInTime = 1.5, 0.2
	Clear()
	local long, short = Gain("Long", 1800, 100), Gain("Short", 1800, 60)
	Pass()
	Frames(3)
	Is("Long, Short", "one icon's fade: both due")
	-- (Said by the event alone, no pass of the test's after it.)
	short.ends = W.now + short.lasts
	wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { short.id } })
	Frames(0.5)
	local seen = Frames(0.5)
	Check(seen.Short, "one icon's fade: under way half a second on", "not moving")
	Frames(1)
	Is("Long", "one icon's fade: cast again, gone 2 s on, the other stays")
	local redraw = ns.newBuffRedraw
	Check(redraw and not redraw:IsShown(), "one icon's fade: nothing left running after it")
	local third = Gain("Third", 1800, 121.5)
	Frames(1)
	Is("Long", "a second one: not due yet")
	Frames(1)
	Is("Long, Third", "a second one: up as it's due")
	Cancel(third)
	Recast(long)
	Frames(4)
	Is("none", "both over: the row gone")
	-- A match hides them: the bare weapon's gray stays, the low buff goes (as in the run).
	if ns.isForever then
		Clear()
		local item, instant = GetInventoryItemID, C_Item.GetItemInfoInstant
		GetInventoryItemID = function(_, slot) return slot == 16 and slot or nil end
		C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 2 end
		db.buffEndingAlways, db.buffEndingOwn = "@main", { ["@main"] = { missing = true, last = 601 } }
		ns.BumpSettings()
		Gain("Low", 1800, 60)
		Frames(3)
		Is("Low", "a match coming: the low one up, the bare weapon's gray after it")
		Match(true)
		Frames(2.5)
		Is("frame up, all faded", "a match on for 2.5 s: the low one gone, the row up for the weapon")
		Check(#ns.buffEnding.missing == 1, "a match on: the weapon's gray icon still there")
		Match(false)
		Frames(1)
		Is("Low", "the match over: back")
		db.buffEndingOwn = {}
		GetInventoryItemID, C_Item.GetItemInfoInstant = item, instant
	end
	-- New buff the same: two new ones, the first over before the second.
	Clear()
	db.buffEnding, db.buffPeek, db.buffPeekOnlyNew = false, true, true
	ns.BumpSettings()
	local one, two = Gain("One", 1800), Gain("Two", 1800)
	Frames(0.1)
	ns.StartBuffPeek(2, { one.icon })
	Frames(0.5)
	ns.StartBuffPeek(6, { two.icon })
	Frames(3.9)
	Is("Two", "New buff: the first one gone as its time is over, the second stays")
	Check((ns.newBuffFadeLevel[buttons[2]] or 1) == 1, "New buff: the second one fully up")
	Frames(6)
	Is("none", "New buff: both gone")
	Clear()
	db.fadeOutTime, db.buffEnding = 0, false
	ns.BumpSettings()
	Pass()
end

-- A stand-in for the game's own buff display (the parts of it Cinematic asks for): what each group and hand was told.
local asked, slots, hand, refuse, MakeFrame = 0, {}, {}, false, CreateFrame
local handOwn = {} -- each hand's enchant's own picture on the game's display
local function Display()
	GameFontNormalSmall = { GetFont = function() return "font", 10, "" end } -- (its true height: a picture in a text goes by it)
	AuraContainerSortMethod, AuraContainerSortDirection = { AuraInstanceIDOnly = 8 }, { Normal = 0, Reverse = 1 }
	AnchorUtil = { FlowLayoutAxis = { Horizontal = 0, Vertical = 1 }, FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
	BuffFrame.AuraContainer = {} -- (the row across, to the left, timers under)
	local CVarWas = GetCVar
	GetCVar = function(name) if name == "buffDurations" then return "1" end return CVarWas(name) end
	SECOND_ONELETTER_ABBR, MINUTE_ONELETTER_ABBR, HOUR_ONELETTER_ABBR = "%d s", "%d m", "%d h"
	Enum = setmetatable({ NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 } }, { __index = Enum })
	C_StringUtil = setmetatable({ CreateNumericRuleFormatter = function() return { SetBreakpoints = function(self, list)
		for i, one in ipairs(list) do
			assert(type(one.format) == "string" and (i == 1 or one.threshold > list[i - 1].threshold), "a rule out of order")
		end
		self.list = list
	end } end }, { __index = C_StringUtil })
	local function Any() return setmetatable({}, { __index = function(_, name)
		return function() if name:find("^Create") then return setmetatable({}, { __index = function() return function() end end }) end end
	end }) end
	CreateFrame = function(kind, ...)
		if kind ~= "AuraContainer" then return MakeFrame(kind, ...) end
		local C = setmetatable({}, { __index = function() return function() end end })
		local function Slot(key) for _, slot in ipairs(slots) do if slot.key == key then return slot end end error("no group " .. key) end
		-- (Its buttons can't be touched while your buffs are secret, and each keeps the text it was dressed with.)
		function C:AddAuraGroup(key, _, o)
			assert(not W.fighting and not W.hidden, "a group made in a fight")
			local slot = { key = key, filters = {}, buttons = {} }
			slots[#slots + 1] = slot
			for i = 1, 2 do
				local button = Any()
				button.SetDurationText = function(_, _, options)
					assert(not W.fighting and not W.hidden, "Attempt to access forbidden")
					if refuse == "own" and options and options.textFormatter then error("no such text") end
					button.rule = options and options.textFormatter and options.textFormatter.list
				end
				o.initializeFrame(button)
				slot.buttons[i] = button
			end
		end
		function C:GetAuraGroupFrameCount(key) return #Slot(key).buttons end
		function C:GetAuraGroupFrame(key, i) return Slot(key).buttons[i] end
		function C:AddItemEnchantment(i, o)
			local button = Any()
			hand[i] = false
			-- (Its last picture is the enchant's own; not to be touched in a fight, like the rest.)
			button.CreateTexture = function()
				local own = Any()
				own.SetTexture = function(_, icon)
					assert(not W.fighting, "Attempt to access forbidden")
					own.icon = icon
				end
				own.SetShown = function(_, on)
					assert(not W.fighting, "Attempt to access forbidden")
					own.on = on
				end
				handOwn[i] = own
				return own
			end
			o.initializeFrame(button)
		end
		function C:SetItemEnchantmentEnabled(i, on)
			assert(type(on) == "boolean" and hand[i] ~= nil)
			asked = asked + 1
			if refuse == "hand" and on then error("blocked") end
			hand[i] = on
		end
		function C:SetAuraGroupEnabled(key, on) asked = asked + 1 Slot(key).on = on end
		function C:SetAuraGroupCandidateFilters(key, filters)
			asked = asked + 1
			if refuse == true then error("blocked") end
			local copy = {}
			for k, v in pairs(filters) do
				if type(v) == "table" then local t = {} for id in pairs(v) do t[id] = true end v = t end
				copy[k] = v
			end
			Slot(key).filters = copy
		end
		return C
	end
end

-- The in-game test through the kit: the player casts again when asked.
if KIT then
	local tickers, on = {}, true
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = W.now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	debugprofilestop = function() return 0 end
	Screenshot = function() end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	if client == "forever" then Display() end
	BreakUpLargeNumbers = BreakUpLargeNumbers or tostring
	ns.IsCineModeOn = function() return on end
	-- (The game's own switch for a match's rules.)
	local CVarWas, SetWas, forced = GetCVar, SetCVar, "0"
	GetCVar = function(name) if name == "addonPvPMatchRestrictionsForced" then return forced end return CVarWas(name) end
	SetCVar = function(name, value)
		if name ~= "addonPvPMatchRestrictionsForced" then return SetWas(name, value) end
		if value ~= forced then forced = value Match(value == "1") end
	end
	if C_CVar then C_CVar.GetCVar, C_CVar.SetCVar = GetCVar, SetCVar end
	Cinematic_ToggleCineMode = function() on = not on end
	db.fadeOutTime, db.fadeInTime = 0.5, 0.2
	-- (Well-Rested has more left, and can't be cast: Thorns it must be.)
	C_Spell = C_Spell or {}
	C_Spell.GetSpellName = function(id) return id == 467 and "Thorns" or id == 6673 and "Battle Shout" or id == 19740 and "Blessing of Might"
		or id == 1126 and "Mark of the Wild" or nil end
	C_Spell.GetSpellInfo = function(name) return (name == "Thorns" or name == "Mark of the Wild") and { name = name, spellID = 467 } or nil end
	C_Spell.GetSpellTexture = function(of) return (of == 467 or of == "Thorns" or of == 1126 or type(of) == "string" and of:lower() == "mark of the wild") and 136104 or (of == 6673 or of == 19740) and 132333 or nil end
	Gain("Well-Rested", 3600, 3500)
	local fort = Gain("Thorns", 600, 600) -- (just cast, as in q543b)
	-- (All but the weapon's and the settings page's: they need the game.)
	ns.HandleSlash("debug buffending " .. (arg[3] and table.concat(arg, " ", 3) or "1 2 3 4 5 6 7 8 11 12 14 13 15 16"))
	local cast, begun, early
	local function Recast()
		fort.ends = W.now + fort.lasts
		wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { fort.id } })
	end
	for _ = 1, 6000 do
		W.now = W.now + 0.05
		for i = #W.timers, 1, -1 do
			if W.timers[i] and W.timers[i].at <= W.now then table.remove(W.timers, i).fn() end
		end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= W.now then t.next = W.now + t.every t.fn(t) end
		end
		cine = on
		ns.lastCinematic = on
		Draw()
		ns.UpdateFrames(cine, 0.05)
		local shown = ns.FightBuffsState and ns.FightBuffsState().holder
		if shown and shown:IsShown() then shown:GetScript("OnUpdate")(shown, 0.05) end
		local run = ns.TestKit.Running()
		if W.fighting and run and run.step and run.step.key ~= W.fighting then -- (a fight ends with its step)
			W.fighting, W.askedAt = false, W.now + 5 -- (no new one at once)
			wow.Fire("PLAYER_REGEN_ENABLED")
		end
		if run then begun = true elseif begun then break end
		if run and run.step and run.step.key == "recast" then
			-- (Cast again before it's asked for, as the user did in q543b; then when asked.)
			early = early or W.now
			if early > 0 and W.now > early + (tonumber(os.getenv("BE_EARLY")) or 5) and not run.waiting then
				early = -1
				Recast()
			elseif run.waiting and not cast then
				cast = W.now
			elseif cast and cast > 0 and W.now > cast + 1.5 then
				cast = -1
				Recast()
			end
		elseif run and run.step and (run.step.key == "match" or run.step.key == "friend" or run.step.key == "look") and run.waiting and not W.enchant then
			W.poison, W.ownIcon, W.enchant = 136086, client == "forever", W.now + 3600 -- (an imbue, as asked; its own picture: Forever only)
			wow.Fire("UNIT_INVENTORY_CHANGED", "player")
		elseif run and run.step and (run.step.key == "fight" or run.step.key == "friend" or run.step.key == "look") and run.waiting then
			-- (Asked to attack, then to cast: each 1.5 s after it's asked.)
			W.askedAt = W.askedAt or W.now
			if W.now > W.askedAt + 1.5 then
				W.askedAt = nil
				if not W.fighting then
					W.fighting = run.step.key
					wow.Fire("PLAYER_REGEN_DISABLED")
				else
					fort.ends = W.now + fort.lasts
					wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 467)
					wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = SECRET })
				end
			end
		end
	end
	-- (A step stuck on a question isn't a pass.)
	if ns.TestKit.Running() then
		for _, line in ipairs(CinematicDB.buffEndingTestLog or {}) do print(line) end
		print("  FAIL the test never ended")
		os.exit(1)
	end
	local pass, fail = 0, 0
	for _, line in ipairs(CinematicDB.buffEndingTestLog or {}) do
		line = tostring(line)
		if line:find("PASS", 1, true) then pass = pass + 1 end
		if line:find("FAIL", 1, true) or line:find("SKIP", 1, true) then fail = fail + 1 end
		if os.getenv("BE_VERBOSE") or line:find("FAIL", 1, true) then print(line) end
	end
	print(("buffending kit: %d PASS lines, %d FAIL or SKIP, recast %s, put back %s"):format(pass, fail, tostring(cast),
		tostring(ns.buffEndingTest == nil)))
	os.exit(begun and (cast or arg[3]) and pass >= (arg[3] and 3 or 8) and fail == 0 and 0 or 1)
end

-- Off: nothing shows, nothing looked at.
Pass()
W.looks = 0
local fort = Gain("Fortitude", 1800, 60)
Wait(30)
Is("none", "off")
local _, _, _, _, watching = ns.BuffEndingState()
Check(not watching, "off: not listening")
Cancel(fort)

-- Comes up at 2 minutes left, on time, alone.
Clear()
fort = Gain("Fortitude", 1800, 300)
Gain("Mark", 3600)
Gain("Aura", 0)
Is("none", "5 minutes left")
local before = passes
Wait(179)
Is("none", "2:01 left")
Check(passes == before, "no pass while waiting", passes - before)
Wait(1)
Is("Fortitude", "2:00 left")
Check(debuffEntry.alpha == 0, "the debuffs stay faded")
Wait(60)
Is("Fortitude", "1:00 left")
Recast(fort)
Is("none", "recast")
Wait(1680)
Is("Fortitude", "low again")
Cancel(fort)
Is("none", "canceled")

-- Its end; two at once, each going by itself.
Clear()
Gain("First", 600, 100)
Gain("Second", 600, 110)
Is("First, Second", "two low")
Wait(101)
Is("Second", "the first one over")
Wait(10)
Is("none", "both over")

-- What doesn't count.
Clear()
Gain("Short", 60)
Gain("Three Minutes", 180, 50)
Gain("No Timer", 0)
Gain("Ignored By Name", 1800, 50)
Gain("By ID", 1800, 50, { spell = 4242 })
Gain("Sickness", 600, 50, { harmful = true })
Is("none", "short, under twice the time, no timer, Never, a debuff")
db.buffEndingSeconds = 60
ns.BumpSettings()
Pass()
Is("Three Minutes", "the slider at 1 minute: 3 minutes is long enough")
db.buffEndingSeconds = 30
ns.BumpSettings()
Pass()
Is("none", "the slider at 30 seconds: 50 left")
Wait(20)
Is("Three Minutes", "30 left")

-- (The next part's, with these on still.)
local function Set(key, value)
	db[key] = value
	ns.BumpSettings()
	Pass()
end
local function Suggests() return table.concat(ns.BuffEndingSuggest(), ", ") end
Clear()
db.buffEndingLongMinutes = 10
Gain("Ten", 600, 50)
Gain("Nine", 540, 50)
Gain("Song", 90, 50)
Gain("Blip", 10, 8)
Gain("Forever", 0)
Is("Ten", "10 minutes or longer: exactly 10 counts, 9 doesn't")
Check(Suggests() == "Ten, Nine, Song", "suggests every one, not a blip or one with no timer", Suggests())
W.looks = 0
for _ = 1, 50 do ns.BuffEndingSuggest() end
Check(W.looks == 0, "asked again in the same second: nothing read", W.looks)
Set("buffEndingAlways", "nine")
Is("Ten, Nine", "9 minutes on Always, by name in any case")
Check(Suggests() == "Ten, Song", "on Always: not suggested", Suggests())
Set("buffEndingNever", "Ten")
Is("Nine", "Ten on Never")
Check(Suggests() == "Song", "on Never: not suggested either", Suggests())
Set("buffEndingNever", "")
Set("buffEndingLongMinutes", 61)
Is("Nine", "only the list")
Check(Suggests() == "Ten, Song", "only the list: suggests the long one too", Suggests())
Fight(true)
Check(Suggests() == "Ten, Song", "in a fight: the ones last read", Suggests())
Fight(false)
Wait(1)

-- A short one on Always: from half its time, not from its cast; put there with it on you already.
Clear()
db.buffEndingLongMinutes = 10
local song = Gain("Song", 40)
Set("buffEndingAlways", tostring(song.spell))
Is("none", "40 seconds on Always, just cast: not yet")
Wait(19)
Is("none", "21 left")
Wait(1)
Is("Song", "half its time left")
Recast(song)
Is("none", "cast again")
Wait(20)
Is("Song", "low again")
Set("buffEndingAlways", "")
Is("none", "taken off Always")

-- Switched off while one's up; the page off too.
Clear()
Gain("Three Minutes", 180, 25)
db.buffEndingSeconds = 30
ns.BumpSettings()
Pass()
db.buffEnding = false
Pass()
Is("none", "switched off")
db.buffEnding = true
Pass()
Is("Three Minutes", "switched on again")
db.handleBuffs = false
Pass()
_, _, _, _, watching = ns.BuffEndingState()
Check(not watching, "the page off: not listening")
db.handleBuffs = true

-- A fight: gone in it, back after, with what changed in it read again.
Clear()
fort = Gain("Fortitude", 1800, 100)
local mark = Gain("Mark", 3600, 130)
Is("Fortitude", "before the fight")
Fight(true)
Check(not ns.buffEnding.up, "a fight: not held up")
fort.ends = W.now + 1800 -- (recast in the fight: not told)
wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = SECRET })
Wait(20)
Check(not ns.buffEnding.up, "still in the fight, another due: not held up")
Fight(false)
Check(not ns.buffEnding.up, "the fight's last moment: not yet")
Wait(20)
Check(ns.buffEnding.up and ns.buffEnding.icons[mark.icon] and ns.buffEnding.icons[mark.icon] > W.now
	and (ns.buffEnding.icons[fort.icon] or 0) <= W.now, "after the fight: the one low now, not the one recast")

-- A flight, out of CineMode.
Clear()
Gain("Fortitude", 1800, 100)
W.taxi, W.now = true, W.now + 0.1 -- (asked once a frame)
Pass()
Check(not ns.buffEnding.up, "on a flight: no")
W.taxi, cine, W.now = false, false, W.now + 0.1
Pass()
Check(not ns.buffEnding.up, "out of CineMode: no")
cine = true
Pass()
Is("Fortitude", "back in CineMode")

-- A /reload with one low, and a full refresh.
Clear()
W.lastID = W.lastID + 1
W.buffs[1] = { id = W.lastID, name = "Fortitude", icon = 5, spell = 5, lasts = 1800, ends = W.now + 90 }
wow.Fire("PLAYER_ENTERING_WORLD", false, true)
Wait(1)
Is("Fortitude", "after a /reload")
W.buffs[1] = nil
Change({ isFullUpdate = true })
Is("none", "a full refresh without it")

-- Kept secret with no fight on (a battleground): nothing, no error, tried again.
Clear()
W.secret = true
Gain("Fortitude", 1800, 100)
Is("none", "secret out of a fight")
W.secret = false
W.now = W.now + 6
Change({})
Is("Fortitude", "readable again")

-- A battleground's match: gone at once, no failed reads and no frames passes of ours for as long as it lasts, and back
-- by itself once it's over, long after your last fight and with nothing changing on you.
Clear()
Gain("Fortitude", 1800, 1000)
Set("buffEndingAlways", "Fortitude")
Set("buffEndingOwn", { fortitude = { under = 1200 } })
Is("Fortitude", "before the match")
Match(true)
Wait(1)
Is("none", "the match on")
W.failed, ns.framesWake = 0, nil
local woken = 0
for _ = 1, 300 do
	W.now = W.now + 1
	Timers()
	wow.Fire("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = SECRET } } })
	if ns.framesWake == "buff running out" then woken, ns.framesWake = woken + 1, nil end
end
Check(W.failed == 0, "5 minutes of it: no failed reads", W.failed)
Check(woken == 0, "5 minutes of it: no frames pass woken", woken)
Fight(true)
Fight(false)
Wait(3)
Is("none", "after a fight in it")
Match(false)
Wait(1)
Is("Fortitude", "the match over: back with no change on you")
Set("buffEndingOwn", {})

-- New buff and a weapon: an imbue put on comes up by the picture the row draws, the enchant's own or the weapon's.
for _, own in ipairs({ false, true }) do
	if not own or client == "forever" then
		Clear()
		db.buffPeek, db.buffPeekTime, W.ownIcon, W.poison = true, 3, own, 136086
		local as = own and " (its own icon)" or " (the weapon's icon)"
		wow.Fire("UNIT_INVENTORY_CHANGED", "player")
		Gain("Old", 1800)
		W.now = W.now + 10
		Pass()
		Is("none", "New buff: nothing on the weapon" .. as)
		W.enchant = W.now + 3600
		wow.Fire("UNIT_INVENTORY_CHANGED", "player")
		Pass()
		Is("Enchant", "New buff: an imbue put on" .. as)
		W.now = W.now + 10
		Pass()
		Is("none", "New buff: its time up" .. as)
		wow.Fire("UNIT_INVENTORY_CHANGED", "player")
		Pass()
		Is("none", "New buff: other gear changed" .. as)
		W.enchant = W.now + 3600
		wow.Fire("UNIT_INVENTORY_CHANGED", "player")
		Pass()
		Is("Enchant", "New buff: cast again" .. as)
		W.now = W.now + 10
		Pass()
	end
end
W.ownIcon, W.poison = nil, nil

-- Weapon enchants.
Clear()
W.enchant = W.now + 1800
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "an oil just put on")
Wait(1681)
Is("Enchant", "the oil low")
W.enchant = W.now + 1800
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "the oil put on again")
Clear()
W.enchant = W.now + 10
wow.Fire("UNIT_INVENTORY_CHANGED", "player")
Pass()
Is("none", "a totem's 10 seconds")

-- Beside a new buff's peek: both, then only the one running out.
Clear()
db.buffPeek, db.buffPeekTime, db.buffPeekShortFull = true, 3, false
Gain("Old", 1800, 1500)
W.now = W.now + 10
Pass()
Gain("Low", 1800, 100)
Gain("New", 1800)
Is("Low, New", "a new buff beside one running out")
W.now = W.now + 5
Pass()
Is("Low", "the new one's time up")

-- A time of its own for one on Always: used as picked, longer or shorter than the others', no half-time limit.
Clear()
db.buffPeek, db.buffEndingSeconds, db.buffEndingLongMinutes = false, 120, 10
W.now = W.now + 5
Set("buffEndingAlways", "Shield, Long")
Set("buffEndingOwn", { shield = { under = 20 }, long = { under = 300 } })
local shield = Gain("Shield", 30)
Gain("Long", 1800, 310)
Is("none", "own times: neither yet")
Wait(10)
Is("Shield, Long", "20 left of 30, and 5 minutes left of 30")
Recast(shield)
Is("Long", "the short one cast again")
Set("buffEndingAlways", "Shield")
Is("none", "off Always: its own time counts no more")
Set("buffEndingOwn", {})

-- When missing: gray icons after the last buff, or after the copies with Close the gaps.
local TextureWas, NameWas, setsWas = C_Spell.GetSpellTexture, C_Spell.GetSpellName, ns.COOLDOWN_BUFF_ALTERNATIVES
C_Spell.GetSpellTexture = function(spell) return spell == "Shield" and 501 or spell == 71 and 571 or nil end -- (by name: only one you know)
C_Spell.GetSpellName = function(id) return id == 71 and "Fort" or id == 72 and "Prayer" or nil end
ns.COOLDOWN_BUFF_ALTERNATIVES = { { 71, 72 } }
local function Grays()
	local out = {}
	for _, gray in ipairs(ns.BuffMissingIcons()) do
		if gray:IsShown() then
			local at
			for i, button in ipairs(buttons) do if gray.place == button then at = i end end
			out[#out + 1] = tostring(gray.picture) .. "@" .. tostring(at)
		end
	end
	return table.concat(out, ", ")
end
local function Gray(want, what)
	Pass()
	local got = Grays()
	Check(got == want, "When missing, " .. what, got .. ", want " .. want)
	Check((want == "") == not ns.buffEnding.up, "When missing, " .. what .. ": the row is " .. (want == "" and "let go" or "up"))
end
Clear()
Set("buffEndingAlways", "Shield, Fort, Song")
Set("buffEndingOwn", { shield = { missing = true }, song = { missing = true }, fort = { under = 30 } })
db.buffPeekCollapse = false
Gray("501@1", "with no buffs at all: the one with a picture known; Song waits, Fort didn't ask")
Gain("Mark", 3600)
Gray("501@2", "after your last buff")
db.buffPeekCollapse = true
ns.BumpSettings()
Gray("501@1", "Close the gaps: at the start")
song = Gain("Song", 0)
Gray("501@1", "Song on you, with no timer")
Check(db.buffEndingOwn.song.icons.song == song.icon, "its picture kept")
Cancel(song)
Gray("501@1, " .. song.icon .. "@2", "Song gone: both, with the picture it had")
Gain("Shield", 1800)
Gray(song.icon .. "@1", "Shield cast")
Set("buffEndingOwn", { fort = { missing = true, icons = { fort = 71 } } })
Gray("71@1", "Fort, by the picture kept")
local prayer = Gain("Prayer", 3600)
Gray("", "Prayer counts as Fort")
Cancel(prayer)
Gray("71@1", "Prayer gone")
Fight(true)
Check(not ns.buffEnding.up, "When missing, in a fight: hidden")
Fight(false)
Check(not ns.buffEnding.up, "When missing, not read again yet: hidden")
Wait(1)
Gray("71@1", "after the fight")
UnitIsDeadOrGhost = function() return true end
Gray("", "dead")
UnitIsDeadOrGhost = function() return false end
W.taxi, W.now = true, W.now + 0.1
Gray("", "on a flight")
W.taxi, cine, W.now = false, false, W.now + 0.1
Gray("", "out of CineMode")
cine = true
Gray("71@1", "back")
W.secret = true
Change({ isFullUpdate = true })
Gray("", "your buffs secret: never gray by mistake")
W.secret = false
W.now = W.now + 6
Change({})
Gray("71@1", "readable again")
Check(ns.BuffEndingPicture("Fort") == 71, "the page's picture, on Always by name: the one kept", ns.BuffEndingPicture("Fort"))
Set("buffEndingAlways", "71")
Check(ns.BuffEndingPicture("Fort") == 571, "the page's picture, on Always by spell ID: the spell's", ns.BuffEndingPicture("Fort"))
Gray("571@1", "on Always by spell ID")
Set("buffEndingAlways", "Shield")
Gray("", "taken off Always")
W.looks = 0
Set("buffEndingAlways", "Fort")
local lookedAt = W.looks
Wait(60)
Check(W.looks == lookedAt, "When missing: nothing looked at while it waits", W.looks - lookedAt)
Set("buffPeekCollapse", false)
for i = 1, 9 - #W.buffs do Gain("Fill" .. i, 0) end
Check(Grays() == "", "When missing: no empty place left in the row, no gray icon", Grays())

-- A group: any one of them on you is enough, a short one kept too, at the group's own time; gray, the last one used or
-- the one picked. Its first by name, the others in any case.
Clear()
Set("buffPeekCollapse", false)
Set("buffEndingAlways", "Lightning")
Set("buffEndingOwn", { lightning = { missing = true, under = 20, any = { "Water", "Earth" } } })
Gray("", "a group with no picture known: waits")
local water = Gain("Water", 50)
Is("none", "Water on you, 50 left")
Wait(30)
Is("Water", "a short one of the group, at the group's 20 seconds")
Cancel(water)
Gray(water.icon .. "@1", "Water gone: the last used")
local lightning = Gain("Lightning", 600)
Gray("", "Lightning on you: one is enough")
Cancel(lightning)
Gray(lightning.icon .. "@1", "Lightning gone: now it was the last")
db.buffEndingOwn.lightning.show = "water"
ns.BumpSettings()
Gray(water.icon .. "@1", "Water picked as its icon")
Check(not Suggests():find("Water"), "one in a group isn't suggested", Suggests())
local stone = Gain("Stone", 40)
Gray(water.icon .. "@2", "Stone's no part of it")
Set("buffEndingOwn", { lightning = { missing = true, under = 20, any = { "Water", "Stone" }, icons = db.buffEndingOwn.lightning.icons } })
Gray("", "Stone put in the group while it's on you")
Wait(20)
Is("Stone", "and runs out at the group's time")
Cancel(stone)
Set("buffEndingOwn", {})

-- Only if you can cast it: by the name of a spell you know; one you can't never shows, gray or running out.
do
	Clear()
	local TextureHere = C_Spell.GetSpellTexture
	local knows, asked = {}, 0
	C_Spell.GetSpellTexture = function(spell)
		asked = asked + 1
		return type(spell) == "string" and knows[spell:lower()] or spell == 71 and 571 or nil
	end
	local function Learn(name, icon)
		knows[name] = icon
		wow.Fire("SPELLS_CHANGED")
		if ns.framesWake then Pass() end
	end
	db.buffEndingLongMinutes = 10
	Set("buffEndingAlways", "Thorns")
	Set("buffEndingOwn", { thorns = { missing = true, icons = { thorns = 81 } } })
	Gray("81@1", "the switch off, not yours to cast: gray, as before")
	asked = 0
	Learn("other", 1)
	Check(asked == 0, "the switch off: your spells aren't listened to", asked)
	Set("buffEndingOwn", { thorns = { missing = true, mine = true, icons = { thorns = 81 } } })
	Gray("", "Only if you can cast it, and you can't")
	local cast = Gain("Thorns", 600, 60)
	Is("none", "someone's Thorns on you running out, on Always")
	Set("buffEndingAlways", "")
	Is("Thorns", "off Always: by its length, as any")
	Set("buffEndingAlways", "Thorns")
	Is("none", "on it again")
	local other = Gain("Mark", 3600, 60)
	Is("Mark", "another one still does")
	Cancel(other)
	Learn("thorns", 82)
	Is("Thorns", "learned: it counts at once")
	Cancel(cast)
	Gray("82@1", "learned: gray when missing")
	asked, ns.framesWake = 0, nil
	Wait(60)
	Check(asked == 0, "nothing looked up while it waits", asked)
	wow.Fire("SPELLS_CHANGED")
	Check(ns.framesWake == nil, "your spells changed, nothing new for it: no pass woken")
	Learn("thorns", nil)
	Gray("", "unlearned: gone")
	-- The long ones only if you can cast them (buffEndingCastable): by their length alone, not the ones on Always.
	Set("buffEndingAlways", "")
	Set("buffEndingOwn", {})
	local theirs, mark = Gain("Thorns", 600, 60), Gain("Mark", 3600, 60)
	Check(Up():find("Thorns") and Up():find("Mark"), "the long ones' switch off: both", Up())
	Learn("mark", 90)
	Set("buffEndingCastable", true)
	Is("Mark", "on: just the one you can cast")
	asked = 0
	Wait(5)
	Recast(theirs)
	theirs.ends = W.now + 60
	wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { theirs.id } })
	Pass()
	Is("Mark", "cast on you again: still not")
	Check(asked == 0, "on: each name asked once, not as buffs change", asked)
	Set("buffEndingAlways", "Thorns")
	Check(Up():find("Thorns") ~= nil, "on Always: shows whoever can cast it", Up())
	Set("buffEndingAlways", "")
	Learn("thorns", 82)
	Check(Up():find("Thorns") ~= nil, "learned, on no list: it counts at once", Up())
	ns.framesWake = nil
	wow.Fire("SPELLS_CHANGED")
	Check(ns.framesWake == nil, "your spells changed, no answer did: no pass woken")
	Learn("thorns", nil)
	Is("Mark", "unlearned: gone")
	Cancel(theirs)
	local prayer = Gain("Prayer", 3600, 60)
	Is("Mark", "a group version you can't cast")
	Learn("fort", 85)
	Check(Up():find("Prayer") ~= nil, "you know the one it stands for: it counts", Up())
	Learn("fort", nil)
	Cancel(prayer)
	W.enchant = W.now + 100
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Pass()
	local enchantOn = Up()
	Set("buffEndingCastable", false)
	Check(Up() == enchantOn, "what's on a weapon: the same with it on and off", Up() .. " / " .. enchantOn)
	W.enchant = nil
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	asked = 0
	Learn("mark", nil)
	Check(asked == 0, "off again: your spells aren't listened to", asked)
	-- A group on Never: none of it, though each is long.
	theirs = Gain("Thorns", 600, 60)
	Set("buffEndingOwn", { mark = { any = { "Thorns" } } })
	Set("buffEndingNever", "Mark")
	Is("none", "a group switched off: all of it")
	Set("buffEndingNever", "")
	Check(Up():find("Thorns") and Up():find("Mark"), "back off Never", Up())
	Cancel(theirs)
	Cancel(mark)
	Set("buffEndingOwn", {})
	-- In two groups, one of them switched off, or with a row of its own: on wins over a group that's off, its own Never over all.
	-- (Card 2026-12-31-buff-two-groups.)
	local matrix = dofile("Tools/offline/matrix.lua").Run({
		name = "buff-two-groups", fixed = { client = client },
		dims = { { "groupA", { "none", "on", "off" } }, { "groupB", { "none", "on", "off" } }, { "own", { "none", "on", "off" } },
			{ "lasts", { "long", "short" } } },
		cell = function(c)
			local lists = { on = {}, off = {} }
			local function Put(where, name) if lists[where] then table.insert(lists[where], name) end end
			Put(c.groupA, "Frost") Put(c.groupB, "Ice") Put(c.own, "Molten")
			db.buffEndingOwn = { frost = { any = { "Molten" } }, ice = { any = { "Molten" } } }
			db.buffEndingAlways, db.buffEndingNever = table.concat(lists.on, ", "), table.concat(lists.off, ", ")
			ns.BumpSettings()
			local one = Gain("Molten", c.lasts == "long" and 1800 or 90, 20)
			Pass()
			local up = Up()
			Cancel(one)
			Pass()
			return up == "Molten" and "shows" or up
		end,
		expect = function(c)
			if c.own == "off" then return "none" end
			if c.own == "on" or c.groupA == "on" or c.groupB == "on" then return "shows" end
			if c.groupA == "off" or c.groupB == "off" then return "none" end
			return c.lasts == "long" and "shows" or "none"
		end,
	})
	fails = fails + (matrix.fails or 0)
	Set("buffEndingOwn", {})
	Set("buffEndingAlways", "")
	Set("buffEndingNever", "")
	Set("buffEndingAlways", "Thorns")
	-- A group: one you know is enough. By its ID: known by the name, not the ID's picture. Its group version goes with it.
	Set("buffEndingOwn", { thorns = { missing = true, mine = true, any = { "Bark" }, icons = { thorns = 81 } } })
	Gray("", "a group, none of it yours")
	Learn("bark", 83)
	Gray("81@1", "a group, one of it yours")
	Learn("bark", nil)
	Set("buffEndingAlways", "71")
	Set("buffEndingOwn", { fort = { missing = true, mine = true } })
	Gray("", "on Always by its ID, not yours")
	local version = Gain("Prayer", 3600, 60)
	Is("none", "its group version on you, running out")
	Set("buffEndingAlways", "71, Prayer")
	Is("Prayer", "the group version on Always itself")
	Cancel(version)
	Set("buffEndingAlways", "71")
	Learn("prayer", 84)
	Gray("571@1", "you know its group version")
	Learn("prayer", nil)
	Learn("fort", 85)
	Gray("571@1", "you know it")
	-- After a fight, and the switch taken off again.
	Learn("fort", nil)
	Fight(true)
	Learn("fort", 85)
	Fight(false)
	Wait(3)
	Gray("571@1", "learned in a fight: gray after it")
	Set("buffEndingOwn", {})
	asked = 0
	Learn("fort", nil)
	Check(asked == 0, "nobody asks any more: your spells aren't listened to", asked)
	C_Spell.GetSpellTexture = TextureHere
	Set("buffEndingAlways", "")
end

-- A weapon on Always: whatever is on it counts; missing only while a weapon is in that hand; gray, the last one put on.
Clear()
local ItemWas, InstantWas = GetInventoryItemID, C_Item.GetItemInfoInstant
local hands = { [16] = 2, [17] = 4 } -- (a weapon, a shield)
local known = client == "forever" -- (the older call gives no picture of what's on it)
local function Pic(id) return (known and id or 777) .. "@1" end
W.poison = 601
GetInventoryItemID = function(_, slot) return hands[slot] and slot end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, hands[id] end
local function Weapons() wow.Fire("UNIT_INVENTORY_CHANGED", "player") Pass() end
W.now = W.now + 2
Check(Suggests():find("^Main hand") and not Suggests():find("Off hand"), "a weapon suggested, a shield not", Suggests())
Set("buffEndingAlways", "@main, @off")
Set("buffEndingOwn", { ["@main"] = { missing = true, under = 30 }, ["@off"] = { missing = true } })
Gray("777@1", "nothing on the weapon, none seen yet: the weapon's own picture; the shield misses nothing")
W.enchant = W.now + 600
Weapons()
Gray("", "an imbue put on")
Check(not known or db.buffEndingOwn["@main"].last == 601, "its picture kept", db.buffEndingOwn["@main"].last)
Wait(570)
Is("Enchant", "the poison at 30 seconds, the weapon's own time")
W.enchant = nil
Weapons()
Gray(Pic(601), "worn off: the imbue's picture")
W.oil, W.poison, W.enchant = true, 602, W.now + 900
Weapons()
Gray("", "an oil put on")
W.enchant = nil
Weapons()
Gray(Pic(602), "another one used last")
local seen = table.concat(db.buffEndingOwn["@main"].seen or {}, ",")
Check(seen == (known and "602,601" or ""), "both to pick from", seen)
db.buffEndingOwn["@main"].show = 601
ns.BumpSettings()
Gray("601@1", "the first one picked")
hands[16] = nil
Weapons()
Gray("", "no weapon in that hand")
hands[16], hands[17] = 2, 2
Weapons()
Check(Grays() == "601@1", "a weapon again; the off hand's has no picture at all", Grays())
if known then
	W.ownIcon, W.enchant = true, W.now + 100
	Weapons()
	Check(ns.BuffEndingState().main.icon == 602, "the game's option for the enchant's own icon: matched by that")
	W.ownIcon, W.enchant = nil, nil
	Weapons()
	-- A weapon that can't be read loses no buff.
	W.weaponError = true
	local kept = Gain("Kept", 50)
	Set("buffEndingOwn", {})
	Set("buffEndingAlways", "Kept, @main")
	Wait(30)
	Is("Kept", "a weapon that can't be read: your buffs still count")
	W.weaponError = nil
	Cancel(kept)
end
GetInventoryItemID, C_Item.GetItemInfoInstant = ItemWas, InstantWas
C_Spell.GetSpellTexture, C_Spell.GetSpellName, ns.COOLDOWN_BUFF_ALTERNATIVES = TextureWas, NameWas, setsWas
Set("buffEndingOwn", {})
Set("buffEndingAlways", "")

-- An aura change about something else costs no look at your buffs.
W.looks = 0
wow.Fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 99999 } })
Check(W.looks == 0, "someone else's change: no buff looked up", W.looks)

-- In fights (buffEndingInFights): the game's own display, a stand-in here that picks buffs by the filters it's given, as
-- fightbuffs.lua's does. And weapons between a match's fights, buffs hidden.
Clear()
-- What a button dressed with a rule writes for a buff with this long left. (By the game's own words: Up, by the component.)
local function Written(rule, left)
	local text = ""
	for _, one in ipairs(rule) do
		if left >= one.threshold then
			local part = one.components and one.components[1]
			text = part and one.format:format(math.ceil(left / part.div / part.step) * part.step) or one.format
		end
	end
	return text
end
local lastText -- (the last one a buff of its own group was written with)
local function Drawn()
	local state = ns.FightBuffsState and ns.FightBuffsState()
	if not (state and state.holder and state.holder:IsShown() and ns.buffEnding.up) then return "none" end
	state.holder:GetScript("OnUpdate")(state.holder, 0.1)
	local out = {}
	for i = 0, 1 do if hand[i] and W.enchant and W.enchant > W.now then out[#out + 1] = "Hand" .. i end end
	for _, slot in ipairs(slots) do
		for _, b in ipairs(slot.on and W.buffs or {}) do
			local f = slot.filters
			local rule = rawget(slot.buttons[1], "rule")
			local text = rule and Written(rule, b.ends - W.now)
			if text and f.includeSpellIDs and f.includeSpellIDs[b.spell] then lastText = text end
			if text ~= "" and (not f.includeSpellIDs or f.includeSpellIDs[b.spell]) and not (f.excludeSpellIDs and f.excludeSpellIDs[b.spell])
				and #out < 8 and not b.harmful and not (f.maxDuration and b.lasts > f.maxDuration) then out[#out + 1] = b.name end
		end
	end
	return #out > 0 and table.concat(out, ", ") or "up, empty"
end
local function Shows(want, what)
	Pass()
	local got = Drawn()
	Check(got == want, "In fights, " .. what .. ": " .. want, got)
	if want ~= "none" then Check(Up() == "frame up, all faded", "In fights, " .. what .. ": the row's own icons faded", Up()) end
end
local TextureWas2 = C_Spell.GetSpellTexture
C_Spell.GetSpellTexture = function() end
local SpellWas, ItemWas2, InstantWas2 = C_Spell.GetSpellName, GetInventoryItemID, C_Item.GetItemInfoInstant
C_Spell.GetSpellName = function(id)
	for _, b in ipairs(W.known or {}) do if b.spell == id then return b.name end end
end
local function Known(b) W.known = W.known or {} W.known[#W.known + 1] = b return b end
-- Your cast in a fight: its ID, then a change of your buffs, its lists secret.
local function Cast(b, onYou)
	wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", b.spell)
	if onYou then
		b.ends = W.now + b.lasts
		Change({ updatedAuraInstanceIDs = SECRET })
	end
end
if client == "forever" then
	Display()
	Check(ns.DEFAULTS.buffEndingInFights == false, "In fights: off to start")
	local mark = Known(Gain("Mark", 1800, 300))
	Fight(true)
	Wait(200)
	Check(Drawn() == "none" and not ns.buffEnding.up and #slots == 0, "In fights off: nothing, and no display made")
	Fight(false)
	Wait(1)
	Is("Mark", "In fights off: back after it")
	Cancel(mark)

	Set("buffEndingInFights", true)
	Check(#slots == 4, "switched on: the display's made out of a fight, no group of one's own yet", #slots)
	mark = Known(Gain("Mark", 1800, 300))
	Fight(true)
	Shows("none", "not due yet")
	Wait(170)
	Check(Drawn() == "none", "In fights: 10 seconds before", Drawn())
	Wait(10.1)
	Check(Drawn() == "Mark", "In fights: up at its own moment, by its own wake", Drawn())
	Shows("Mark", "due")
	local calls, passesWas = asked, passes
	for _ = 1, 50 do Pass() end
	Check(asked == calls, "In fights: nothing asked while nothing changes", asked - calls)
	passes = passesWas
	Cast(mark)
	Wait(1)
	Shows("Mark", "a cast that changed nothing on you")
	Change({ updatedAuraInstanceIDs = SECRET })
	Shows("Mark", "a change long after it")
	Cast(mark, true)
	Shows("none", "cast again")
	Wait(1675)
	Shows("none", "its new time counts from the cast")
	Wait(6)
	Shows("Mark", "due again, a long fight")
	Wait(30)
	mark.ends = W.now + 1800 -- (a friend's recast: nothing says so)
	Change({ updatedAuraInstanceIDs = SECRET })
	Shows("up, empty", "a friend's recast: gone at once")
	Wait(95)
	Shows("none", "...and let go at the old end")
	Cancel(mark)
	Fight(false)
	Wait(3)

	-- One of its own: dressed out of the fight, its text by the time left, and what happens without it.
	mark = Known(Gain("Mark", 1800, 125))
	local owns = ns.FightBuffsState().owns
	Check(#owns == 1 and owns[1].spell == mark.spell and math.abs(owns[1].under - 120) < 0.01, "one's own group: made once, for Mark", #owns)
	Fight(true)
	Wait(6)
	Shows("Mark", "its own group")
	Check(lastText == ("|T%d:39:39|t\n2 m"):format(mark.icon), "its picture and time", lastText)
	Wait(60)
	Shows("Mark", "a minute on")
	Check(lastText == ("|T%d:39:39|t\n59 s"):format(mark.icon), "seconds under 90", lastText)
	Set("buffEndingSeconds", 200)
	Shows("Mark", "the slider moved up in the fight")
	mark.ends = W.now + 1800
	Change({ updatedAuraInstanceIDs = SECRET })
	Shows("Mark", "...its rule too short for it: as without one, up till the old end")
	Set("buffEndingSeconds", 120)
	Shows("up, empty", "the slider back: its rule counts again")
	Fight(false)
	Wait(3)
	Is("none", "one's own group: the fight over, it has plenty left")
	-- Seven that may run low: the six soonest have one, the seventh shows as before. Nothing dressed twice.
	local many = {}
	for i = 1, 7 do many[i] = Known(Gain("Many" .. i, 1800, 300 + i)) end
	Check(#owns == 6 and owns[1].spell ~= mark.spell, "seven and Mark: six groups, the soonest", #owns)
	local rules, same = {}, true
	for i, slot in ipairs(slots) do rules[i] = rawget(slot.buttons[1], "rule") end
	Cancel(Known(Gain("Other", 60)))
	Set("buffPeekTime", 4) -- (looked at afresh)
	Set("buffPeekTime", 3)
	Wait(2)
	for i, slot in ipairs(slots) do same = same and rules[i] == rawget(slot.buttons[1], "rule") end
	Check(same, "another buff come and gone: nothing dressed again")
	Fight(true)
	Wait(190)
	many[7].ends, many[2].ends = W.now + 1800, W.now + 1800
	Change({ updatedAuraInstanceIDs = SECRET })
	Pass()
	local up = Drawn()
	Check(not up:find("Many2") and select(2, up:gsub("Many", "")) == 6 and up:find("Many7"),
		"In fights, two recast by a friend: the one with its own group gone, the seventh as before", up)
	Fight(false)
	Wait(3)
	for i = 1, 7 do Cancel(many[i]) end
	Cancel(mark)
	-- The game refuses such a text: as before, till the old end.
	refuse = "own"
	mark = Known(Gain("Mark", 1800, 125))
	Check(ns.FightBuffsState().ownsOff and not ns.FightBuffsState().failed, "a text refused: only that off")
	refuse = false
	Fight(true)
	Wait(6)
	mark.ends = W.now + 1800
	Change({ updatedAuraInstanceIDs = SECRET })
	Shows("Mark", "a text refused: up till the old end")
	Wait(125)
	Shows("none", "a text refused: the old end")
	Cancel(mark)
	Fight(false)
	Wait(3)
	Is("none", "In fights, the fight over: nothing left")

	-- The same with real frames: low before it, the fight's start and end, the display up in between and the row's own faded.
	mark = Known(Gain("Mark", 1800, 100))
	Frames(3)
	W.fighting = true
	wow.Fire("PLAYER_REGEN_DISABLED")
	Frames(0.3)
	Check(Drawn() == "Mark" and Up() == "frame up, all faded", "real frames, low before the fight: the display at once, the row's own faded",
		Drawn() .. " / " .. Up())
	W.fighting = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Frames(3)
	Check(Drawn() == "none" or not ns.FightBuffsState().holder:IsShown(), "real frames, the fight over: the display gone")
	Is("Mark", "real frames, the fight over: the row's own")
	Cancel(mark)
	Frames(3)

	-- Up before the fight, all through its start and its end.
	mark = Known(Gain("Mark", 1800, 100))
	Is("Mark", "In fights: low before the fight")
	Fight(true)
	Shows("Mark", "low before the fight, on in it")
	W.fighting = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Shows("Mark", "the fight just over, not read again yet")
	Wait(1)
	Is("Mark", "In fights: read again, the row's own icon")
	Check(#ns.BuffEndingFight() == 0, "In fights: the display let go")
	-- Hidden a moment longer than the fight: still up, no blink.
	Fight(true)
	W.fighting, W.hidden = false, true
	wow.Fire("PLAYER_REGEN_ENABLED")
	wow.Fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	Wait(0.6)
	Shows("Mark", "hidden half a second longer than the fight")
	W.hidden = false
	Wait(2)
	Is("Mark", "In fights: then read")

	-- Switched off in a fight, and back on.
	Fight(true)
	Shows("Mark", "before the switch")
	Set("buffEndingInFights", false)
	Pass()
	Check(Drawn() == "none" and not ns.buffEnding.up, "In fights: switched off in one", Drawn())
	Set("buffEndingInFights", true)
	Shows("Mark", "switched on in one")
	db.buffEnding = false
	Pass()
	Check(#ns.BuffEndingFight() == 0 and not ns.buffEnding.up, "In fights: Buff running out off in one")
	db.buffEnding = true
	Fight(false)
	Wait(3)
	Cancel(mark)

	-- Never, a group (a cast of another in it), and nothing gray.
	Set("buffEndingAlways", "Lightning, Gone")
	Set("buffEndingNever", "Mark")
	Set("buffEndingOwn", { lightning = { missing = true, under = 60, any = { "Water" } }, gone = { missing = true, icons = { gone = 71 } } })
	mark = Known(Gain("Mark", 1800, 100))
	local lightning2, water2 = Known(Gain("Lightning", 600, 90)), Known(Gain("Water", 600, 600))
	table.remove(W.buffs)
	Change({ removedAuraInstanceIDs = { water2.id } })
	Gray("71@3", "In fights: gray before the fight")
	Fight(true)
	Shows("none", "nothing gray in a fight, and Never counts")
	Check(Grays() == "", "In fights: no gray icon", Grays())
	Wait(31)
	Shows("Lightning", "at the group's own time")
	table.remove(W.buffs)
	W.buffs[#W.buffs + 1] = water2
	Cast(water2, true)
	Shows("none", "another of the group cast: that one's time counts now")
	Wait(541)
	Shows("Water", "and runs out in its turn")
	Fight(false)
	Wait(3)
	Cancel(water2)
	Cancel(mark)
	Check(lightning2 ~= nil and Up() ~= "Mark", "In fights: over")
	Set("buffEndingOwn", {})
	Set("buffEndingAlways", "")
	Set("buffEndingNever", "")

	-- Only if you can cast it, in a fight: not one you can't.
	local HereWas = C_Spell.GetSpellTexture
	C_Spell.GetSpellTexture = function() end
	mark = Known(Gain("Mark", 1800, 100))
	Set("buffEndingAlways", "Mark")
	Set("buffEndingOwn", { mark = { under = 300, mine = true } })
	Fight(true)
	Shows("none", "low, and not yours to cast")
	Set("buffEndingOwn", { mark = { under = 300 } })
	Shows("Mark", "the switch off")
	Fight(false)
	Wait(3)
	Cancel(mark)
	C_Spell.GetSpellTexture = HereWas
	Set("buffEndingOwn", {})
	Set("buffEndingAlways", "")

	-- Beside New buff's own in a fight: neither twice.
	db.buffPeek, db.buffPeekAfterCombat, db.buffPeekTime = true, false, 3
	mark = Known(Gain("Mark", 1800, 100))
	local thorns = Known(Gain("Thorns", 600, 600))
	Wait(10)
	Fight(true)
	ns.FightBuffCast(thorns.spell)
	ns.FightBuffChange(0, false, true)
	Shows("Mark, Thorns", "beside a buff just cast")
	ns.FightBuffChange(1, true, false)
	Check(not Drawn():find("Mark.*Mark"), "In fights: not among the newest too", Drawn())
	ns.FightBuffCast(mark.spell)
	ns.FightBuffChange(0, false, true)
	Check(not Drawn():find("Mark.*Mark") and Drawn():find("Mark"), "In fights: cast on a friend, once", Drawn())
	Wait(5)
	ns.UpdateFrames(cine, 0.2)
	Shows("Mark", "the new ones' time over")
	Fight(false)
	Wait(3)
	db.buffPeek = false
	Cancel(mark)
	Cancel(thorns)

	-- What's on a weapon, in a fight.
	GetInventoryItemID = function(_, slot) return slot == 16 and slot or nil end
	C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 2 end
	W.poison, W.enchant = 601, W.now + 1800
	wow.Fire("UNIT_INVENTORY_CHANGED", "player")
	Pass()
	W.enchant = W.now + 150
	wow.Fire("UNIT_INVENTORY_CHANGED", "player")
	Pass()
	Fight(true)
	Shows("none", "a weapon not due")
	Wait(31)
	Shows("Hand0", "a weapon's enchant due")
	Check(rawget(handOwn[0], "on") == true and rawget(handOwn[0], "icon") == ns.WeaponEnchantIcon(16), "In fights: the enchant's own picture, as the row's",
		tostring(rawget(handOwn[0], "icon")))
	Check(not rawget(handOwn[1], "on"), "In fights: none on the off hand")
	W.enchant = W.now + 1800
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Shows("none", "put on again")
	Fight(false)
	Wait(3)
	W.enchant = nil
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Pass()
	Check(rawget(handOwn[0], "on") == false, "worn off: its picture gone from the display")
	W.enchant = W.now + 1800
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Pass()
	Check(rawget(handOwn[0], "on") == true, "put on again: back")

	-- A match: your buffs hidden, your weapons not.
	Set("buffEndingAlways", "@main, Fort")
	Set("buffEndingOwn", { ["@main"] = { missing = true, last = 601 }, fort = { missing = true, icons = { fort = 71 } } })
	mark = Known(Gain("Mark", 1800, 100))
	Gray("71@3", "before the match: Fort, after Mark and the imbue")
	Match(true)
	Wait(3)
	Gray("", "a match on: nothing of your buffs, neither low nor missing, and the weapon has its imbue")
	W.enchant, W.failed = nil, 0
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Gray("601@2", "a match on: the weapon's worn off, just that one")
	W.enchant = W.now + 1800
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Gray("", "a match on: put on again")
	W.enchant = W.now + 100
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Pass()
	Is("Enchant", "a match on: a weapon running out, your low Mark not")
	Fight(true)
	Shows("Hand0", "a match's fight: just the weapon")
	Fight(false)
	Wait(3)
	Is("Enchant", "between the match's fights again")
	Check(W.failed == 0, "a match with a weapon on Always: no failed read of your buffs", W.failed)
	local wakes = 0
	ns.framesWake = nil
	for _ = 1, 40 do
		W.now = W.now + 1
		wow.Fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = SECRET })
		if ns.framesWake == "buff running out" then wakes, ns.framesWake = wakes + 1, nil end
	end
	Check(wakes == 0, "a match: your buffs' changes ask for no pass", wakes)
	Match(false)
	Wait(1)
	Check(Up():find("Mark") and Up():find("Enchant"), "the match over: both", Up())
	Set("buffEndingOwn", {})
	Set("buffEndingAlways", "")
	W.enchant = nil
	wow.Fire("WEAPON_ENCHANT_CHANGED", 16)
	Pass()

	-- Refused: nothing held up, no error.
	Fight(true)
	Shows("Mark", "before it's refused")
	refuse = true
	Cast(mark, true)
	Wait(1700)
	Pass()
	Check(not ns.buffEnding.up and ns.FightBuffsState().failed, "In fights: the display refused, the row isn't held up")
	Fight(false)
	Wait(3)
	W.known = nil
else
	db.buffEndingInFights = true
	ns.BumpSettings()
	Gain("Mark", 1800, 100)
	Fight(true)
	Check(not ns.buffEnding.up and ns.FightEnding == nil, "Retail: the switch does nothing")
	Fight(false)
	Wait(3)
	Is("Mark", "Retail: after the fight as before")
	Match(true)
	Wait(3)
	Is("none", "Retail: hidden in a match, as before")
	Match(false)
	Wait(3)
end
Set("buffEndingInFights", false)
C_Spell.GetSpellTexture = TextureWas2
CreateFrame, C_Spell.GetSpellName, GetInventoryItemID, C_Item.GetItemInfoInstant = MakeFrame, SpellWas, ItemWas2, InstantWas2

for _, warning in ipairs(wow.warnings or {}) do
	if tostring(warning):find("BuffEnding", 1, true) then Check(false, "load: " .. tostring(warning)) end
end
print(("buffending %s: %d checks, %s"):format(client, checks, fails == 0 and "ALL PASS" or fails .. " FAILED"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

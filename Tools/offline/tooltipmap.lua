-- The kit tests /cine debug tooltipmap and tooltipforced (Dev/MouseWordsTest.lua), played
-- through on a stand-in game (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltipmap.lua < /dev/null
-- The stand-in gives a secret for a mob's name, GUID and tooltip unit where restricted, and errors
-- where the game would (a secret joined to text, or handed to UnitCanAttack). Whatever happens, the
-- player's six restriction switches and settings must be back: started outside and inside, no NPC near, the Map
-- switch working live, only through a reload or never, No fight, Skip step, Stop with a switch on, an
-- error mid-run and a /reload mid-run. And no secret in a log line. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local function Refuse() error("a secret can't be used so", 2) end
local SECRET = setmetatable({}, { __tostring = function() return "<<LEAK>>" end, __concat = Refuse, __lt = Refuse,
	__le = Refuse, __add = Refuse, __sub = Refuse, __index = Refuse, __call = Refuse })
local SWITCHES = { Map = "addonMapRestrictionsForced", Combat = "addonCombatRestrictionsForced",
	Encounter = "addonEncounterRestrictionsForced", ChallengeMode = "addonChallengeModeRestrictionsForced",
	PvPMatch = "addonPvPMatchRestrictionsForced", Chat = "addonChatRestrictionsForced" }
local KINDS = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 }
local GUARD = { name = "Guard", guid = "Creature-g", reaction = 5 } -- (a friendly NPC)
local PLAYERS_MAP = "0" -- (the switch as the player has it)
local LOG = "tooltipMapTest" -- (the test playing: its saved keys)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local function Has(pattern)
	for _, line in ipairs(CinematicDB[LOG .. "Log"] or {}) do
		if line:find(pattern) then return line end
	end
end

local function RunClient(client)
	print("== " .. client)
	local postCalls = {}
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		issecretvalue = function(value) return rawequal(value, SECRET) end
		Enum = { AddOnRestrictionType = KINDS, TooltipDataType = { Item = 0, Spell = 1, Unit = 2, Object = 4 },
			TooltipDataLineType = { None = 0, UnitName = 2, QuestObjective = 8 } }
		setmetatable(Enum, { __index = function() return {} end })
		TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPostCall = function(kind, fn)
			postCalls[#postCalls + 1] = { kind = kind, fn = fn }
		end }
	end)
	-- The game as it is now. live: how the Map and Combat switches act ("live", "reload", "never").
	local now, G, cvars = 100, nil, {}
	local function Fresh(inside, live)
		G = { inside = inside, live = live, fight = false, loaded = {} }
		for _, name in pairs(SWITCHES) do cvars[name] = "0" end
		cvars[SWITCHES.Map] = PLAYERS_MAP
	end
	Fresh(false, "live")
	local function Active(kind)
		if kind == "Map" and G.inside then return true end
		if kind == "Combat" and G.fight then return true end
		if G.live == "live" then return cvars[SWITCHES[kind]] == "1" end
		return G.loaded[kind] or false
	end
	GetTime = function() return now end
	C_CVar = { GetCVar = function(name) return cvars[name] or "0" end,
		SetCVar = function(name, value)
			if G.refuse == name then error("the game refused") end
			cvars[name] = tostring(value)
			return true
		end }
	GetCVar, SetCVar = C_CVar.GetCVar, C_CVar.SetCVar
	C_RestrictedActions = {
		GetAddOnRestrictionState = function(kind)
			for name, id in pairs(KINDS) do if id == kind then return Active(name) and 2 or 0 end end
		end,
		IsAddOnRestrictionActive = function(kind)
			for name, id in pairs(KINDS) do if id == kind then return Active(name) end end
		end }
	IsInInstance = function() return G.inside, G.inside and "party" or "none" end
	InCombatLockdown = function() return G.fight end
	UnitAffectingCombat = function() return G.fight end
	-- Units: the player, a mob or another, under the mouse or by plate.
	local ME = { name = "Player", guid = "Player-1", me = true, player = true, reaction = 5 }
	local focus = WorldFrame
	local function Unit(token)
		if issecretvalue(token) then error("secret unit refused") end
		if token == "player" then return ME end
		if token == "mouseover" then return G.mo end
		if token == "nameplate1" then return G.plate end
	end
	local function Hidden(u) return u ~= nil and not u.me and (Active("Map") or Active("Combat")) end
	local function Plain(field, default)
		return function(token)
			local u = Unit(token)
			if not u then return default end
			return u[field] == nil and default or u[field]
		end
	end
	local function Identity(field)
		return function(token)
			local u = Unit(token)
			if not u then return nil end
			if Hidden(u) then return SECRET end
			return u[field]
		end
	end
	UnitExists = function(token) return Unit(token) ~= nil end
	UnitName, UnitGUID, UnitCreatureType = Identity("name"), Identity("guid"), Identity("creature")
	UnitClass = Identity("class")
	UnitIsDead, UnitIsPlayer = Plain("dead", false), Plain("player", false)
	UnitIsDeadOrGhost, UnitPlayerControlled = UnitIsDead, UnitIsPlayer
	UnitLevel, UnitClassification = Plain("level", 10), Plain("class", "normal")
	UnitInParty, GetGuildInfo = Plain("party", false), Plain("guild", nil)
	UnitReaction = Plain("reaction", 5)
	UnitCanAttack = function(_, token) return Plain("attack", false)(token) end
	UnitIsFriend = function(_, token) return not Plain("attack", false)(token) end
	UnitIsUnit = function(a, b) return Unit(a) ~= nil and Unit(a) == Unit(b) end
	UnitTokenFromGUID = function(guid)
		if issecretvalue(guid) then return SECRET end
		return guid and "mouseover" or nil
	end
	C_Secrets = { ShouldUnitIdentityBeSecret = function(token) return Hidden(Unit(token)) end }
	C_QuestLog = { UnitIsRelatedToActiveQuest = function() return false end, GetNumQuestLogEntries = function() return 0 end,
		GetInfo = function() return nil end }
	HasAction = function(slot) return slot == 3 end
	local function Data(u)
		if not u then return nil end
		local hidden = Hidden(u)
		return { type = 2, guid = hidden and SECRET or u.guid, lines = {
			{ type = 2, leftText = hidden and SECRET or u.name }, { type = 0, leftText = hidden and SECRET or "Level 10" } } }
	end
	C_TooltipInfo = { GetUnit = function(token) return Data(Unit(token)) end, GetWorldCursor = function() return Data(G.mo) end,
		GetMinimapMouseover = function() return nil end }
	if client == "retail" then
		GetMouseFoci = function() return { focus } end
	else
		rawset(_G, "GetMouseFoci", false)
		GetMouseFocus = function() return focus end
	end
	-- The tooltip: filled as the game does (data, post calls, shown).
	local tip, shown, data = GameTooltip, false, nil
	local function Script(name) local fn = tip._scripts[name] if fn then fn(tip) end end
	local TipHide = tip.Hide
	rawset(tip, "IsShown", function() return shown end)
	rawset(tip, "IsVisible", function() return shown end)
	rawset(tip, "Show", function() if not shown then shown = true Script("OnShow") end end)
	rawset(tip, "Hide", function(self)
		TipHide(self)
		data = nil
		if shown then shown = false Script("OnHide") end
	end)
	rawset(tip, "GetTooltipData", function() return data end)
	rawset(tip, "IsTooltipType", function(_, kind) return data ~= nil and data.type == kind end)
	rawset(tip, "GetUnit", function()
		if not data or data.type ~= 2 then return nil end
		if issecretvalue(data.guid) then return SECRET, SECRET, SECRET end
		return data.lines[1].leftText, "mouseover", data.guid
	end)
	rawset(tip, "GetItem", function() return data and data.type == 0 and "Sword" or nil, data and data.type == 0 and "link" or nil end)
	rawset(tip, "NumLines", function() return data and #data.lines or 0 end)
	rawset(tip, "GetAlpha", function() return 1 end)
	for i = 1, 2 do
		_G["GameTooltipTextLeft" .. i] = { GetText = function() return data and data.lines[i] and data.lines[i].leftText or nil end,
			GetTextColor = function() return 1, 1, 1 end, SetText = function() end, SetTextColor = function() end,
			IsShown = function() return true end, GetObjectType = function() return "FontString" end }
	end
	local function Fill(new)
		data = new
		for _, each in ipairs(postCalls) do
			if each.kind == "ALL" or each.kind == new.type then pcall(each.fn, tip, new) end
		end
		tip:Show()
	end
	rawset(tip, "SetUnit", function(_, token) Fill(Data(Unit(token))) end)
	rawset(tip, "SetInventoryItem", function() Fill({ type = 0, lines = { { type = 0, leftText = "Sword" } } }) end)
	rawset(tip, "SetAction", function() Fill({ type = 1, lines = { { type = 0, leftText = "Shadow Bolt" } } }) end)

	-- Pretend time, as hoverwords.lua.
	local timers, tickers = {}, {}
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local firstNew = #wow.frames + 1
	local function Tick()
		now = now + 0.02
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then t.next = now + t.every t.fn(t) end
		end
		for i = firstNew, #wow.frames do
			local f = wow.frames[i]
			local onUpdate = f._scripts and f._scripts.OnUpdate
			if onUpdate then onUpdate(f, 0.02) end
		end
	end
	local function Advance(seconds) local stop = now + seconds while now < stop do Tick() end end
	ns.noRealLayout = true
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	ns.PadTestBox, ns.PadTestBoxHide, ns.TestPrompt = function() end, function() end, function() end
	Screenshot = function() end
	ns.lastCinematic = true
	C_EditMode = { GetLayouts = function() return { layouts = {}, activeLayout = 1 } end }

	-- What the player does at each ask, told by the step's own words.
	local serial = 0
	local function Mob() serial = serial + 1 return { name = "Kobold", guid = "Creature-" .. serial, attack = true, reaction = 2,
		creature = "Humanoid" } end
	local function Hover(u, onFrame)
		G.mo, focus = u, onFrame and PlayerFrame or WorldFrame
		-- (The game's order, rule forever.tooltip.world-fill-order: the fill, then the events.)
		if u then Fill(Data(u)) else tip:Hide() end
		if u and not onFrame then wow.Fire("WORLD_CURSOR_TOOLTIP_UPDATE", 1) end
		wow.Fire("UPDATE_MOUSEOVER_UNIT")
	end
	PlayerFrame = CreateFrame("Frame", "PlayerFrame", UIParent)
	local asked
	local run
	local function Click(label)
		local button = run and run.buttons and run.buttons[label]
		if not button then return false end
		local fn = button:GetScript("PreClick") or button:GetScript("OnClick")
		fn(button)
		return true
	end
	local function Reload(own)
		if not own then Click("Reload") end
		run.stopped = true
		for kind in pairs(KINDS) do G.loaded[kind] = G.live ~= "never" and cvars[SWITCHES[kind]] == "1" end
		tip:Hide()
		G.mo = nil
		ns.TestKit.ResetLogin()
		wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	end
	-- Plays until the run ends. does(text): true when it has answered the ask itself.
	local function Play(does)
		asked = nil
		local seen = 0
		for _ = 1, 400 do
			Advance(0.5)
			run = ns.TestKit.Running()
			if not run and not CinematicDB[LOG .. "Resume"] then return true end
			local asks, last = 0, nil
			for _, line in ipairs(CinematicDB[LOG .. "Log"] or {}) do
				local text = line:match("asked: (.*)")
				if text then asks, last = asks + 1, text end
			end
			if asks ~= seen and last then seen, asked = asks, { text = last } end
			if asked and not asked.done then
				asked.done = true
				local text = asked.text
				Advance(0.3)
				if not (does and does(text)) then
					if text:find("Put the mouse on any NPC") then Hover(nil) Advance(0.2) Hover(Mob())
					elseif text:find("Now straight onto a different") then Hover(GUARD)
					elseif text:find("Last one: move the mouse off") then Hover(nil) Advance(0.2) Hover(Mob())
					elseif text:find("straight onto another") then Hover(Mob())
					elseif text:find("No fight") then G.fight = true wow.Fire("PLAYER_REGEN_DISABLED") Hover(Mob())
					elseif text:find("living mob") then Hover(nil) Advance(0.2) Hover(Mob())
					elseif text:find("your own portrait") then Hover(nil) Advance(0.2) Hover(ME, true)
					elseif text:find("Click Reload") then Reload()
					elseif text:find("Go near any NPC") then G.plate = Mob()
					elseif text:find("Go into any") then Hover(nil) G.inside = true
					elseif text:find("Step out when") then Hover(nil) G.inside, G.fight = false, false end
				end
			end
		end
		return false
	end
	local function Back()
		for kind, name in pairs(SWITCHES) do
			if cvars[name] ~= "0" then return false, kind .. " " .. cvars[name] end
		end
		return ns.db.frameRules["tooltip:All"] == "enemy" and ns.db.handleTooltips == false and ns.db.tooltipStillMode == "hide"
			and cine == false, tostring(ns.db.frameRules["tooltip:All"]) .. " " .. tostring(ns.db.handleTooltips) .. " "
			.. tostring(ns.db.tooltipStillMode) .. " cine " .. tostring(cine)
	end
	local function Start(test, inside, live)
		Fresh(inside, live)
		LOG = test == "tooltipmap" and "tooltipMapTest" or "tooltipForcedTest"
		Hover(nil)
		G.plate = Mob()
		ns.db.frameRules = { ["tooltip:All"] = "enemy" }
		ns.db.handleTooltips, ns.db.tooltipStillMode, cine = false, "hide", false
		CinematicDB[LOG .. "Log"] = nil
	end
	local function Case(name, test, inside, live, does, want, before)
		print("-- " .. name)
		Start(test, inside, live)
		if before then before() end
		ns.HandleSlash("debug " .. test .. " full")
		run = ns.TestKit.Running()
		local ended = Play(does)
		Check(name .. ": the run ended", ended, not ended and asked and asked.text)
		if os.getenv("TIPMAP_LOG") == name then for _, line in ipairs(CinematicDB[LOG .. "Log"]) do print("    " .. line) end end
		Check(name .. ": switches and settings back", (Back()), select(2, Back()))
		Check(name .. ": no undo left", CinematicDB[LOG .. "Undo"] == nil)
		Check(name .. ": no secret in the log", Has("<<LEAK>>") == nil, Has("<<LEAK>>"))
		Check(name .. ": no read errored, no Lua error", not (Has("the read itself errored") or Has("Lua error")),
			Has("the read itself errored") or Has("Lua error"))
		for _, pattern in ipairs(want or {}) do
			local not_ = pattern:match("^!(.*)")
			Check(name .. ": " .. pattern, (Has(not_ or pattern) ~= nil) == (not not_), not_ and Has(not_) or nil)
		end
	end
	-- What the runs found (q930a) and the fixes for it (2026-12-12), on the addon's own code. Marked
	-- "(old: ...)": what it did before; each failed on the code before the fix.
	Fresh(true, "live")
	ns.db.handleTooltips, ns.db.mouseover, ns.db.tooltipStillMode, cine = true, true, "off", true
	ns.db.frameRules = { ["tooltip:All"] = "hover or not hover" }
	local decided = 0
	local realRow = ns.RowOnNow
	ns.RowOnNow = function(key, ...) if key == "tooltip:All" then decided = decided + 1 end return realRow(key, ...) end
	local function Words()
		local words = {}
		for word in pairs((ns.lastTooltipWhy or { kinds = {} }).kinds) do words[#words + 1] = word end
		table.sort(words)
		return table.concat(words, " ")
	end
	local function World(u) tip:SetOwner(UIParent) Hover(u) end
	local function Leave() -- (the mouse off: its words stay up, the unit and data gone)
		G.mo, data = nil, nil
		wow.Fire("WORLD_CURSOR_TOOLTIP_UPDATE", 0)
		Advance(0.3)
	end
	local brazier = { type = 4, lines = { { type = 0, leftText = "Dwarven Brazier" } } }
	local function Object() tip:SetOwner(UIParent) Fill(brazier) wow.Fire("WORLD_CURSOR_TOOLTIP_UPDATE", 1) end
	local guard = GUARD
	tip:Hide()
	local mob = Mob()
	decided = 0
	World(mob)
	Check("dungeon mob: tipenemy (old: tipother)", Words() == "tipenemy", Words())
	Check("a fresh tooltip decided once, not twice", decided == 1, decided)
	Leave()
	Check("left, its words still up: not decided again", decided == 1, decided)
	World(guard)
	Check("straight on to a friendly NPC, both names secret: tipfriendly (old: the mob's)", Words() == "tipfriendly", Words())
	Advance(0.3)
	World(mob)
	Check("and back to the mob: tipenemy", Words() == "tipenemy", Words())
	Advance(0.3)
	Object()
	Check("mob, then a brazier: tipother", Words() == "tipother", Words())
	Advance(0.3)
	World(mob)
	Check("a brazier, then a mob: tipenemy (old: the brazier's)", Words() == "tipenemy", Words())
	Advance(0.3)
	World(ME)
	Check("a mob, then a plain unit: tipfriendly (old: the mob's)", Words() == "tipfriendly", Words())
	-- The player's rule, as it reads in a fight: a mob's tooltip hidden, sweeping too.
	G.fight = true
	ns.db.frameRules["tooltip:All"] = "nocombat or combat and not hoverdead and not tipenemy and not tipfriendly or calm and"
		.. " not hoverdead and not tipenemy and not tipfriendly"
	tip:Hide()
	Advance(0.3)
	World(mob)
	Check("the player's rule: a dungeon mob's tooltip hidden in a fight", not shown)
	Object()
	Check("the player's rule: a brazier's shown", shown)
	Advance(0.3)
	World(mob)
	Check("the player's rule: a mob right after the brazier hidden at once (old: shown)", not shown)
	G.fight = false
	ns.db.frameRules["tooltip:All"] = "hover or not hover"
	-- Not the mouse's unit where that isn't the tooltip's: a unit frame's, another tooltip's, a button's.
	local frame = CreateFrame("Frame", nil, UIParent)
	frame.unit = "nameplate1"
	G.plate, G.mo = mob, guard
	tip:SetOwner(frame)
	data = Data(mob)
	Check("a unit frame's tooltip: the frame's unit, not the mouse's", ns.TooltipUnitToken(tip) == "nameplate1", ns.TooltipUnitToken(tip))
	frame.unit = nil
	Check("a frame with no unit of its own: not known", ns.TooltipUnitToken(tip) == nil, ns.TooltipUnitToken(tip))
	tip:SetOwner(UIParent)
	Check("in the world: the mouse's", ns.TooltipUnitToken(tip) == "mouseover", ns.TooltipUnitToken(tip))
	Check("another tooltip with a secret unit: not known",
		ns.TooltipUnitToken({ GetUnit = tip.GetUnit, GetOwner = function() return UIParent end }) == nil)
	G.mo = nil
	Check("no unit under the mouse: not known", ns.TooltipUnitToken(tip) == nil)
	tip:Hide()
	-- Outside, as before: the tooltip's own unit, still one decision each.
	G.inside = false
	decided = 0
	World(mob)
	Check("the same mob outside: tipenemy, decided once", Words() == "tipenemy" and decided == 1, Words() .. " " .. decided)
	Hover(nil)
	-- The page off: the game's event not heard.
	ns.db.handleTooltips = false
	World(mob)
	local heard = 0
	for _, f in ipairs(wow.frames) do
		if f._events.WORLD_CURSOR_TOOLTIP_UPDATE then heard = heard + 1 end
	end
	Check("the Tooltips page off: the event not heard", heard == 0, heard)
	Hover(nil)
	ns.RowOnNow = realRow
	cine = false
	local FORCED, MAP = "tooltipforced", "tooltipmap"
	CinematicDB.tooltipMapCells = nil

	Case("a dungeon, started outside", MAP, false, "live", nil, { "DONE: ", "secret dungeon: ", "the tooltip words know the mob: true",
		"read dungeon %[yourself on a frame%] tip", "restrictions dungeon fight: Map 2/true Combat 2/true", "! FAIL " })
	Case("a dungeon, no fight", MAP, true, "live", function(text)
		if text:find("No fight") then return Click("No fight") end
	end, { "DONE: ", "no fight: a dungeon fight not tested" })
	Case("outside, Map works live, hands off", FORCED, false, "live", function(text)
		Check("hands off till the fix step's own asks", (Has("step 5 fix")) ~= nil, text)
	end, { "DONE: ", "PASS %w+: the Map switch works live", "PASS %w+: the Map switch reads as a real dungeon does",
		"PASS %w+: both switches back", "compare open / dungeon: .*enemy mob tip GetUnit unit: plain / secret",
		"compare forced fight / dungeon fight: %d+ kinds in both, %d+ reads the same, 0 differ", "! FAIL ",
		"PASS fix: a secret enemy mob: its tooltip is tipenemy", "PASS fix: a secret friendly NPC: its tooltip is tipfriendly",
		"PASS fix: moving straight on: decided again", "PASS fix: a rule with .* hides it" })
	print("    " .. tostring(Has("compare forced / dungeon")):sub(1, 200))
	Case("outside, started inside with no NPC near", FORCED, true, "live", nil,
		{ "DONE: ", "PASS %w+: the Map switch reads as a real dungeon does" }, function() G.plate = nil end)
	Case("outside, Map works only through a reload", FORCED, false, "reload", nil, { "DONE: ", "the Map switch did nothing live",
		"PASS %w+: the Map switch works after a reload", "PASS %w+: the Map switch reads as a real dungeon does" })
	Case("outside, Map never works", FORCED, false, "never", nil, { "DONE: ", "the Map switch does nothing, live or through a reload",
		"PASS %w+: the Map switch back as you had it", "FAIL fix: the Map switch didn't turn on" })
	-- The switch on and the run cut short: by Stop, by an error, by a /reload.
	local function WhenOn(act)
		local realSet, sets = C_CVar.SetCVar, 0
		C_CVar.SetCVar = function(name, value)
			local out = realSet(name, value)
			if name == SWITCHES.Map and value == "1" then
				sets = sets + 1
				if sets == 2 then C_CVar.SetCVar = realSet act() end
			end
			return out
		end
	end
	local stopped = false
	Case("stopped with the Map switch on", FORCED, false, "live", nil, { "STOPPED: " }, function()
		WhenOn(function() C_Timer.After(0.1, function() stopped = cvars[SWITCHES.Map] == "1" run = ns.TestKit.Running() Click("Stop") end) end)
	end)
	Check("(the switch was on at the stop)", stopped)
	Start(FORCED, false, "live")
	WhenOn(function()
		local log = getmetatable(ns.TestKit.Running()).__index
		local realLog = log.Log
		log.Log = function() log.Log = realLog error("on purpose") end
	end)
	ns.HandleSlash("debug tooltipforced full")
	local ended = Play()
	Check("an error with the switch on: ended, all back", ended and (Back()), select(2, Back()))
	Check("an error with the switch on: in the log", Has("on purpose") ~= nil)
	local hit, back, why = false, nil, nil
	Start(FORCED, false, "live")
	WhenOn(function() C_Timer.After(0.1, function()
		hit = cvars[SWITCHES.Map] == "1"
		run = ns.TestKit.Running()
		Reload(true)
		-- (Read a second after: the stand-in's login also starts Dev/CVarTraceTest.lua's own run.)
		C_Timer.After(1, function() back, why = Back() end)
	end) end)
	ns.HandleSlash("debug tooltipforced full")
	Play()
	Advance(5)
	Check("a /reload with the switch on: all back at the login", hit and back, why)
end

RunClient("forever")
RunClient("retail")
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
